class_name VoiceChain
extends Node
## V17.3 live voice for NPC replies. Every reply that reaches the dialogue panel (it already passed the schema and
## truth guard in AIRouter, so a blocked line can never get here) is spoken by the best level that answers in time:
##   1 "clip"   a pre-generated clip for that exact line (offline, Sound.play_voice)
##   2 "cloud"  backend POST /tts (Gemini TTS -> edge-tts, normalised WAV, cached on both sides by text + NPC)
##   3 "engine" the engine's own text-to-speech (DisplayServer.tts_speak, an Arabic system/browser voice)
##   4 "text"   text only
## Seamless: the text is shown first and never waits for voice; no spinner, no error. The cloud gets CLOUD_WAIT s,
## then the engine voice is chosen by code; a cloud answer that arrives later is cached for next time but never
## played (LATE_SKIP). A client breaker skips the cloud for BREAKER_SECS after BREAKER_FAILS misses. A new question,
## closing the dialogue or any other voice cancels a pending reply voice (one voice at a time, via VoiceGate).

signal spoke(level: String, ms: int)

const CLOUD_WAIT := 2.0
const LATE_SKIP := 2.5
const BREAKER_FAILS := 2
const BREAKER_SECS := 60.0
const MEM_CACHE := 48
const PROFILES_PATH := "res://data/voice_profiles.json"
const LEVELS: Array[String] = ["clip", "cloud", "engine"]

var base_url: String = ""
var enabled_override: int = -1  # tests: 0/1 forces the Settings toggle
var off: Dictionary = {}  # level -> true: switched off (env ZAMAN_VOICE_OFF=clip,cloud,engine; tests)
## Callables so tests can replace the network and the device voice:
## fetch(npc_id, text, profile) -> AudioStream or null (awaited); engine(text, profile) -> bool (true = speaking)
var fetch: Callable
var engine: Callable
var has_clip: Callable
var play_clip: Callable
var play_stream: Callable
var log_path: String = "user://logs/voice.jsonl"
var last: Dictionary = {}  # last reply: {level, ms, npc}

var _token := 0
var _mem: Dictionary = {}  # cache key -> AudioStream
var _mem_order: Array[String] = []
var _fails := 0
var _open_until := 0.0
var _profiles: Dictionary = {}
var _engine_voice_cache: Dictionary = {}  # gender -> voice id ("" = none)
var _engine_started := false  # a device voice we started may still be speaking
var _own_line := ""  # the clip/cloud reply line we are playing on Sound's voice player
var _custom_fetch := false


func _ready() -> void:
	_profiles = _load_profiles()
	for lv in OS.get_environment("ZAMAN_VOICE_OFF").split(",", false):
		off[lv.strip_edges()] = true
	_custom_fetch = fetch.is_valid()
	if not _custom_fetch:
		fetch = _http_fetch
	if not engine.is_valid():
		engine = _engine_speak
	if not has_clip.is_valid():
		has_clip = func(t: String) -> bool: return Sound.has_voice(t)
	if not play_clip.is_valid():
		play_clip = func(t: String) -> bool: return Sound.play_voice(t)
	if not play_stream.is_valid():
		play_stream = func(s: AudioStream, t: String) -> bool: return Sound.play_voice_stream(s, t)
	# any other voice (inner voice, narrator, court) cancels a reply voice still on its way
	if not Sound.voice_started.is_connected(_on_other_voice):
		Sound.voice_started.connect(_on_other_voice)


func _exit_tree() -> void:
	cancel()
	if Sound.voice_started.is_connected(_on_other_voice):
		Sound.voice_started.disconnect(_on_other_voice)


static func _load_profiles() -> Dictionary:
	if not FileAccess.file_exists(PROFILES_PATH):
		return {}
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(PROFILES_PATH))
	return d if d is Dictionary else {}


func profile(npc_id: String) -> Dictionary:
	var npcs: Dictionary = _profiles.get("npcs", {})
	if npcs.has(npc_id):
		return npcs[npc_id]
	return _profiles.get("default", {"gender": "m", "engine_rate": 1.0, "engine_pitch": 1.0})


func is_enabled() -> bool:
	if enabled_override >= 0:
		return enabled_override == 1
	return GameState.prefs == null or GameState.prefs.voice_replies


func cloud_usable() -> bool:
	if off.has("cloud"):
		return false
	# V19: offline mode still allows a backend on this machine (it speaks with the local Piper voice, no network)
	var local := base_url.begins_with("http://127.0.0.1") or base_url.begins_with("http://localhost")
	if (GameState.offline_mode or not GameState.online) and not local:
		return false  # network cut: go straight to the device voice, no 2 s silence per reply
	if Time.get_ticks_msec() / 1000.0 < _open_until:
		return false
	return _custom_fetch or base_url != ""


