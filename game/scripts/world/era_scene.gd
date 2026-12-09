extends Node2D
## Generic isometric era scene, built from the era JSON (map + objects + case npcs).
## Placeholder art only: tiles are generated into an atlas at runtime.

signal npc_talk_requested(npc_id: String)
signal object_examined(object_id: String, clue_id: String)
signal era_completed(era_id: String)

const DEFAULT_GRID := 12
const INTERACT_RANGE := 26.0
const MIN_THINK_MS := 300

var era_id: String = "pharaonic"  # overridden by scene instance
var tile_layer: TileMapLayer
var world: Node2D  # y-sorted container
var player: Player
var prompt: Label
var tutorial_label: Label
var _start_pos: Vector2
var toast: Label
var paper_reader: PanelContainer   # ground-paper lore reader (walk-over pickup)
var _paper_tween: Tween
var flash_tint: ColorRect          # sepia wash while a flashback plays
var flash_panel: PanelContainer    # the memory text
var _flash_tween: Tween
var _pending_paper := ""           # declutter: at most ONE transient overlay at a time
var _pending_flash := ""           # a second one queues and plays right after
var nearest: Interactable = null
var dialogue: DialoguePanel
var guard_inspector: GuardInspector  # V16.1 "عين الحارس" (F2 / Ctrl+G or Settings)
var notebook: Notebook
var inventory_panel: InventoryPanel
var trade_panel: TradePanel
var confront_modal: PickModal
var accuse_modal: PickModal
var case_panel: CaseBoardPanel
var court_screen: CourtScreen
var mini_screen: MiniGameScreen
var end_card: EndCard
var history_note: String = ""
var history_source: String = ""
var router: AIRouter
var voice_base_url := ""
var voice: VoiceChain  # V17.3 spoken NPC replies (clip -> cloud /tts -> device voice -> text)
var last_reply: Dictionary = {}  # the latest NPC turn (which layer answered), read by QA drivers
var settings_panel: Settings
var atmosphere: Atmosphere
var journey_map: JourneyMap
var hud: Label  # location + time of day
var hud_bar: HudBar
var case_meter: CaseMeter
var _fire_tex: GradientTexture2D
var _bloom_env: Environment   # 2D bloom; disabled while a painted backdrop is up (it washes the art)
var _dust: CPUParticles2D     # ambient dust motes; hidden while illustrated
var illus: IllustratedScene  # V8.3 painted-backdrop mode (null until first used)
var w3d: Realm3D  # 3D presentation (V2), null in 2D mode
var illustrated: bool = false  # true while the current location is shown illustrated
var _pending_rebuild: bool = false  # slot changed while a UI was open: re-place NPCs when it closes

# Era cell positions loaded from JSON (data-driven)
var npc_cells: Dictionary = {}  # npc_id -> Vector2i
var object_cells: Dictionary = {}  # object_id -> Vector2i
var blocked_cells: Array[Vector2i] = []
var grid: int = DEFAULT_GRID
## V8.8 vector landmarks for blocking props: era id -> [[file stem, height in px], ...]
const LANDMARKS := {
	"prehistoric": [["prop_fire_pit", 22.0], ["prop_cave_painting", 34.0]],
	"pharaonic": [["prop_obelisk", 54.0], ["prop_temple_pylon", 46.0], ["prop_pyramid_stepped", 60.0]],
	"fatimid": [["prop_fatimid_lantern", 40.0], ["prop_mashrabiya", 44.0], ["prop_astrolabe", 28.0]],
}
var props: Array = []  # [{cell: Vector2i, scale: Vector2}]
var exits: Array = []  # [{cell: Vector2i, to: String, label: String}] (used by V2.2)
var spawn_cell: Vector2i = Vector2i(5, 9)
var era_palette: Array[Color] = []
var applied_changes: Array[Dictionary] = []  # V2.3 world_changes active here


func _ready() -> void:
	_ensure_inputs()
	if OS.has_environment("ZAMAN_DEBUG_ERA"):  # dev/QA only, see GameState.load_era
		era_id = OS.get_environment("ZAMAN_DEBUG_ERA")
	# Load era if not already loaded (e.g., coming from portal hub)
	if GameState.current_era != era_id:
		GameState.load_era(era_id)
	era_id = GameState.current_era
	Icons.era_flavor = era_id  # era-flavored icon variants when present
	GameState.set_meta("case_seq", int(GameState.get_meta("case_seq", 0)) + 1)  # the free eagle_eye hint recharges per case
	if OS.has_environment("ZAMAN_DEBUG_FLAGS"):  # dev/QA only: preset timeline flags to screenshot echoes
		for f in OS.get_environment("ZAMAN_DEBUG_FLAGS").split(",", false):
			GameState.timeline_manager.add_flag(f)
	if Skills.has("reputation") and GameState.engine != null:  # perk: people trust the known fair investigator
		for npc_id: String in GameState.engine.trust:
			GameState.engine.trust[npc_id] = int(GameState.engine.trust[npc_id]) + 1
	VoiceGate.ensure_limiter()
	Sound.play_music(era_id)
	Sound.play_location_ambience(era_id, GameState.location)

	router = AIRouter.new(OfflineBank.load_for_era(era_id))
	_load_era_cells()
	if not DisplayServer.get_name() == "headless":  # tests stay offline & deterministic
		var client := AIClient.new()
		add_child(client)
		router.remote = client.talk
		# V14.4: one slow or rejected reply must not leave the AI off until the next 30 s probe.
		router.went_offline.connect(client.probe)
		voice_base_url = client.base_url
	voice = VoiceChain.new()
	voice.base_url = voice_base_url
	add_child(voice)
	voice.warm(_voice_warm_items())
	_build_tiles()
	_build_world()
	_apply_illustrated()
	_build_atmosphere()
	_build_ui()
	_apply_world3d()
	_refresh_clock()
	# Emit era arrival with timeline entry and inner voice
	_emit_era_arrival()
	var meta: Dictionary = CaseEngine.load_era_file("res://data/eras/%s.json" % era_id).get("meta", {})
	ScreenFX.title_card(self, ScreenFX.era_card_text(meta), str(meta.get("name_ar", "")))
	var cam := Camera2D.new()
	cam.position = tile_layer.map_to_local(Vector2i(grid / 2, grid / 2))
	add_child(cam)


func _ensure_inputs() -> void:
	var keys := {
		"move_left": [KEY_A, KEY_LEFT],
		"move_right": [KEY_D, KEY_RIGHT],
		"move_up": [KEY_W, KEY_UP],
		"move_down": [KEY_S, KEY_DOWN],
		"interact": [KEY_E],
		"notebook": [KEY_N],
		"inventory": [KEY_I],
		"map": [KEY_M],
		"cases": [KEY_B],
		"court": [KEY_C],
		"minigames": [],  # V23 owner rule "nothing pointless": side loop off the core, no key in the demo
		"hint": [KEY_H],
		"skip_tutorial": [KEY_T],
		"trade": [],  # V23: buying evidence weakens "find it yourself"; no key in the demo
		"fullscreen": [KEY_F11],
	}
	for action: String in keys:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
			for k: int in keys[action]:
				var ev := InputEventKey.new()
				ev.physical_keycode = k as Key
				InputMap.action_add_event(action, ev)


func _build_tiles() -> void:
	var colors: Array[Color] = era_palette
	# Build a 32x16 tileset image with era-appropriate pattern
	var img := Image.create(32 * 4, 16 * 4, false, Image.FORMAT_RGBA8)  # 4x4 tile grid
	# Draw different tile variants per era
	for tile_y in range(4):
		for tile_x in range(4):
			var base_color: Color
			var accent_color: Color
			# Determine tile type based on position (2x2 grid: ground/wall/props)
			var tile_type: int = ((0 if tile_y < 2 else 2) if tile_x < 2 else (1 if tile_y < 2 else 3))  # 0=ground, 1=wall, 2=water, 3=props

			for ly in range(16):
				for lx in range(16):
					var px: int = tile_x * 16 + lx
					var py: int = tile_y * 16 + ly
					var c: Color

					if tile_type == 0:  # Ground
						# Checkerboard pattern with era color
						var is_dark: bool = (px + py) % 2 == 0
						c = colors[0].darkened(0.3) if is_dark else colors[0]
						# Add subtle speckle using tile position
						if (px * py + tile_x * 73 + tile_y * 151) % 10 == 0:
							c = c.darkened(0.1)
					elif tile_type == 1:  # Wall
						c = Color(0.5, 0.4, 0.3)  # Brown stone
						# Add brick pattern
						if px % 4 == 0 or py % 4 == 0:
							c = c.lightened(0.2)
					elif tile_type == 2:  # Water
						# Flowing water pattern
						var flow := (px * 3 + py * 5 + era_id.hash() % 1000) % 16
						c = Color(0.1, 0.3, 0.6).lerp(Color(0.0, 0.2, 0.5), 0.3 if flow < 8 else 0.7)
						if flow % 2 == 0:
							c = c.lightened(0.1)
					else:  # Props
						# Random prop based on position
						var prop_kind := (px + py * 4) % 3
						if prop_kind == 0:
							c = Color(0.8, 0.6, 0.4)  # Wood
						elif prop_kind == 1:
							c = Color(0.5, 0.5, 0.5)  # Stone
						else:
							c = Color(0.3, 0.5, 0.3)  # Plant
						if (px + py) % 3 == 0:
							c = c.lightened(0.2)

					img.set_pixel(px, py, c)

	var ts := TileSet.new()
	ts.tile_shape = TileSet.TILE_SHAPE_ISOMETRIC
	ts.tile_layout = TileSet.TILE_LAYOUT_DIAMOND_DOWN
	ts.tile_size = Vector2i(32, 16)
	var src := TileSetAtlasSource.new()
	src.texture = ImageTexture.create_from_image(img)
	src.texture_region_size = Vector2i(32, 16)
	for i in range(4):
		src.create_tile(Vector2i(i, 0))
	var sid := ts.add_source(src)
	tile_layer = TileMapLayer.new()
	tile_layer.tile_set = ts
	tile_layer.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(tile_layer)
	move_child(tile_layer, 0)  # stays under world/particles when rebuilt on travel
	# Fill grid with different tile types
	for x in grid:
		for y in grid:
			var tile_idx: int
			# Alternate tile types based on position
			var pos_idx := (x + y * grid) % 4
			# Add some blocked cells for walls/props
			if pos_idx in [1, 3]:  # walls and props
				tile_layer.set_cell(Vector2i(x, y), sid, Vector2i(pos_idx, 0))
			else:
				tile_layer.set_cell(Vector2i(x, y), sid, Vector2i(0, 0))  # ground
	for c in blocked_cells:
		tile_layer.set_cell(c, sid, Vector2i(min(3, 3), 0))


