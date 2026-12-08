class_name UIKit
extends RefCounted
## One shared look for every screen: an opaque, gold-bordered theme with an era-tinted skin.
## Build with UIKit.build_theme(era_id) and assign it to the root Window (UIKit.apply).
## Body text stays Cairo; titles use the "TitleLabel" theme type (Reem Kufi, OFL).

const BODY_FONT := "res://assets/fonts/Cairo.ttf"
const DISPLAY_FONT := "res://assets/fonts/ReemKufi.ttf"
const GOLD := Color("d9b45a")
const INK := Color("f3e7c9")

## Per-era skin: panel fill, border, accent. Keys are era ids; "" is the neutral hub skin.
const SKINS := {
	"": {"panel": "241b14", "edge": "d9b45a", "accent": "8a6a2c", "name": "neutral"},
	"hub": {"panel": "241b14", "edge": "d9b45a", "accent": "8a6a2c", "name": "neutral"},
	"prehistoric": {"panel": "2a2118", "edge": "c58b4e", "accent": "7a4a22", "name": "stone"},
	"pharaonic": {"panel": "2b2312", "edge": "e0b94a", "accent": "9a7420", "name": "papyrus"},
	"fatimid": {"panel": "1d2430", "edge": "c9b36a", "accent": "3f5a7a", "name": "parchment"},
}


## Small-text theme for dense panels (notebook, court, dialogue) so they fit 640x360 under the HUD.
static func compact_theme(px: int = 10) -> Theme:
	var t := Theme.new()
	t.default_font_size = px
	for type_name in ["Label", "Button", "OptionButton", "LineEdit", "CheckButton"]:
		t.set_font_size("font_size", type_name, px)
	for k in ["normal_font_size", "bold_font_size", "italics_font_size", "mono_font_size"]:
		t.set_font_size(k, "RichTextLabel", px)
	for type_name in ["Button", "OptionButton"]:
		for st in ["normal", "hover", "pressed", "disabled", "focus"]:
			t.set_stylebox(st, type_name, button_box("", st))
	t.set_color("font_color", "Button", INK)
	t.set_color("font_hover_color", "Button", Color("ffffff"))
	t.set_color("font_disabled_color", "Button", Color("8b8068"))
	return t


static func skin(era_id: String) -> Dictionary:
	return SKINS.get(era_id, SKINS[""])


## Opaque panel with a gold border; `inner` adds a second thin ornamental line.
## Era-aware: "" resolves to the active era; ornate era chrome (9-slice texture) when
## available and `inner` (thin bars pass inner=false and stay flat on purpose).
static func panel_box(era_id: String = "", inner: bool = true) -> StyleBox:
	if era_id == "":
		era_id = Icons.era_flavor
	if inner and era_id != "":
		var tex_box := panel_tex(era_id)
		if tex_box != null:
			return tex_box
	var s: Dictionary = skin(era_id)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(s["panel"])  # alpha 1: nothing bleeds through
	sb.border_color = Color(s["edge"])
	sb.set_border_width_all(3 if inner else 2)
	sb.set_corner_radius_all(6)
	sb.set_content_margin_all(10)
	sb.shadow_color = Color(0, 0, 0, 0.5)
	sb.shadow_size = 6
	return sb


## Button state box: normal / hover / pressed / disabled / focus.
static func button_box(era_id: String, state: String) -> StyleBoxFlat:
	var s: Dictionary = skin(era_id)
	var base := Color(s["panel"])
	var sb := StyleBoxFlat.new()
	match state:
		"hover":
			sb.bg_color = base.lightened(0.18)
			sb.border_color = Color(s["edge"]).lightened(0.2)
		"pressed":
			sb.bg_color = Color(s["accent"])
			sb.border_color = Color(s["edge"])
		"disabled":
			sb.bg_color = base.darkened(0.3)
			sb.border_color = Color(s["edge"]).darkened(0.6)
		"focus":
			sb.bg_color = Color(0, 0, 0, 0)
			sb.border_color = Color("ffffff")
		_:
			sb.bg_color = base.lightened(0.06)
			sb.border_color = Color(s["edge"])
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(4)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 5
	sb.content_margin_bottom = 5
	return sb


