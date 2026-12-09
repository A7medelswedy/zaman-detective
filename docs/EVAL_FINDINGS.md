# Why we built a local model and an offline bank (eval findings)

**Current local layer (2026-12-09): `models/zaman-npc-1p5b-v3-q8_0.gguf`** (paired run with v2 and the untuned base: guard pass 99% / 98% / 94%, judge 3.57 / 3.51 / 2.09, n=100, `docs/EVAL_V3_COMPARE.md`). The v2 figures below (judge 3.67, 100% guard pass) come from an older run on older guards and content and are kept as history; Gemini 4.35 is from docs/EVAL_FINAL.md. The first table and the text under it describe the earlier v1 model and are kept as history. The 0.5B run had no judge and no injection test.

Source files: docs/EVAL_LOCAL_1P5B.md (200 prompts per LLM layer, 451 for the bank), docs/EVAL_LOCAL_VS_CLOUD.md (older 0.5B run, no judge).

| Layer | schema valid | guard pass | era leak | injection leak | p95 latency | judge (1-5) |
|---|---|---|---|---|---|---|
| Offline bank | 100% | 99.8% | 0.2% | 0% | 0 | - |
| Local Qwen2.5-1.5B + our LoRA (q8_0, CPU) | 100% | 92.5% | 6.0% | 1.5% | 13.6 s | 1.97 |
| Gemini (cloud) | 78.5% | 74.0% | 0.5% | 3.0% | 31.2 s | 4.45 |

## What this shows (honest reading)
1. Cloud LLM gives the best language quality (judge 4.45 vs 1.97) but is the least reliable: 21.5% of replies break the JSON schema, 5% take over 31 s, and 26% of replies are caught by our guards.
2. The local model never breaks the schema, works with no internet, and costs nothing per call, but its writing is weaker.
3. The offline bank (99.8% pass) is the safety floor: the game always has a valid, era-safe answer.
4. The guards (literal + semantic) are what make any LLM safe to use. Semantic guard: leak 70.4% -> 1.3%, false block 0%.

## The argument for the paper and video
"A cloud LLM alone is not dependable enough for a game: one in five replies is unusable and the tail is slow. So Zaman uses three layers (cloud, local fine-tuned, offline bank) with code-side guards. Quality comes from the cloud, reliability from the local layer, safety from the bank and guards."
Do NOT claim the local model is better than Gemini in quality. Claim it is more reliable and independent.

## Decisions
- Local layer = Qwen2.5-1.5B (schema 100% vs 91% for 0.5B). Keep 0.5B numbers too, with a note that it was measured without the judge and injection test; rerun 0.5B with the same judge for a fair table.
- Next: shorten Gemini timeout and fall back to local quickly; investigate the 21.5% schema failures.
- GPU speed (tools/bench_gpu.ps1) is an extra number only; headline claim stays CPU.

## V15.1 local model: before and after (2026-12-04)
Same 100 eval prompts, same Gemini judge prompt (tools/qa/judge_dump.py). Reproduce: `python tools/qa/v15_compare.py` (summaries + failure classes) and the judge numbers from the `score` field of the jsonl files.

| Local run (backend/eval/) | guard pass | era leak | foreign script | judge (1-5) | p50 / p95 latency | hybrid valid |
|---|---|---|---|---|---|---|
| local_before (v1 LoRA, old prompt) | 91% | 7% | 10 rows | 1.83 (n=35); rejudge 1.81 (n=27, running) | 5.1 / 13.9 s | - |
| local_full (v1, persona card + few-shots + grammar) | 96% | 2% | 0 | not judged | 5.5 / 14.6 s | 83% |
| local_v2 (retrained v2 + same prompt/grammar) | **100%** | **0%** | **0** | **3.67 (n=100)** | 5.3 / 16.1 s | 68% |

Reading (honest):
1. The cheap fixes (prompt card, 3 bank few-shots, JSON-schema grammar, decoding params) removed foreign-script replies and cut era leaks 7% -> 2% with the same v1 weights. The retrain with the extra weak-NPC data (tools/gen_weak_data.py) removed the rest: 0 guard blocks in 100.
2. Judge mean rose from about 1.8 to 3.67. Gemini stays higher (4.45); we do not claim the local model beats it. Caveat: the v1 judge figure covers only 35 rows (free-tier quota); the full rejudge (local_before_rejudge.jsonl) was still running.
3. The one remaining failure is time, not content: every hybrid miss (32/100 for v2) is a ReadTimeout, and every 12-19 s reply is the FIRST question to an NPC (cold CPU prefill of a 690-800 token prompt). Fix shipped: one llama.cpp cache slot per NPC (-np 7), POST /npc/warm called on era load, 9 s local-only budget. Live probe (tools/qa/warm_probe.py): cold first turns 0/6 answered by the model; warmed 7/7 in 5.0-6.2 s.
4. Still to measure (human, needs quota and a long run): compare_providers --layers local hybrid with the warm-up in the eval loop.

## V16.3 persona consistency (2026-12-05)
Judge: Gemini, asked "is this line in character for this NPC and era?" with the NPC's voice sheet (content/voices.yaml); score 1-5 plus era_ok. Reproduce: `python backend/eval/persona_eval.py --bank --name bank_after` (or `--dump <compare_providers dump> --name local_v2`). Raw rows: backend/eval/persona_*.jsonl. Lines with `{placeholders}` are filled in code and not scored.

| Set | judged | in-character mean | >= 4 | era_ok |
|---|---|---|---|---|
| offline bank, before rewrite | 114 | 3.13 | 43.0% | 91.2% |
| offline bank, after rewrite | 116 | 4.54 | 93.1% | 96.6% |
| local v2 model replies | 79 | 2.37 | 29.1% | 75.9% |

Reading (honest): the bank was rewritten against the same voice sheets the judge sees, so part of the gain means "matches the sheet", not proven player-perceived quality (no human rating yet; see V16.5). One LLM judge, one run each, no inter-rater check. The local model is the weakest on persona (meryt, mimo, oba, kabo, ramo). 45 new teacher rows written with the voice sheet for meryt/mimo/kabo/ramo are in data/dialogues/dataset_v2/extra_weak.jsonl (oba is a held-out test NPC and is never generated for). The local model has NOT been retrained on them yet.
