# Handoff notes merged from Instinct's CLAUDE.md (V11.1)

Source: `docs/collab/instinct_copy/CLAUDE.md`. Our `CLAUDE.md` wins on any conflict (deadlines, scoring and
freeze dates in Instinct's file are out of date). Open items: `HANDOFF_STATE.md`.

## Standing constraints from Ahmed (stated in chat, 1 to 3 Dec)
- Ahmed writes Egyptian Arabic and is blunt. Do the work, no detours.
- No modern words in anything a character says or the player reads in an ancient era. The phone mechanic and the
  hub finale are modern by design. Real history needs a named source; thin evidence is labelled "reconstruction".
- Voices: change only the voices and lines Ahmed explicitly flags, plus clips that genuinely need fixing (leaked
  style instructions, modern words, wrong era). The 16 old NPC greetings stay exactly as they are.
- The museum intro narration is the original male narrator voice Ahmed chose (intro_01..08, text in
  `docs/INTRO_NARRATION.txt` and `game/scripts/ui/intro_tour.gd`). Do not rewrite or re-voice it.
- The Gemini TTS voice "Kore" is not his pick for narrator-type lines: flag new narrator audio for his ear.
- Check every generated clip with a transcript (TTS can speak its own style prompt), then Ahmed confirms by ear.
- Fixes land in the game itself, never only in a recording or screenshot.
- Ask before any paid action. Never put keys or tokens in files or messages.
- 3D is the default only if it reaches 45 FPS on the RTX 3050 Ti (see NEEDS_HUMAN.md); keep the 2D fallback.
- No more video or screen-recording work (cancelled 2 Dec).

## Run and debug
- One era: `ZAMAN_NO_TOUR=1 ZAMAN_DEBUG_ERA=prehistoric godot --path game res://scenes/eras/prehistoric.tscn`
- All eras headless, 3D and 2D: `python tools/qa/smoke_eras.py`
- Flags: `ZAMAN_2D`, `ZAMAN_NO_TOUR`, `ZAMAN_DEBUG_ERA`, `ZAMAN_DEBUG_OPEN`, `ZAMAN_DEBUG_PANEL`,
  `ZAMAN_DEBUG_TRAVEL`, `ZAMAN_DEBUG_TOD`, `ZAMAN_DEBUG_QUIT`, `ZAMAN_DEMO`.
