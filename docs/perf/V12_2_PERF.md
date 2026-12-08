# V12.2 runtime numbers (before -> after the model and texture pass)

Windowed game, RTX 3050 Ti Laptop, 1280x720, default quality (L1), 60 s walk per era, offline backend.
Before = `docs/perf/gate.jsonl` (V14.1 gate run, same probe). After = `docs/perf/v122_after.jsonl`.
Reproduce: `powershell -File tools\qa\perf_probe.ps1 -Seconds 60 -Sizes 1280x720 -Out docs\perf\v122_after.jsonl`

| era | avg FPS | 1% low FPS | draw calls | primitives | video MB | texture MB (Godot monitor) |
|---|---|---|---|---|---|---|
| prehistoric | 199.1 -> 216.4 | 138.6 -> 143.6 | 418 -> 356 | 444,473 -> 396,482 | 151.6 -> 127.8 | see jsonl |
| pharaonic | 222.4 -> 222.2 | 154.1 -> 149.8 | 396 -> 379 | 461,607 -> 363,379 | 283.0 -> 147.0 | see jsonl |
| fatimid | 169.8 -> 184.6 | 114.8 -> 121.8 | 1246 -> 1040 | 496,594 -> 428,673 | 292.6 -> 147.7 | see jsonl |

Notes (honest):
- Video memory falls ~48% in pharaonic/fatimid because 3D textures are now VRAM-compressed (BPTC/S3TC) with mipmaps; texture resolution was not lowered.
- FPS was already far above 60 on this GPU, so the FPS gain is small and within run-to-run noise for pharaonic. The single `min_fps` frame (11-23) is a load/shader-compile spike, the same as before; 1% low is the useful number.
- Far-prop culling and MultiMesh were already in place before this task: `realm3d.gd` `_cull_small()` sets `visibility_range_end` 35 m for meshes under 1 m and 55 m under 2.5 m and turns off their shadows; `pre_props.gd` `scatter()` draws repeated props as one `MultiMeshInstance3D`. Every imported .glb already has `meshes/generate_lods=true` (Godot auto-LOD).
- Remaining: fatimid still issues ~1040 draw calls (many separate market props and the 100-material mosque); batching them (more MultiMesh, material atlas) is the next win if a weaker GPU needs it. 5 files are still over 15k triangles (boulder_01 26k, egyptian_temples 24k, temple_of_horus 15.5k, Carpet_Roll 15.2k, Date_Palm 15.1k): the decimate script stopped above the target for these (see `docs/decimate_report.json`); three are within 4% of the limit and they were not pushed further this run (a second pass needs before/after close-up captures of those exact props).
