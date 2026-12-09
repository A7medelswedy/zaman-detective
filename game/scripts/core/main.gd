class_name Main
extends Node
## Main game controller: handles era transitions, portal hub, and overall flow.

signal game_started
signal era_completed(era_id: String)

var current_scene: Node = null
var _loading_era := false
var era_scenes: Dictionary = {
	"prehistoric": "res://scenes/eras/prehistoric.tscn",
	"pharaonic": "res://scenes/eras/pharaonic.tscn",
	"fatimid": "res://scenes/eras/fatimid.tscn",
}
var hub_scene: PackedScene = preload("res://scenes/hub.tscn")


func _ready() -> void:
	if OS.has_feature("web"):
		Engine.max_fps = 30  # web fix (9 Dec): half the main-thread and GPU load, the browser stays responsive
	UIKit.apply(get_tree(), "")
	UIKit.hook_button_sounds(get_tree())
	# Initialize GameState if needed
	if GameState.current_era == "":
		# First run - show intro then start prehistoric
		_show_intro()
	else:
		# Resume from save or continue
		_continue_game()


func _show_intro() -> void:
	var t := TitleScreen.new()
	current_scene = t
	add_child(t)
	t.new_game.connect(
		func() -> void:
			t.queue_free()
			current_scene = null
			_show_clock_room_intro()
	)
	t.continue_game.connect(
		func() -> void:
			t.queue_free()
			current_scene = null
			GameState.load_game()
			if GameState.fragments.size() > 0:
				_show_hub()
			else:
				_start_era("prehistoric")
	)
	t.archive_requested.connect(
		func() -> void:
			var a := ArchiveScreen.new(GameState.codex)
			a.closed.connect(a.queue_free)
			a.slot_load.connect(
				func(slot: int) -> void:
					a.queue_free()
					t.queue_free()
					current_scene = null
					GameState.load_game(slot)
					if GameState.fragments.size() > 0:
						_show_hub()
					else:
						_start_era("prehistoric")
			)
			t.add_child(a)
	)
	t.settings_requested.connect(
		func() -> void:
			var s := Settings.new()
			s.visible = true
			s.closed.connect(s.queue_free)
			t.add_child(s)
	)


func _show_clock_room_intro() -> void:
	var intro := ClockRoomIntro.new()
	current_scene = intro
	add_child(intro)
	intro.finished.connect(
		func() -> void:
			intro.queue_free()
			current_scene = null
			_start_era("prehistoric")
	)


## F5 quicksave to slot 1 (in-game save).
func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F5:
		if GameState.current_era != "":
			GameState.save_game(1)


func _continue_game() -> void:
	# If we have fragments but no current era, show hub
	if GameState.fragments.size() > 0 and GameState.current_era == "":
		_show_hub()
	elif GameState.current_era != "":
		# Resume current era
		_start_era(GameState.current_era)
	else:
		_start_era("prehistoric")


func _start_era(era_id: String) -> void:
	if not era_scenes.has(era_id):
		push_error("Unknown era: %s" % era_id)
		return
	if current_scene != null:
		ScreenFX.portal_travel(self, _load_era_behind_card.bind(era_id))  # time-portal cinematic
	else:
		_load_era_behind_card(era_id)


## Building an era blocks for 2-3 s, so a loading card is drawn first.
func _load_era_behind_card(era_id: String) -> void:
	if not ScreenFX.enabled():
		_swap_era(era_id)
		return
	if _loading_era:
		return
	_loading_era = true
	var card := ScreenFX.loading_card(self)
	await get_tree().process_frame
	await get_tree().process_frame
	_swap_era(era_id)
	await get_tree().process_frame
	card.queue_free()
	_loading_era = false


func _swap_era(era_id: String) -> void:
	UIKit.apply(get_tree(), era_id)

	# Load the era scene
	var scene_path: String = era_scenes[era_id]
	var scene_resource: PackedScene = ResourceLoader.load(scene_path) as PackedScene
	if scene_resource == null:
		push_error("Failed to load era scene: %s" % scene_path)
		return

	var new_scene = scene_resource.instantiate()
	new_scene.era_id = era_id  # Set era_id on the scene instance

	# Replace current scene
	if current_scene:
		current_scene.queue_free()

	current_scene = new_scene
	add_child(current_scene)

	# Connect era completion signal
	current_scene.connect("era_completed", _on_era_completed)  # the signal carries the era id itself


func _show_hub() -> void:
	UIKit.apply(get_tree(), "")
	if current_scene:
		current_scene.queue_free()

	current_scene = hub_scene.instantiate()
	add_child(current_scene)

	current_scene.era_selected.connect(_on_era_selected)
	current_scene.finale_requested.connect(_show_finale)


func _show_finale() -> void:
	if current_scene:
		current_scene.queue_free()
	var f := FinaleScreen.new()
	current_scene = f
	add_child(f)
	f.finished.connect(func(_id: String) -> void: _show_hub())


func _on_era_selected(era_id: String) -> void:
	_start_era(era_id)


func _on_era_completed(era_id: String) -> void:
	era_completed.emit(era_id)
	# Show portal hub after a brief delay
	get_tree().create_timer(1.0).timeout.connect(_show_hub)  # V20: no Timer node left behind per era