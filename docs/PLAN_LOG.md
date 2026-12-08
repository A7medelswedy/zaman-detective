# PLAN_LOG — decisions

## 29 Nov 2026 — T0.0
- Python venv is 3.12.10; the target in CLAUDE.md is 3.11. Compatible with FastAPI/Pydantic v2, so keep it. Avoid 3.12-only syntax.
- Godot is 4.7.2; CLAUDE.md says "latest stable 4.x", so no conflict. Check the Godot 4.7 API through Context7 when unsure.
- A web export takes >2 min on this machine (first import + wasm template copy). Run exports in the background or with a long timeout (up to 600000 ms).
- Godot prints "Safe save failed ... paranoid antivirus" (file_access_windows.cpp) on OneDrive paths. It is harmless: the export still exits 0 with all files. Ignore it.

## 29 Nov 2026 — T0.1
- GUT 9.6.1 is vendored in game/addons/gut (MIT).
- Cairo is a variable font from Google Fonts (OFL), set as default_font in assets/theme/main_theme.tres.
- backend/pytest.ini uses `pythonpath = .` so tests import `app`.
- Viewport 640x360, stretch canvas_items + integer scale, nearest default texture filter, 2D pixel snap.
- The venv is Python 3.12 while the target is 3.11: avoid 3.12-only syntax.

- 2026-11-29 09:45 HUMAN NOTE: Running the game (`godot --path game`) fails to start with parse errors — fix them as part of T2.2 and verify by launching the main scene headless (`godot --headless --path game --quit-after 120`) with zero SCRIPT ERROR lines:
  1) res://scripts/world/portal_hub.gd:48 — `GPUParticles2D.EMISSION_SHAPE_POINT` does not exist (emission shapes belong to ParticleProcessMaterial: use `ParticleProcessMaterial.EMISSION_SHAPE_POINT` on the process material, or CPUParticles2D).
  2) res://scripts/core/main.gd:50 — "Cannot infer the type of scene_path": use an explicit type (`var scene_path: String = ...`) instead of `:=`.
  These files were written earlier by a weaker model and never tested: review portal_hub.gd, main.gd, timeline.gd, inner_voice.gd, settings.gd for similar errors. Add a GUT/headless smoke test that loads every scene in res://scenes so this can't regress.
- 2026-11-30 V8.4 re-run 24: no title key art (image router blocked, V8.0; human generates images); only key art + human screenshot check remain. Not ticked.
- 2026-11-30 V8.4 re-run 42: unchanged; only title key art (image router blocked, V8.0) + human screenshot check remain. Not ticked.
- 2026-11-30 V8.4 re-run 51: unchanged; only title key art (image router blocked, V8.0) + human screenshot check remain. Not ticked.
- 2026-11-30 V8.4 re-run 52: unchanged; only title key art (image router blocked, V8.0) + human screenshot check remain. Not ticked.
