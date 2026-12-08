---
name: zaman-game-feel
description: Gameplay quality for Zaman Detective (clarity, pacing, fairness of cases, first two minutes, game feel, writing, hints, playtests). Use for any task about gameplay, onboarding, cases, hints, objectives, dialogue writing or playtesting.
---
# Zaman game feel

Pillars: curiosity -> clue -> aha; the clock adds pressure; NPCs bounded by code feel alive but fair; the court is the climax. A judge plays 3-10 minutes, so these must land fast.

## First two minutes (measure them)
By 0:30 the player moves and sees an objective. By 1:30 they finish a first conversation and hold a first clue. By 2:00 they feel a first aha or a first caught lie. Record the timestamps from tools/qa/playthrough.py runs; anything slower is a bug.

## Clarity and fairness
- The player always has a next step: objective line, world marker, and a hint after a 60-90 s pause chosen by code (docs/NPC_BRAIN.md). No dead ends or soft locks: validator plus the playthrough must pass; every key clue has two ways to be found.
- Each case: at least one clever clue combination, two fair red herrings, a reveal that recontextualises an earlier line. A lie breaks only when a valid clue is shown, never by luck.
- Pacing for a 60-90 minute game: arrival and inner voice, explore, first contradiction, mid-twist, confront, court, end card. No new systems after the freeze unless they remove confusion.

## Feel
- Every action answers within 150 ms with sound plus a visual (clue popup, objection flash, gavel, trust change). Silence and dead frames are bugs. Transitions between places are never a black screen without a reason.
- Writing: Egyptian Arabic, short lines (at most two lines per bubble), each NPC sounds different (docs/VOICES.md), era-bounded (no modern words), jokes only where they fit the era.
- Make the AI visible: NPCs remember what you asked and showed, trust and fear show in behaviour, and the Guard Inspector moment is easy to trigger for the video.

## Playtest protocol
Run tools/qa/playthrough.py (windowed runs only when the task says so). Log time to first clue, stuck moments (more than 60 s without progress), errors, silence, overlaps. Fix P0 and P1 first, write results to docs/PLAYTEST_AUTO.md with exact steps. Two passes at most per run, then list what remains.
