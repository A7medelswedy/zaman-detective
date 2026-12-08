# Game Design Document — Zaman Detective (محقق الزمن)

## 1. Fantasy and hook
"You're a student in 2026. A portal breaks and throws you into the past. You keep all your memories, everyone around you lives in their own era, and every era has a mystery only you can solve."

**What the judges should feel in the first 60 seconds:** the characters are *alive* (they remember, they lie, they react to your phone as magic), and the world *remembers you* across time.

## 2. Core loop (per era)
1. **Arrive**: a portal cutscene (2–3 s), then an **inner-voice** line about the contrast with the previous era.
2. **Explore**: a small isometric map (one screen plus a little scrolling) with 2–3 NPCs and 2–4 interactable objects (clue spots).
3. **Interrogate**: click an NPC to open the dialogue panel. Type in Egyptian Arabic (voice input is post-MVP). The NPC replies in character.
4. **Collect clues**: clues come from (a) objects on the map and (b) facts NPCs reveal. Each clue goes into the **Notebook** (دفتر المحقق).
5. **Confront** (المواجهة): select an NPC statement stored in the notebook plus a clue → "this contradicts what you said". The **code** checks whether the clue's `contradicts` list includes that statement's `lie_id`. If yes, the NPC cracks and reveals the next truth. If no, the NPC gets defensive and suspicion of *you* rises.
6. **Accuse** (الاتهام): choose a culprit + motive. Correct → you get a portal fragment, an era end card with a real-history educational note, and the next era opens. Wrong → the case gets harder (a clue is removed) and you can retry once.
7. **Echo**: your choices in this era are written to the **Timeline** and change later eras.

## 3. Meta loop
- **The broken portal (البوابة المكسورة):** 3 fragments in the MVP (5 in the final). Each solved case = one fragment.
- **Portal hub:** after the first era, the player can choose the next era from a hub. Sometimes an **unstable portal** yanks the player into an era unexpectedly (scripted once in the MVP for drama).
- **The twist (final version):** in the last era (Cairo 2150) the player learns that their own meddling in the past is what broke the portal. MVP: tease it in the final inner-voice line.

