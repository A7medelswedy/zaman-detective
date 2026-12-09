extends Node
## Autoload "Sound": music (cross-faded), ambience layers, SFX and voice-over, persisted in user://audio.json.
## Ids: music "prehistoric|pharaonic|fatimid|hub", sfx "click|blip|clue|correct|wrong|objection|gavel",
## ambience layers "wind|river|fire|lanterns|crowd|market".
## Drop-in: any file in res://assets/audio/raw/ with the same base name (ogg/wav/mp3) overrides the
## synthesised one (see tools/import_raw_audio.py). Voice clips live in assets/audio/voice/voice_<sha1[:10] of text>.ogg|wav
## (see tools/gen_voice.py); a missing clip is silently skipped and the subtitle still shows.

signal voice_started(text: String)

const CFG_PATH := "user://audio.json"
const DIR := "res://assets/audio/"
const RAW_DIR := "res://assets/audio/raw/"
const VOICE_DIR := "res://assets/audio/voice/"
const EXTS: Array[String] = ["ogg", "wav", "mp3"]
const FADE_SECS := 1.2
const AMBIENCE: Dictionary = {
	"prehistoric": ["river", "wind", "fire"],
	"pharaonic": ["river", "wind", "crowd"],
	"fatimid": ["market", "lanterns", "crowd"],
	"hub": ["wind"],
}
# Location-specific ambience overrides (era -> location -> additional layers)
# These layers are ADDED to the era base ambience when in that location.
# V12.7: keys are the real location ids of game/data/eras/*.json map.locations (the old table used ids that no
# map had, so most locations never changed sound); test_audio_mix.gd checks every key exists.
const LOCATION_AMBIENCE: Dictionary = {
	"prehistoric": {
		"fire_pit": ["fire", "crowd"],
		"cave": ["fire"],
		"fish_rack": ["river"],
		"riverbank": ["river", "wind"],
		"hunting_ridge": ["wind"],
	},
	"pharaonic": {
		"workers_fire": ["fire", "crowd"],
		"scribe_tent": ["wind"],
		"pyramid_ramp": ["wind", "crowd"],
		"temple_corner": ["lanterns"],
		"nile_dock": ["river", "crowd"],
	},
	"fatimid": {
		"spice_market": ["market", "crowd"],
		"qadi_court": ["crowd"],
		"waqf_house": ["lanterns"],
		"mosque_corner": ["lanterns", "crowd"],
		"river_dock": ["river", "crowd"],
	},
}
## Ground under the player's feet: footstep sound per era, with per-location exceptions (wood on the docks,
## stone on the ramp, temple and paved Cairo, soft earth/sand elsewhere). Files: raw/sfx_footstep_<surface>.ogg.
const ERA_SURFACE: Dictionary = {"prehistoric": "grass", "pharaonic": "grass", "fatimid": "concrete", "hub": "concrete"}
const LOCATION_SURFACE: Dictionary = {
	"nile_dock": "wood", "river_dock": "wood", "fish_rack": "wood",
	"pyramid_ramp": "concrete", "temple_corner": "concrete", "cave": "concrete",
}
const FOOTSTEP_DB := -7.0  # under UI sounds: steps are texture, not information
## A drop-in music/ambience file shorter than this is a one-shot, not a loop (the Kenney casino clips in raw/
## are 0.1-1.3 s and looped into a fast stutter); the long synthesised loop is used instead.
const MIN_LOOP_SECS := 8.0
const LEVELS_PATH := "res://data/audio_levels.json"

var music_volume: float = 0.6  # linear 0..1
var sfx_volume: float = 0.8
var voice_volume: float = 0.9
var ambience_volume: float = 0.5
var subtitles: bool = true
var muted: bool = false
var current_music: String = ""
var current_ambience: Array[String] = []
var cfg_path: String = CFG_PATH  # tests point this elsewhere so they never touch the player's settings
var _debug: Label

var _music: AudioStreamPlayer
var _music_old: AudioStreamPlayer
var _voice: AudioStreamPlayer
var _amb: Dictionary = {}  # layer id -> AudioStreamPlayer
var _sfx: Array[AudioStreamPlayer] = []
var _steps: Array[AudioStreamPlayer] = []
var _step_i := 0
var _cache: Dictionary = {}
var _levels: Dictionary = {}  # path under res://assets/audio/ -> gain dB (tools/audio/loudness.py)