## Stop and forget the reply voice in flight (new question, dialogue closed, another voice).
## stop_audio: also fade out a clip/cloud reply of ours that is still playing (not when another voice is taking
## the player over: that voice stops it itself, and stop_voice would break its sequence).
func cancel(stop_audio: bool = true) -> void:
	_token += 1
	if _engine_started:
		_engine_started = false
		DisplayServer.tts_stop()
		if is_inside_tree():
			VoiceGate.release_duck(get_tree())
	if stop_audio and _own_line != "" and Sound.is_voice_playing() and Sound.last_voice_text() == _own_line:
		Sound.stop_voice()
	_own_line = ""


func _on_other_voice(_t: String) -> void:
	if not _playing_own:
		cancel(false)


var _playing_own := false


static func cache_key(npc_id: String, text: String) -> String:
	return (npc_id + "|" + text.strip_edges()).sha1_text().left(20)


## Speak one reply. Call it right after the text is shown. Returns the level that spoke ("off" when the toggle
## is off, "cancelled" when the player moved on first). Never waits longer than LATE_SKIP.
func speak_reply(npc_id: String, text: String) -> String:
	cancel()
	var my := _token
	var t0 := Time.get_ticks_msec()
	var line := text.strip_edges()
	if line == "" or not is_enabled():
		return _done("off", npc_id, t0)
	# 1. recorded clip
	if not off.has("clip") and bool(has_clip.call(line)):
		_playing_own = true
		play_clip.call(line)
		_playing_own = false
		_own_line = line
		return _done("clip", npc_id, t0)
	var key := cache_key(npc_id, line)
	var prof := profile(npc_id)
	# 2. cloud voice (memory cache first: a repeat line is instant)
	if cloud_usable():
		var s: AudioStream = _mem.get(key)
		if s == null:
			s = await _fetch_within(npc_id, line, prof, key, CLOUD_WAIT)
		if my != _token:
			return "cancelled"
		if s != null and (Time.get_ticks_msec() - t0) / 1000.0 <= LATE_SKIP:
			_playing_own = true
			var ok := bool(play_stream.call(s, line))
			_playing_own = false
			if ok:
				_own_line = line
				return _done("cloud", npc_id, t0)
	if my != _token:
		return "cancelled"
	# 3. engine voice, chosen by code when no cloud voice answered in time
	if not off.has("engine") and (Time.get_ticks_msec() - t0) / 1000.0 <= LATE_SKIP:
		if bool(engine.call(line, prof)):
			return _done("engine", npc_id, t0)
	return _done("text", npc_id, t0)


## Start the fetch and wait at most `wait` s. A late answer still lands in the memory cache (for a repeat) but
## this call returns null, so it is never played after the player moved on.
func _fetch_within(npc_id: String, line: String, prof: Dictionary, key: String, wait: float) -> AudioStream:
	var box := {"done": false, "stream": null}
	_run_fetch(box, npc_id, line, prof, key)
	var t0 := Time.get_ticks_msec()
	while not box["done"] and (Time.get_ticks_msec() - t0) / 1000.0 < wait and is_inside_tree():
		await get_tree().process_frame
	if not box["done"]:
		box["timed_out"] = true
		_fail()
		return null
	return box["stream"]


func _run_fetch(box: Dictionary, npc_id: String, line: String, prof: Dictionary, key: String) -> void:
	var s: Variant = await fetch.call(npc_id, line, prof)
	box["done"] = true
	if s is AudioStream:
		box["stream"] = s
		_fails = 0
		_remember(key, s)
	elif not box.get("timed_out", false):  # a timeout already counted this request once
		_fail()


func _fail() -> void:
	_fails += 1
	if _fails >= BREAKER_FAILS:
		_fails = 0
		_open_until = Time.get_ticks_msec() / 1000.0 + BREAKER_SECS


func _remember(key: String, s: AudioStream) -> void:
	if _mem.has(key):
		return
	_mem[key] = s
	_mem_order.append(key)
	while _mem_order.size() > MEM_CACHE:
		_mem.erase(_mem_order.pop_front())


func _done(level: String, npc_id: String, t0: int) -> String:
	var ms := Time.get_ticks_msec() - t0
	last = {"level": level, "ms": ms, "npc": npc_id}
	spoke.emit(level, ms)
	if level != "off":
		_log(level, npc_id, ms)
	return level


