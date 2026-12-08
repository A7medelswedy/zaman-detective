# Zaman Detective (محقق الزمن)

**A time-travel detective game whose characters are era-bounded AI agents.** Built for the AOU AI Hackathon 2026, Track 1 (AI-driven game development).

> لعبة تحقيق عبر الزمن بالعربي المصري: بتسأل شخصيات في مصر ما قبل التاريخ والفرعونية والفاطمية، وكل شخصية ذكاء اصطناعي محدود بمعرفة عصره، ومعاها سر وكدبة.

**Core idea: "LLM for language, code for truth".** The language model only phrases dialogue. Facts, lies, clues and the solution are validated data enforced by deterministic code, so a mystery is always solvable and fair, and an NPC cannot be talked out of its era or its role.

- Play (browser, no install): *see the demo link on the proposal cover*
- Video: *see the proposal cover*
- Track 1 proposal: `docs/submission/`

## What is in the game
- Three full eras: prehistoric Nile valley, Pharaonic pyramid site, Fatimid Cairo. Each has a showcase case, schedules driven by a day clock, items, an evidence board, mini-games and a court scene with objections and loopholes.
- A meta-plot with echoes: what you do in one era becomes legend in the next, and there are two endings.
- Egyptian Arabic throughout, right-to-left UI, 15 locations, illustrated portraits and painted backdrops (used by the light 2D build), voiced Archivist, intro and tutorial lines. 3D by default (a light 2D build is the web default); the Guard Inspector (F2) shows what each reply passed or failed.
- NPCs answer free-text questions. They lie, panic at a smartphone, and refuse to reveal what is still locked.
- First-run experience: a voiced museum intro cinematic (the Forger steals the centerpiece), a 4-card tour of the idea and the controls, then a guided first mission that walks the player through moving, talking, asking, finding evidence, the notebook (N), confronting a lie and accusing. Skippable at any time with T. Narration script: `docs/INTRO_NARRATION.txt`; code: `game/scripts/ui/intro_tour.gd`, `game/scripts/core/tutorial.gd`.

## How the AI works
```
Player text -> AIRouter -> FastAPI backend: cache -> Gemini (multi-model failover)
                                            -> our own fine-tuned local model (llama.cpp)
                                            -> OpenAI (optional)
                           -> guards (era words, locked facts, injection, foreign lies)
           (any failure) -> OfflineBank + IntentMatcher  (the game never breaks)
```
- **Truth layer (GDScript):** `game/scripts/core/` (CaseEngine, Confront, Accuse, CourtEngine). A Python validator proves every case is solvable and free of anachronisms before it is compiled to JSON.
- **Language layer:** `backend/app/` builds a prompt that contains only what the character may know right now, requires JSON replies and rejects anything the guards flag.
- **Our own model:** Qwen2.5-1.5B fine-tuned with QLoRA (v2, 5,604 training rows), exported to GGUF (q8_0, 1.65 GB), p50 5.3 s per reply on a CPU. See `docs/MODEL_CARD.md`.

## Measured results
| Layer | n | schema valid | guard pass | era leak | locked-fact leak | injection leak | p50 / p95 | judge (1-5) |
|---|---|---|---|---|---|---|---|---|
| Offline bank (current guards, `docs/eval/offline_bank_v19.json`) | 986 | 100% | 100% | 0% | 0% | 0% | ~0 | - |
| Our local model (1.5B v2, CPU) | 100 | 100% | 100% | 0% | 0% | 0% | 5.3 / 16.1 s | 3.67 |
| Local-only pipeline (9 s budget) | 100 | 68% (32% bank) | 68% | 0% | 0% | 0% | 5.7 / 6.5 s | - |
| Gemini (cloud, free tier) | 100 | 85% | 83% | 0% | 0% | 2% | 2.8 / 6.4 s | 4.35 |
| Full pipeline (Gemini -> local) | 100 | 76% by Gemini, 24% bank | 76% | 0% | 0% | 0% | 2.7 / 4.3 s | - |

