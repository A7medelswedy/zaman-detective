class_name EvidenceBoard
extends RefCounted
## V3.7 Evidence Board model: nodes (clues, items, recorded statements) auto-linked from data
## (item -> clue it grants, clue -> lie it contradicts). The player may rearrange node positions;
## layout is the only thing the player owns, the links are always derived from data.

var positions: Dictionary = {}  # node id -> Vector2 (player-moved)


## Returns {nodes: [{id, kind, label, pos}], links: [{from, to, broken}]}.
func build(engine: CaseEngine, items: ItemEngine) -> Dictionary:
	var nodes: Array = []
	var links: Array = []
	var col_x := {"item": 20.0, "clue": 200.0, "lie": 400.0}
	var rows := {"item": 0, "clue": 0, "lie": 0}
	for iid in items.inventory:
		var cid := items.clue_of(iid)
		_add(nodes, rows, col_x, "i:" + iid, "item", str(items.item(iid).get("name_ar", iid)))
		if cid != "" and engine.owned_clues.has(cid):
			links.append({"from": "i:" + iid, "to": "c:" + cid, "broken": false})
	for cid in engine.owned_clues:
		_add(nodes, rows, col_x, "c:" + cid, "clue", str(engine.get_clue(cid).get("text", cid)))
	for s: Dictionary in engine.recorded_statements:
		var lid: String = s["lie_id"]
		_add(nodes, rows, col_x, "l:" + lid, "lie", str(engine.get_lie(lid).get("false_statement", lid)))
		for cid in engine.owned_clues:
			if lid in engine.get_clue(cid).get("contradicts", []):
				links.append({"from": "c:" + cid, "to": "l:" + lid, "broken": lid in engine.broken_lies})
	return {"nodes": nodes, "links": links}


func _add(nodes: Array, rows: Dictionary, col_x: Dictionary, id: String, kind: String, label: String) -> void:
	for n: Dictionary in nodes:
		if n["id"] == id:
			return
	var default_pos := Vector2(col_x[kind], 20.0 + 48.0 * rows[kind])
	rows[kind] += 1
	nodes.append({"id": id, "kind": kind, "label": label, "pos": positions.get(id, default_pos)})


func move(id: String, pos: Vector2) -> void:
	positions[id] = pos


func to_dict() -> Dictionary:
	var out := {}
	for k: String in positions:
		out[k] = [positions[k].x, positions[k].y]
	return out


func from_dict(d: Dictionary) -> void:
	positions.clear()
	for k: Variant in d:  # V17.4: skip damaged entries
		var p: Array = SaveSafe.arr(d[k])
		if k is String and p.size() >= 2 and (p[0] is float or p[0] is int) and (p[1] is float or p[1] is int):
			positions[k] = Vector2(p[0], p[1])
