extends GutTest
## V20 «سؤال ذكي»: only a typed question on the topic unlocks the bonus fact, once, with a code-set reward.


func _sq() -> SmartQuestions:
	return SmartQuestions.load_default()


func test_every_main_npc_has_one() -> void:
	var sq := _sq()
	for era_id in ["prehistoric", "pharaonic", "fatimid"]:
		var c := sq.count_in(era_id)
		assert_gt(c.y, 4, "era %s has bonus facts" % era_id)


func test_typed_topic_unlocks_once() -> void:
	var sq := _sq()
	var r := sq.try_typed("fatimid", "hasan", "إيه حكاية مركبك ده؟", true)
	assert_false(r.is_empty(), "typed question about the boat unlocks")
	assert_gt(int(r["coins"]), 0)
	assert_ne(str(r["line"]), "")
	assert_true(sq.try_typed("fatimid", "hasan", "مركبك تاني", true).is_empty(), "only once")
	assert_eq(sq.notes("fatimid").size(), 1)


func test_chip_never_unlocks() -> void:
	var sq := _sq()
	assert_true(sq.try_typed("prehistoric", "oba", "الجرح ده من إيه؟", false).is_empty())
	assert_false(sq.try_typed("prehistoric", "oba", "الجرح ده من إيه؟", true).is_empty())


func test_whole_words_only() -> void:
	var w := IntentMatcher.normalize("المكان ده بعيد قوي").split(" ", false)
	assert_false(SmartQuestions.pattern_hits("العيد", w), "بعيد is not العيد")
	var w2 := IntentMatcher.normalize("بتعرفوا الطريق بالنجوم؟").split(" ", false)
	assert_true(SmartQuestions.pattern_hits("النجوم", w2), "a glued clitic still matches")
	var w3 := IntentMatcher.normalize("ايه اول صيد ليك").split(" ", false)
	assert_true(SmartQuestions.pattern_hits("اول صيد", w3), "all words of a pattern")
	assert_false(SmartQuestions.pattern_hits("اول صيد", IntentMatcher.normalize("اول مره").split(" ", false)))


func test_off_topic_and_wrong_npc() -> void:
	var sq := _sq()
	assert_true(sq.try_typed("pharaonic", "bata", "انت كنت فين امبارح", true).is_empty())
	assert_true(sq.try_typed("pharaonic", "nobody", "الزحافه", true).is_empty())


func test_save_roundtrip() -> void:
	var sq := _sq()
	sq.try_typed("pharaonic", "hori", "فرقتك اسمها ايه", true)
	var sq2 := _sq()
	sq2.from_dict(sq.to_dict())
	assert_eq(sq2.count_in("pharaonic").x, 1)
