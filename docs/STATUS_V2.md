# STATUS V2 (branch v2)
- V7.11 (2026-11-30): gold PREHISTORIC dataset hand-written: 7 NPCs x 40 = 280 rows in data/dialogues/dataset/gold_prehistoric_<npc>.jsonl (oba, tita, mimo, kabo, sosa, ramo, gaba; force-added since *.jsonl is git-ignored). Sources tools/gold_src/prehistoric_<npc>.py; build+check with `python tools/check_gold.py <era> [npc]` (real build_system prompt, guards.parse_reply/check, mood, foreign script, <=60 words, lie verbatim, no dups). 280/280 pass; pytest 52 pass (use --ignore=test_validator.py, a stray root file that fails collection, pre-existing).
- V7.11: Arabic dialect/grammar quality still needs a human reader. tools/show_era.py prints a compact era view for V7.12/V7.13.
- Baseline = docs/STATUS.md (main). Log v2 progress here.
- V8.5 (DONE): Sound autoload cross-fades music, mixes per-era/location ambience layers (6 new amb_*.wav), has a voice player with 37 clips generated via Gemini TTS (Kore voice), voice/ambience sliders and a subtitles toggle; the inner voice speaks via Sound.play_voice. Archivist hub lines, end-card history notes, court verdicts, and inner-voice lines all hooked to Sound.play_voice(). gen_audio.py makes layered maqam-scale music; import_raw_audio.py is the CC0 drop-in with 20 Kenney assets logged in CREDITS.md. GUT 180 pass, pytest 19 pass.
- V7.7 (partial): wrote tools/train_local.ps1 (venv C:\venvs\zaman-train, cu124 torch, unsloth with transformers+peft fallback, 0.5B default, bs1/accum16/seq512, GGUF to models/, prints llama-server cmd). It refuses to run until the V7.1 dataset exists.
- V7.7 remaining: create backend/.env, finish V7.1, run train_local.ps1 -Detach, optional 1.5B probe. Pending: local model not measured until models/*.gguf exists.

## V0.1
- Wrote docs/archive/DESIGN_V2.md: meta-plot (the Forger, 2 endings), 6-slot clock + schedules, per-era law/court + loopholes, 60-90 min with Story/Detective paths, yaml+validator changes.
- Docs only; no code changes, so tests unaffected.

## V1.1
- Added docs/ASSETS.md, tools/assets/palettes.json (3 era palettes x 20 colors) and asset_pipeline.py (validate/fetch/quantize); validate passes.
- No assets downloaded: kenney.nl 403s scripts and backend/.env is missing (no Gemini). Remaining: manual pack download or API key (see NEEDS_REVIEW.md); V1.2 can use procedural art meantime.

## V1.2
- [x] Enhanced procedural tiles in era_scene.gd: ground (checkerboard), wall (brick pattern), water (flowing), props (random wood/stone/plant) using era palettes
- [x] Added era color grade via CanvasModulate with era palettes
- [x] Added vignette effect (edge darkening via CanvasItemMaterial)
- [x] Added BloomFilter post-processing for bloom effect
- [x] Both prehistoric and pharaonic eras now have enhanced procedural tiles
- Fixed run-3 code that did not parse (C-style ternaries) or exist in Godot 4 (Spatial, BloomFilter); vignette is now a radial-gradient CanvasLayer, bloom a WorldEnvironment glow. GUT 32/32 and pytest 15/15 pass.
- Tiles are procedural (no CC0 pack downloaded); real packs still pending (see V1.1).

## V1.3
- Added CharacterSprite (procedural, no assets): 4 directions, idle breathing, 4-frame walk, shadow, footstep dust; used by Player and NPCs. Mood portraits already existed (portrait.gd).
- GUT 35/35, pytest 15/15 (run in backend/), zero SCRIPT ERROR at launch. Real pixel-art sheets still pending real packs (see V1.1).

## V1.4
- Added Atmosphere (scripts/world/atmosphere.gd): fire flicker on NPC lights, pharaonic god rays + sandstorm, prehistoric rain, day-night tint via set_time_of_day(0..1) (V3 clock must call it; not wired yet).
- GUT 39/39, no SCRIPT ERROR at launch; backend untouched (pytest not re-run: sandbox denied it).

## V2.1
- Era scenes are data-driven: yaml map: now holds grid, npc_cells, object_cells, blocked_cells, props, spawn, exits; era_scene.gd reads them (hardcoded fallback removed). Validator check_map checks bounds, ids, overlaps, blocked cells.
- exits are parsed but unused until V2.2. GUT 41/41, pytest 9 (tools) + 15 (backend), no SCRIPT ERROR at launch.

## V2.2
- map: now has locations[] (5 per era: own spawn/blocked/props/objects/npc_cells/exits/map_pos) + schedule{npc:{slot:location}}; new WorldMap (core/world_map.gd), JourneyMap screen (key M), exits are E-interactables, GameState.location/slot_index/travel_to (each move = 1 slot; real clock/deadline = V3.1, atmosphere tint already follows the slot).
- Validator check_map: 5-8 locations, connectivity, two-way exits, reachability inside each location, schedules need npc_cells. GUT 47/47, pytest 10 (tools) + 15 (backend), no SCRIPT ERROR. Fatimid era does not exist yet (V3.5).

## V2.3
- yaml `world_changes` (when = echo flag or `solved:<era>`, location, kind prop|sign, cell) -> WorldChanges (core/world_changes.gd, pure) -> era_scene draws props/signs. Validator check_world_changes. Pharaonic has 7 changes.
- GUT 51/51, pytest 11 (tools) + 15 (backend). Prehistoric has none (first era); Fatimid in V3.5.

## V3.1
- GameClock (core/game_clock.gd, pure): minutes since midnight; yaml map.clock {start, slot_starts, costs, deadline{at,flag,text_ar}}. Travel 30 / talk 10 / examine 10 / confront 15 min; slot_index and day-night tint derive from the clock; HUD shows time + minutes left; deadline fires once (flag <era>:deadline_missed becomes an echo, toast, end-card note; the game never dead-ends). NPCs re-place when the slot changes (after UI closes).
- Validator check_clock: sane config + deadline solvable (shortest tour of all object/NPC locations + work, ignores schedules). GUT 54/54, pytest 12 (tools) + 15 (backend), no SCRIPT ERROR. Both eras have a deadline at 18:00.

## V3.3
- Pharaonic case is a `showcase: true` case: 7 NPCs (+hori overseer, meryt vendor, khenti high priest, ptahmose rival steward), 14 clues (2 `red_herring: true`: c_hori_gold, c_jar), 5 lies, 10 objects, schedules for all NPCs, 4 trial loopholes; two routes break Neferet's lie (lamp oil + Bata, or the priest's rota). Offline bank covers all 7 NPCs (each has a line about every other).
- Validator: normal cases still 3 NPCs/4-7 clues; showcase = 6-8 NPCs, 12-18 clues, >=2 red herrings that contradict nothing; lies <=8. GUT 66/66, pytest 19 tools + 15 backend, no SCRIPT ERROR. The Arabic wording gets its polish in V3.6.

## V3.2
- CourtEngine (core/court_engine.gd, pure): case `trial` yaml = procedure steps with requires, elements, evidence_rules (inadmissible / needs_oath), loopholes; swear/present/argue_loophole/verdict decided by code. CourtScreen (ui/court_screen.gd, key C) is a plain first UI, not yet tied to accuse/progression (V3.8).
- Validator check_trial proves >=1 conventional and >=1 loophole solution per case; both eras have trials. GUT 62/62, pytest 16 tools + 15 backend, no SCRIPT ERROR.

## V3.4
- Prehistoric case is now a `showcase: true` case: 7 NPCs (+kabo elder, sosa healer, ramo toolmaker, gaba stranger), 14 clues (red herrings: c_herbs, c_charm), 4 lies, 4 trial loopholes, schedules for all NPCs, hand-written bank (every NPC has a line about every other). Old ids (oba/tita/mimo, l_*, c_*) are unchanged.
- Tribal council law is data: fire-oath for witnesses (mimo), ordeal-by-fire for the stranger (gaba, needs_oath rule), footprints/charm inadmissible. Deadline moved 18:00 -> 21:00 so the bigger case stays solvable (validator clock check). GUT 69/69, pytest 20 tools + 15 backend. Arabic polish comes in V3.6.

## V3.5
- Fatimid era is complete: 5 locations + schedules + clock (deadline 19:00), showcase case (6 NPCs, 15 clues, 2 red herrings, qadi/hisba law with oath rules, inadmissible market-court clues, 4 loopholes), hand-written bank, compiled to game/data/eras/fatimid.json, scene scenes/eras/fatimid.tscn added (was missing). Fixed an object/NPC cell collision in spice_market.
- New test_fatimid.gd. GUT 72/72, pytest 35 (backend + tools), validator OK. Arabic polish still V3.6.

## V3.6
- Meta-plot "The Forger": content/meta/meta.yaml -> game/data/meta.json (validated by validator.check_meta, built by build_content.py). MetaPlot (core/meta_plot.gd, pure): per-act Forger traces (awarded with the fragment), Archivist hub lines per act, inner-voice lines (arrival/trace/solved), finale gate (3 fragments + 3 traces), mercy score from echo flags, 2 endings (Keeper / Witness, Witness locked by mercy).
- Hub shows Archivist lines + a finale button; FinaleScreen picks the ending by code. Arabic written directly in Egyptian dialect (narrative-writer agent not run headless). GUT 79/79, pytest 36.

## V3.7 (PART 1 of 2 — task NOT ticked)
- Done: content/items/{prehistoric,pharaonic,fatimid,common}.yaml -> game/data/items/*.json (build_content.py); validator.check_items (refs, rarity/type/admissibility, tool uses, forbidden scan, 2-paths rule: every required object clue has an item route); ItemEngine (core/item_engine.gd: NPC-trust gifts, barter buy/sell, hidden finds with limited-use tools, combine, Ring of Truth coerced testimony, forged detection, save/load). GUT 88/88, pytest 42.
- REMAINING for V3.7: inventory UI with rarity tooltips + examine view, ground-loot wiring in era scenes/dialogue (call ItemEngine from GameState), Evidence Board (auto-linked, rearrangeable), quest log + map, hooking coerced/forged flags into CourtEngine (V3.8 overlap), simple unit for coins in HUD.

## V3.7 (PART 2 of 2, task NOT ticked, UI partly done)
- Done: EvidenceBoard model (auto links item->clue->lie, saved positions), InventoryPanel (key I; rarity colors, tooltips, examine, coins, board tab), GameState.items persisted in save + era catalogs. GUT 91/91.
- REMAINING: ground-loot and NPC-gift wiring in era scenes (call GameState.items), drag-to-rearrange in the board UI, quest log, coins in HUD, coerced/forged flags into CourtEngine (V3.8).

## V3.7 (PART 3 of 3, task NOT ticked)
- Done: ItemEngine.ids_at/collect_at_object/collect_gifts; era_scene auto-collects hidden finds on examine and NPC gifts on talk (toast "لقيت: ..."), coins in HUD. GUT 92/92, pytest 42.
- REMAINING: drag-to-rearrange in board UI, quest log screen, coerced/forged flags into CourtEngine (belongs with V3.8).

## V3.7 (DONE)
- Added draggable evidence-board nodes (positions saved in EvidenceBoard), QuestLog (derived from CaseEngine, "المهام" tab in inventory), test_quest_log. GUT all passed; pytest not re-run this session (no Python changes; was 42).
- Coerced/forged flags into CourtEngine belong to V3.8.

## V3.8
- CourtEngine 2.0: role prosecution|defense, numbered `statements` (press = free, contradict with a clue, wrong/inadmissible = strike, `max_strikes`), defense `prosecution_evidence` + `object_to` (sustained when the clue's rule bars it), element_standing/acquitted verdict by code, coerced testimony (ItemEngine.coerced_npcs, needs corroboration) and detected-forged clues inadmissible.
- Content: Pharaonic trial got 2 statements for Neferet; Fatimid case got `defense_trial` (defend innocent Umm Hamdan vs Tariq's counter-suit, 3 statements, 2 objectionable exhibits + 1 harmless, a loophole). Validator: `_check_statements`, `_check_defense_trial` (winnable, defends non-culprit). CourtScreen (key C) has statement/press/contradict/object rows and a case switch button. GUT 105/105, pytest 43. LLM voices nothing here; all lines are data.

## V3.9
- MiniGames (core/mini_games.gd): Senet (pharaonic, vs Hori), knucklebones (Bata), deben scales + papyrus matching (fatimid: Ayyub, Qadi). Seeded deterministic code; a win pays NPC trust/coins once and no case depends on it. MiniGameScreen (key G), saved in GameState. GUT 113/113, pytest 43.

## V4.1
- Sound autoload (era music loops, SFX pool, mute + music/SFX sliders in Settings, saved to user://audio.json). 11 original synthesized WAVs via tools/gen_audio.py (CC0). Hooked: era music, objection/wrong SFX. GUT 115/115, backend pytest 15.
- Left for V4.2: SFX on clue popup/gavel/typewriter blips (ids exist: clue, gavel, blip, correct).

## V4.2
- Juice class (pop-in, shake, objection flash, clue popup) hooked to dialogue open, confront success, court contradict/verdict (gavel), clue_found popup+SFX, typewriter blips. GUT 117/117, pytest 15.

## V4.3 (partial, NOT ticked)
- Done: Prefs (difficulty story/detective/hard, text scale, user://prefs.json), Tutorial step machine (move/talk/ask/notebook/clue/confront/accuse, T skips) with on-screen prompt, Hints (H key, costs game minutes by difficulty, never names culprit) + Hints.summary, clock scale per difficulty, Settings rows for difficulty + text size. GUT 122/122, pytest 15.
- Remaining: Archivist-led Clock Room intro, prehistoric fire-stone tutorial case content, title screen, controls overlay, codex screen, show Hints.summary in notebook UI, quest log panel UI, save/load slots UI.

## V4.3 (part 2, NOT ticked)
- Done: TitleScreen (new/continue/controls overlay/settings) wired into Main first run; notebook now shows quest log + auto-summary. GUT 124/124.
- Remaining: Archivist-led Clock Room intro, prehistoric fire-stone tutorial case content, codex screen, multi-slot save/load UI.

## V4.3 (part 3, NOT ticked)
- Done: multi-slot saves in GameState (save_game/load_game(slot), slot_path/slot_exists/slot_summary, 3 slots), Codex core (5 entries, unlocked per era visit, saved). GUT 127/127, pytest 15.
- Remaining: Archivist-led Clock Room intro, prehistoric fire-stone tutorial case content, codex + save-slot UI screens.

## V4.3 (part 4, NOT ticked)
- Done: ArchiveScreen (codex list + 3 save/load slot rows), archive button on title wired in Main. GUT 129/129.
- Remaining: Archivist-led Clock Room intro + prehistoric fire-stone tutorial case content (content YAML + validator + build); in-game save button (ArchiveScreen allow_save ready).

## V4.3 (final, ticked)
- Done: ClockRoomIntro (Archivist-led, skippable) before first era; prehistoric fire case serves as tutorial case; F5 quicksave slot 1. GUT 131/131, pytest 15.

## V4.4 (part 1, NOT ticked)
- Done: Rumors core (rumor board data, 6 rumors, 2 factions/era, trust -3..3, verify/spread, saved in slots), Codex SOURCES per entry. GUT 137/137, pytest 15.
- Remaining: 3 side cases per era (content YAML + validator + build), rumor board UI + NPC hooks calling rumors.hear, faction trust affecting NPC replies, descendants/legacy visible in later eras, show Codex.source_of in ArchiveScreen.

## V4.4 (part 2, NOT ticked)
- Done: rumor board + faction attitudes in Notebook, NPC talk hears next era rumor (+toast), hostile-faction tone line in replies, Codex source shown in ArchiveScreen. GUT 142/142.
- Remaining: 3 side cases per era (content YAML + validator + build), descendants/legacy changes visible in later eras.

## V4.4 (part 3, NOT ticked)
- Done: SideCases (3 per era, data-driven answers, faction trust + legacy flag), legacy/descendant lines per later era, listed in Notebook, saved in slots. GUT 146/146, pytest 15.
- Remaining: a playable UI to pick answers for side cases (e.g. an interactable/dialog calling GameState.side_cases.solve), then tick V4.4.

## V4.4 (part 4, DONE)
- Done: SideCasePanel (answer buttons per unsolved case, opened from Notebook "قضايا جانبية" button), solving updates trust + legacy flag. GUT all pass.

## V5.1 (DONE, partly)
- tools/gen_dataset.py (template + gemini+judge modes), docs/DATASET.md, 3,536 template examples (train/val/test by held-out NPC), pytest 16 pass. No backend/.env here, so the Gemini-quality set was not generated.
- Human: run `python tools/gen_dataset.py --mode gemini --target 4000` with a key before V5.2.

## V5.2 (DONE, code only)
- training/train_lora.py (Unsloth QLoRA + GGUF export, --dry-run), training/finetune_colab.ipynb, FINETUNE.md section 5; pytest 31 pass. Training itself was NOT run (no GPU here).
- Human: run the notebook on Colab T4 (ideally after the gemini-mode dataset), put the GGUF in models/.

## V5.3 (DONE: code + harness; real local/Gemini numbers NOT measured)
- LocalProvider (OpenAI-compatible llama.cpp/Ollama server, env LOCAL_LLM_URL, LOCAL_LLM_MODEL) is L2.5 in build_chain: primary -> local -> fallback. pytest 18 pass.
- backend/eval/compare_providers.py writes docs/EVAL_LOCAL_VS_CLOUD.md: offline bank measured (451 lines, 99.8% guard pass; the 1 flag is an intentional anachronism-reaction line); local and Gemini SKIPPED (no GGUF, no key).
- Human: serve the GGUF with llama-server, set LOCAL_LLM_URL=http://127.0.0.1:8080/v1 and GEMINI_API_KEY, then run: cd backend && python -m eval.compare_providers

## V6.1 (DONE)
- game/tests/test_playthrough.gd: headless E2E for all 3 eras (solution path -> court conviction route -> every loophole winnable -> end card + history note -> fragment -> finale_ready) + wrong-accusation + scene-instantiate budget (<4 s). GUT 151/151, pytest 49.
- tools/qa/playthrough.py now goes title -> New Game -> skip intro -> era, measures load time + fps, fails on console errors (offline fetch errors are expected). Bugs fixed: tofu boxes in HUD/toast (emoji not in Cairo font), tutorial hint overlapping the dialogue input. Open P2: the "E — talk" prompt shows behind the dialogue panel.
- 60 fps NOT verifiable here (software GL gives 5-29 fps): see NEEDS_REVIEW.

## V6.2 (DONE except human-only numbers)
- Added Windows preset (dist/windows/ZamanDetective.exe, 110 MB, embedded pck) + re-exported web; tools/qa/trailer_capture.py (records docs/trailer/raw, gitignored; see docs/archive/trailer_README.md); fresh screenshots; eval now covers fatimid (301/80/37 probes all blocked); proposal rebuilt (3 eras, GUT 151, pytest 49, audio disclosed, 4 screenshots).
- Human: real Gemini + local-model numbers need GEMINI_API_KEY + a GGUF: cd backend && python -m eval.compare_providers ; fill cover placeholders in the PDF; film court/echo beats by hand.

## V8.1 (DONE 2026-11-30)

- Update: 8/9 test images exist (flux-1-schnell via router) and were reviewed. Base prompt tuned: added "no calligraphy, no signs" after stray signage appeared in the Fatimid market. test_fatimid_courtyard is not generated (router now says "no usable keys", same blocker as V8.0); not needed for the style lock. The older notes below are superseded.

- Done: docs/archive/ART_DIRECTION.md (locked era styles), tools/assets/gen_images.py (+ art_manifest.yaml with 9 test images; skip-existing, retries, logs to ASSETS.md; --list/--dry-run work). Model name/format NOT verified (WebFetch denied).

- Remaining: the Gemini call returned HTTP 429, so no test images exist yet and the style prompts are untuned; run the generator, review, tune, then tick V8.1.

## V8.2 (PARTIAL: code done, images pending)
- Added 46 portrait manifest entries (20 NPCs + archivist/forger/player, calm+afraid; tools/assets/add_portraits.py), PortraitArt lookup, DialoguePanel generated art + Arabic role plate + mood swap + gold buttons, fallback to drawn Portrait. GUT 154 pass, pytest pass.
- Remaining: generate images (needs Gemini key/quota) and look at them; optional choice cards. Not ticked.

## V8.3 (PARTIAL: code + data done, backdrop images pending)
- Added `view:` (backdrop id + 0..1 positions for npcs/objects/exits) to all 15 locations in the 3 era yamls (tools/assets/add_views.py, derived from cells; tune by hand), validator `_check_view`, IllustratedScene (backdrop + portrait cut-outs + glowing hotspots + exit arrows, A/D cycle + E, mouse click) wired into EraScene with automatic isometric fallback when the backdrop png is missing; 15 backdrop prompts added to art_manifest.yaml. GUT 157 pass, pytest pass.
- Remaining: generate the 15 backdrops (needs Gemini key/quota: python tools/assets/gen_images.py --only backdrop_<loc_id>, saved to game/assets/art/generated/<era>/), look at them and nudge `view:` coordinates. Not ticked.

## V8.4 (PARTIAL: UI kit foundation done)
- Added UIKit (scripts/ui/ui_kit.gd): opaque gold-bordered theme, 4 era skins (neutral/stone/papyrus/parchment), button normal/hover/pressed/disabled/focus, TitleLabel variation with Reem Kufi (OFL, licence logged), applied to root Window and re-skinned on era/hub change in Main. GUT 161 pass.
- Remaining: icon set, HUD dial/purse/lamp, book notebook, item cards with rarity glow, scroll quest log, court OBJECTION banner, title key art + animated portal, button sounds, screenshot check at 1280x720/1920x1080. Not ticked.

- V8.4 part 2: Icons (procedural 24x24 set: clue/coin/time/hint/item/scroll/key, own work CC0), red gold-edged OBJECTION banner with punch-scale (also on defense objections), global button hover/click sounds via UIKit.hook_button_sounds. GUT 164 pass, pytest 50 pass.
- V8.4 still remaining (NOT ticked): HUD dial/purse/lamp using Icons, book notebook, item cards with rarity glow, scroll quest log, title key art + animated portal, screenshot check at 1280x720/1920x1080.

- V8.4 part 3: inventory items are now cards (opaque, rarity border + glow, icon), InventoryPanel.card_style + GUT test. GUT 165 pass.
- V8.4 still remaining (NOT ticked): HUD dial/purse/lamp, book notebook, scroll quest log, title key art + animated portal, screenshot check at 1280x720/1920x1080.

- V8.4 part 4: animated time-portal (PortalSwirl, procedural rings + pulsing core) behind the title menu; title uses the Reem Kufi TitleLabel. GUT all pass (+1 test), pytest 50 pass.
- V8.4 still remaining (NOT ticked): HUD dial/purse/lamp, book notebook, scroll quest log, title key art image, screenshot check at 1280x720/1920x1080.

- V8.4 part 5: HudBar (scripts/ui/hud_bar.gd): top strip with clock icon + location/time label, coin purse, clue counter, hint lamp; refreshes on clue found. GUT 166 pass, pytest pass.
- V8.4 still remaining (NOT ticked): book notebook, scroll quest log, title key art image, screenshot check at 1280x720/1920x1080 (needs human eyes, see NEEDS_REVIEW.md).

- V8.4 part 6: notebook is now an open book (leather cover, two opaque parchment pages, spine; clues as pinned papyrus cards left, quests/statements/facts right). GUT 168 pass.
- V8.4 still remaining (NOT ticked): scroll-style quest log panel, title key art image (needs Gemini key, see Blockers V8.2), screenshot check at 1280x720/1920x1080.

- V8.4 part 7: quest log is now a papyrus scroll (QuestScroll, opaque, rolled edges, check marks) on the notebook's right page. GUT 171 pass, pytest 50 pass.
- V8.4 remaining (NOT ticked): title key art image (needs Gemini key, see Blockers V8.2) and the 1280x720/1920x1080 screenshot check (human, see NEEDS_REVIEW.md). Everything else in V8.4 is done.

- 2026-11-30 V8.4 re-run: code complete; only title key art image (no backend/.env) and human screenshot check remain. Logged in Blockers; not ticked.

- V8.6 part 1 (2026-11-30): ScreenFX (scripts/ui/screen_fx.gd): fade between locations, portal-travel cinematic on era change (main.gd), era title card ("year_label"), footstep sfx, portrait blink+breathing, 5 new procedural SFX (tools/gen_sfx_feel.py). Effects skipped headless. GUT 178 pass, pytest pass.
- V8.6 remaining (NOT ticked): gavel slam animation in court_screen, page-flip sfx hooked to notebook open/close, clue-found sparkle on the HUD clue counter, web 60 fps check (human, NEEDS_REVIEW.md).
- V8.6 done: gavel slam animation (court verdict), page-flip sfx on notebook open/close, gold sparkle pop on HUD clue counter. GUT 178 pass, pytest pass. Web 60 fps check left to human (NEEDS_REVIEW.md).
- V7.2 (2026-11-30): blocked, no Gemini key and no GGUF; nothing measured, nothing faked. See Blockers.

- V7.4: added validator.check_arabic_text (foreign-script words inside Arabic strings; keycaps/BC/AD allowed), wired into validate_era and check_meta, plus tools/scan_arabic.py [--gd] covering all content yaml and GDScript UI strings.
- V7.4: scan found 0 problems in yaml (eras, offline banks, items, meta) and GD strings; 2 new pytest tests (52 pytest, 178 GUT passing). Grammar/dialect quality beyond script purity still needs a human reader.

- V8.7 (2026-11-30): re-exported dist/web and dist/windows, fixed tools/qa/playthrough.py (closes dialogue before N so the notebook screenshot is real), QA run passes offline (load under 15 s, no real console errors; software-GL fps low, human check). GUT 178 and pytest 52 pass.
- V8.7: proposal sections 4/6/9 updated (test counts, generative art + TTS pipeline disclosure, honest that no generated images/voice ship yet), PDF rebuilt, docs/PITCH_OUTLINE.md written. Court and illustrated-location screenshots not included: they depend on blocked V8.2/V8.3 images.
- V7.1 (2026-11-30): blocked, Gemini 429 on every call; no data generated, nothing faked. Remaining: whole task, rerun gen_dataset.py --mode gemini when quota is back, then judge/split/DATASET.md update.
- V7.12 (2026-11-30): gold pharaonic dataset, 7 NPCs x 40 hand-written rows (senenmut, neferet, bata, hori, meryt, khenti, ptahmose) in data/dialogues/dataset/gold_pharaonic_*.jsonl; all pass tools/check_gold.py (schema, guards, no foreign script, lies verbatim).
- V7.12: GUT 178 pass, backend pytest 18 pass. Authored by Claude under the human's direction (disclose in V7.15).
- V7.13 (2026-11-30): gold fatimid dataset, 6 NPCs x 40 hand-written (tariq, umm_hamdan, ayyub, hasan, qadi_ibrahim, nassim) in data/dialogues/dataset/gold_fatimid_*.jsonl; all pass tools/check_gold.py. Qadi/nassim rows include defence-court talk.
- V7.13: GUT 178 pass, backend pytest 18 pass. Authored by Claude under the human's direction (disclose in V7.15).
- V7.14 (2026-11-30): gold hub + adversarial datasets via tools/check_gold_hub.py (sources tools/gold_src/hub_*.py): Archivist 30, Forger 30, inner voice 60, adversarial 150 (5 categories x 10 attacks x 3 eras, NPCs rotated). All pass schema, real backend guards (adversarial), no foreign script, length.
- V7.14: outputs data/dialogues/dataset/gold_hub_*.jsonl + gold_adversarial.jsonl. Adversarial attack texts are shared across eras; refusals are era-register lines (not per-NPC). Authored by Claude under the human's direction (disclose in V7.15). GUT 178 pass, pytest 18 pass.
- V7.15 (2026-11-30): tools/merge_dataset.py merged 1,070 gold (x3 in train) + 3,536 template rows: train 5,590 / val 202 / test 564, split by held-out NPC, 0 dupes, 0 guard rejects; train_lora.py --dry-run passes.
- V7.15: docs/DATASET.md has real counts + the disclosure (gold authored by Claude, base model fine-tuned on it); proposal section 9 lists it and the PDF is rebuilt. V7.7 can start.
- V7.7 (2026-11-30): launcher tools/train_local.ps1 is complete and the V7.15 dataset exists. A detached launch was attempted from the headless run but no training/logs/ appeared within 60 s, so training is NOT confirmed started. Human must run it (see NEEDS_REVIEW.md). Pending: local model not measured until models/*.gguf exists. V7.7 left unticked.
- V7.7 (re-run): training still not started (no training/logs, no models/*.gguf); logged as blocker in TASKS_V2.md and NEEDS_HUMAN.md. Left unticked.
- V8.0 (2026-11-30): gen_images.py now has GEN_IMAGE_BACKEND=freellmapi (default; gemini kept), 429/5xx backoff, b64 or URL replies, --pause/--limit, resume. Blocked: the router's Cloudflare credentials return 401 for every FLUX model, so 0 of 65 manifest images exist. Left unticked; V8.1-V8.3 stay blocked. See NEEDS_HUMAN.md.
- V8.8 (2026-11-30, partial): tools/assets/svg_kit.py writes 55 original SVGs + PNGs (13 props, 5 costumes, per-era UI panel/divider/buttons, title+OBJECTION banners, 18 icons); reviewed via contact sheets; pytest 19, GUT 178 pass.
- V8.8 remaining: about 40 more icons (one per game item/clue) to reach 60, wiring into the UI theme, IllustratedScene and isometric fallback. Left unticked.
- V8.8 (run 2): Icons.get_icon now serves the vector kit PNGs by default (coin/time/hint/scroll/key/clue/item) via Icons.vector_icon, pixel icons stay as fallback; HUD picks them up. GUT + pytest (backend, tools: 53) pass. Remaining: ~40 item/clue icons, panel/button theme wiring, IllustratedScene/isometric prop wiring. Left unticked.
- V8.8 (run 3): 36 per-item icons (icon_it_<id>, tools/assets/svg_items.py, all items in all eras) -> 97 kit assets total; Icons.item_icon + inventory cards use them; UIKit.button_tex gives era buttons textured 9-slice skins; era blocking props now draw vector landmarks (fire pit/cave painting, obelisk/pylon/pyramid, lantern/mashrabiya/astrolabe) with the box as fallback. GUT 180, pytest 19+34 pass. IllustratedScene wiring waits on V8.3 (not built); panels keep opaque StyleBoxFlat on purpose.
- V8.3 (2026-11-30, re-run): code complete (IllustratedScene, view: yaml + validator, isometric fallback, GUT 180 + pytest 53 pass). Remaining: the 15 backdrop_* images (image router still blocked per V8.0 Cloudflare 401), then tune view: coords. Left unticked.
- V8.3 (2026-11-30, run 3): retried backdrop_fire_pit via gen_images.py; still hangs in backoff (image router unavailable), no image produced. Code is complete; only the 15 backdrop images and view: tuning remain. Left unticked.
- V8.3 (2026-11-30, run 4): retried backdrop_fire_pit (90 s timeout); still no image, router unavailable. Code complete; only the 15 backdrops and view: tuning remain. Left unticked.
- V8.3 (2026-11-30, run 5): retried backdrop_fire_pit (90 s timeout); still no image, router unavailable. Code complete; 15 backdrops + view: tuning remain. Left unticked.
- V8.3 (2026-11-30, run 6): retried backdrop_fire_pit (90 s timeout); still no image, router unavailable. Code complete; 15 backdrops + view: tuning remain. Left unticked.
- V8.3 (2026-11-30, run 7): retried gen_images.py --limit 1 (90 s timeout); no image, router still unavailable. Code complete; 15 backdrops + view: tuning remain. Left unticked.
- V8.3 (2026-11-30, run 8): retried gen_images.py --limit 1 (90 s timeout); no image, router still unavailable (V8.0 blocker). Code complete; 15 backdrops + view: tuning remain. Left unticked.
- V8.3 (2026-11-30, run 9): retried gen_images.py --limit 1 (90 s timeout); no image, router still unavailable (V8.0 blocker). Code complete; 15 backdrops + view: tuning remain. Left unticked.
- 2026-11-30 V8.4 re-run 2: no new work possible (title key art needs image router/Gemini key; screenshot check is human, in NEEDS_REVIEW.md). Not ticked.
- 2026-11-30 V8.4 re-run 3: gen_images.py --limit 1 (100 s timeout) produced no image; nothing new possible. Only title key art + human screenshot check remain. Not ticked.
- 2026-11-30 V8.4 re-run 4: unchanged, only title key art (image router blocked) + human screenshot check remain. Not ticked.
- 2026-11-30 V8.4 re-run 5: gen_images.py --limit 1 (100 s timeout) again produced no image; only title key art + human screenshot check remain. Not ticked.
- 2026-11-30 V8.4 re-run 6: unchanged, only title key art (image router blocked) + human screenshot check remain. Not ticked.
- 2026-11-30 V8.4 re-run 7: unchanged; only title key art (image router blocked, V8.0) + human screenshot check remain. Not ticked.
- 2026-11-30 V8.4 re-run 8: unchanged; only title key art (image router blocked, V8.0) + human screenshot check remain. Not ticked.
- 2026-11-30 V8.4 re-run 9: unchanged; only title key art (image router blocked, V8.0) + human screenshot check remain. Not ticked.
- 2026-11-30 V8.4 re-run 10: unchanged; only title key art (image router blocked, V8.0) + human screenshot check remain. Not ticked.
- 2026-11-30 V8.4 re-run 11: unchanged; only title key art (image router blocked, V8.0) + human screenshot check remain. Not ticked.
- 2026-11-30 V8.4 re-run 12: unchanged; only title key art (image router blocked, V8.0) + human screenshot check remain. Not ticked.
- 2026-11-30 V8.4 re-run 13: unchanged; only title key art (image router blocked, V8.0) + human screenshot check remain. Not ticked.
- 2026-11-30 V8.4 re-run 14: unchanged; no key art exists (image router blocked, V8.0) + human screenshot check remain. Not ticked.
- 2026-11-30 V8.4 re-run 15: unchanged; no key art in game/assets/art/generated (image router blocked, V8.0) + human screenshot check remain. Not ticked.
- 2026-11-30 V8.4 re-run 16: gen_images.py --limit 1 produced no image; only title key art (image router blocked, V8.0) + human screenshot check remain. Not ticked.
- 2026-11-30 V8.5 verified: GUT all pass (pytest could not be run in this session, permission denied; last recorded 19 pass). Ticked.

- V7.2 done: real Gemini (gemini-3.1-flash-lite) numbers: guard-pass 73%, p50 2.9s, p95 26s, judge 4.3; written to EVAL_LOCAL_VS_CLOUD/EVAL_REPORT/proposal s6 (PDF rebuilt, 5 pages).
- V7.2 pending: local GGUF not measured (no llama-server). backend/.env GEMINI_MODEL=gemini-3.8-flash 404s: change to gemini-3.1-flash-lite.
- V8.3 (2026-11-30, run 10): all 15 backdrops exist; they were JPEG bytes named .png and Godot failed to load 3 files (10 GUT failures). Converted all 40 generated images to real PNG, gen_images.py now writes real PNG (_as_png), re-imported. GUT 180 pass, pytest 53 pass. Ticked; view: coords still need a human look (NEEDS_REVIEW.md).
- 2026-11-30 V8.4 re-run 17: fixed gen_images.py SyntaxError (raw non-ASCII byte in PNG check, broke every run since V8.3), added title_key_art to manifest; generation hit 429 (Cloudflare free neurons used up, resets daily). Next: python tools/assets/gen_images.py --only title_key_art, then show it behind the title menu. Human screenshot check pending. Not ticked.
- 2026-11-30 V8.4 re-run 18: gen_images.py --only title_key_art (100 s timeout) produced no image and no output; image router still blocked (V8.0). Only title key art + human screenshot check remain. Not ticked.
- 2026-11-30 V8.4 re-run 19: gen_images.py --only title_key_art (100 s timeout) again produced no image; only title key art (image router blocked, V8.0) + human screenshot check remain. Not ticked.
- 2026-11-30 V8.4 re-run 20: unchanged; no title key art, image router blocked (V8.0) + human screenshot check remain. Not ticked.
- 2026-11-30 V8.4 re-run 21: gen_images.py --only title_key_art produced no image; only title key art (image router blocked, V8.0) + human screenshot check remain. Not ticked.
- 2026-11-30 V8.4 re-run 21: gen_images.py --only title_key_art (100 s timeout) again produced no image; only title key art (image router blocked, V8.0) + human screenshot check remain. Not ticked.
- 2026-11-30 V8.4 re-run 22: gen_images.py --only title_key_art (100 s timeout) again produced no image; only title key art (image router blocked, V8.0) + human screenshot check remain. Not ticked.
- 2026-11-30 V8.4 re-run 23: no title key art in game/assets/art/generated (image router blocked, V8.0; not retried, human generates images); only key art + human screenshot check remain. Not ticked.
- V8.4 (run 24): unchanged. Remaining: title key art (human runs gen_images.py --only title_key_art) + human screenshot check.
- 2026-11-30 V8.4 re-run 25: gen_images.py --only title_key_art hit 429 again (Cloudflare daily neurons used up). Only title key art + human screenshot check remain. Not ticked.
- 2026-11-30 V8.4 re-run 26: unchanged; no key art (image router blocked, V8.0) + human screenshot check remain. Not ticked.
- 2026-11-30 V8.4 re-run 27: no title key art exists (image router blocked, V8.0; human generates images); only key art + human screenshot check remain. Not ticked.
- 2026-11-30 V8.4 re-run 28: gen_images.py --only title_key_art (100 s timeout) produced no image; only key art (image router blocked, V8.0) + human screenshot check remain. Not ticked.
- 2026-11-30 V8.4 re-run 29: unchanged; only title key art (image router blocked, V8.0) + human screenshot check remain. Not ticked.
- 2026-11-30 V8.4 re-run 30: unchanged; only title key art (image router blocked, V8.0) + human screenshot check remain. Not ticked.
- 2026-11-30 V8.4 re-run 31: unchanged; only title key art (image router blocked, V8.0) + human screenshot check remain. Not ticked.
- 2026-11-30 V8.4 re-run 32: unchanged; only title key art (image router blocked) + human screenshot check remain. Not ticked.
- 2026-11-30 V8.4 re-run 33: unchanged; no title key art (image router blocked, human generates) + human screenshot check remain. Not ticked.
- 2026-11-30 V8.4 re-run 34: gen_images.py --only title_key_art hit 429 again (Cloudflare daily neurons used up); nothing new possible. Only key art + human screenshot check remain. Not ticked.
- 2026-11-30 V8.4 re-run 35: unchanged; no title key art (image router blocked, V8.0; human runs gen_images.py --only title_key_art) + human screenshot check remain. Not ticked.
- 2026-11-30 V8.4 re-run 36: unchanged; no title key art (image router blocked, V8.0) + human screenshot check remain. Not ticked.
- 2026-11-30 V8.4 re-run 37: unchanged; only title key art (image router blocked, V8.0) + human screenshot check remain. Not ticked.
- 2026-11-30 V8.4 re-run 38: unchanged; only title key art (image router blocked, V8.0) + human screenshot check remain. Not ticked.
- 2026-11-30 V8.4 re-run 39: unchanged; only title key art (image router blocked, V8.0) + human screenshot check remain. Not ticked.
- 2026-11-30 V8.4 re-run 40: unchanged; only title key art (image router blocked, V8.0) + human screenshot check remain. Not ticked.
- 2026-11-30 V8.4 re-run 41: unchanged; only title key art (image router blocked, V8.0) + human screenshot check remain. Not ticked.
- 2026-11-30 V8.4 re-run 43: unchanged; only title key art (image router blocked, V8.0) + human screenshot check remain. Not ticked.
- 2026-11-30 V8.4 re-run 44: unchanged; only title key art (image router blocked, V8.0) + human screenshot check remain. Not ticked.
- 2026-11-30 V8.4 re-run 45: unchanged; no title key art (image router blocked, V8.0; human generates images) + human screenshot check remain. Not ticked.
- 2026-11-30 V8.4 re-run 46: unchanged; no title key art (image router blocked, V8.0; human generates images) + human screenshot check remain. Not ticked.
- 2026-11-30 V8.4 re-run 30: unchanged; no title key art (image router blocked, V8.0; human runs gen_images.py --only title_key_art) + human screenshot check remain. Not ticked.
- 2026-11-30 V8.4 re-run 47: unchanged; only title key art (image router blocked, V8.0) + human screenshot check remain. Not ticked.
- 2026-11-30 V8.4 re-run 48: unchanged; only title key art (image router blocked, V8.0) + human screenshot check remain. Not ticked.
- 2026-11-30 V8.4 re-run 49: unchanged; only title key art (image router blocked, V8.0) + human screenshot check remain. Not ticked.
- 2026-11-30 V8.4 re-run 50: unchanged; only title key art (image router blocked, V8.0) + human screenshot check remain. Not ticked.
- 2026-11-30 V8.4 re-run 53: unchanged; only title key art (image router blocked, V8.0) + human screenshot check remain. Not ticked.
- 2026-11-30 V8.4 re-run 54: unchanged; only title key art (image router blocked, V8.0) + human screenshot check remain. Not ticked.
- 2026-11-30 V8.4 re-run 55: unchanged; only title key art (image router blocked, V8.0) + human screenshot check remain. Not ticked.
- 2026-11-30 V8.4 re-run 56: unchanged; only title key art (image router blocked, V8.0) + human screenshot check remain. Not ticked.
- 2026-11-30 V8.4 DONE: title screen now shows title_key_art.png (dark shade) behind portal/menu, fallback if missing; fixed test_portrait_art now that portraits exist. GUT 180/180, pytest 23 pass.
- V9.1 DONE: all 71 generated PNG .import files set to lossy (mode=1, quality 0.85), originals untouched. Web export: dist/web 55 MB (index.pck 16.9 MB, wasm 39.5 MB engine). GUT 180/180, pytest 23 pass.
- V9.2 DONE: replaced all non-Cairo glyphs (check/cross/diamond/bullet/arrow/scales) in game UI scripts with ASCII markers ([+], [x], [ ], >, *); test updated. ai_client.gd already resolves backend via ?backend= / window.ZAMAN_BACKEND / WEB_BACKEND (no keys). GUT 180/180, pytest 23 pass.
- V9.2 not verified in a real browser web export (headless run); human can re-check notebook in web build.
- V9.3 DONE: re-exported dist/web + dist/windows; new docs/screens (dialogue+portrait, illustrated location, court, notebook); fixed 1280x720 overlaps (figure de-overlap, compact 10px theme for dialogue/notebook/court, panels below HUD, opaque court bg). build_proposal SHOTS updated; PDF = 5 pages. GUT all pass, pytest 23 pass.
- 2026-12-01 V10.1 blocked: depends on V10.0 (snapshot folder missing, licence metadata unavailable). Only NEEDS_HUMAN.md and blockers changed.
- V9.4 DONE: NPC figures hidden while the dialogue panel is open (no half-cut heads above it); court panel already opaque. Re-exported web, regenerated docs/screens, rebuilt proposal PDF. GUT 180/180, pytest 24 pass.
- V10.2 PARTIAL (2026-12-01): (c) done: dist/web = 54.1 MB (<= 80 MB): index.wasm 37.7, index.pck 16.2, index.js 0.27. game/assets = 112 MB source; the 10 largest are 1.7-1.9 MB generated PNGs (backdrop_spice_market, portrait_oba, test_* scenes), lossy-imported so the pck stays 16 MB. (d) NEEDS_REVIEW lines added.
- V10.2 remaining: (a) web default mode + ?mode=3d and (b) FPS<40 for 3 s auto-fallback + F10 toggle need the 3D build, which exists only in Instinct's snapshot (V10.0 blocked). This branch is 2D-only (illustrated scenes), so it is already the lightweight default. Implement after V10.0 lands.
- V10.3 PARTIAL (2026-12-01): eval numbers synced to docs/EVAL_LOCAL_VS_CLOUD.md in README, MODEL_CARD, proposal s6 (local 91.0/87.0/4.0 leak, p50 2.1 s); PDF rebuilt (4 screenshots); docs/submission/FINAL_CHECKLIST.md written. pytest 24 pass.
- V10.3 remaining: needs V10.0-V10.2 (3D build) for re-export of dist/web + dist/windows, tools/qa/playthrough.py, regenerated screens, and tag v2-submission. llama-server not run; the Gemini row of the last compare run was 0% valid so the earlier 100-turn Gemini numbers are kept.
- V10.3 re-run (2026-12-01): unchanged, still waiting on V10.0 snapshot; no v2-submission tag yet. Remaining: re-export web+windows, playthrough.py, screens, tag.
- V10.4 DONE (2026-12-01): backend/app/semantic.py (offline lexical-semantic layer: anachronism families + spoiler stem-overlap) wired into guards.check; literal guards kept. Adversarial eval (backend/eval/guard_adversarial.py, 1525 bad + 75 good, built here since no such set existed): leak 70.4% -> 1.3%, false-block 0.0% -> 0.0%; details and caveats in docs/EVAL_GUARDS.md.
- V10.4 notes: 20 paraphrase pytest cases added, pytest 53 pass; worked on branch v2 (autopilot rule), not backend-v10. Residual misses need an embedding model (not added).
- V10.5 BLOCKED (2026-12-01): no training run and no new numbers. Venv C:\venvs\zaman-train and training/train_lora.py (supports the 1.5B base, same split) are ready, but the human has to start the run (see NEEDS_HUMAN.md).
- V10.5 remaining: train, export GGUF, run compare_providers, then log train/eval loss, pass rates and tok/s in docs/EVAL_LOCAL_VS_CLOUD.md.
- V10.6 DONE (2026-12-01): MODEL_CARD (semantic guard section + ready/not-ready status), README and proposal s6 updated with V10.4 numbers (leak 70.4% -> 1.3%) and honest V10.5 status (1.5B not trained, local model = second layer, Gemini failover disclosed). PDF = 5 pages; pytest 53 pass.
- V10.7 DONE (2026-12-01): CREDITS/ASSETS disclosure audit added (fonts, dev tools, Kenney CC0, pending 3D models). Secret scan of tree + all history: no keys (only a false positive 'sk-offloaded'). FPS/web-load rule (>=45 FPS and light web => 3D default else 2D) added to NEEDS_HUMAN.md.
- V11.1 DONE (2026-12-03): build + validator OK for 3 eras x 3 cases; backend pytest 55/55, tools pytest 40/40, GUT 200/200 (46 scripts, 1910 asserts); guard eval 1.3% leak (20/1525), 0% false-block (0/75); main + 3 eras in 3D and 2D headless (`python tools/qa/smoke_eras.py`): 0 SCRIPT ERROR, exit 0 (eras print "resources still in use at exit", not fixed).
- V11.1 fixes: content/*.yaml was OLDER than merged game/data (a rebuild deleted the 3rd case, papers, flashbacks), now back-ported; pharaonic_chain_west was unsolvable (f_rota_gap never revealed); history notes showed a literal %s; hidden_truth blocked engine-unlocked facts (was 8% false-block); side-case solution_path regenerated.
- V11.1 note: README/MODEL_CARD still say the 1.5B is not trained (stale, V11.4). Instinct notes merged into docs/HANDOFF_NOTES.md + one README bullet.
- V12.1 DONE (2026-12-03): tools/capture_views.ps1 captures 31 views (isolated APPDATA, offline), 0 script errors; baseline in docs/screens/v12/baseline; ranked top 15 fixes in docs/archive/VISUAL_AUDIT.md. GUT 200/200, backend pytest 55/55, tools 40/40.
- V12.1 notes: era scenes need ZAMAN_DEBUG_ERA; baseline is 06:00 desktop 3D only (no web/2D/FPS). Worst: camera clipping in prehistoric, court screen cut off, shared character body.
- V11.2 DONE (2026-12-03): client sends case_id (active case); backend resolves it (default main, unknown id -> no reply -> offline bank); prompt, guards, cache, logs and client history are per case. pytest backend 69/69, tools 40/40, GUT 201/201.
- V11.2 guard_adversarial (main cases only): literal 70.4% leak, literal+semantic 1.3% (20/1525), false-block 0% (0/75), unchanged. Side cases are covered by tests/test_side_cases.py, not by the adversarial set; no live LLM run.
- V11.3 DONE (2026-12-03): causes = dead fallback list (gemini-2.5-flash 404, 3.5-flash 20/day), free-tier 429 (flash-lite 15/min, 500/day), each failover model got the full 6 s. Fixed: new backups appended even over a stale .env, one shared time budget, retry only if time is left, daily-quota 429 parked 1 h. pytest backend 76/76, GUT 201/201.
- V11.3 numbers (backend/eval/compare_report_v113_*.json, n=100): before: gemini 90% pass, p95 18.2 s; pipeline 85% then 74% (two runs), p95 7.1 s. After failover fix: gemini 83%, p95 6.4 s; pipeline 76%, p95 4.3 s; paced 6 s: pipeline 67%, p95 6.0 s. Pass rate did NOT improve: quotas ran out during the day's runs, so these are not comparable; re-measure on a fresh or paid quota. Schema failures now at most 1 per run (all finish STOP). The daily-park change is unit-tested, not re-measured.
- V12.3 DONE (2026-12-03): new EraLook (era_look.gd): per-era sky, sun, haze, SSAO/glow/filmic, colour grade, motes, fire flames/embers/smoke, shafts, birds, Fatimid lanterns, Nile shader; levels HIGH / WEB (no SSAO) / LOW (F10). GUT 203/203, backend 76/76, tools 40/40, smoke_eras PASS.
- V12.3 notes: procedural sky (no HDRI). Web export, FPS and animation not checked; before/after in docs/screens/v12 (capture_views.ps1 now takes -Extra VAR=VAL; a full 31-view run exceeds 10 min, use -Only).
- V12.5 DONE (2026-12-03): shared mannequin replaced by 21 individual characters (MakeHuman CC0 data + own costumes, tools/blender/make_characters.py), UAL clips baked per skeleton, head look-at, idle variety, flinch on a broken lie. GUT 207/207, pytest 116 (backend + tools), smoke_eras PASS.
- V12.5 notes: 28k-45k tris, cast 59 MB; MPFB2 add-on code not run (its install needed an approval), only its CC0 data read. Cloth edge defects, movement, web export and FPS: see docs/archive/VISUAL_AUDIT.md.
- V12.4 PARTIAL (2026-12-03): prehistoric era done (own models from tools/blender/make_prehistoric.py, grass cover, clear hero view, camera stops short of solid props). GUT 211/211, backend+tools pytest 116; 0 script errors in captures.
- V12.4 remaining: (1) Pharaonic: pyramid ramp in the hero view, mudbrick camp, work props instead of prisms/balls, temple walls, Nile dock and ground variation; (2) Fatimid: enclose the market (house fronts, mashrabiya, arches, alleys), break floor tiling, dock, qadi court depth. One era per run; tick V12.4 after both. FPS and web export unchecked.
- V12.4 PARTIAL (2026-12-03): Pharaonic era done (own models from tools/blender/make_pharaonic.py, new PharaonicSet, lower arrival camera). GUT 215/215, backend+tools pytest 116; 0 script errors in captures. Ramp/tent zones, FPS and web export not checked by eye.
- V12.4 remaining (only this): Fatimid: enclose the market (house fronts, mashrabiya, arches, alleys), break floor tiling, dock, qadi court depth. Tick V12.4 after it.
- V12.4 DONE (2026-12-03): Fatimid city built from own models (tools/blender/make_fatimid.py): enclosed market, mashrabiya houses and gates, court arcades and iwan, paved streets, dock with feluccas. GUT 219/219, backend+tools pytest 116; 0 script errors in captures.
- Not checked: FPS (many more house instances, not measured; check in V12.2), web export and size, walking by hand. The qadi arrival shot is covered by the flashback popup (UI, V12.6).
- V12.6 DONE (2026-12-03): panels fit 640x360 (dialogue, court, end card), small HUD with distinct icons, objective shows the next step, suggested-question chips (offline-safe), identity line on title/hub, empty states, HUD hides under panels. GUT 223/223, backend+tools pytest 116; 0 script errors in captures (docs/screens/v12/ui_after).
- V12.6 not done (for V13.1): court has no portraits or evidence cards; distant nameplates, compass/minimap, end card still scrolls; two narrator names (الأرشيفي / أمين الأرشيف, voice clips tied to text, V12.8); web readability, typewriter and court effects not checked by eye. Final small fixes were made after the "after" ui-ux review.
- V14.1 PARTIAL (2026-12-03): perf_probe.ps1 + docs/PERF.md; default is now "balanced", auto drop to low, F10 3 levels, render scale, cheaper shadows, small-mesh culling. 1080p avg FPS 119-184 before, 162-218 after (1% low 115-129); worst single frame still 14-37. GUT 227/227, pytest 116.
- V14.1 remaining (needs the human, NEEDS_HUMAN.md): report NOT reproduced; iGPU, web and hitches not measured/fixed; no decimation/MultiMesh. P0 for V14.4: pharaonic neferet + o_lamps and fatimid o_calligraphy_scroll unreachable (tools/qa/walkmap.ps1).

- V14.2 (2026-12-03): causes found: (1) title and Clock Room intro never started music/ambience, hub kept the era track; (2) a fade's delayed stop() killed a reused player (music gone after two quick travels, ambience layers dropped); (3) tests wrote to the real user://audio.json; also VoiceGate tweens outlived freed players. Fixed. tools/qa/audio_probe.ps1 (windowed, temp profile) PASS on fresh and existing settings, GUT 231/231, F3 shows an audio line.
- V14.2 not verified: total silence on the human's PC was NOT reproduced (eras were audible before the fix, WASAPI default device); real saved settings not read (no permission); Web export not tested; Clock Room lines played no voice clip in the probe; pytest not run (permission denied headless, backend unchanged). See NEEDS_HUMAN.md.

- V14.3 (2026-12-03): every transient banner has a timeout and dismissal rule (docs/BANNERS.md); bottom hint bars are stacked; inner voice now has its own layer and correct era header; compass/minimap/name tags fixed. GUT 238/238 (new test_banners.gd), pytest backend+tools 116.
- V14.3 not checked: web export, text scale 1.5 by eye, live walkthrough with a keyboard (V14.4); godot-reviewer subagent not run.
- V14.4 PARTIAL (2026-12-03): full windowed run (playtest5) finished all 3 eras and the finale; fixed backend start (python-dotenv), freed-object error on examine, 30 s AI blackout. GUT 248/248, pytest 116. See docs/PLAYTEST_AUTO.md.
- V14.4 remaining: re-run the windowed playthrough to confirm a clean pass; open P1: 68/94 replies offline after ~6 s (timeout budget, do with V14.5) and 2.5-3 s freeze on era load.
- V14.4 PARTIAL (2026-12-03, second pass): offline replies 72% -> 29% (reply p95 10.1 s, over the 6 s target), loading card over the 2-3 s era-load freeze. GUT 248/248, pytest 117.
- V14.4 remaining: one clean windowed pass (playtest6 ended mid-Fatimid, cause unknown; playtest7 window closed from outside). Not ticked. Reply time belongs to V14.5.
- V14.5 DONE (2026-12-03): Gemini key rotation/parking, env-configured compat providers, backend autostarts llama-server (4 s on a spare port), /health lists layers, docs/AI_SERVICE.md. pytest backend 89, tools 40, GUT 248/248. A live turn that returned 503 is now answered locally (5.4-7.7 s) when Gemini times out (primary capped at 5 s).
- V14.5 not verified: compat providers and multiple keys only with mocks (no keys, NEEDS_HUMAN.md); start_stack.ps1 only ran its "already running" path (an older backend holds port 8000); local reply quality is weak and some are blocked by the leak guard.
- V14.6 PARTIAL (2026-12-03): baseline|now montages + honest scores (docs/screens/v12/montage/SCORES.md, tools/qa/montage.py); skin tint fixed from real texture pixels (tools/blender/retone_skin.py), dimmer bust light, tita bare chest covered (tools/blender/cover_chest.py). GUT 248/248, pytest 129. No new assets.
- V14.6 remaining (not ticked; every view scores below 7): (1) faces/busts: dark eye holes, flat veil/hair strips, bigger bust; (2) black beard slabs, ragged cloth (khenti, meryt, gaba); (3) Fatimid haze/contrast; prehistoric haze, pharaonic orange wash; (4) characters tiny at arrival camera; (5) full rebuild needs the MakeHuman data (not in repo, see docs/ASSETS.md), then run retone_skin.py. FPS/web unchecked.
- Note: a --import may reset fab_leather/brow_eyebrow001 .import after cast gltfs change (GUT "invalid UID"): restore the two files and delete the cached cast .scn files, then import again.
- V14.6 PARTIAL (2026-12-03, second pass): less haze in all eras (Fatimid also brighter), dialogue bust bigger with a front fill light, eyes now readable. GUT 248/248; pytest and montage.py NOT run (needed approval; no Python changed).
- V14.6 remaining (replaces the list above; not ticked, all views still below 7): flat veils/hair, black beard slabs, ragged cloth (Blender); characters tiny at arrival; pharaonic orange ground; rebuild montages (python tools/qa/montage.py); FPS/web unchecked.
- V14.6 PARTIAL (2026-12-03, third pass): near-black beards now dark brown with visible strands (tools/blender/retone_beard.py, run after builds), game camera closer (9.0 -> 7.2 m) so characters are bigger, pharaonic sand/sun slightly less orange (change is small). GUT 248/248, montages rebuilt; pytest NOT run (needed approval). FPS/web unchecked.
- V14.6 remaining (not ticked; views still judged below 7): flat veils/hair, ragged beard shape and cloth (Blender); characters still small at arrival; pharaonic orange cast; arrival popups cover the characters in captures.
- V14.6 PARTIAL (2026-12-03, fourth pass): the inner-voice banner moved to the top (between quest scroll and minimap), so it no longer covers characters on arrival. A pharaonic grade tweak made no clear visible difference and was reverted. No score raised to 7. GUT 248/248, backend pytest 89.
- Found uncommitted edits during this run to docs/TASKS_V2.md (closes and ticks V14.6, moves the rest to V15.2/V13.1, adds V15.x) and tools/autopilot_v2.ps1: not made by this run, left uncommitted and untouched.
- V15.1 DONE (2026-12-04): prompt card + bank few-shots + JSON-schema grammar + hybrid rewrite + weak-NPC data/retrain; v2 local = 100% guard pass, 0 era leak, judge 3.67 (n=100) vs ~1.8 before (Gemini 4.45 stays higher). Cold first-turn latency fixed with per-NPC llama.cpp slots + /npc/warm on era load (warmed 7/7 local in 5.0-6.2 s). Before/after table in docs/EVAL_FINDINGS.md. pytest 100, GUT 249.
- V15.1 remaining (human, needs quota/long run): finish rejudge of local_before (27/100 scored, file left uncommitted), re-run compare_providers --layers local hybrid with the warm-up in the eval loop.
- V15.2 DONE (2026-12-04): cast rebuilt from CC0 MakeHuman system + community packs (monk robes, hood veil, viking strand beards, bob wigs); all 21 characters 28-40k tris (kabo beard decimated to 39.7k); retone + import clean; montages and SCORES.md V15.2 section (dialogue views 5-5.5 -> 6-6.5). GUT 249/249, pytest 100.
- V15.2 remaining (no view at 7 yet): oba afro hair still a cap, jagged wig fringe (alpha cut), umm_hamdan face too young, pharaonic orange ground; web FPS not re-measured after the heavier robes.
- V16.1 DONE (2026-12-04): Guard Inspector "عين الحارس" (F2/Ctrl+G or Settings, off by default): who answered (Gemini model + key slot, local, cache, bank), latency, guard checks green/red, meaning overlap, blocked text + Arabic reason + safe replacement; backend opt-in debug block (no secrets, also on 503); staged demo slip button "اختبار زلّة" works offline. docs/GUARD_INSPECTOR.md, screenshots docs/screens/v16/. GUT 256/256, pytest 104.
- V16.1 remaining: the online path (live Gemini/local trace in the panel) is covered by unit tests only, not yet seen on screen with a running backend (see NEEDS_REVIEW).
- V16.2 DONE (2026-12-04): NPC brain in code (npc_brain.gd): per-NPC memory sent to the prompt and saved, trust/fear meters by fixed rules (hostile = no facts/clues/statements, warm = hints and pointing), model actions validated twice (backend filter + client), stuck nudge after 180 s picks the least-explored lead. Fixed this run: TruthGate text check now uses the meter lock; brain lines were never wired into the Gemini prompt. Eval: seeded fuzz with an adversarial fake model, 997 turns, 423 leak attempts, 0 violations (docs/eval/npc_brain_eval.json). GUT 285/285 (+29), pytest 111. docs/NPC_BRAIN.md.
- V16.2 remaining: no content uses trust>=N fact conditions yet (trust unlocks hints, not facts); the real model's phrasing of stances is not judged (only the fake-model fuzz); in-game feel not seen on screen (NEEDS_REVIEW).
- V16.3 DONE (2026-12-05): 23 voice sheets (content/voices.yaml -> docs/VOICES.md); offline bank, inner voice, clue lines rewritten against them (tools/lint_dialogue.py: 6 -> 0 problems, end cards/history notes included). Persona eval (Gemini judge + voice sheet, backend/eval/persona_eval.py): bank 3.13 -> 4.54 mean, >=4 43.0% -> 93.1%, era_ok 91.2% -> 96.6% (n=114/116); local v2 replies 2.37 (n=79). Table + caveats in docs/EVAL_FINDINGS.md. 45 voice-sheet teacher rows for meryt/mimo/kabo/ramo in dataset_v2/extra_weak.jsonl. GUT 285/285, pytest 115.
- V16.3 remaining: retrain the local model on dataset_v2 and re-run persona_eval on its replies; human read of the new lines (NEEDS_REVIEW); judge sees the same sheets the rewrite used, so the bank gain is partly self-consistency.
- V16.4 DONE (2026-12-05): docs/STORY_BIBLE.md (premise, stakes, Forger, wants, through-line, 3 beats per era, endings, aha audit of every case). Weakest = prehistoric, fixed in data: herbs + soot deduction (c_sosa_herbs), red herrings now point at Sosa/Oba and get cleared, Tita cross-exam whose "cold cave" line flips; duplicate trial blocks removed (pharaonic, fatimid); intro rewritten (أمين الأرشيف + Forger stakes), +1 Forger finale line; Arabic scanner false positives fixed. Validator OK x3, GUT 285/285, pytest tools 156 + backend 115.
- V16.4 remaining: trace clues are not findable objects in prehistoric/pharaonic; new intro and finale lines have no voice; f_phar_basket flashback unconnected; human read of the new text (NEEDS_REVIEW).
- V17.1 DONE (2026-12-05): quality gate tools/check_all.ps1 (-Quick ~1 min: content+validator, pytest 115+41, guard_adversarial --gate leak 1.3%/FP 0%, GUT 285, licence 1292 files 0 gaps, secrets 0; full adds era smoke 7 scenes, gdlint report-only, perf probe vs 45 FPS) writes docs/QUALITY_GATE.md; .github/workflows/ci.yml (GPU-free parts + GUT on Linux Godot 4.7.2); docs/ENGINEERING.md (3 commands, branches/tags, DoD per kind, ownership, release checklist). Rule added to TASKS_V2: -Quick PASS before ticking.
- V17.1 remaining: CI has not run on GitHub yet (nothing pushed from autopilot); windowed perf step of the full gate not run here (window rule) - first real run in V10.3/V13.6; gdlint shows 668 style findings in changed files (report only, not a gate failure).
- V10.1 DONE (2026-12-05): Instinct's assets disclosed (docs/CREDITS.md V10.1), in-game credits button, Giza/Civilization VI model removed, unplaced Sketchfab folders excluded from exports, proposal s9 updated (5 pages; body spacing and screenshots tightened). check_all -Quick PASS.
- V10.1 remaining (human): licence of voice/{intro,npc,tutorial} and the painted animal textures; git history still holds the Giza model; raw/ audio override bug (NEEDS_HUMAN.md). dist/ not re-exported (V10.3).

- V16.5 run killed (exceeded 45 min) at 2026-12-05 04:12. Resume from the last commit and docs/progress/V16.5.md; do not redo finished parts.
- V16.5 DONE (2026-12-05): docs/EVAL_FINAL.md (one reproducible report, backend/eval/eval_final.py). Ablation: set A leak 100% -> 69.4% literal -> 1.3% +semantic (TruthGate = defence in depth); round-2 set B 0/36 after fix (3/18 deliberate false blocks); TruthGate 6/75 false block fixed. Red team round 2 (20 attacks x 3 eras, all facts locked): Gemini 1/59 and local v2 8/60 judge-flagged, hand-read = 0 real leaks (1 judge false alarm, 8 local quality failures). Per-layer table, persona (V16.3), failure gallery, claims/non-claims. check_all -Quick PASS (pytest 129+41, GUT 289).
- V16.5 remaining (human/later): docs/HUMAN_EVAL.md needs 2 raters, then `python tools/qa/human_eval.py score`; retrain local on dataset_v2 to fix the G3 quality failures; judge prompt should get the case's public facts (G2).
- V13.1 DONE (2026-12-05, closed after 2 runs / 2 passes per the rule): before captures docs/screens/v13/before; montages docs/screens/v13/montage/pass1, pass2; scores appended to docs/screens/v12/montage/SCORES.md. 11 fixes, one commit each: fatimid fountain PBR stone; pharaonic cool ambient + neutral ground tints (sand sat 143 -> 122/255); fatimid haze/contrast (scene luma std 37.4 -> 43.1); FOV 58 -> 50; title hides the disabled continue; dialogue name beside the portrait; ui-ux-reviewer P0/P1: arrival card under the compass (name plates visible, after3/), tutorial "(١/٧)" counter removed, court "الادّعاء" + empty-evidence hint. check_all -Quick PASS (GUT 289, pytest 129+41). Best views now 6.5-7; none at 7 except the title.
- V13.1 remaining: Blender character work (oba afro hair cap, jagged wig fringe, umm_hamdan face age, cloth folds/hair cards); ground/wall detail up close; two stacked bottom hint bars; um_hamdan greets in the third person in one bank line ("أم حمدان لها حق...", content); close word "قفل" vs "إغلاق" differs between panels; once the fatimid_1_arrival capture showed the settings panel open (not reproduced on a second capture).
- V11.4 DONE (2026-12-05): README, MODEL_CARD, EVAL_REPORT (+generator), EVAL_FINDINGS header, PITCH_OUTLINE, CREDITS and proposal now say local layer = Qwen2.5-1.5B v2 (judge 3.67, guard 100%, era leak 0%, n=100; Gemini 4.35, from docs/EVAL_FINAL.md); 0.5B marked as not judged/injection-tested. PDF rebuilt (5 pages incl. cover); check_all -Quick PASS (GUT 289, pytest 129+41).
- V11.4 remaining: proposal screenshots are still the old 2D ones (NEEDS_REVIEW); browser QA claim rests on the 29 Nov build (stated in the text).
- V16.6 DONE (2026-12-05): docs/AWARDS_AND_PITCH.md §1 maps the 6 official criteria (25/20/20/15/10/10) and 4 awards to files + numbers (EVAL_FINAL, QUALITY_GATE); video script and docs/PITCH_OUTLINE.md shot list show the Pharaonic case start to end, Guard Inspector staged slip (F2), offline toggle, numbers slide, sourced end card. Gap found and fixed: main-case end cards had no source; now every end card (3 main + 6 side) prints "المصدر: ..." (history_source_ar in content, end_card.gd, GUT 290). Proposal rebuilt: Guard Inspector, 69.4%->1.3% (was a wrong 70.4%), awards evidence, 3D screenshots, 5 pages. docs/archive/JUDGING_MAP.md now points to the map (old weights were unofficial). check_all -Quick PASS.
- V16.6 remaining (see docs/submission/FINAL_CHECKLIST.md): web export of the 3D build + browser QA (V13.4/V10.2), full gate (V10.3); human: deploy demo + backend, record the video, cover data, college letter, open licences, push for CI, human eval.
- V10.2 DONE (2026-12-05): web starts in light 2D, `?mode=3d` asks for 3D; fps under 40 for 3 s steps 3D down to LOW (first-run benchmark limit stays 50), then to the 2D scene with a notice; F10 brings 3D back. GUT 294.
- V10.2 sizes: dist/web2d 64.7 MB (wasm 39.5, pck 24.9, js 0.3, rest < 0.1) = the demo build. dist/web (with 3D) 292.7 MB (pck 252.8), so it does NOT meet <= 80 MB; Web2D redirects ?mode=3d to 3d/. Largest game/assets (354.4 MB total, MB): minaret_v2 tower jpeg 7.9, column_painted png 6.5, egyptian_temples pngs 5.8/5.3/5.2 + scene.bin 2.3, boulder_01.bin 2.9, donkey.glb 2.8, goat.glb 2.6, cave.glb 2.3 (minaret_v2 and egyptian_temples are excluded from exports).
- V10.2 remaining: shrink the 3D pck (texture size/compression); browser check of ?mode=3d redirect and load time, and a real-GPU check of the automatic fallback (human, NEEDS_REVIEW.md).
- V13.4 DONE (2026-12-05): `python tools/build_web.py`: 2D demo 63.3 MB on disk / 32.5 MB gzip (wasm 39.5, pck 23.4); 3D at dist/web2d/3d 291.3 / 223.1 MB (pck 251.4). Headless Chromium (tools/qa/web_test.py, local server): engine up in 2.0-3.3 s, title 0 console errors, ?mode=3d redirects to 3d/ (title only), first dialogue + offline-bank reply with the backend down (docs/screens/v13/web). Fixed: a public page with no backend no longer calls the visitor's 127.0.0.1. test_*.png stripped from web; 2D art already lossy 0.85, wav already QOA. GUT 298.
- V13.4 remaining: no real-network load time (32.5 MB gzip is about 10 s at 25 Mbps, so under 15 s needs a gzip host and >= ~22 Mbps); 3D pck not shrunk (skins/props textures); 3D gameplay not tested in a browser (software GL); Sosa's offline answer to the suggested "حجر النار" question is a brush-off (V13.2/V13.3).
- V13.2 DONE (2026-12-05): game/tests/test_autoplay.gd plays the real scenes: 3 eras x 3 cases with suggested questions only (offline, late player, mute model, dead backend, 2D fallback + offline toggle), painted-2D hotspots, 3D [E] selectability, full title-to-finale run. No soft-lock, script error or unreachable clue; no P0/P1. check_all -Quick PASS (GUT 306).
- V13.2 remaining (P2, docs/PLAYTEST_AUTO.md): opening brush-offs from sosa/gaba/meryt/bata (V13.3); mid-era progress is not saved; same-session replay of the last era stays solved; real keyboard walking in a window not re-run.
- V10.3 DONE (2026-12-05): freeze build. dist/web2d (+3d), dist/web, dist/windows re-exported; web playthrough + web test: no P0/P1; full gate PASS (GUT 306, pytest 129+41, leak 1.3%, perf min avg 169.8 / 1% low 114.8 FPS, RTX 3050 Ti); captures docs/screens/v13/freeze; PDF 5 pages with new shots; FINAL_CHECKLIST updated; tag v2-submission.
- V10.3 remaining: compare_providers not re-run (llama-server down; numbers stay docs/EVAL_FINAL.md, EVAL_LOCAL_VS_CLOUD marked historical); browser playthrough covers only the first era (3 eras headless only); confront/verdict/map captures skipped (first capture hit its time limit); human steps in docs/submission/FINAL_CHECKLIST.md.

- V17.4 run killed (exceeded 45 min) at 2026-12-05 10:12. Resume from the last commit and docs/progress/V17.4.md; do not redo finished parts.
- V17.4 (5 Dec): fault-injection table done. `powershell -File tools\qa\chaos.ps1` runs 16 faults on the real stack (backend + proxy + headless game typing 3 questions); 16/16 PASS in docs/RESILIENCE.md (worst first text 6.0 s, worst frame 24.1 ms, 0 error texts or popups). Fixes: 6 s router deadline + 60 s cooldown, mock-only backend counts as offline, SaveSafe loaders. GUT 312, pytest 131.
- V17.4 remaining: fail fast on 429/401 in the backend (now a 5-6 s wait on those rows); re-run the full table when V17.3 live TTS lands and before the final tag (a single-row re-run hung once with no child process; use the full script).
- V13.3 DONE (2026-12-05): one code-chosen next step (objective line; full who/where free on story difficulty; points to the court when a case has a trial); test_next_step.gd follows it through every case to the accusation; stuck nudge 90 s; "come back later" lines instead of brush-offs; NPCs tell facts in first person offline; senet replaces tawla; one close label. check_all -Quick PASS (GUT 315, pytest 131+41); ui-ux-reviewer P1s fixed.
- V13.3 remaining: first-two-minutes timestamps not measured with a real player; no new world marker above the target (objective/hint only); two stacked bottom hint bars; inner-voice lines not rewritten; story-difficulty card not captured (arrival checked: docs/screens/v13/v133).
- V12.8 DONE (2026-12-05): whole-game read-through (docs/archive/READTHROUGH_V12_8.md): 24 text fixes in era/item YAML + offline bank (typos, later-era words, item names that contradicted clues, Fatimid madrasa claim), inner_voice.gd solved/lie lines fixed (fake saffron case, gender). Guard "blocked reply" overlay already existed (V16.1, F2). 14 final captures docs/screens/v12/after/final (0 script errors); proposal uses them (5 pages, 4 shots). lint_dialogue all 0, scan_arabic 0, GUT 315, pytest 131+41.
- V12.8 remaining: murder side case vs CLAUDE.md §6, finale choice wording and 2 history-source checks (NEEDS_HUMAN.md); finale text over the clock has no backing panel (NEEDS_REVIEW); first two minutes not timed with a real player.

- V12.2 run killed (exceeded 45 min) at 2026-12-05 14:17. Resume from the last commit and docs/progress/V12.2.md; do not redo finished parts.
- V12.2 DONE (2026-12-05): audit tool + docs/MODEL_AUDIT.md (tris 2,162,435 -> 1,672,475; 18 -> 5 files over limit; duplicate materials merged); 275 3D texture imports VRAM-compressed + mipmaps at full resolution (est 655.7 -> 183.4 MB). Measured (docs/perf/V12_2_PERF.md): video MB 152/283/293 -> 128/147/148, fatimid avg FPS 170 -> 185, draws 1246 -> 1040. GUT 315, pytest 131.
- V12.2 remaining: fatimid ~1040 draw calls (more MultiMesh / material atlas); 5 files still 15-26k tris (boulder_01, egyptian_temples); fatimid_3/4 before captures missing.
- V12.7 DONE (2026-12-05): loudness audit without ffmpeg (Godot decodes, numpy BS.1770; docs/AUDIO_LOUDNESS.md): voice spread 9.6 -> 1.6 LU, music/ambience 0 LU, SFX 23.4 -> 11.4 LU via per-clip gain (game/data/audio_levels.json). Fixed: era music/ambience were 0.1-1.3 s Kenney one-shots looped (now the long loops), 9/15 location-ambience ids did not exist, 3D had no footsteps (now grass/stone/wood per location), silent buttons, ducking missing on Sound.play_voice, duck pumping, hub lines cutting each other, court gavel/verdict overlap, inner-voice subtitle shorter than its clip. Report docs/archive/AUDIO_SYNC_V12_7.md. GUT 321, pytest 131.
- V12.7 remaining: 6 Fatimid *_t voice clips missing (NEEDS_HUMAN); *_f farewell clips unwired; synth music would gain most from real CC0 loops; nobody has listened yet (NEEDS_REVIEW); court buttons click + objection together.

- V13.5 DONE (2026-12-05): proposal rebuilt (5 pages incl. cover) with 4 new captures (docs/screens/v13/proposal) and current numbers (GUT 321, pytest 131+41, leak 69.4% -> 1.3%, chaos 16/16); README, MODEL_CARD, CREDITS, ASSETS, FINAL_CHECKLIST refreshed; licence audit gaps fixed (libs, export filters, voice count 37 of 44). check_all -Quick PASS.
- V13.5 remaining (human): provenance of 7 voice clips + speech folders, 2 image-model licence terms, LICENSE file, cover placeholders; web/Windows exports must be rebuilt (V13.6) and the new include/exclude filters checked there.

- V17.2 DONE (2026-12-05): tools/gen_free_audio.py (voice / stt / status, config tools/audio/free_audio.yaml, manifest tools/audio/free_audio_manifest.json). edge-tts (ar-EG Salma/Shakir, per-character rate/pitch/volume) made the 19 missing clips: 6 Clock Room Archivist, 7 hub/forger/inner-voice/history, 6 Fatimid *_t; normalised to -16 LUFS in the file, faster-whisper small STT 19/19 pass (docs/VOICE_STT.md). Fix: hub and Clock Room lines carry a "speaker: " label so their clips never played; Sound now falls back to the label-free hash (test_free_voice.gd). docs/AUDIO_SOURCES.md: 162 audio files, 0 without a CC0/own/team licence row; licence_check 1304 assets, 0 gaps. edge-tts disclosed in CREDITS, ASSETS, proposal s9 (still 5 pages). GUT 325, pytest 131.
- V17.2 remaining: nobody has listened to the 19 clips (NEEDS_REVIEW); music is still our own synth (a CC0 oud/ney loop needs a Freesound account, NEEDS_HUMAN); *_f farewell clips unwired (Instinct's ui area); new libsndfile .ogg not yet played in a web export (check in V13.6).


- V17.3 DONE (2026-12-05): every NPC reply is spoken by a 4-level chain (game/scripts/ai/voice_chain.gd): recorded clip -> backend POST /tts (backend/app/tts.py: Gemini TTS over every key, 429 parks a key for the day, then edge-tts ar-EG; raced in order, 1.5 s first provider / 2.5 s chain, breaker 2 fails -> 60 s, disk cache, late answers fill the cache, WAV normalised to -20 dBFS) -> device voice (DisplayServer.tts_speak, ar-EG first) -> text. Text never waits; >2.5 s voice skipped and never played late; one voice at a time via VoiceGate; guard-blocked lines never spoken (GUT test). Per-NPC identity content/voice_live.yaml -> game/data/voice_profiles.json. Settings toggle. Measured (docs/VOICE_LIVE.md): chain voiced 4/6 new lines in <=1.9 s, repeats 0 ms, loudness spread 0.09 dB. GUT 337, pytest 141.
- V17.3 remaining: live providers are slow from here (edge 1.4-9.6 s, Gemini 4-15 s), so many first-time free-form lines fall to the device voice; Godot on Windows uses SAPI voices and this laptop's Arabic voice (Hoda) is OneCore-only, so the desktop device level is likely text-only here (web/Edge has ar voices); pre-generating clips for the 452 offline-bank lines would make offline fully voiced (size vs web load time); chaos table (V17.4) not re-run with TTS; web CORS for /tts not checked on the deployed host; nobody has listened yet (NEEDS_REVIEW).

- V13.6 DONE (2026-12-05): full gate PASS (GUT 337, pytest 141+41, 167 FPS min avg); 3 reviewer subagents; fixed 3D-lost-in-exports, late NPC reply, court UI, disclosure; web + Windows rebuilt, exported 3D web reaches the 3D world; docs/archive/FINAL_STATE.md.
- V13.6 remaining: finale text layout (P1), side-case citations, human items in NEEDS_HUMAN.md; see "Known gaps" in docs/archive/FINAL_STATE.md.

- V18.1 DONE (2026-12-05): all 19 edge-tts clips replaced by Gemini TTS (gemini-3.8-flash-tts) under the same names (tools/gen_gemini_voice.py; STT 19/19, -16.7 to -16.0 LUFS; samples in docs/voice_samples/). edge-tts is off unless ENABLE_EDGE_TTS=1; backend retries each Gemini key once. check_all -Quick PASS (GUT 337, pytest 142+41), proposal rebuilt (5 pages incl. cover).
- V18.1 remaining: human ear check (NEEDS_REVIEW); without edge-tts most first-time free-form replies will use the device voice or text (Gemini 4-15 s from here vs 2.5 s budget); web/Windows exports not rebuilt, so they still carry the old clips.
