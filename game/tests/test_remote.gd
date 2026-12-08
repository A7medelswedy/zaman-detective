extends GutTest
## T1.4: the router accepts valid online replies and records lies; rejects bad ones -> offline.

var _reply: Dictionary = {}


func _fake(_npc: String, _text: String) -> Dictionary:
	return _reply


func _router() -> AIRouter:
	GameState.load_era("pharaonic")
	GameState.online = true
	GameState.offline_mode = false
	var r := AIRouter.new(OfflineBank.load_for_era("pharaonic"))
	r.remote = _fake
	return r


func test_valid_online_reply_records_lie() -> void:
	var r := _router()
	_reply = {"say": "ماسبتش خيمتي", "revealed_fact_ids": [], "used_lie_ids": ["l_senenmut_never_left"]}
	var res: Dictionary = await r.talk("senenmut", "كنت فين")
	assert_eq(res["source"], "online")
	assert_eq(GameState.engine.recorded_statements.size(), 1)
	assert_true(GameState.online)


func test_locked_fact_rejected_goes_offline() -> void:
	var r := _router()
	_reply = {"say": "x", "revealed_fact_ids": ["f_scribe_absent"]}
	var res: Dictionary = await r.talk("senenmut", "كنت فين")
	assert_ne(res["source"], "online")
	assert_false(GameState.online)
	assert_false(GameState.engine.unlocked_facts.has("f_scribe_absent"))


func test_foreign_lie_rejected() -> void:
	var r := _router()
	_reply = {"say": "x", "used_lie_ids": ["l_neferet_in_temple"]}
	var res: Dictionary = await r.talk("senenmut", "كنت فين")
	assert_ne(res["source"], "online")
	assert_false(GameState.online)


func test_empty_remote_goes_offline() -> void:
	var r := _router()
	_reply = {}
	var res: Dictionary = await r.talk("senenmut", "السلام عليكم")
	assert_ne(res["source"], "online")
	GameState.online = true
