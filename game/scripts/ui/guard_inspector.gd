class_name GuardInspector
extends PanelContainer
## V16.1 "عين الحارس": a small overlay above the dialogue that shows, for each NPC turn,
## which layer answered, the latency, the guard checks that ran, and any reply that was
## BLOCKED (its text, the reason in plain Arabic, and the safe reply that replaced it).
## Off by default; F2 / Ctrl+G or the Settings switch turns it on (GameState.prefs.guard_inspector).
## It only redraws when a turn ends (AIRouter.traced), so it costs nothing per frame.

signal demo_requested

const LAYER_NAMES := {
	"gemini": "جيميناي (سحابي)", "local": "نموذجنا المحلي", "cache": "الذاكرة المؤقتة",
	"bank": "بنك الردود المعتمدة", "mock": "تجريبي", "openai": "OpenAI", "demo": "زلّة مُعدّة للعرض",
}
const STANCE_AR := {"hostile": "قافل بقه", "afraid": "خايف", "warm": "مرتاحلك", "neutral": "عادي"}
const OFFLINE_REASONS := {
	"offline_mode": "وضع عدم الاتصال شغّال", "no_backend": "مفيش اتصال بالخادم",
	"backend_failed": "الخادم ما قدرش يرد رد سليم", "client_gate": "حارس اللعبة رفض رد الخادم",
	"anachronism": "رد ثابت على حاجة من غير عصرها",
}
const RED := "ff6b5a"
const GREEN := "7fd67f"
const DIM := "b8a98a"
const WIDTH := 340
const BOTTOM := 180.0  # the dialogue panel starts at y=184 (640x360 base): never cover it

var text: RichTextLabel
var demo_btn: Button
var last: Dictionary = {}
var dialogue_open: bool = false


func _ready() -> void:
	theme = UIKit.compact_theme(9)
	mouse_filter = Control.MOUSE_FILTER_STOP
	z_index = 5  # above transient toasts (rumour, clue) so the video frame stays readable
	var box := StyleBoxFlat.new()
	box.bg_color = Color(0.05, 0.06, 0.08, 0.92)
	box.border_color = UIKit.GOLD
	box.set_border_width_all(1)
	box.set_corner_radius_all(4)
	box.set_content_margin_all(5)
	add_theme_stylebox_override("panel", box)
	position = Vector2(8, 4)
	custom_minimum_size = Vector2(WIDTH, 0)
	size = Vector2(WIDTH, 0)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 2)
	add_child(v)
	var head := HBoxContainer.new()
	head.layout_direction = Control.LAYOUT_DIRECTION_RTL
	v.add_child(head)
	var title := Label.new()
	title.text = "عين الحارس"
	title.text_direction = Control.TEXT_DIRECTION_RTL
	title.add_theme_color_override("font_color", UIKit.GOLD)
	title.add_theme_font_size_override("font_size", 11)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	demo_btn = Button.new()
	demo_btn.text = "اختبار زلّة"
	demo_btn.tooltip_text = "يسأل سؤال مُعدّ ويوري الحارس وهو بيمسك زلّة"
	demo_btn.add_theme_font_size_override("font_size", 9)
	demo_btn.focus_mode = Control.FOCUS_NONE
	demo_btn.pressed.connect(func() -> void: demo_requested.emit())
	head.add_child(demo_btn)
	text = RichTextLabel.new()
	text.bbcode_enabled = true
	text.fit_content = true
	text.scroll_active = false
	text.text_direction = Control.TEXT_DIRECTION_RTL
	text.custom_minimum_size = Vector2(WIDTH - 10, 0)
	text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for k in ["normal_font_size", "bold_font_size"]:
		text.add_theme_font_size_override(k, 9)
	v.add_child(text)
	text.text = "[color=#%s]اسأل أي شخصية وهتشوف هنا مين رد، وإزاي الحارس راجع الرد.[/color]" % DIM
	sync()


func enabled() -> bool:
	return GameState.prefs.guard_inspector


func toggle() -> void:
	GameState.prefs.guard_inspector = not GameState.prefs.guard_inspector
	GameState.prefs.save()
	sync()


## Visible only while the inspector is on and a dialogue is open (or a QA hook forces it).
func sync(dialogue_visible: Variant = null) -> void:
	if dialogue_visible != null:
		dialogue_open = bool(dialogue_visible)
	visible = enabled() and dialogue_open


func show_trace(tr: Dictionary) -> void:
	last = tr
	if not enabled():
		return  # nothing to draw while hidden; the next turn after F2 fills it
	text.text = format_trace(tr)
	_fit.call_deferred()


## Grows upward over the HUD rather than down over the dialogue.
func _fit() -> void:
	reset_size()
	position.y = maxf(2.0, minf(4.0, BOTTOM - size.y))


