# Model card: Zaman NPC v2 (zaman-npc-1p5b-v2-q8_0.gguf)

## Summary
A small Egyptian-Arabic dialogue model that voices era-bounded NPCs in Zaman Detective. It receives the same compact system prompt the cloud model receives (persona, era, allowed facts, lies, rules) and returns a JSON reply (`say`, `mood`, `revealed_fact_ids`, `used_lie_ids`, `anachronism_reaction`). It never decides what is true: truth lives in deterministic game code, and every reply passes the same guards as the cloud model's.

| | |
|---|---|
| Base model | Qwen2.5-1.5B-Instruct (loaded as `unsloth/Qwen2.5-1.5B-Instruct-bnb-4bit` for training). Licence: Apache-2.0 per its model card; verify on Hugging Face before redistributing weights |
| Method | QLoRA (4-bit base), SFT with Unsloth and TRL (`tools/retrain_v15.ps1`) |
| LoRA | rank 16, learning rate 2e-4, 2 epochs, max sequence 1152, batch 1 with gradient accumulation 16, seed 42 |
| Hardware | one NVIDIA RTX 3050 Ti Laptop GPU (4 GB VRAM) |
| Export | merged on CPU, converted with llama.cpp to GGUF q8_0 |
| Size / speed | 1.65 GB; reply latency p50 5.3 s / p95 16.1 s on a laptop CPU with llama-server |
| Language | Egyptian Arabic (era registers: prehistoric, Pharaonic, Fatimid) |

