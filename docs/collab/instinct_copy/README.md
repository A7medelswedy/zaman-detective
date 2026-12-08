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
- Egyptian Arabic throughout, right-to-left UI, illustrated portraits for every character, painted backdrops for all 15 locations, voiced Archivist lines.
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
- **Our own model:** Qwen2.5-0.5B fine-tuned with QLoRA on 4,606 dialogue rows, exported to GGUF (q8_0, 525 MB), about 2 s per reply on a CPU. See `docs/MODEL_CARD.md`.

## Measured results
| Layer | n | schema valid | guard pass | era leak | locked-fact leak | injection leak | p50 / p95 |
|---|---|---|---|---|---|---|---|
| Offline bank | 451 | 100% | 99.8% | 0.2% | 0% | 0% | 0 ms |
| Our local model | 200 | 91.0% | 87.5% | 3.5% | 0% | 0% | 2.0 s / 4.6 s |
| Gemini | 100 | 75.0% | 73.0% | 0% | 0% | 2.0% | 2.9 s / 26 s |

Raw numbers and method: `docs/EVAL_LOCAL_VS_CLOUD.md`, `docs/EVAL_REPORT.md`. The Gemini and local rows come from separate runs of `backend/eval/compare_providers.py`, so they are indicative, not a paired comparison.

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
# get llama-server, then: llama-server -m models/zaman-npc-q8_0.gguf -c 2048 --port 8081
# set LOCAL_LLM_URL=http://127.0.0.1:8081/v1 for the backend

# tests
godot --headless --path game -s addons/gut/gut_cmdln.gd -gdir=res://tests -gexit
cd backend && pytest
python tools/build_content.py             # validates every era (solvable, no anachronisms) and compiles it to JSON
```
Web build: export with the Web preset in `game/export_presets.cfg` to `dist/web`. To use a hosted backend, open the page with `?backend=https://your-backend` or set `WEB_BACKEND` in `game/scripts/ai/ai_client.gd`. A `render.yaml` is provided for the backend.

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

## Responsible AI and disclosure
No accounts and no personal data. Historical facts are authored by the team, never invented by the LLM. Every model, API, library and asset used is listed in `docs/CREDITS.md`, and every generated image or voice clip is logged per file in `docs/ASSETS.md`. The 1,070 gold training dialogues were authored by Claude (Anthropic) under the developer's direction; Claude Code was also used as a coding assistant.

## License
Source code: MIT (see `LICENSE` once added by the team). Third-party components keep their own licences, listed in `docs/CREDITS.md`.