### 3b. The V19 meta-plot (current build; full detail in docs/STORY_BIBLE.md)
- **Opening:** a clay tablet; a figure writes a glowing ink line with a stylus; a jagged portal crack opens and the player falls in (`intro_tour.gd`, `intro_v19_01..05`).
- **The Forger's traces:** one hand-found object per era (`o_forger_sand`, `o_forger_papyrus`, `o_forger_seal` → `c_forger_mark` / `c_forger_ink` / `c_forger_seal`). They are red herrings for the local case and end with «مين محتاج التزوير ده؟». Notebook: «آثار المزوّر (n/3)».
- **The Archivist slips** in the hub after each era: the metal chisel, the line on the papyrus edge written from the left, the watermark exactly under the seal.
- **Mercy:** a sentencing decision on the end card of the pharaonic case (Neferet, her brother's debt) and the Fatimid case (Ayyub the scribe, paid by Tariq), plus +1 per solved side case.
- **Finale in steps:** scene → confront the Archivist (pick the detail that links the three traces; the correct answer is "the Archivist knew"; code checks it like a Confront) → the Forger's mirror line built from the player's flags → the choices, each with a consequence preview; the locked one says why (needs mercy ≥ 1) → ending card + closing line.
- **Case presentation:** side riddles are «أسئلة الناس»; HUD «قضايا العصر d/n»; an in-world «لوحة القضايا» board at the start of each era; a toast when an echo from an earlier era appears.

## 4. Eras (MVP = first 3)
| Era | Setting | Case (fallback, hand-authored) | Signature anachronism reaction |
|---|---|---|---|
| **Prehistoric Nile valley (~7000 BC)** | A tribal camp by the river: fire pit, cave, reed huts | **The fire stone disappeared** (the flint that makes fire) and the tribe is going cold | Phone = "a stone that holds light / a spirit"; modern words = confusion and fear |
| **Pharaonic, Old Kingdom (~2500 BC, Giza)** | A worksite near a pyramid under construction: scribe's tent, temple corner, worker village | **A sacred papyrus with the pyramid's plans was stolen** before the inspection | Phone = magic or a curse; "electricity" = blasphemy; the scribe asks to see your "writing" |
| **Fatimid Cairo (~1000 AD)** | A bazaar street near al-Azhar: spice shop, scribe/bookseller, caravanserai | **A merchant's shipment of rare saffron was swapped with a fake** (fraud, no gore) | Phone = an "astrolabe from Frankish lands"; merchants want to buy it; a scholar wants to study it |
| Ptolemaic Alexandria *(final)* | The Library of Alexandria | A missing scroll | — |
| Cairo 2150 *(final)* | Future Cairo | The portal's origin (twist) | Reverse anachronism: *you* are the primitive one |

## 5. Characters (MVP)
Each era has 3 NPCs: **the culprit**, **a witness who lies to protect someone (not the culprit)**, and **an honest helper with partial knowledge**. That gives two kinds of lies (guilty vs. protective), which makes deduction interesting.

Example (Pharaonic):
- **Senenmut the scribe (الكاتب)**: proud and precise. Secret: he was away from his tent for a while gambling on dice with workers (a protective lie; not the thief).
- **Neferet the temple attendant (خادمة المعبد)**: calm and pious. The culprit: she took the papyrus to sell it to a rival nobleman's steward.
- **Bata the young worker (العامل الصغير)**: honest and scared of authority. He saw a woman near the scribe's tent at sunset but is afraid to say so unless reassured.

## 6. Butterfly effect (MVP must show at least 2)
The rules engine decides **what** changes; the LLM writes **how** it sounds.
| Earlier choice | Later echo |
|---|---|
| Prehistoric: you **teach** the tribe a better way to keep fire *(dialogue choice)* | Pharaonic: priests tell a **legend of "the stranger from the river who gave fire"** described like you; one NPC treats you with awe (+trust) |
| **V19, built:** solving the prehistoric case keeps the fire alive (`prehistoric:taught_fire`) | Pharaonic: Meryt starts with +2 trust; her testimony clue needs trust ≥ 2 (a trust-gated clue the validator proves reachable), and a toast marks the echo |
| Prehistoric: you **accuse harshly / publicly shame** the culprit | Pharaonic: a proverb about "the stranger who brings shame"; the helper NPC starts distrustful (−trust) |
| Pharaonic: you **show your phone** to the scribe | Fatimid: a bookseller owns an **ancient copied papyrus drawing of "the glowing tablet"**, a new clue that helps unlock his trust |
| Pharaonic: you **solve the case without exposing the protective liar** | Fatimid: a merchant descended from that family offers you a favor |

## 7. Anachronism system
Each era YAML has `forbidden_concepts` (e.g. electricity, phone, internet, car, Islam in the prehistoric/pharaonic eras, and so on) and `belief_frame` (how people explain the unknown). When the player says or shows something modern:
- the **guard** detects it (keyword list + inventory item used), and
- the NPC receives an `anachronism_event` in its context and reacts **in-frame** (magic, curse, foreign device, madness), never with modern understanding.
- Showing the **phone** is an inventory action available in every era and the most reliable demo moment.

## 8. Inner voice (الصوت الداخلي)
Triggers: era arrival, the first anachronism reaction, a successful confrontation, a wrong accusation, and an echo discovered.
Input: a short player-history summary (eras visited, key choices, notable NPCs). Output: 1–2 lines of Egyptian Arabic that **compare** with earlier eras ("من ساعتين كنت بدفّي إيدي على نار في كهف، ودلوقتي واقف قدام هرم بيتبني...").

## 9. Learning layer (for the Impact score, SDG 4)
- Each era end card: 2–3 lines of **real history** related to what the player saw.
- Optional 3-question quiz at the start (pre) and the end (post) of the session. Log the scores and report the average learning gain in the eval report.

## 10. UX and screens
1. **Title**: name, "ابدأ الرحلة", language note.
2. **Intro**: a 3-panel comic in 2026 (the portal breaks).
3. **EraScene**: the world + a HUD (era name/year, fragments 0/3, notebook button, inventory: phone).
4. **Dialogue panel** (Godot UI, RTL): NPC portrait, name, mood, chat history, input box, "مواجهة" button.
5. **Notebook**: clues (with source), recorded statements, suspects.
6. **Confront modal**: pick a statement + a clue → submit.
7. **Accuse modal**: pick a culprit + a motive from options.
8. **End card per era** + **Portal hub**.
9. **Ending**: the twist tease, plus stats (questions asked, contradictions caught, echoes triggered).
10. **V19 end card**: a score line (clues x/y, lies broken a/b, mercy, clock), a share line, and a detective rank (1-3 stars, محقق تحت التمرين → محقق الزمن) computed by code; the mercy/strict sentencing choice on the pharaonic and Fatimid main cases.
11. **V19 finale screen**: Archivist confrontation → mirror line → choices with previews (locked choice explains why) → ending card.

## 11. Art direction: 2.5D isometric pixel art
**MVP (3 Dec): isometric 2.5D pixel art** (the Diablo 2 / classic isometric RPG look): the world plays on a flat plane, but the diamond-grid camera gives real depth.
- **Godot setup:** TileSet `tile_shape = Isometric`, tile size **32×16** (2:1), `TileMapLayer` with `y_sort_enabled` so characters walk *behind* walls, pillars, and palm trees. Base viewport 640×360, integer scale, nearest filter.
- **Movement:** WASD/arrows mapped to the isometric axes (up = north-east on screen, and so on) + **click-to-move** with `NavigationAgent2D` (nicer on laptops/touchpads). 4 diagonal facing directions (NE/NW/SE/SW), 4-frame walk.
- **Characters** ~32×48 px; **portraits** 96×96 with 3–4 moods.
- **Layers per era map:** ground → floor decor → walls/props (y-sorted with the characters) → roof/overhang (fades out when the player walks under it).
- **A limited palette per era** (16–24 colors): prehistoric ochre/clay/charcoal; pharaonic gold/sandstone/lapis blue; Fatimid deep green/copper/brass/indigo.
- **Cheap juice that looks premium:** `PointLight2D` torches and temple lamps with flicker, `CanvasModulate` dusk tint per era, `GPUParticles2D` fire/dust/sand, shadows as soft ellipses under the characters, a portal transition (shake + chromatic flash + whoosh).

**Asset sources (all licensed, logged in CREDITS):**
1. CC0 isometric packs (Kenney isometric kits, OpenGameArt **CC0 only**) as the base and placeholders.
2. AI-generated isometric pixel sprites and portraits, cleaned up and palette-quantized (log the tool + prompts).
3. **The 3D → isometric pixel pipeline (Dead Cells technique)**, our signature: TRELLIS image → 3D model → Blender with an **isometric orthographic camera** (rotation X 60°, Z 45°) → render at low resolution → palette-quantize to the era palette → a sprite sheet. Isometric is the ideal angle for this, because every prop renders consistently from the same camera. `tools/sprites_pipeline/` automates the Blender render + quantize (Blender runs headless from Python).
Placeholder art is acceptable until 1 Dec. **Gameplay first.**

**Final round (optional upgrade): HD-2D.** The same pixel characters as `Sprite3D` billboards in a lit 3D world (Octopath Traveler style). Prototype one era; adopt it only if stable. The game logic and content are untouched; only the world scene changes.

## 12. The 5-minute demo script (for the video and for the judges)
AOU Track 1 phase 1 allows a video of up to 5 minutes (deadline 10 Dec 2026). Full shot list: docs/PITCH_OUTLINE.md; narration: docs/AWARDS_AND_PITCH.md §2.
0:00 hook (the clay tablet, the glowing ink line, the portal crack) → 0:25 problem and idea → 0:45 prehistoric: show the phone, the tribe panics; find the Forger's sand trace → 1:15 portal to Pharaonic: the echo toast, Meryt's raised trust → 1:30 the Pharaonic case start to end (confront, court, mercy decision, end card with rank and history source) → 2:50 Guard Inspector staged slip → 3:15 network cut → offline bank continues → 3:35 Fatimid seal trace + the hub where the Archivist slips → 3:55 finale: confront the Archivist, mirror line, locked/unlocked choice → 4:25 architecture and eval numbers → 4:50 close + title.