func _log(level: String, npc_id: String, ms: int) -> void:
	if log_path == "":
		return
	DirAccess.make_dir_recursive_absolute(log_path.get_base_dir())
	var f := FileAccess.open(log_path, FileAccess.READ_WRITE if FileAccess.file_exists(log_path) else FileAccess.WRITE)
	if f == null:
		return
	f.seek_end()
	f.store_line(JSON.stringify({"t": Time.get_unix_time_from_system(), "kind": "reply_voice", "level": level,
		"npc": npc_id, "era": GameState.current_era, "added_ms": ms}))


# ------------------------------------------------------------------ default network + engine implementations

func _http_fetch(npc_id: String, line: String, prof: Dictionary) -> Variant:
	if base_url == "":
		return null
	var http := HTTPRequest.new()
	http.timeout = LATE_SKIP + 1.0
	add_child(http)
	var voice := {}
	for k in ["edge", "gemini", "rate", "pitch", "style"]:
		if prof.has(k):
			voice[k] = str(prof[k])
	var body := JSON.stringify({"npc_id": npc_id, "text": line, "voice": voice})
	var err := http.request(base_url + "/tts", PackedStringArray(["Content-Type: application/json"]), HTTPClient.METHOD_POST, body)
	if err != OK:
		http.queue_free()
		return null
	var res: Array = await http.request_completed
	http.queue_free()
	if res[0] != HTTPRequest.RESULT_SUCCESS or res[1] != 200:
		return null
	return wav_stream(res[3])


## WAV bytes from /tts -> a playable stream (null when the bytes are not a WAV).
static func wav_stream(bytes: PackedByteArray) -> AudioStream:
	if bytes.size() < 44 or bytes.slice(0, 4).get_string_from_ascii() != "RIFF":
		return null
	var s := AudioStreamWAV.load_from_buffer(bytes)
	return s if s != null and s.get_length() > 0.0 else null


## Best Arabic device voice for a gender: Egyptian first, then any Arabic. "" when the device has none.
func engine_voice(gender: String) -> String:
	if _engine_voice_cache.has(gender):
		return _engine_voice_cache[gender]
	var best := ""
	var best_score := -1
	if DisplayServer.has_method("tts_get_voices"):
		for v: Dictionary in DisplayServer.tts_get_voices():
			var lang := str(v.get("language", "")).to_lower()
			if not lang.begins_with("ar"):
				continue
			var vname := str(v.get("name", "")).to_lower()
			var score := 1
			if lang.contains("eg"):
				score += 2
			var female := vname.contains("hoda") or vname.contains("salma") or vname.contains("zariyah") or vname.contains("female")
			if (gender == "f") == female:
				score += 1
			if score > best_score:
				best_score = score
				best = str(v.get("id", ""))
	if best != "":  # web: browser voices load late, an empty list must not disable the device voice for good
		_engine_voice_cache[gender] = best
	return best


func _engine_speak(line: String, prof: Dictionary) -> bool:
	if Sound.muted or Sound.is_voice_playing():
		return false  # never over another voice
	var vid := engine_voice(str(prof.get("gender", "m")))
	if vid == "":
		return false
	var rate := float(prof.get("engine_rate", 1.0))
	var pitch := float(prof.get("engine_pitch", 1.0))
	var vol := int(clampf(Sound.voice_volume, 0.0, 1.0) * 85.0)  # device voices run hot next to normalised clips
	DisplayServer.tts_stop()
	DisplayServer.tts_speak(line, vid, vol, pitch, rate)
	# duck music/ambience for the estimated length (device voices bypass the audio buses)
	var secs := line.length() / (13.0 * maxf(rate, 0.5)) + 0.4
	_engine_started = true
	VoiceGate.duck_for(get_tree(), secs)
	return true


## Pre-warm at scene load: one /health (opens the connection) and the likely next lines into the backend cache.
func warm(items: Array) -> void:
	if not cloud_usable() or base_url == "" or not is_inside_tree():
		return
	var rows: Array = []
	for it: Dictionary in items.slice(0, 12):
		var prof := profile(str(it.get("npc_id", "")))
		var voice := {}
		for k in ["edge", "gemini", "rate", "pitch", "style"]:
			if prof.has(k):
				voice[k] = str(prof[k])
		rows.append({"npc_id": it["npc_id"], "text": str(it["text"]).left(400), "voice": voice})
	var http := HTTPRequest.new()
	http.timeout = 3.0
	add_child(http)
	http.request_completed.connect(func(_a: int, _b: int, _c: PackedStringArray, _d: PackedByteArray) -> void: http.queue_free())
	if http.request(base_url + "/tts/warm", PackedStringArray(["Content-Type: application/json"]), HTTPClient.METHOD_POST, JSON.stringify({"items": rows})) != OK:
		http.queue_free()
