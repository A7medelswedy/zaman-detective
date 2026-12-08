---
name: add-era
description: Add a new historical era to Zaman Detective (YAML content, map, sprites, validation). Use when asked to create or extend an era.
---
# Add an era

1. Copy `content/eras/pharaonic.yaml` to `content/eras/<era_id>.yaml`. Keep the structure exactly the same.
2. Fill `meta` (id, Arabic name, year label, order, palette of 4 colors that feel like the era).
3. Write `belief_frame`, `register`, and `forbidden_concepts` (≥12 terms, including technologies and religions that came after this era).
4. Design the fallback case following GDD §5: 3 NPCs (culprit / protective liar / honest helper), 4–7 clues, ≤4 lies, and a 4-option motive list. At least one clue must be gated by `lie_broken:` so the case has 2+ steps.
5. Add `echo_hooks` that react to ≥1 tag from earlier eras, and list in the GDD §6 table which tags this era emits.
6. Write `history_note` (2–3 verified sentences) and a 3-question `quiz`. Verify the facts (delegate to the `narrative-writer` subagent).
7. Run `python tools/validator.py content/eras/<era_id>.yaml` and iterate until it passes, then `python tools/build_content.py`.
8. Map: create `game/scenes/eras/<era_id>.tscn` by inheriting `game/scenes/era_base.tscn` (isometric TileMapLayers: ground / props / overhang, y-sorted). Use placeholder CC0 isometric tiles if the art is not ready. Place interactables and NPC spawn markers at their `area` names (Marker2D nodes named after the area).
9. Sprites/portraits: use licensed or generated assets only, and log each one in `docs/CREDITS.md`.
10. Add the era to `game/data/manifest.json` (via build_content) so it shows in the portal hub, play it once, and run the `game-qa` agent on it.

No engine code changes should be needed. If one is needed, the engine is not data-driven enough: fix the engine generically, not with era-specific `if`s.
