extends GutTest


func test_direction_from_vector() -> void:
	var s := CharacterSprite.new()
	add_child_autofree(s)
	s.set_direction_from_vector(Vector2(1, 0))
	assert_eq(s.facing, CharacterSprite.Dir.RIGHT)
	s.set_direction_from_vector(Vector2(-1, 0))
	assert_eq(s.facing, CharacterSprite.Dir.LEFT)
	s.set_direction_from_vector(Vector2(0, 1))
	assert_eq(s.facing, CharacterSprite.Dir.DOWN)
	s.set_direction_from_vector(Vector2(0, -1))
	assert_eq(s.facing, CharacterSprite.Dir.UP)


func test_walk_toggles_dust_and_frame() -> void:
	var s := CharacterSprite.new()
	add_child_autofree(s)
	s.set_walking(true)
	assert_true(s._dust.emitting)
	s.set_walking(false)
	assert_false(s._dust.emitting)
	assert_eq(s.frame, 0)


func test_player_has_character_sprite() -> void:
	var p := Player.new()
	add_child_autofree(p)
	assert_true(p.sprite is CharacterSprite)
