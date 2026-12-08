extends Control
## QA-only preview: the drawn opening at one phase (ZAMAN_INTRO_PHASE, default 2) for screenshot audits.


func _ready() -> void:
	var s := IntroScene.new()
	s.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(s)
	s.set_phase(int(OS.get_environment("ZAMAN_INTRO_PHASE")) if OS.has_environment("ZAMAN_INTRO_PHASE") else 2)
