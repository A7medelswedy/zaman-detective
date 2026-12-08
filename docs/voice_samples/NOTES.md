# Local Arabic TTS samples (V19, 8 Dec)

Same 5 real game lines per engine. Nothing is wired into the game yet: the owner picks first.
Clarity = Whisper-small round trip (`tools/voice_local/asr_score.py`): character error rate
between the line and what Whisper hears (0.00 = every letter heard). Lower is clearer.

| File | Engine / voice | CER | Note |
|---|---|---|---|
| piper_ar_JO-kareem-medium_1_oba.wav | Piper 1.9, ar_JO kareem medium (male) | 0.08 | clear, steady; Levantine-ish accent, no tashkeel |
| piper_ar_JO-kareem-medium_2_neferet.wav | same | 0.08 | male voice on a female line |
| piper_ar_JO-kareem-medium_3_umm_hamdan.wav | same | 0.11 | male voice on a female line |
| piper_ar_JO-kareem-medium_4_archivist.wav | same | 0.00 | best fit: calm narrator/archivist |
| piper_ar_JO-kareem-medium_5_narrator.wav | same | 0.00 | best fit |
| piperF_kareem-medium-pitch+5_2_neferet.wav | Piper + pitch +5 semitones | 0.14 | female-ish variant, a bit synthetic |
| piperF_kareem-medium-pitch+5_3_umm_hamdan.wav | Piper + pitch +5 | 0.14 | same |
| mms_ara_1..5_*.wav | Meta MMS-TTS `facebook/mms-tts-ara` (VITS) | 0.08-0.30, avg 0.20 | less clear, unvowelled reading, flat |

Averages: Piper 0.05, Piper pitched 0.14, MMS 0.20. Speed on this laptop CPU: Piper ~0.3-0.5 s a line
after a 5 s load; MMS ~2.5-4 s a line.

Licences:
- Piper engine: piper-tts 1.9 (GPL-3.0, run as a separate tool, not linked into the game). Voice ar_JO kareem:
  model card says dataset `github.com/AliMokhammad/arabicttstrain`, "License: See URL"; that repo has no
  licence file, so the voice licence is UNSPECIFIED. Fine to disclose for a hackathon demo; check before any
  commercial release.
- MMS-TTS: CC-BY-NC 4.0 (non-commercial).
- XTTS-v2: not tried. It needs the owner to accept the Coqui Public Model License (non-commercial) first.
- llama-tts.exe: not tried. It needs an OuteTTS GGUF model, whose Arabic support is weak.
