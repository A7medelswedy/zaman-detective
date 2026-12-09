# V2 cases: content, real-history anchors, sources, and where AI is used

Status labels: **verified** means a named source was opened and agrees with the note. **to verify** means it is still written from memory and must be checked before delivery.

| Era | Case id | Kind | Crime (fiction) | Real-history anchor | Status |
|---|---|---|---|---|---|
| Prehistoric | prehistoric_main | main | stolen fire stone | Nile valley life ~7000 years ago | from original project |
| Prehistoric | prehistoric_moved_marker | side | solstice marker stone moved to delay the gathering | Nabta Playa megaliths, ~7000 years ago, aligned to summer solstice sunrise | verified (Nature 1998; Scientific American) |
| Pharaonic | pharaonic_main | main | stolen royal tablet | original project | from original project |
| Pharaonic | pharaonic_tura_short | side | falsified stone count, diverted white limestone | Merer's logbook, Wadi al-Jarf, found 2013 | verified (IFAO; Smithsonian; Wikipedia Diary of Merer) |
| Fatimid | fatimid_main | main | forged waqf deed | original project | from original project |
| Fatimid | fatimid_short_weights | side | marked weights swapped for light ones | The muhtasib inspected markets, weights and prices; he did not take oaths | verified (islam.museum/en/job/muhtasib, MIT thesis on al-Qahira commerce) |

## Sources opened so far
- Nabta Playa: https://www.nature.com/articles/33131 ; https://www.scientificamerican.com/article/ancient-alignments/ ; https://journals.pan.pl/Content/129859/PDF/5_ACADEMIA_EN_1_1_2004_Schild_The_Megaliths.pdf
- Merer: https://www.ifao.egnet.net/publications/catalogue/MIFAO/136/ ; https://www.smithsonianmag.com/history/ancient-egypt-shipping-mining-farming-economy-pyramids-180956619/
- Muhtasib: https://islam.museum/en/job/muhtasib/ ; http://dspace.mit.edu/bitstream/handle/1721.1/37161/08003054-MIT.pdf

## Rules for adding a case
1. Pick a real anchor (event, institution, find). Write the source URL here first.
2. Write the case in the era yaml under `extra_cases`. Fiction is the crime and the suspects. The anchor is only background and `history_note`.
3. Run `python3 tools/validator.py content/eras/<era>.yaml`, then `python3 tools/build_content.py`.
4. Place new objects (`view` and `object_cells`) and check them in a screenshot with the QA hooks.
5. Update this table, `docs/ARCHITECTURE.md` section 4b, and the proposal text.

## Where AI is used in V2, and why (kept in sync as features land)
| Part | AI? | Why |
|---|---|---|
| Truth: lies, clues, accusation, trial outcome | No, code and data | Fair, solvable, testable puzzle. The validator proves solvability. |
| NPC wording (what a character says) | Yes, LLM (local fine-tuned model, cloud model, offline bank as fallback) | Free text in Egyptian Arabic, in character, era-bounded. |
| Guards on every reply | No, code | Reject era leaks, locked-fact leaks, prompt injection, other characters' lies. |
| Case content authoring | Yes, authored with Claude, checked by validator and by hand | Speed. Facts are checked against sources, not left to a model. |
| Art and voice | Yes, generative image and TTS | Logged in docs/ASSETS.md. |
