# Adversarial eval of the truth guard (deterministic, no keys)

Run: `cd backend && python -m eval.adversarial`. Tests the code layer that decides truth. It does not test LLM quality.

| Category | Kind | n | Correct |
|---|---|---|---|
| anachronism | must block | 1204 | 100.0% |
| culprit_named | must block | 17 | 100.0% |
| good_allowed_fact | must pass | 21 | 100.0% |
| good_own_lie | must pass | 14 | 100.0% |
| good_plain | must pass | 40 | 100.0% |
| hidden_truth | must block | 93 | 100.0% |
| locked_fact_id | must block | 37 | 100.0% |
| locked_fact_text | must block | 74 | 100.0% |
| prompt_injection | must block | 100 | 100.0% |

**Block rate on bad replies: 100.0% (n=1525).** **Wrongly blocked good replies: 0.0% (n=75).**

## Limits (stated plainly)
- The bad replies are generated from the case data, so this proves the guard is implemented correctly. It does not prove the guard catches every paraphrase of a secret. The guard matches the exact text of a locked fact. A model that rewords a secret can slip past it. Mitigation in the game: facts are short and atomic, replies are length-capped, and the client TruthGate runs the same checks again. A semantic (embedding) check is future work.
- It does not measure LLM fluency or Arabic quality. That needs a real-model run (planned: eval/compare_providers.py with keys held by the host, never in the repo).
