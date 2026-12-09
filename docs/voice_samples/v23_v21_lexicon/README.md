# V23 voice: v21 tashkeel as it was, next to v21 + word fixes only

The owner found v22 (lower temperature, best-of-12 by Whisper) less natural than v21. So nothing else changes here:
same NileTTS weights, temperature 0.7, the greeting as reference, gpt_cond_len 6, seed 7.
`<npc>_v21.wav` is sample-for-sample identical to `../v21_tashkeel/<npc>_tashkeel.wav` (checked).
`<npc>_v21_fix.wav` = the same text with only these word fixes (`tools/voice_local/nile_v23.py`, FIXES):
اللِّيلْ -> اللَّيْلْ, مَاعَتْ -> مَاعِتْ, no vowel on a final ه / ة (شَاهْدَه, الْخَلِيفَه, وِدَه, الْبِضَاعَة, عِنْدُه, بَيِّنَة).
The owner's ear picks; nothing is wired into the game until he says so.
