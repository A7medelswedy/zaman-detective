# QA report (T3.1, 29 Nov 2026)

Method: `tools/qa/playthrough.py` (Python Playwright + headless Chromium, software GL) serves `dist/web`
locally, with **no backend running** (offline-mode case), drives keyboard input and writes screenshots to
`docs/screens/` plus `docs/screens/qa_result.json`.

## Covered
- Page loads, canvas appears (~0.4 s local), Arabic text renders connected (Cairo).
- WASD movement, nearest-interactable prompt, E inspect, E talk (dialogue panel + portrait), N notebook.
- ESC opens the Settings panel with the offline toggle (backend off = "الحالة: أوفلاين").
- Console errors: only `ERR_CONNECTION_REFUSED` / `Failed to fetch` for the AI backend, which is the
  expected trigger for the automatic offline fallback. No script errors.

## Bugs found and fixed
- P1: emoji glyphs (phone, close, notebook title, end card) rendered as tofu boxes because Cairo has no emoji. Replaced with Arabic text.
- P2: Settings panel was pinned top-left (anchors set in `_init` had no effect); now centred with a min size.
- Note: an earlier "ESC/E do nothing" result came from a stale `dist/web` export, not a code bug.

## Not covered (remaining)
- Confront, accuse and end-card screens, the pharaonic era, hub travel: not scripted (needs the case solution path; positions are timing-based under software GL).
- Typing a question and reading the offline reply was not screenshotted.
- Real-backend online path not tested (needs keys).

## V10.3 freeze build (2026-12-05)
- dist/web, backend down, headless Chromium + software GL (tools/qa/playthrough.py): title, intro, first era, settings, dialogue panel, notebook, court. No script errors; console has only the expected refused/failed fetches. Load 0.5 s from a local server (not a network figure); 13 FPS is software GL.
- dist/web2d (tools/qa/web_test.py): engine up in 1.9 s, 0 console errors, 0 backend calls.
- All three eras: headless play bot (game/tests/test_autoplay.gd) and era smoke, not a browser run. Windows exe: headless start only, 0 script errors.
- Full gate PASS (docs/QUALITY_GATE.md). No P0/P1. P2: stacked bottom hint bars overlap an NPC label in the 2D view.
