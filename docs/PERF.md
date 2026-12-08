# Performance (V14.1, 2026-12-03)

Reproduce: close other Godot windows, then
`powershell -File tools\qa\perf_probe.ps1 -Seconds 20 -Levels default,high,low -Out docs\perf\after.jsonl`
(raw data: `docs/perf/baseline.jsonl` before, `docs/perf/after.jsonl` after).

Setup: the real windowed game on the lead's laptop, **RTX 3050 Ti Laptop GPU** (reported by Godot),
GL Compatibility, vsync off, fresh profile, offline. 20 s measured per run after 4 s warm-up (the script's
default is 60 s). The scripted walk goes straight between all places and ignores walls (render load only).

`avg` = average FPS, `1%` = FPS of the 99th-percentile frame, `worst` = the single slowest frame.

## 1920x1080

| Era | Before, default (high): avg / 1% / worst / draws | After, default (balanced) | After, high (F10) | After, low |
|---|---|---|---|---|
| prehistoric | 166 / 103 / 35 / 633 | 195 / 122 / 36 / 393 | 173 / 108 / 35 / 576 | 241 / 137 / 60 / 205 |
| pharaonic | 184 / 105 / 26 / 652 | 205 / 118 / 27 / 396 | 179 / 103 / 26 / 563 | 251 / 149 / 28 / 209 |
| fatimid | 119 / 83 / 16 / 2894 | 155 / 105 / 13 / 1392 | 124 / 88 / 13 / 2492 | 207 / 132 / 14 / 600 |

## 1280x720

| Era | Before, default: avg / 1% / worst / draws | After, default | After, high | After, low |
|---|---|---|---|---|
| prehistoric | 180 / 111 / 28 / 633 | 188 / 112 / 4 / 429 | 183 / 109 / 36 / 575 | 252 / 152 / 61 / 205 |
| pharaonic | 182 / 104 / 6 / 653 | 203 / 119 / 5 / 403 | 190 / 112 / 23 / 562 | 251 / 150 / 28 / 210 |
| fatimid | 120 / 84 / 11 / 2894 | 153 / 107 / 2 / 1385 | 127 / 89 / 13 / 2497 | 211 / 137 / 14 / 601 |

Video memory stays between 148 and 315 MB in every run (the card has 4 GB). Frame time, vertices
(primitives), CPU and GPU milliseconds per run are in the jsonl files.

## Final code check (1920x1080, 15 s, default level, `docs/perf/final.jsonl`)

prehistoric 195 / 122 / 37, pharaonic 218 / 129 / 28, fatimid 162 / 115 / 14 (avg / 1% / worst).

## What this does and does not show

- **The "can hardly move" report was NOT reproduced.** Even before the changes the average and 1% low were
  far above 45 FPS on the RTX 3050 Ti.
- The "45 FPS minimum" target holds for average and 1% low, **not for the single worst frame**: there are
  isolated hitches (2 to 35 FPS) in most eras. Their cause was not isolated (shader compilation on a fresh
  profile is a guess).
- **The integrated GPU was not measured** (both the OpenGL and ANGLE drivers picked the NVIDIA card).
- The "after" tables were taken before the last small edits (minimap redraw at 15 Hz, two slow windows
  before the auto drop); the final check above includes them.
- Found while checking whether movement itself is blocked (`tools\qa\walkmap.ps1`): in pharaonic, NPC
  `neferet` and clue `o_lamps` cannot be walked to; in fatimid, clue `o_calligraphy_scroll` cannot.
  Not a frame-rate problem and **not fixed here** (V14.4, P0).
- The web build was not measured.

## What changed

- Levels: **balanced** is the new default (no SSAO or glow, 2 shadow splits to 45 m, 2048 shadow atlas,
  3D render scale 0.85); **high** (F10 only: SSAO, glow, 4 splits to 70 m, scale 1.0); **low** (no shadows,
  particles or shafts, scale 0.7). FSR is not available in the Compatibility renderer, so scaling is bilinear.
- Automatic pick: balanced is benchmarked in play; two slow 3 s windows in a row (< 50 FPS on first launch,
  < 40 later) drop to low. Saved in `user://quality.cfg`. F10 cycles high, balanced, low and is never overridden.
- Small meshes: under 1 m diagonal drawn to 35 m, under 2.5 m to 55 m; under 0.5 m cast no shadow.
- Compass and minimap redraw at 15 Hz instead of every physics tick.

Not done (not justified by these measurements): mesh decimation (V12.2), MultiMesh for Fatimid houses,
texture compression changes.
