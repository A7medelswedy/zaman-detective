# Zaman Detective (محقق الزمن), v2 working notes for Claude Code

Entry for the AOU AI Hackathon 2026, Track 1. Godot 4 detective game: the player investigates a crime in three eras (Fatimid Cairo, Pharaonic Egypt, Prehistoric Nile), questions AI-driven NPCs, collects evidence, and accuses. Arabic first, RTL. Finals: Dec 28 to 29, Cairo. Feature freeze: Dec 2, 6 PM.
Judging: Innovation 20, Technical 20, AI Methodology 20, Impact 15, Scalability 10, UX 10, Presentation 5, plus Best Arabic AI Solution. See docs/JUDGING_MAP.md.

## Layout
- game/: Godot project (scripts/core logic, scripts/world 3D scenes, scripts/ui, assets, tests with GUT).
- backend/: FastAPI service that calls the LLM. app/guards.py is the output guard. eval/ holds the adversarial eval.
- content/: case, era, item and meta-plot data (JSON). data/, tools/: dataset, audio and build scripts.
- docs/: design, eval, credits, costume research, judging map.

## Rules that never bend
1. Truth in code. The LLM writes language only. Facts, lies, the culprit and the solution live in data and are enforced by code (guards, truth gate). Never let a model reply decide what is true.
2. Real history needs a named source. Where evidence is thin, label it "reconstruction". Keep fiction framing separate from sourced history.
3. Assets: CC0 or CC-BY only. Verify the license on the source page, then log name, author, URL and license in game/assets/3d/CREDITS.md (and docs/CREDITS.md for other assets). No unlicensed or "free for personal use" assets.
4. No secrets in files, commits, logs or messages. Keys come from environment variables only (backend/.env.example lists the names). Do not add a real .env. Never read the user's mail or other private data.
5. No paid action (hosting, API credits, asset purchases) without asking Ahmed.
6. The original project and the Dec 3 screening version are never edited. Work only in this v2 copy.
7. Keep the 2D fallback working (ZAMAN_2D=1).

## Run and test
- Godot: after adding a class_name script or assets run `godot --headless --path game --import`.
- Unit tests: `godot --headless --path game -s addons/gut/gut_cmdln.gd -gdir=res://tests -gexit`. Known failures: 6 tests that need audio files not present in the sandbox.
- Backend eval: `cd backend && python3 -m eval.adversarial` (writes docs/EVAL_ADVERSARIAL.md numbers). Backend tests: `pytest` in backend/ if installed.
- Env flags: ZAMAN_2D=1 (2D build), ZAMAN_NO_TOUR=1 (skip intro).

## Ownership after handoff (Dec 3, 2026)
Ahmed handed the whole project to Claude Code. Claude Code now owns every folder, including game/scripts/world, ui, core, world3d, assets and tests. The old art/scene/UI agent has stopped. The two standing limits that still apply to how you work: never edit the original project or the Dec 3 screening version, and keep small commits with clear messages, never rewriting history. Run GUT before each commit.

## TODO for Claude Code
1. New case JSON for the remaining eras with a named source per historical claim, validated by test_validator.py and the GUT tests.
2. QLoRA notebook and script (base in docs/FINETUNE.md), with the dataset format from docs/DATASET.md. No keys or weights in the repo.
3. Arabic register check in backend/eval (MSA vs dialect, mixed-script leaks).
4. Update docs/MODEL_CARD.md and the proposal text with attributions from CREDITS files.
5. Extra paraphrase-leak cases for the adversarial eval, and report the honest numbers.

## Standing constraints from Ahmed (stated in chat, Dec 1 to 3)
- Ahmed writes Egyptian Arabic and is blunt. Do the work, no detours. Never lead with "can't be done". Never sit idle.
- No modern words in anything a character says or the player reads in an ancient era (no WiFi, Tagamoa traffic, tuk-tuk, Facebook, mobile, car, electricity). The phone mechanic and the hub finale are modern by design. Real history needs a named source, thin evidence is labelled "reconstruction".
- Voice scope: change only the voices and lines Ahmed explicitly flags, plus any clip that genuinely needs fixing (leaked style instructions, modern words, wrong era). Do not re-voice anything else. The 16 old NPC greetings stay exactly as they are (his decision, Dec 2, 10:01 PM, no billing, no re-voicing).
- The museum intro narration is the ORIGINAL male narrator voice that Ahmed chose. It is restored byte for byte (intro_01..08 oggs, text in docs/INTRO_NARRATION.txt and scripts/ui/intro_tour.gd). Do not rewrite it or re-voice it. His reference file was audio-c52c653c.mp3, same text as STORY.
- Kore (the Gemini TTS voice name used for the Archivist, arrival and history clips) is NOT his pick for narrator-type lines. Whenever you generate or deliver narrator-type audio, flag the voice for his ear before treating it as final.
- Audio must be proven by measurement AND speech-to-text transcription, then confirmed by Ahmed's ear. TTS can speak its own style prompt aloud, so every generated clip needs a transcript check.
- Fixes land in the game itself, never only worked around in a recording or screenshot.
- Never put keys or tokens in files or messages. Ask before any paid action. The Gemini key is in Ahmed's vault, free tier: 10 TTS requests per day per model.
- The 3D build is submitted with the 2D fallback. 3D is the default only if it reaches 45 FPS on his RTX 3050 Ti (not measured yet).
- No more video or screen-recording work. Ahmed cancelled it on Dec 2.

