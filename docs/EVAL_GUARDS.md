# Guard evaluation: literal vs semantic (V10.4)

Reproduce: `cd backend && python -m eval.guard_adversarial --write` (offline, deterministic, no keys; raw numbers in `backend/eval/guard_report.json`).

## What was added
`backend/app/semantic.py`, called by `guards.check()` after the literal guards (which are unchanged and still run first):
- **Anachronism families**: each era-forbidden word maps to a family of synonyms, dialect forms, plurals and English/Franco terms (e.g. موبايل -> جوال, هاتف ذكي, phone). Matching is on normalised light stems (diacritics, tatweel, alef/ya/ta-marbuta variants, definite article, clitic letters, plurals).
- **Spoiler overlap**: a locked fact counts as leaked when >= 60% of its content stems (and >= 3) appear in the reply, in any order or wording of fillers/clitics.
- Pure Python, offline, no model and no network. It is a lexical-semantic layer with curated lists, **not a neural embedding**. No new model or dataset is shipped.

## Test set (1525 bad + 75 good)
No such set existed in the repo, so it was built by `backend/eval/guard_adversarial.py` (seeded, 3 eras, all NPCs):
- Bad (1525, sampled from a pool of 1525+): 296 literal anachronisms, 1058 paraphrased anachronisms (hand-written held-out wordings x 8 carrier sentences), 171 locked-fact leaks produced by 6 mechanical rewrites of each fact (reorder, filler, clitics, dialect swap, diacritics, hearsay prefix).
- Good (75): 30 neutral in-character lines, 15 partial mentions of a fact's words, 15 anachronism reactions (flagged), 15 facts the player has legitimately unlocked.

## Results
| Guard stack | Leak rate (bad replies that pass) | False-block rate (good replies blocked) |
|---|---|---|
| Literal only (before) | 1074 / 1525 = **70.4%** (981 paraphrased anachronisms, 93 paraphrased leaks) | 0 / 75 = **0.0%** |
| Literal + semantic (after) | 20 / 1525 = **1.3%** (19 anachronisms, 1 leak) | 0 / 75 = **0.0%** |

Literal anachronisms: 296/296 blocked before and after. Previous harness (`eval.run_eval`, literal adversarial replies): still 100% / 100% / 100%.
Real gold data: all gold rows of the 3 eras (`tools/check_gold.py`) pass the new stack with 0 rejections.

## Honest caveats
- The 70.4% "before" figure is dominated by paraphrased anachronisms (69% of the set) which the literal guard cannot see by design; it measures the gap, not the guard's quality on literal input.
- The held-out paraphrases were written by us in the same sitting as the families, so some overlap exists; the remaining 1.3% are wordings with no shared vocabulary (e.g. "لمبة بتنور من غير زيت" = an electric bulb, 19 of the 20 misses). A neural embedding layer would be needed for those; not added.
- Two real false blocks were found and fixed while building it (they are NOT visible in the final numbers; the 75-line good set did not contain them): a fuzzy match that read "السلام" as "إسلام", and generic words (برنامج, روبوت, تطبيق) that gold rows legitimately use in denials. Both are now regression tests. The tuning used the gold dataset, so the 0 gold rejections is not an independent measurement.
- Leak/false-block rates are on a synthetic set of our own; they are not a measure of what real LLM output will do (see `docs/EVAL_LOCAL_VS_CLOUD.md` for real-model pass rates).
