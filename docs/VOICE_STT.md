# Voice clip speech-to-text check (V17.2)

`python tools/gen_free_audio.py stt --model small` transcribes every clip that `tools/gen_free_audio.py voice` generated (faster-whisper, CPU int8, language ar) and compares it with the intended line after Arabic normalisation (diacritics, alef/ya/ta-marbuta forms, punctuation). Pass: similarity >= 0.6 and no extra speech (a TTS that reads its own instructions aloud).

Result: 19/19 pass.

| clip | voice | secs | LUFS | score | ok | heard |
|---|---|---|---|---|---|---|
| voice/npc/ayyub_t.ogg | ayyub | 5.44 | -16.7 | 0.92 | yes | البينا على من الدعا  لو معك دليل  روح به للقاضي |
| voice/npc/hasan_t.ogg | hasan | 4.95 | -16.4 | 0.93 | yes | هون عليك صاحبي  البحر نفسه ما بيزعائش كده |
| voice/npc/nassim_t.ogg | nassim | 5.3 | -16.2 | 0.91 | yes | التهديد غشف الكلام  والمحتاس بما يخفش من رشاش |
| voice/npc/qadi_ibrahim_t.ogg | qadi_ibrahim | 6.81 | -16.4 | 0.98 | yes | من هدد في مجلس القضاء أخرى منه  احفظ لسانك |
| voice/npc/tariq_t.ogg | tariq | 6.01 | -16.0 | 0.97 | yes | أعوز بالله من البهتان  القاضي بنا يا أخي  والكلام العالي ما يخوفش تاجر |
| voice/npc/umm_hamdan_t.ogg | umm_hamdan | 5.8 | -16.5 | 0.95 | yes | أنا ست في حميت الشرح وما بخافش من الزعيق  اتكلم بأدب |
| voice/voice_12afec7337.ogg | archivist | 17.52 | -16.1 | 0.92 | yes | جزء البواب الأول رجع  وإل علامة للايتها  غريبة مش كده؟  امسك الخيط  ال |
| voice/voice_1ddddc4153.ogg | archivist | 9.93 | -16.3 | 0.97 | yes | الناس هناك بتجدب لأسببها  كلمهم إفحص المكان ومسك الكدبة بالدليل |
| voice/voice_2917c3e3fe.ogg | narrator | 20.63 | -16.0 | 0.82 | yes | حوالي 7000 سنة قبل الملاد  كانت مجتمعة واد النيل بتعيش على الصيد وصد ا |
| voice/voice_2d3b536353.ogg | archivist | 8.01 | -16.2 | 0.85 | yes | إسها يمحاء  دي غرفة الساعة  والبواب اللي واعتك هنا  اتكصرت |
| voice/voice_60bd8377c8.ogg | inner_voice | 9.35 | -16.0 | 0.92 | yes | من شوية كنت معنى سبت كسر سوان  ودلوقتي أهر مر بتدبني قدامي  بجد  ركز ي |
| voice/voice_7029fac969.ogg | archivist | 10.84 | -16.0 | 0.95 | yes | في حد بيعد في الزمن  قاصد  وبسيب في كل عصر ورق أو علامة  مظورة |
| voice/voice_7eb553d686.ogg | archivist | 8.94 | -16.1 | 0.95 | yes | كل تزويرة سابد جاريمة صغيرة وراها  حل الجاريمة ترجع حتى من البوابة |
| voice/voice_d55d56904d.ogg | archivist | 9.42 | -16.1 | 0.98 | yes | الأول محطة ودي النيل قبل التاريخ  حجر النار اختفى والبرد داخل على القب |
| voice/voice_ea14e377b7.ogg | inner_voice | 11.51 | -16.0 | 0.95 | yes | لتحلد  في الحجري الدليل كان سودع على حتة كهف  وفي الفرعوني حبر  وهنا و |
| voice/voice_f2de0a105d.ogg | archivist | 6.26 | -16.0 | 0.96 | yes | وزكرياتك بتفضل معاك من عصر العصر  يلا بينا |
| voice/voice_fc3141966d.ogg | forger | 16.69 | -16.1 | 0.95 | yes | علمت الإزميل على حجر النار أنا لنحتها  عشان الأبيلا تفتكر الأم اللي دف |
| voice/voice_fd879490ff.ogg | narrator | 26.55 | -16.1 | 0.9 | yes | في العصر الفاطمي كانت قاهرة المعزية بركزاً للتجاوضة والعلم  نظام الأوق |
| voice/voice_fde9e9b12a.ogg | inner_voice | 16.07 | -16.0 | 0.93 | yes | طبانا دلوقتي في زمن مافيش في بيوت ولحطان ولشاحن  الدنيا كلها نهر ونر و |
