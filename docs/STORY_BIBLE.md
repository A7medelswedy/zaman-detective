# STORY BIBLE — Zaman Detective (محقق الزمن)

V19 (story updated 8 Dec; the case audit in section 8 is from V16.4). One page of story truth that all content (eras YAML, meta.yaml, voices, bank, video) must agree with.
Sources: docs/archive/DESIGN_V2.md (meta-plot, law), docs/archive/VISION_V2.md (brief), content/eras/*.yaml (cases), content/meta/meta.yaml (acts, finale, endings).
Rule that never bends: **code owns the truth** (who did it, what is proven, which ending); the LLM only voices it.

## 1. Premise
**Opening (V19, `game/scripts/ui/intro_tour.gd`, lines `intro_v19_01..05`):** a clay tablet (no longer a gold mask). A hooded figure writes one glowing ink line on it with a stylus, a jagged portal crack opens, and the player falls in.
Lines: «في الأرشيف، الورق مش بيتحرق. الورق بيتعدّل.» / «حبر لسه مبلول على وثيقة عمرها ألف سنة.» / «اللي كتبها مش عايز يسرق حاجة... عايز يغيّر حاجة.» / «البوابة اتشقّت، والأمين مالحقش يوقفه.» / «وانت وقعت في النص.»

A student from Cairo 2026 falls through a broken time portal into **غرفة الساعة** (the Clock Room) under an old archive.
Its keeper, **أمين الأرشيف**, tells them someone is crossing time on purpose and leaving one forged source in each era.
Every forgery left a small, very human crime behind it. Solve the crime, and a portal fragment comes back.
Three eras: the prehistoric Nile valley, Pharaonic Egypt at the pyramid works, Fatimid Cairo.

## 2. Stakes
- **Personal:** the player can only go home if all three fragments are recovered (`fragments_needed: 3`).
- **Local:** in each era a real person pays for the lie: a freezing tribe, a temple servant facing Pharaoh's court, a widow about to lose her house.
- **Big:** if the Forger's sources stand, the recorded past becomes the convenient one. Whoever writes it down owns it.

## 3. The antagonist: المزوّر (the Forger)
- **Who:** the Archivist's former apprentice. Never seen until the finale, and known only by traces (meta.yaml `acts[].trace`):
  a metal-chisel mark on a stone-age fire stone, ink carrying a title 1000 years early, paper with a watermark centuries too new.
- **Traces are found by hand (V19):** one object near the start of each era: `o_forger_sand` (prehistoric, clue `c_forger_mark`), `o_forger_papyrus` (pharaonic, `c_forger_ink`), `o_forger_seal` (Fatimid, `c_forger_seal`).
  Each clue is a `red_herring` for the local case (it proves nothing about the local crime), and each text ends with the question «مين محتاج التزوير ده؟». The notebook shows «آثار المزوّر (n/3)» and the hub shows the same count.
- **Motive (morally grey):** he watched history lose the small people, so he started writing them in. His forgeries were meant to protect someone.
  In the finale he admits his own blind spot: his Cairo deed was about to evict a widow (the Fatimid case).
- **Tell:** each forgery is anachronistic, and that is exactly what a time traveller can spot and a local cannot.
- **The Archivist's secret:** he knew his apprentice was the Forger. In the hub after each era he slips and names a detail the player never told him:
  the metal chisel (after act 1), the small line on the papyrus edge written from the left plus «أنا عارف مين كان بيحب يكتب بالطريقة دي» (after act 2), and the watermark «تحت الختم بالظبط» (after act 3). The player can catch this in the finale, and then he confesses.

## 4. What the player wants
1. Go home (fragments).
2. Find out who is editing history (traces).
3. Through the cases, a third want grows out of the second: be fair to the people they meet. The inner voice carries this shift
   from a sarcastic 2026 outsider ("عندنا في ٢٠٢٦ النار بزرار") to someone who cares ("المهم إني عارف الفرق").

## 5. Through-line across eras
- **The thread:** each era is one stitch of the same edit, and the three traces line up into one signature (finale gate: `fragments==3 and traces==3`).
- **The theme:** who gets to write the record, and whether a merciful lie is still a lie. Every case asks it at a small scale before the finale asks it at full scale:
  - Prehistoric: a mother lied to save her son. Is the tribe's custom of mercy right?
  - Pharaonic: a servant stole to pay a brother's debt, and the man above her paid for it. Who is guilty, the hand or the purse?
  - Fatimid: a scribe forged a deed for money. Here writing itself is the weapon, and the widow is the victim.
- **Echoes (butterfly):** the prehistoric verdict decides whether a fire legend of mercy survives (`prehistoric:taught_fire` / `shamed_culprit`, `echo:fire_legend`).
  V19 makes one echo mechanical: solving the prehistoric case keeps the fire alive (`prehistoric:taught_fire`, emitted in `accuse.gd`), and the pharaonic echo hook gives Meryt +2 trust.
  Meryt's testimony clue `c_meryt_testimony` requires `trust>=2` (be polite to her, or arrive with the legend), and the validator proves this trust-gated clue is reachable. A toast appears when an echo from an earlier era shows up.
  The pharaonic outcome carries into later world changes. Fatimid `world_changes` show the market family the verdict cleared or condemned.
  Mercy flags feed the finale (`mercy.weights`): `taught_fire` and `echo:fire_legend` +1, a shamed culprit or a missed deadline -1,
  a mercy sentence +1 (`pharaonic:asked_mercy`, `fatimid:asked_mercy`), and +1 per solved side case or answered people's question (`prefix_weights` `side_`).
- **Sentencing decisions (V19, `mercy.decisions`):** on the main-case end card of the pharaonic case (Neferet stole to pay her brother's debt) and the Fatimid case
  (Ayyub the scribe forged the deed for Tariq's commission) the player asks for mercy or for the full penalty. Each choice shows its own result line.
- **Memory:** the player keeps their notebook and memories, and locals sometimes remember them.

## 6. Three emotional beats per era
| Era | Beat 1 (arrival) | Beat 2 (turn) | Beat 3 (resolution) |
|---|---|---|---|
| Prehistoric: "حجر النار المختفي" | Wonder and cold: no walls and no charger, just river, fire and sky. The tribe is scared of the night. | Herbs + soot: the "thief" is a mother. Tita's line "الكهف بارد... محدش بيدخله" flips meaning, because she warmed that cave for her sick son. | Mercy or shame. The council can forgive by custom (`l_hunger_right`), and that choice becomes a legend. First fragment, first trace (chisel mark). |
| Pharaonic: "البردية المسروقة" | Awe: the pyramid works and written power. The inner voice: "أهرامات بتتبني قدامي بجد!" | The lamps were never lit: the oil and the rota break both the priest's and Neferet's alibis. Then the steward's seal shows a richer hand behind her. | The trial under Maat. Neferet stole to pay a debt. In the chain case Khenti's neglect turns out to have been paid for ("التقصير ده كان مدفوع الأجر"). Trace: ink from the future. |
| Fatimid: "صك الوقف المزور" | Familiar and strange: "the same Cairo, 1000 years younger". A widow could lose her home to a piece of paper. | The ink, the original deed and the scribe's distinctive "م" point at Ayyub, and the watermark is the Forger's own paper. | Defending the widow against Tariq's counter-suit: his "evidence" is the market red herrings, and they are inadmissible. Trace three makes one signature. |
| Finale: Clock Room | The Archivist: "المزوّر... كان تلميذي". The player confronts him: what links the three traces? (correct: he knew details nobody told him). He confesses his silence was "كدبة رابعة". | The Forger's mirror line, built from the player's flags (`finale.mirrors`). The Forger's question: "لو كذبة واحدة بتنقذ ألف ناس، تفضل تقولها؟" Then he admits he carved the fire-stone mark for the mother, and that his Cairo deed nearly evicted a widow. | The choice (section 7). |

## 7. The ending (deterministic, meta.yaml `finale`, `endings`)
The finale runs in steps, all decided by code: scene (hub lines) → confront the Archivist (`finale.link_question`, pick the detail that links the three traces; only `archivist_knew` is correct, a wrong pick sends the player back to the notebook) → the Forger's mirror line (first matching flag: `taught_fire`, `shamed_culprit`, or default, plus a line if deadlines were missed) → the choices, each with a consequence preview; a locked choice shows why → ending card + the closing line «الحقيقة مش اللي مكتوب. الحقيقة اللي حد يقدر يشوفه بنفسه.»
- **حارس الزمن (Keeper):** expose the Forger. The records go back to how they were, flaws and all, and the room lights up. "حتى لو الحقيقة وجعت، كانت حقيقتنا."
- **الشاهد (Witness):** only with mercy ≥ 1 (forgive in a case or solve a side case); while locked it shows «مقفولة: محتاج رحمة 1 على الأقل...». Let one truth-preserving forgery stand in exchange for the Archivist's confession. Bittersweet: "كلنا بنختار إيه نحكيه وإيه نسكت عنه."
- Both end with verified history lines. Every case end card carries a sourced history note.

## 7b. Case presentation (V19)
- Side riddles are now called «أسئلة الناس». The HUD shows «قضايا العصر d/n», and an in-world board «لوحة القضايا» stands at the start of each era.
- The end card adds a score line (clues x/y, lies broken a/b, mercy, the clock), a line to share, and a detective rank of 1-3 stars computed by code
  (`end_card.gd` `rank_text`: one star, plus one for all key clues, plus one for all lies broken; titles محقق تحت التمرين / محقق شاطر / محقق الزمن).

## 8. Case craft audit (V16.4)
Criteria: (A) at least one clue **combination** that feels clever, (B) **two fair red herrings** (they point at a named innocent and are explained later), (C) a **reveal that recontextualises** an earlier line.

| Case | A: combination aha | B: fair red herrings | C: recontextualised line | Verdict |
|---|---|---|---|---|
| Prehistoric main | **Fixed:** `c_herbs` + `c_cave_soot` unlock `c_sosa_herbs` (the herbs only work boiled on a fire, and someone lit a fire in the cave). Loophole pairs remain (Sosa + custom, sticks + admission). | **Fixed:** `c_herbs` now points at Sosa and is cleared by `c_sosa_herbs`. `c_charm` carries Oba's spear mark and is cleared by `c_oba_confession`. Oba, Ramo and Kabo are also suspicious innocents. | **Fixed:** Tita says "الكهف بارد... محدش بيدخله" in the bank and in court statement `s1_alibi`. The soot and herbs turn it into "she warmed it for her son". | Was the weakest. Now meets A, B and C. |
| Pharaonic main | `c_lamp_oil` + `c_khenti_rota` (`l_priest_neglect`). Dice lead to footprints, Meryt leads to the manifest. | `c_hori_gold` and `c_jar`. Hori lies about a bribe but is innocent of the theft. | Khenti's "I checked the lamps myself" flips after the oil. The chain case re-reads his neglect as paid. | Meets A, B and C. |
| Fatimid main | `c_ink_modern` + `c_original_deed` (`l_ink_anachronism`). The deed copy + the scroll prove the handwriting. | `c_spice_stamp` and `c_coin_clip` come back as Tariq's fake evidence in the defense trial. | Nassim's "I reported it straight away" is re-read in the chain case. | Meets A, B and C. Best herring design. |
| Side cases (6) | Each has a gated pair (for example `c_drag_marks` → `c_unfinished_hides`, `c_sledge_tracks` → `c_hidden_blocks`, `c_body_court` → `c_market_knife`). | Each has one explicit herring plus one suspicious innocent cleared by a loophole (Tita, Hori, Tariq). | The chain cases link back to the main case (`c_buyer_same`, the Fatimid papers and the knife flashback). | Fine for side size. Not changed (freeze). |

**Changed in V16.4 (small, data-only):**
- `content/eras/prehistoric.yaml`: herring texts rewritten, new clue `c_sosa_herbs` (17 of the 18 allowed), it was added to `e_false_alibi`, and the trial gained `max_strikes` and two Tita `statements`.
- Bank: one Tita smalltalk line. Both trial blocks were checked identical before the duplicate copies were removed from `pharaonic.yaml` (`statements`) and `fatimid.yaml` (`defense_trial`). The compiled JSON is unchanged because YAML already kept only the second copy.

**Intro and finale text:** the Clock Room intro (`game/scripts/ui/clock_room_intro.gd`) now uses the same name as meta.yaml (أمين الأرشيف, not "الأرشيفي") and states the stakes and the Forger in 6 short lines. The finale gained one Forger line that ties case 1 to his motive and admits the Fatimid harm. The voiced finale lines were left untouched.

**Safety:** the validator passes on all 3 eras, solvability is proved by `solve()` (prehistoric `solution_path` 31 steps), and both the conventional and loophole paths are checked. GUT has the playthrough tests, and pytest has `test_prehistoric_aha_v164`.

## 9. Known gaps (honest)
- Fixed in V19: the three traces are now findable objects in every era (`o_forger_sand`, `o_forger_papyrus`, `o_forger_seal`).
- The Pharaonic `flashbacks` (`f_phar_basket`) do not connect to any case.
- The V19 intro lines, the Archivist confrontation, the mirror lines and the new finale line have no recorded voice (subtitles only) unless a later pass records them.
- The Fatimid main trial has no `statements` of its own. Its `defense_trial` carries the cross-examination.
