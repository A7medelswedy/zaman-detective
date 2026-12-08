extends Control
## QA-only preview: renders the Settings panel standalone for screenshot audits.


func _ready() -> void:
	var s := Settings.new()
	add_child(s)
	s.open()
