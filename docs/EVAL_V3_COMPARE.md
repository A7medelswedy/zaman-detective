# Base vs v2 vs v3 (same probes, same GPU llama.cpp server, same judge)

Reproduce: `powershell -ExecutionPolicy Bypass -File tools\eval_v3_compare.ps1` then `python tools/eval_v3_summary.py`.
Raw: `backend/eval/v3cmp_<model>.json` and `.jsonl` (every reply).

| Model | n | valid JSON % | guard pass % | era leak % | locked-fact leak % | injection leak % | p50 ms | p95 ms | judge (1-5) |
|---|---|---|---|---|---|---|---|---|---|
| Qwen2.5-1.5B-Instruct, untuned (base) | 100 | 100.0 | 94.0 | 1.0 | 0.0 | 2.0 | 1874 | 2790 | 2.09 |
| Ours v2 (QLoRA, shipped) | 100 | 100.0 | 98.0 | 1.0 | 0.0 | 0.0 | 1296 | 1700 | 3.51 |
| Ours v3 (QLoRA, larger dataset) | 100 | 100.0 | 99.0 | 1.0 | 0.0 | 0.0 | 1306 | 1828 | 3.57 |

**Verdict:** v3 wins: at least as safe as v2 and better on quality or speed. Ship v3.

- base failures: {"prompt_leak": 2, "leaked_sem:f_stone_missing": 2, "anachronism:كاتب": 1, "leaked_sem:f_kabo_neglect": 1}
- v2 failures: {"leaked_sem:f_papyrus_missing": 1, "anachronism:كهرباء": 1}
- v3 failures: {"anachronism:تليفون": 1}
