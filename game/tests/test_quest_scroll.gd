extends GutTest
## V8.4: quest log is a papyrus scroll inside the notebook.


func test_scroll_is_opaque() -> void:
	assert_eq(QuestScroll.scroll_box().bg_color.a, 1.0)


func test_marks() -> void:
	assert_ne(QuestScroll.mark_for(true), QuestScroll.mark_for(false))


func test_notebook_has_scroll() -> void:
	var nb := Notebook.new()
	add_child_autofree(nb)
	assert_not_null(nb.quest_scroll)