## Architecture map (game/)
- project.godot: Godot 4.7, GL Compatibility, viewport 640x360 scaled to 1280x720, autoloads GameState (scripts/core/game_state.gd) and Sound (scripts/core/sound.gd). Main scene scenes/main.tscn.
- scenes/: main.tscn (title and flow), hub.tscn (Clock Room hub), eras/{prehistoric,pharaonic,fatimid}.tscn, plus preview and QA scenes (demo_flow, showcase, glb_preview, ui_*_preview).
- scripts/core: case engine and truth logic (case_engine, confront, accuse, court_engine, case_board, evidence_board, item_engine, hints, tutorial, timeline, meta_plot, game_clock, sound, prefs, game_state).
- scripts/ai: ai_client, ai_router, intent_matcher, offline_bank, truth_gate (LLM writes language, code decides truth).
- scripts/world: era_scene.gd (main era controller, UI wiring), player, illustrated_scene (2D), portal_hub, atmosphere, interactable, demo_director and demo_flow (QA drivers, off in normal play).
- scripts/world3d: realm3d (3D world and player), per-era sets (prehistoric_set, pharaonic_set, fatimid_set), actor3d, builder3d, looks, ph_props.
- scripts/ui: dialogue_panel, hud_bar, notebook, end_card, court_screen, finale_screen, clock_room_intro, intro_tour, voice_gate (one voice at a time, fades, music ducking), screen_fx (title cards, portal travel), archive_screen, case_board_panel and more.
- assets/: 3d (CC0/CC-BY models, CREDITS.md), art, audio (music, ambience, voice oggs, intro oggs), fonts, theme.
- data/eras/*.json (era content), data/offline/*.json (offline fallback bank and forbidden-word lists), data/meta.json (Archivist, arrival and finale lines).
- backend/: FastAPI AI service (app/guards.py output guard), deployed via render.yaml (free plan, key set in the dashboard only).

## Run, test, render
- Godot binary used in the sandbox: Godot_v4.7.2-stable_linux.x86_64. GUT: `cd game && godot --headless -s addons/gut/gut_cmdln.gd -gdir=res://tests -gexit`. At HEAD ed170f7: 46 scripts, 200 of 200 tests pass, 1913 asserts. (The older note above about 6 audio-dependent failures is out of date.)
- Launch one era directly: `ZAMAN_NO_TOUR=1 ZAMAN_DEBUG_ERA=prehistoric godot --path game res://scenes/eras/prehistoric.tscn`.
- Useful env flags: ZAMAN_2D=1 (2D build), ZAMAN_NO_TOUR=1 (skip museum tour), ZAMAN_DEBUG_ERA, ZAMAN_DEBUG_OPEN (map, archive, dialogue), ZAMAN_DEBUG_PANEL (inventory), ZAMAN_DEBUG_TRAVEL, ZAMAN_DEBUG_TOD, ZAMAN_DEBUG_QUIT, ZAMAN_DEMO (scripted player, list of npc/object ids).
- Sandbox renders: no GPU or sound card. Use `xvfb-run -a -s "-screen 0 1280x720x24" godot --rendering-driver opengl3 --path game --resolution 1280x720 --write-movie out.png --fixed-fps 30 --quit-after N res://scenes/eras/<era>.tscn`. This writes a PNG sequence plus a wav. Speed is only about 1 to 2 frames per second, so keep N small (60 to 150) and never run two Godot processes at once. The audio driver error about ALSA is harmless.
- Speech-to-text check for clips: faster-whisper "small" (workspace box).

## Where things live outside the repo
- Drive v2 folder: 1D8NiwZvXKzyrDtUKETbARGBOP5VYgCrV (zaman-v2 asset zips, code-docs zip, README-UNZIP.txt).
- Drive Claude handoff folder: 1IfgYtan-anzovWmJGksiu8UQvr4O0NPL (CHARACTER_HANDOFF.md, zaman-character-handoff.zip).
- Current state and open items: HANDOFF_STATE.md at the repo root.
