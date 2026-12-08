extends SceneTree
## V12.7: decode every game audio file through Godot's own importer/decoder to plain 16-bit WAV so
## tools/audio/loudness.py can measure what the player actually hears (ogg included; no ffmpeg needed).
## Run: godot --headless --path game -s res://../tools/audio/decode_audio.gd -- <out_dir>
## Writes <out_dir>/<relative path with / -> __>.wav, 44.1 kHz stereo (mix_audio resamples).

const ROOTS: Array[String] = ["res://assets/audio/"]
const EXTS: Array[String] = ["ogg", "wav", "mp3"]
const RATE := 44100
const MAX_SECS := 240.0


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var out_dir: String = args[0] if args.size() > 0 else "user://decoded"
	DirAccess.make_dir_recursive_absolute(out_dir)
	var files: Array[String] = []
	for r in ROOTS:
		_walk(r, files)
	var n := 0
	for path in files:
		var s: AudioStream = load(path)
		if s == null:
			print("SKIP ", path)
			continue
		if s is AudioStreamWAV:
			(s as AudioStreamWAV).loop_mode = AudioStreamWAV.LOOP_DISABLED
		elif "loop" in s:
			s.set("loop", false)
		var pb := s.instantiate_playback()
		if pb == null or not pb.has_method("mix_audio"):
			print("NOMIX ", path)
			continue
		pb.start(0.0)
		var frames := mini(int(minf(s.get_length(), MAX_SECS) * RATE), int(MAX_SECS * RATE))
		var out := PackedByteArray()
		out.resize(frames * 4)
		var done := 0
		# mix_audio mixes at the output rate of the AudioServer; the dummy driver runs at 44100
		while done < frames and pb.is_playing():
			var want := mini(4096, frames - done)
			var chunk: PackedVector2Array = pb.mix_audio(1.0, want)
			for i in chunk.size():
				var v := chunk[i]
				out.encode_s16((done + i) * 4, clampi(int(v.x * 32767.0), -32768, 32767))
				out.encode_s16((done + i) * 4 + 2, clampi(int(v.y * 32767.0), -32768, 32767))
			done += chunk.size()
			if chunk.size() == 0:
				break
		out.resize(done * 4)
		var name := path.trim_prefix("res://assets/audio/").replace("/", "__").get_basename() + "." + path.get_extension() + ".wav"
		_write_wav(out_dir.path_join(name), out)
		n += 1
	print("DECODED ", n, " of ", files.size(), " mix_rate ", AudioServer.get_mix_rate())
	quit()


func _walk(dir: String, files: Array[String]) -> void:
	var d := DirAccess.open(dir)
	if d == null:
		return
	for f in d.get_files():
		if f.get_extension() in EXTS:
			files.append(dir.path_join(f))
	for sub in d.get_directories():
		_walk(dir.path_join(sub), files)


func _write_wav(path: String, pcm: PackedByteArray) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return
	f.store_buffer("RIFF".to_ascii_buffer())
	f.store_32(36 + pcm.size())
	f.store_buffer("WAVEfmt ".to_ascii_buffer())
	f.store_32(16)
	f.store_16(1)
	f.store_16(2)
	f.store_32(RATE)
	f.store_32(RATE * 4)
	f.store_16(4)
	f.store_16(16)
	f.store_buffer("data".to_ascii_buffer())
	f.store_32(pcm.size())
	f.store_buffer(pcm)