func _ready() -> void:
	_music = AudioStreamPlayer.new()
	_music_old = AudioStreamPlayer.new()
	_voice = AudioStreamPlayer.new()
	# music and ambience live on the VoiceDuck bus from the start (default_bus_layout.tres): moving a playing
	# player to another bus, or adding a bus at run time, silenced the web build (sample playback)
	if AudioServer.get_bus_index(VoiceGate.DUCK_BUS) >= 0:
		_music.bus = VoiceGate.DUCK_BUS
		_music_old.bus = VoiceGate.DUCK_BUS
	add_child(_music)
	add_child(_music_old)
	add_child(_voice)
	for i in 4:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_sfx.append(p)
	for i in 2:  # two alternating players so a step's tail is not cut by the next one
		var p := AudioStreamPlayer.new()
		add_child(p)
		_steps.append(p)
	_load_levels()
	_load_cfg()
	_apply()
	get_tree().node_added.connect(_on_node_added)


func _load_levels() -> void:
	if not FileAccess.file_exists(LEVELS_PATH):
		return
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(LEVELS_PATH))
	if d is Dictionary and d.get("gain_db") is Dictionary:
		_levels = d["gain_db"]


## Loudness correction for one clip (0 when the clip was not measured). Brings every clip of a category to
## the same loudness so a slider means the same thing for every line, loop and effect.
func clip_gain_db(s: AudioStream) -> float:
	if s == null or _levels.is_empty():
		return 0.0
	return float(_levels.get(s.resource_path.trim_prefix(DIR), 0.0))


## Every button in the game clicks (one place instead of a call in every screen). Opt out: group "no_click".
func _on_node_added(n: Node) -> void:
	if n is BaseButton and not n.has_meta("_snd_click"):  # a button re-entering the tree is connected once
		n.set_meta("_snd_click", true)
		var b := n as BaseButton
		b.pressed.connect(func() -> void:
			if is_instance_valid(b) and not b.is_in_group("no_click"):  # checked at click time, after _ready
				play_sfx("click"))


func _find(base: String, dirs: Array[String]) -> AudioStream:
	for d in dirs:
		for e in EXTS:
			var path := "%s%s.%s" % [d, base, e]
			if ResourceLoader.exists(path):
				return load(path)
	return null


func _stream(base: String) -> AudioStream:
	if _cache.has(base):
		return _cache[base]
	var s: AudioStream = _find(base, [RAW_DIR, DIR])
	if s != null and (base.begins_with("music_") or base.begins_with("amb_")) and s.get_length() < MIN_LOOP_SECS:
		var synth := _find(base, [DIR])
		if synth != null:
			s = synth
	_cache[base] = s
	return s


func _gain(p: AudioStreamPlayer) -> float:
	return float(p.get_meta("gain_db", 0.0))


func _db(linear: float, p: AudioStreamPlayer) -> float:
	var base := effective_db(linear)
	return base if base <= -79.0 else base + _gain(p)


func _loop(s: AudioStream) -> void:
	if s is AudioStreamWAV:
		var w := s as AudioStreamWAV
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_begin = 0
		w.loop_end = w.data.size() / 2  # 16-bit mono
	elif "loop" in s:
		s.set("loop", true)


func play_music(id: String) -> void:
	if id == current_music and _music.playing:
		return
	current_music = id
	var s := _stream("music_" + id)
	if s == null:
		return
	_loop(s)
	# cross-fade: old track fades out on its own player while the new one fades in
	var tmp := _music_old
	_music_old = _music
	_music = tmp
	_kill_fade(_music)  # a pending fade-out must not stop the player we are about to reuse
	_music.stream = s
	_music.set_meta("gain_db", clip_gain_db(s))
	_music.volume_db = -80.0
	_music.play()
	_fade(_music, _db(music_volume, _music))
	if _music_old.playing:
		_fade(_music_old, -80.0, true)


