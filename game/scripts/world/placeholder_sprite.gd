class_name PlaceholderSprite
extends Node2D
## Original placeholder art drawn with code (no external assets). Origin = feet,
## so y-sorting by position.y puts it correctly behind/in front of other props.

enum Kind { PLAYER, NPC, PROP }

@export var kind: Kind = Kind.PROP
@export var body_color: Color = Color("c2a477")
@export var highlight: bool = false:
	set(v):
		highlight = v
		queue_redraw()


## V8.8: optional vector-kit art. When set, PROP kind draws it (feet at origin, scaled to
## `tex_height` px tall) instead of the code-drawn box; null keeps the placeholder fallback.
var texture: Texture2D = null
var tex_height: float = 40.0


func _draw() -> void:
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.5))
	draw_circle(Vector2.ZERO, 7.0, Color(0, 0, 0, 0.3))  # shadow (squashed to an ellipse)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if kind == Kind.PROP and texture != null:
		var k := tex_height / float(texture.get_height())
		var sz := Vector2(texture.get_width(), texture.get_height()) * k
		draw_texture_rect(texture, Rect2(Vector2(-sz.x / 2.0, -sz.y), sz), false)
	elif kind == Kind.PROP:
		draw_rect(Rect2(-5, -8, 10, 8), body_color)
		draw_rect(Rect2(-5, -8, 10, 2), body_color.lightened(0.3))
	else:
		draw_rect(Rect2(-3, -12, 6, 12), body_color)
		draw_circle(Vector2(0, -15), 3.5, Color("e3b98f"))
		if kind == Kind.PLAYER:
			draw_rect(Rect2(-3, -19, 6, 2), Color("1f4e8c"))  # headband
	if highlight:
		draw_arc(Vector2(0, -6), 11.0, 0.0, TAU, 20, Color("f3e6c4"), 1.0)
