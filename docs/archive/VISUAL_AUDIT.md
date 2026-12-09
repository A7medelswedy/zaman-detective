# Visual audit: baseline (V12.1, 3 Dec 2026)

Judged like a commercial art director. Shots: `docs/screens/v12/baseline/*.png` (31 views, 1280x720, 3D desktop).
Re-capture: `powershell -File tools\capture_views.ps1 -Out docs\screens\v12\<name>` (about 20 minutes for all, `-Only a,b` for some, `-List` for names).

**Limits of these shots:** frame 150 of a fresh game, always 06:00 dawn, tutorial banner on, no clues or statements yet
(so the confront and notebook screens are empty states). Not covered: web export, 2D fallback, motion and animation,
other times of day, court after evidence is presented, FPS.

**Verdict:** the UI text is legible and Arabic shapes correctly. The 3D world reads as a prototype: primitive geometry,
one character body, one lighting setup for three eras, and a HUD that covers about 40% of the frame.

## Per screenshot

| Shot | What looks cheap or weak |
|---|---|
| title | Good painted backdrop. But pyramid, mosque and lanterns are mixed in one view; buttons are five heavy gold pills covering the art and the portal; blue dot ring looks like debug particles; no subtitle or hook. |
| intro_clock_room | Flat vector clock and gear icons on near-black; no character for the narrator; tiny floating buttons. Weakest "first 30 seconds" screen. |
| hub | Same clock drawn behind the text, so lines cross the list and story; three plain list rows; no era art; narrator is "أمين الأرشيف" here but "الأرشيفي" in the intro. |
| finale | Wall of text over the clock; clock hands cross the sentences; no villain, no staging. |
| prehistoric_1_arrival | Hero view blocked by a tall wooden rack and two boulders. Huts are smooth cones, lollipop trees, "fire" is a yellow triangle in a ring of beige cones. Muddy ground. |
| prehistoric_2_cave | The "cave" is three tent shapes with orange dots, not a cave. Large empty plain. |
| prehistoric_3_riverbank | Reeds are bare yellow spikes in rows; the river is barely in frame; the log is a smooth prism. |
| prehistoric_4_wide | Village is cones scattered on noise texture; no paths, no focal point; cattle are dark lumps. |
| prehistoric_5_closeup | Camera clips into the rack: it fills most of the screen. Real camera bug. |
| prehistoric_6_dialogue | Portrait is the best character art but its hair is solid blobs; panel runs off the right edge; ornament overlaps the speaker's name; empty box left at top-left. |
| pharaonic_1_arrival | Logs, balls and boxes as props; houses are blocks; no pyramid in the hero view of a pyramid-workers camp. Warm light is the one strength. |
| pharaonic_2_temple_corner | Best set (painted columns), but columns stand on a bare slab with no walls or roof; the same bird decal repeats; glowing yellow discs look like debug markers. |
| pharaonic_3_nile_dock | Water is a flat blue plane with a straight edge; dock planks float; crates are unlit blocks. |
| pharaonic_4_wide | Almost empty sand; a camp of three huts. No sense of scale or a work site. |
| pharaonic_5_closeup | Player's lower body is a plain cone with a hand-like shape stuck on it; log props are 8-sided prisms; a distant nameplate renders huge across the minimap. |
| pharaonic_6_dialogue | Mannequin face and plastic collar; same panel overflow and name overlap. |
| fatimid_1_arrival | Busiest view, but stalls are boxes; no walls or streets, so a city market stands in open desert; a roof slab fills the lower right. |
| fatimid_2_qadi_court | A memory popup covers the whole view on arrival; behind it a facade with no building depth. |
| fatimid_3_river_dock | Huge flat plank deck; tiled "pavement" repeats to the horizon next to dunes; flat water. |
| fatimid_4_wide | Obvious tiling grid; no alleys or houses; looks like a furniture showroom. |
| fatimid_5_closeup | Donkey intersects the player; a rolled cylinder lies on the ground; giant nameplate over the minimap; player cone robe again. |
| fatimid_6_dialogue | Umm Hamdan is a face inside a solid blue hood shape; no cloth folds. |
| ui_notebook | Left page is completely blank; right page repeats the same facts twice; "[ ]" checkboxes look like plain text. |
| ui_cases | Clear, but small dense text, truncated summaries, HUD bleeding through, and a lock emoji (may not render on web). |
| ui_confront | Two empty dropdowns and a line of text. The core mechanic looks like a form. |
| ui_accuse | Same form look; blanks as underscores; the climax has no portraits. |
| ui_court | Unstyled black box of text and dropdowns, cut off at the bottom of the screen. Worst UI screen and it should be the climax. |
| ui_settings | Default Godot sliders; content scrolls; checkbox rows misaligned. |
| ui_map | Floating text boxes and thin lines on a dim overlay; not a map. |
| ui_endcard | Plain text scroll; no art, no fragment, history note cut mid-section. |
| ui_verdict | Starts with a bracketed system-style sentence; teacher-report button competes with "continue". |

## Across all views

- **Characters:** the player and NPCs share one body and face; the player's robe is a cone.
- **Lighting:** all three eras have nearly the same pink-orange sky and low sun. No distinct grade, little depth haze.
- **HUD:** top bar, case card, empty compass strip, minimap, tutorial bar and prompt bar are always on. The compass strip shows only tick marks. Three round buttons use the same unreadable icon.
- **World labels:** nameplates are tiny at a distance and enormous up close.

