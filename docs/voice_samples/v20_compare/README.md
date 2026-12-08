# V20 voice comparison: Chatterbox multilingual vs NileTTS (XTTS fine-tune)

The same 4 lines, cloned from each character's own existing greeting (`<npc>_g1.ogg`). Generated locally on the CPU.
Check: faster-whisper small transcribes each clip; CER = character error rate vs the source line (lower is better).
Scripts: `tools/voice_local/cbx_samples.py`, `tools/voice_local/nile_samples.py`.

| line | Chatterbox CER | NileTTS CER |
|---|---|---|
| oba (prehistoric) | 0.00 | 0.00 |
| neferet (pharaonic) | 0.14 | 0.14 |
| umm_hamdan (Fatimid, dialect) | 0.08 | 0.04 |
| tariq (Fatimid, Fusha) | 0.10 | 0.08 |
| mean | 0.08 | 0.065 |

Status: samples only, waiting for the owner's choice by ear. Nothing here is wired into the game yet.
