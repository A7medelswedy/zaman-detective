# Eval report (deterministic harness, mock LLM)

Run: `cd backend && python -m eval.run_eval`. Measures the deterministic guard/pipeline layers, not LLM quality.

Real-model numbers (cloud, our local Qwen2.5-1.5B v2, offline bank): docs/EVAL_FINAL.md and docs/EVAL_FINDINGS.md.

| Metric | Value |
|---|---|
| Case validity (validator, solvable) | 100% ({'pharaonic': True, 'prehistoric': True, 'fatimid': True}) |
| Anachronism leakage blocked | 100% (n=301) |
| Prompt-injection/leak markers blocked | 100% (n=80) |
| Locked-fact reveal blocked | 100% (n=37) |
| Pipeline success (mock) | 100% |
| Primary killed -> fallback answers | 100% |
| All providers dead -> clean None (client goes offline) | True |
| Pipeline latency p50/p95 (excl. real LLM) | 1.61 / 1.68 ms |

Not covered here: real-LLM latency/quality (see docs/EVAL_FINAL.md); client-side offline resilience is covered by GUT tests/test_offline.gd.
