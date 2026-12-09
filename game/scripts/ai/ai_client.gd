class_name AIClient
extends Node
## HTTP client for the backend AI service (/npc/talk, /health).
## Holds NO secrets. Any failure returns {} so AIRouter falls back to the offline bank.
## A background /health probe flips GameState.online back on silently when the backend returns.

const DEFAULT_URL := "http://127.0.0.1:8000"
## Public demo: put the deployed backend here (https, no trailing slash) before the web export,
## or open the page with ?backend=https://your-backend, or set window.ZAMAN_BACKEND in index.html.
## Empty = the web build runs on its offline bank only (the game never breaks).
const WEB_BACKEND := "https://vercel-omega-steel-64.vercel.app"  # V23: our Vercel AI service (no keys in the client)
const TALK_TIMEOUT := 10.0  # above the backend's total budget, so a fallback layer's answer still arrives
const PROBE_EVERY := 30.0
const MAX_HISTORY := 6

var base_url: String = DEFAULT_URL
var _history: Dictionary = {}  # "case_id/npc_id" -> Array[{role, text}]
var _probe_timer: Timer


func _ready() -> void:
	base_url = _resolve_base_url()
	GameState.online = false  # assume down until /health answers; the game never waits for it
	_probe_timer = Timer.new()
	_probe_timer.wait_time = PROBE_EVERY
	_probe_timer.timeout.connect(probe)
	add_child(_probe_timer)
	_probe_timer.start()
	probe()
	GameState.era_loaded.connect(_on_era_loaded)


## V15.1: ask the backend to pre-fill the local model's prompt cache for this era's NPCs,
## so the first question is not a cold 12-19 s prefill. Fire and forget; any failure is ignored.
func _on_era_loaded(_era_id: String) -> void:
	if not GameState.online:
		return
	_request("/npc/warm", HTTPClient.METHOD_POST, build_warm_body(), 3.0)


func build_warm_body() -> Dictionary:
	var e := GameState.engine
	var allowed := {}
	for npc in e.case_data.get("npcs", []):
		var id := str((npc as Dictionary).get("id", ""))
		if id != "":
			allowed[id] = GameState.brain.allowed_facts(id, e)
	var body := {"era": GameState.current_era, "allowed": allowed, "broken_lie_ids": e.broken_lies}
	var case_id := str(e.case_data.get("id", ""))
	if case_id != "":
		body["case_id"] = case_id
	return body


## Desktop/dev: env var ZAMAN_BACKEND. Web: ?backend=https://... in the URL, window.ZAMAN_BACKEND, or WEB_BACKEND.
## "" = no backend: offline bank only, and no request is ever sent.
func _resolve_base_url() -> String:
	var env := OS.get_environment("ZAMAN_BACKEND")
	if env != "":
		return env.rstrip("/")
	if not OS.has_feature("web"):
		return DEFAULT_URL
	var asked = JavaScriptBridge.eval("(new URLSearchParams(window.location.search)).get('backend') || window.ZAMAN_BACKEND || ''", true)
	var host = JavaScriptBridge.eval("window.location.hostname", true)
	return web_base_url(str(asked) if asked is String else "", str(host) if host is String else "", WEB_BACKEND)


## V13.4: a public page must not fall back to 127.0.0.1 (the visitor's own machine; Chrome asks for
## local-network permission). Plain http is accepted only for a loopback backend.
static func web_base_url(asked: String, host: String, configured: String) -> String:
	for url: String in [asked, configured]:
		if url.begins_with("https://") or url.begins_with("http://127.0.0.1") or url.begins_with("http://localhost"):
			return url.rstrip("/")
	return DEFAULT_URL if host in ["localhost", "127.0.0.1"] else ""


func probe() -> void:
	if base_url == "":
		return
	var r = await _request("/health", HTTPClient.METHOD_GET, null, 3.0)
	GameState.online = health_usable(r)