func stop_music() -> void:
	current_music = ""
	for p: AudioStreamPlayer in [_music, _music_old]:
		_kill_fade(p)
		p.stop()


func play_ambience(era_id: String) -> void:
	current_ambience = _base_layers(era_id)
	_set_layers(current_ambience)


func play_location_ambience(era_id: String, location_id: String) -> void:
	# Location layers are added to the era base in ONE pass, so a kept layer is never faded out
	current_ambience = _base_layers(era_id)
	var layers: Array[String] = current_ambience.duplicate()
	for l: String in LOCATION_AMBIENCE.get(era_id, {}).get(location_id, []):
		if l not in layers:
			layers.append(l)
	_set_layers(layers)


func stop_ambience() -> void:
	current_ambience = []
	for p: AudioStreamPlayer in _amb.values():
		_kill_fade(p)
		p.stop()


func _base_layers(era_id: String) -> Array[String]:
	var layers: Array[String] = []
	for l: String in AMBIENCE.get(era_id, []):
		layers.append(l)
	return layers


func _set_layers(layers: Array[String]) -> void:
	for id: String in _amb.keys():
		var old: AudioStreamPlayer = _amb[id]
		if id not in layers and old.playing:
			_fade(old, -80.0, true)
	for id in layers:
		var s := _stream("amb_" + id)
		if s == null:
			continue
		if not _amb.has(id):
			var p := AudioStreamPlayer.new()
			add_child(p)
			if AudioServer.get_bus_index(VoiceGate.DUCK_BUS) >= 0:
				p.bus = VoiceGate.DUCK_BUS
			_amb[id] = p
		var pl: AudioStreamPlayer = _amb[id]
		if not pl.playing:
			_loop(s)
			pl.stream = s
			pl.set_meta("gain_db", clip_gain_db(s))
			pl.volume_db = -80.0
			pl.play()
		_fade(pl, _db(ambience_volume, pl))


## One fade per player: starting a new one cancels the old one together with its delayed stop().
func _fade(p: AudioStreamPlayer, to_db: float, stop_after: bool = false) -> void:
	_kill_fade(p)
	p.set_meta("fading_out", stop_after)
	if not is_inside_tree():
		p.volume_db = to_db
		if stop_after:
			p.stop()
		return
	var tw := create_tween()
	p.set_meta("fade_tw", tw)
	tw.tween_property(p, "volume_db", to_db, FADE_SECS)
	if stop_after:
		tw.tween_callback(p.stop)


func _kill_fade(p: AudioStreamPlayer) -> void:
	var tw: Variant = p.get_meta("fade_tw") if p.has_meta("fade_tw") else null
	if tw is Tween and (tw as Tween).is_valid():
		(tw as Tween).kill()
	p.set_meta("fading_out", false)


func play_sfx(id: String) -> void:
	var s := _stream("sfx_" + id)
	if s == null or muted:
		return
	var pick: AudioStreamPlayer = _sfx[0]
	for p in _sfx:
		if not p.playing:
			pick = p
			break
	pick.stream = s
	pick.set_meta("gain_db", clip_gain_db(s))
	pick.volume_db = _db(sfx_volume, pick)
	pick.play()


## Surface under the player for footsteps: location exception first, then the era default.
static func surface_for(era_id: String, location_id: String) -> String:
	return str(LOCATION_SURFACE.get(location_id, ERA_SURFACE.get(era_id, "concrete")))


## One footstep on a surface ("grass" | "concrete" | "wood"); falls back to the generic step. Pitch and level
## vary a little per step so a walk does not sound like a machine.
func play_footstep(surface: String) -> void:
	if muted:
		return
	var s := _stream("sfx_footstep_" + surface)
	if s == null:
		s = _stream("sfx_step")
	if s == null:
		return
	_step_i = (_step_i + 1) % _steps.size()
	var p := _steps[_step_i]
	p.stream = s
	p.set_meta("gain_db", clip_gain_db(s) + FOOTSTEP_DB + randf_range(-1.5, 0.5))
	p.pitch_scale = randf_range(0.9, 1.1)
	p.volume_db = _db(sfx_volume, p)
	p.play()


