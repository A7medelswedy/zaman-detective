# V24: NileTTS candidates for clips with no recorded source tool

Made by `tools/voice_local/nile_v24.py` (v21 settings the owner picked: temperature 0.7, gpt_cond_len 6, each
character cloned from its own `<npc>_g1.ogg`, tutorials from `intro/intro_01.ogg`; hand tashkeel with the v23
word fixes). Up to 3 takes per line (seeds 7, 8, 9); the first take that passes QA is kept: Whisper CER <= 0.30,
no stutter, 6-18 letters/s, silence trimmed, loudness matched to the original. Details per take: `report.json`.

Result: 19 of 26 kept. No take passed for: umm_hamdan_f, bata_t, gaba_t, ptahmose_t, ramo_t, tita_t,
tutorial_clue (these stay as they are).

`pairs/`: 7 old (A, in the game) vs new (B) pairs across the three eras, sent to the owner on 8 Dec.
Nothing in `game/` changes until the owner approves a file by ear.

**Owner's verdict (8 Dec, by ear): A (the current in-game clips) is better in all 7 pairs** (clearer, better
articulation). Nothing was swapped; these candidates are kept only as a record of the trial.
