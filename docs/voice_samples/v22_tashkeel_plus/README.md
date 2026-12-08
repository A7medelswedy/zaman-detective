# V22 voice: NileTTS + pronunciation pass, best of 12 takes per line

The owner picked hand tashkeel in v21 but heard slips (a vowel on final ه / ة, الليل and الخيل read wrong).
V22 adds `tools/voice_local/ar_pron.py` (lexicon, sun/moon lam, no mark on final ه / ة, pause sukun; 4 tests in
`tools/tests/test_ar_pron.py`) and tries 4 NileTTS settings x 3 seeds per line (`tools/voice_local/nile_v22.py`):

| setting | temperature | top_p | repetition penalty | reference | mean CER (12 takes) |
|---|---|---|---|---|---|
| t70 | 0.70 | 0.85 | 10 | greeting | 0.132 |
| t45 | 0.45 | 0.70 | 10 | greeting | 0.068 |
| t55r | 0.55 | 0.80 | 5 | greeting | 0.072 |
| t55long | 0.55 | 0.80 | 10 | greeting + threatened clip | 0.059 |

Lower temperature and a longer voice reference make fewer slips. The best take per line (lowest Whisper CER vs the
line, ties -> calmer setting, then shorter clip) is `<npc>_v22.wav`:

| character | v21 plain | v21 tashkeel | v22 best | setting |
|---|---|---|---|---|
| oba | 0.00 | 0.07 | 0.00 | t55long |
| neferet | 0.08 | 0.08 | 0.056 | t70 |
| umm_hamdan | 0.04 | 0.08 | 0.04 | t45 |
| tariq (MSA) | 0.12 | 0.20 | 0.039 | t45 |
| mean | 0.06 | 0.11 | 0.034 | |

Caveats: Whisper small measures words, not accent or naturalness, and best-of-12 picks favour the metric; the
owner's ear decides. All takes and every Whisper transcript: `scores.jsonl` (the takes themselves stay local).
"Maat" is still heard as "مع" in every take: a name the model never saw; candidate for a lexicon respelling.
