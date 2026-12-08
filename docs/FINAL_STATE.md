# Final state (V13.6 sweep, 5 Dec 2026, branch `merge/instinct-20261203-0238`)

## What works
- Three eras (prehistoric, Pharaonic, Fatimid), hub and finale; 3 main and 6 side cases; confront, court, accuse, end card. Played through by the headless bot (docs/PLAYTEST_AUTO.md).
- AI chain: cloud model -> guards -> offline bank, plus a local fine-tuned model; Guard Inspector on F2.
- Spoken replies: recorded clip -> backend `/tts` -> device voice -> text (docs/VOICE_LIVE.md).
- Exports rebuilt after the sweep: web (2D default, `?mode=3d`) and Windows. The exported 3D web build reaches the 3D world.

## Numbers
| What | Value | Source |
|---|---|---|
| GUT | 337 passed, 0 failed | docs/QUALITY_GATE.md |
| pytest | 141 backend + 41 tools | docs/QUALITY_GATE.md |
| Secret leak, own adversarial set | 1.3%, false block 0.0% | `python -m eval.guard_adversarial --gate` (in backend/) |
| Era smoke | 7 scenes, exit 0 | full gate, 5 Dec 18:56 |
| FPS (RTX 3050 Ti) | min average 167.1, min 1% low 105.4 (budget 45) | full gate, 5 Dec 18:56 |
| Asset licence rows | 1304 files, 0 without a row (provenance gaps below) | tools/check_all.ps1 |
| Web 2D | 64.7 MB on disk, 33.6 MB gzip | tools/build_web.py |
| Web 3D | 272.4 MB on disk, 175.1 MB gzip | tools/build_web.py |
| Windows exe | 343 MB | dist/windows |
| Model quality | see docs/EVAL_FINAL.md | not re-run in this sweep |

The full gate ran while the review fixes were being made; the quick gate was then rerun on the fixed code (PASS). FPS was not re-measured after the fixes (they change no rendering).

## Fixed in this sweep (reviewer P0/P1)
- Exported builds fell back to 2D (the 3D check looked for a `.gd` file that exports do not contain).
- A late NPC reply could appear in another character's dialogue.
- Court: success banner on wrong moves, English error text, vague loss reason, gendered verdict, mid-word cuts, no next step.
- Enter on an empty line skips the typewriter.
- Disclosure: run-time voices, faster-whisper, NumPy/soundfile, optional LLM fallbacks; unrecorded speech clips are now marked UNCONFIRMED; side-case history text is labelled as background, not as a source.

## Known gaps
- Finale: the Forger's text is cut behind the choice buttons and has no backing panel (open P1, needs a visual pass).
- Side cases have no real citation. Era citations and the Niko Partners statistic are not independently verified.
- Provenance of the merged speech clips and 7 `voice_*.wav` files, two image-model licence terms, LICENSE file, proposal cover placeholders: NEEDS_HUMAN.md.
- Backend not verified on a public host; web CORS for `/tts` untested there; no public demo URL checked.
- Nobody has listened to the new voice clips or timed the first two minutes with a real player.
- Network cut mid-game was not re-tested by hand on the new exports (covered by GUT and earlier QA).
- Court at 150% text size not captured.

## Run it (3 commands)
```
godot --path game
cd backend && python -m uvicorn app.main:app --port 8000
powershell -File tools\check_all.ps1 -Quick
```
Exports: `python tools/build_web.py` and `godot --headless --path game --export-release "Windows Desktop" ../dist/windows/ZamanDetective.exe`.
