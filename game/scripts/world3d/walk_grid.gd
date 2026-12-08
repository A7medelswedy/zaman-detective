class_name WalkGrid
extends RefCounted
## Which ground can the player actually walk to? A flood fill from the arrival point over the
## realm's circular obstacles. Used to keep every person and clue reachable (V14.4) and by the
## QA playthrough driver to find paths.

const CELL := 0.4
const BODY := 0.45  # same player radius as Realm3D._resolve

var _min: Vector2
var _w: int
var _h: int
var _parent: PackedInt32Array  # -1 = not reached; the start points to itself


func _init(obstacles: Array, bounds: Rect2, start: Vector2) -> void:
	_min = bounds.position
	_w = int(bounds.size.x / CELL) + 1
	_h = int(bounds.size.y / CELL) + 1
	var blocked := PackedByteArray()
	blocked.resize(_w * _h)
	for o: Array in obstacles:
		var c: Vector2 = o[0]
		var r: float = float(o[1]) + BODY
		var lo := _cell(c - Vector2(r, r))
		var hi := _cell(c + Vector2(r, r))
		for y in range(lo.y, hi.y + 1):
			for x in range(lo.x, hi.x + 1):
				if _pos(x, y).distance_to(c) < r:
					blocked[y * _w + x] = 1
	_parent.resize(_w * _h)
	_parent.fill(-1)
	var s := _cell(start)
	var first := s.y * _w + s.x
	_parent[first] = first
	var queue := PackedInt32Array([first])
	var head := 0
	while head < queue.size():
		var i := queue[head]
		head += 1
		var x := i % _w
		for n: int in [i - 1 if x > 0 else -1, i + 1 if x < _w - 1 else -1, i - _w, i + _w]:
			if n >= 0 and n < _parent.size() and _parent[n] == -1 and blocked[n] == 0:
				_parent[n] = i
				queue.append(n)


func _cell(p: Vector2) -> Vector2i:
	return Vector2i(clampi(roundi((p.x - _min.x) / CELL), 0, _w - 1), clampi(roundi((p.y - _min.y) / CELL), 0, _h - 1))


func _pos(x: int, y: int) -> Vector2:
	return _min + Vector2(x, y) * CELL


## Index of the reached cell nearest to p (searching the whole map only when nothing is close).
func _nearest(p: Vector2) -> int:
	var c := _cell(p)
	var best := -1
	var best_d := INF
	for radius: int in [8, maxi(_w, _h)]:
		for y in range(maxi(0, c.y - radius), mini(_h, c.y + radius + 1)):
			for x in range(maxi(0, c.x - radius), mini(_w, c.x + radius + 1)):
				var i := y * _w + x
				if _parent[i] == -1:
					continue
				var d := _pos(x, y).distance_squared_to(p)
				if d < best_d:
					best_d = d
					best = i
		if best != -1 and best_d <= (radius * CELL) * (radius * CELL):
			break
	return best


## p itself when the player can get within `reach` of it, else the nearest reachable ground.
func reachable(p: Vector2, reach: float) -> Vector2:
	var i := _nearest(p)
	var q := _pos(i % _w, i / _w)
	return p if q.distance_to(p) <= reach else q


## Way points from the arrival-connected ground near `from` to the ground near `to`.
func path(from: Vector2, to: Vector2) -> PackedVector2Array:
	var up_from: Array[int] = [_nearest(from)]
	while _parent[up_from[-1]] != up_from[-1]:
		up_from.append(_parent[up_from[-1]])
	var up_to: Array[int] = [_nearest(to)]
	while _parent[up_to[-1]] != up_to[-1]:
		up_to.append(_parent[up_to[-1]])
	# both walk back to the start of the tree: drop the part they share
	while up_from.size() > 1 and up_to.size() > 1 and up_from[-2] == up_to[-2]:
		up_from.pop_back()
		up_to.pop_back()
	up_to.pop_back()
	up_to.reverse()
	var out := PackedVector2Array()
	for i: int in up_from + up_to:
		out.append(_pos(i % _w, i / _w))
	return out
