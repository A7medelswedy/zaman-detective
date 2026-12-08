# Automated playtests

## V13.2 headless bot, 2026-12-05 (`game/tests/test_autoplay.gd`)
Run (about 2 minutes, no window, no backend; backs up and restores the save slots):

    godot --headless --path game -s addons/gut/gut_cmdln.gd -gtest=res://tests/test_autoplay.gd -gexit

The bot loads the real era scenes. Per case it walks the exits, interacts only with what the scene placed, asks
only the 3 suggested questions, breaks recorded lies with owned clues, argues each trial through the court
screen's controls, tries a wrong accusation, then the right one, and checks the end card.

| test | what it does | result |
|---|---|---|
| suggested questions only | 3 eras x 3 cases (main + 2 side), offline bank | 9/9 solved, every clue found, every lie broken |
| late player | clock pushed a full day on, deadline missed | 9/9, same |
| mute model | "online" model that never volunteers anything | 9/9, same (code hands out testimony) |
| dead backend | every call fails | 9/9, switches to offline by itself |
| 2D fallback + offline toggle | 3D dropped to 2D, then played; model must not be called | 9/9, 0 calls |
| painted 2D views | every location x 5 time points x every case (75 views per era) | nothing without a hotspot |
| 3D realm | every case x 5 time points: all people/objects placed and selectable with [E] from walkable ground | nothing missing |
| whole game | title, intro, 3 main cases, dialogue panel, phone, hint, hub, finale, hub, replay, save/load | passed |

Soft-locks, script errors, unreachable clues: **none found**. No P0 or P1, so no game code was changed.

### P2 findings (not fixed here)
- Some NPCs answer all 3 suggested buttons with a brush-off at the start of the main case (prehistoric `sosa`,
  `gaba`; pharaonic `meryt`; `bata` for two of them). A new player may read this as a dead end (V13.3).
- Closing the game in the middle of an era loses that era's clues: the save keeps solved cases, fragments and
  echoes, not clues in progress (F5 included).
- Replaying the era you just finished, in the same session, keeps its solved state (read in `era_scene._ready`).
- After solving the main case, "continue" goes to the hub; that era's side cases are reachable again only by
  replay after all 3 fragments (or before pressing continue).

### Limits
The bot calls the handlers that clicks and [E] call; it does not move the character with keys, click pixels, judge
layout or sound, type free text, or use a real model, the journey map, trade or mini-games. It does not lose a
trial on strikes. Walking in a real window is the V14.4 driver below; the browser build was checked in V13.4.

---

# Earlier: automated first-time-player playthrough (V14.4)

How to run: `powershell -File tools\start_stack.ps1 -NoGame`, then
`powershell -File tools\qa\playthrough_window.ps1 -Out docs\screens\playtest6 -Minutes 60`, then
`python tools\qa\playtest_summary.py docs\screens\playtest6`.
Real window, temporary profile, default settings, no debug variables, mouse and keys (`game/scripts/qa/playthrough_driver.gd`).
Screenshots and logs stay local (not in git); `docs/screens/playtest5_sheet.jpg` is a sample.

## Re-runs after the P1 fixes, 2026-12-03 (not a clean pass)
- Changes: the backend rests a failed primary for 60 s and keeps the whole chain within 9.5 s; the client waits 10 s;
  a loading card is drawn before an era is built.
- playtest6 (screens in playtest6_partial): prehistoric 14/14 clues and 4/4 lies, pharaonic 14/14 and 5/5; ended about
  8 minutes into Fatimid with exit code 0, no script error, cause not logged. Verdict of Fatimid, hub and finale not reached.
- playtest6 replies: 106; Gemini 31, local 44, offline 31 (29%, was 72%). Reply time median 6.8 s, p95 10.1 s:
  more AI answers, but slower than the 6 s target.
- Worst frame on era load is still 2.3 to 3.0 s; the card only covers it, and the card was not checked by eye.
- playtest7: stopped 3 minutes in by a window close request from outside the driver. Not relaunched.
- Seen again: stuck walking to `o_flint`; also 53 s without focus on `khenti` next to `o_seal` (P2, check by keyboard).

## Last full run: playtest5, 2026-12-03 (events.jsonl)
Title, intro, all three eras (14/14 clues each; lies broken 4/4, 5/5, 5/5), court verdict, end card, hub, finale
(ending `keeper`, 3 fragments). No soft-lock, no scene failed to load. 1 script error (fixed after the run).

| phase | driver seconds | FPS min / median | worst frame ms | shots with no audio |
|---|---|---|---|---|
| prehistoric | 877 | 103 / 144 | 3054 | 0 |
| pharaonic | 753 | 101 / 144 | 2592 | 0 |
| fatimid | 536 | 90 / 141.5 | 2964 | 0 |

NPC replies: 94. Answered by Gemini 26, by the offline bank 68, by the local model 0 (as seen by the client).
Reply time: median 6.1 s, p95 6.2 s, max 6.2 s.
Backend side of the same session (backend/logs/turns.jsonl, includes 3 manual probe turns at most):
gemini pass 26, gemini timeout 64, gemini HTTP error 4, local pass 34, local timeout 34.

## Findings, by pain
### P0
1. FIXED: `start_stack.ps1` passed `--env-file` but `python-dotenv` was not installed, so the backend did not start
   (and an older backend without the key never tried Gemini). Added to backend/requirements.txt.
2. FIXED: examining an object could rebuild the world and free it mid-call (SCRIPT ERROR `target_id` on a freed
   object, `era_scene.gd _interact`). Regression test added. Not yet re-run in the window.

### P1
3. FIXED: one slow or rejected reply switched the AI off until the next 30 s probe; the client now re-probes at once.
4. OPEN: 72% of replies were offline after a ~6 s wait. The client gives up at 6 s, the same as the backend's Gemini
   timeout, so the local model's answer (34 passed) arrives too late to be used. Belongs with V14.5 (skip a
   timed-out provider, key rotation, a time budget shared with the client).
5. OPEN: a 2.5 to 3 s frozen frame when each era loads, with no loading screen.

### P2
6. The driver got stuck once walking to `o_flint` (near 56, -16) and once could not focus `kabo` next to
   `o_guard_sticks`; both recovered. Needs a keyboard check.
7. After the deadline the clock still says "sunset" at 01:00 and 02:35.
8. The same offline fallback line repeats ("هذا كل ما أعرفه، أقسم." 4 times).
9. Fatimid: a flat pale-yellow rectangle in the market view. Pharaonic: a large sign fills the left of the camera.
10. Name tags over characters are hard to read against bright sky and sand.
11. The intro plus first-arrival story is long before the player can act (by eye, earlier run; not timed).

## Not covered
Web export, side cases, offline toggle, 2D fallback, wrong accusation, text scale 1.5, a human on a keyboard.