## V17.4: a backend with no keys and no local model only has the mock layer (one canned line for
## every question); the case-aware offline bank is better, so such a backend counts as offline.
static func health_usable(r: Variant) -> bool:
	if not (r is Dictionary) or r.get("status", "") != "ok":
		return false
	var chain: Variant = r.get("chain", [])
	return not (chain is Array and (chain as Array).size() == 1 and str(chain[0]) == "mock")


## The /npc/talk request. case_id is the engine's active case, so side cases use their own facts and lies.
func build_body(npc_id: String, text: String) -> Dictionary:
	var e := GameState.engine
	var body := {
		"era": GameState.current_era,
		"npc_id": npc_id,
		"text": text.substr(0, 300),
		"allowed_fact_ids": GameState.brain.allowed_facts(npc_id, e),
		# V16.2: built by code; the model only phrases what these say
		"memory": GameState.brain.memory_lines(npc_id, e),
		"meters": GameState.brain.meters(npc_id, e),
		"allowed_actions": GameState.brain.allowed_actions(npc_id, e),
		"broken_lie_ids": e.broken_lies,
		"events": [],
		"history": (_history.get(_history_key(npc_id), []) as Array).duplicate(),
	}
	if GameState.prefs.guard_inspector:  # V16.1: ask for the trace block (no secrets in it)
		body["debug"] = true
	var case_id := str(e.case_data.get("id", ""))
	if case_id != "":
		body["case_id"] = case_id
	return body


## Conversations are kept per case: a villager must not carry one case's talk into another.
func _history_key(npc_id: String) -> String:
	return "%s/%s" % [str(GameState.engine.case_data.get("id", "")), npc_id]


## Router-compatible remote: (npc_id, text) -> NPCReply Dictionary, or {} on any failure.
func talk(npc_id: String, text: String) -> Dictionary:
	var body := build_body(npc_id, text)
	var key := _history_key(npc_id)  # taken before the await: the player may switch case meanwhile
	var hist: Array = body["history"]
	var r = await _request("/npc/talk", HTTPClient.METHOD_POST, body, TALK_TIMEOUT, body.has("debug"))
	if not (r is Dictionary) or not r.has("say"):
		# V16.1: a 503 still carries the trace of the blocked attempts for the guard inspector
		var detail = r.get("detail", null) if r is Dictionary else null
		var dbg = detail.get("debug", null) if detail is Dictionary else null
		return {"_debug": dbg} if dbg is Dictionary else {}
	hist.append({"role": "player", "text": text.substr(0, 300)})
	hist.append({"role": "npc", "text": str(r["say"]).substr(0, 500)})
	_history[key] = hist.slice(maxi(0, hist.size() - MAX_HISTORY))
	return r


## Returns parsed JSON (Dictionary/Array) on HTTP 200, else null.
## keep_error: also return the parsed body of a 503 (the guard inspector's trace).
func _request(path: String, method: int, body: Variant, timeout: float, keep_error: bool = false) -> Variant:
	if base_url == "":
		return {}  # V13.4: web with no backend configured
	var http := HTTPRequest.new()
	http.timeout = timeout
	add_child(http)
	var headers := PackedStringArray(["Content-Type: application/json"])
	var payload := "" if body == null else JSON.stringify(body)
	var err := http.request(base_url + path, headers, method, payload)
	if err != OK:
		http.queue_free()
		return null
	var res: Array = await http.request_completed
	http.queue_free()
	if keep_error and res[0] == HTTPRequest.RESULT_SUCCESS and res[1] == 503:
		var err_body = JSON.parse_string((res[3] as PackedByteArray).get_string_from_utf8())
		return err_body if err_body is Dictionary else null
	if res[0] != HTTPRequest.RESULT_SUCCESS or res[1] != 200:
		return null
	return JSON.parse_string((res[3] as PackedByteArray).get_string_from_utf8())