## Id of the voice clip for a line of text (same hash tools/gen_voice.py uses).
static func voice_id(text: String) -> String:
	return "voice_" + text.strip_edges().sha1_text().left(10)


func has_voice(text: String) -> bool:
	return _voice_stream(text) != null


## V17.2: the clip for a line. Lines shown with a speaker label ("أمين الأرشيف: ...", hub and Clock Room) are
## voiced without the label, so the label-free text is tried when the full line has no clip.
func _voice_stream(text: String) -> AudioStream:
	var s := _find(voice_id(text), [VOICE_DIR])
	if s == null:
		var bare := spoken_text(text)
		if bare != text.strip_edges():
			s = _find(voice_id(bare), [VOICE_DIR])
	return s


## Text without a leading "speaker: " label (2-20 chars, same rule as tools/gen_free_audio.py spoken()).
static func spoken_text(text: String) -> String:
	var t := text.strip_edges()
	var i := t.find(": ")
	if i >= 2 and i <= 20 and t.left(i).find("\n") == -1:
		return t.substr(i + 2).strip_edges()
	return t


## Seconds of the recorded clip for a line (0 when it has none): UIs hold the subtitle at least this long.
func voice_length(text: String) -> float:
	var s := _voice_stream(text)
	return s.get_length() if s != null else 0.0


## Speak a line: plays the cached clip if present. Returns true when audio started.
## UIs show a subtitle when `subtitles` is on or no audio exists (see wants_subtitle).
## V12.7: claims the voice gate and shapes the clip itself (fade, ducking, loudness), so music ducks under the
## very first inner-voice line too (before, ducking only started after some other voice player had claimed).
func play_voice(text: String) -> bool:
	_last_voice = text
	voice_started.emit(text)
	var s := _voice_stream(text)
	if s == null or muted:
		return false
	_voice.stream = s
	_voice.volume_db = effective_db(voice_volume)
	VoiceGate.claim(_voice)
	_voice.play()
	VoiceGate.shape(_voice)
	return true


## V17.3: play a voice made at run time (cloud TTS, already loudness-normalised by the backend) through the same
## player and gate as recorded clips: one voice at a time, fade in/out, music and ambience ducked.
func play_voice_stream(s: AudioStream, text: String = "") -> bool:
	if s == null or muted:
		return false
	_last_voice = text
	voice_started.emit(text)
	_voice.stream = s
	_voice.volume_db = effective_db(voice_volume)
	VoiceGate.claim(_voice)
	_voice.play()
	VoiceGate.shape(_voice)
	return true


func last_voice_text() -> String:
	return _last_voice


func is_voice_playing() -> bool:
	return _voice != null and _voice.playing


var _seq_token := 0
var _last_voice := ""


## Speak several lines one after another (each starts 0.25 s after the previous clip ends). Before V12.7 the hub
## called play_voice in a loop and every line cut the previous one, so only the last line was heard.
func play_voices(lines: Array) -> void:
	_seq_token += 1
	var token := _seq_token
	for raw: Variant in lines:
		var line := str(raw).strip_edges()
		if line == "":
			continue
		if token != _seq_token or not is_inside_tree():
			return
		var started := play_voice(line)
		if started:
			await get_tree().create_timer(voice_length(line) + 0.25).timeout
			if _last_voice != line:  # someone else spoke meanwhile: the rest of this sequence is stale
				return


func stop_voice() -> void:
	_seq_token += 1
	VoiceGate.fade_stop(_voice)
	VoiceGate.release_duck(get_tree())


func wants_subtitle(text: String) -> bool:
	return subtitles or not has_voice(text)


func set_music_volume(v: float) -> void:
	music_volume = clampf(v, 0.0, 1.0)
	_apply()
	_save_cfg()


func set_sfx_volume(v: float) -> void:
	sfx_volume = clampf(v, 0.0, 1.0)
	_apply()
	_save_cfg()


func set_voice_volume(v: float) -> void:
	voice_volume = clampf(v, 0.0, 1.0)
	_apply()
	_save_cfg()


func set_ambience_volume(v: float) -> void:
	ambience_volume = clampf(v, 0.0, 1.0)
	_apply()
	_save_cfg()


