extends Node
## V17.4 fault-injection runner. One row of docs/RESILIENCE.md per run:
##   godot --headless --path game res://qa/chaos_run.tscn -- --row=<id> --out=<json> [--backend=<url>|none] [--window=60]
## tools/qa/chaos.ps1 starts the real backend (and a fault proxy) with the fault for the row, then runs this.
## The runner applies client-side faults (files, assets), boots the title, plays a scripted scene through
## the real dialogue panel (typed questions -> AIClient over HTTP -> AIRouter -> panel), and records:
## who served each reply and sound, time to first text, every frame time, visible error text or popups,
## voice overlap and music silence. Headless frame times measure main-thread stalls (script, IO, HTTP
## handling), not GPU rendering. Every user:// file it touches is backed up and restored.

const USER_FILES := [
	"user://save.json", "user://save_2.json", "user://save_3.json", "user://prefs.json",
	"user://audio.json", "user://quality.cfg", "user://tour_done",
]
const QUESTIONS := ["إيه اللي حصل هنا بالظبط؟", "إنت كنت فين ساعة ما الحاجة اختفت؟", "شفت حد غريب؟"]
const ERROR_WORDS := ["error", "exception", "traceback", "null", "http", "503", "429", "401", "timeout", "خطأ", "فشل", "تعذر", "غير متاح"]
const FRAME_LIMIT_MS := 50.0

var _gs: Node  # autoloads are not compile-time names in a -s script
var _snd: Node
var row := "baseline"
var out_path := "user://chaos_result.json"
var backend := ""
var window_s := 60.0
var _backup := {}
var _frames_ms: PackedFloat32Array = []
var _measuring := false
var _last_us := 0
var _voice_overlap_ms := 0.0
var _overlap_run_ms := 0.0
var _music_gap_ms := 0.0
var _music_gap_worst := 0.0
var _visible_errors: Array = []
var _popups: Array = []
var _sounds: Array = []
var _notes: Array = []


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--row="):
			row = a.trim_prefix("--row=")
		elif a.begins_with("--out="):
			out_path = a.trim_prefix("--out=")
		elif a.begins_with("--backend="):
			backend = a.trim_prefix("--backend=")
		elif a.begins_with("--window="):
			window_s = float(a.trim_prefix("--window="))
	_run.call_deferred()


func _process(_delta: float) -> void:
	var now := Time.get_ticks_usec()
	if _measuring and _last_us > 0:
		var ms := (now - _last_us) / 1000.0
		_frames_ms.append(ms)
		_watch_audio(ms)
	_last_us = now


