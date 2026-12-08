# Audio loudness audit (V12.7)

Measured with `tools/audio/loudness.py` (ITU-R BS.1770-4 K-weighted, gated integrated loudness; SFX use the loudest 400 ms block). Audio is decoded by Godot itself (`tools/audio/decode_audio.gd`), so ogg files are measured exactly as played. No ffmpeg on this machine; numbers reproduce with the two commands in the script header.

Targets at full slider: voice -16.0 LUFS, music -23.0 LUFS, amb -26.0 LUFS, sfx -18.0 LUFS. Gain is capped at +9.0 / -15.0 dB and by the clip peak (-1.0 dBFS).

## Spread per category (min / median / max), clips the game plays

| category | before | after per-clip gain |
|---|---|---|
| voice | -19.1 / -13.4 / -9.5 (spread 9.6 LU, n=100) | -17.6 / -16.0 / -16.0 (spread 1.6 LU, n=100) |
| music | -13.5 / -13.0 / -12.7 (spread 0.8 LU, n=4) | -23.0 / -23.0 / -23.0 (spread 0.0 LU, n=4) |
| amb | -29.7 / -28.4 / -22.7 (spread 7.0 LU, n=6) | -26.0 / -26.0 / -26.0 (spread 0.0 LU, n=6) |
| sfx | -29.2 / -21.4 / -5.8 (spread 23.4 LU, n=14) | -29.4 / -22.0 / -18.0 (spread 11.4 LU, n=14) |

Effective level with the default sliders after gain (target spacing): voice -16.9, music -27.4, amb -32.0, sfx -19.9 LUFS.

## Every clip

