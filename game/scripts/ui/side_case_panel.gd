class_name SideCasePanel
extends PanelContainer
## V4.4 playable UI for side cases: pick one answer per unsolved case. Logic lives in SideCases.

signal solved_case(id: String)
signal closed

var box: VBoxContainer
var status: Label


func _init() -> void:
	visible = false
	custom_minimum_size = Vector2(500, 300)
	var outer := VBoxContainer.new()
	add_child(outer)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(480, 250)
	outer.add_child(scroll)
	box = VBoxContainer.new()
	box.layout_direction = Control.LAYOUT_DIRECTION_RTL
	scroll.add_child(box)
	status = Label.new()
	status.text_direction = Control.TEXT_DIRECTION_RTL
	outer.add_child(status)
	var close := Button.new()
	close.text = "قفل"
	close.pressed.connect(func() -> void:
		visible = false
		closed.emit())
	outer.add_child(close)


func open(era_id: String) -> void:
	for ch in box.get_children():
		ch.queue_free()
	for c in SideCases.cases_for_era(era_id):
		var title := Label.new()
		title.text_direction = Control.TEXT_DIRECTION_RTL
		var done: bool = GameState.side_cases.is_solved(c["id"])
		title.text = "%s%s\n%s" % [c["title"], " [+]" if done else "", c["premise"]]
		title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		title.custom_minimum_size = Vector2(460, 0)
		box.add_child(title)
		if done:
			continue
		var opts: Array = c["options"]
		for i in opts.size():
			var b := Button.new()
			b.text = str(opts[i])
			b.pressed.connect(_choose.bind(c["id"], i, era_id))
			box.add_child(b)
	visible = true


func _choose(id: String, idx: int, era_id: String) -> void:
	var ok := GameState.side_cases.solve(id, idx, GameState.rumors, GameState.timeline_manager)
	status.text = "إجابة صح! ثقة الفصيل زادت" if ok else "مش دي… فكّر تاني"
	if ok:
		solved_case.emit(id)
		open(era_id)