func _run() -> void:
	_gs = get_tree().root.get_node_or_null("GameState")
	_snd = get_tree().root.get_node_or_null("Sound")
	if _gs == null or _snd == null:
		push_error("chaos: autoloads missing")
		get_tree().quit(2)
		return
	var res := {"row": row, "ok": false}
	_backup_user_files()
	var t_start := Time.get_ticks_msec()
	_apply_file_fault()
	# Boot path: the same loaders the autoloads ran at startup, now on the faulted files.
	_gs.prefs = Prefs.new()
	_gs.prefs.load_from()
	_snd._load_cfg()
	_gs.load_game()
	var summaries := []
	for s in range(1, _gs.MAX_SLOTS + 1):
		summaries.append(_gs.slot_summary(s))
	var title: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	get_tree().root.add_child(title)
	await _frames(30)
	_scan_ui(title, "title")
	title.queue_free()
	await _frames(2)
	_reset_run_state()
	# The scripted scene: Pharaonic era, first NPC, three typed questions.
	_gs.load_era("pharaonic")
	var scene: Node = (load("res://scenes/eras/pharaonic.tscn") as PackedScene).instantiate()
	scene.era_id = "pharaonic"
	get_tree().root.add_child(scene)
	await _frames(10)
	# The URL goes in through ZAMAN_BACKEND, as on a real desktop launch, so the client's own first probe
	# already talks to the right place. "none" = the web build with no backend configured.
	OS.set_environment("ZAMAN_BACKEND", "http://127.0.0.1:8029" if backend in ["none", ""] else backend)
	var client := AIClient.new()
	scene.add_child(client)
	if backend == "none":
		client.base_url = ""
	scene.router.remote = client.talk
	scene.router.went_offline.connect(client.probe)
	await _wait_ms(3500)  # the /health probe's own timeout is 3 s
	res["online_after_probe"] = _gs.online
	_apply_asset_fault(scene)
	_measuring = true
	var t_fault := Time.get_ticks_msec()
	var npc_id := _first_npc(scene)
	var it: Interactable = scene._find_interactable("npc", npc_id)
	if it != null:
		scene._interact(it)
	await _frames(5)
	var turns := []
	for q: String in QUESTIONS:
		var dlg: DialoguePanel = scene.dialogue
		dlg.input.text = q
		var t0 := Time.get_ticks_msec()
		dlg._send()
		while dlg.thinking and Time.get_ticks_msec() - t0 < 30000:
			await get_tree().process_frame
		var ttf := Time.get_ticks_msec() - t0
		var tr: Dictionary = scene.router.last_trace
		turns.append({
			"q": q, "ttf_ms": ttf, "source": str(scene.last_reply.get("source", "?")),
			"layer": str(tr.get("layer", "")), "offline_reason": str(tr.get("offline_reason", "")),
			"say": str(scene.last_reply.get("say", "")).substr(0, 60),
			"got_text": str(scene.last_reply.get("say", "")).strip_edges() != "",
		})
		await _wait_ms(1500)  # typewriter + a reading pause
		_scan_ui(scene, "dialogue")
	# Keep the scene running (music, ambience, probes) until the window after the fault has passed.
	while Time.get_ticks_msec() - t_fault < int(window_s * 1000.0):
		await _wait_ms(500)
		_scan_ui(scene, "idle")
	_measuring = false
	scene.queue_free()
	await _frames(2)
	var frames := Array(_frames_ms)
	frames.sort()
	var over := frames.filter(func(f: float) -> bool: return f > FRAME_LIMIT_MS)
	var ttfs := turns.map(func(t: Dictionary) -> int: return int(t["ttf_ms"]))
	res.merge({
		"window_s": window_s, "frames": frames.size(),
		"frame_max_ms": snappedf(frames[-1], 0.1) if not frames.is_empty() else -1.0,
		"frame_p99_ms": snappedf(frames[int(frames.size() * 0.99)], 0.1) if not frames.is_empty() else -1.0,
		"frames_over_50ms": over.size(), "turns": turns, "ttf_max_ms": ttfs.max() if not ttfs.is_empty() else -1,
		"visible_errors": _visible_errors, "popups": _popups, "sounds": _sounds,
		"voice_overlap_ms": snappedf(_voice_overlap_ms, 1.0), "music_gap_worst_ms": snappedf(_music_gap_worst, 1.0),
		"slot_summaries": summaries, "notes": _notes, "total_s": (Time.get_ticks_msec() - t_start) / 1000.0,
	})
	var all_text := turns.all(func(t: Dictionary) -> bool: return t["got_text"])
	res["playable"] = all_text and turns.size() == QUESTIONS.size()
	res["ok"] = res["playable"] and _visible_errors.is_empty() and _popups.is_empty() \
		and over.is_empty() and int(res["ttf_max_ms"]) <= 8000 and _voice_overlap_ms <= 0.0 and _music_gap_worst <= 1000.0
	_restore_user_files()
	var f := FileAccess.open(out_path, FileAccess.WRITE)
	f.store_string(JSON.stringify(res, "  "))
	f.close()
	print("CHAOS %s ok=%s ttf_max=%s frame_max=%s" % [row, res["ok"], res["ttf_max_ms"], res["frame_max_ms"]])
	get_tree().quit(0)


func _reset_run_state() -> void:
	_gs.online = false
	_gs.offline_mode = false
	_gs.current_era = ""


func _first_npc(scene: Node) -> String:
	for c: Node in scene.world.get_children():
		if c is Interactable and c.kind == "npc":
			return c.target_id
	var npcs: Array = _gs.engine.case_data.get("npcs", [])
	return str(npcs[0]["id"]) if not npcs.is_empty() else ""


# ---- faults -------------------------------------------------------------------------------------

func _apply_file_fault() -> void:
	match row:
		"corrupt_save":
			_write("user://save.json", "{\"fragments\": 5, \"traces\": \"x\", \"items\": [1], \"timeline\": [3, {\"era\": \"a\"}], \"offline_mode\": \"yes\", \"echo_flags\": {}, \"visited_eras\": [null, 7]}")
			_write("user://save_2.json", "{\"fragments\": [\"pharaonic\"], \"traces\": [")  # cut off mid-write
			var junk := FileAccess.open("user://save_3.json", FileAccess.WRITE)
			junk.store_buffer(PackedByteArray([0, 255, 254, 123, 34, 0, 13, 10]))
			junk.close()
			_write("user://prefs.json", "{\"difficulty\": 3, \"text_scale\": [], \"tutorial_done\": \"no\"}")
			_write("user://audio.json", "{\"music\": \"loud\", \"sfx\": [], \"voice\": {}, \"muted\": 1}")
			_write("user://quality.cfg", "[quality]\nlevel=[1,2]\nby_user=\"x\"\n")
			_notes.append("save slots 1-3, prefs, audio and quality files damaged three different ways")
		"settings_deleted":
			for p: String in ["user://prefs.json", "user://audio.json", "user://quality.cfg"]:
				DirAccess.remove_absolute(p)
			_notes.append("prefs.json, audio.json, quality.cfg deleted")
		"first_launch":
			for p: String in USER_FILES:
				DirAccess.remove_absolute(p)
			_notes.append("every user:// profile file removed")


