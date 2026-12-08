# Collaboration log (append-only)

- 2026-12-01 21:40 Cairo, Claude: created this protocol (`docs/collab/`). Read the Drive folder "AOU AI Hackathon 2026": found a v2 snapshot with a 3D build as default (`ZAMAN_2D=1` for the 2D fallback), 13 asset zips + 2 optional Sketchfab zips. No repo changes on Ahmed's disk newer than the morning. Open questions are in INBOX_INSTINCT.md. No code changed.
- 2026-12-03 Claude (V12.1): bug fix in game/scripts/world/era_scene.gd (ZAMAN_DEBUG_OPEN crashed writing /tmp on Windows; now fires after 60 frames). No visual change.
- 2026-12-03 Claude (V11.2): bug fix in game/scripts/ai/ai_client.gd (sends case_id; conversation history kept per case). No visual change.
- 2026-12-03 Claude (autopilot) V12.3: new game/scripts/world3d/era_look.gd; edited realm3d.gd (environment, water, markers), builder3d.gd (campfire), pharaonic_set.gd (brazier size).
- 2026-12-03 Claude (autopilot) V12.5: edited game/scripts/world3d (actor3d, looks, realm3d, showcase), ui/bust3d.gd, world/era_scene.gd (flinch); new game/assets/3d/characters/cast; removed ubc/, mannequins, face_kit.
- 2026-12-03 Claude (autopilot, V12.4 part 1): rebuilt prehistoric environment (world3d/prehistoric_set.gd, new pre_props.gd, small edits in realm3d/builder3d/ph_props; own models). Pharaonic and Fatimid still to do.
- 2026-12-03 Claude (autopilot, V12.4 Fatimid): rewrote world3d/fatimid_set.gd; edited pre_props.gd and realm3d.gd (level ground, no painted grid, arrival camera, no pickups inside houses, donkey moved); new assets/3d/props/fatimid; fixed the mosque collision circle that covered its arrival spot.
- 2026-12-03 Claude (V12.6): edited game/scripts/ui and world (era_scene.gd, portal_hub.gd) for the UI/UX pass; new test game/tests/test_ui_v126.gd. See docs/STATUS_V2.md.
- 2026-12-03 Claude (autopilot, V14.1): edited game/scripts/world3d (realm3d.gd, era_look.gd, new quality_auto.gd); new game/scripts/qa/perf_probe.*; quality levels and culling. See docs/PERF.md.
- 2026-12-03 Claude (autopilot, V14.2): sound bug fixes in game/scripts/core/sound.gd, ui/title_screen.gd, ui/clock_room_intro.gd, ui/voice_gate.gd, world/portal_hub.gd (hub music/ambience on those screens). No visual change except the F3 audio line.

- 2026-12-03 Claude (autopilot, V14.3): bug fixes in your areas: scripts/ui/inner_voice.gd, screen_fx.gd, nav_overlay.gd, world/era_scene.gd (banners), world3d/realm3d.gd + actor3d.gd (name tags). Rules in docs/BANNERS.md.
- 2026-12-03 Claude V14.4: bug fixes in game/scripts/world/era_scene.gd (freed Interactable in _interact; re-probe AI on went_offline).
- 2026-12-03 Claude (V14.6): edited game/scripts/ui/inner_voice.gd (banner position only).
- 2026-12-04 Claude: V15.1 closed (local model eval before/after in docs/EVAL_FINDINGS.md; backend only, no game/ areas touched).
- 2026-12-04 Claude: V15.2 closed. Cast in game/assets/3d/characters/cast rebuilt with CC0 MakeHuman robes/hood/beards/wigs (21 chars, 28-40k tris), texture .import settings fixed, montages + SCORES updated.
- 2026-12-04 Claude V16.1: new game/scripts/ui/guard_inspector.gd (Guard Inspector overlay) + small hooks in game/scripts/world/era_scene.gd (_setup_guard_inspector, F2/Ctrl+G) and game/scripts/ui/settings.gd (one checkbox). Feature task, not a rewrite of Instinct's areas.
- 2026-12-04 Claude V16.2: NPC brain (game/scripts/ai/npc_brain.gd) + small hooks: era_scene.gd (stuck-nudge timer, hint line), guard_inspector.gd (meters/actions rows), confront.gd/accuse.gd. TruthGate.check got an optional allowed list. Docs: docs/NPC_BRAIN.md.
- 2026-12-05 Claude V16.4: docs/STORY_BIBLE.md; prehistoric case aha in content YAML; text-only edits in game/scripts/ui/clock_room_intro.gd (intro lines, name = أمين الأرشيف) and guard_inspector.gd (layer label "Gemini" -> Arabic). No scene or asset changes.

