# QA V20: web pass (2026-12-08)

Build: `dist/web2d` (2D demo), served locally on 127.0.0.1, headless Chromium (Playwright, swiftshader),
viewport 1280x720, deviceScaleFactor 1. No backend, so offline mode (built-in response bank).
Screenshots: `docs/screens/v20/`. Arabic text was typed by sending DOM KeyboardEvents to the canvas
(Playwright `keyboard.type` cannot type Arabic into the Godot canvas). No game code or content was changed.

How I reached eras 2 and 3: by playing. Prehistoric was solved for real (8/16 clues, 3/4 lies). Pharaonic was
"solved" by accusing at once with no evidence (see P1-3). The 3D build (`dist/web2d/3d`) was not tested.

## Checklist results

| # | Check | Result |
|---|-------|--------|
| 1 | Load time to title, console errors | PASS. Engine started 3.9 to 6.7 s, title on screen right after. 0 console errors at the title. Errors start once an era loads (see P2-1). `01_title.png` |
| 2 | Intro subtitles readable, era list on the card | PASS. The story subtitles have a dark outline and stay readable over the dark silhouette (`03_intro_8.png`). The card says "تسافر لثلاث عصور: ما قبل التاريخ، مصر الفرعونية، والقاهرة الفاطمية." (`05_intro_card.png`) |
| 3 | Arrival overlaps (prehistoric / pharaonic / fatimid) | FAIL in pharaonic and fatimid (P1-4). Details below. The 2D build has no minimap, so nothing is cut by a minimap. |
| 4 | Smart question (typed) / chips | PASS on the mechanics in all 3 eras: an extra NPC line, the toast "سؤال ذكي! +2 عملة — المعلومة اتسجلت في الدفتر", and the notebook shows "أسئلة ذكية (1/7)" (prehistoric, pharaonic) and "(1/6)" (fatimid). Chips clicked before and after the typed question never unlocked anything. But the NPC's main reply contradicts the bonus line (P1-1), and the coin counter is stale (P2-2). |
| 5 | Objective names the first person | PASS for the text: "الخطوة: ابدأ بأوبا الصياد: كلّمه (E)", "ابدأ بسننموت الكاتب", "ابدأ بطارق بن صالح التاجر". But the person is never at the start location (P2-3). |
| 6 | Badges on the end card | PASS. "إنجاز «ابن عصره»: حلّيت قضية من غير ما تطلّع الموبايل ولا مرة." (`14_pre_end_card_badge.png`), "إنجاز «عين صقر»: حلّيت قضية من غير ولا اتهام غلط." (`21_phar_end_card_badge_0_evidence.png`). The notebook lists "إنجازاتك (2/5)". |

### Arrival overlaps (item 3), measured at 1280x720

- **Prehistoric** (`06_prehistoric_arrival.png`): the inner-voice box sits at x 386-1011, y 99-268 and covers no NPC. The
  navigation hint bar "تنقّل بين الأماكن بالأسماء أو A/D (T: تخطّي)" (y 598-650) is drawn over Mimo's role label "طفل القبيلة"
  (x 415-525, y ~637), so the two texts overlap. The "E — روح الكهف" bar (y 660-712) covers the down-exit arrow (x 565-640).
- **Pharaonic** (`16_pharaonic_arrival.png`): the echo inner-voice box is x 386-1011, y 99-589. It completely covers both NPC
  portraits (Bata x 406-534 and Hori x 884-1011, y 400-560), and its bottom edge cuts the top of both name labels
  "باتا العامل الصغير" / "حوري رئيس العمال" (y ~575-600). The hint bar then covers the role labels "عامل شاب" / "رئيس العمال" (y ~637).
- **Fatimid** (`22_fatimid_arrival.png`): the echo box is x 386-1011, y 99-681, almost the full height of the screen. It covers
  the portraits of Umm Hamdan and Ayyub, the name labels "طارق بن صالح التاجر" (part of it at x 335-505, y 457) and
  "أم حمدان صاحبة المحل" (x 780-985, y 457), Ayyub's name (y ~585), the hint bar and the E bar. The box is semi-transparent,
  so the labels show through as text on text. Even after the box goes, Ayyub's card overlaps Umm Hamdan's card and her
  labels (P1-5).

## P0

