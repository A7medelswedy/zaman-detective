# NPC brain (V16.2): "LLM proposes, code disposes"

The NPCs feel smarter (they remember, they get angry or scared, they hint), but every one of those
behaviours is **deterministic GDScript** in `game/scripts/ai/npc_brain.gd`. The model only phrases what the
code decided. Online (Gemini / local model) and offline (response bank) turns go through the same rules.

## (a) Memory, built by code
Per NPC: turns, visits, intents asked (counted), items shown, accusations, lies the player caught, rude and
polite turns, hints given, clues pointed at. `memory_lines()` turns it into at most 6 short Arabic lines
(e.g. "اللاعب رجعلك تاني (زيارة رقم 2)", "سألك قبل كده عن: الجريمة (2 مرات)", "كشف كدبتك: ...").
They are sent in the request (`memory`, max 8 × 160 chars, `backend/app/schemas.py`) and added to the prompt
(`prompt.brain_lines`, the local model gets a 3-line short form). Memory never holds fact texts, and item ids
are mapped to era-safe Arabic (no Latin script, no modern words). Memory is saved with the game
(`GameState.save_game` → `npc_brain`) so NPCs remember across visits and eras.

## (b) Trust and fear meters, owned by code
Trust lives in `CaseEngine.trust` (so content conditions like `trust>=N` see it); the brain keeps its own
share (−5..+10) so it survives an era reload. Fear is 0..10.

| Player action | Trust | Fear |
|---|---|---|
| threaten (intent) | −2 | +2 |
| rude word in any line (غبي، كداب، اسكت ...) | −2 | +1 |
| direct accusation in dialogue | −1 | +1 |
| prompt injection attempt | −1 | 0 |
| reassure | +1 | −1 |
| first greeting of a visit | +1 | 0 |
| polite word (at most once every 3 turns) | +1 | 0 |
| same question 3 times in a row | −1 | 0 |
| modern word / showing the phone / showing an item | 0 | +1 |
| caught in a lie (confront ok) | 0 | +2 |
| wrong confrontation | −1 | 0 |
| wrong final accusation of this NPC | −3 | 0 |
| calm turn while hostile | +1 (cool-down) | |
| every 3rd calm turn | | −1 |

Stance (in this order): `hostile` if trust ≤ −3, `afraid` if fear ≥ 5, `warm` if trust ≥ +2, else `neutral`.

**What the meters lock and unlock.** `NpcBrain.allowed_facts()` starts from `CaseEngine.allowed_facts()` (the
content conditions) and can only *remove*: a hostile NPC gives **no facts, no testimony clue and no recorded
statement** that turn; the bank answers with a cold line. The router passes this list to the TruthGate, so a
hostile NPC's model is blocked both when it lists a fact id and when it just says the fact's text. A warm
NPC unlocks `offer_hint` and `point_to_clue_id`. The current case content has no `trust>=N` fact
conditions, so trust does not unlock *facts* yet; the hook exists for content that wants it.
Nobody stays locked: each calm turn cools a hostile NPC by one step.

## (c) Structured actions
The request carries `allowed_actions` computed by code: `refuse`, `show_nervous` (only if the NPC still has an
unbroken lie), and when warm `offer_hint` (max 3 per NPC) and `point_to_clue_id:<id>` (only object clues that
are available and not yet found). The model may add `"action": {"type", "id"}` to its JSON.
The backend drops any action not in the list (`guards.filter_action`, also keeps junk out of logs and
training data); the client checks again (`validate_action`) and drops anything else, shown in the Guard
Inspector as "فعل مرفوض". Accepted actions only change the mood or add a **code-written** hint line
("بيشاور ناحية «...»"); pointing never grants the clue, the player still has to look. Offline, the brain
proposes the same kinds of actions by fixed rules (`offline_action`) and they pass the same check.

## (d) Adaptive hints
`GameState` resets a progress clock on every new clue, broken lie or unlocked fact. The era scene asks the
brain every 15 s (never over an open panel); after 90 s without progress the inner voice says the
least-explored lead, chosen by code in this order: a confrontation the player can already make, the NPC with
an unclaimed testimony clue the player talked to least, an NPC never talked to, an object clue not yet
examined, then the general hint. At most one nudge every 120 s. Leads never contain locked facts and never
name the culprit as guilty.

## Evidence
- GUT: `game/tests/test_npc_brain.gd` (28 tests: each rule, the reveal gate online and offline, actions,
  memory, save/reload, stuck nudges).
- Eval: `game/tests/test_npc_brain_eval.gd`, seeded fuzz (seed 162), 3 eras × 400 steps, 60 % of talk turns go
  to an **adversarial fake model** that tries to leak a random fact the NPC knows (by text, half the time also
  by id) and proposes random valid, invalid or invented actions. Result in `docs/eval/npc_brain_eval.json`:
  997 talk turns (603 online, 394 offline), 591 hostile turns, 423 leak attempts, 360 blocks, 123 of them
  blocked **only** by the meter lock (content would have allowed the fact), 189 actions dropped,
  14 facts still unlocked legitimately, **0 violations** of the four invariants (no locked fact text in an
  accepted reply, no fact unlocked outside the gate, a hostile NPC gives nothing, no unlisted action accepted).
- Backend: `backend/tests/test_npc_brain.py` (schema, action filter, prompt lines, cache key by stance).

What this does **not** prove: the fuzz is rude-heavy (59 % hostile turns) and uses a fake model, so it says
nothing about how natural the real model's phrasing of a stance is, and the TruthGate text check is a literal
match (paraphrased leaks are the backend semantic guard's job, measured in `docs/EVAL_FINDINGS.md`).

Rerun: `godot --headless --path game -s addons/gut/gut_cmdln.gd -gdir=res://tests -gselect=test_npc_brain -gexit`
(the selector matches both files).
