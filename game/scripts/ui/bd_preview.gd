extends Control
## QA only: show one illustrated backdrop raw, full screen. ZAMAN_BD_LOC=workers_fire
func _ready() -> void:
	size = Vector2(640, 360)
	var bid := OS.get_environment("ZAMAN_BD_LOC")
	if bid == "":
		bid = "workers_fire"
	var tex := IllustratedScene.backdrop_for("pharaonic", bid)
	var bg := TextureRect.new()
	bg.texture = tex
	bg.expand_mode = TextureRect.EXPAND_KEEP_SIZE
	bg.stretch_mode = TextureRect.STRETCH_SCALE
	var ts := tex.get_size()
	bg.scale = Vector2(size.x / ts.x, size.y / ts.y)
	add_child(bg)
	print("BD_PREVIEW texture=", tex, " size=", tex.get_size() if tex else Vector2.ZERO)