func set_subtitles(on: bool) -> void:
	subtitles = on
	_save_cfg()


func set_muted(m: bool) -> void:
	muted = m
	_apply()
	_save_cfg()


func effective_db(linear: float) -> float:
	if muted or linear <= 0.001:
		return -80.0
	return linear_to_db(linear)


func _apply() -> void:
	if _music == null:
		return
	if not _music.get_meta("fading_out", false):
		_kill_fade(_music)
		_music.volume_db = _db(music_volume, _music)
	for p in _sfx:
		p.volume_db = _db(sfx_volume, p)
	_voice.volume_db = effective_db(voice_volume)
	for p: AudioStreamPlayer in _amb.values():
		if p.playing and not p.get_meta("fading_out", false):
			_kill_fade(p)
			p.volume_db = _db(ambience_volume, p)


## F3 audio line: players playing, bus levels and the saved settings that can silence the game.
func debug_line() -> String:
	var playing := 0
	for n: Node in get_tree().root.find_children("*", "AudioStreamPlayer", true, false):
		if (n as AudioStreamPlayer).playing:
			playing += 1
	var buses: Array[String] = []
	for i in AudioServer.bus_count:
		var peak := maxf(AudioServer.get_bus_peak_volume_left_db(i, 0), -99.0)
		buses.append("%s %ddB peak %d%s" % [AudioServer.get_bus_name(i), roundi(AudioServer.get_bus_volume_db(i)),
			roundi(peak), " MUTED" if AudioServer.is_bus_mute(i) else ""])
	return "audio %s | playing %d | %s | mute=%s music %d sfx %d amb %d voice %d" % [
		AudioServer.get_driver_name(), playing, " | ".join(buses), "ON" if muted else "off",
		roundi(music_volume * 100), roundi(sfx_volume * 100), roundi(ambience_volume * 100),
		roundi(voice_volume * 100)]


func _input(event: InputEvent) -> void:
	var k := event as InputEventKey
	if k != null and k.pressed and not k.echo and k.physical_keycode == KEY_F3:
		toggle_debug()


func toggle_debug() -> void:
	if _debug == null:
		var layer := CanvasLayer.new()
		layer.layer = 60
		layer.visible = false
		add_child(layer)
		_debug = Label.new()
		_debug.position = Vector2(4, 344)
		_debug.add_theme_font_size_override("font_size", 9)
		_debug.add_theme_color_override("font_color", Color("ffe9a8"))
		_debug.add_theme_color_override("font_outline_color", Color.BLACK)
		_debug.add_theme_constant_override("outline_size", 4)
		layer.add_child(_debug)
	var holder := _debug.get_parent() as CanvasLayer
	holder.visible = not holder.visible
	_debug.text = debug_line()


func _process(_delta: float) -> void:
	if _debug != null and (_debug.get_parent() as CanvasLayer).visible:
		_debug.text = debug_line()


func _save_cfg() -> void:
	var f := FileAccess.open(cfg_path, FileAccess.WRITE)
	if f:
		f.store_string(
			JSON.stringify(
				{
					"music": music_volume,
					"sfx": sfx_volume,
					"voice": voice_volume,
					"ambience": ambience_volume,
					"subtitles": subtitles,
					"muted": muted,
				}
			)
		)


func _load_cfg() -> void:
	if not FileAccess.file_exists(cfg_path):
		return
	var parsed: Variant = SaveSafe.parse(FileAccess.get_file_as_string(cfg_path))
	if parsed is Dictionary:
		music_volume = _vol(parsed, "music", music_volume)  # V17.4: damaged values keep the default
		sfx_volume = _vol(parsed, "sfx", sfx_volume)
		voice_volume = _vol(parsed, "voice", voice_volume)
		ambience_volume = _vol(parsed, "ambience", ambience_volume)
		subtitles = parsed.get("subtitles", true) if parsed.get("subtitles", true) is bool else true
		muted = parsed.get("muted", false) if parsed.get("muted", false) is bool else false


static func _vol(d: Dictionary, key: String, default: float) -> float:
	var v: Variant = d.get(key, default)
	return clampf(float(v), 0.0, 1.0) if (v is float or v is int) else default
