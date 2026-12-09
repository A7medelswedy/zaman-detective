# Architecture — Zaman Detective (Godot 4)

## 1. Overview
```
 ┌──────────────── Godot client (web export or desktop) ─────────────────┐
 │ World: TileMapLayer, Player, NPCs, Interactables, Camera2D, lights     │
 │ UI: DialoguePanel (RTL), Notebook, Inventory, InnerVoice, Settings     │
 │ CORE (all game truth): GameState autoload, CaseEngine, Confront,       │
 │                        Timeline (echoes), EraLoader  ← game/data/*.json │
 │ AI: AIRouter ─┬─ AIClient (HTTP) ──────────────▶ backend (online)      │
 │               ├─ LocalModel (final round, desktop only, llama.cpp)     │
 │               └─ OfflineBank + IntentMatcher (always available)        │
 └────────────────────────────────────────────────────────────────────────┘
                                   │ HTTPS JSON
 ┌──────────── Backend: AI service only (FastAPI, Docker) ──────────────┐
 │ /npc/talk  /inner-voice  /health                                    │
 │ PromptBuilder → L1 SemanticCache → L2 primary LLM → L3 fallback LLM  │
 │ Guards (era words, fact leakage, injection) · Logger → logs/, data/  │
 └──────────────────────────────────────────────────────────────────────┘
 Build time (Python tools): content/*.yaml → Validator → build_content.py → game/data/*.json
                            pregen.py → offline bank + case pool + training data
```
**Key idea:** the client owns the truth and the gameplay, and works with no backend at all. The backend only makes dialogue richer.

## 2. Content pipeline
1. Author `content/eras/<era>.yaml` (see `pharaonic.yaml`) and `content/offline/<era>.yaml`.
2. `python tools/validator.py content/eras/<era>.yaml` checks the schema + solvability (§4).
3. `python tools/build_content.py` validates everything and writes `game/data/eras/<era>.json`, `game/data/offline/<era>.json`, `game/data/cases/<era>/*.json` (the generated case pool), and `game/data/manifest.json`. **CI rule: build fails ⇒ no commit.**
4. The backend loads the same compiled JSON (copied into its Docker image) so the prompts match the client's state.

## 3. Data model (JSON; Pydantic in tools/backend, Dictionary/Resource classes in GDScript)
- `Fact {id, text, era}`
- `Lie {id, npc_id, false_statement, hides_fact, kind: guilty|protective}`
- `Clue {id, text, source: object|npc, location_or_npc, contradicts: [lie_id], requires: [ "lie_broken:<id>" | "echo:<flag>" | "<clue_id>" ]}`
- `NPCSpec {id, name, role, persona, knows: [fact_id], secret, lies: [lie_id], reveal_conditions: {fact_id: "always" | "after_lie_broken:<id>" | "trust>=N" | "echo:<flag>"}, trust}`
- `Case {era, title, premise, culprit_id, motive_id, motive_options, facts, lies, clues, npcs, solution_path}`
- `NPCReply {say (≤60 words), mood: calm|nervous|angry|afraid|amazed|sad|proud, revealed_fact_ids, used_lie_ids, anachronism_reaction: bool}`
- `TalkRequest {era, case_id, npc_id, player_text, shown_item?, state: {broken_lie_ids, unlocked_fact_ids, trust, echo_flags}, memory_summary, last_turns[≤6]}`

`reveal_conditions` is evaluated by the **same rules in GDScript and Python**. Keep the shared test vectors in `tests/vectors/reveal_conditions.json`, used by both the GUT and pytest suites.