func _load_era_cells() -> void:
	## Load the CURRENT location (GameState.location) from the era JSON: who stands where depends on the clock.
	var d: Dictionary = CaseEngine.load_era_file("res://data/eras/%s.json" % era_id)
	var wm: WorldMap = GameState.world_map
	grid = wm.grid
	var loc: Dictionary = wm.location(GameState.location)
	npc_cells.clear()
	for npc_id: String in wm.npcs_at(GameState.location, GameState.slot_index):
		npc_cells[npc_id] = wm.npc_cell(GameState.location, npc_id)
	object_cells = _cells_from(loc.get("object_cells", {}))
	var sp: Array = loc.get("spawn", [5, 9])
	spawn_cell = Vector2i(int(sp[0]), int(sp[1]))
	props.clear()
	for p: Dictionary in loc.get("props", []):
		var sc: Array = p.get("scale", [1, 1])
		props.append({"cell": _cell(p["cell"]), "scale": Vector2(float(sc[0]), float(sc[1]))})
	exits.clear()
	for e: Dictionary in loc.get("exits", []):
		exits.append({"cell": _cell(e["cell"]), "to": str(e["to"]), "label": str(e.get("label", ""))})
	blocked_cells.clear()
	for c in loc.get("blocked_cells", []):
		if c is Array and c.size() == 2:
			blocked_cells.append(Vector2i(int(c[0]), int(c[1])))
	for e: Dictionary in exits:  # exits must stay walkable
		blocked_cells.erase(e["cell"])

	# Load era palette
	var palette_hex: Array = d.get("meta", {}).get("palette", [])
	era_palette.clear()
	for hex in palette_hex:
		era_palette.append(Color(hex))
	if era_palette.is_empty():
		era_palette = [Color("c2a477"), Color("b8976a"), Color("d9a441")]


func _cell(a: Variant) -> Vector2i:
	return Vector2i(int(a[0]), int(a[1]))


func _cells_from(d: Dictionary) -> Dictionary:
	var out := {}
	for k: String in d:
		out[k] = _cell(d[k])
	return out


func _is_walkable(pos: Vector2) -> bool:
	var c := tile_layer.local_to_map(tile_layer.to_local(pos))
	return c.x >= 0 and c.y >= 0 and c.x < grid and c.y < grid and c not in blocked_cells


func _build_world() -> void:
	world = Node2D.new()
	world.y_sort_enabled = true
	add_child(world)
	move_child(world, 1)
	var engine := GameState.engine
	# NPC color from era palette (lighter shade)
	var npc_color: Color = Color("f3e6c4")
	if era_palette.size() > 1:
		npc_color = era_palette[1].lightened(0.3)
	# Object color from era palette (darker shade)
	var obj_color: Color = Color("1f4e8c")
	if era_palette.size() > 2:
		obj_color = era_palette[2]
	for npc: Dictionary in engine.case_data.get("npcs", []):
		var id: String = npc["id"]
		if npc_cells.has(id):
			_add_interactable("npc", id, str(npc.get("name", id)), npc_cells[id], npc_color)
	for o: Dictionary in engine.objects:
		var oid: String = o["id"]
		if object_cells.has(oid):
			_add_interactable("object", oid, str(o.get("name_ar", oid)), object_cells[oid], obj_color)
	for e: Dictionary in exits:
		var label: String = str(e["label"])
		if label == "":
			label = GameState.world_map.name_ar(str(e["to"]))
		_add_interactable("exit", str(e["to"]), label, e["cell"], Color("e8d9a0"))
	var prop_color: Color = Color("8a6a3a")
	if era_palette.size() > 0:
		prop_color = era_palette[0].darkened(0.3)
	var prop_i := 0
	for p: Dictionary in props:  # blocking props (also exercise y-sort)
		var big := PlaceholderSprite.new()
		big.body_color = prop_color
		var art: Array = LANDMARKS.get(era_id, [])
		if art.size() > 0:  # V8.8 vector landmark; falls back to the box if the PNG is missing
			var spec: Array = art[prop_i % art.size()]
			big.texture = Icons.vector_icon(str(spec[0]))
			big.tex_height = float(spec[1])
		prop_i += 1
		big.scale = p["scale"]
		big.position = tile_layer.map_to_local(p["cell"])
		world.add_child(big)
	_build_world_changes()
	player = Player.new()
	player.walkable = _is_walkable
	player.position = tile_layer.map_to_local(spawn_cell)
	world.add_child(player)


## V2.3: visible reactions to echoes / solved cases (props and signs placed from yaml world_changes).
func _build_world_changes() -> void:
	var d: Dictionary = CaseEngine.load_era_file("res://data/eras/%s.json" % era_id)
	applied_changes = WorldChanges.active(d, GameState.location, WorldChanges.current_flags())
	for c: Dictionary in applied_changes:
		var pos := tile_layer.map_to_local(_cell(c["cell"]))
		if str(c.get("kind", "prop")) == "sign":
			var plate := Panel.new()  # legend marker: dark plate so the echo reads as intentional, not a glitch
			var sb := StyleBoxFlat.new()
			sb.bg_color = Color(0.08, 0.06, 0.04, 0.85)
			sb.border_color = Color("d9a93c")
			sb.set_border_width_all(1)
			sb.set_corner_radius_all(3)
			sb.content_margin_left = 4
			sb.content_margin_right = 4
			sb.content_margin_top = 2
			sb.content_margin_bottom = 2
			plate.add_theme_stylebox_override("panel", sb)
			plate.size = Vector2(124, 52)  # fixed: free Controls do not autosize, and wrap needs a real rect
			plate.position = pos + Vector2(-62, -32)
			var l := Label.new()
			l.text = "◈ " + str(c.get("text", ""))
			l.text_direction = Control.TEXT_DIRECTION_RTL
			l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			l.clip_text = true
			l.set_anchors_preset(Control.PRESET_FULL_RECT)
			l.add_theme_font_size_override("font_size", 9)
			l.add_theme_color_override("font_color", Color("ffe9a8"))
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			plate.add_child(l)
			world.add_child(plate)
		else:
			var sp := PlaceholderSprite.new()
			sp.body_color = Color(str(c.get("color", "d9a441")))
			var sc: Array = c.get("scale", [1, 1])
			sp.scale = Vector2(float(sc[0]), float(sc[1]))
			sp.position = pos
			world.add_child(sp)


func _build_atmosphere() -> void:
	## Mood lighting + ambient particles + vignette + bloom, all generated (no external assets).
	var tint := Color(0.78, 0.75, 0.85)  # dusk base
	if era_palette.size() > 0:
		tint = Color(0.6, 0.6, 0.6).lerp(era_palette[0], 0.35)
	atmosphere = Atmosphere.new()
	atmosphere.name = "Atmosphere"
	add_child(atmosphere)
	atmosphere.setup(tint)
	# Vignette: radial gradient (clear centre -> dark edges) on its own CanvasLayer.
	var vg := Gradient.new()
	vg.set_color(0, Color(0, 0, 0, 0))
	vg.set_color(1, Color(0, 0, 0, 0.55))
	vg.add_point(0.55, Color(0, 0, 0, 0))
	var vtex := GradientTexture2D.new()
	vtex.gradient = vg
	vtex.fill = GradientTexture2D.FILL_RADIAL
	vtex.fill_from = Vector2(0.5, 0.5)
	vtex.fill_to = Vector2(1.0, 0.5)
	vtex.width = 256
	vtex.height = 144
	var vlayer := CanvasLayer.new()
	vlayer.layer = 5
	vlayer.name = "Vignette"
	var vrect := TextureRect.new()
	vrect.texture = vtex
	vrect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	vrect.stretch_mode = TextureRect.STRETCH_SCALE
	vrect.set_anchors_preset(Control.PRESET_FULL_RECT)
	vrect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vlayer.add_child(vrect)
	add_child(vlayer)
	# Bloom: Environment glow (Godot 4 supports it in 2D via WorldEnvironment).
	var env := Environment.new()
	env.background_mode = Environment.BG_CANVAS
	env.glow_enabled = true
	env.glow_intensity = 0.5
	env.glow_hdr_threshold = 0.9
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	env.glow_enabled = not _painted_active()
	_bloom_env = env
	var we := WorldEnvironment.new()
	we.environment = env
	we.name = "Bloom"
	add_child(we)
	var grad := Gradient.new()
	grad.set_color(0, Color(1, 0.85, 0.55, 1))
	grad.set_color(1, Color(1, 0.85, 0.55, 0))
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	tex.width = 128
	tex.height = 128
	_fire_tex = tex
	_build_fires()
	var centre := tile_layer.map_to_local(Vector2i(grid / 2, grid / 2))
	if era_id == "pharaonic":
		atmosphere.add_god_rays(centre)
	_apply_weather()
	var dust := CPUParticles2D.new()
	dust.amount = 40
	dust.lifetime = 6.0
	dust.preprocess = 6.0
	dust.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	dust.emission_rect_extents = Vector2(200, 100)
	dust.position = tile_layer.map_to_local(Vector2i(grid / 2, grid / 2))
	dust.direction = Vector2(1, -0.3)
	dust.spread = 40.0
	dust.initial_velocity_min = 4.0
	dust.initial_velocity_max = 10.0
	dust.scale_amount_min = 1.0
	dust.scale_amount_max = 1.5
	dust.color = Color(1, 0.95, 0.8, 0.5)
	dust.visible = not _painted_active()
	_dust = dust
	add_child(dust)
	_sync_fx_mode()


func _build_fires() -> void:
	for id: String in npc_cells:
		var l := PointLight2D.new()
		l.texture = _fire_tex
		l.texture_scale = 0.9
		l.energy = 0.9
		l.position = tile_layer.map_to_local(npc_cells[id]) + Vector2(0, -8)
		atmosphere.add_fire(l)


## Move to a neighbouring location: costs one clock slot, NPCs are re-placed from their schedules.
func travel_to(loc_id: String) -> bool:
	var was_missed := GameState.deadline_missed
	if not GameState.travel_to(loc_id):
		return false
	ScreenFX.fade_through(self, _rebuild_location)
	_toast("وصلت: %s" % GameState.world_map.name_ar(loc_id))
	Sound.play_location_ambience(era_id, loc_id)
	_after_time_spent(was_missed)
	return true


func _rebuild_location() -> void:
	nearest = null
	_pending_rebuild = false
	for n: Node in [tile_layer, world]:
		remove_child(n)
		n.free()
	atmosphere.clear_fires()
	_load_era_cells()
	_build_tiles()
	_build_world()
	_apply_illustrated()
	_build_fires()
	if w3d != null and is_instance_valid(w3d):  # V24: a rebuilt 2D layer must stay hidden under the 3D realm
		tile_layer.visible = false
		world.visible = false
		atmosphere.visible = false
	Sound.play_location_ambience(era_id, GameState.location)
	_refresh_clock()
	_sync_freeze()


