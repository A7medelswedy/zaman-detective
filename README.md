# Zaman Detective (محقق الزمن)

**A time-travel detective game whose characters are era-bounded AI agents.** Built for the AOU AI Hackathon 2026, Track 1 (AI-driven game development).

> لعبة تحقيق عبر الزمن بالعربي المصري: بتسأل شخصيات في مصر ما قبل التاريخ والفرعونية والفاطمية، وكل شخصية ذكاء اصطناعي محدود بمعرفة عصره، ومعاها سر وكدبة.

**Core idea: "LLM for language, code for truth".** The language model only phrases dialogue. Facts, lies, clues and the solution are validated data enforced by deterministic code, so a mystery is always solvable and fair, and an NPC cannot be talked out of its era or its role.

- Play (browser, no install): https://a7medelswedy.itch.io/zaman-detective
- Video (Google Drive folder): https://drive.google.com/drive/folders/1nH-xIW9z55OMgEQ8pxhrcex9Dj-AaIVo?usp=sharing
- Track 1 proposal: `docs/submission/`

## What is in the game
- Three full eras with equal weight: the Stone Age (prehistoric Nile valley), Pharaonic pyramid site, Fatimid Cairo. Each has a showcase case, schedules driven by a day clock, items, an evidence board, mini-games and a court scene with objections and loopholes.
- A meta-plot with echoes: what you do in one era becomes legend in the next, and there are two endings.
- Egyptian Arabic throughout, right-to-left UI, 15 locations, 3D characters (the dialogue shows a live 3D close-up of the same model), voiced Archivist, intro and tutorial lines. The game is 3D on desktop and in the browser (slow machines drop to a lighter 3D look); the Guard Inspector (F2) shows what each reply passed or failed.
- NPCs answer free-text questions. They lie, panic at a smartphone, and refuse to reveal what is still locked.
- First-run experience: a voiced museum intro cinematic (the Forger steals the centerpiece), a 4-card tour of the idea and the controls, then a guided first mission that walks the player through moving, talking, asking, finding evidence, the notebook (N), confronting a lie and accusing. Skippable at any time with T. Narration script: `docs/INTRO_NARRATION.txt`; code: `game/scripts/ui/intro_tour.gd`, `game/scripts/core/tutorial.gd`.

## Why it matters as a game (impact)
- **Replayable by design:** the player types free questions, so no two interrogations are the same. Trust and fear meters, owned by code, change what each character is willing to say, and mercy or judgement in one era echoes into the next and into the ending.
- **Arab players play their own history in their own dialect:** Stone Age, Pharaonic and Fatimid Egypt with equal weight, all in Egyptian Arabic, with a voice for every character.
- **A real skill is how you win:** you solve a case only by checking a statement against a source, comparing witnesses and spotting what does not belong to its time. The end card names the verification skills the player actually used and gives a real history note with its source (9 of 9 cases).
- **Free and offline:** the desktop build runs with no internet and no cloud cost, on our own local model.

## Why we fit each award
| Award | What we built | Evidence |
|---|---|---|
| Best Arabic AI Solution | Our own Egyptian-Arabic NPC model (Qwen2.5-1.5B + QLoRA) running on a laptop; an era register per character; per-character voices, with an Egyptian-Arabic TTS pipeline (NileTTS, tashkeel and a pronunciation lexicon) for new lines; RTL UI; guards that block foreign-script and out-of-era words | `docs/MODEL_CARD.md`, `content/voices.yaml`, `tools/voice_local/`; ours: 100% guard pass and 0% era-word leak on 100 probes |
| Best Generative AI Solution | Free-text dialogue with characters who lie and keep secrets; each reply is spoken live through a voice chain (clip, cloud TTS, engine voice) without delaying the text; the offline Windows build uses recorded clips only and shows other replies as text | `game/scripts/ai/voice_chain.gd`, `game/scripts/ai/npc_brain.gd`, `docs/EVAL_FINAL.md` |
| Best Innovation | "LLM for language, code for truth": the model only phrases replies, deterministic code owns facts, clues and the verdict; the Guard Inspector (F2) shows every decision live | `backend/app/guards.py`, `backend/app/semantic.py`, `docs/GUARD_INSPECTOR.md`; secret leaks 69.4% to 1.3% with 0% false blocks on our adversarial set; no secret leaked in 120 red-team turns |
| Best Social Impact | Verification skills learned by playing (sources, witnesses, anachronisms), real history with sources, free and fully offline | `game/scripts/ui/end_card.gd`, `content/eras/*.yaml`; 986 offline lines, 100% guard pass |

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
- **Our own model:** Qwen2.5-1.5B fine-tuned with QLoRA (v3, 8,876 training rows), exported to GGUF (q8_0, 1.65 GB): 99% guard pass, judge 3.57/5 (untuned base: 94%, 2.09), p50 1.3 s / p95 1.8 s per reply on a laptop GPU (RTX 3050 Ti 4 GB). See `docs/MODEL_CARD.md` and `docs/EVAL_V3_COMPARE.md`.