None. No crash, no hang, and every era was reachable and finishable offline.

## P1

**P1-1. The smart-question moment contradicts itself: the NPC says "I don't understand" and then answers (all 3 eras).**
Repro: type "الجرح ده من إيه؟" to Oba, "فرقتك اسمها إيه؟" to Hori, or "إيه حكاية مركبك؟" to Hasan.
Expected: the bonus line reads as the NPC's answer. Actual: the offline bank's fallback line comes first, then the bonus line:
"أوبا ما يحب لف الكلام. قل كلمة واضحة يا غريب!" / "لا أفهم ولا أريد أن أفهم. سؤال واضح، أو دعني لشغلي." /
"سؤالك طار مني مثل شراع في ريح جنوبية. قله تاني يا صاحبي." This is exactly the V20 feature a judge would test.
(`era_scene.gd` ~l.1280 appends `bonus.line` to `res.say`; when a bonus fires, the fallback `say` should probably be dropped.)
Screens: `11_pre_oba_smart_reply.png`, `17_phar_hori_smart_reply.png`, `24_fat_hasan_smart_reply.png`.

**P1-2. The arrival inner voice disappears after about 1 s when the tour is finished with Enter.**
Repro (fresh browser profile, so the tour shows): New Game, then "تخطّي", then Esc on the story, then Enter x4 through the tour.
Expected: the arrival line ("طب أنا دلوقتي في زمن مفيش فيه بيوت...") types out and stays for its read time (4-9 s).
Actual: it shows 1-6 words, and 0.7-2 s later the box and the hint bar vanish together. Reproduced in 2 runs
(`06b_..._t0.png` then `06c_..._t2s.png`; `06d_..._t0.png` then `06e_..._t07s.png`). When the tour is skipped with Esc, the line
stays and finishes (`06_prehistoric_arrival.png`). Something at the end of the tour (or the settings panel closing, see P2-9)
seems to call `_dismiss_overlays()` or restart the line.

