class_name Icons
extends RefCounted
## Drawn icon set (own work, CC0): procedural 24x24 pixel icons, no external assets.
## Icons.get_icon("clue") -> ImageTexture (nearest-filtered by project default).

const IDS: Array[String] = ["clue", "coin", "time", "hint", "item", "scroll", "key"]
const SIZE := 24

const VECTOR_DIR := "res://assets/art/vector/"
## Pixel icon id -> vector kit file (V8.8). Pixel icons stay as the fallback.
const VECTOR_MAP := {
	"clue": "icon_clue_object", "coin": "icon_coin", "time": "icon_time", "hint": "icon_hint_lamp",
	"item": "icon_item_amulet", "scroll": "icon_quest_scroll", "key": "icon_item_key",
}

static var _cache: Dictionary = {}

## Era flavor for icons: "" = base bronze set, else "pharaonic"/"fatimid"/"prehistoric".
## Set by the era scene/realm on load; variants fall back to the base file when missing.
static var era_flavor: String = ""


## Vector kit texture by file stem (e.g. "icon_it_flint_chip"); null if missing.
static func vector_icon(stem: String) -> Texture2D:
	if era_flavor != "":
		var ep := VECTOR_DIR + stem + "_" + era_flavor + ".png"
		if ResourceLoader.exists(ep):
			return load(ep) as Texture2D
	var path := VECTOR_DIR + stem + ".png"
	if ResourceLoader.exists(path):
		return load(path) as Texture2D
	return null


## Icon for a game item id (items.json); falls back to the generic item icon.
static func item_icon(item_id: String, rarity_color: Color = Color("d9b45a")) -> Texture2D:
	var t := vector_icon("icon_" + item_id)
	return t if t != null else get_icon("item", rarity_color)


static func get_icon(id: String, color: Color = Color("d9b45a")) -> Texture2D:
	if VECTOR_MAP.has(id):
		var v := vector_icon(VECTOR_MAP[id])
		if v != null:
			return v
	return pixel_icon(id, color)


## The procedural 24x24 pixel icon (fallback when the vector kit file is missing).
static func pixel_icon(id: String, color: Color = Color("d9b45a")) -> Texture2D:
	var key := "%s%s" % [id, color.to_html()]
	if _cache.has(key):
		return _cache[key]
	var img := Image.create(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	_draw(img, id, color)
	var tex := ImageTexture.create_from_image(img)
	_cache[key] = tex
	return tex


static func _px(img: Image, x: int, y: int, c: Color) -> void:
	if x >= 0 and y >= 0 and x < SIZE and y < SIZE:
		img.set_pixel(x, y, c)


static func _disc(img: Image, cx: float, cy: float, r: float, c: Color) -> void:
	for y in SIZE:
		for x in SIZE:
			if Vector2(x + 0.5, y + 0.5).distance_to(Vector2(cx, cy)) <= r:
				img.set_pixel(x, y, c)


static func _rect(img: Image, x0: int, y0: int, w: int, h: int, c: Color) -> void:
	for y in range(y0, y0 + h):
		for x in range(x0, x0 + w):
			_px(img, x, y, c)


static func _draw(img: Image, id: String, c: Color) -> void:
	var dark := c.darkened(0.55)
	match id:
		"clue":  # magnifying glass
			_disc(img, 10, 10, 8, c)
			_disc(img, 10, 10, 5.5, dark)
			for i in 7:
				_rect(img, 15 + i, 15 + i, 3, 3, c)
		"coin":
			_disc(img, 12, 12, 10, c)
			_disc(img, 12, 12, 7.5, dark)
			_rect(img, 11, 7, 2, 10, c)
		"time":  # clock
			_disc(img, 12, 12, 10, c)
			_disc(img, 12, 12, 8, dark)
			_rect(img, 11, 5, 2, 8, c)
			_rect(img, 12, 11, 6, 2, c)
		"hint":  # lamp / bulb
			_disc(img, 12, 9, 7, c)
			_rect(img, 9, 15, 6, 3, c)
			_rect(img, 10, 19, 4, 2, c)
		"item":  # box / card
			_rect(img, 3, 6, 18, 14, c)
			_rect(img, 5, 8, 14, 10, dark)
			_rect(img, 11, 6, 2, 14, c)
		"scroll":
			_rect(img, 5, 3, 14, 18, c)
			_rect(img, 7, 6, 10, 2, dark)
			_rect(img, 7, 10, 10, 2, dark)
			_rect(img, 7, 14, 7, 2, dark)
		"key":
			_disc(img, 7, 12, 5, c)
			_disc(img, 7, 12, 2.5, dark)
			_rect(img, 12, 11, 10, 2, c)
			_rect(img, 18, 13, 2, 4, c)
		"pause":  # two vertical bars
			_rect(img, 6, 4, 4, 16, c)
			_rect(img, 14, 4, 4, 16, c)
		_:
			_rect(img, 4, 4, 16, 16, c)
