---
name: zaman-ui-designer
description: UI and UX quality bar for Zaman Detective (RTL Arabic HUD, dialogue, notebook, court, menus, settings, banners, text and layout). Use for any change to game/scripts/ui, themes, fonts, panels, banners or text layout.
---
# Zaman UI designer

The UI must feel like a game, not an app. Audience: an Egyptian Arabic reader on a laptop (1280x720 and 1920x1080) or in a browser. A new player knows who they are, where they are and what to do next within 30 seconds.

## Rules
- Hierarchy: one focus per screen. At most 3 text sizes per screen. Body text at least 18 px at 1280x720, captions at least 14 px, titles 28-32 px. Contrast at least 4.5:1 for body text (sample the pixels of the capture to check). Text over a busy scene always sits on an opaque or properly blurred panel, never bare.
- Spacing: 8 px grid, equal margins, aligned edges. No per-node style overrides: everything comes from the one Theme resource and the era skin.
- Type: Cairo for body, the display font from V8.4 for titles. RTL correct: text direction and language "ar", connected letters, Latin words and numbers wrapped so they do not reorder the sentence, one digit style across the game.
- States: every button has normal, hover, pressed, disabled and keyboard-focus looks, plus a sound. Full keyboard path through each screen.
- Motion: 120-200 ms ease-out for panels, no layout jumps, any key skips the typewriter.
- Banners and hints follow docs/BANNERS.md: each has an owner, a timeout and a dismiss rule; a new banner replaces the old one; no two text blocks may overlap.
- HUD stays minimal: objective line, clock, clue count, hint lamp. It hides during dialogue and court.
- Dialogue: large portrait or bust, name plate with role, mood, suggested-question chips, a calm thinking state, a visible Guard Inspector toggle.
- Court is the climax: banner, shake, gavel, clear reason for win or loss.

## Anti-patterns (fix on sight)
Default Godot grey theme, tiny or low-contrast text, text bleeding through semi-transparent panels, labels colliding with inputs, ornament borders on everything, muddy gradients, icons that do not match their meaning, UI covering the characters, scroll walls of text.

## Verify (all of it, with evidence)
1. Capture at 1280x720 and 1920x1080 and at the largest text-size setting; open the PNGs with Read and look.
2. Add or extend a GUT test that fails on overlapping Control rectangles of visible text blocks.
3. Run the `ui-ux-reviewer` subagent before and after; fix its P0 and P1 items.
4. Record before and after paths in NEEDS_REVIEW.md. At most 2 passes per run, then log what remains.
