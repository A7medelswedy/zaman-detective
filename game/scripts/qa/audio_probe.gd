extends Node
## V14.2: drives the real game (title -> intro -> era -> hub -> era) and measures what actually reaches the
## audio buses. One "[AUDIO-PROBE]" line per phase; exit code 1 if a phase is silent or a bus is muted.
## Run through tools/qa/audio_probe.ps1 (windowed, temporary profile).

const SILENT_DB := -60.0

var _main: Node
var _failed := 0


func _ready() -> void:
	print("[AUDIO-PROBE] profile=%s settings_file=%s" % [
		OS.get_user_data_dir(), FileAccess.get_file_as_string(Sound.CFG_PATH).left(200)])
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	add_child(_main)
	print("[AUDIO-PROBE] driver=%s device=%s rate=%d settings: muted=%s music=%.2f sfx=%.2f voice=%.2f amb=%.2f" % [
		AudioServer.get_driver_name(), AudioServer.output_device, int(AudioServer.get_mix_rate()),
		Sound.muted, Sound.music_volume, Sound.sfx_volume, Sound.voice_volume, Sound.ambience_volume])
	_run()


func _run() -> void:
	await _phase("title", 4.0)
	var title: Node = _main.get("current_scene")
	title.emit_signal("new_game")
	await _phase("intro", 4.0)
	(_main.get("current_scene") as ClockRoomIntro).skip_all()
	await _phase("era_prehistoric", 8.0)
	_main.call("_show_hub")
	await _phase("hub", 4.0)
	# two quick travels: a cross-fade started while the previous one is still running must not end in silence
	_main.call("_swap_era", "pharaonic")
	await get_tree().create_timer(0.3).timeout
	_main.call("_swap_era", "fatimid")
	await _phase("era_after_quick_travel", 6.0)
	print("[AUDIO-PROBE] result=%s failed_phases=%d" % ["FAIL" if _failed > 0 else "PASS", _failed])
	get_tree().quit(1 if _failed > 0 else 0)


## Waits, then measures the loudest Master peak over the last 2 seconds.
func _phase(phase_name: String, secs: float) -> void:
	await get_tree().create_timer(maxf(secs - 2.0, 0.1)).timeout
	var peak := -200.0
	var until := Time.get_ticks_msec() + 2000
	while Time.get_ticks_msec() < until:
		await get_tree().process_frame
		peak = maxf(peak, AudioServer.get_bus_peak_volume_left_db(0, 0))
	var playing: Array[String] = []
	for n: Node in get_tree().root.find_children("*", "AudioStreamPlayer", true, false):
		var p := n as AudioStreamPlayer
		if p.playing and p.stream != null:
			playing.append("%s@%ddB/%s" % [p.stream.resource_path.get_file(), roundi(p.volume_db), p.bus])
	var buses: Array[String] = []
	var muted_bus := false
	for i in AudioServer.bus_count:
		muted_bus = muted_bus or AudioServer.is_bus_mute(i)
		buses.append("%s=%ddB%s" % [AudioServer.get_bus_name(i), roundi(AudioServer.get_bus_volume_db(i)),
			"(MUTED)" if AudioServer.is_bus_mute(i) else ""])
	var ok := peak > SILENT_DB and not playing.is_empty() and not muted_bus
	if not ok:
		_failed += 1
	print("[AUDIO-PROBE] %s %s peak=%.1fdB buses=[%s] playing=%s" % [
		phase_name, "ok" if ok else "SILENT", peak, ", ".join(buses), str(playing)])