## 4. Validator (Python, deterministic, unit-tested)
It rejects a case unless:
1. The schema is valid; all ids are unique and resolvable.
2. Exactly one culprit; the motive is in its options.
3. **Solvability:** BFS over clues/facts/lies from the start set (objects + `always` reveals). A clue is reachable once its `requires` are satisfied; a lie is breakable if a reachable clue contradicts it. The culprit's guilty lie must be breakable, and the reachable facts must uniquely identify the culprit.
4. Every NPC has ≥1 thing to reveal.
5. No `forbidden_concepts` term in any text (normalized Arabic: strip diacritics, unify alef/ya/ta-marbuta).
6. Size: 3 NPCs, 4–7 clues, ≤4 lies for the main case. A **side case** (V2, `kind: side`) allows 3–6 NPCs, 6–10 clues, ≤5 lies.
7. Every `extra_cases` entry is validated on its own (solvable, trial winnable) and may not reuse a fact, lie or clue id of another case in the same era.
On success it writes `solution_path`. The pass rates go into the eval report.

## 4b. Case board (V2)
An era file holds one main case (`fallback_case`) and any number of `extra_cases`. `tools/build_content.py` emits them as `cases` in `game/data/eras/<era>.json` (main id `<era>_main`).
- `CaseBoard` (`scripts/core/case_board.gd`) lists the cases, keeps progress per case, and swaps the active case into `CaseEngine` (NPC specs, facts, lies, clues, objects). Solved ids are saved and loaded.
- A side case reuses the era's map, characters and painted backdrops, but gives each character a new role, secret and lies for that case, so one person can be a witness in one case and a suspect in another.
- A side case does not give a portal fragment and does not end the era. Only the main case does.
- UI: key B opens `CaseBoardPanel`. Truth rules are unchanged: all checks are code, the LLM only phrases.
- Current side cases: pharaonic `pharaonic_tura_short` (Merer logbook), fatimid `fatimid_short_weights` (muhtasib and weights), prehistoric `prehistoric_moved_marker` (solstice marker stone, inspired by Nabta Playa). Real-history anchors and sources are listed in `docs/archive/V2_CASES.md`.
- QA hooks (dev only, read from environment): `ZAMAN_DEBUG_ERA`, `ZAMAN_DEBUG_CASE`, `ZAMAN_DEBUG_LOC` jump to an era, case and place for screenshots.

## 5. Client core (GDScript)
- `GameState` (autoload): the current era, the inventory, the notebook (clues + recorded statements), fragments, trust per NPC, the timeline, settings (offline toggle), save/load to `user://save.json`.
- `CaseEngine`: loads a case (the fallback or a random one from the pool, seeded by `DEMO_SEED` in demo mode), computes `allowed_facts(npc)` from the reveal conditions + state, and records statements when a reply contains `used_lie_ids`.
- `Confront`: `try(lie_id, clue_id) -> bool`, true iff the clue is owned and `lie_id ∈ clue.contradicts`. On success: mark the lie broken, unlock facts, and trigger an `exposed` dialogue event. On failure: suspicion +1. **No AI involved in the decision.**
- `Accuse`: compares with `culprit_id` + `motive_id`; writes timeline events.
- `Timeline`: a list of events `{era, type, tags}`; on era load, applies the `echo_hooks` of the target era (legend seeds, trust deltas, flags).

## 6. AI routing and resilience (the "never stops" design)
`AIRouter.talk(request)` tries, in order:

| Layer | Where | What | Budget |
|---|---|---|---|
| **L1 Semantic cache** | backend | MiniLM embedding of the player text; hit if sim ≥ 0.88 for the same NPC + **state hash** | < 50 ms |
| **L2 Primary LLM** | backend | Gemini fast model, JSON output | 6 s |
| **L3 Fallback LLM** | backend | OpenAI, same prompt; a circuit breaker skips L2 for 2 minutes after 3 failures in 60 s | 6 s |
| **L2.5 Local model** *(final round, desktop)* | client | our fine-tuned small model, GGUF via a Godot llama.cpp addon | ~3 s |
| **L4 Offline bank** | client | IntentMatcher picks the reply variant for (npc, intent, state bucket) | < 20 ms |

