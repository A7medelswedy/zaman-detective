# NEEDS_REVIEW (things the human should look at / listen to)

- [ ] V12.2: decimated props and compressed textures still look sharp: compare docs/screens/v12/before/v122 with docs/screens/v12/after/v122, then walk close to the donkey, goat, boulders, temples and the Fatimid mosque in `godot --path game`. Numbers: docs/perf/V12_2_PERF.md, docs/MODEL_AUDIT.md.

- [ ] V17.4: feel a slow link in a real window (headless frame times do not cover the GPU): start the backend, run `python tools/qa/chaos_proxy.py delay 8021 http://127.0.0.1:8000 15 /npc/talk`, then `set ZAMAN_BACKEND=http://127.0.0.1:8021` and `godot --path game`; ask an NPC 3 questions: one ~6 s wait, then instant bank replies, no error text. Table: docs/RESILIENCE.md (`powershell -File tools\qa\chaos.ps1`).
- [ ] V16.3: read the rewritten offline NPC lines for tone and era fit against docs/VOICES.md: play offline with godot --path game (Settings -> offline mode) and talk to each NPC.
- [ ] V8.5: listen to the new ambience and layered music: godot --path game scenes/era.tscn (era scenes mix river/wind/fire etc.). Settings has new Ambience and Voice sliders plus a subtitles toggle.

- [ ] V1.1: era palettes in tools/assets/palettes.json + docs/ASSETS.md. Also get CC0 art: kenney.nl blocks scripts (403), so download "Isometric Miniature Dungeon/Library" in a browser into tools/assets/_raw/<name>/, or put a Gemini key in backend/.env for generated sprites. Check palettes: C:\venvs\zaman\Scripts\python.exe tools/assets/asset_pipeline.py validate
- [ ] V1.2: procedural tiles, era grade, vignette, bloom: godot --path game scenes/era.tscn (prehistoric/pharaonic)
- [ ] V1.3: look at player/NPC sprites walking (4 dirs, dust, shadow) - godot --path game
- [ ] V1.4: weather/god rays/flicker look. Run: godot --path game scenes/era.tscn