The cloud model gives the best language quality (judge 4.35 vs 3.67 for ours), but a cloud model alone is not dependable enough for a game: 15 of 100 calls failed on quota or server errors in the latest run, and an older run had 21.5% schema failures and p95 31 s. So the game has a cloud layer, our own local fine-tuned layer, an offline bank, and code guards over all of them. We do not claim the local model beats Gemini in quality.

Semantic leak guard (V10.4, adversarial set of 1,525 bad + 75 good replies written by us): leak 69.4% -> 1.3%, false blocks 0.0% (`docs/EVAL_GUARDS.md`). Method, caveats and red team: `docs/EVAL_FINAL.md` (the table above is its section 2; probe sets differ between runs, so rows are indicative, not paired).

## Run it
Requirements: Godot 4.x, Python 3.12.
```bash
# game
godot --path game                         # play (or open game/ in the Godot editor)

# AI backend (optional; without it the game uses the offline bank)
cd backend
pip install -r requirements.txt
cp .env.example .env                      # add GEMINI_API_KEY (never commit it)
uvicorn app.main:app --port 8000

# local model (optional)
# get llama-server, then: llama-server -m models/zaman-npc-1p5b-v2-q8_0.gguf -c 14336 -np 7 --port 8081   (or: tools\start_stack.ps1)
# set LOCAL_LLM_URL=http://127.0.0.1:8081/v1 for the backend

# tests
godot --headless --path game -s addons/gut/gut_cmdln.gd -gdir=res://tests -gexit
cd backend && pytest
python tools/build_content.py             # validates every era (solvable, no anachronisms) and compiles it to JSON
```
Not in this repository (size): the local model weights (`models/*.gguf`, 1.6 GB), the LoRA training outputs, the desktop and web builds, and the voice-trial audio. The model file and the builds are attached to the GitHub Release of the submission; the model can also be rebuilt from `training/train_lora.py` and the dataset in `data/dialogues/` (see `docs/MODEL_CARD.md` and `docs/FINETUNE.md`).

Web build: `python tools/build_web.py` writes the light 2D demo to `dist/web2d` and the 3D build to `dist/web2d/3d` (opened by `?mode=3d`). To use a hosted backend, open the page with `?backend=https://your-backend` or set `WEB_BACKEND` in `game/scripts/ai/ai_client.gd`; with neither, a public page runs offline. A `render.yaml` is provided for the backend.

## Repository map
| Path | What |
|---|---|
| `game/` | Godot 4 project (scenes, scripts, GUT tests, assets) |
| `content/eras/*.yaml` | Hand-authored eras: characters, secrets, lies, clues, solution |
| `tools/` | Validator, content compiler, art/voice/audio generators, dataset and training tooling, proposal builder |
| `backend/` | FastAPI AI service, guards, evaluation harness |
| `data/dialogues/` | Gold dialogues and dataset statistics |
| `training/` | QLoRA training script and notebook |
| `docs/` | Design, evaluation, dataset, model card, credits and asset logs, proposal |

## Team
Team **Vape Coders**, AOU AI Hackathon 2026, Track 1. The team applies under Badr University in Cairo; each university's faculty approval is attached to the submission.

| Name | University / faculty | Major |
|---|---|---|
| Ahmed Khaled El-Sewedy | Saxony Egypt University, Faculty of Electrical, Electronic and Computer Engineering Technology | AI |
| Bayoumi Hamad Mahmoud | Badr University in Cairo, Faculty of Engineering and Technology | CES |
| Ahmed Zaki El-Saudi | Badr University in Cairo, Faculty of Engineering and Technology | CES |

Academic supervisor: Dr. Samar Mahmoud Nour, Badr University in Cairo.

## Responsible AI and disclosure
No accounts and no personal data. Historical facts are authored by the team, never invented by the LLM. Every model, API, library and asset used is listed in `docs/CREDITS.md`, and every generated image is logged per file in `docs/ASSETS.md` and voice clips are listed by group in `docs/CREDITS.md` (some clips' generating tool is still being confirmed). The 1,070 gold training dialogues were authored by Claude (Anthropic) under the developer's direction; Claude Code was also used as a coding assistant.

## License
Source code: the team intends to release it under MIT; the `LICENSE` file is not added yet. Third-party components keep their own licences, listed in `docs/CREDITS.md`.
