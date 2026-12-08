class_name QualityAuto
extends RefCounted
## V14.1: picks the graphics level from the measured frame rate and remembers it.
## First launch: start balanced and benchmark for a few seconds. Whenever the frame rate then
## stays under the limit for 3 seconds: step down to LOW, and from LOW ask for the 2D fallback
## (`wants_2d`, V10.2). A level the player chose with F10 is never overridden.

const PATH := "user://quality.cfg"
const WARMUP := 2.0       # shader compilation and loading hitches are not the machine's speed
const BUCKET := 1.0       # fps is sampled per second...
const SLOW_BUCKETS := 3   # ...and must stay slow this long, so one loading hiccup never counts
const BENCH_FPS := 50.0   # first benchmark: below this the balanced level is too heavy
const SLOW_FPS := 40.0    # later safety net

var level := EraLook.WEB
var by_user := false
var benchmarked := false
var path := PATH
var _t := 0.0
var _frames := 0
var _warm := 0.0
var _slow := 0
var _sampled := 0
var wants_2d := false     # never saved: the next launch tries 3D again


func load_saved() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(path) != OK:
		return
	var lv: Variant = cfg.get_value("quality", "level", EraLook.WEB)  # V17.4: a damaged file keeps defaults
	level = clampi(int(lv) if (lv is int or lv is float) else EraLook.WEB, EraLook.LOW, EraLook.HIGH)
	var bu: Variant = cfg.get_value("quality", "by_user", false)
	by_user = bu if bu is bool else false
	benchmarked = true


func save() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("quality", "level", level)
	cfg.set_value("quality", "by_user", by_user)
	cfg.save(path)


## Feed one rendered frame. Returns true when the level changed or `wants_2d` was just set.
func tick(delta: float) -> bool:
	if by_user or wants_2d:
		return false
	if _warm < WARMUP:
		_warm += delta
		return false
	_t += delta
	_frames += 1
	if _t < BUCKET - 0.001:
		return false
	var fps := _frames / _t
	_t = 0.0
	_frames = 0
	var limit := SLOW_FPS if benchmarked else BENCH_FPS
	_slow = _slow + 1 if fps < limit else 0
	_sampled += 1
	if _slow >= SLOW_BUCKETS:
		_slow = 0
		_warm = 0.0   # let the new settings settle before judging them
		benchmarked = true
		if level > EraLook.LOW:
			level = EraLook.LOW
			save()
		else:
			wants_2d = true
		return true
	if _slow == 0 and _sampled >= SLOW_BUCKETS and not benchmarked:
		benchmarked = true
		save()
	return false


## F10: HIGH -> balanced -> LOW -> HIGH (the browser has no HIGH).
func cycle(top: int) -> int:
	level = top if level == EraLook.LOW else level - 1
	by_user = true
	benchmarked = true
	save()
	return level
