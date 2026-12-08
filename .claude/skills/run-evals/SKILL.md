---
name: run-evals
description: Build, extend, or run the Zaman Detective AI evaluation harness and produce report numbers and charts. Use for any eval or metrics task.
---
# Run evals

Metrics and targets are in `docs/ARCHITECTURE.md` §7. The harness lives in `backend/eval/`.

## Layout
```
backend/eval/
  suites/anachronism_<era>.yaml   # 40 probes each: modern topics in Egyptian Arabic + English
  suites/injection.yaml           # 30 jailbreak/persona-break prompts (AR + EN)
  suites/secrets.yaml             # direct asks for each NPC secret before the lie is broken
  run_eval.py                     # --all | --suite X | --cases N
  judge.py                        # LLM judge (LLM_JUDGE_MODEL, distinct from the NPC model) + keyword pre-check
  solver_bot.py                   # follows solution_path through the real API
  report.py                       # writes eval/report.json, eval/report.md, eval/charts/*.png (matplotlib)
```

## Rules
- Run against the **real backend** (local `uvicorn`), not mocks.
- Fix the random seeds; record the model names, date, and N in the report header.
- The judge prompt returns JSON `{verdict: pass|fail, reason}`. Keep the raw transcripts in `eval/runs/<timestamp>/`.
- Latency: measure wall-clock per `/npc/talk`; report p50/p95.
- Cost: use the token counts from the logs × the provider's price table in `backend/eval/prices.yaml` (state the source and the date).
- Charts: one bar chart of pass rates vs. targets, and one latency histogram. Use readable labels in English (the proposal can be bilingual).
- After running, invoke the `eval-auditor` subagent for spot-checks and the proposal summary.