## Charge an action's time (talk/examine/confront); NPCs re-place themselves when the slot changes.
func spend_time(kind: String) -> void:
	var was_missed := GameState.deadline_missed
	var slot := GameState.slot_index
	GameState.spend_time(kind)
	_refresh_clock()
	if GameState.slot_index != slot:
		_pending_rebuild = true
		if not _ui_open():
			_rebuild_location()
	_after_time_spent(was_missed)


## V19: "قضايا العصر 1/3" on the HUD, so the era's extra cases are visible.
static func case_counter_text() -> String:
	var ids := GameState.case_board.case_ids()
	if ids.size() < 2:
		return ""
	var done := 0
	for cid in ids:
		if GameState.case_board.is_solved(cid):
			done += 1
	return "  ·  قضايا العصر %d/%d (B)" % [done, ids.size()]


var _echo_toasted: Dictionary = {}


## V19: an echo of an earlier era (descendants, legends turned into signs) gets a toast the first
## time the player reaches its place, so the butterfly effect is noticed, not just placed.
func _toast_echo_here(loc: String) -> void:
	var d := CaseEngine.load_era_file("res://data/eras/%s.json" % era_id)
	for c: Dictionary in WorldChanges.active(d, loc, WorldChanges.current_flags()):
		var key := "%s:%s" % [loc, str(c.get("text", ""))]
		if str(c.get("kind", "")) == "sign" and not _echo_toasted.has(key) and str(c.get("text", "")) != "":
			_echo_toasted[key] = true
			_toast("صدى من عصر فات: %s" % str(c["text"]))
			return


func _after_time_spent(was_missed: bool) -> void:
	if GameState.deadline_missed and not was_missed:
		_toast(GameState.clock.deadline_text)
		_refresh_clock()


func _refresh_clock() -> void:
	var wm: WorldMap = GameState.world_map
	var c: GameClock = GameState.clock
	var left := ""
	if c.deadline_at >= 0 and not c.deadline_fired:
		left = "  فاضل %d ساعة" % ceili(c.time_left() / 60.0)  # no emoji: the Cairo font has no glyph (tofu boxes on web)
	elif GameState.deadline_missed:
		left = "  فات الميعاد!"
	hud.text = "%s — %s %s%s%s" % [wm.name_ar(GameState.location), wm.slot_label(GameState.slot_index), c.clock_text(), left, case_counter_text()]
	if hud_bar != null:
		var clue_n: int = GameState.engine.owned_clues.size() if GameState.engine != null else 0
		hud_bar.set_values(GameState.items.coins, clue_n, true)
		# V23 HUD: place large, "slot time · left" small; the era cases chip has its own count and bar
		hud_bar.set_place(wm.name_ar(GameState.location), "%s %s%s" % [wm.slot_label(GameState.slot_index), c.clock_text(), left.replace("  ", "  ·  ") if left != "" else ""])
		var ids := GameState.case_board.case_ids()
		var done := 0
		for cid in ids:
			if GameState.case_board.is_solved(cid):
				done += 1
		hud_bar.set_cases(done, ids.size())
	atmosphere.set_time_of_day(c.time_of_day())
	if w3d:
		w3d.set_time_of_day(c.time_of_day())   # automatic day/night: sun, sky, fog and fire glow follow the clock
	if w3d and w3d.get_meta("slot", -1) != GameState.slot_index and not _ui_open():
		_w3d_follow_clock()


## The clock moved: re-place the 3D people by their schedule and say who walked away, so nobody
## vanishes silently. Waits while any panel is open (_sync_freeze calls it again on close).
func _w3d_follow_clock() -> void:
	w3d.set_meta("slot", GameState.slot_index)
	var gone: Array[String] = w3d.rebuild_actors()
	if not gone.is_empty():
		_toast("، ".join(gone))


func _add_interactable(kind: String, id: String, label: String, cell: Vector2i, col: Color) -> void:
	var it := Interactable.new()
	it.kind = kind
	it.target_id = id
	it.display_name = label
	it.body_color = col
	it.position = tile_layer.map_to_local(cell)
	world.add_child(it)


func _build_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var guide := VBoxContainer.new()  # bottom hint stack: a container, so the bars cannot overlap
	guide.mouse_filter = Control.MOUSE_FILTER_IGNORE
	guide.add_theme_constant_override("separation", 3)
	guide.offset_left = 20
	guide.offset_right = 620
	guide.offset_top = 356
	guide.offset_bottom = 356
	guide.grow_vertical = Control.GROW_DIRECTION_BEGIN
	tutorial_label = _make_label(guide, 0.0)
	tutorial_label.add_theme_color_override("font_color", Color("ffd54f"))
	tutorial_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_subtitle_bg(tutorial_label)
	prompt = _make_label(guide, 0.0)
	_subtitle_bg(prompt)
	toast = _make_label(layer, TOAST_Y)  # between the case card and the minimap
	toast.position.x = 202
	toast.size = Vector2(296, 24)
	toast.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_subtitle_bg(toast)
	_toast_timer = Timer.new()
	_toast_timer.one_shot = true
	_toast_timer.timeout.connect(func() -> void: toast.visible = false)
	add_child(_toast_timer)
	layer.add_child(guide)
	paper_reader = PanelContainer.new()
	layer.add_child(paper_reader)
	paper_reader.position = Vector2(95, 158)
	paper_reader.size = Vector2(450, 128)
	paper_reader.visible = false
	var pstyle := StyleBoxFlat.new()
	pstyle.bg_color = Color("2a2118f2")
	pstyle.border_color = Color("c9a24b")
	pstyle.set_border_width_all(2)
	pstyle.set_corner_radius_all(6)
	pstyle.set_content_margin_all(10)
	paper_reader.add_theme_stylebox_override("panel", pstyle)
	var pvb := VBoxContainer.new()
	pvb.name = "VB"
	paper_reader.add_child(pvb)
	var pt := Label.new()
	pt.name = "Title"
	pt.text_direction = Control.TEXT_DIRECTION_RTL
	pt.add_theme_color_override("font_color", Color("ffd54f"))
	pvb.add_child(pt)
	var pb := Label.new()
	pb.name = "Body"
	pb.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	pb.text_direction = Control.TEXT_DIRECTION_RTL
	pb.add_theme_color_override("font_color", Color("f0e6cc"))
	pvb.add_child(pb)
	# flashback layer: a sepia wash over the scene + a pale memory panel (dream-like, per Ahmed)
	flash_tint = ColorRect.new()
	layer.add_child(flash_tint)
	flash_tint.position = Vector2.ZERO
	flash_tint.size = Vector2(640, 360)
	flash_tint.color = Color("c9a86b00")
	flash_tint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	flash_panel = PanelContainer.new()
	layer.add_child(flash_panel)
	flash_panel.position = Vector2(95, 120)
	flash_panel.size = Vector2(450, 110)
	flash_panel.visible = false
	var fstyle := StyleBoxFlat.new()
	fstyle.bg_color = Color("1a2030e8")
	fstyle.border_color = Color("9ab8d8")
	fstyle.set_border_width_all(2)
	fstyle.set_corner_radius_all(6)
	fstyle.set_content_margin_all(10)
	flash_panel.add_theme_stylebox_override("panel", fstyle)
	var fvb := VBoxContainer.new()
	fvb.name = "VB"
	flash_panel.add_child(fvb)
	var ft := Label.new()
	ft.name = "Title"
	ft.text_direction = Control.TEXT_DIRECTION_RTL
	ft.add_theme_color_override("font_color", Color("bcd6f2"))
	fvb.add_child(ft)
	var fb := Label.new()
	fb.name = "Body"
	fb.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	fb.text_direction = Control.TEXT_DIRECTION_RTL
	fb.add_theme_color_override("font_color", Color("e8ecf4"))
	fvb.add_child(fb)
	hud = _make_label(layer, 2.0)
	hud.size = Vector2(0, 24)
	hud_bar = HudBar.new()
	layer.add_child(hud_bar)
	hud_bar.setup(hud)
	case_meter = CaseMeter.new()
	layer.add_child(case_meter)
	journey_map = JourneyMap.new()
	layer.add_child(journey_map)
	journey_map.travel_requested.connect(travel_to)
	journey_map.closed.connect(_sync_freeze)
	var era_json := CaseEngine.load_era_file("res://data/eras/%s.json" % era_id)
	history_note = str(era_json.get("history_note", ""))
	history_source = str(era_json.get("history_source_ar", ""))  # V16.6
	dialogue = DialoguePanel.new()
	notebook = Notebook.new()
	inventory_panel = InventoryPanel.new()
	trade_panel = TradePanel.new()
	confront_modal = PickModal.new()
	accuse_modal = PickModal.new()
	end_card = EndCard.new()
	settings_panel = Settings.new()
	settings_panel.add_to_group("settings_controls")
	court_screen = CourtScreen.new()
	mini_screen = MiniGameScreen.new()
	case_panel = CaseBoardPanel.new()
	for c: Control in [dialogue, notebook, inventory_panel, trade_panel, confront_modal, accuse_modal, end_card, settings_panel, court_screen, mini_screen, case_panel]:
		layer.add_child(c)
	for panel: Control in [dialogue, notebook, inventory_panel, trade_panel, confront_modal, accuse_modal, end_card, settings_panel, journey_map, court_screen, mini_screen, case_panel]:
		panel.visibility_changed.connect(_on_panel_visibility.bind(panel))
	inventory_panel.closed.connect(_sync_freeze)
	trade_panel.closed.connect(_sync_freeze)
	trade_panel.traded.connect(_on_traded)
	court_screen.closed.connect(_sync_freeze)
	mini_screen.closed.connect(_sync_freeze)
	case_panel.closed.connect(_sync_freeze)
	case_panel.case_chosen.connect(_on_case_chosen)
	if GameState.engine != null and not GameState.engine.clue_found.is_connected(_on_clue_found):
		GameState.engine.clue_found.connect(_on_clue_found)
	if GameState.engine != null and not GameState.engine.lie_broken.is_connected(_on_lie_broken_milestone):
		GameState.engine.lie_broken.connect(_on_lie_broken_milestone)
	if OS.get_environment("ZAMAN_DEBUG_LIES") != "" and GameState.engine != null:  # dev/QA only: pre-break N lies after a delay, to stage the milestone beat
		var dn := int(OS.get_environment("ZAMAN_DEBUG_LIES"))
		get_tree().create_timer(3.0).timeout.connect(_debug_stage_lies.bind(dn))
	if OS.get_environment("ZAMAN_DEMO") != "":  # recording aid only (see demo_director.gd)
		var dd: Node = load("res://scripts/world/demo_director.gd").new()
		dd.scene = self
		add_child(dd)
	var dbg_open := OS.get_environment("ZAMAN_DEBUG_OPEN")  # dev/QA only: auto-open a panel for screenshot audits
	if dbg_open != "" and GameState.engine != null:
		_dbg_open_pending = dbg_open
		_dbg_open_in = 60  # frames, not wall clock: movie-maker captures stay deterministic
	dialogue.player_said.connect(_on_player_said)
	dialogue.confront_requested.connect(_open_confront)
	dialogue.court_requested.connect(_on_court_requested)
	court_screen.ruled.connect(_on_court_ruled)
	dialogue.phone_used.connect(_on_phone)
	dialogue.closed.connect(_sync_freeze)
	dialogue.closed.connect(func() -> void:
		_talk_seq += 1
		if voice != null:
			voice.cancel())
	dialogue.visibility_changed.connect(_hide_figures_for_dialogue)
	_setup_guard_inspector(layer)
	notebook.accuse_requested.connect(_open_accuse)
	notebook.closed.connect(_sync_freeze)
	confront_modal.confirmed.connect(_on_confront_confirmed)
	confront_modal.cancelled.connect(_sync_freeze)
	accuse_modal.confirmed.connect(_on_accuse_confirmed)
	accuse_modal.cancelled.connect(_sync_freeze)
	end_card.continue_pressed.connect(_on_end_continue)
	settings_panel.closed.connect(_sync_freeze)
	hud_bar.pause_requested.connect(func() -> void:  # HUD pause button = Esc
		if not _ui_open():
			settings_panel.open()
			_sync_freeze())
	GameState.tutorial.step_changed.connect(func(_i: int) -> void: _refresh_tutorial())
	GameState.tutorial.finished.connect(_refresh_tutorial)
	if OS.has_environment("ZAMAN_DEBUG_TEXT"):  # dev/QA only: screenshot panels at a bigger text size
		GameState.prefs.set_text_scale(float(OS.get_environment("ZAMAN_DEBUG_TEXT")))
	apply_text_scale()
	for p: Control in [notebook, inventory_panel, trade_panel, confront_modal, accuse_modal, court_screen, end_card, case_panel]:
		p.visibility_changed.connect(_pop_panel.bind(p))
	case_meter.refresh(GameState.engine)
	_refresh_tutorial()
	IntroTour.maybe_show(self)
	if OS.get_environment("ZAMAN_DEBUG_END") != "":  # screenshot hook: jump to the verdict card
		call_deferred("_debug_end")
	if OS.get_environment("ZAMAN_DEBUG_DIALOGUE") != "":  # screenshot hook: open a dialogue panel
		call_deferred("_debug_dialogue", OS.get_environment("ZAMAN_DEBUG_DIALOGUE"))
	if OS.get_environment("ZAMAN_DEBUG_PAPER") != "":  # screenshot hook: open a ground-paper reader
		call_deferred("_show_paper", OS.get_environment("ZAMAN_DEBUG_PAPER"))
	if OS.get_environment("ZAMAN_DEBUG_FLASHBACK") != "":  # screenshot hook: play a flashback
		call_deferred("_on_w3d_flashback", OS.get_environment("ZAMAN_DEBUG_FLASHBACK"))
	if OS.get_environment("ZAMAN_DEBUG_TRADE") != "":  # screenshot hook: open a vendor's trade panel
		call_deferred("_debug_trade", OS.get_environment("ZAMAN_DEBUG_TRADE"))
	if OS.get_environment("ZAMAN_DEBUG_SKILLS") != "":  # screenshot hook: preset earned perks
		for sid in OS.get_environment("ZAMAN_DEBUG_SKILLS").split(",", false):
			Skills.award(sid)
	if OS.get_environment("ZAMAN_DEBUG_PANEL") == "inventory":  # screenshot hook: open the inventory
		call_deferred("_debug_inventory")
	if OS.get_environment("ZAMAN_DEBUG_PANEL") == "web":  # screenshot hook: open the evidence web
		notebook.toggle(GameState.engine)
		notebook.open_web()
	if OS.get_environment("ZAMAN_DEBUG_PANEL") == "accuse":  # screenshot hook: open the accuse modal
		_open_accuse()
	if OS.get_environment("ZAMAN_DEBUG_PANEL") == "cases":  # screenshot hook: open the case board
		call_deferred("open_case_board")


