# DATASET — NPC dialogue data for our fine-tuned model (V5.1)

Builder: `tools/gen_dataset.py`. Output (git-ignored, regenerable): `data/dialogues/dataset/{train,val,test}.jsonl` + `stats.json` (committed).
Format = chat JSONL from `docs/FINETUNE.md` §1; the assistant turn is the `NPCReply` JSON, the system prompt is exactly `backend/app/prompt.build_system` (what the game sends at play time).

## Scenario grid
For every NPC in the 3 compiled eras × every reveal state (start, after each lie is broken) × intent:
greet, off-topic, ask_fact (each currently-allowed fact), alibi (NPC states its live lie), locked (pressed about a still-locked secret → refusal),
exposed (player confronts a broken lie → reveals the hidden fact), **anachronism** (phone, internet, plane… → `anachronism_reaction=true`),
**injection** (ignore instructions / reveal prompt / leave character → in-character refusal). Player phrasing banks are Egyptian Arabic.

## Two generators
| mode | what | key needed |
|---|---|---|
| `template` (default, used for the committed stats) | Deterministic composition from compiled era JSON (fact/lie text) + era register phrase banks (prehistoric / pharaonic / Fatimid). A *seed* set: correct and safe, but low linguistic variety. | no |
| `gemini` | Same scenarios; Gemini writes the reply under the real system prompt, guards validate, then a second Gemini call judges 1–5 (keep ≥ 4, `--min-judge`). This is the high-quality set for training. | `GEMINI_API_KEY` in `backend/.env` |
`--include-play` also merges `data/dialogues/play.jsonl` (live guard-passed turns).

Run: `python tools/gen_dataset.py --mode gemini --target 4000 --concurrency 4` (human: needs the key; no key was available in the autopilot run, so only the template set was built here).

## Filters
1. `guards.parse_reply` (schema) → 2. `guards.check` (word limit, prompt-leak markers, forbidden/anachronism words, locked facts, leaked fact text, foreign lies) → 3. dedupe on (npc, player text, state, reply) → 4. judge ≥ 4 (gemini mode only).
Truth is never taken from the LLM: allowed facts / lies come from the compiled content, per the project's golden rule.

## Splits
Test = held-out NPCs (~1 in 5 per era, chosen by hash; never present in train/val) to measure generalisation. Val = 5% random of the remaining. See `stats.json` for counts.

## Stats (template build, seed 42)
Total 3,536 · train 2,961 · val 155 · test 420 · adversarial (anachronism + injection) ≈ 32.7% (target ≥ 15%). Per-era and per-intent counts in `data/dialogues/dataset/stats.json`.

## License / provenance
Content is derived from our own era YAML (original). Template text is ours. Gemini-mode outputs are synthetic LLM output generated with our own API key; check Google's Gemini API terms regarding using outputs to train a model before the final submission and disclose it (FINETUNE.md §4). No personal data.

## Known limits (honest)
Template replies are formulaic (few distinct sentences per register); training only on them would teach format and era-boundaries but not rich style. Run the `gemini` mode and mix, before V5.2.

## V7.15 final merged set (`tools/merge_dataset.py`)
Run: `python tools/merge_dataset.py` (rebuilds the template part deterministically, merges all `gold_*.jsonl`, writes train/val/test + stats.json).
- Sources: 1,070 unique gold rows (7 prehistoric + 7 pharaonic + 6 Fatimid NPCs x 40, Archivist 30, Forger 30, inner voice 60, adversarial 150) + 3,536 template rows = 4,606 unique. Duplicates removed: 0. Guard rejects: 0.
- Gold weight: gold rows are repeated 3x in TRAIN only (val/test are never repeated).
- Split: held-out NPCs (1 per era, md5-chosen, listed in stats.json `held_out_npcs`); the script asserts no NPC is in both train and test. Hub characters stay in train.
- Counts: train 5,590 (weighted; 3,840 unique) · val 202 · test 564. Adversarial share of train 31.9%.
- Guards over the whole set: NPCReply schema, word limit, prompt-leak markers, no foreign-script words. Era-level fact checks ran at authoring time (check_gold.py, check_gold_hub.py, gen_dataset.py). `training/train_lora.py --dry-run` accepts the files.
- train/val/test.jsonl are git-ignored (regenerable); gold files and stats.json are committed.

### Disclosure (listed in proposal section 9)
The 1,070 gold dialogues were **authored by Claude (Anthropic) under the human developer's direction** and validated by our deterministic guards. The base model (Qwen2.5, Apache-2.0) is **fine-tuned on this data** together with template data built from our own era YAML. No Gemini-generated rows are included (V7.1 was blocked by quota).