## Vector-kit textured button (9-slice) for an era; null when the era has no kit art (neutral hub)
## or the file is missing, so callers fall back to button_box().
static func button_tex(era_id: String, state: String) -> StyleBoxTexture:
	if not SKINS.has(era_id) or era_id == "" or state == "focus" or state == "disabled":
		return null
	var tex := Icons.vector_icon("ui_button_%s_%s_v2" % [era_id, state])
	if tex == null:
		tex = Icons.vector_icon("ui_button_%s_%s" % [era_id, state])
	if tex == null:
		return null
	var sb := StyleBoxTexture.new()
	sb.texture = tex
	sb.set_texture_margin(SIDE_LEFT, 26)
	sb.set_texture_margin(SIDE_RIGHT, 26)
	sb.set_texture_margin(SIDE_TOP, 20)
	sb.set_texture_margin(SIDE_BOTTOM, 20)
	sb.content_margin_left = 22
	sb.content_margin_right = 22
	sb.content_margin_top = 4
	sb.content_margin_bottom = 4
	return sb


## Era-textured panel (9-slice chrome with corner ornaments); null when missing.
static func panel_tex(era_id: String) -> StyleBoxTexture:
	if era_id == "":
		return null
	var tex := Icons.vector_icon("ui_panel_%s_v2" % era_id)
	if tex == null:
		return null
	var sb := StyleBoxTexture.new()
	sb.texture = tex
	sb.set_texture_margin_all(48)
	sb.set_content_margin_all(38)  # keep content clear of the corner ornaments
	return sb


static func build_theme(era_id: String = "") -> Theme:
	var t := Theme.new()
	var body: Font = load(BODY_FONT)
	var display: Font = load(DISPLAY_FONT)
	t.default_font = body
	t.default_font_size = 14
	t.set_color("font_color", "Label", INK)
	t.set_color("default_color", "RichTextLabel", INK)
	var pbox: StyleBox = panel_tex(era_id)
	if pbox == null:
		pbox = panel_box(era_id)
	t.set_stylebox("panel", "PanelContainer", pbox)
	t.set_stylebox("panel", "Panel", pbox)
	for st in ["normal", "hover", "pressed", "disabled", "focus"]:
		var tex_box := button_tex(era_id, st)
		t.set_stylebox(st, "Button", tex_box if tex_box != null else button_box(era_id, st))
	t.set_color("font_color", "Button", INK)
	t.set_color("font_hover_color", "Button", Color("ffffff"))
	t.set_color("font_pressed_color", "Button", GOLD)
	t.set_color("font_disabled_color", "Button", Color("8b8068"))
	# Titles: Label with theme_type_variation = "TitleLabel"
	t.set_type_variation("TitleLabel", "Label")
	t.set_font("font", "TitleLabel", display)
	t.set_font_size("font_size", "TitleLabel", 28)
	t.set_color("font_color", "TitleLabel", GOLD)
	t.set_color("font_outline_color", "TitleLabel", Color("000000"))
	t.set_constant("outline_size", "TitleLabel", 3)
	return t


## Swap the whole game's look (call again on era change to re-skin).
static func apply(tree: SceneTree, era_id: String = "") -> void:
	tree.root.theme = build_theme(era_id)


## Button sounds: every BaseButton that enters the tree gets a hover blip and a click.
static func hook_button_sounds(tree: SceneTree) -> void:
	var cb := Callable(UIKit, "_on_node_added")
	if not tree.node_added.is_connected(cb):
		tree.node_added.connect(cb)


static func _on_node_added(n: Node) -> void:
	if n is BaseButton:
		(n as BaseButton).texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS  # crisp icons everywhere
	if n is BaseButton and not n.has_meta("snd"):
		n.set_meta("snd", true)
		(n as BaseButton).pressed.connect(_play.bind("click"))
		(n as BaseButton).mouse_entered.connect(_play.bind("blip"))


static func _play(id: String) -> void:
	var loop := Engine.get_main_loop()
	if loop is SceneTree and (loop as SceneTree).root.has_node("Sound"):
		(loop as SceneTree).root.get_node("Sound").play_sfx(id)


## Convenience: a title label that already uses the display font and RTL.
static func title_label(text: String) -> Label:
	var l := Label.new()
	l.text = text
	l.theme_type_variation = "TitleLabel"
	l.text_direction = Control.TEXT_DIRECTION_RTL
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l
