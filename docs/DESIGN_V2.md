# DESIGN_V2 — Meta-plot, Clock, Law, Length, Data model (V0.1)

Companion docs: `VISION_V2.md` (brief), `ITEMS_COURT_V2.md` (items/courtroom). Principle unchanged: **LLM phrases; code decides truth, verdicts and time.**

## A. Meta-plot: "The Forger"
- **Who travels:** the player (2026 student, pulled by the broken portal) and **the Forger**, an unseen traveler who crosses deliberately.
- **What the Forger wants:** to plant one forged "source" per era so the recorded past is replaced by a convenient one. Revealed as the Archivist's former apprentice ("history belongs to whoever writes it down"). Each local crime is a side effect of a forgery whose tell is anachronistic (wrong ink, a title 500 years early, a seal that doesn't exist yet).
- **Hub:** "غرفة الساعة" under a Cairo archive; the Archivist (tutorial mentor, hides that they know the Forger). Each solved case restores a portal fragment and a hub detail.

| Act | Era | Local case | Forger trace | Echo forward |
|---|---|---|---|---|
| I | Prehistoric | stolen fire-stone | too-clean carved mark | verdict decides if a legend survives |
| II | Pharaonic | stolen papyrus / tomb-robbery trial | ink with a Ptolemaic title | a scribe's name becomes a Fatimid family |
| III | Fatimid | forged waqf deed | paper watermark centuries early | clears/condemns a market family |
| Finale | Clock Room | confrontation | 3 traces form one signature | choose ending |

- **Finale (deterministic):** requires `fragments==3`, `traces==3`; ending computed from `mercy` and `trust_total` flags.
- **Ending 1 Keeper (حارس الزمن):** expose the Forger, record restored, hub fully restored.
- **Ending 2 Witness (الشاهد):** (high `mercy`, Forger's motive understood) let one truth-preserving forgery stand in exchange for the Archivist's confession; bittersweet end card.
- Both end with 2-3 lines of verified history.

## B. Clock
- A day = 6 slots: `dawn, morning, noon, afternoon, dusk, night`. Case deadline = (day, slot), typical 2 days.
- **Costs (slots):** short talk 0; long interrogation 1; search a location 1; travel adjacent 0 / far 1; rest 1-3; confront at court 0 (ends case). Defaults in code, overridable in yaml.
- **Schedules:** `npc.schedule: {slot: location}`; the era loader places NPCs deterministically by slot. Some clues exist only at certain slots/locations.
- **Deadline:** the trial starts at the deadline with the evidence in hand. Missing it is **not game over**: weak evidence makes court harder, may convict an innocent (echo flag `injustice`); retry in the era is possible at a cost, never soft-locked.
- **UI:** HUD clock + sun/moon; day-night tint by slot (V1.4).
- **Code:** `scripts/core/clock.gd` (`slot`, `day`, `advance(cost)`, `slot_changed`, `is_past_deadline()`), serialized in saves. Pure code; works offline.

## C. Law: evidence and procedure
Each era has a `law` block. The court runs a deterministic procedure; the LLM only voices judge/witnesses.

| Era | Court | Key rules |
|---|---|---|
| Prehistoric | elders' council at the fire (tribal custom) | 2 witnesses OR an object of the accused; oath on the sacred stone; a stranger's word counts half; exile instead of death if elders' trust is high |
| Pharaonic | vizier's court, Maat (qenbet-style) | written deposition needs scribe + seal; oath by Pharaoh's life; kin testimony inadmissible; temple sanctuary (no seizure inside); statute of limitation; forged seal voids the case |
| Fatimid | qadi + muhtasib (hisba) | 2 just witnesses (`udul`) or a notarized document; oath may be demanded of the defendant; jurisdiction (market fraud → muhtasib, deed → qadi; wrong venue = dismissed); tampered deed inadmissible once detected |

**Procedure (code):** venue → charge (culprit + motive) → present evidence (each item tagged `admissible/forged/chain_ok`) → call witnesses (count, kin, credibility) → opposing objection → verdict via a pure function `Court.verdict(case, charge, evidence, witnesses, state)`.

**Loopholes:** right culprit but wrong procedure (1 witness instead of 2, wrong court, forged item shown, oath skipped) → acquittal, one reopen allowed. Wrong culprit but a loophole frees the innocent (sanctuary, kin ban, statute, oath right). Every case ships ≥1 loophole; validator checks both truth path and loophole path are reachable before the deadline.

**Scoring:** `justice` (right person), `legality` (proper procedure), `mercy`. Fragment granted for justice OR a legally sound acquittal of the innocent; rating uses all three. Laws are simplified paraphrases of documented practice (Deir el-Medina, Fatimid hisba/qadi); end card cites the basis; no mockery of religion.

## D. Length and difficulty
- Target **60-90 min**: hub tutorial 5; each era 15-22 (explore 8, investigate 7, court 5); hub between eras 3 x3; finale 7; optional side cases +10-15.
- **Story path:** deadline x1.5, hints on, the Archivist prompts loopholes. **Detective path:** tight deadline, no hints, forgeries must be spotted by the player, objections hidden. Stored in `GameState.difficulty`; changes numbers only, not content.
- **Cut order if late:** side cases → second ending → Fatimid map depth. Vertical slice = one era end-to-end with clock + court.

## E. Data model changes
Additive: a missing block means "no clock / default law" so v1 content still builds.
```yaml
clock:
  slots: [dawn, morning, noon, afternoon, dusk, night]
  deadline: { day: 2, slot: dusk }
  costs: { interrogate: 1, search: 1, travel: 1, rest: 1 }
locations:   # replaces map.areas (V2.1/V2.2)
  - { id: workers_fire, name_ar: "...", adjacent: [scribe_tent], open_slots: [dawn, morning], locked_until: null }
npcs[].schedule: { dawn: workers_fire, noon: scribe_tent, dusk: temple_corner }
clues[].available: { location: scribe_tent, slots: [noon, afternoon], requires: [rumor_x] }  # >=2 acquisition paths
law:
  court: vizier_maat
  min_witnesses: 2
  oath_required: true
  inadmissible: [kin_testimony, forged_seal]
  jurisdiction: temple_court
  statute_days: 3
  sanctuary_locations: [temple_corner]
  loopholes: [{ id: kin_ban, rule: kin_testimony, frees: [neferet], hint_clue: c_sister }]
forger_trace: { clue_id: c_ptolemaic_ink }   # counts toward the finale
```
**Validator additions (`tools/validator.py`):**
1. Schedule slots and locations exist; each NPC reachable at ≥1 slot before the deadline.
2. Every required clue has ≥2 acquisition paths reachable before the deadline (BFS over location x slot); no soft-lock.
3. `solve()` extended: the truth path AND ≥1 loophole path both reach a valid verdict.
4. Law consistency: `min_witnesses` ≤ available non-kin witnesses; `frees` ids and sanctuary locations exist.
5. Exactly one `forger_trace` per era.
6. Forbidden-concept scan on all new text fields.

**Godot:** `Clock`, `Court` (pure, table-driven GUT tests mirroring validator `solve()` so they cannot diverge), `era_loader` reads `locations`/`schedule`, `GameState` gains `slot, day, difficulty, traces, mercy, legality`, save version bump with default migration.

## F. Feasibility (3 weeks)
- Week 1: Clock, schedules, data model, validator on pharaonic.
- Week 2: Court procedure, loopholes, endings; port to the other eras.
- Week 3: content polish, difficulty, headless random-play sim (assert solvable, no soft-lock), evals.
- Main risk is content volume (3 eras x schedules x loopholes): author pharaonic fully first, template the rest.
