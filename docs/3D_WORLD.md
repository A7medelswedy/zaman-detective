# 3D world layer (v2 slice: all three eras)

Only the presentation is 3D. Cases, dialogue, validator, truth gate and AI core are the same code as the 2D game.
"LLM for language, code for truth" is unchanged: the 3D world only calls the same `_interact` handler.

## Run
- Default with a display: 3D. `ZAMAN_2D=1` forces the 2D game (screening version look). Headless runs (tests, CI) use 2D.
- Controls: WASD move, Q/R or [ ] rotate camera, right-mouse drag, wheel zoom, E interact, B case board.
- QA hooks (dev only): `ZAMAN_DEBUG_ERA`, `ZAMAN_DEBUG_CASE`, `ZAMAN_DEBUG_LOC`, `ZAMAN_DEBUG_POS="x,z[,yaw]"`, `ZAMAN_DEBUG_SLOT`.

## Files (game/scripts/world3d/)
| File | Role |
|---|---|
| realm3d.gd (`Realm3D`) | Terrain from `map_pos`, sky, sun per time slot, player, NPC placement by schedule, clue markers, interaction signals |
| actor3d.gd (`Actor3D`) | Rigged character: height-banded body shader, clothes, face, headgear on the Head bone, animation retargeting |
| looks.gd (`Looks3D`) | Dress data per NPC id (all three eras) |
| builder3d.gd (`Builder3D`) | Low-poly primitive helpers |
| pharaonic_set.gd (`PharaonicSet`) | Pyramids, tent, camp and huts, ramp, temple, dock |
| fatimid_set.gd (`FatimidSet`) | Spice market stalls, qadi court with divan, waqf house with mashrabiya, mosque and minaret, river dock with felucca |
| prehistoric_set.gd (`PrehistoricSet`) | Fire pit with hide shelters, cave mouth, fish rack, riverbank reeds and canoe, standing-stone ridge |
| ui/bust3d.gd (`Bust3D`) | Live 3D portrait in the dialogue panel |

A new era adds `<era>_set.gd` plus its entries in `looks.gd`. No other code changes.

## Lessons
- The 2D scene owns a canvas-background `WorldEnvironment` and a vignette. The 3D world frees them, otherwise the sky never renders.
- The mannequin head is at y 1.60 to 1.83 and faces +Z. Face and headgear are attached to the Head bone.

## Assets and licenses
Quaternius Universal Animation Library mannequins and 43 clips, CC0. See `game/assets/3d/CREDITS.md`.
Face kit (nose, ears, brow, lips) is authored in Blender 4.2 headless: `tools/blender/face_kit.py` -> `assets/3d/props/face_kit.glb` (ours, no third-party license). Everything else is built in code.

## Where AI is used here
Nowhere new. 3D is presentation. The AI table is in `docs/archive/V2_CASES.md`.
