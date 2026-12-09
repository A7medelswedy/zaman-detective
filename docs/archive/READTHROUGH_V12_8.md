# V12.8 whole-game Arabic read-through

Date: 2026-12-05. Scope: every player-visible Arabic string in the era YAML, meta, items, the offline bank, and `inner_voice.gd`.

**Not run in this session:** Bash was denied, so I could not run the validator, `build_content.py`, `lint_dialogue.py` or `scan_arabic.py`. All edits change text values only (no ids, keys, keywords or case data). They still need to be built and checked. **The compiled `game/data/eras/*.json` and `game/data/meta.json` are stale until `build_content.py` runs.**

## Lines read (Arabic-bearing lines, approximate)
| File | Lines |
|---|---|
| content/eras/prehistoric.yaml | ~210 |
| content/eras/pharaonic.yaml | ~270 |
| content/eras/fatimid.yaml | ~300 |
| content/meta/meta.yaml | ~40 |
| content/items/*.yaml (4 files) | ~60 |
| game/data/offline/prehistoric.json (npcs, prefix, locked, fact_lines, exhausted) | ~300 |
| game/data/offline/pharaonic.json | ~300 |
| game/data/offline/fatimid.json | ~260 |
| game/scripts/ui/inner_voice.gd | ~25 |

## Changes (24)
| File | Old -> New | Reason |
|---|---|---|
| prehistoric.yaml f_kabo_count | «كبو بيعدّ» -> «كابو بيعدّ» | Name typo: the elder is «كابو» everywhere else |
| prehistoric.yaml c_kabo_count | «كبو: عديت» -> «كابو: عديت» | Same |
| prehistoric.yaml side npc name | «كبو كبير القبيلة» -> «كابو كبير القبيلة» | Same |
| prehistoric.yaml chain premise | «والحبال متقصومة» -> «مقصوصة» | Non-word; matches the object name «الحبال المقصوصة» |
| prehistoric.yaml f_store_gone | «متقصومة» -> «مقصوصة» | Same |
| prehistoric.yaml c_empty_rack | «متقصومة بحدّة» -> «مقصوصة بحدّة» | Same |
| prehistoric.yaml p_pre_exile | «يترى» -> «يا ترى» | Typo |
| pharaonic.yaml p_phar_letter | «الأسبوع ده ... على قول الفورمان» -> «الأيام دي ... على قول رئيس العمال» | English loanword «فورمان» in an ancient era. Egypt had a 10-day week |
| pharaonic.yaml p_phar_omen | «جدول المقبرة» -> «جدار المقبرة» | Typo (a crow perched on the tomb "table") |
| pharaonic.yaml f_phar_basket | «بطة واقف» -> «باتا واقف» | Name typo (the boy is Bata) |
| pharaonic.yaml p_phar_tura title + text | «طره» -> «طرّة» (x2) | Spelling made consistent with the rest of the file |
| pharaonic.yaml c_old_tools | «متستخدمتش» -> «ما اتستخدمتش» | Spelling |
| fatimid.yaml main premise | «ومطالبٌ بإخراج» -> «ويطالب بإخراج» | Broken grammar in the first Fatimid paragraph |
| fatimid.yaml c_manifest_paper | «مسجّل بيانصرف» -> «مسجّل أنه انصرف» | Broken word |
| fatimid.yaml court inadmissible (x2) | «قاضي الأحوال» -> «القاضي» | Modern term (personal-status courts) |
| fatimid.yaml side npc hasan persona | «القروش» -> «الدراهم» | «قرش» is an Ottoman-era coin, anachronistic in 969 |
| fatimid.yaml l_tariq_shop | «بطوّف البضاعة» -> «برصّ البضاعة» | Unclear word |
| fatimid.yaml history_note | «المساجد والمدارس والمستشفيات» -> «المساجد والبيمارستانات (المستشفيات)» | Madrasas reached Egypt under the Ayyubids, after the Fatimids |
| fatimid.yaml p_fat_deed_draft | «الصك المطلع» -> «الصك المقدَّم للقاضي» | Unclear word |
| items/prehistoric.yaml it_guard_stick_notch | «عود حراسة مكسور / اتكسر من طرفه» -> «عود حراسة سليم / عود الليلة دي لسه سليم... يعني محدش استلم الحراسة» | Contradicted clue c_guard_sticks («لسه سليم») |
| items/prehistoric.yaml it_footprint_cast | «قدم كبيرة ومش من القبيلة» -> «قدم صغيرة، ماشية من النهر ناحية الكهف» | Contradicted c_footprints (small prints, Tita) |
| items/prehistoric.yaml it_totem_charm | «تميمة طين» -> «تميمة عضم» (name_en Clay -> Bone charm) | Contradicted the c_charm object («تميمة عضم») |
| items/pharaonic.yaml it_sand_cast / it_gold_ring_bit / it_quarry_ostracon / it_sealed_jar | «صندل كتان معبد» -> «صندل صغير عليه طين المعبد الأحمر»; «مرتب كاتب» -> «أجر رئيس عمال»; «أوستراكون» -> «شقفة حساب المحجر»; «برطمان مختوم» -> «جرّة بعلامة الكهنة» (desc changed to match) | Each contradicted its clue (the gold is Hori's, the jar is broken). «أوستراكون» is Greek and «برطمان» is a much later word |
| items/common.yaml tool_ring_truth | «يأيدها» -> «يأيّدها» | Spelling |
| offline/prehistoric.json mimo ask_about_object | «الكبار يقولون للقبيلة» -> «ده سمك القبيلة كلها» | Sentence did not make sense |

Reverted on purpose: the typos in fact texts `f_nassim_pressured` («لإغلاق عيني» should be «عينيه») and `f_qadi_pressured` («تجار النافذين»). `backend/eval/final_truthgate_in.jsonl` matches these exact strings for literal leak detection, so changing them would silently change the published guard numbers. Fix them together with a re-run of the eval.

## Seen, not fixed
1. **The Fatimid chain case «دم في مجلس الحكم» is a murder** (body, «سكينة ملطخة»). CLAUDE.md §6 limits mysteries to theft, disappearance, sabotage, forgery or fraud, with no gore. Fixing it means changing case data, so it needs the lead's decision.
2. **inner_voice.gd (Instinct's area, report only):** the Fatimid solved line «الزعفران رجع لصاحبه. التاجر دعا لي» describes a saffron case that does not exist (the case is the waqf deed). «التاجر %s اكتشف» is wrong when the culprit is Ayyub the scribe. Lines like «%s اتفضح / ماقدرش يكمل كدبه» use the masculine form for the female culprits Tita and Neferet. «سوق الفسطاط» should probably be «سوق القاهرة». Suggested replacement: «بيت أم حمدان رجع لها، وهي دعت لي. قطعة تالتة... البوابة بتكمل.»
3. Fatimid echo texts use «فرعوني / الفراعنة» (lines ~885, 896, 922) while «فرعون» is in the Fatimid `forbidden_concepts`. This is historically fine (medieval writers used the word), but it is inconsistent with the list. Either drop «فرعون» from the list or reword.
4. History needing a source check: the prehistoric chain `real_history` says «مجتمعات الصيد والجمع في العصر الحجري الحديث المبكر (حوالي ٧٠٠٠ ق.م.)». In Egypt 7000 BC is pre-Neolithic, and obsidian exchange is documented in the Levant, not the Nile at that date. The pharaonic chain claim «الغرفة الغربية ... كانت بتخص القرابين» has no source. Both need a web check (this session had no budget for it).
5. Tariq says «ميراث أبي» in the offline bank but «ورثته من جدي» in the YAML lie and court lines. This is not strictly a contradiction, so I left it.
6. Mild anachronisms left alone: «ورشة» (prehistoric, Ramo, several places), «دفتر الورديات» (pharaonic), and «كتابة» in the prehistoric paper p_pre_tally (it is narration that explains there was no writing yet). The prehistoric quiz distractors «سيارات / ناطحات سحاب / آلات كهربائية» are deliberate jokes on the end card.
7. Prehistoric offline lines are simple Fusha («قلت لك كل شيء. اتركني الآن.») rather than colloquial. This is consistent across the whole bank and looks intended, so I left it.
8. meta.yaml choice «اتركله كذبة واحدة تحفظ حقيقة، مقابل اعتراف الأمين» is hard to parse at a decision moment (see pacing). I did not change it because it is a finale line the owner may have approved.

## Pacing notes
- **First two minutes are tight:** the archivist gives 2 short lines, then the arrival inner voice («ولا شاحن... النار بزرار») lands the joke and the era contrast in one breath. The premise is 2 sentences with a clear stake («لازم الحجر يرجع قبل الليل»). Keep it.
- The first objective depends on the premise. The «حجر النار» = flint-for-fire idea may not be obvious to a 2026 player. One clause in the premise («الحجر اللي بيولّع النار») would help, but the premise is already clear enough to start.
- The prehistoric NPC openings are short and in character (Oba threatens, Tita whispers, Mimo is curious). Good for a demo. Tita's smalltalk volunteers «الكهف بارد... ليه بتسأل عن الكهف؟», which is a nice early hook.
- **Finale:** 2 archivist lines plus 2 forger lines, and forger line 2 runs 3 sentences. This is acceptable, but the second option «اتركله كذبة واحدة تحفظ حقيقة، مقابل اعتراف الأمين» is the weakest line in the game: two abstract clauses at the decision point. Suggest «سيبله الكذبة اللي بتحمي الأم، والأمين يعترف بدوره».
- The ending cards are short and land well («كانت حقيقتنا» / «المهم إني عارف الفرق»). The two history facts on each card are correct (hieroglyphs c. 3200 BC; Dar al-Hikma 395 AH / 1005 AD).
- The Fatimid arrival line («الجمال والحمير بدل العربيات») and the solved line that recaps all three eras give the finale a good run-up. No changes needed.