func _apply_asset_fault(scene: Node) -> void:
	match row:
		"missing_audio":
			_snd.play_music("chaos_missing_track")
			_snd.play_sfx("chaos_missing_sfx")
			var spoke: bool = _snd.play_voice("سطر مالوش ملف صوت أبدا")
			NpcVoice.play(scene, "chaos_nobody", "g1")
			_notes.append("missing music/sfx/voice requested; voice started=%s; music still playing=%s" % [spoke, _snd._music.playing])
		"missing_image":
			var tex: Variant = PortraitArt.texture_for("chaos_nobody", "calm")
			_notes.append("portrait for an unknown NPC -> %s" % ("null (drawn placeholder)" if tex == null else "texture"))
			var p := "res://assets/portraits/chaos_missing.png"
			_notes.append("ResourceLoader.exists(missing image)=%s (every image load is guarded)" % ResourceLoader.exists(p))


func _write(path: String, text: String) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(text)
	f.close()


func _backup_user_files() -> void:
	for p: String in USER_FILES:
		if FileAccess.file_exists(p):
			_backup[p] = FileAccess.get_file_as_bytes(p)


func _restore_user_files() -> void:
	for p: String in USER_FILES:
		if _backup.has(p):
			var f := FileAccess.open(p, FileAccess.WRITE)
			f.store_buffer(_backup[p])
			f.close()
		elif FileAccess.file_exists(p):
			DirAccess.remove_absolute(p)


# ---- observers ----------------------------------------------------------------------------------

func _scan_ui(node: Node, where: String) -> void:
	for w: Node in get_tree().root.find_children("*", "Window", true, false):
		if w != get_tree().root and (w as Window).visible:
			_add_once(_popups, "%s: %s" % [where, w.name])
	for n: Node in node.find_children("*", "Control", true, false):
		var c := n as Control
		if not c.is_visible_in_tree():
			continue
		var text := ""
		if c is Label:
			text = (c as Label).text
		elif c is RichTextLabel:
			text = (c as RichTextLabel).get_parsed_text()
		elif c is Button:
			text = (c as Button).text
		var low := text.to_lower()
		for w: String in ERROR_WORDS:
			if _has_word(low, w):
				_add_once(_visible_errors, "%s: %s" % [where, text.substr(0, 80)])
				break


## Latin words must stand alone ("null" inside a longer word is not an error message).
static func _has_word(low: String, w: String) -> bool:
	var i := low.find(w)
	while i >= 0:
		var before := low[i - 1] if i > 0 else " "
		var j := i + w.length()
		var after := low[j] if j < low.length() else " "
		if not (_is_latin(before) or _is_latin(after)):
			return true
		i = low.find(w, i + 1)
	return false


static func _is_latin(ch: String) -> bool:
	return (ch >= "a" and ch <= "z") or (ch >= "0" and ch <= "9")


func _add_once(arr: Array, s: String) -> void:
	if s not in arr:
		arr.append(s)


func _watch_audio(ms: float) -> void:
	var voices := 0
	for n in get_tree().get_nodes_in_group(VoiceGate.GROUP):
		if n is AudioStreamPlayer and (n as AudioStreamPlayer).playing and (n as AudioStreamPlayer).volume_db > -40.0:
			voices += 1
	# a fade-out under the next voice is a cross-fade; only two voices together for 250 ms+ is overlap
	_overlap_run_ms = _overlap_run_ms + ms if voices > 1 else 0.0
	if _overlap_run_ms > 250.0:
		_voice_overlap_ms += ms
	var music_wanted: bool = _snd.current_music != "" and _snd._stream("music_" + _snd.current_music) != null
	if music_wanted and not (_snd._music.playing or _snd._music_old.playing):
		_music_gap_ms += ms
		_music_gap_worst = maxf(_music_gap_worst, _music_gap_ms)
	else:
		_music_gap_ms = 0.0
	var label := "music:%s=%s" % [_snd.current_music, "playing" if _snd._music.playing else "silent"]
	if not _sounds.has(label) and _sounds.size() < 12:
		_sounds.append(label)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _wait_ms(ms: int) -> void:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < ms:
		await get_tree().process_frame
