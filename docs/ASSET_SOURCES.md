# Asset sources and design tools (decided 2026-12-04)

Rule 8 of CLAUDE.md still holds: only original work or properly licensed assets (CC0, CC-BY, OFL, MIT, or a licence that clearly allows shipping in a commercial game). Anything whose licence is unclear does not enter the game.

## Approved sources for models, textures and sounds
| Source | What we take | Licence check before use |
|---|---|---|
| Fab (fab.com) | Free models, textures, materials | Only assets under the Fab Standard License (commercial use and shipping inside a game are allowed, re-selling the asset on its own is not). Skip anything marked Unreal-only or that depends on Unreal Engine code. |
| Sketchfab (sketchfab.com) | Models with a download button | Only CC0 and CC-BY. Never CC-BY-NC, CC-BY-ND or "Standard" store licences. Credit the author, title and link. |
| Poly Haven, ambientCG, Kenney, Quaternius, OpenGameArt (CC0 and CC-BY only), Freesound (CC0 and CC-BY only), already allowed earlier | as before | as before |

Not used for the game: STL and 3D-print sites (Printables, Thingiverse, Cults3D, MakerWorld, Yeggi, STLFinder, PrintPal, GrabCAD) because most models carry non-commercial or marketplace terms and are not built for real-time rendering. TextureLabs stays out until its terms page is read and the licence is recorded here. Instagram accounts are inspiration only, nothing is copied.

## How an outside asset enters the project (the autopilot cannot log in to these sites)
1. The human downloads the asset in a browser and puts it in `assets_incoming/<short-name>/` together with a text file `SOURCE.txt` containing: source URL, author, licence name, licence URL, date downloaded.
2. The autopilot (or Claude Code) checks the licence against the table above. If it passes: convert and optimise (glTF/GLB, polygon budget, texture size), move it under `game/assets/`, add a row to `docs/CREDITS.md` and `docs/ASSETS.md`, and tick the item. If it fails or `SOURCE.txt` is missing: leave it in `assets_incoming/`, write the reason in `NEEDS_HUMAN.md`, and do not use it.
3. Never download from these sites from a script. Never put a file in the game without a CREDITS row.

## Design tools worth using (from the Awesome-Design-Tools list; only the part of the list that was readable was reviewed)
- Colour palettes: Coolors, Color Hunt, Paletton, Adobe Color, Leonardo (palettes built from target contrast ratios), plus colordesigner.io, Huemint, mycolor.space for era palettes. Keep one palette per era in `docs/archive/DESIGN_V2.md`.
- Accessibility: Colorable and Contrast Checker for text and background pairs (aim for WCAG AA on every HUD and dialogue text), Color Oracle to test the clues and UI colours under colour blindness.
- Fonts: Google Fonts (open licence, OFL). Check Arabic coverage and features with Wakamai Fondue before choosing a font, and record the font licence in CREDITS.
- Flows and sketches: Excalidraw for quick UI flow sketches.
- Not needed: web-only gradient and animation libraries (CSS gradient tools, GSAP, Lottie, Storybook and similar). Use Godot's own tools instead.
- Small helpers: ezgif.com for trimming a GIF or short clip for the pitch page and the video.

## Second half of the Awesome-Design-Tools list (icons, illustrations, mockups, image, vector, 3D)
Checked 2026-12-04. The list marks these as free or open source; the exact licence of each icon pack still has to be read on its own page before use and written in CREDITS.

Use:
- Icons for the HUD, inventory and clue board: Feather Icons, Ionicons, Material Design Icons, Font Awesome (free set), Fontello (to build one icon font from the chosen icons). Pick one set per screen family so the style stays consistent, and record the licence and version.
- Making and editing our own art: Inkscape (vector HUD and icon art, stamps, seals), GIMP and Krita (textures, paintovers, portraits), Photopea (quick browser edits), Blender (already used).
- Pitch material only: Screely and Screenzy to frame screenshots for the deck, the video and the web page.

Skip for this game:
- Illustration packs (unDraw, Open Doodles, Humaaans, Ouch, Absurd Design, Mega Doodles): flat web style that clashes with the 3D era art.
- Stock photo sites (Unsplash, Pexels, Pixabay, Picjumbo, Freestocks, Gratisography): photos do not fit the game. If one is ever needed, record its licence first.
- CAD and 3D-print tools (FreeCAD, OpenSCAD, Tinkercad, MatterControl), pixel-art editors (Piskel, Aseprite, Draw!), gradient and CSS tools, mockup PSD packs, prototyping suites (Alva, Pencil, Uizard, Wireflow, Wireframe.cc, Origami, InVision, Keynote).
- Remove.bg: uploads our images to a third party, not needed.
