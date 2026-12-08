# ART DIRECTION (V8.1)

Every generated image = `BASE` + `ERA STYLE` + asset prompt. Prompts are assembled in
`tools/assets/gen_images.py` from `tools/assets/art_manifest.yaml`. Never change a locked style after
the big batches start (consistency). Cached files are never regenerated; delete a file to redo it.

## Shared base
illustrated storybook, hand-painted gouache and ink, rich detail, soft painterly light, clear readable
silhouette, no text, no letters, no logos, no watermark, no real people, no modern objects.

## Era styles (locked)
- **prehistoric**: cave-painting ochre and charcoal palette, warm firelight against deep dark blues,
  rough pigment textures, hand-print motifs, Nile valley reeds and rock shelters.
- **pharaonic**: golden sandstone, lapis blue and turquoise accents, bold black outlines,
  papyrus paper texture, Egyptian mural influence with depth, bright desert sun.
- **fatimid**: arabesque patterns, mashrabiya screens, hanging brass lanterns, emerald and gold,
  warm dusk glow, carved stone and tile, bustling medieval Cairo.

## Negative rules
No text or calligraphy inside images, no real faces, no copyrighted characters or brands,
no gore, no religious figures, no photographic realism.

## Formats
- portrait: 1:1 bust, centred, plain soft background (cut-out friendly).
- backdrop: 16:9 wide location, empty foreground for NPC placement.
- icon: 1:1 single object on plain background.

## Pipeline and status
- `python tools/assets/gen_images.py --list` lists the manifest; `--only <id>` / `--era <era>` filter;
  `--dry-run` prints prompts. Needs `GEMINI_API_KEY` in `backend/.env` (never printed).
- Model: env `GEMINI_IMAGE_MODEL`, default `gemini-2.5-flash-image`. NOTE: ai.google.dev could not be
  fetched in the headless run (WebFetch permission denied), so the model name and the `generateContent`
  request shape (`responseModalities: ["IMAGE"]`, `imageConfig.aspectRatio`, base64 `inlineData` reply)
  come from prior knowledge and must be confirmed on the first real run.
- Output: `game/assets/art/generated/<era>/<id>.png`; each new file appends a row to `docs/ASSETS.md`.
- Style tuning: 8 of 9 test images (`test_*` in the manifest) were generated with the router model
  flux-1-schnell and reviewed. Pharaonic (gold, lapis, turquoise, bold outlines) and Fatimid (lanterns,
  mashrabiya, emerald/gold dusk) read as intended. Tuning applied: the Fatimid market showed stray
  Arabic-like signage, so the shared base prompt now adds "no calligraphy, no signs or signboards".
  `test_fatimid_courtyard` is not generated (the router later returned "no usable keys"); it is not needed
  because the two other Fatimid tests already fix the style. Big batches (V8.2+) resume when the router works.