func _make_label(parent: Node, y: float) -> Label:
	var l := Label.new()
	l.text_direction = Control.TEXT_DIRECTION_RTL
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.position = Vector2(0, y)
	l.size = Vector2(640, 24)
	l.visible = false
	parent.add_child(l)
	return l


## Dark translucent strip behind bottom-screen guidance lines so they read on bright sand.
func _subtitle_bg(l: Label) -> void:
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0, 0, 0, 0.55)
	bg.set_corner_radius_all(6)
	bg.content_margin_top = 2
	bg.content_margin_bottom = 2
	l.add_theme_stylebox_override("normal", bg)


## V4.3: apply the text-size preference to the UI controls via a theme with a bigger default font.
func apply_text_scale() -> void:
	var th := Theme.new()
	th.default_font_size = roundi(12.0 * GameState.prefs.text_scale)
	for c: Control in [hud, prompt, toast, tutorial_label, dialogue, notebook, inventory_panel, trade_panel, confront_modal, accuse_modal, end_card, court_screen, mini_screen]:
		c.theme = th
	# dense panels use compact text so they fit under the HUD (size still follows the preference)
	for c: Control in [dialogue, notebook, court_screen]:
		c.theme = UIKit.compact_theme(roundi(10.0 * GameState.prefs.text_scale))


const TUTORIAL_VOICE := {"moved": "tutorial_move", "talked": "tutorial_talk", "clue": "tutorial_clue", "notebook": "tutorial_board", "confront": "tutorial_confront", "accuse": "tutorial_accuse"}
var _tut_voice: AudioStreamPlayer
var _tut_voice_step := -1


## Spoken hint for the current tutorial step (Orus narrator). Silent if the clip is missing.
func _play_tutorial_voice(step: Dictionary) -> void:
	if step.is_empty() or GameState.tutorial.index == _tut_voice_step or IntroTour.will_show():
		return
	_tut_voice_step = GameState.tutorial.index
	var clip: String = str(TUTORIAL_VOICE.get(str(step.get("event", "")), ""))
	var path := "res://assets/audio/voice/tutorial/%s.ogg" % clip
	if clip == "" or not ResourceLoader.exists(path):
		return
	if _tut_voice == null:
		_tut_voice = AudioStreamPlayer.new()
		add_child(_tut_voice)
	_tut_voice.stream = load(path)
	_tut_voice.volume_db = Sound.effective_db(Sound.voice_volume)
	VoiceGate.claim(_tut_voice)
	_tut_voice.play()
	VoiceGate.shape(_tut_voice)


## Tutorial banner hygiene: walking in 3D advances the "moved" step (the 2D player that used
## to fire it is frozen under the realm). A step's banner shows for TUT_SHOW seconds, then leaves
## (the case card keeps saying what to do next); opening a panel dismisses it too.
var _tut_seen := -1
var _tut_time := 0.0
var _meter_acc := 0.0
var _dbg_open_pending := ""  # dev/QA only (ZAMAN_DEBUG_OPEN)
var _dbg_open_in := 0  # dev/QA only (frames left)
const TUT_SHOW := 12.0
const TOAST_Y := 52.0
const TOAST_SECONDS := 3.5
var _toast_timer: Timer

func _tut_auto(delta: float) -> void:
	if GameState.tutorial == null or tutorial_label == null:
		return
	if GameState.tutorial.active and w3d != null and w3d.is_moving():
		if GameState.tutorial.notify("moved"):
			_refresh_tutorial()
	if GameState.tutorial.index != _tut_seen:
		_tut_seen = GameState.tutorial.index
		_tut_time = 0.0
	var wanted := not GameState.tutorial.current().is_empty() and not _ui_open() and not _tour_open() and _tut_time < TUT_SHOW
	tutorial_label.visible = wanted
	if wanted:
		_tut_time += delta


func _tour_open() -> bool:
	for c in get_children():
		if c is IntroTour:
			return true
	return false


## Any panel opening clears every transient banner still on screen.
func _on_panel_visibility(panel: Control) -> void:
	if not panel.visible:
		toast.position.y = TOAST_Y
		return
	_dismiss_banners()
	toast.position.y = 2.0  # panels hide the HUD: later notices sit on the very top edge
	if _tut_time > 0.0:
		_tut_time = TUT_SHOW
	tutorial_label.visible = false


func _dismiss_banners() -> void:
	toast.visible = false
	_toast_timer.stop()
	_pending_paper = ""
	_pending_flash = ""
	if _flash_tween != null:
		_flash_tween.kill()
	if _paper_tween != null:
		_paper_tween.kill()
	paper_reader.visible = false
	_reset_flash()
	_dismiss_overlays()


## Big centre-screen texts replace one another: era card, inner voice, quality notice.
func _dismiss_overlays() -> void:
	if not is_inside_tree():
		return
	InnerVoice.dismiss_all(get_tree())
	ScreenFX.dismiss_cards(get_tree())
	if w3d:
		w3d.drop_notice()


func _tut_moved_2d() -> void:
	# Arrow navigation in painted scenes is the 2D equivalent of walking: advance the
	# tutorial's "moved" step on first use instead of leaving it on screen until the timeout.
	if GameState.tutorial != null and GameState.tutorial.active:
		if GameState.tutorial.notify("moved"):
			_refresh_tutorial()


func _refresh_tutorial(replay_voice: bool = true) -> void:
	var step: Dictionary = GameState.tutorial.current()
	if replay_voice:
		_play_tutorial_voice(step)
	if step.is_empty() or _ui_open():
		tutorial_label.visible = false  # showing it (and timing it out) belongs to _tut_auto
	if not step.is_empty():
		var text := str(step["text"])
		if _painted_active() and str(step.get("event", "")) == "moved":
			text = "تنقّل بين الأماكن بالأسهم أو A/D"  # player is frozen in painted scenes; arrows move
		# V13.1: the "(١/٧)" step counter read as "(I/V)" to new players; the skip key stays
		tutorial_label.text = "%s   (T: تخطّي)" % text


## H: contextual hint, costs game time by difficulty. The eagle_eye perk makes one free per case.
func show_hint() -> void:
	var cost := Hints.cost(GameState.prefs)
	if cost > 0 and Skills.take_free_hint(int(GameState.get_meta("case_seq", 0))):
		cost = 0
	_toast("تلميح: %s%s" % [GameState.use_hint(), ("  (-%d د)" % cost) if cost > 0 else ""])
	_refresh_clock()


func _pop_panel(p: Control) -> void:
	if p.visible:
		Juice.pop_in(p)


