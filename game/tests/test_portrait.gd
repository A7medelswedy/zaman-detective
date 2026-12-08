extends GutTest


func test_portrait_moods_follow_reply() -> void:
	var p := DialoguePanel.new()
	add_child_autofree(p)
	p.open_for("x", "X")
	assert_eq(p.portrait.mood, "calm")
	p.show_thinking()
	assert_eq(p.portrait.mood, "thinking")
	p.show_reply("hi", "angry")
	assert_eq(p.portrait.mood, "angry")
	p.portrait.mood = "bogus"
	assert_eq(p.portrait.mood, "calm")