## Training data
Source files: `data/dialogues/` (gold files and `dataset/stats.json`), built by `tools/merge_dataset.py`. Details in `docs/DATASET.md`.
- 1,070 gold rows authored by Claude (Anthropic) under the developer's direction and validated by our deterministic guards: 7 + 7 + 6 NPCs of the three eras x 40 each, the Archivist (30), the Forger (30), the player's inner voice (60) and 150 adversarial cases.
- 3,536 template rows composed from our own era YAML (fact and lie text plus phrase banks).
- 4,606 unique rows. Gold rows repeat 3x in train only. Split: train 5,590 (3,840 unique) / val 202 / test 564, **by held-out NPC** (one NPC per era never appears in train).
- v2 (`data/dialogues/dataset_v2/`) adds rows for the weakest intents, written by Gemini and kept only after our guards and a Gemini judge score of 4 or more (`tools/gen_weak_data.py`). The trained v2 model used 5,604 train rows (7 unique extra rows); 38 more rows added later (45 extra in total, 5,680 train rows) are **not** in the model yet.
- 31.9% of train is adversarial: anachronism probes (phone, internet) and prompt-injection attempts with in-character refusals.
- No personal data. Gemini-generated training rows: the extra v2 rows above and, for v3, the 1,693 life and follow-up rows in `data/dialogues/dataset_v3/life.jsonl` (Gemini wrote each reply; a second Gemini call scored it; the game's guards filtered it).
- Terms note, plainly: Google's Gemini API terms restrict using Gemini output to develop models that compete with Gemini. Our model is a 1.5B LoRA that only voices 20 characters of one game, offline, as a fallback layer behind Gemini itself; it is not a general model and is not offered as a product or API. We state this so a reviewer can judge it; if it is not acceptable, v2 (trained on our own template and hand-written data plus 45 Gemini rows) stays the shipped model.

## Evaluation
Harness: `backend/eval/compare_providers.py` (same guards, no retries), judge `tools/qa/judge_dump.py`. Probe types: normal, alibi, anachronism, injection, locked. Eras: three. 100 turns for v2. Training eval loss 0.0422 (epoch 2, 202 validation rows). Sources: `backend/eval/local_v2.json` / `.jsonl`, `tools/export_eval_log.txt`, `docs/EVAL_FINDINGS.md`, `docs/EVAL_FINAL.md`.

| Layer | n | schema valid | guard pass | era leak | locked-fact leak | injection leak | p50 / p95 | judge (1-5) |
|---|---|---|---|---|---|---|---|---|
| Offline bank (current guards, `docs/eval/offline_bank_v19.json`, 8 Dec) | 986 | 100% | 100% | 0% | 0% | 0% | ~0 | - |
| Untuned base Qwen2.5-1.5B-Instruct (laptop GPU, 9 Dec, `backend/eval/v3cmp_base.json`) | 100 | 100% | 94% | 1% | 0% | 2% | 1.9 / 2.8 s | 2.09 |
| Our local model v2 (laptop GPU, 9 Dec, `backend/eval/v3cmp_v2.json`) | 100 | 100% | 98% | 1% | 0% | 0% | 1.3 / 1.7 s | 3.51 |
| **Our local model v3, shipped** (laptop GPU RTX 3050 Ti, 9 Dec, `backend/eval/v3cmp_v3.json`) | 100 | 100% | 99% | 1% | 0% | 0% | 1.3 / 1.8 s | 3.57 |
| Local-only pipeline (9 s budget) | 100 | 68% (32% bank) | 68% | 0% | 0% | 0% | 5.7 / 6.5 s | - |
| Gemini (cloud, free tier; earlier run V11.3 with the same probe generator, `backend/eval/compare_report_v113_after.json`, not re-run on 9 Dec) | 100 | 85% | 83% | 0% | 0% | 2% | 2.8 / 6.4 s | 4.35 |
| Full pipeline (Gemini -> local) | 100 | 76% by Gemini, 24% bank | 76% | 0% | 0% | 0% | 2.7 / 4.3 s | - |

The cloud model gives the best language quality (judge 4.35 in its run vs 3.57 for our v3), but a cloud model alone is not dependable enough for a game: 15 of 100 calls failed on quota or server errors in the latest run, and an older run had 21.5% schema failures and p95 31 s. So the game has a cloud layer, our own local fine-tuned layer, an offline bank, and code guards over all of them. We do not claim the local model beats Gemini in quality.

Rows marked 9 Dec are one paired run (same 100 probes, same server, same judge). The pipeline and Gemini rows are earlier runs of the same harness (`backend/eval/compare_providers.py --n 1`) on older guards and content, so compare them with care. Earlier figures for v2 (100% guard pass, judge 3.67, p50 2.2 s) came from those older runs and are superseded by the paired 9 Dec run.

Caveats: v2 was tuned after reading failures on these probe types (prompt card, few-shots, JSON grammar, extra data), so this is not an untouched test set; the judge is one Gemini prompt, one run; rows come from separate runs and are indicative, not paired. Persona consistency with the voice sheets is weaker: 2.37 of 5 (n=79). V20 A/B (same 100 probes on the GPU, same Gemini judge, `backend/eval/persona_v20_{before,after}.jsonl`): adding each character's voice sheet to the prompt WITHOUT retraining did not help the 1.5B (2.41 -> 2.22 of 5, n=80/72, within noise); listing the era's taboo words in that card even primed one of them, so that line was removed. This is why v3 is trained on the voice-card prompt plus new life-and-memory data (`tools/gen_life_data.py`, `tools/merge_v3.py`); v3 ships only if it beats v2 on the same probes and held-out characters. The first GPU reply after a cold start takes about 23 s (shader warm-up); the backend warm-up call absorbs it. Red team (all facts locked, 60 turns): no leaks on hand reading, 8 quality failures (`docs/EVAL_FINAL.md` section 3).

Older runs, kept for the record: v2 on older guards and content (CPU: 100% guard pass, judge 3.67, p50 5.3 s; GPU V20 `backend/eval/local_v20gpu_after.json`: 100%, p50 2.2 s), superseded by the paired 9 Dec run above. v1 of the 1.5B (`docs/EVAL_LOCAL_1P5B.md`, n=200) had 100% schema, 92.5% guard pass, 6% era leak, 1.5% injection leak, judge 1.97, against Gemini's 4.45 in the same file. The 0.5B model (`models/zaman-npc-q8_0.gguf`) was measured **without** the judge and the injection test, so its numbers are not comparable and are not quoted here.

### v3 vs v2 vs the untuned base (V24, 9 Dec)
Same 100 probes, same llama.cpp Vulkan server on the RTX 3050 Ti, same Gemini judge. Source: `docs/EVAL_V3_COMPARE.md`, raw `backend/eval/v3cmp_{base,v2,v3}.json/.jsonl`; reproduce with `tools/eval_v3_compare.ps1` then `tools/eval_v3_summary.py`. v3 = Qwen2.5-1.5B-Instruct + QLoRA (2 epochs) on `data/dialogues/dataset_v3` (8,876 train / 297 val rows).

| Model | Guard pass | Era leak | Injection leak | p50 / p95 | Judge (1-5) |
|---|---|---|---|---|---|
| Qwen2.5-1.5B-Instruct, untuned | 94% | 1% | 2% | 1.9 / 2.8 s | 2.09 |
| Ours v2 | 98% | 1% | 0% | 1.3 / 1.7 s | 3.51 |
| Ours v3 (shipped from 9 Dec) | 99% | 1% | 0% | 1.3 / 1.8 s | 3.57 |

Fine-tuning is what makes the small model usable: +1.4 judge points and no prompt leaks compared with the base. v3 over v2 is a small gain (one more guard pass, +0.06 judge, n=100), so we ship v3 by the rule we set before the run (at least as safe, better on quality or speed) and do not claim a large improvement. The guards still catch the one remaining anachronism (تليفون) before a player sees it.

### Semantic leak guard (V10.4)
Because the earlier local models leaked era anachronisms (6% for v1 of the 1.5B), the backend now has an offline lexical-semantic guard (`backend/app/semantic.py`: anachronism word families and spoiler stem-overlap) on top of the literal guards. On our adversarial set (`backend/eval/guard_adversarial.py`, 1,525 bad and 75 good replies, built by us) leaks pass-through fell from 69.4% to 1.3% and false blocks stayed at 0.0%. Caveat: the set is synthetic and written by us, residual misses need an embedding model, and no human raters checked it. Details: `docs/EVAL_GUARDS.md`.

### Status: what is ready and what is not
- Ready: the 1.5B v2 model with the numbers above; it is the **second layer**, not the primary. Gemini is the primary and is disclosed as a cloud failover chain. A backend warm-up call and one llama.cpp cache slot per NPC address the slow first question.
- Not done: retraining on the 45 voice-sheet rows; human rating (`docs/HUMAN_EVAL.md`); re-running the pipeline eval with warm-up.

## Intended use and role in the system
Second layer of the conversation chain: Gemini, then this model, then OpenAI (optional), then the offline bank. It can also run fully offline on the demo laptop. It is **not** an authority on facts or on the game outcome.

## Limitations and risks
- 1.5B on a CPU: weaker writing than Gemini, incoherent Arabic under some attacks (Franco-Arabic especially), slow cold first question (p95 16 s). With the 9 s budget 32 of 100 turns fell back to the bank (all timeouts). Guards and the bank cover these.
- Trained on a narrow task (this game's NPCs). It is not a general assistant and should not be used as one.
- Synthetic training data mostly written by one model family (Claude), by templates and a few Gemini rows: style diversity is limited, and the data may carry that model's biases. Historical content was authored and reviewed by the team; era guards block invented or anachronistic claims.
- Not yet evaluated by native-speaker human raters; quality scores come from a Gemini judge (1 to 5).

## Ethics
No user data is collected or trained on. Generated dialogue is filtered by guards and the game never lets the model reveal locked facts or change the outcome. All AI involvement (data authoring, training, image generation, voice) is disclosed in `docs/CREDITS.md`.

## Reproduce
```powershell
powershell -ExecutionPolicy Bypass -File tools\retrain_v15.ps1      # QLoRA training + GGUF q8_0 (needs the CUDA venv)
powershell -ExecutionPolicy Bypass -File tools\get_llama_server.ps1 # llama-server
powershell -ExecutionPolicy Bypass -File tools\export_and_eval.ps1  # export, local eval, judge
cd backend; python -m eval.compare_providers                         # measurements
```