## Suggested questions come from the era's offline-bank examples, so they also work offline.
func suggested_questions() -> Array:
	var out: Array = []
	var intents: Dictionary = router.bank.data.get("intents", {}) if router != null and router.bank != null else {}
	for intent in ["ask_about_crime", "ask_alibi", "greet"]:
		var examples: Array = intents.get(intent, {}).get("examples", [])
		if not examples.is_empty():
			out.append(str(examples[0]))
	return out


## While any panel is open, the HUD chrome steps aside so nothing overlaps it.
func _declutter_hud() -> void:
	var open := _ui_open()
	hud_bar.visible = not open
	if open:
		case_meter.visible = false
		tutorial_label.visible = false
		prompt.visible = false
		if w3d:
			w3d.set_nav_visible(false)
	if dialogue.visible and dialogue.chips.get_child_count() == 0:
		dialogue.set_suggestions(suggested_questions())


## V8.3: show the current location as a painted scene if its `view:` data and backdrop image exist.
## Otherwise (or if anything is missing) the isometric scene stays visible: the automatic fallback.
## Painted figures would peek half-cut above the dialogue panel: hide them while it is open.
func _hide_figures_for_dialogue() -> void:
	if illus == null:
		return
	for h: Node in illus.hotspots:
		if h is CanvasItem and h.get("kind") == "npc":
			(h as CanvasItem).visible = not dialogue.visible


## A location is "painted-active" when the painted backdrop is the actual presentation: it can
## show illustrated AND the 3D realm is absent. (illustrated alone is also true in 3D sessions,
## where the opaque realm simply covers the layer -1 painting.)
func _painted_active() -> bool:
	return illustrated and w3d == null


## Painted backdrops carry their own baked-in haze; particle weather over them washes the art
## into a beige blur (judge-visible on the web demo), so weather is suppressed while painted.
func _apply_weather() -> void:
	if atmosphere == null:
		return
	if _painted_active():
		atmosphere.set_weather("none")
	elif era_id == "pharaonic":
		atmosphere.set_weather("sandstorm")
	elif era_id == "prehistoric":
		atmosphere.set_weather("rain")


## FX mode sync: world-space FX (rays, fire lights, weather, dust) read as haze over a painted
## backdrop, and 2D bloom blows bright paintings out; they belong to the tile presentation.
## (In 3D sessions the realm build hides atmosphere and frees the 2D WorldEnvironments itself.)
func _sync_fx_mode() -> void:
	var painted := _painted_active()
	_apply_weather()
	if _bloom_env and is_instance_valid(_bloom_env):
		_bloom_env.glow_enabled = not painted
	if _dust:
		_dust.visible = not painted
	if atmosphere:
		atmosphere.visible = w3d == null and not painted


func _apply_illustrated() -> void:
	var loc: Dictionary = GameState.world_map.location(GameState.location)
	illustrated = IllustratedScene.can_show(era_id, loc)
	if w3d != null and is_instance_valid(w3d):
		illustrated = false  # V24 (owner: no 2D at all): the 3D realm is the only view; never draw the painted scene over it
	player.frozen = illustrated or (w3d != null and is_instance_valid(w3d))
	_sync_fx_mode()
	if illus == null:
		illus = IllustratedScene.new()
		add_child(illus)
		illus.activated.connect(_on_illus_activated)
		illus.focus_changed.connect(_on_illus_focus)
	if not illustrated:
		illus.clear()
		illus.visible = false if w3d != null and is_instance_valid(w3d) else illus.visible
		return
	var items: Array = []
	for n in get_tree().get_nodes_in_group("interactable"):
		var it := n as Interactable
		if it and world.is_ancestor_of(it):
			items.append({"kind": it.kind, "id": it.target_id, "name": it.display_name})
	illus.visible = w3d == null or not is_instance_valid(w3d)  # V24: back after a 2D fallback (grey screen); never over a live 3D realm
	illus.show_location(era_id, loc["view"], items)
	tile_layer.visible = false
	world.visible = false
	nearest = null
	_start_pos = Vector2.ZERO
	illus.cycle(1)


func _on_illus_activated(kind: String, target_id: String) -> void:
	if _ui_open():
		return
	var it := _find_interactable(kind, target_id)
	if it:
		_interact(it)


func _on_illus_focus(kind: String, target_id: String) -> void:
	if nearest:
		nearest.set_highlight(false)
	nearest = _find_interactable(kind, target_id)
	if nearest:
		nearest.set_highlight(true)


func _find_interactable(kind: String, target_id: String) -> Interactable:
	for n in get_tree().get_nodes_in_group("interactable"):
		var it := n as Interactable
		if it and it.kind == kind and it.target_id == target_id and world.is_ancestor_of(it):
			return it
	return null


func _process(_delta: float) -> void:
	if _dbg_open_pending != "":
		_dbg_open_in -= 1
	if _dbg_open_pending != "" and _dbg_open_in <= 0:
		var dbg := _dbg_open_pending
		_dbg_open_pending = ""
		_debug_open_panel(dbg)
	_tut_auto(_delta)
	_declutter_hud()
	if paper_reader != null and paper_reader.visible:
		for act in ["ui_accept", "ui_cancel", "ui_up", "ui_down", "ui_left", "ui_right"]:
			if Input.is_action_just_pressed(act):
				_hide_paper()
				break
	_meter_acc += _delta
	if _meter_acc >= 0.5:
		_meter_acc = 0.0
		if not _ui_open():
			case_meter.refresh(GameState.engine)
	if w3d:
		prompt.visible = not w3d.nearest.is_empty() and not _ui_open()
		if not w3d.nearest.is_empty():
			var verb3 := "كلّم" if w3d.nearest["kind"] == "npc" else ("افتح" if w3d.nearest["kind"] == "board" else "افحص")
			prompt.text = "E — %s %s" % [verb3, w3d.nearest["name"]]
			if w3d.nearest["kind"] == "npc" and not GameState.items.ids_at("trade", str(w3d.nearest["id"])).is_empty():
				prompt.text += "    |    V — تجارة"
		return
	if illustrated:
		prompt.visible = nearest != null and not _ui_open()
		if nearest:
			var verb := "كلّم" if nearest.kind == "npc" else ("روح" if nearest.kind == "exit" else "افحص")
			prompt.text = "E — %s %s" % [verb, nearest.display_name]
		return
	if _start_pos == Vector2.ZERO:
		_start_pos = player.position
	elif player.position.distance_to(_start_pos) > 12.0:
		GameState.tutorial.notify("moved")
	var best: Interactable = null
	var best_d := INTERACT_RANGE
	for n in get_tree().get_nodes_in_group("interactable"):
		var it := n as Interactable
		var d := it.global_position.distance_to(player.global_position)
		if d < best_d:
			best_d = d
			best = it
	if best != nearest:
		if nearest:
			nearest.set_highlight(false)
		nearest = best
		if nearest:
			nearest.set_highlight(true)
	prompt.visible = nearest != null
	if nearest:
		var verb := "كلّم" if nearest.kind == "npc" else ("روح" if nearest.kind == "exit" else "افحص")
		prompt.text = "E — %s %s" % [verb, nearest.display_name]


func _unhandled_key_input(event: InputEvent) -> void:
	# On release, so the new realm does not read the same press as a quality change.
	if Realm3D.fell_back and not _ui_open() and InputMap.has_action("quality_toggle") \
			and event.is_action_released("quality_toggle"):
		_restore_3d()
		return
	if illustrated and not _ui_open():  # keyboard focus for painted scenes: A/D or arrows cycle hotspots
		if event.is_action_pressed("move_left") or event.is_action_pressed("move_up"):
			illus.cycle(-1)
			_tut_moved_2d()
			return
		if event.is_action_pressed("move_right") or event.is_action_pressed("move_down"):
			illus.cycle(1)
			_tut_moved_2d()
			return
	if event is InputEventKey and event.pressed and not event.echo and _is_inspector_key(event):
		guard_inspector.toggle()
		guard_inspector.sync(dialogue.visible)
		get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		if journey_map.visible:
			journey_map.close()
		elif settings_panel.visible:
			settings_panel.close()
		elif not _close_open_panel() and not _ui_open():
			settings_panel.open()
			_sync_freeze()
	elif event.is_action_pressed("map") and not dialogue.visible:
		if journey_map.visible:
			journey_map.close()
		elif not _ui_open():
			journey_map.open(GameState.world_map, GameState.location, GameState.slot_index)
			_sync_freeze()
	elif event.is_action_pressed("cases") and not _ui_open():
		open_case_board()
	elif event.is_action_pressed("court") and not _ui_open():
		court_screen.open_for(GameState.engine, GameState.items)
		_sync_freeze()
	elif event.is_action_pressed("minigames") and not _ui_open():
		mini_screen.open_for(GameState.minigames, GameState.engine, GameState.items, GameState.engine.era_id)
		_sync_freeze()
	elif event.is_action_pressed("notebook") and not dialogue.visible:
		if not notebook.visible:
			_close_panels_except(notebook)
		notebook.toggle(GameState.engine)
		GameState.tutorial.notify("notebook")
		_sync_freeze()
	elif event.is_action_pressed("inventory") and not dialogue.visible:
		if not inventory_panel.visible:
			_close_panels_except(inventory_panel)
		inventory_panel.toggle(GameState.items)
		_sync_freeze()
	elif event.is_action_pressed("hint") and not _ui_open():
		show_hint()
	elif event.is_action_pressed("trade") and not _ui_open():
		_try_trade()
	elif event.is_action_pressed("fullscreen"):
		var win := get_window()
		if win.mode == Window.MODE_FULLSCREEN:
			win.mode = Window.MODE_WINDOWED
		else:
			win.mode = Window.MODE_FULLSCREEN
	elif event.is_action_pressed("skip_tutorial"):
		GameState.tutorial.skip_all()
	elif event.is_action_pressed("interact") and nearest and not _ui_open():
		_interact(nearest)


## Esc closes whatever is on top (V14.4). The end card is not here: it must be continued, not dismissed.
func _close_open_panel() -> bool:
	for c: Control in [confront_modal, accuse_modal, dialogue, notebook, inventory_panel, trade_panel, court_screen, mini_screen, case_panel]:
		if c.visible:
			if c.has_method("close"):
				c.call("close")
			else:
				c.visible = false
			_sync_freeze()
			return true
	return false


## Declutter: at most one panel on screen. Before a panel opens, every other panel closes.
func _close_panels_except(keep: Control) -> void:
	for c: Control in [notebook, inventory_panel, trade_panel, settings_panel, journey_map, court_screen, mini_screen, case_panel]:
		if c != null and c != keep and c.visible:
			if c.has_method("close"):
				c.close()
			else:
				c.visible = false


## V2: the case board lets the player pick which case of this era to work on.
func open_case_board() -> void:
	case_panel.open(GameState.case_board.summary(GameState.engine), str(GameState.world_map.era_title) if "era_title" in GameState.world_map else "")
	_sync_freeze()