- [ ] V2.2: walk between locations (E on exit markers, M = journey map, NPCs move with the time slot, HUD top shows place+time): godot --path game scenes/eras/pharaonic.tscn
- [ ] V2.3: play prehistoric (teach fire), then pharaonic workers_fire: glowing prop + sign. Run: godot --path game scenes/eras/pharaonic.tscn
- [ ] V3.1: HUD clock/deadline countdown and day-night tint while walking: godot --path game (play pharaonic, travel and talk, watch the HUD top line)
- [ ] V3.2: Court screen look/feel (press C in an era after collecting clues): godot --path game scenes/main.tscn
- [ ] V3.6: read the Archivist/Forger lines and the 2 endings (Egyptian Arabic tone, RTL layout): content/meta/meta.yaml; hub: godot --path game scenes/hub.tscn (finale needs 3 fragments + traces)
- [ ] V3.7: inventory panel and Evidence Board tab. Run: godot --path game, enter an era, press I.
- [ ] V3.7: ground-loot toast, coins in HUD, inventory (key I): godot --path game scenes/era.tscn
- [ ] V3.7: drag evidence-board nodes + quests tab: godot --path game (press I in an era)
- [ ] V3.8: Court screen look/feel (key C in era scene; Fatimid has a "بدّل القضية" defense case): godot --path game scenes/eras/fatimid.tscn
- [ ] V3.9: mini-games UI. Run `godot --path game`, enter the pharaonic or fatimid era, press G and play each game.
- [ ] V4.1: listen to the synthesized music/SFX and judge fit; run: godot --path game (open an era; Settings has mute + volume sliders).
- [ ] V4.2: objection flash/shake, clue popup, dialogue pop-in, typewriter blips, gavel. Run: godot --path game
- [ ] V4.3: tutorial prompt (bottom, T skips), H hint, Settings difficulty/text size. Run: godot --path game scenes/hub.tscn
- [ ] V4.3: title screen + controls overlay + notebook quests: godot --path game
- [ ] V4.3: title screen > Archive (codex + save slots): godot --path game
- [ ] V4.3: title -> new game -> Archivist intro screen, then tutorial prompts. Run: godot --path game
- [ ] V4.4: open the notebook in an era and press "قضايا جانبية" to check the side-case panel layout (godot --path game)
- [ ] V5.3: nothing visual; after training the GGUF run compare_providers (see STATUS_V2) for real local-vs-Gemini numbers.
- [ ] V6.1: check web build runs at 60 fps on a real GPU and the dialogue screen has no overlapping prompt. Run: godot --headless --path game --export-release Web ../dist/web/index.html, serve dist/web, open in Chrome (F12 > Performance); also python tools/qa/playthrough.py (screens in docs/screens/).
- [ ] V6.2: play the Windows build offline and check look/fonts/audio: dist\windows\ZamanDetective.exe ; trailer footage: python tools/qa/trailer_capture.py --headed
- [ ] V8.1: after generating, look at game/assets/art/generated/*/test_*.png and judge the era styles in docs/archive/ART_DIRECTION.md.
- [ ] V8.2: dialogue UI with generated portraits. Generate first: C:envs\zaman\Scripts\python.exe tools/assets/gen_images.py --only portrait_khenti (then all), then: godot --path game and talk to an NPC.
- [ ] V8.3: once backdrops exist, look at illustrated locations: godot --path game scenes/eras/pharaonic.tscn (A/D cycle hotspots, E interact, click works); check figure/hotspot positions vs painting.
- [ ] V8.4: new UI kit (theme + era skins + Reem Kufi titles). Look at buttons/panels/titles per era at 1280x720 and 1920x1080: godot --path game
- [ ] V8.4: open the court screen and trigger an objection (contradict a statement) to see the new red OBJECTION banner; hover/click any button to hear blip/click. Run: godot --path game
- [ ] V8.4: item cards with rarity glow in the inventory. Look: godot --path game, open the inventory. Also check the full UI kit at 1280x720 and 1920x1080.
- [ ] V8.4: title portal animation + Reem Kufi title, OBJECTION banner, item cards: godot --path game (look at title, court, inventory)
- [ ] V8.4: new HUD strip (clock icon + time, coin purse, clue counter, hint lamp) at top of era scenes; check at 1280x720 and 1920x1080: godot --path game
- [ ] V8.4: look at notebook (open book), HUD bar, item cards, title portal. Run: godot --path game (press N in an era)
- [ ] V8.4: look at the notebook quest scroll + HUD + title portal at 1280x720 and 1920x1080: godot --path game
- [ ] V8.6: feel of location fade, portal cinematic between eras, title card, footsteps, portrait idle. Run: godot --path game (play to hub, pick an era, walk, travel between locations)
- [ ] V8.6: web 60 fps + feel (fades, portal cinematic, title card, gavel slam, clue sparkle, page sfx): run godot --path game, play era 1 to the court, and check the web export frame rate in Chrome.
- [ ] V8.7: look at the 4 proposal screenshots (title, era start, dialogue, notebook) in docs/screens/ and the rebuilt PDF docs/submission/AIH26_T1_UN_ZamanDetective.pdf (check it is 5 pages plus cover). Notebook quest list shows a tofu glyph instead of checkboxes in the web export: check with godot --path game (N in an era). Court and illustrated-backdrop screenshots need V8.3/V8.2 images first.
- [ ] V8.7: read docs/PITCH_OUTLINE.md and record the video by hand following it.
- [ ] V7.7: start local training (the headless run could not confirm its detached window started; no training/logs/ appeared): powershell -ExecutionPolicy Bypass -File tools\train_local.ps1 -Detach   (add -Base 1.5b only after the 0.5b run works; close Brave first). Progress: Get-Content training\logs\train_*.log -Wait -Tail 20 and nvidia-smi. When done, models\zaman-npc-q4_k_m.gguf exists; serve it with the llama-server command printed at the end of the log (port 8081).
- [ ] V8.8: look at the vector kit PNGs in game/assets/art/vector/ (props, costumes, icons, UI). Regenerate: C:envs\zaman\Scripts\python.exe tools/assets/svg_kit.py
- [ ] V8.8: HUD icons (coin/time/hint) now use the vector kit; look at the top bar in game: godot --path game
- [ ] V8.8: look at vector landmarks as isometric props, textured era buttons and item icons in inventory: godot --path game (play any era, press I for inventory)
- [ ] V8.4: title key art + menu legibility at 1280x720 and 1920x1080: godot --path game
- [ ] V9.1: check lossy-compressed art for visible damage (title, a backdrop, a portrait): godot --path game
- [ ] V9.2: check notebook/quest/rumor markers render ([+] / [ ]) in the web export: open dist/web via a local server and view the notebook.
- [ ] V9.3: look at docs/screens/ (03_dialogue, 01_era_start, 07_court, 05_notebook): python tools/qa/playthrough.py ; godot --path game (dialogue portrait is large at the right; notebook left page empty until clues found)
- [ ] V10.2: read the FPS on the RTX 3050 Ti (Windows): run `godot --path game` and watch the FPS in a long scene; report if below 40.
- [ ] V10.2: load the web build in a private Chrome window (`cd dist/web && python -m http.server 8080`, open http://localhost:8080); confirm load < 15 s and first NPC reply < 6 s.
- [ ] V11.1: Khenti now reveals the shortened guard shift after the lie is broken (side case "الغرفة الغربية المنهوبة"): `godot --path game`, Pharaonic era, case board.
- [ ] V11.1: removed a literal "%s" from the three era history notes; a source line may have been meant to go there, check the end card text (history_note in content/eras/*.yaml).
- [ ] V12.1: baseline screenshots docs/screens/v12/baseline/*.png and docs/archive/VISUAL_AUDIT.md (do you agree with the top 15?). Re-run: powershell -File tools\capture_views.ps1 -Out docs\screens\v12\current
- [ ] V12.3: per-era sky, grade, fog, particles, fire, birds, light shafts, lanterns, river shader. Compare docs/screens/v12/before vs after (after/low = F10, after/dusk). Run `godot --path game`, enter each era, watch motion (water, flames, sand, birds), press F10. Judge: Pharaonic orange strength, Fatimid haze. Not checked: web export, FPS.
- [ ] V12.5: new cast (before docs/screens/v12/baseline, after docs/screens/v12/after/characters). Lineups: powershell -File tools\capture_views.ps1 -Out docs\screens\v12\after\characters -Only cast_pharaonic,cast_fatimid,cast_prehistoric . Check the costumes are respectful and era-right.
- [ ] V12.5: movement (not judged by eye yet): godot --path game ; walk near people (heads should follow you), watch long robes while walking, break a lie (the person should flinch).
- [ ] V12.4: prehistoric camp. Compare docs/screens/v12/before/env with docs/screens/v12/after/env (ridge in after/env/ridge). Run `godot --path game`, enter the prehistoric era, walk to cave, river and fish rack; press F10 (grass hides); check the camera when backing into huts, and FPS (F3). Web export not checked.
- [ ] V12.4: Pharaonic environment. Compare docs/screens/v12/before/env_ph with docs/screens/v12/after/env_ph. Run `godot --path game`, enter the Pharaonic era: arrival view (lower camera, unfinished pyramid), walk to the ramp, tent, temple court and dock; check collisions, F10 (ground cover hides) and FPS (F3). Web not checked.
- [ ] V12.4: Fatimid environment. Compare docs/screens/v12/before/env_fat with docs/screens/v12/after/env_fat. Run `godot --path game`, enter the Fatimid era: market square, then walk the streets to the qadi court, waqf house, mosque and dock; check collisions, the camera near walls, F10 and FPS (F3). Web not checked.

- [ ] V12.6: UI pass, compare docs/screens/v12/ui_before and ui_after. Play: godot --path game . Check: can a new player tell who they are and what to do in 30 s; question chips; HUD size; F11/browser readability.
- [ ] V12.6: court feel (not judged: stills cannot show it). godot --path game, enter an era, break a lie, open the court (J or the court key), present evidence: do you hear the sound and see the shake and "اعتراض!"?
- [ ] V14.1: is movement smooth now, and does the default (balanced) look acceptable? `godot --path game` (F3 = FPS, F10 = quality). Compare docs/screens/v12/perf_balanced and docs/screens/v12/perf_low.
- [ ] V14.2: listen for music on title, intro, hub and each era, and after travelling quickly; F3 shows the audio line. `godot --path game`

- [ ] V14.3: banners leave by themselves, nothing overlaps, name tags and compass look right (docs/screens/v12/before/banners vs docs/screens/v12/after/banners/t00,t03,t08,t15). Play: `godot --path game` , walk around, open panels, press H and F10.
- [ ] V14.3: the tutorial bar now hides after 12 s and no longer skips steps by itself (T still skips); say if you want it to come back as a reminder.
- [ ] V14.4: play by keyboard: walk to the flint (prehistoric) and to Kabo, and look at docs/screens/playtest5_sheet.jpg. Run: powershell -ExecutionPolicy Bypass -File tools\start_stack.ps1
- [ ] V14.4: does the loading card show when entering an era, and is a wait of up to 10 s for an NPC reply acceptable? `powershell -ExecutionPolicy Bypass -File tools\start_stack.ps1`
- [ ] V14.5: Arabic quality of local-model replies (they read weak). Run: close the old backend, `powershell -ExecutionPolicy Bypass -File tools\start_stack.ps1`, turn off GEMINI_API_KEY in backend/.env for the test, and talk to 3 NPCs.
- [ ] V14.6: warmer skin on all characters and softer dialogue-bust light. Look at docs/screens/v12/montage/*.jpg (baseline | now) and scores in docs/screens/v12/montage/SCORES.md; live: `powershell -File tools\capture_views.ps1 -Out docs\screens\v12\montage\now -Only cast_fatimid_faces1,pharaonic_6_dialogue`
- [ ] V14.6: tita's one-shoulder wrap left a bare chest; now covered by repainting the torso with the hide texture (looks tight-fitting). Check: `powershell -File tools\capture_views.ps1 -Out docs\screens\v12\montage\now -Only cast_prehistoric_faces1`
- [ ] V14.6: new era light (less haze) and a bigger, front-filled dialogue bust. Play `godot --path game`, or run `powershell -File tools\capture_views.ps1 -Out docs\screens\v12\montage\now -Only fatimid_1_arrival,fatimid_6_dialogue,pharaonic_1_arrival,prehistoric_1_arrival`
- [ ] V14.6: closer game camera (does it feel right while walking?), beard colour, pharaonic ground tone. Run: godot --path game ; compare docs/screens/v12/montage/*.jpg
- [ ] V14.6: inner-voice banner now sits at the top while exploring (check it reads well and hides nothing important). Run: godot --path game ; or see docs/screens/v12/montage/*_1_arrival.jpg
- [ ] V15.2: new character clothing (CC0 MakeHuman robes, hood veil, strand beards, Egyptian bob wigs). Look at docs/screens/v12/montage/*.jpg and the cast lineups: powershell -File tools\capture_views.ps1 -Out docs\screens\v15_2 -Only cast_fatimid,cast_pharaonic,cast_prehistoric ; or play godot --path game
- [ ] V16.1: Guard Inspector readability for the video, online and offline. Start the backend, then: `godot --path game` → open any NPC dialogue → press F2 → ask a question, then press "اختبار زلّة". Offline shortcut: `ZAMAN_GUARD_DEMO=1 ZAMAN_DEBUG_ERA=pharaonic ZAMAN_DEBUG_DIALOGUE=neferet godot --path game res://scenes/eras/pharaonic.tscn`
- [ ] V16.2: how the NPC brain feels in play: threaten an NPC twice (e.g. "انطق والا هضربك") and check the cold reply, then be polite and check the warm hint line from the inner voice; wait 3 minutes without progress for the stuck nudge; with F2 the Guard Inspector shows trust/fear and accepted or dropped actions. Run: godot --path game
- [ ] V16.4: read the new Clock Room intro (6 lines, no voice yet), the prehistoric court cross-exam of Tita (her "الكهف بارد" line broken by soot + herbs) and the new Forger finale line (no voice yet; voice it if kept). Run: godot --path game -> New Game. Story: docs/STORY_BIBLE.md
- [ ] V10.1: new credits button (bottom-left of title) and its panel; run: godot --path game , then press المصادر
- [ ] V13.1: compare docs/screens/v13/montage/pass1/*.jpg and pass2/*.jpg (before|after): pharaonic sand less orange, fatimid contrast/stone fountain, FOV 50, title without disabled "كمّل", dialogue name beside the portrait. Run: godot --path game (new game, walk into each era).
- [ ] V13.1: arrival card now sits under the compass (docs/screens/v13/after3/pharaonic_1_arrival.png) and the court lines changed (after3/ui_court.png). Run: godot --path game
- [ ] V11.4: read the rebuilt proposal (docs/submission/AIH26_T1_UN_ZamanDetective.pdf, sections 4, 6, 9). Its 4 screenshots (docs/screens/0*.png) still show the OLD 2D build, and "painted backdrops for all 15 locations" describes that 2D art: refresh with 3D captures before submitting (python tools/build_proposal.py).
- [ ] V16.6: read the rebuilt proposal PDF (docs/submission/AIH26_T1_UN_ZamanDetective.pdf): 4 screenshots now from the 3D build (Guard Inspector, pharaonic arrival, court, notebook) at 62 mm; awards paragraph and section 6. Also finish a case and check the new "المصدر: ..." line on the end card: ZAMAN_DEBUG_ERA=pharaonic godot --path game
- [ ] V10.2: web light default + 3D switch: `python -m http.server 8080 -d dist/web2d` (copy dist/web to dist/web2d/3d first), open http://localhost:8080 (2D) and http://localhost:8080/?mode=3d (3D) in a private window.
- [ ] V10.2: on a weak GPU run `godot --path game`; if FPS stays under 40 the graphics should go light, then 2D with a notice; check the 2D screen looks right and F10 brings 3D back.

- [ ] V13.4: real-Chrome check of the web build (load time, sound, Arabic, 3D smoothness): `python tools/build_web.py` then `python -m http.server 8080 -d dist/web2d` and open http://localhost:8080 and http://localhost:8080/?mode=3d
- [ ] V10.3: read the rebuilt PDF (new screenshots) and play the freeze build: dist/windows/ZamanDetective.exe (or godot --path game), network off.
- [ ] V17.4: watch one fault yourself: powershell -File tools\qa\chaos.ps1 -Window 20 -Rows slow_15s ; then stop the backend, play the Pharaonic NPC (godot --path game) and check the replies still feel normal.

- [ ] V13.3: next-step card (try difficulty قصة in settings: longer text, check nothing overlaps), the first-person and "come back later" lines in offline mode, and the court pointer once all clues are found. Run: godot --path game
- [ ] V12.8: final screens docs/screens/v12/after/final/*.png (14 views) and the text fixes in docs/archive/READTHROUGH_V12_8.md; in the finale (docs/screens/v12/after/final/finale.png) the story text sits over the clock hands with no backing panel, judge readability. Re-capture: powershell -File tools/capture_views.ps1 -Out docs/screens/v12/after/final -Only finale,ui_endcard,pharaonic_6_dialogue
- [ ] V12.7: LISTEN to the new mix (music now the long era loops instead of sub-second clicks, all clips levelled, 3D footsteps per surface, button clicks, music ducking under speech, hub archivist lines in sequence, court gavel then verdict). Run `godot --path game`, walk in each era (dock vs market vs ramp), open the court; numbers in docs/AUDIO_LOUDNESS.md, changes in docs/archive/AUDIO_SYNC_V12_7.md. If buttons clicking twice anywhere sounds wrong, add that button to group no_click.

- [ ] V13.5: proposal PDF (5 pages): read it through; the 4 screenshots are now 53 mm wide to fit, check they are readable at 100% zoom: start docs/submission/AIH26_T1_UN_ZamanDetective.pdf
- [ ] V18.1: listen to the 19 clips remade with Gemini TTS (they replace the V17.2 edge-tts ones). Kore is used for the Archivist, inner voice, history notes AND the Forger (a male villain), matching the older approved clips, although HANDOFF_NOTES says Kore is not your pick for narrator lines. The 6 Fatimid *_t voices (Orus, Aoede, Algenib, Fenrir, Charon, Iapetus) come from content/voice_live.yaml because the greeting clips record no voice name: do they match each greeting? Samples: `start docs\voice_samples\best_voice_d55d56904d.ogg` (also middle_*.ogg, worst_*.ogg). All 19: tools/audio/free_audio_manifest.json. In game: `godot --path game`
- [ ] V17.3: listen to live NPC reply voices (edge-tts/Gemini via backend /tts, and the device voice fallback): start the backend (cd backend; uvicorn app.main:app --port 8000), then godot --path game, ask any NPC a free question; also turn off 'صوت الشخصيات في الحوار' in Settings. Check pace/pitch per character (content/voice_live.yaml) and that device voice loudness matches. Numbers: docs/VOICE_LIVE.md
- [ ] V13.6: court screen on a wrong move / a win, proposal's 4 screenshots (now one small row, check readability), finale text behind the buttons. Run: dist\windows\ZamanDetective.exe ; open docs\submission\AIH26_T1_UN_ZamanDetective.pdf
