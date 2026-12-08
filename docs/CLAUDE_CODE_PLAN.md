# Plan for Claude Code (live in the terminal with Ahmed). Do in this order. Report real numbers only.

Context: Instinct built game/ and content/ (3D, side cases, voice) but had no access to our model/backend work. We own backend/, training/, models/, data/dialogues. Deadline Dec 10 (verify), finals Dec 28-29. Rules: CLAUDE.md (no keys, CC0/CC-BY only, LLM writes language, code decides truth, keep 2D fallback ZAMAN_2D=1).

## A. Merge and prove it works (no new features)
1. Ahmed commits our WIP, then runs tools\merge_instinct.ps1 (new git branch merge/instinct-*).
2. python tools\build_content.py ; python tools\validator.py  -> every era incl. extra_cases must validate. Fix content errors, do not weaken the validator.
3. Backend: cd backend && python -m pytest -q ; python -m eval.guard_adversarial --write. Required: tests green, leak rate still ~1.3%, false-block 0%. (guards.py now also has hidden_truth and culprit_named from Instinct.)
4. Godot: godot --headless --path game --import ; GUT (see CLAUDE.md). Expect ~200 tests; report the exact pass count. Launch each era headless one at a time.
5. Compare docs\collab\instinct_copy\{CLAUDE,README,NEEDS_*}.md with ours; merge by hand, keep our V10 notes.

## B. Backend must understand side cases (real gap)
Client (game/scripts/ai/ai_client.gd) sends era+npc only; backend (app/content.py, guards.py, prompt.py) reads era["case"] (main case only). Compiled era JSON now has "cases" (main + extra_cases).
- Add optional case_id to TalkRequest and to the client body (engine.case_data id).
- content.py: resolve the case by id (default main); prompt.py, guards.py, semantic.py use that case's facts/lies/npcs.
- Tests: a side-case talk passes guards with its own facts and is rejected for main-case facts. Update TruthGate expectations if needed (Instinct's GUT tests must stay green).

## C. LLM layer fixes (numbers from docs/EVAL_FINDINGS.md)
- Gemini row: 21.5% schema failures, p95 31 s. Run: cd backend && python -m eval.compare_providers --layers gemini pipeline --n 1 and read the failure_reasons line. Fix the cause (429 cooldown, truncated JSON, timeouts) in providers.py; keep production timeout short (service.py primary_timeout=6, fall back to local, then bank).
- Local layer = Qwen2.5-1.5B (models/zaman-npc-1p5b-q8_0.gguf). Re-run the 0.5B with the same judge for a fair table, then update MODEL_CARD.md, README.md, tools/build_proposal.py section 6, EVAL_REPORT.md with matching numbers.

## D. Licences and credits
- Merge game/assets/3d/CREDITS.md into docs/CREDITS.md and docs/ASSETS.md (author, URL, licence). The CC-BY column (Oneironauticus) needs an in-game credit. Delete the unplaced Sketchfab models (assets 14/15) from the build; do not ship anything with an unclear licence.

## E. Demo link
- Deploy backend (render.yaml; key only in the Render dashboard), set WEB_BACKEND in ai_client.gd or use ?backend=https://... ; build web (Web2D preset exists in export_presets.cfg); test in a private window. Web build is ~61 MB: host on Netlify, not Drive.

## F. Quality pass (after A-E are green)
- 3D characters per docs/collab/character_handoff/CHARACTER_HANDOFF.md (20 visibly different people, skin range, silhouettes). Ahmed judges screenshots, front and back.
- Mode policy: 3D default only if Ahmed measures >=45 FPS on the RTX 3050 Ti and the web build is light; else 2D default (F10 toggles).
- Instinct open items: 5 Archivist lines without voice (Gemini TTS quota), narrator voice not Kore without Ahmed's ear.

## Needs Ahmed (cannot be automated)
FPS measurement, private-window web test, keys rotation, demo video for the AOU application (<=5 min, due with the Dec 10 application), proposal cover fields, submission.
