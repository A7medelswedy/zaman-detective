extends Control
## QA-only preview: the finale screen with full-clear state (3 fragments) for screenshot audits.


func _ready() -> void:
	for era: String in ["prehistoric", "pharaonic", "fatimid"]:
		if not GameState.fragments.has(era):
			GameState.fragments.append(era)
	var f := FinaleScreen.new()
	add_child(f)
