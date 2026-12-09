# Deliverables (AOU AI Hackathon 2026, Track 1, team Vape Coders)

Status on 9 Dec 2026. Phase 1 is submitted on Wed 9 Dec (deadline 10 Dec). "Owner" = who has to act.

## Phase 1 (submission)
| Deliverable | Where | Status | Owner |
|---|---|---|---|
| Proposal PDF, 5 pages, official template headings | `docs/submission/AIH26_T1_BUC_VapeCoders.pdf` (`tools/build_proposal.py`) | Rebuilt 9 Dec with clickable demo, code and video (Google Drive folder) links | Done |
| Demo link (web, 3D game) | https://a7medelswedy.itch.io/zaman-detective ; upload `dist/itch/zaman_3d_web_fix.zip` (web fixes 9 Dec: audio, fit, light graphics) and set the embed to 1280x720 | Built and browser-tested 9 Dec | Team leader (upload) |
| AI service for the web demo | `deploy/vercel/` (Vercel Hobby, free) or `deploy/hf_space/`; variables in `docs/AI_SERVICE.md` | Ready and tested locally; waiting for the Vercel login | Team leader (login + key) |
| Video, up to 5 minutes | Upload to https://drive.google.com/drive/folders/1nH-xIW9z55OMgEQ8pxhrcex9Dj-AaIVo?usp=sharing (the link in the proposal, README and slides). Script: `docs/AWARDS_AND_PITCH.md` §2; shots: `video/shotlist.yaml`; cut: `tools/video/edit.ps1`; cards: `video/cards/` | Tooling done; recording to do | Team (recording) |
| Code repository | https://github.com/A7medelswedy/zaman-detective (public, clean snapshot, no weights or keys) | 9 Dec update pushed (4b1746f on top of c3089a9), secret scan clean | — |
| College / approval letter | Kept outside the repo (contains personal details) | Done (owner holds it) | Team leader |
| Windows desktop build (offline) | `dist/itch/zaman_detective_windows.zip` (exe + README), separate download on the itch page | Built 9 Dec from f7e975e | Team leader (upload) |

## Evidence the judges can check
| Claim | File |
|---|---|
| Criteria and awards mapped to evidence | `docs/AWARDS_AND_PITCH.md` §1, README "Why we fit each award" |
| Own model: data, method, numbers | `docs/MODEL_CARD.md`, `docs/DATASET.md` |
| AI evaluation (real models, guards, red team) | `docs/EVAL_FINAL.md` |
| Tests pass | `docs/QUALITY_GATE.md` (`tools/check_all.ps1`) |
| Every asset, tool and model disclosed | `docs/CREDITS.md`, `docs/ASSETS.md`, proposal §9 |
| Roadmap to the final | `docs/ROADMAP_FINALS.md` |

## Final round (28-29 Dec)
GitHub repository, 10-page report, slides, 5-minute video, AI model documentation with evaluation metrics: plan and dates in `docs/ROADMAP_FINALS.md`.