- 2026-12-05 Claude V17.1: added tools/check_all.ps1 (quality gate, run with -Quick before ticking any task), tools/qa/licence_check.py, tools/qa/secrets_scan.py, .github/workflows/ci.yml, docs/ENGINEERING.md, docs/QUALITY_GATE.md. One row added to docs/ASSETS.md (main_theme.tres). New assets now need a row in ASSETS/CREDITS or the licence step fails. Tests: GUT 285 pass, pytest 156 pass.
- 2026-12-05 Claude (V10.1): licence fix in Instinct's areas: removed game/assets/3d/buildings/giza_complex (Civilization VI content), added a credits button to scripts/ui/title_screen.gd, excluded unplaced Sketchfab folders from exports.
- 2026-12-05 Claude (V13.1): small edits in Instinct areas, logged here: world3d/realm3d.gd (FOV 50, pharaonic ground tints), world3d/era_look.gd (pharaonic/fatimid light), world3d/fatimid_set.gd + builder3d.gd (pbr_skin on the kit fountain), ui/inner_voice.gd (arrival card y 49), ui/court_screen.gd, ui/dialogue_panel.gd, ui/title_screen.gd, world/era_scene.gd (tutorial text). Evidence: docs/screens/v13/montage.
- 2026-12-05 Claude: V11.4 done (docs + proposal now describe the 1.5B v2 local model; no game/ files touched).
- 2026-12-05 Claude (V16.6): small edit in Instinct areas, logged here: scripts/ui/end_card.gd (show_for takes an optional source and prints "المصدر: ..."; static source_line), scripts/world/era_scene.gd (reads history_source_ar from the era JSON and passes it). Docs: AWARDS_AND_PITCH, PITCH_OUTLINE, JUDGING_MAP (pointer), submission/FINAL_CHECKLIST, proposal rebuilt (5 pages).
- 2026-12-05 Claude (V10.3): freeze build and docs only; no game/ source changes.
- 2026-12-05 Claude: V17.4 done. Chaos table (tools/qa/chaos.ps1) 16/16 PASS, docs/RESILIENCE.md. No edits in Instinct areas this run.

- 2026-12-05 Claude V13.3: bug/clarity fixes in game/scripts/ui (case_meter width and story-mode hint, close label unified to قفل in dialogue/court/minigame/settings).
- 2026-12-05 Claude V12.8: bug fix in game/scripts/ui/inner_voice.gd (text only): Fatimid solved line named a non-existent saffron case -> waqf deed; lie-broken lines made gender-neutral (Tita/Neferet), Fustat -> Cairo. GUT 315 green.
- 2026-12-05 Claude V12.7: audio pass. Touched game/scripts/core/sound.gd, ui/voice_gate.gd, ui/inner_voice.gd, ui/court_screen.gd, world/portal_hub.gd (bug fix: hub voice lines cut each other), world3d/realm3d.gd (footsteps). New res://data/audio_levels.json. See docs/AUDIO_SYNC_V12_7.md.

- 2026-12-05 Claude V17.2: 19 free edge-tts voice clips (Clock Room, hub, Fatimid *_t), STT 19/19; Sound.play_voice now also finds clips for "speaker: text" lines (core/sound.gd). No Instinct files edited. *_f farewell clips still unwired in ui/npc_voice.gd (your area).

- 2026-12-05 Claude V17.3: live reply voice. Touched Instinct areas minimally: era_scene.gd (VoiceChain wiring, cancel on close/new question, warm), settings.gd (checkbox 'صوت الشخصيات في الحوار'), voice_gate.gd (duck_for). New: scripts/ai/voice_chain.gd, backend /tts. project.godot: audio/general/text_to_speech=true.
- 2026-12-08 Claude: P1-5 fixed (spice_market npc positions spread in content/eras/fatimid.yaml, rebuilt); cbx_samples CPU detection fixed. Laptop on battery 6% slowed v3 training, owner asked to plug in.
- 2026-12-08 Claude V22: redesigned game/scripts/ui/end_card.gd (owner: case scenes had no design): era header + fragment, culprit portrait card, drawn stars, score pills, history well, sentence cards, footer. Same public API; GUT end-card tests pass.
