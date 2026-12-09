# Final checklist: phase 1 submission (updated V13.5, 2026-12-05)

Deadline: **10 Dec 2026** (confirm the exact hour on the official page). We submit **Wed 9 Dec**; 10 Dec is the reserve.
Feature freeze: **Mon 7 Dec 18:00 Cairo** (fixes only after it). Required: working demo link, proposal PDF (5 pages incl. cover), 3-minute video, college letter.
Evidence map (criterion/award -> file -> number): `docs/AWARDS_AND_PITCH.md` §1. Video shot list: `docs/PITCH_OUTLINE.md`.

## Ready (evidence in the repo)
- [x] Proposal text matches the latest numbers (`docs/EVAL_FINAL.md`, `docs/QUALITY_GATE.md`), names the Guard Inspector, has the awards paragraph with evidence and 4 screenshots re-captured in V13.5 (docs/screens/v13/proposal); rebuilt: `docs/submission/AIH26_T1_BUC_VapeCoders.pdf` (5 pages incl. cover).
- [x] Every case (3 main, 6 side) ends with a history note and a source line on the end card (`game/scripts/ui/end_card.gd`, GUT test in `game/tests/test_playthrough.gd`).
- [x] Guard Inspector + staged slip for the video (`docs/GUARD_INSPECTOR.md`).
- [x] Offline fallback: bank 443 lines, 100% guard pass (`docs/EVAL_FINAL.md` §2); settings toggle (Esc).
- [x] Quick quality gate PASS (V13.5: GUT 321, pytest 131 + 41, leak 1.3%, licence and secrets scans clean; docs/QUALITY_GATE.md).
- [x] README, MODEL_CARD, CREDITS and ASSETS refreshed; asset-license audit run and its repo-fixable gaps closed (V13.5). It still FAILS on the items only the human can settle (below).
- [x] Disclosure of tools, models, assets: proposal §9, `docs/CREDITS.md`, `docs/ASSETS.md`.

## Still missing (who, how)
**Engineering (autopilot tasks, before the freeze)**
- [ ] V13.6 final sweep: full quality gate, then **rebuild web and Windows exports** (`python tools/build_web.py`); the V10.3/V13.4 builds and sizes below predate V12.2, V12.7, V12.8 and the V13.5 export-filter change.
- [x] **Web export** (V13.4): `python tools/build_web.py`; 2D demo 63.3 MB (32.5 MB gzip), 3D under `3d/` 291.3 MB (223.1 MB gzip); headless Chromium screenshots in docs/screens/v13/web.
- [x] **Browser QA** (V10.3): offline web playthrough of the first era, no P0/P1 (`docs/QA_REPORT.md`). All 3 eras are covered headless, not in a browser.
- [x] **Full quality gate** PASS (V10.3, `docs/QUALITY_GATE.md`: GUT 306, min 1% low 114.8 FPS on RTX 3050 Ti); tag `v2-submission`. Builds: `dist/web2d` (upload this), `dist/web`, `dist/windows/ZamanDetective.exe`.

**Human (cannot be done by the autopilot)**
- [ ] V24 (9 Dec): the game is 3D only. Upload the web zip rebuilt from 7dea8f9 or later (era loading warm-up + title banner; `dist/itch/zaman_3d_web_fix.zip` predates it) (replaces `zaman_3d_final.zip`) and `dist/itch/zaman_detective_windows.zip` (Windows) to https://a7medelswedy.itch.io/zaman-detective; Embed options: viewport 1280x720 + fullscreen button. Older lines about `dist/web2d` are history.
- [ ] (superseded) Deploy the `dist/web2d` folder on a host that gzips (see docs/ENGINEERING.md); open the link in a private Chrome window: loads < 15 s, Arabic letters joined, first NPC reply < 6 s. Set the backend with `WEB_BACKEND` before building, or `?backend=https://...`.
- [ ] Deploy the backend (Render, `GEMINI_API_KEY` as a secret) or accept offline-only for the web demo; set `WEB_BACKEND` / `?backend=`.
- [ ] Network cut mid-game on web and on the Windows build: the game continues offline.
- [ ] Record the 3-minute video following `docs/PITCH_OUTLINE.md` (Pharaonic case start to end, Guard Inspector F2 + "اختبار زلّة", offline toggle, numbers slide, end card with source). Upload Unlisted to YouTube.
- [x] (9 Dec) Proposal cover: team name, university, supervisor, members, demo / video / GitHub links in `tools/build_proposal.py`, then `python tools/build_proposal.py`; check it is still 5 pages and < 10 MB (now ~2.7 MB, 5 pages). Rename to `AIH26_T1_<University>_<Team>.pdf`.
- [ ] Look at the 4 proposal screenshots in the PDF (NEEDS_REVIEW).
- [ ] College / dean letter with the member names.
- [ ] Licences still open (`NEEDS_HUMAN.md`): voice/{intro,npc,tutorial} clips, 7 voice_*.wav clips, the painted animal textures (now excluded from exports), FLUX.2 klein / Leonardo Phoenix terms, the LICENSE file; the local git history still holds the removed Giza model; the public GitHub repo is a clean snapshot without it.
- [x] (9 Dec, commit 4b1746f, public repo, history = 2 commits, secret scan 0 hits) Push the branch so GitHub Actions CI (`.github/workflows/ci.yml`) runs once; put the repo link on the cover.
- [ ] Optional for phase 1, needed for the final: fill `docs/HUMAN_EVAL.md` (2 raters, 30 replies), then `python tools/qa/human_eval.py score`.
- [ ] Play `dist/windows/ZamanDetective.exe` by hand once with the network off.
- [ ] Open the demo link in a private window once more just before submitting.
- [ ] Submit the form (team leader) on Wed 9 Dec.

## Final round (28-29 Dec), for later
GitHub repo, 10-page report, slides, 5-minute video, AI model documentation with evaluation metrics (`docs/MODEL_CARD.md`, `docs/EVAL_FINAL.md`), retrain the local model on dataset_v2 (EVAL_FINAL gallery G3).
