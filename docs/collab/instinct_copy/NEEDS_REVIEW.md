# NEEDS_REVIEW (things the human should look at / listen to)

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
- [ ] V8.1: after generating, look at game/assets/art/generated/*/test_*.png and judge the era styles in docs/ART_DIRECTION.md.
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
