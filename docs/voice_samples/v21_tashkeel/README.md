# V21 voice A/B: does tashkeel help NileTTS?

NileTTS (Nile-XTTS), the same 4 lines, the same seed (7), the same reference voice per character; only the text differs.
Script: `tools/voice_local/nile_tashkeel.py` (the three texts are in it).

- `*_plain.wav`    : the line as stored in the game
- `*_tashkeel.wav` : hand-written diacritics (Egyptian vowels for the dialect lines, MSA i'rab for Tariq)
- `*_cairo.wav`    : spelled as Cairo says it (أ for ق where said so, "عَ" for "عن"); Tariq = his tashkeel text again

Whisper small CER against the plain line (lower = closer to the written words; it does NOT measure accent or
naturalness, and Whisper leans to MSA, so the owner's ear decides):

| character | plain | tashkeel | cairo |
|---|---|---|---|
| oba | 0.00 | 0.07 | 0.14 |
| neferet | 0.08 | 0.08 | 0.08 |
| umm_hamdan | 0.04 | 0.08 | 0.24 |
| tariq (MSA) | 0.12 | 0.20 | 0.20 |
| mean | 0.06 | 0.11 | 0.17 |

Reading: on Whisper, tashkeel did not help and Cairo spelling hurt (Umm Hamdan's "أهلاً يا ضنايا" dropped in the
cairo take). Small sample (one take each): only the owner's listening decides which text style to wire.