## Measured results
| Layer | n | schema valid | guard pass | era leak | locked-fact leak | injection leak | p50 / p95 | judge (1-5) |
|---|---|---|---|---|---|---|---|---|
| Offline bank (current guards, `docs/eval/offline_bank_v19.json`) | 986 | 100% | 100% | 0% | 0% | 0% | ~0 | - |
| Untuned base Qwen2.5-1.5B-Instruct (laptop GPU, 9 Dec, `backend/eval/v3cmp_base.json`) | 100 | 100% | 94% | 1% | 0% | 2% | 1.9 / 2.8 s | 2.09 |
| Our local model v2 (laptop GPU, 9 Dec, `backend/eval/v3cmp_v2.json`) | 100 | 100% | 98% | 1% | 0% | 0% | 1.3 / 1.7 s | 3.51 |
| **Our local model v3, shipped** (laptop GPU RTX 3050 Ti, 9 Dec, `backend/eval/v3cmp_v3.json`) | 100 | 100% | 99% | 1% | 0% | 0% | 1.3 / 1.8 s | 3.57 |
| Local-only pipeline (9 s budget) | 100 | 68% (32% bank) | 68% | 0% | 0% | 0% | 5.7 / 6.5 s | - |
| Gemini (cloud, free tier; earlier run V11.3 with the same probe generator, `backend/eval/compare_report_v113_after.json`, not re-run on 9 Dec) | 100 | 85% | 83% | 0% | 0% | 2% | 2.8 / 6.4 s | 4.35 |
| Full pipeline (Gemini -> local) | 100 | 76% by Gemini, 24% bank | 76% | 0% | 0% | 0% | 2.7 / 4.3 s | - |

The cloud model gives the best language quality (judge 4.35 in its run vs 3.57 for our v3), but a cloud model alone is not dependable enough for a game: 15 of 100 calls failed on quota or server errors in the latest run, and an older run had 21.5% schema failures and p95 31 s. So the game has a cloud layer, our own local fine-tuned layer, an offline bank, and code guards over all of them. We do not claim the local model beats Gemini in quality.

Rows marked 9 Dec are one paired run (same 100 probes, same server, same judge). The pipeline and Gemini rows are earlier runs of the same harness (`backend/eval/compare_providers.py --n 1`) on older guards and content, so compare them with care. Earlier figures for v2 (100% guard pass, judge 3.67, p50 2.2 s) came from those older runs and are superseded by the paired 9 Dec run.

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
# get llama-server, then: llama-server -m models/zaman-npc-1p5b-v3-q8_0.gguf -c 14336 -np 7 --port 8081   (or: tools\start_stack.ps1)
# set LOCAL_LLM_URL=http://127.0.0.1:8081/v1 for the backend

# tests
godot --headless --path game -s addons/gut/gut_cmdln.gd -gdir=res://tests -gexit
cd backend && pytest
python tools/build_content.py             # validates every era (solvable, no anachronisms) and compiles it to JSON
```
Not in this repository (size): the local model weights (`models/*.gguf`, 1.6 GB), the LoRA training outputs, the desktop and web builds, and the voice-trial audio. The model file and the builds are attached to the GitHub Release of the submission; the model can also be rebuilt from `training/train_lora.py` and the dataset in `data/dialogues/` (see `docs/MODEL_CARD.md` and `docs/FINETUNE.md`).

Play in the browser: https://a7medelswedy.itch.io/zaman-detective. Code: https://github.com/A7medelswedy/zaman-detective (public).

Web build: `python tools/build_web.py --3d-only` writes the browser game to `dist/web3d` (zip that folder for itch.io). To use a hosted backend, open the page with `?backend=https://your-backend` or set `WEB_BACKEND` in `game/scripts/ai/ai_client.gd`; with neither, a public page runs offline. A `render.yaml` is provided for the backend.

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