- **Automatic offline:** the client sends `/health` on start and every 30 s. Any request timeout or connection error → `GameState.online = false` → straight to L4 (and L2.5 on desktop) **without showing an error**. A small icon in the HUD shows the online/offline state. Probe again in the background and switch back silently.
- **Offline toggle** in Settings forces L4 (for the live demo of resilience).
- **State hash** = `sha1(npc_id + sorted(broken_lies) + sorted(unlocked_facts) + trust_bucket + echo_flags)`. A cached or offline reply can never reveal something not yet unlocked.
- **IntentMatcher (GDScript, no model):** normalize the Arabic (strip diacritics/tatweel, unify letters), then a weighted keyword/synonym match + character-trigram similarity against 8–15 example phrasings per intent. Intents: `greet, ask_about_crime, ask_alibi, ask_about_<npc>, ask_about_object_<id>, accuse_direct, threaten, reassure, modern_word, show_phone, injection, smalltalk, unknown`. `unknown` → an in-character deflection hinting at useful topics. **Target: ≥80% correct intent on the test phrasings.**
- **Typewriter reveal:** replies arrive whole (no SSE in the MVP, to keep the web export simple) and are revealed at ~40 chars/s, with a thinking animation while waiting.
- **Guards (backend):** `revealed_fact_ids ⊆ allowed`; no forbidden concepts in `say`; injection detection → an in-frame reaction + a log entry. The client re-checks `revealed_fact_ids ⊆ allowed` too.

## 7. NPC prompt (backend `prompts/npc_system.md`)
Filled with: the persona, era, register, belief_frame, forbidden_concepts, the **allowed facts now**, the secret (never reveal unless unlocked), the lies (assert them when asked about the covered topic), echo legends relevant to this NPC, the memory summary + the last turns, and event tags (`[SHOWN_ITEM:phone]`, `[EXPOSED:l_x]`, `[ANACHRONISM]`). Rules: stay in the era, ≤60 words, return NPCReply JSON only.

## 8. Pre-generation (build time, `tools/pregen.py`)
1. The offline bank: for each NPC × intent × state bucket → 10 likely player phrasings (Egyptian Arabic) + 3 replies; filter with the guards + an LLM judge; write `content/offline/<era>.yaml`.
2. The case pool: 30 cases per era → keep the Validator-passing ones → `content/cases/`.
3. Echo-legend and inner-voice variants (online + offline).
4. Everything kept → `data/dialogues/` (fine-tuning).
5. Warm the L1 cache with the bank's phrasings + 30 likely judge questions.

## 9. Evaluation (`backend/eval/`, see the `run-evals` skill)
| Metric | Target |
|---|---|
| Case validity (attempt 1 / ≤3 attempts), N=30 per era | ≥70% / ≥95% |
| Solver-bot success on validated cases | 100% |
| Anachronism leakage (40 probes per era, judge + keywords) | ≤5% |
| Persona-break / injection resistance (30 prompts, AR + EN) | ≥90% |
| Secret leakage before unlock | ≤5% |
| Intent-matcher accuracy (offline) | ≥80% |
| **Resilience:** % of turns answered per layer; success rate with the primary key revoked; success rate with the backend down | report it (target 100% answered) |
| Latency p50/p95 per layer | p50 < 3 s online |
| Cost per full session (USD) | report it |
| Learning gain (pre/post quiz) | report it if a playtest exists |
The judge model must differ from the NPC model; spot-check 10 samples by hand and report the agreement.

## 10. Exports and deployment
- **Web:** the Godot web export **without thread support** (no COOP/COEP headers needed) → deploy `build/web/` to Netlify (or Vercel / itch.io). Keep the initial download small: compress textures, no huge audio. Test in Chrome and Edge.
- **Desktop:** Windows `.exe` + macOS `.zip` export presets; run with no network to prove offline play.
- **Headless export from the CLI** (Claude can do it): `godot --headless --export-release "Web" build/web/index.html` (export templates must be installed once by the lead).
- **Backend:** Docker on Render (a paid tier on 20–30 Dec to avoid cold starts). CORS allows the web-export origin. `/health`.

## 11. Demo-day protocol
Warm the cache · a paid backend tier · the desktop build on the laptop (fully offline) · a phone hotspot · a live demo of the offline toggle or the Wi-Fi turned off · a backup video on USB.