func _on_case_chosen(case_id: String) -> void:
	if case_id != GameState.case_board.active_id:
		GameState.case_board.open_case(GameState.engine, case_id)
		_pending_rebuild = false
		_rebuild_location()
		if w3d:
			w3d.place_actors()
		_toast("فتحت القضية: %s" % str(GameState.engine.case_data.get("title", "")))
	_sync_freeze()


func _ui_open() -> bool:
	for c: Control in [dialogue, notebook, inventory_panel, trade_panel, confront_modal, accuse_modal, end_card, settings_panel, journey_map, court_screen, mini_screen, case_panel]:
		if c.visible:
			return true
	return false


func _sync_freeze() -> void:
	if _ui_open():
		# declutter: a real panel opening clears any transient overlay still on screen
		_hide_paper()
		if _flash_tween != null:
			_flash_tween.kill()
		_pending_paper = ""
		_pending_flash = ""
		_reset_flash()
	if w3d:
		w3d.frozen = _ui_open()
		w3d.set_nav_visible(not _ui_open())
	if case_meter != null:
		case_meter.visible = not _ui_open()
	player.frozen = _ui_open() or illustrated or w3d != null  # the hidden iso player must not walk around behind a painting
	_refresh_tutorial()
	if _pending_rebuild and not _ui_open():
		_rebuild_location()
	if w3d and w3d.get_meta("slot", -1) != GameState.slot_index and not _ui_open():
		_w3d_follow_clock()


var _talk_seq := 0  # drops replies that arrive after their dialogue was closed


func _on_player_said(npc_id: String, text: String) -> void:
	GameState.tutorial.notify("asked")
	if voice != null:
		voice.cancel()  # a new question: the previous reply's voice must not start late
	var t0 := Time.get_ticks_msec()
	_talk_seq += 1
	var seq := _talk_seq
	var typed := dialogue.last_typed  # read before the await: V20 «سؤال ذكي» counts only typed questions
	var res: Dictionary = await router.talk(npc_id, text)
	if not is_inside_tree():
		return  # the scene was swapped while the AI was answering
	last_reply = res
	var left := MIN_THINK_MS - (Time.get_ticks_msec() - t0)
	if left > 0:  # offline replies are instant; keep the thinking animation visible briefly
		await get_tree().create_timer(left / 1000.0).timeout
	if seq != _talk_seq:
		return  # the dialogue was closed (or asked again) meanwhile: never show or speak a late reply
	var say := str(res["say"])
	var tone := GameState.rumors.tone_line(era_id)
	if tone != "":
		say += "
" + tone
	if GameState.rumors.hear_next(era_id) != "":
		_toast("سمعت إشاعة جديدة — افتح الدفتر")
	var bonus := GameState.smart.try_typed(era_id, npc_id, text, typed)
	if not bonus.is_empty():  # V20 «سؤال ذكي»: code-matched, fixed line; the AI does not decide it
		say = str(bonus["line"])  # the authored answer replaces the reply (QA: a fallback "I don't understand" came first)
		res["say"] = say
		GameState.items.coins += int(bonus["coins"])
		_toast("سؤال ذكي! +%d عملة — المعلومة اتسجلت في الدفتر" % int(bonus["coins"]))
		Sound.play_sfx("clue")
		GameState.save_game()
	dialogue.show_reply(say, str(res.get("mood", "calm")))
	if str(res.get("intent", "")) == "threaten":
		NpcVoice.play(self, npc_id, "t")
	elif voice != null:  # res.say already passed the guard in AIRouter (a blocked line never reaches here)
		voice.speak_reply(npc_id, str(res["say"]))
	if res.get("anachronism", false):
		InnerVoice.on_anachronism(era_id, self)
	elif str(res.get("hint", "")) != "":  # V16.2: an accepted offer_hint / point_to_clue_id action (code-chosen text)
		InnerVoice.say(str(res["hint"]), -1, -1, self)


func _on_end_continue() -> void:
	end_card.visible = false
	_sync_freeze()
	if GameState.engine.solved and GameState.case_board.is_main_active():
		var perk2 := Skills.award("reputation")
		if perk2 != "":
			_toast("مهارة جديدة: %s — ثقة أعلى في العصر التالي" % perk2)
		GameState.timeline_manager.add_flag("solved:%s" % era_id)  # data echo hooks key on solved:<era>; accuse only sets echo:<era>
		GameState.save_game()
		era_completed.emit(era_id)


func _emit_era_arrival() -> void:
	## Emit inner voice on era arrival
	if IntroTour.will_show():  # first run: the museum intro narrates now; the arrival thought waits for it (they used to talk over each other)
		_arrival_after_tour()
		return
	var era_order := ["prehistoric", "pharaonic", "fatimid"]
	var current_era_idx: int = -1
	for i in era_order.size():
		if era_order[i] == era_id:
			current_era_idx = i
			break
	if current_era_idx == -1:
		current_era_idx = 0

	# Get echo flags from timeline manager
	var echo_flags: Array[String] = GameState.timeline_manager.get_flags()

	# Pick a relevant line based on era and echo flags
	var line: String
	var era_from: int = current_era_idx
	var era_to: int = current_era_idx + 1

	if current_era_idx == 0:
		# First era (prehistoric)
		line = "أول مرة أشوف النار كده... من ساعتين كنت في ٢٠٢٦، دلوقتي في كهف على النيل."
	elif era_id == "pharaonic" and "prehistoric:shamed_culprit" in echo_flags:  # V24: checked first; a solve always sets taught_fire, shaming is the rarer choice
		line = "الشرف بيحمي القبيلة من الغريب، بس الغدر بيسيب أثر... الحكايات بتتغير."
	elif era_id == "pharaonic" and "prehistoric:taught_fire" in echo_flags:  # priest wording fits the pharaonic arrival only
		line = "كهنة من حقب سابقة بيحكوا عن غريب نزل من النهر زمان، وسر النار بيتناقل من جيل لجيل."
	elif "prehistoric" in echo_flags:  # generic echo flag for pharaonic
		line = "الفراعنة بيذكروا الغريب اللي كان في الزمن القديم... كأنهم عارفيني من زمان."
	else:
		var era_names := {"prehistoric": "ما قبل التاريخ", "pharaonic": "مصر الفرعونية", "fatimid": "القاهرة الفاطمية"}
		var prev_era: String = era_order[max(0, current_era_idx - 1)]
		line = "من %s لـ %s... الزمن بيلمّلم حكاياته." % [era_names[prev_era], era_names[era_id]]

	var act_line := GameState.meta.inner_voice(era_id, "arrival")  # V3.6: per-act voice
	if act_line != "":
		line = act_line if current_era_idx == 0 or line.begins_with("من ") else line + "\n" + act_line
	for npc_id: String in GameState.timeline_manager.legends:
		if npc_id in GameState.world_map.schedule:  # era-wide: a legend matters even when that NPC stands somewhere else right now
			line += "\n\n«%s»" % GameState.timeline_manager.legends[npc_id]
	_say_when_clear(line, era_from, era_to)  # 1-based: previous era -> this one (none for the first)


## The arrival thought waits its turn: after the era card, a memory, a paper or an open panel.
func _say_when_clear(line: String, era_from: int, era_to: int) -> void:
	await get_tree().process_frame  # _ready may not have built the era card yet
	while is_inside_tree() and (_ui_open() or not get_tree().get_nodes_in_group(ScreenFX.CARD_GROUP).is_empty()
			or (flash_panel != null and flash_panel.visible) or (paper_reader != null and paper_reader.visible)):
		await get_tree().create_timer(0.25).timeout
	if is_inside_tree():
		InnerVoice.say(line, era_from, era_to, self)


func _arrival_after_tour() -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	while is_inside_tree():
		var busy := false
		for c in get_children():
			if c is IntroTour:
				busy = true
		if not busy:
			break
		await get_tree().create_timer(0.5).timeout
	if is_inside_tree():
		_emit_era_arrival()


func _on_phone(npc_id: String) -> void:
	GameState.badges.used_phone(era_id)
	dialogue.show_reply(str(router.show_phone(npc_id)["say"]))
	InnerVoice.on_anachronism(era_id, self)


func _open_confront(npc_id: String) -> void:
	var e := GameState.engine
	var stmts: Array = []
	for s: Dictionary in e.recorded_statements:
		if s["npc_id"] == npc_id and s["lie_id"] not in e.broken_lies:
			stmts.append({"id": s["lie_id"], "text": str(e.get_lie(s["lie_id"]).get("false_statement", ""))})
	var clues: Array = []
	for cid in e.owned_clues:
		clues.append({"id": cid, "text": str(e.get_clue(cid).get("text", cid))})
	confront_modal.open("واجهه بدليل", [{"label": "قال إيه؟", "items": stmts}, {"label": "الدليل", "items": clues}])
	if stmts.is_empty():
		confront_modal.show_result("لسه مسجّلتش كلام يتواجه بيه. اسأله الأول، وبعدين واجهه.")
	elif clues.is_empty():
		confront_modal.show_result("لسه معاكش دليل. افحص المكان الأول.")
	confront_modal.confirm_btn.disabled = stmts.is_empty() or clues.is_empty()
	_sync_freeze()


func _on_clue_found(clue_id: String) -> void:
	_refresh_clock()
	GameState.tutorial.notify("clue")
	Sound.play_sfx("clue")
	_toast("دليل جديد: %s" % str(GameState.engine.get_clue(clue_id).get("text", clue_id)))


func _on_confront_confirmed(ids: Array) -> void:
	GameState.tutorial.notify("confront")
	var e := GameState.engine
	var lie_id: String = str(ids[0])
	var clue_id: String = str(ids[1])
	var lie := e.get_lie(lie_id)
	var npc_name: String = ""
	if not lie.is_empty():
		npc_name = str(lie.get("npc_id", ""))
		var npc_data := e.get_npc(npc_name)
		if not npc_data.is_empty():
			npc_name = str(npc_data.get("name", npc_name))

	spend_time("confront")
	if Confront.attempt(e, lie_id, clue_id):
		confront_modal.visible = false
		Sound.play_sfx("objection")
		Juice.objection(dialogue.get_parent())
		Juice.shake(dialogue)
		dialogue.show_reply("...(بيتلخبط) كويس، هقولك الحقيقة.")
		dialogue.bust.react()
		if w3d and w3d.actors.has(str(lie.get("npc_id", ""))):
			(w3d.actors[str(lie.get("npc_id", ""))] as Actor3D).react()
		# Trigger inner voice for lie broken
		InnerVoice.on_lie_broken(npc_name, era_id, self)
	else:
		Sound.play_sfx("wrong")
		confront_modal.show_result("الدليل ده مايناقضش الكلام ده. الشك زاد (%d)." % e.suspicion)
	_sync_freeze()


