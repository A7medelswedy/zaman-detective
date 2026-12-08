extends GutTest


func test_juice_helpers_run_and_clean_up() -> void:
	var host := Control.new()
	add_child_autofree(host)
	var o := Juice.objection(host)
	assert_not_null(o)
	var c := Juice.clue_popup(host, "مفتاح")
	assert_true(c.text.contains("مفتاح"))
	Juice.shake(host)
	Juice.pop_in(host)
	await wait_seconds(0.2)
	assert_true(is_instance_valid(host))


func test_dialogue_blips_and_popin() -> void:
	var d := DialoguePanel.new()
	add_child_autofree(d)
	d.open_for("x", "س")
	d.show_reply("اهلا بيك يا غريب في بلدنا")
	await wait_seconds(0.1)
	d.finish_typing()
	assert_eq(d.body.visible_characters, -1)
