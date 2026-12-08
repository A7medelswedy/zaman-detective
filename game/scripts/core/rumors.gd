class_name Rumors
extends RefCounted
## V4.4 rumor board + faction trust. Pure data/logic, no UI.
## Rumors are heard from NPCs (or created by the player's deeds). A rumor is
## "true" or "false" (decided by data, never by the LLM). Spreading a false rumor
## lowers the trust of the faction it targets; verifying it with a clue exposes it.

const FACTIONS := {
	"prehistoric": [
		{"id": "hunters", "name": "الصيادون"},
		{"id": "gatherers", "name": "الجامعون"},
	],
	"pharaonic": [
		{"id": "priests", "name": "الكهنة"},
		{"id": "artisans", "name": "الحرفيون"},
	],
	"fatimid": [
		{"id": "merchants", "name": "التجار"},
		{"id": "scholars", "name": "العلماء"},
	],
}

const RUMORS: Array[Dictionary] = [
	{"id": "r_fire_gift", "era": "prehistoric", "text": "يقولون إن الغريب يعرف سر النار.", "true": true, "faction": "gatherers", "source": "كبيرة الجامعين"},
	{"id": "r_stone_curse", "era": "prehistoric", "text": "حجر النار ملعون ومن يمسّه يمرض.", "true": false, "faction": "hunters", "source": "صياد حاقد"},
	{"id": "r_temple_gold", "era": "pharaonic", "text": "الكهنة يخبّئون ذهب المعبد في سرداب.", "true": false, "faction": "priests", "source": "نقّاش في السوق"},
	{"id": "r_scribe_forged", "era": "pharaonic", "text": "الكاتب زوّر ختم المعبد.", "true": true, "faction": "artisans", "source": "حامل البردي"},
	{"id": "r_dinar_light", "era": "fatimid", "text": "دنانير الخان أخفّ من وزنها.", "true": true, "faction": "merchants", "source": "صرّاف الحيّ"},
	{"id": "r_azhar_closed", "era": "fatimid", "text": "الأزهر سيُغلق أبوابه أمام الطلبة.", "true": false, "faction": "scholars", "source": "خادم المسجد"},
]

const MIN_TRUST := -3
const MAX_TRUST := 3

var heard: Array[String] = []
var verified: Array[String] = []  # rumor ids the player checked against a clue
var trust: Dictionary = {}  # faction id -> int


static func rumor(id: String) -> Dictionary:
	for r in RUMORS:
		if r["id"] == id:
			return r
	return {}


static func rumors_for_era(era_id: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for r in RUMORS:
		if r["era"] == era_id:
			out.append(r)
	return out


static func factions_for_era(era_id: String) -> Array:
	return FACTIONS.get(era_id, [])


static func faction_name(faction_id: String) -> String:
	for era in FACTIONS:
		for f in FACTIONS[era]:
			if f["id"] == faction_id:
				return f["name"]
	return ""


func hear(id: String) -> bool:
	if heard.has(id) or rumor(id).is_empty():
		return false
	heard.append(id)
	return true


## Check a heard rumor against evidence. Returns "true", "false" or "" (not heard/already done).
## Verifying a FALSE rumor clears the faction's name (+1 trust); a TRUE one gives +1 to the
## faction that told it. Result is data-driven; the LLM never decides.
func verify(id: String) -> String:
	var r := rumor(id)
	if r.is_empty() or not heard.has(id) or verified.has(id):
		return ""
	verified.append(id)
	change_trust(r["faction"], 1)
	return "true" if r["true"] else "false"


## Believing/spreading a false rumor hurts the targeted faction.
func spread(id: String) -> bool:
	var r := rumor(id)
	if r.is_empty() or not heard.has(id):
		return false
	change_trust(r["faction"], 1 if r["true"] else -1)
	return true


func change_trust(faction_id: String, delta: int) -> int:
	var v: int = clampi(int(trust.get(faction_id, 0)) + delta, MIN_TRUST, MAX_TRUST)
	trust[faction_id] = v
	return v


func trust_of(faction_id: String) -> int:
	return int(trust.get(faction_id, 0))


## Short label for the board: hostile / neutral / friendly.
func attitude(faction_id: String) -> String:
	var t := trust_of(faction_id)
	if t <= -2:
		return "عدائي"
	if t >= 2:
		return "ودود"
	return "محايد"


func board(era_id: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for r in rumors_for_era(era_id):
		if heard.has(r["id"]):
			var row := r.duplicate()
			row["verified"] = verified.has(r["id"])
			out.append(row)
	return out


## Next unheard rumor of an era gets heard (called after each NPC talk). Returns its id or "".
func hear_next(era_id: String) -> String:
	for r in rumors_for_era(era_id):
		if hear(r["id"]):
			return r["id"]
	return ""


## Extra line an NPC adds when a faction of the era distrusts the player (data-driven).
func tone_line(era_id: String) -> String:
	for f in factions_for_era(era_id):
		if trust_of(f["id"]) <= -2:
			return "(%s لا يثقون بك.)" % f["name"]
	return ""


## Text block for the notebook: factions and the rumor board of an era.
func board_text(era_id: String) -> String:
	var lines: PackedStringArray = ["الفصائل:"]
	for f in factions_for_era(era_id):
		lines.append("• %s: %s" % [f["name"], attitude(f["id"])])
	lines.append("")
	lines.append("لوحة الإشاعات:")
	var rows := board(era_id)
	if rows.is_empty():
		lines.append("• لا إشاعات بعد.")
	for r in rows:
		var mark := ""
		if r["verified"]:
			mark = " [+] صحيحة" if r["true"] else " [x] كاذبة"
		lines.append("• «%s» — %s%s" % [r["text"], r["source"], mark])
	return "
".join(lines)


func to_dict() -> Dictionary:
	return {"heard": heard, "verified": verified, "trust": trust}


func from_dict(d: Dictionary) -> void:
	heard.assign(SaveSafe.strs(d.get("heard", [])))  # V17.4
	verified.assign(SaveSafe.strs(d.get("verified", [])))
	trust = SaveSafe.num_map(d.get("trust", {}))
