class_name VoiceGate
extends RefCounted
## One voice at a time. The game has four independent voice players (Sound voice-over, intro tour,
## NPC lines, tutorial narrator). Without a gate they overlap into garbled speech with an echo feel.
## Every voice player joins group "zaman_voice"; whoever starts speaking silences the others.

const GROUP := "zaman_voice"
static var _hooked := false
static var _limited := false


## Music + 3 ambience layers + voice + sfx all sum on Master with no headroom and clipped (flat-factor
## 22 in a capture, heard as distortion). A hard limiter on Master keeps the sum under -1.5 dB.
static func ensure_limiter() -> void:
	if _limited:
		return
	_limited = true
	if OS.has_feature("web"):  # web plays samples without bus effects; adding one at run time broke web audio
		return
	var idx := AudioServer.get_bus_index("Master")
	if idx < 0:
		return
	for i in AudioServer.get_bus_effect_count(idx):
		if AudioServer.get_bus_effect(idx, i) is AudioEffectHardLimiter:
			return
	var lim := AudioEffectHardLimiter.new()
	lim.pre_gain_db = -5.0
	lim.ceiling_db = -1.5
	AudioServer.add_bus_effect(idx, lim)


## Call right before player.play(): registers the player and stops every other voice.
static func claim(player: AudioStreamPlayer) -> void:
	if player == null or not player.is_inside_tree():
		return
	ensure_limiter()
	var tree := player.get_tree()
	if not player.is_in_group(GROUP):
		player.add_to_group(GROUP)
	_hook(tree)
	for n in tree.get_nodes_in_group(GROUP):
		if n != player and n is AudioStreamPlayer:
			fade_stop(n as AudioStreamPlayer)
	var snd := tree.root.get_node_or_null("Sound")
	if snd != null:
		var sv = snd.get("_voice")
		if sv is AudioStreamPlayer and sv != player and (sv as AudioStreamPlayer).playing:
			fade_stop(sv as AudioStreamPlayer)


## Sound.play_voice announces itself with voice_started: silence the group players then.
static func _hook(tree: SceneTree) -> void:
	if _hooked:
		return
	var snd := tree.root.get_node_or_null("Sound")
	if snd == null or not snd.has_signal("voice_started"):
		return
	_hooked = true
	# V12.7: Sound.play_voice now claims and shapes its own player; shaping it again here read the mid-fade
	# volume as the target and could leave the line near-silent.
	snd.connect("voice_started", func(_t: String) -> void:
		for n in tree.get_nodes_in_group(GROUP):
			if n is AudioStreamPlayer:
				fade_stop(n as AudioStreamPlayer)
	)


const FADE_IN := 0.12
const FADE_OUT := 0.22
const DUCK_DB := -9.0
const DUCK_BUS := "VoiceDuck"
const RELEASE_HOLD := 0.35
static var _duck_token := 0


## Smooth start and end for a voice line: call right after player.play(). Fades in over 0.12 s, fades the last
## 0.22 s out (no pop at the start, no cut-off at the end) and ducks music/ambience under the speech.
static func shape(player: AudioStreamPlayer) -> void:
	if player == null or not player.is_inside_tree() or player.stream == null:
		return
	var tree := player.get_tree()
	_kill(player)
	var target: float = player.volume_db
	# V12.7: per-clip loudness correction (tools/audio/loudness.py -> data/audio_levels.json)
	var snd := tree.root.get_node_or_null("Sound")
	if snd != null and snd.has_method("clip_gain_db") and target > -79.0:
		target += float(snd.call("clip_gain_db", player.stream))
	player.set_meta("vg_target", target)
	player.volume_db = -50.0
	var length: float = maxf(player.stream.get_length(), 0.0)
	var tw := player.create_tween()  # dies with the player
	player.set_meta("vg_tw", tw)
	tw.tween_property(player, "volume_db", target, FADE_IN)
	if length > FADE_IN + FADE_OUT:
		tw.tween_interval(length - FADE_IN - FADE_OUT)
		tw.tween_property(player, "volume_db", -50.0, FADE_OUT)
	tw.tween_callback(func() -> void:
		if is_instance_valid(player):
			player.stop()
			player.volume_db = target
	)
	_duck(tree, true, 0.0)
	# release a little after the line: back-to-back lines (intro, 0.5 s gaps) keep the bed down instead of pumping
	_duck(tree, false, maxf(length + RELEASE_HOLD, 0.2))


## Fade a playing voice out in 0.15 s instead of cutting it.
static func fade_stop(player: AudioStreamPlayer) -> void:
	if player == null or not player.is_inside_tree() or not player.playing:
		return
	_kill(player)
	var target: float = float(player.get_meta("vg_target", player.volume_db))
	if player.volume_db < -45.0:
		player.stop()
		player.volume_db = target
		return
	var tw := player.create_tween()
	player.set_meta("vg_tw", tw)
	tw.tween_property(player, "volume_db", -50.0, 0.15)
	tw.tween_callback(func() -> void:
		if is_instance_valid(player):
			player.stop()
			player.volume_db = target
	)


static func _kill(player: AudioStreamPlayer) -> void:
	if not player.has_meta("vg_tw"):
		return
	var old = player.get_meta("vg_tw")
	if old is Tween and (old as Tween).is_valid():
		(old as Tween).kill()


## Music, ambience layers go to a "VoiceDuck" bus (child of Master) that dips while anyone speaks.
static func _duck(tree: SceneTree, on: bool, delay: float) -> void:
	var idx := AudioServer.get_bus_index(DUCK_BUS)
	if idx < 0:
		AudioServer.add_bus()
		idx = AudioServer.bus_count - 1
		AudioServer.set_bus_name(idx, DUCK_BUS)
		AudioServer.set_bus_send(idx, "Master")
	if on:
		_duck_token += 1
		var snd := tree.root.get_node_or_null("Sound")
		if snd != null:
			for key in ["_music", "_music_old"]:
				var p = snd.get(key)
				if p is AudioStreamPlayer and (p as AudioStreamPlayer).bus != DUCK_BUS:
					(p as AudioStreamPlayer).bus = DUCK_BUS
			var amb = snd.get("_amb")
			if amb is Dictionary:
				for p in (amb as Dictionary).values():
					if p is AudioStreamPlayer and (p as AudioStreamPlayer).bus != DUCK_BUS:
						(p as AudioStreamPlayer).bus = DUCK_BUS
		_ramp_bus(tree, idx, DUCK_DB, 0.25)
		return
	var token := _duck_token
	tree.create_timer(delay).timeout.connect(func() -> void:
		if token == _duck_token:
			_ramp_bus(tree, idx, 0.0, 0.7)
	)


## V17.3: duck the bed for `secs` for a voice that does not play through an AudioStreamPlayer (device TTS).
static func duck_for(tree: SceneTree, secs: float) -> void:
	if tree == null:
		return
	_duck(tree, true, 0.0)
	_duck(tree, false, maxf(secs + RELEASE_HOLD, 0.2))


## Bring music/ambience back now (a skipped line must not leave the bed ducked until its scheduled release).
static func release_duck(tree: SceneTree) -> void:
	var idx := AudioServer.get_bus_index(DUCK_BUS)
	if idx < 0 or tree == null:
		return
	_duck_token += 1
	_ramp_bus(tree, idx, 0.0, 0.4)


static func _ramp_bus(tree: SceneTree, idx: int, to_db: float, secs: float) -> void:
	var from_db := AudioServer.get_bus_volume_db(idx)
	var tw := tree.create_tween()
	tw.tween_method(func(v: float) -> void: AudioServer.set_bus_volume_db(idx, v), from_db, to_db, secs)