## The trace as BBCode. Static so the tests can check the wording without a scene.
static func format_trace(tr: Dictionary) -> String:
	var lines: PackedStringArray = []
	var layer := str(tr.get("layer", ""))
	var who := str(LAYER_NAMES.get(layer, layer))
	if str(tr.get("model", "")) != "":
		who += "  [color=#%s](%s" % [DIM, tr["model"]]
		if str(tr.get("key", "")) != "":
			who += " · مفتاح %s" % tr["key"]
		who += ")[/color]"
	if bool(tr.get("rewrite", false)):
		who += "  [color=#%s]صاغ سطر معتمد من جديد[/color]" % DIM
	var t := "[b]اللي رد:[/b] %s  ·  %d مللي ثانية" % [who, int(tr.get("client_ms", 0))]
	if int(tr.get("server_ms", -1)) >= 0:
		t += " [color=#%s](الخادم %d)[/color]" % [DIM, int(tr["server_ms"])]
	lines.append(t)
	if str(tr.get("source", "")) != "online":
		var why := str(OFFLINE_REASONS.get(str(tr.get("offline_reason", "")), ""))
		lines.append("[color=#%s][b]أوفلاين:[/b] %s[/color]" % [_gold_hex(), why if why != "" else "رد من البنك المعتمد"])
	lines.append("[b]الفحوص:[/b] %s" % _checks_line(tr))
	if float(tr.get("semantic", -1.0)) >= 0.0:
		lines.append("[b]قرب المعنى من سر مقفول:[/b] %d%%" % int(round(float(tr["semantic"]) * 100.0)))
	var mt: Variant = tr.get("meters", null)
	if mt is Dictionary:  # V16.2 NPC brain: meters owned by code
		lines.append("[b]ثقة / خوف:[/b] %+d / %d  (%s)" % [int(mt.get("trust", 0)), int(mt.get("fear", 0)), STANCE_AR.get(str(mt.get("stance", "")), "")])
	if tr.has("action"):
		lines.append("[color=#%s][b]فعل مقبول:[/b] %s[/color]" % [GREEN, str((tr["action"] as Dictionary).get("type", ""))])
	if tr.has("action_dropped"):
		lines.append("[color=#%s][b]فعل مرفوض:[/b] %s[/color]" % [RED, _clip(str(tr["action_dropped"]), 50)])
	var blocked: Array = tr.get("blocked", [])
	for b: Dictionary in blocked:
		var src := "زلّة مُعدّة للعرض" if str(b.get("layer", "")) == "demo" else str(LAYER_NAMES.get(str(b.get("layer", "")), b.get("layer", "")))
		var by := "حارس اللعبة" if str(b.get("by", "")) == "client" else "حارس الخادم"
		lines.append("[color=#%s][b]اترفض (%s، من %s):[/b] «%s»[/color]" % [RED, by, src, _clip(str(b.get("text", "")), 70)])
		lines.append("[color=#%s]السبب: %s[/color]" % [RED, TruthGate.reason_ar(str(b.get("reason", "")))])
	if not blocked.is_empty():
		lines.append("[color=#%s][b]اتبدل بالرد الآمن:[/b] «%s»[/color]" % [GREEN, _clip(str(tr.get("final", "")), 70)])
	elif str(tr.get("source", "")) == "online":
		lines.append("[color=#%s]الرد عدّى من كل الفحوص[/color]" % GREEN)
	return "\n".join(lines)


static func _gold_hex() -> String:
	return UIKit.GOLD.to_html(false)


static func _checks_line(tr: Dictionary) -> String:
	var names: PackedStringArray = []
	var failed := {}
	for b: Dictionary in tr.get("blocked", []):
		failed[_check_of(str(b.get("reason", "")))] = true
	var seen := {}
	for c: Variant in Array(tr.get("server_checks", [])) + Array(tr.get("client_checks", [])):
		var key := str(c)
		if seen.has(key):
			continue
		seen[key] = true
		var col := RED if failed.has(key) else GREEN
		names.append("[color=#%s]%s[/color]" % [col, TruthGate.CHECK_NAMES.get(key, key)])
	if names.is_empty():
		return "[color=#%s]ردود البنك متراجعة قبل كده (مفيش ذكاء اصطناعي في الدور ده)[/color]" % DIM
	return "، ".join(names)


## Which check a reason code belongs to (to colour it red).
static func _check_of(reason: String) -> String:
	var head := reason.split(":")[0]
	match head:
		"too_long":
			return "length"
		"anachronism":
			return "era_words"
		"anachronism_sem":
			return "era_words_sem"
		"locked_fact", "leaked_text":
			return "locked_facts"
		"leaked_sem":
			return "locked_facts_sem"
		"hidden_truth":
			return "hidden_truth"
		"culprit_named":
			return "culprit"
		"bad_lie":
			return "lie_ids"
		"fact_not_allowed":
			return "fact_ids"
	return head


static func _clip(s: String, n: int) -> String:
	s = s.replace("\n", " ").replace("[", "(").replace("]", ")")
	return s if s.length() <= n else s.substr(0, n) + "..."
