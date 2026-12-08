# V14.6 hero views: baseline vs now (3 Dec 2026)

Montages: `docs/screens/v12/montage/<view>.jpg`. Rebuild: capture into `montage/now` with
`tools\capture_views.ps1`, then `python tools/qa/montage.py`.
Scores are 1-10, one AI reviewer's judgement from the stills (1280x720). **Not a human verdict.**
The bar is 7 in every view. No view is claimed to pass.

| view | geometry | textures | lighting | composition | characters | coherence | overall | clearly better than baseline? |
|---|---|---|---|---|---|---|---|---|
| prehistoric arrival | 7 | 6 | 5 (washed out, hazy) | 6 (UI covers the camp) | 4 (tiny, low contrast) | 7 | 6 | yes |
| pharaonic arrival | 7 | 6 | 5 (one orange wash) | 7 | 4 | 7 | 6 | yes |
| fatimid arrival | 7 | 6 | 4 (muddy, dark) | 6 | 3 (dark, hard to see) | 7 | 5.5 | yes |
| prehistoric dialogue | 7 | 5 | 5 | 5 | 4 (stiff, small bust; baseline bust is larger) | 6 | 5 | background yes, bust no |
| pharaonic dialogue | 7 | 5 | 5 | 5 | 4 (doll face, hair strips) | 6 | 5 | background yes, bust no |
| fatimid dialogue | 7 | 4 | 4 | 5 | 3 (flat veil, dark eye holes) | 6 | 4.5 | background yes, bust no |

## Second pass (light + bust), same day
The table above is the first pass. The `.jpg` montages still show that pass: `montage.py` needed an
approval in the headless run, so these scores compare `montage/now/*.png` with `../baseline/*.png`.

| view | lighting | characters | overall | note |
|---|---|---|---|---|
| prehistoric arrival | 7 | 4 | 6.5 | haze mostly gone |
| pharaonic arrival | 6 (still warm) | 4 | 6 | slightly less orange |
| fatimid arrival | 6.5 | 4 | 6 | brighter, buildings read |
| prehistoric dialogue | 6 | 5 | 5.5 | bigger bust; hair is a flat cap |
| pharaonic dialogue | 6.5 | 5 | 6 | eyes readable; hair strips |
| fatimid dialogue | 6.5 | 4 | 5.5 | eyes readable; veil is flat, covers the chin |

## Lowest first (next work)
1. Veils and hair are flat strips (umm_hamdan, neferet, oba): Blender work.
2. Beards (hasan, tariq, ramo) are black slabs that cover the mouth; ragged cloth edges (khenti, meryt, gaba).
3. Characters too small at the arrival camera; arrival popups cover them in the capture.
4. Pharaonic ground and sand still one orange tone (textures, not only light).

## Third pass
Montages rebuilt (they now match the current game for the six hero views). Camera 9.0 -> 7.2 m: arrival
characters 4 -> 5. Beards dark brown with strands (shape still ragged). Pharaonic ground only slightly
less orange. No view is claimed to reach 7 overall.

## V15.2 pass (4 Dec 2026): real CC0 MakeHuman clothing, hair and beards
Cast rebuilt from MakeHuman system + community CC0 packs (suits02 robes/hoods, hair01 wigs, bodyparts05
beards); all 21 characters 28-40k tris (`cast_report.json`). Montages rebuilt with `capture_views.ps1` +
`tools/qa/montage.py`. Same caveat: one AI reviewer's judgement from stills, not a human verdict.

| view | characters | overall | note |
|---|---|---|---|
| prehistoric arrival | 5 | 6.5 | framing unchanged |
| pharaonic arrival | 5 | 6 | ground still warm/orange |
| fatimid arrival | 5.5 | 6.5 | robes read as cloth |
| prehistoric dialogue | 5.5 | 6 | strand beard on oba; afro hair still a cap |
| pharaonic dialogue | 6.5 | 6.5 | real wig with bangs (fringe edge a bit jagged) |
| fatimid dialogue | 6.5 | 6.5 | real 3D hood replaces the flat veil; face looks young for a widow |

Still no view at 7. Remaining: oba afro hair cap, jagged wig fringe (alpha cut), umm_hamdan face age,
pharaonic orange ground.

## V13.1 pass 1 (5 Dec 2026; montages docs/screens/v13/montage/pass1, before = docs/screens/v13/before)
Fixes: fatimid fountain plain white -> worn limestone PBR; pharaonic ambient cooler (lapis fill); dialogue name/role
next to the portrait (was at the far left); title hides the disabled "كمّل" box for a first-time player.
| view | before | after | evidence |
|---|---|---|---|
| title | 6.5 | 7 | four equal buttons, no greyed box |
| fatimid arrival | 6 | 6.5 | fountain now reads as stone, no white blob at the focal point |
| fatimid dialogue | 6 | 6.5 | name sits beside the portrait |
| pharaonic arrival | 6 | 6 | light change barely visible: the sand TEXTURE itself is orange |
| others | = | = | unchanged |

## V13.1 pass 2 (5 Dec 2026; montages docs/screens/v13/montage/pass2)
Fixes: pharaonic ground vertex tints neutral/cool with grey gravel and pale limestone (the warm tint sat on an
already warm texture); fatimid fog 0.0028 -> 0.0018, ambient 1.1 -> 0.9, contrast 1.14 -> 1.22; camera FOV 58 -> 50.
Measured: pharaonic sand saturation (HSV S, foreground crop) 143 -> 122 / 255, RGB (180,120,78) -> (182,130,94);
fatimid scene-band luma std 37.4 -> 43.1.
| view | before | after | evidence |
|---|---|---|---|
| pharaonic arrival | 6 | 6.5 | sand reads as pale desert, still warm but no longer one orange sheet |
| fatimid arrival | 6 | 6.5 | deeper shadows under stalls, stone fountain, less haze |
| prehistoric arrival | 6.5 | 6.5 | characters slightly larger (FOV), same scene |
| dialogues | = | = | unchanged by pass 2 |
Still no view at 7. Not attempted this run (Blender work): oba afro hair cap, jagged wig fringe, umm_hamdan face age,
cloth folds/hair cards. UI: two stacked bottom hint bars and the arrival card cover a lot of the first frame.
