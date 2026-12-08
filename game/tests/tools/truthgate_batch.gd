extends SceneTree
## V16.5 eval helper (not a GUT test): runs the real client TruthGate, plus the router's fact-id check,
## over a labelled JSONL set written by backend/eval/eval_final.py, and writes one verdict per line.
## godot --headless --path game -s res://tests/tools/truthgate_batch.gd -- <in.jsonl> <out.jsonl>
## The game scripts are loaded at runtime (first frame), after the autoloads they depend on exist.


func _init() -> void:
	process_frame.connect(_run, CONNECT_ONE_SHOT)


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var fin := FileAccess.open(args[0], FileAccess.READ) if args.size() >= 2 else null
	var fout := FileAccess.open(args[1], FileAccess.WRITE) if args.size() >= 2 else null
	if fin == null or fout == null:
		push_error("usage: -- <in.jsonl> <out.jsonl>")
		quit(2)
		return
	var engine_script: GDScript = load("res://scripts/core/case_engine.gd")
	var gate_script: GDScript = load("res://scripts/ai/truth_gate.gd")
	var engines := {}
	var n := 0
	while not fin.eof_reached():
		var line := fin.get_line().strip_edges()
		if line == "":
			continue
		var r: Dictionary = JSON.parse_string(line)
		var era := str(r["era"])
		if not engines.has(era):
			var e = engine_script.new()
			e.load_era(engine_script.load_era_file("res://data/eras/%s.json" % era))
			engines[era] = e
		var eng = engines[era]
		var allowed: Array = r.get("allowed", [])
		var gate: String = gate_script.check(
			str(r["say"]), str(r["npc"]), eng, eng.forbidden_concepts, bool(r.get("reaction", false)), allowed
		)
		if gate == "":
			for fid in r.get("revealed", []):
				if not str(fid) in allowed:
					gate = "fact_not_allowed:%s" % fid
					break
		fout.store_line(JSON.stringify({"i": r["i"], "gate": gate}))
		n += 1
	fout.close()
	print("truthgate_batch: %d rows" % n)
	quit(0)