func _debug_open_panel(which: String) -> void:  # dev/QA only (ZAMAN_DEBUG_OPEN)
	match which:
		"minigames":
			mini_screen.open_for(GameState.minigames, GameState.engine, GameState.items, GameState.engine.era_id)
		"map":
			journey_map.open(GameState.world_map, GameState.location, GameState.slot_index)
		"notebook":
			notebook.toggle(GameState.engine)
		"cases":
			open_case_board()
		"accuse":
			_open_accuse()
		"trade", "confront":
			var tid := ""
			var tnm := ""
			for w: Dictionary in w3d.points if w3d else []:
				if str(w.get("kind", "")) == "npc":
					if tid == "":
						tid = str(w.get("id", ""))
						tnm = str(w.get("name", tid))
					if which == "trade" and not GameState.items.ids_at("trade", str(w.get("id", ""))).is_empty():  # prefer a stocked merchant, like the real V gate
						tid = str(w.get("id", ""))
						tnm = str(w.get("name", tid))
						break
			if tid != "":
				if which == "trade":
					trade_panel.open_for(GameState.items, tid, tnm)
				else:
					_open_confront(tid)
		"court":
			court_screen.open_for(GameState.engine, GameState.items)
		"settings":
			settings_panel.open()
		"endcard":
			end_card.show_for(GameState.engine, history_note, true, history_source)
		"dialogue":
			var did := ""
			var dnm := ""
			for w: Dictionary in w3d.points if w3d else []:
				if str(w.get("kind", "")) == "npc":
					did = str(w.get("id", ""))
					dnm = str(w.get("name", did))
					break
			if did != "":
				dialogue.open_for(did, dnm)
		_:
			return
	_sync_freeze()


func _debug_stage_lies(dn: int) -> void:  # dev/QA only (ZAMAN_DEBUG_LIES)
	var e := GameState.engine
	for ld: Dictionary in e.case_data.get("lies", []):
		e.record_statement(str(ld.get("npc_id", "")), str(ld.get("id", "")))
	for cd: Dictionary in e.case_data.get("clues", []):
		var cid := str(cd.get("id", ""))
		if cid not in e.owned_clues:
			e.owned_clues.append(cid)
	for i in range(mini(dn, e.case_data.get("lies", []).size())):
		e.mark_lie_broken(str(e.case_data["lies"][i].get("id", "")))
	print("DEBUG_STAGE_LIES marked, broken_lies=", e.broken_lies.size())
	var beat := Timer.new()  # re-fire the visual so screenshots can catch it regardless of startup lag
	beat.wait_time = 2.0
	add_child(beat)
	beat.timeout.connect(func() -> void: _on_lie_broken_milestone("debug"))
	beat.start()


func _on_lie_broken_milestone(_lie_id: String) -> void:
	# Obra Dinn-style beat: every third broken lie gets a verification flourish, so
	# progress reads as milestones instead of silent counter ticks (design research, Dec 2).
	var n: int = GameState.engine.broken_lies.size() if GameState.engine != null else 0
	if n > 0 and n % 3 == 0:
		Sound.play_sfx("correct")
		Juice.objection(self, "الحقيقة بتتضح! (%d أكاذيب)" % n)


## V24: talking to the case's judge opens the court (the judge's line opens the session).
func _on_court_requested(_npc_id: String) -> void:
	dialogue.close()
	if court_screen.open_for(GameState.engine, GameState.items):
		_sync_freeze()


## V24: a conviction leads straight to naming the culprit and motive before the judge (no detour to the notebook).
func _on_court_ruled(v: Dictionary) -> void:
	if str(v.get("outcome", "")) != "convicted" or court_screen.court == null or court_screen.court.is_defense():
		return
	var judge: Dictionary = court_screen.court.trial.get("judge", {})
	await get_tree().create_timer(1.8).timeout
	if not is_inside_tree() or not court_screen.visible:
		return
	court_screen.close()
	_open_accuse("الحكم الأخير" if judge.is_empty() else "%s: مين الجاني وليه؟" % court_screen._npc_name(str(judge.get("npc", ""))))


func _open_accuse(title: String = "اتهام نهائي") -> void:
	var e := GameState.engine
	var who: Array = []
	for n: Dictionary in e.case_data.get("npcs", []):
		who.append({"id": n["id"], "text": str(n["name"])})
	var why: Array = []
	for m in e.case_data.get("motive_options", []):
		why.append({"id": m, "text": str(m)})
	accuse_modal.open(title, [{"label": "مين؟", "items": who}, {"label": "ليه؟", "items": why}], "أتّهم «%s» — الدافع: %s")
	_sync_freeze()


func _on_accuse_confirmed(ids: Array) -> void:
	if not Accuse.has_grounds(GameState.engine):  # V20 QA: a blind guess must not solve a case
		accuse_modal.show_result("لسه مفيش دليل كفاية: اكسر كدبة واحدة على الأقل، أو جمّع 3 أدلة، قبل ما تتّهم.")
		_sync_freeze()
		return
	var r := Accuse.attempt(GameState.engine, str(ids[0]), str(ids[1]))
	if r["correct"]:
		GameState.tutorial.notify("accuse")
		accuse_modal.visible = false
		notebook.visible = false
		if not GameState.case_board.is_main_active():  # V2: a side case: its own verified note, no fragment
			var side_note := str(GameState.engine.case_data.get("history_note", ""))
			end_card.show_for(GameState.engine, side_note, false)
			end_card.show_sentence(era_id, {})  # no stale sentence row from an earlier card
			end_card.show_ending(r)
			_sync_freeze()
			return
		GameState.award_fragment(era_id)
		var note := history_note
		if GameState.deadline_missed:  # solved, but too late: the consequence shows on the end card
			note += "\n\n" + GameState.clock.deadline_text
		var trace := GameState.meta.trace_for(era_id)
		if not trace.is_empty():  # V3.6: the Forger's trace for this act
			note += "\n\nأثر المزوّر (%d/3): %s\n%s" % [GameState.traces.size(), trace.get("title_ar", ""), trace.get("text_ar", "")]
		end_card.show_for(GameState.engine, note, true, history_source)
		end_card.show_ending(r)
		end_card.show_sentence(era_id, GameState.meta.decision(era_id))  # V19: mercy from every era
		var got := GameState.badges.on_solved(era_id, GameState.engine, GameState.smart)  # V20 badges
		for line in Achievements.lines(got):
			end_card.label.text += "
" + line
		if not got.is_empty():
			_toast("إنجاز جديد: %s" % str(Achievements.def(got[0]).get("title", "")))
		# No inner-voice popup here: the end card already narrates the history note, and a second
		# panel plus a second voice over it was the crowded/overlapping judge scene (Dec 2 QA).
	elif r["culprit_ok"]:
		GameState.badges.accused_wrong(era_id)
		accuse_modal.show_result("الجاني صح، بس الدافع غلط.")
	else:
		GameState.badges.accused_wrong(era_id)
		accuse_modal.show_result("اتهام غلط. راجع الأدلة.")
	_sync_freeze()


## V2: 3D presentation. The 2D scene stays built underneath as the fallback and keeps all rules.
func _open_journey_map() -> void:
	journey_map.open(GameState.world_map, GameState.location, GameState.slot_index)
	_sync_freeze()


func _apply_world3d() -> void:
	if not Realm3D.enabled() or not ResourceLoader.exists("res://scripts/world3d/%s_set.gd" % era_id):
		return
	w3d = Realm3D.new()
	add_child(w3d)
	w3d.build(era_id)
	w3d.activated.connect(_on_w3d_activated)
	w3d.zone_entered.connect(_on_w3d_zone)
	w3d.collected.connect(_on_w3d_collected)
	w3d.flashback.connect(_on_w3d_flashback)
	w3d.fast_travel_requested.connect(_open_journey_map)
	w3d.slow_fallback_requested.connect(_fall_back_to_2d, CONNECT_DEFERRED)
	tile_layer.visible = false
	world.visible = false
	atmosphere.visible = false
	# The 2D scene owns a canvas-background WorldEnvironment and a vignette; the 3D sky needs its own.
	for n: Node in get_children():
		if n is WorldEnvironment:
			if n.environment == _bloom_env:
				_bloom_env = null
			n.queue_free()
	_sync_fx_mode()
	if GameState.tutorial != null and GameState.tutorial.active:
		_refresh_tutorial(false)  # realm changed the presentation; re-resolve the hint text silently
	var vig := get_node_or_null("Vignette")
	if vig:
		vig.visible = false
	if illus:
		illus.clear()
		illus.visible = false
	illustrated = false
	player.frozen = true


## V10.2: too slow even in light 3D. Drop the realm and show the 2D scene that runs underneath.
func _fall_back_to_2d() -> void:
	if w3d == null:
		return
	Realm3D.fell_back = true
	remove_child(w3d)
	w3d.queue_free()
	w3d = null
	var vig := get_node_or_null("Vignette")
	if vig:
		vig.visible = true
	_rebuild_location()
	_toast("حوّلنا للعرض الخفيف عشان اللعب يبقى أنعم (F10 يرجّع العرض المجسّم)")


## F10 after an automatic fallback: the player insists on 3D, so stop deciding for them.
func _restore_3d() -> void:
	Realm3D.fell_back = false
	var q := QualityAuto.new()
	q.load_saved()
	q.level = EraLook.LOW
	q.by_user = true
	q.save()
	_apply_world3d()
	_refresh_clock()
	_sync_freeze()


func _on_w3d_collected(kind: String, item_id: String) -> void:
	if kind == "relic":
		GameState.items.coins += 3
		_toast("قطعة أثرية نادرة! (+3)")
	elif kind == "paper":
		Realm3D.mark_paper_seen(item_id)
		_show_paper(item_id)
	else:
		GameState.items.coins += 1
		_toast("وجدت عملة (+1)")
	_refresh_clock()


## Ground papers (scenario web): the detective stumbles on lore papers tied to the era's
## cases and chained arcs. A small reader opens; walking on or any key dismisses it.
func _show_paper(pid: String) -> void:
	if flash_panel != null and flash_panel.visible:   # a flashback is playing: queue the paper
		_pending_paper = pid
		return
	var d: Dictionary = CaseEngine.load_era_file("res://data/eras/%s.json" % era_id)
	var pdata := {}
	for p: Dictionary in d.get("papers", []):
		if str(p.get("id", "")) == pid:
			pdata = p
	if pdata.is_empty() or paper_reader == null:
		return
	(paper_reader.get_node("VB/Title") as Label).text = "%s: %s" % [str(pdata.get("kind_ar", "ورقة")), str(pdata.get("title_ar", ""))]
	(paper_reader.get_node("VB/Body") as Label).text = str(pdata.get("text_ar", ""))
	_dismiss_overlays()
	paper_reader.visible = true
	if _paper_tween != null:
		_paper_tween.kill()
	_paper_tween = create_tween()
	_paper_tween.tween_interval(9.0)
	_paper_tween.tween_callback(_hide_paper)
	_toast("لقيت %s على الأرض" % str(pdata.get("kind_ar", "ورقة")))