| file | cat | secs | peak dBFS | LUFS | max 400ms | gain dB | used |
|---|---|---|---|---|---|---|---|
| amb_crowd.wav | amb | 8.5 | -18.4 | -28.3 | -27.5 | 2.3 | yes |
| amb_fire.wav | amb | 8.5 | -6.6 | -27.8 | -24.3 | 1.8 | yes |
| amb_lanterns.wav | amb | 8.5 | -11.4 | -22.7 | -18.3 | -3.3 | yes |
| amb_market.wav | amb | 8.5 | -17.9 | -28.4 | -27.1 | 2.4 | yes |
| amb_river.wav | amb | 8.5 | -16.2 | -28.5 | -25.9 | 2.5 | yes |
| amb_wind.wav | amb | 8.5 | -16.8 | -29.7 | -26.7 | 3.7 | yes |
| music_fatimid.wav | music | 21.33 | -1.9 | -12.7 | -10.5 | -10.3 | yes |
| music_hub.wav | music | 32.0 | -1.9 | -13.5 | -10.3 | -9.5 | yes |
| music_pharaonic.wav | music | 24.0 | -1.9 | -13.0 | -10.5 | -10.0 | yes |
| music_prehistoric.wav | music | 27.43 | -1.9 | -13.0 | -10.0 | -10.0 | yes |
| raw__amb_crowd.ogg | amb | 0.35 | -1.0 | -15.9 | -15.9 | -10.1 | no (one-shot < 8 s, synth loop used) |
| raw__amb_fire.ogg | amb | 0.12 | -1.0 | -19.2 | -19.2 | -6.8 | no (one-shot < 8 s, synth loop used) |
| raw__amb_lanterns.ogg | amb | 0.16 | -1.0 | -23.6 | -23.6 | -2.4 | no (one-shot < 8 s, synth loop used) |
| raw__amb_market.ogg | amb | 0.33 | -1.0 | -21.8 | -21.8 | -4.2 | no (one-shot < 8 s, synth loop used) |
| raw__amb_river.ogg | amb | 0.67 | -1.2 | -24.9 | -24.9 | -1.1 | no (one-shot < 8 s, synth loop used) |
| raw__amb_wind.ogg | amb | 0.78 | -1.1 | -25.7 | -25.7 | -0.3 | no (one-shot < 8 s, synth loop used) |
| raw__music_fatimid.ogg | music | 0.69 | -1.1 | -21.9 | -21.9 | -1.1 | no (one-shot < 8 s, synth loop used) |
| raw__music_hub.ogg | music | 0.46 | -1.8 | -26.1 | -26.1 | 0.8 | no (one-shot < 8 s, synth loop used) |
| raw__music_pharaonic.ogg | music | 1.31 | -0.8 | -23.9 | -21.5 | -0.2 | no (one-shot < 8 s, synth loop used) |
| raw__music_prehistoric.ogg | music | 0.72 | -0.8 | -19.0 | -17.4 | -4.0 | no (one-shot < 8 s, synth loop used) |
| raw__sfx_blip.ogg | sfx | 0.06 | -1.1 | -24.3 | -24.3 | 0.1 | yes |
| raw__sfx_click.ogg | sfx | 0.09 | -1.5 | -27.3 | -27.3 | 0.5 | yes |
| raw__sfx_clue.ogg | sfx | 0.09 | -0.8 | -29.2 | -29.2 | -0.2 | yes |
| raw__sfx_correct.ogg | sfx | 0.04 | -0.3 | None | None | 0.0 | yes |
| raw__sfx_footstep_concrete.ogg | sfx | 0.11 | -0.9 | -25.5 | -25.5 | -0.1 | yes |
| raw__sfx_footstep_grass.ogg | sfx | 0.69 | -1.1 | -25.4 | -25.4 | 0.1 | yes |
| raw__sfx_footstep_wood.ogg | sfx | 0.25 | -0.9 | -22.3 | -22.3 | -0.1 | yes |
| raw__sfx_gavel.ogg | sfx | 0.3 | -1.8 | -24.2 | -24.2 | 0.8 | yes |
| raw__sfx_objection.ogg | sfx | 0.31 | 0.0 | -20.5 | -20.5 | -1.0 | yes |
| raw__sfx_wrong.ogg | sfx | 0.03 | -1.9 | None | None | 0.0 | yes |
| sfx_blip.wav | sfx | 0.03 | -0.0 | None | None | 0.0 | no (raw/ override) |
| sfx_card.wav | sfx | 0.5 | -1.9 | -10.8 | -10.8 | -7.2 | yes |
| sfx_click.wav | sfx | 0.06 | -1.4 | -16.4 | -16.4 | -1.6 | no (raw/ override) |
| sfx_clue.wav | sfx | 0.45 | -1.9 | -10.7 | -10.7 | -7.3 | no (raw/ override) |
| sfx_correct.wav | sfx | 0.7 | -1.9 | -10.0 | -9.2 | -8.8 | no (raw/ override) |
| sfx_gavel.wav | sfx | 0.3 | -1.1 | -16.8 | -16.8 | -1.2 | no (raw/ override) |
| sfx_objection.wav | sfx | 0.5 | -0.1 | -6.1 | -6.1 | -11.9 | no (raw/ override) |
| sfx_page.wav | sfx | 0.22 | -1.6 | -10.9 | -10.9 | -7.1 | yes |
| sfx_portal.wav | sfx | 1.6 | -1.7 | -8.1 | -5.8 | -12.2 | yes |
| sfx_step.wav | sfx | 0.09 | -2.1 | -19.7 | -19.7 | 1.1 | yes |
| sfx_suction.wav | sfx | 1.8 | -0.5 | -9.1 | -6.9 | -11.1 | yes |
| sfx_whoosh.wav | sfx | 0.5 | -1.8 | -12.0 | -12.0 | -6.0 | yes |
| sfx_wrong.wav | sfx | 0.55 | -0.0 | -8.5 | -7.6 | -10.4 | no (raw/ override) |
| voice__intro__intro_01.ogg | voice | 7.72 | -0.0 | -16.6 | -12.5 | -1.0 | yes |
| voice__intro__intro_01b.ogg | voice | 7.52 | -0.1 | -14.3 | -9.3 | -1.7 | yes |
| voice__intro__intro_01c.ogg | voice | 4.08 | -1.9 | -16.1 | -12.1 | 0.1 | yes |
| voice__intro__intro_02.ogg | voice | 7.64 | -0.0 | -14.0 | -10.4 | -2.0 | yes |
| voice__intro__intro_03.ogg | voice | 5.92 | -0.0 | -14.8 | -11.0 | -1.2 | yes |
| voice__intro__intro_04.ogg | voice | 7.72 | -0.0 | -15.5 | -10.9 | -1.0 | yes |
| voice__intro__intro_05.ogg | voice | 5.36 | -0.9 | -15.2 | -10.8 | -0.8 | yes |
| voice__intro__intro_06.ogg | voice | 8.16 | 0.0 | -14.2 | -10.5 | -1.8 | yes |
| voice__intro__intro_07.ogg | voice | 6.96 | -0.0 | -13.3 | -7.7 | -2.7 | yes |
| voice__intro__intro_08.ogg | voice | 4.44 | -0.0 | -13.3 | -9.1 | -2.7 | yes |
| voice__npc__ayyub_f.ogg | voice | 1.72 | -0.0 | -15.1 | -11.3 | -1.0 | yes |
| voice__npc__ayyub_g1.ogg | voice | 5.52 | -0.0 | -15.1 | -9.6 | -1.0 | yes |
| voice__npc__bata_g1.ogg | voice | 5.56 | 0.0 | -14.4 | -10.8 | -1.6 | yes |
| voice__npc__bata_t.ogg | voice | 4.16 | 0.0 | -12.6 | -9.3 | -3.4 | yes |
| voice__npc__gaba_g1.ogg | voice | 3.56 | -0.0 | -12.0 | -9.0 | -4.0 | yes |
| voice__npc__gaba_t.ogg | voice | 3.76 | -0.0 | -12.8 | -9.4 | -3.2 | yes |
| voice__npc__hasan_f.ogg | voice | 1.76 | -1.3 | -12.0 | -10.4 | -4.0 | yes |
| voice__npc__hasan_g1.ogg | voice | 5.04 | -0.0 | -11.0 | -7.5 | -5.0 | yes |
| voice__npc__hori_g1.ogg | voice | 4.88 | 0.0 | -11.3 | -7.3 | -4.7 | yes |
| voice__npc__hori_t.ogg | voice | 4.64 | 0.0 | -9.6 | -7.8 | -6.4 | yes |
| voice__npc__kabo_g1.ogg | voice | 5.76 | -1.8 | -16.1 | -12.8 | 0.1 | yes |
| voice__npc__kabo_t.ogg | voice | 6.2 | 0.0 | -14.3 | -10.6 | -1.7 | yes |
| voice__npc__khenti_g1.ogg | voice | 9.04 | 0.0 | -11.6 | -6.1 | -4.4 | yes |
| voice__npc__khenti_t.ogg | voice | 6.28 | -0.6 | -13.7 | -11.2 | -2.3 | yes |
| voice__npc__meryt_g1.ogg | voice | 5.92 | 0.0 | -12.4 | -9.9 | -3.6 | yes |
| voice__npc__meryt_t.ogg | voice | 5.28 | -0.0 | -12.8 | -9.5 | -3.2 | yes |
| voice__npc__mimo_g1.ogg | voice | 3.68 | -0.4 | -10.0 | -5.6 | -6.0 | yes |
| voice__npc__mimo_t.ogg | voice | 3.2 | 0.0 | -9.5 | -7.4 | -6.5 | yes |
| voice__npc__nassim_f.ogg | voice | 1.92 | -0.0 | -16.6 | -11.9 | -1.0 | yes |
| voice__npc__nassim_g1.ogg | voice | 5.0 | -0.2 | -14.9 | -11.5 | -1.1 | yes |
| voice__npc__neferet_g1.ogg | voice | 6.16 | -0.0 | -13.7 | -9.0 | -2.3 | yes |
| voice__npc__neferet_t.ogg | voice | 4.12 | -1.4 | -12.8 | -9.2 | -3.2 | yes |
| voice__npc__oba_g1.ogg | voice | 6.24 | 0.0 | -12.0 | -8.2 | -4.0 | yes |
| voice__npc__oba_t.ogg | voice | 5.12 | -0.0 | -11.8 | -8.0 | -4.2 | yes |
| voice__npc__ptahmose_g1.ogg | voice | 5.2 | 0.0 | -13.3 | -10.1 | -2.7 | yes |
| voice__npc__ptahmose_t.ogg | voice | 5.6 | 0.0 | -13.3 | -8.1 | -2.7 | yes |
| voice__npc__qadi_ibrahim_f.ogg | voice | 3.48 | -0.0 | -12.5 | -9.2 | -3.5 | yes |
| voice__npc__qadi_ibrahim_g1.ogg | voice | 5.76 | 0.0 | -12.3 | -9.2 | -3.7 | yes |
| voice__npc__ramo_g1.ogg | voice | 4.36 | -0.6 | -13.2 | -9.7 | -2.8 | yes |
| voice__npc__ramo_t.ogg | voice | 4.24 | -2.3 | -16.5 | -12.1 | 0.5 | yes |
| voice__npc__senenmut_g1.ogg | voice | 11.88 | 0.0 | -13.2 | -7.8 | -2.8 | yes |
| voice__npc__senenmut_t.ogg | voice | 7.8 | 0.0 | -13.3 | -9.1 | -2.7 | yes |
| voice__npc__sosa_g1.ogg | voice | 4.44 | -2.3 | -13.0 | -9.3 | -3.0 | yes |
| voice__npc__sosa_t.ogg | voice | 5.36 | -2.1 | -14.2 | -11.1 | -1.8 | yes |
| voice__npc__tariq_f.ogg | voice | 3.48 | -1.2 | -16.2 | -14.1 | 0.2 | yes |
| voice__npc__tariq_g1.ogg | voice | 5.84 | -0.4 | -13.4 | -11.2 | -2.6 | yes |
| voice__npc__tita_g1.ogg | voice | 5.32 | -6.3 | -19.1 | -14.9 | 3.1 | yes |
| voice__npc__tita_t.ogg | voice | 4.04 | -2.9 | -16.5 | -11.4 | 0.5 | yes |
| voice__npc__umm_hamdan_f.ogg | voice | 3.28 | -0.0 | -12.2 | -9.1 | -3.8 | yes |
| voice__npc__umm_hamdan_g1.ogg | voice | 7.52 | -0.2 | -12.6 | -9.1 | -3.4 | yes |
| voice__tutorial__tutorial_accuse.ogg | voice | 5.36 | -0.0 | -14.1 | -9.6 | -1.9 | yes |
| voice__tutorial__tutorial_board.ogg | voice | 4.92 | -0.0 | -14.3 | -11.0 | -1.7 | yes |
| voice__tutorial__tutorial_clue.ogg | voice | 5.24 | -0.1 | -15.7 | -11.6 | -0.9 | yes |
| voice__tutorial__tutorial_confront.ogg | voice | 3.92 | -1.3 | -16.2 | -13.4 | 0.2 | yes |
| voice__tutorial__tutorial_move.ogg | voice | 3.96 | -0.0 | -14.5 | -11.2 | -1.5 | yes |
| voice__tutorial__tutorial_talk.ogg | voice | 5.88 | 0.0 | -12.9 | -9.1 | -3.1 | yes |
| voice__voice_02900b5abd.wav | voice | 31.8 | -0.0 | -14.1 | -8.7 | -1.9 | yes |
| voice__voice_0320afd113.wav | voice | 4.44 | -1.3 | -13.5 | -11.4 | -2.5 | yes |
| voice__voice_04cbbdaa55.wav | voice | 5.77 | -2.2 | -16.6 | -10.5 | 0.6 | yes |
| voice__voice_12db0319f9.wav | voice | 8.24 | -1.2 | -11.5 | -8.1 | -4.5 | yes |
| voice__voice_15294cdbf0.wav | voice | 10.9 | -0.0 | -12.0 | -8.5 | -4.0 | yes |
| voice__voice_160b21855b.wav | voice | 9.76 | -1.3 | -14.1 | -11.0 | -1.9 | yes |
| voice__voice_230586f908.wav | voice | 12.89 | -3.5 | -16.6 | -13.4 | 0.6 | yes |
| voice__voice_290a78c949.wav | voice | 10.88 | -1.8 | -13.0 | -9.2 | -3.0 | yes |
| voice__voice_2bc2a4e34f.wav | voice | 8.52 | -2.4 | -14.4 | -11.0 | -1.6 | yes |
| voice__voice_2fd9b54736.wav | voice | 10.41 | -1.9 | -14.8 | -10.4 | -1.2 | yes |
| voice__voice_341dc1d208.wav | voice | 12.6 | -1.9 | -14.3 | -9.3 | -1.7 | yes |
| voice__voice_404343f7e9.wav | voice | 8.24 | -1.3 | -15.0 | -10.7 | -1.0 | yes |
| voice__voice_46cae9229d.wav | voice | 9.33 | -1.9 | -15.8 | -11.4 | -0.2 | yes |
| voice__voice_4b48ed49b0.wav | voice | 25.42 | -0.1 | -13.4 | -8.9 | -2.6 | yes |
| voice__voice_4cdc3b573e.wav | voice | 24.05 | -1.7 | -15.6 | -11.3 | -0.4 | yes |
| voice__voice_5eddffa3a3.wav | voice | 11.93 | -3.3 | -18.1 | -15.3 | 2.1 | yes |
| voice__voice_62611d8401.wav | voice | 10.01 | -1.3 | -13.6 | -9.7 | -2.4 | yes |
| voice__voice_628ec58899.wav | voice | 5.28 | -1.2 | -13.8 | -10.6 | -2.2 | yes |
| voice__voice_64e7f1752f.wav | voice | 7.45 | -0.8 | -10.6 | -7.2 | -5.4 | yes |
| voice__voice_6918da4041.wav | voice | 20.85 | -1.0 | -12.8 | -9.6 | -3.2 | yes |
| voice__voice_69276afb99.wav | voice | 9.65 | -1.9 | -13.0 | -9.5 | -3.0 | yes |
| voice__voice_69f0b32959.wav | voice | 28.66 | 0.0 | -13.9 | -9.3 | -2.1 | yes |
| voice__voice_739bc9d0e5.wav | voice | 9.53 | -1.2 | -12.3 | -7.6 | -3.7 | yes |
| voice__voice_747ca9418a.wav | voice | 13.09 | -1.2 | -13.1 | -8.5 | -2.9 | yes |
| voice__voice_808c6e49e9.wav | voice | 9.12 | -1.6 | -14.4 | -11.3 | -1.6 | yes |
| voice__voice_80b023fd2b.wav | voice | 4.89 | -2.0 | -13.0 | -9.7 | -3.0 | yes |
| voice__voice_84a904a27e.wav | voice | 6.89 | -4.2 | -17.6 | -14.5 | 1.6 | yes |
| voice__voice_884f623b9c.wav | voice | 10.81 | -1.1 | -12.9 | -7.4 | -3.1 | yes |
| voice__voice_9803e9a3d3.wav | voice | 7.12 | -1.3 | -14.4 | -11.2 | -1.6 | yes |
| voice__voice_9fe631369c.wav | voice | 12.33 | -1.0 | -14.5 | -10.5 | -1.5 | yes |
| voice__voice_a2c3ece0a7.wav | voice | 9.61 | -0.0 | -12.8 | -9.0 | -3.2 | yes |
| voice__voice_a36a81a0f6.wav | voice | 5.6 | -1.9 | -13.6 | -10.3 | -2.4 | yes |
| voice__voice_a4bfea3bbe.wav | voice | 10.69 | -0.3 | -12.4 | -8.9 | -3.6 | yes |
| voice__voice_a67653c733.wav | voice | 6.97 | -1.2 | -11.9 | -8.4 | -4.1 | yes |
| voice__voice_aa4ec31b9c.wav | voice | 8.89 | -1.7 | -12.7 | -10.3 | -3.3 | yes |
| voice__voice_aea81672e9.wav | voice | 9.89 | -1.3 | -13.3 | -10.1 | -2.7 | yes |
| voice__voice_b25c730879.wav | voice | 10.01 | -1.5 | -15.1 | -11.9 | -0.9 | yes |
| voice__voice_c31532bfc7.wav | voice | 11.25 | -1.3 | -12.1 | -7.7 | -3.9 | yes |
| voice__voice_c76b0ded4a.wav | voice | 8.56 | -1.3 | -13.2 | -9.1 | -2.8 | yes |
| voice__voice_d240e0ee08.wav | voice | 6.73 | -1.1 | -11.1 | -7.7 | -4.9 | yes |
| voice__voice_d8faa104e8.wav | voice | 13.4 | -1.4 | -13.2 | -9.4 | -2.8 | yes |
| voice__voice_e0cc7f3aac.wav | voice | 7.6 | -1.7 | -12.8 | -9.2 | -3.2 | yes |
| voice__voice_fb597f5591.wav | voice | 24.75 | -0.0 | -13.2 | -9.1 | -2.8 | yes |
| voice__voice_ffd92bb579.wav | voice | 8.03 | -0.0 | -12.5 | -9.0 | -3.5 | yes |