## Top 15 fixes, ranked by effect on a judge's first two minutes

| # | Fix | Task |
|---|---|---|
| 1 | Stop the camera clipping into props and clear the prehistoric hero view (move the rack, add camera collision or fade). | V12.4 |
| 2 | Replace the shared mannequin and cone robe: distinct bodies, faces, real garments; player first. | V12.5 |
| 3 | Prehistoric hero view: real huts, fire with flame and smoke, vegetation, ground variation. | V12.4 |
| 4 | Shrink the HUD: smaller top bar, remove or fill the compass strip, hide tutorial and prompt bars under panels, readable icons. | V12.6 |
| 5 | Intro, hub and finale: art behind the text (not a clock through the words), readable text plates, one narrator name. | V12.6 / V12.8 |
| 6 | Dialogue panel: fit inside the screen, fix name/ornament overlap, remove the empty box, larger framed portrait. | V12.6 |
| 7 | Per-era sky, sun angle, fog and colour grade; flame and smoke particles. | V12.3 |
| 8 | Replace glowing discs and yellow triangles with subtle markers and a real fire. | V12.3 / V12.4 |
| 9 | Court screen: fit on screen, portraits of judge and accused, evidence cards, objection moment. | V12.6 |
| 10 | Nameplates: constant readable screen size with distance limits, never over the minimap. | V12.6 |
| 11 | Fatimid: enclose the market with house fronts, mashrabiya, arches and alleys; break the floor tiling. | V12.4 |
| 12 | Pharaonic hero view: pyramid ramp in the skyline, mudbrick camp, work props instead of prisms and balls. | V12.4 |
| 13 | Water: moving shader, soft shoreline, reeds with leaves. | V12.3 |
| 14 | Notebook, confront and accuse: useful empty states, clue and suspect cards instead of dropdowns. | V12.6 |
| 15 | End card and verdict: fragment art, shorter first page, no bracketed system text. | V12.6 / V12.8 |

## Now, after V12.3 (lighting and atmosphere)

Shots: `docs/screens/v12/after/`. Fixes 7, 8 (fire and markers) and 13 (water shader only) are addressed: three distinct grades, flame and smoke, subtler markers, a river with foam.
Still weak: geometry (cones, reed spikes, prism log, boxy stalls), shared character body, HUD size, camera clipping, flat reeds (V12.4 to V12.6).
Light shafts are faint, lantern light pools barely show on uneven ground. Web export and FPS were not checked.

## Characters after V12.5 (3 Dec 2026)
Shots: docs/screens/v12/after/characters (before: docs/screens/v12/baseline). Level reached: stylised-realistic, not AAA.
Good: 21 different bodies, faces, ages, skin tones and costumes; heights from child to very tall; the cast reads apart by silhouette; the dialogue bust holds up.
Still weak: ragged or interpenetrating edges where shirts, coats and mantles meet (judge, player, muhtasib); thin slivers in some long skirts; dark beards make the mouth look open; turbans read as stacked rings; headcloths and caps look like swim caps; fabrics have no folds beyond the cut; MakeHuman hair is flat cards; hands do not close around props.
Not checked by eye: walking in long robes, head look-at, the lie-broken flinch, the web export, FPS. Two characters are slightly over the 40k triangle budget (about 43k, see cast_report.json).
Cost: the cast folder is 59 MB on disk with about a dozen materials per character (V12.2 should merge them and check web load time).

## Prehistoric environment after V12.4 (3 Dec 2026)
Shots: `docs/screens/v12/after/env` (before: `docs/screens/v12/before/env`).
Better: thatch and hide huts, modelled hearth, rock cave with a real mouth and hand stencils, acacias, papyrus, grass cover, dugout, fish rack, standing stones, horizon outcrops; the arrival view is open.
Still weak: acacia crowns and grass are flat cards up close; the cave mouth edge is jagged; the older kit pieces (hide stretching frame, pot rack) look boxy and modern; the ground is still soft up close; the river itself is barely in the riverbank view (camera faces inland); nameplates grow huge (V12.6).
Not checked: motion, FPS on the target GPU, web export, F10 view by eye.

## Pharaonic environment after V12.4 (3 Dec 2026)

Fixed: pyramid under construction in the hero view, mudbrick lane, work props in place of log prisms and balls, walled temple court with pylons, rebuilt pier and papyrus-lined bank (captures: docs/screens/v12/after/env_ph).
Still weak: strong orange grade flattens colour; distant nameplates render too large or too small (V12.6); HUD covers the top of the skyline (V12.6); ramp zone and tent zone have no dedicated capture view.

## HUD after V14.3 (3 Dec 2026)
Shots: `docs/screens/v12/after/banners` (before: `docs/screens/v12/before/banners`). Fixed: banners time out and no longer overlap (docs/BANNERS.md), compass sits under the top bar and shows its letter, minimap and compass raised off the skyline, name tags keep one screen size and hide under the HUD, inner voice is visible and wrapped.
Still weak: the compass shows one cardinal letter at a time; the case card is still large; the end card still scrolls. Web export and larger text sizes not checked by eye.
