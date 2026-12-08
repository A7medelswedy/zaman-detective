class_name Interactable
extends Node2D
## An object or NPC the player can interact with (E key). Adds itself to the
## "interactable" group so the era scene can find the nearest one.

@export_enum("object", "npc") var kind: String = "object"
@export var target_id: String = ""
@export var display_name: String = ""
@export var body_color: Color = Color("c2a477")

var sprite: Node2D  # CharacterSprite (npc) or PlaceholderSprite (object)


func _ready() -> void:
	add_to_group("interactable")
	if kind == "npc":
		sprite = CharacterSprite.new()
		sprite.body_color = body_color
		sprite.accent_color = body_color.darkened(0.5)
	else:
		sprite = PlaceholderSprite.new()
		sprite.kind = PlaceholderSprite.Kind.PROP
		sprite.body_color = body_color
	add_child(sprite)


func set_highlight(on: bool) -> void:
	sprite.highlight = on