func _hide_paper() -> void:
	if paper_reader != null:
		paper_reader.visible = false
	if _pending_flash != "":   # a queued flashback plays as soon as the reader closes
		var f := _pending_flash
		_pending_flash = ""
		_on_w3d_flashback(f)


## Flashbacks (scenario web): walking through a memory spot washes the scene sepia and plays
## the recalled moment as text; fires once per session. Atmosphere and foreshadowing only —
## no facts or clues are granted, truth stays in the case data.
func _on_w3d_flashback(fid: String) -> void:
	if paper_reader != null and paper_reader.visible:   # a paper is open: queue the memory
		_pending_flash = fid
		return
	var d: Dictionary = CaseEngine.load_era_file("res://data/eras/%s.json" % era_id)
	var fdata := {}
	for f: Dictionary in d.get("flashbacks", []):
		if str(f.get("id", "")) == fid:
			fdata = f
	if fdata.is_empty() or flash_panel == null:
		return
	(flash_panel.get_node("VB/Title") as Label).text = "ذكرى: %s" % str(fdata.get("title_ar", ""))
	(flash_panel.get_node("VB/Body") as Label).text = str(fdata.get("text_ar", ""))
	if _flash_tween != null:
		_flash_tween.kill()
	_dismiss_overlays()
	flash_panel.visible = true
	flash_panel.modulate.a = 1.0
	flash_tint.color = Color("c9a86b00")
	_flash_tween = create_tween()
	_flash_tween.tween_property(flash_tint, "color:a", 0.32, 0.5)
	_flash_tween.tween_interval(5.0)
	_flash_tween.tween_property(flash_tint, "color:a", 0.0, 0.8)
	_flash_tween.parallel().tween_property(flash_panel, "modulate:a", 0.0, 0.8)
	_flash_tween.tween_callback(_reset_flash)


func _reset_flash() -> void:
	if flash_tint != null:
		flash_tint.color.a = 0.0
	if flash_panel != null:
		flash_panel.visible = false
		flash_panel.modulate.a = 1.0
	if _pending_paper != "":   # a queued paper opens as soon as the memory fades
		var p := _pending_paper
		_pending_paper = ""
		_show_paper(p)


## V: trade with the focused NPC when their catalog entry lists stock for this era.
func _try_trade() -> void:
	if w3d == null or w3d.nearest.is_empty() or str(w3d.nearest["kind"]) != "npc":
		return
	var nid := str(w3d.nearest["id"])
	if GameState.items.ids_at("trade", nid).is_empty():
		_toast("%s مش بيبيع حاجة." % str(w3d.nearest["name"]))
		return
	trade_panel.open_for(GameState.items, nid, str(w3d.nearest["name"]))
	_sync_freeze()


func _on_traded(message: String) -> void:
	_toast(message)
	_refresh_clock()


func _debug_trade(npc_id: String) -> void:  # dev/QA screenshot hook only
	var nm := npc_id
	for p: Dictionary in w3d.points if w3d else []:
		if str(p.get("id", "")) == npc_id:
			nm = str(p.get("name", npc_id))
	trade_panel.open_for(GameState.items, npc_id, nm)


func _debug_inventory() -> void:  # dev/QA screenshot hook only
	for iid: String in GameState.items.catalog.keys():  # stage a full inventory so layout is auditable
		if iid not in GameState.items.inventory:
			GameState.items.inventory.append(iid)
	inventory_panel.toggle(GameState.items)
	_sync_freeze()


func _on_w3d_activated(kind: String, target_id: String) -> void:
	if _ui_open():
		return
	var it := Interactable.new()  # transient: only carries kind, id and name into the shared handler
	it.kind = kind
	it.target_id = target_id
	for p: Dictionary in w3d.points:
		if p["id"] == target_id and p["kind"] == kind:
			it.display_name = str(p["name"])
	_interact(it)
	it.free()


func _on_w3d_zone(loc_id: String) -> void:
	if GameState.location == loc_id:
		return
	var was_missed := GameState.deadline_missed
	if GameState.travel_to(loc_id):
		_toast("وصلت: %s" % GameState.world_map.name_ar(loc_id))
		_toast_echo_here(loc_id)
		Sound.play_location_ambience(era_id, loc_id)
		_after_time_spent(was_missed)
		_refresh_clock()


func _interact(it: Interactable) -> void:
	# V14.4: spend_time() can rebuild the world and free `it`, so keep its id.
	var id := it.target_id
	if it.kind == "exit":
		travel_to(id)
		return
	if it.kind == "board":  # V19: the notice board in the world opens the case board
		open_case_board()
		return
	if it.kind == "npc":
		GameState.tutorial.notify("talked")
		npc_talk_requested.emit(id)
		dialogue.open_for(id, it.display_name)
		var hello := DialoguePanel.greeting_line(router.bank.data if router != null and router.bank != null else {}, id)
		if hello != "":
			dialogue.show_reply(hello)  # V19 review P0: the box never opens empty (same words as the greeting clip)
		_sync_freeze()
		spend_time("talk")  # UI is open, so any NPC re-placement waits until the dialogue closes
		_announce_items(GameState.items.collect_gifts(id, int(GameState.engine.trust.get(id, 0))))
		return
	var clue_id := GameState.engine.examine(id)
	if _found_forger_trace(id):
		spend_time("examine")
		object_examined.emit(id, clue_id)
		return
	if clue_id != "":
		var perk := Skills.award("eagle_eye")
		if perk != "":
			_toast("مهارة جديدة: %s — تلميح مجاني مرة في كل قضية" % perk)
	spend_time("examine")
	object_examined.emit(id, clue_id)
	var found := GameState.items.collect_at_object(id)
	if not found.is_empty():
		_announce_items(found)
	elif clue_id == "":
		_toast("مفيش حاجة جديدة هنا")
	else:
		_toast("دليل جديد: %s" % str(GameState.engine.get_clue(clue_id).get("text", clue_id)))


## V19: the Forger's trace is found by hand at the start of each era (any active case): it is
## recorded for the finale, pinned in the notebook, and the inner voice asks the question.
func _found_forger_trace(object_id: String) -> bool:
	var tera := GameState.meta.trace_era_for_object(object_id)
	if tera == "":
		return false
	if not GameState.award_trace(tera):
		_toast("أثر المزوّر ده متسجّل عندك في الدفتر")
		return true
	var tr := GameState.meta.trace_for(tera)
	_toast("أثر المزوّر (%d/3): %s" % [GameState.traces.size(), str(tr.get("title_ar", ""))])
	var iv := GameState.meta.inner_voice(tera, "trace")
	InnerVoice.say((iv + " " if iv != "" else "") + "مين محتاج التزوير ده؟", -1, -1, self)
	GameState.save_game()
	return true


func _announce_items(ids: Array[String]) -> void:
	if ids.is_empty():
		return
	var names: Array[String] = []
	for id in ids:
		names.append(str(GameState.items.item(id).get("name_ar", id)))
	_toast("لقيت: %s  (اضغط I)" % "، ".join(names))


## One notice slot: a new message replaces the old one and restarts its timeout.
func _toast(msg: String) -> void:
	toast.text = msg
	toast.size = Vector2(toast.size.x, 0)  # shrink back after a longer message
	toast.visible = true
	_toast_timer.start(TOAST_SECONDS)

func _debug_end() -> void:
	var c := GameState.engine.case_data
	_on_accuse_confirmed([str(c.get("culprit_id", "")), str(c.get("motive_id", ""))])


## V16.1 guard inspector: created hidden; it shows only while on and a dialogue is open.
## ZAMAN_GUARD_DEMO=1 (recording/QA only) turns it on for this run and asks the prepared slip question.
func _setup_guard_inspector(layer: CanvasLayer) -> void:
	guard_inspector = GuardInspector.new()
	layer.add_child(guard_inspector)
	router.traced.connect(guard_inspector.show_trace)
	dialogue.visibility_changed.connect(func() -> void: guard_inspector.sync(dialogue.visible))
	guard_inspector.demo_requested.connect(_guard_demo)
	if OS.get_environment("ZAMAN_GUARD_DEMO") != "":
		GameState.prefs.guard_inspector = true
	_setup_stuck_nudge()


## V16.2 adaptive hint: every 15 s ask the NPC brain whether the player is stuck (no new clue,
## lie or fact for NpcBrain.STUCK_SEC); if so the inner voice points at the least-explored lead.
func _setup_stuck_nudge() -> void:
	var t := Timer.new()
	t.wait_time = 15.0
	t.timeout.connect(func() -> void:
		if _ui_open():
			return  # never over a panel; the lead waits for free roaming
		var line := GameState.brain.stuck_nudge(GameState.engine)
		if line != "":
			InnerVoice.say(line, -1, -1, self))
	add_child(t)
	t.start()


static func _is_inspector_key(k: InputEventKey) -> bool:
	return k.keycode == KEY_F2 or (k.keycode == KEY_G and k.ctrl_pressed)


## The scripted demo moment: the prepared question goes through the normal dialogue path.
func _guard_demo() -> void:
	if not dialogue.visible or dialogue.thinking:
		return
	dialogue.ask(AIRouter.DEMO_QUESTION)  # a scripted line is not the player's own question


## Screenshot hook: open the dialogue panel for one NPC with a sample reply showing.
func _debug_dialogue(id: String) -> void:
	var dnm := id
	for w: Dictionary in w3d.points if w3d else []:
		if str(w.get("id", "")) == id:
			dnm = str(w.get("name", id))
			break
	dialogue.open_for(id, dnm)
	# show the same greeting the character voice clip says (first offline greeting), so picture and sound match
	var line := DialoguePanel.greeting_line(router.bank.data if router != null and router.bank != null else {}, id)
	dialogue.show_reply(line if line != "" else "أهلاً بك يا غريب. اسأل ما تشاء، فالحقيقة لا تخاف من الأسئلة.")
	if OS.get_environment("ZAMAN_GUARD_DEMO") != "":
		get_tree().create_timer(1.0).timeout.connect(_guard_demo)


## V17.3: likely next lines to pre-generate at scene load (greetings and "I don't know" lines from the offline bank).
func _voice_warm_items() -> Array:
	var items: Array = []
	if router == null or router.bank == null:
		return items
	var npcs: Dictionary = router.bank.data.get("npcs", {})
	for id: String in npcs:
		for intent in ["greet", "unknown"]:
			var lines: Variant = (npcs[id] as Dictionary).get(intent, [])
			if lines is Array and not (lines as Array).is_empty() and not Sound.has_voice(str((lines as Array)[0])):
				items.append({"npc_id": id, "text": str((lines as Array)[0])})
	return items.slice(0, 12)

