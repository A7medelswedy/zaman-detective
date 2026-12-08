# Art direction V2 (characters)

Problem: current portraits mix photo-like and cartoon faces, have white boxes, and do not match the painted backdrops.

## Rules (all 3 eras)
- One hand: hand-painted gouache and ink, soft light from the upper left, thin dark edge, visible brush grain. Same as the backdrops.
- Transparent PNG, no box. One frame (512x512 bust, head centre fixed) so scale is the same for every character.
- Two faces per character: calm and afraid. Same face, only eyes, brows and mouth change.
- Era palette: prehistoric ochre, charcoal, firelight. Pharaonic gold, lapis, turquoise. Fatimid emerald, gold, dusk.
- No text, no real people, no religious figures, no photographic realism.

## Routes tried (Dec 1 test)
| Route | Result |
|---|---|
| Free generator (Pollinations) | Ignores transparent background, adds a watermark, realistic faces. Rejected. |
| Gemini image models on Ahmed's key | HTTP 429 quota on all 4 image models. No cost. Needs billing enabled on his Google project. |
| Procedural bust (tools/art/paint_character.py) | Consistent, transparent, free, but flat clip-art next to the painted backdrops. Not enough alone. |

## Recommended plan
1. Faces: Gemini image model with the era backdrop as a style reference and a flat green background, then a chroma key to transparent (script to follow). About 40 characters x 2 faces. Ask Ahmed for a spending cap first.
2. Procedural art stays for: portrait frames per era, vignette, name plates, hotspot icons, props.
3. Polish pass (free): same texture and rim light over every generated face (the `finish()` function in paint_character.py), cut-out edge cleanup, colour match to the era palette.
4. Show the portrait inside an era-styled frame in dialogue, so the cut-out is not placed on a painted scene at full size.

## Character prompt template
"Character: <name>, <role>, <age, build>, <clothes>, <prop>. Painted bust in exactly the same style, palette and lighting as the attached location painting. One character, three-quarter bust, centred. Background: flat pure green #00FF00, no shadow, no text."
Face variants: add "calm expression" or "afraid, wide eyes, raised brows".

---
## Direction change (Dec 1, 9:25 PM): realistic-stylised, PBR everywhere
Ahmed asked to move the 3D look away from the flat cartoon style toward realistic-stylised. This section overrides the earlier palette-first, flat-colour rules wherever they conflict.

Rules
1. Materials: PBR (colour, normal, roughness) from CC0 sets (ambientCG, Poly Haven). No flat-colour primitives for anything the player sees up close. Terrain per era: Ground097 sand (Pharaonic), Rock064 stone paving (Fatimid), Ground080 dry earth (Prehistoric).
2. Props: scanned or modelled meshes (Poly Haven CC0). Hero buildings are modelled in Blender with bevels and real silhouettes, then textured with PBR sets.
3. People: Quaternius Universal Base Characters (CC0): realistic proportions, real faces, eyes, brows, hair and beard meshes. Clothing is a garment layer skinned to the same skeleton (always fits, follows every animation), later replaced with Blender-modelled garments where time allows. Slimmed from the superhero build in code.
4. Light: filmic tonemap, one shadowed sun, soft ambient, distance fog with aerial perspective, glow, SSAO where the renderer supports it. Colour grade: slightly desaturated, warm highlights.
5. Budget for a 4 GB RTX 3050 Ti: 1K textures, GL Compatibility renderer, shadow distance 90 m, no per-pixel GI. A quality toggle drops fog, glow and shadow detail. Targets 30+ FPS at 1080p, to be confirmed on the real laptop.
6. Every asset is logged with source and license in game/assets/3d/CREDITS.md.
