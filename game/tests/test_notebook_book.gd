extends GutTest
## V8.4: notebook is an open book with opaque pages and pinned clue cards.


func test_pages_are_opaque() -> void:
	assert_eq(Notebook.page_box().bg_color.a, 1.0)
	assert_eq(Notebook.cover_box().bg_color.a, 1.0)
	assert_eq(Notebook.clue_card_box().bg_color.a, 1.0)


func test_book_has_clue_list_and_text() -> void:
	var nb := Notebook.new()
	add_child_autofree(nb)
	assert_not_null(nb.clue_list)
	assert_not_null(nb.text)
