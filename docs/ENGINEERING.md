# Engineering rules (V17.1)

How Zaman Detective is built, checked and released. Short on purpose; the design is in GDD.md and
ARCHITECTURE.md, the ownership protocol in docs/collab/COLLAB.md.

## Run everything in 3 commands

```powershell
powershell -File tools\start_stack.ps1                     # 1. play: local model + backend + game window
powershell -File tools\check_all.ps1 -Quick                # 2. quality gate before ticking any task (~1-2 min)
python tools/build_web.py                                            # 3. web build in dist/web2d (3D under 3d/); Windows: export "Windows Desktop"
```

`check_all.ps1` prints one PASS/FAIL/SKIP line per step and a final `VERDICT`, and writes
`docs/QUALITY_GATE.md`. Exit code 0 = green.

| Step | -Quick | Full | What fails it |
|---|---|---|---|
| content+validator (`tools/build_content.py`) | yes | yes | any era YAML that fails the validator |
| pytest (backend + tools/tests) | yes | yes | any failing test |
| guard_adversarial (`--gate`) | yes | yes | full guard leaks more than 2% of 1525 bad lines or blocks more than 2% of 75 good lines |
| GUT headless | yes | yes | a failing test or any SCRIPT ERROR / Parse Error |
| era smoke (`tools/qa/smoke_eras.py`) | no | yes | a SCRIPT ERROR in the main scene or any era, 3D or 2D |
| gdlint on GDScript changed since `main` | no | yes (report only) | never fails; style findings go to the log, the code predates the linter |
| licence (`tools/qa/licence_check.py`) | yes | yes | a file under game/assets with no row in docs/ASSETS.md, docs/CREDITS.md or game/assets/3d/CREDITS.md |
| secrets (`tools/qa/secrets_scan.py`) | yes | yes | an API key or private key shape in any tracked file, or a tracked `.env` |
| perf budget (`tools/qa/perf_probe.ps1`) | no | yes (opens a window) | average or 1% low under 45 FPS in any era (V14.1 budget, default level, 1280x720) |

**Cost rule (2026-12-05):** every task runs `-Quick` before it is ticked. The full gate (with the windowed
perf probe) runs only in V10.3 and V13.6 or before a release. `-SkipPerf` runs the full gate without the
window (for autopilot runs).

CI (`.github/workflows/ci.yml`) runs the GPU-free parts on every push and PR: content + "compiled
game/data is in sync", pytest, guard gate, secrets, licence, and GUT headless on Linux Godot 4.7.2.

## Branches and tags

- `main`: only what was submitted or is ready to submit. Never committed to by an autopilot run.
- `v2` and `merge/instinct-*`: working branches. Autopilot tasks commit here, one commit per finished
  sub-step, message `V<id>: <summary>`.
- A merge into `main` happens by the human, after a full gate PASS and the release checklist below.
- Tags: `v2-stable-*` = a known-good point before a risky change (take one before any merge or bulk
  asset change); `v2-submission` = the submitted build (V10.3); `final-*` = the final-round build.
- Never force-push a shared branch. Never rewrite history that another agent may have pulled.

## Definition of done per kind of task

Every kind: `check_all.ps1 -Quick` is green, the task is ticked in docs/TASKS_V2.md, 2-3 lines in
docs/STATUS_V2.md, committed. Plus:

| Kind | Also required |
|---|---|
| Content (era YAML, bank, voices) | validator passes; `tools/lint_dialogue.py` and `tools/scan_arabic.py` clean; no modern words in ancient eras (HANDOFF_NOTES.md) |
| Gameplay / GDScript | a GUT test for the new rule; era smoke green (full gate or `python tools/qa/smoke_eras.py`); offline mode still plays |
| AI / backend | pytest for the new path; the fallback chain (Gemini -> local -> bank) still answers; eval numbers only from a reproducible command |
| Visual / UI / audio | a 1280x720 screenshot in docs/screens/; a NEEDS_REVIEW.md line with the exact command; perf budget not broken (full gate before release) |
| Assets | a row in docs/ASSETS.md and docs/CREDITS.md (name, author, URL, licence, use); licence check green; CC-BY credit in the in-game credits |
| Docs / proposal | every number points to a file in the repo that reproduces it; proposal stays at most 5 pages after the cover |

## Who owns what

| Area | Owner |
|---|---|
| `game/scenes`, `game/scripts/world`, `game/scripts/ui`, `game/assets` | Instinct (visual, 3D, UI, audio). Others: bug fixes only, logged in docs/collab/LOG.md |
| `game/scripts/core`, `game/scripts/ai`, `game/tests` | Claude |
| `backend/`, `backend/eval/`, `tools/validator.py`, `tools/build_content.py`, `data/`, `training/` | Claude |
| `content/eras/*.yaml`, `content/offline/*.yaml`, `content/voices.yaml` | Claude (narrative-writer reviews) |
| `tools/check_all.ps1`, `tools/qa/`, `.github/workflows/` | Claude |
| `tools/build_proposal.py`, README, MODEL_CARD, eval docs | Claude |
| `docs/ASSETS.md`, `docs/CREDITS.md` | shared, append-only |
| `docs/TASKS_V2.md` | Claude (Instinct adds tasks under `## Instinct` only) |
| `backend/.env`, API keys, Render/Netlify dashboards, submission form | the human only |

## Release checklist

**Web export (demo link)**
- [ ] `check_all.ps1` full gate PASS (or `-SkipPerf` + the last perf numbers in docs/PERF.md no older than the last visual change)
- [ ] `python tools/build_web.py` (light 2D demo in `dist/web2d`, 3D in `dist/web2d/3d`; `--no-3d` skips 3D; no thread support, no COOP/COEP needed)
- [ ] `python tools/qa/web_test.py wait:6 shot:title` (needs `pip install playwright` + `python -m playwright install chromium`): no console errors
- [ ] backend URL set (`WEB_BACKEND` or `?backend=`); lightweight mode is the web default
- [ ] upload dist/web2d (delete `3d/` if the host refuses its size) to a host that gzips; open the link in a private Chrome window: title in under 15 s, first NPC reply in under 6 s
- [ ] cut the network mid-dialogue: the game continues on the offline bank
- [ ] sizes of dist/web2d and dist/web noted in docs/STATUS_V2.md

**Desktop export (Windows)**
- [ ] `godot --headless --path game --export-release "Windows Desktop" ../dist/windows/ZamanDetective.exe`
- [ ] run with Wi-Fi off: a full case plays to the end card on the bank / local model
- [ ] FPS on the RTX 3050 Ti at least 45 average and 1% low (perf probe)

**Backend deploy (Render, render.yaml)**
- [ ] pytest green; `python -m eval.guard_adversarial --gate` PASS
- [ ] keys set in the Render dashboard only (`GEMINI_API_KEY(S)`, fallbacks); nothing in the repo (secrets scan PASS)
- [ ] `/health` returns 200 on the public URL; CORS allows the web origin
- [ ] one live turn from the web build shows "Gemini" in the Guard Inspector (F2)

**Then:** tag (`v2-submission` or `final-*`), update docs/submission/FINAL_CHECKLIST.md, commit.