**P1-3. A blind guess solves a case: correct culprit + motive with 0 clues and 0 lies gives the fragment.**
Repro: arrive in pharaonic, talk to nobody, press N, then "اتهم", choose نفرت + "سداد دين أخوها", then تأكيد.
Expected: the accusation is refused or fails without enough evidence (the game's claim is "the evidence breaks the lie").
Actual: "المتهم صحيح لكن أدلتك ناقصة… جزء البوابة اتجمّع!", "النتيجة: أدلة 0/12 · كذب مكشوف 0/5", and the fragment, the era
unlock and the «عين صقر» badge are all awarded. It is made worse because the motive lists are gendered ("تدفئة ابنها المريض",
"سداد دين أخوها"), which narrows the culprit to the women in the cast. Screens: `20_phar_solved_with_zero_evidence.png`,
`21_phar_end_card_badge_0_evidence.png`.

**P1-4. Echo inner-voice boxes in eras 2 and 3 cover the NPCs and their name labels on arrival.** Measurements are above.
The box grows to 490 px (pharaonic) and 582 px (fatimid) tall in the centre of the screen. Expected: the box stays in the
top band like the prehistoric one (y 99-268), or scrolls or is split. Screens: `16_pharaonic_arrival.png`,
`22_fatimid_arrival.png`.

**P1-5. Fatimid spice market: NPC cards overlap.** Ayyub's card (0.74,0.78) sits on Umm Hamdan's (0.67,0.6). Her name and role
labels are drawn over Ayyub's portrait, and part of her card is hard to click. Screen: `23_fatimid_overlapping_npcs_latin_signs.png`.

**P1-6. Anachronisms and stray text in the backdrops** (the "no modern things in ancient eras" rule; judges look for this):
- Pharaonic `workers_fire`: a wooden utility pole with power lines runs across the pyramid. It is clearly visible whenever
  a dialogue is open (`18a_phar_backdrop_power_pole.png`, zoom `18_phar_backdrop_power_pole_zoom.png`).
- Fatimid `spice_market`: shop signs in pseudo-Latin letters ("SUIZL SAFICAPI", "CALICK") (`23_...png`).
- Fake AI signatures and watermarks: prehistoric riverbank bottom-right "Vickers..." (`07_...png`), cave bottom-left
  "@bylt lesion of therlight" (`09_cave_watermark_text.png`), and a faint "...2023" bottom-right in the pharaonic workers' camp.

**P1-7. Tofu glyph on the hub.** "◄" (U+25C4) is missing from the font and renders as a box next to "كمّل هنا" / "ابدأ هنا"
(`portal_hub.gd:216`). It shows on every hub visit. Screen: `15_hub_tofu_arrow.png`.

## P2

1. **Console errors from the backend probe (local only).** About 170 `ERR_CONNECTION_REFUSED` / `TypeError: Failed to fetch`
   errors after one playthrough. They come from `_resolve_base_url()` falling back to `DEFAULT_URL` when the host is
   127.0.0.1/localhost. Play continued offline with no visible error. On a public host the URL resolves to "" and no request is
   made, but that was not verified here. The game also seems to retry on every turn instead of staying offline.
2. **The coin counter lags.** The toast says +2, but the HUD shows 5 until the next action costs time (then 7).
   `GameState.items.coins += …` is not followed by `_refresh_clock()`.
3. **The objective names someone who is not there.** At dawn Oba is two exits away (hunting ridge), Senenmut is in the
   scribe's tent, and Tariq is the only one present in the fatimid market. The step does not say where to go.
4. **The dialogue history is only about 2.5 lines tall.** The player's own question is cut in half at the top right after
   sending (`11_pre_oba_smart_reply.png`, the "إنت: …" line at y ~485).
5. **Role labels under bars.** On several screens the second label line (role) sits under the bottom "E — …" bar or the hint
   bar: Ramo "صانع الأدوات" (`08_...png`), Gaba "الغريب", Mimo "طفل القبيلة". The names are duplicated too
   ("كابو كبير القبيلة" / "كبير القبيلة").
6. **Exit labels and arrows.** The left exit label is clipped at x<0 ("رف تجفيف السمك", "مجلس القاضي"). The up and down exits
   are drawn as left- or right-pointing triangles with no label, and the down arrow sits under the E bar.
7. **Lie-break line.** Every NPC uses the same canned line, and it is mis-ordered under RTL: "...(بيتلخبط) كويس، هقولك الحقيقة."
   Tita's next answer begins "كما قلت لك:" although she never said it before.
8. **End card.** "بـ 7 دليل من 13" should be "7 أدلة". The clue totals disagree with the HUD (HUD 8/16, card 7/13; pharaonic
   card x/12 vs HUD x/15). In pharaonic, the mercy/penalty choice row cuts a history line in half. The solved eras show
   "(مقفول)" on the hub, which reads as "locked" rather than "done".
9. **The settings panel opens by itself** after Esc on the story and Enter x4 through the tour (`25_settings_opens_after_tour.png`).
10. **Chip answers are off-topic or repeated.** Ramo and Hori answer "ايه اللي حصل لحجر النار/للبردية" with their alibi. The
    chips are the same three in every era.
11. **Minor art polish.** The confront and accuse dialogs' corner ornament overlaps the "تأكيد" button. Portrait cards have
    mixed backgrounds (white vs. painted). Hasan's card shows a sliver of another image on its left edge.

## Fixes (8 Dec, after this pass)
- P1-1 a typed «سؤال ذكي» now answers with the authored line only (no fallback line before it).
- P1-2 the tour releases keyboard focus when it closes.
- P1-3 accusing needs grounds: one broken lie or three clues (`Accuse.has_grounds`, tested).
- P1-4 a long inner-voice line uses a wide card instead of growing down over the NPCs.
- P1-6 backdrops cleaned with OpenCV inpainting: the pyramid power lines/pole, the pseudo-Latin shop signs, and the
  signatures/watermarks (masks: thin dark lines by black-hat in the pyramid band; bright letters by top-hat inside
  the sign boards; fixed rectangles for the signatures).
- P1-7 the hub uses "—" instead of the missing "◄" glyph; solved eras say "(اتحلّت)" instead of "(مقفول)".
- P2 share line says "بـ 7 من 13 أدلة".
- P1-5 spice market NPCs spread (content/eras/fatimid.yaml): umm_hamdan (0.72,0.57), tariq (0.24,0.62), hasan (0.66,0.88),
  ayyub (0.87,0.86); test_illustrated_scene passes. Visual check comes with the final web export.
Open: the end-card vs HUD clue totals.
