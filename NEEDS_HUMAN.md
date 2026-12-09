# NEEDS_HUMAN (rewritten 30 Nov 2026 night; everything not listed here is done or assigned to the autopilot)

Deadline: 10 Dec 2026 (phase 1 extended); submit Wed 9 Dec. Current step list: docs/submission/FINAL_CHECKLIST.md (the dated sections below are older). Team and dean's letter are already handled.

## Tonight / tomorrow (Tue 1 Dec)
1. **Gemini models.** In `backend\.env` replace the `GEMINI_MODEL=` line with `GEMINI_MODELS=gemini-3.1-flash-lite,gemini-2.5-flash,gemini-3.5-flash` (the backend now fails over across the list). Re-run `cd backend; $env:LOCAL_LLM_URL="http://127.0.0.1:8081/v1"; C:\venvs\zaman\Scripts\python.exe -m eval.compare_providers` and make sure the `gemini` row has real numbers (not 0%). Then tell Claude so the proposal and README numbers are updated.
2. **Rotate leaked keys.** Delete the Pollinations key, the Cloudflare token ending `ef25` and the DeepAI key. Then check git history for keys: `git log --all -p -G "AIza|sk_[A-Za-z0-9]{20}" --oneline | Select-String "AIza|sk_"` (should print nothing).
3. **Neferet portrait (optional).** After 02:00 Cairo (Cloudflare quota resets), in a NEW PowerShell: `python tools\assets\gen_images.py --only portrait_neferet --force`.
4. **Autopilot.** Restart it once so it picks up the new `$ClaudeOnly` list. It will finish V8.2/V8.4, then V9.1 (web size), V9.2 (notebook glyph), V9.3 (exports + new screenshots + proposal rebuild). Stop it when those are ticked.

## Wed 2 Dec
5. **Clean the repo and publish.** Delete `test_output*.txt`, `test_output2.txt`, `test_output3.txt`, `zaman_proposal_part1.docx`, the old root `Zaman_Detective_Proposal.pdf`, `doc_structure.txt`, `tmp_review\`, `unsloth_compiled_cache\`. Add a `LICENSE` (MIT suggested, with the team's name). Commit, merge `v2` into `main`, push to a **public** GitHub repo. Check that no `.env`, `providers.local.json` or `.gguf` is in it.
6. **Backend online (for a live-AI demo).** Create a Render Blueprint from the repo (`render.yaml` is ready), set `GEMINI_API_KEY` in the Render dashboard only, wait for `/health` to return ok. Then either set `WEB_BACKEND` in `game/scripts/ai/ai_client.gd` to the Render URL (https, no trailing slash) before the web export, or give the demo link as `https://<netlify>/?backend=https://<render>`. Free Render sleeps: open `/health` a minute before judging. If you skip this step the web demo runs on the offline bank only.
7. **Web demo.** After V9.3 is ticked, upload `dist\web` to Netlify (drag and drop). Open the link in a private window on your phone and laptop: it must load without installing anything.
8. **Play-test once (15 min).** Title with the key art, new game, talk to an NPC (portrait + backdrop), confront with a clue, court with an objection, notebook, offline toggle (Esc), travel between eras. Write down anything odd in `NEEDS_REVIEW.md`.

## Thu 3 Dec (morning)
9. **Video, 3 minutes** (`docs/PITCH_OUTLINE.md` has the shot list). Record in OBS or Win+G, upload as Unlisted to YouTube (or a Drive link that opens for anyone), open it in a private window to confirm.
10. **Proposal cover.** Fill the `[TEAM NAME]`, `[UNIVERSITY]`, supervisor, video, demo, GitHub rows and the members table in `tools/build_proposal.py`, run `python tools\build_proposal.py`, check it is at most 5 pages after the cover, and verify the Niko Partners statistic and its citation. Copy the result to `AIH26_T1_<UN>_<TeamName>.pdf` (under 10 MB).
11. **Submit** the form (team leader only): proposal PDF, dean's letter, video link, GitHub link.

## Do not forget
- Never paste keys in chat or commit them. Keys live only in `backend\.env`, the Render dashboard and `tools\providers.local.json` (all git-ignored).
- Final round (28 to 29 Dec): technical report (10 pages), slides, 5-minute demo video, model documentation (`docs/MODEL_CARD.md` is the start).

## V10.0
- [ ] Unzip Instinct's snapshot into C:\Projects\zaman-v2-instinct (zaman-v2-code-docs-only.zip first, then every zaman-v2-assets-NN.zip into the SAME folder, see README-UNZIP.txt there). V10.0 stopped because the folder does not exist.

## V10.1
- [ ] Blocked behind V10.0: Sketchfab model licence metadata (title, author, URL, licence) lives only in Instinct's zips. After unzipping, rerun V10.1. Until licences are known, no Instinct third-party model may ship in the default build.
- (resolved 2026-12-05) V10.3: the Instinct snapshot was merged (V10.0) and the freeze build was done; remaining human steps are in docs/submission/FINAL_CHECKLIST.md.
- V10.5: the headless run could not launch the 1.5B QLoRA job (command approval denied), so nothing was trained. Run: `C:\venvs\zaman-train\Scripts\python.exe training\train_lora.py --base unsloth/Qwen2.5-1.5B-Instruct-bnb-4bit --out training\outputs\zaman-lora-1p5b --max-seq 512 --batch 1 --grad-accum 16 --rank 16 --gguf ""` (same split as the 0.5B run). On OOM retry once with `--max-seq 384 --rank 8`. Then export GGUF, serve with llama-server, run `cd backend; python -m eval.compare_providers`. The 0.5B model stays the local layer until then.

## V10.7 (human measurements, cannot be done headless)
- [ ] Measure FPS of the 3D build on the RTX 3050 Ti (Windows) and load the web build in a private Chrome window (time to first reply, load time).
  Rule: if FPS >= 45 AND the web build is light (loads < 15 s, dist/web <= 80 MB) => 3D is the default; otherwise 2D is the default (3D stays on `?mode=3d` / F10).
- [ ] Add third-party licence metadata of Instinct's 3D models to docs/CREDITS.md after V10.0 (see V10.1).

## V11.3 Gemini quota (before the demo)
- [ ] Enable billing on the Gemini key's project: free tier is 15 req/min and 500/day on flash-lite, 20/day on the other backups, so judges can land on the offline bank. Today's quota was used up by the evals.
- [ ] Set GEMINI_MODELS=gemini-3.1-flash-lite,gemini-3.5-flash-lite,gemini-3-flash-preview in backend/.env and in the Render dashboard (the old list has two unusable models).
- [ ] After the quota resets: `cd backend && python -m eval.compare_providers --layers gemini pipeline --n 1 --pace 6`.

## V14.1 Performance (needs your laptop)
- I could NOT reproduce the "can hardly move" report: the RTX 3050 Ti averaged 119-184 FPS before the changes (docs/PERF.md).
- Please tell: (1) how you start the game (editor / exported exe / web) and from which folder, (2) plugged in or on battery, was llama-server running, (3) press F3 and report the FPS, (4) Task Manager > GPU: which GPU Godot uses, (5) is it low FPS, or the character not moving (stuck on something / keys ignored)?
- If it runs on the Intel GPU: Windows Settings > Display > Graphics > add the game > High performance. F10 cycles quality.

## V14.2 sound: if you still hear nothing
Run `godot --path game`, press F3 and send the audio line at the bottom of the screen. Also say: desktop or web? Is Godot muted in Windows Volume Mixer, and which output device is the Windows default? Does Settings show "mute" ticked or any slider at 0? (Your %APPDATA%\Godot\app_userdata\Zaman Detective\audio.json was not read.)

## V14.4: one clean windowed playthrough (about 40 minutes, do not close the game window)
The last automated run was closed from outside after 3 minutes. If that was not you, say so: something else closes it.
1. `powershell -ExecutionPolicy Bypass -File tools\start_stack.ps1 -NoGame` (close any older backend first)
2. `powershell -ExecutionPolicy Bypass -File tools\qa\playthrough_window.ps1 -Out docs\screens\playtest8 -Minutes 55`
3. Pass = all three eras and the finale reported, 0 script error lines.

## V14.5 AI keys (optional but strongly advised before judging)
Keys go ONLY in `backend\.env` and the Render dashboard. Never paste them in chat. Entries and models: docs/AI_SERVICE.md.
- [ ] More Gemini keys: https://aistudio.google.com/apikey, each in a DIFFERENT Google project (quota is per project). Add `GEMINI_API_KEYS=key1,key2,key3`.
- [ ] Groq: https://console.groq.com/keys -> `GROQ_API_KEY=`
- [ ] OpenRouter: https://openrouter.ai/settings/keys -> `OPENROUTER_API_KEY=`
- [ ] Optional: Cerebras (https://cloud.cerebras.ai), Mistral free tier (https://console.mistral.ai/api-keys), Cloudflare Workers AI (https://dash.cloudflare.com, token with Workers AI permission, plus your account id).
- [ ] Add the `OPENAI_COMPAT_PROVIDERS=` line from docs/AI_SERVICE.md for the providers you created, with current model ids.
- [ ] Check: `C:\venvs\zaman\Scripts\python.exe tools\qai_check.py` (one line per layer; none should say 401 or 404).
- [ ] An older backend is still running on port 8000 (old /health format): close that window, then run `tools\start_stack.ps1` again.


## V15.1 local model (2026-12-04)
- Retrain (the real fix): both earlier LoRA runs used --max-seq 512 and cut the replies off, so the model almost never learned a reply. Plug the laptop in, then run: `powershell -ExecutionPolicy Bypass -File tools
etrain_v15.ps1` (RTX 3050 Ti, hours; on out-of-memory add --rank 8 in the script). It prints the eval commands. Do not switch the game to the new GGUF until its numbers beat the old ones; to switch, change MODEL_FILE in backend/app/local_server.py and the path in tools/start_stack.ps1.
- Before retraining (optional, needs Gemini quota): `C:\venvs\zaman\Scripts\python.exe tools\gen_weak_data.py --n 300` adds judged data for the weakest intents into data/dialogues/dataset_v2 (held-out NPCs excluded). The daily quota was spent on 2026-12-04, so this was NOT run.
- Judge scores still to measure (same reason): `C:\venvs\zaman\Scripts\python.exe tools\qa\judge_dump.py backend\eval\local_old.jsonl backend\eval\local_full.jsonl backend\eval\local_compact.jsonl`. It resumes where it stopped.

## V10.1 licences (2026-12-05)
- [ ] **V10.1** Speech clips in game/assets/audio/voice/{intro,npc,tutorial}: the repo does not record which tool/voice made them. Say which tool, voice and plan (free/paid) and check its terms allow use in a competition game; then add it to docs/CREDITS.md and proposal section 9. If it cannot be confirmed, remove or regenerate them before submission. They were NOT removed automatically because the intro narrator is a voice you chose and asked to keep.
- [ ] **V10.1** 'Giza Pyramid Complex (from Civilization VI)' (Sketchfab) was deleted (commercial-game content). It is still in git history and in any older zips/exports: before making the GitHub repo public, decide whether to rewrite history, and rebuild dist/ before sharing.
- [ ] **V10.1** game/assets/3d/props/animals/{goat,donkey}_painted.webp: the tool that painted these textures is not recorded. Confirm it (or delete them).
- [x] Audio bug found during V10.1: game/assets/audio/raw/ overrides the synth sounds, and its "music" and "ambience" files are single card/impact clicks from Kenney packs (CC0, licence fine). FIXED in V12.7 without deleting files: Sound ignores a music/amb drop-in shorter than 8 s (measured 0.1-1.3 s) and plays the long synthesised loop (docs/AUDIO_LOUDNESS.md). You may still delete raw/music_*.ogg and raw/amb_*.ogg; a real CC0 music loop dropped in raw/ (>= 8 s) is used automatically.
- [ ] **V12.7** (V18.1 update: the 6 Fatimid *_t lines are now Gemini TTS and STT-checked; only a by-ear check is left, see NEEDS_REVIEW) Missing voice lines: the 6 Fatimid NPCs have no "threatened" clip (ayyub_t, hasan_t, nassim_t, qadi_ibrahim_t, tariq_t, umm_hamdan_t in game/assets/audio/voice/npc/), so their reaction to pressure is silent; they have farewell clips (*_f.ogg) that no code plays yet. Record or generate the 6 *_t lines in the same voices (no TTS was generated in V12.7 per the task rule). Also: the era music is our own simple synth loop (assets/audio/music_*.wav); a proper CC0 Egyptian/oud loop per era dropped in tools/assets/_raw_audio + `python tools/import_raw_audio.py` would lift the feel a lot.
- [ ] **V16.5** Human evaluation (~10 min per person): two people (ideally not the developer) each fill their own table in docs/HUMAN_EVAL.md (30 NPC replies, 4 ratings each). Work alone, do not discuss before both finish, do not open docs/eval/human_eval_key.json. Then run `C:\venvs\zaman\Scripts\python.exe tools/qa/human_eval.py score` and copy the numbers into docs/EVAL_FINAL.md section 5.
- [x] **V12.8** (done 8 Dec V20: rewritten as sabotage, "الصفحة المقطوعة من ديوان القاضي") Content decision: the Fatimid follow-up case "دم في مجلس الحكم" (content/eras/fatimid.yaml ~line 722) is a murder, but CLAUDE.md §6 limits mysteries to theft, disappearance, sabotage, forgery or fraud. Keep it, or ask for it to be rewritten as e.g. a disappearance/sabotage? Also the finale choice line "اتركله كذبة واحدة تحفظ حقيقة، مقابل اعتراف الأمين" is hard to read at the moment of choice, and two history claims need a source check (list in docs/archive/READTHROUGH_V12_8.md).

## V13.5 licence audit (2026-12-05)
- [ ] **V13.5** 7 clips game/assets/audio/voice/voice_{15294cdbf0,4b48ed49b0,4cdc3b573e,6918da4041,a2c3ece0a7,c31532bfc7,ffd92bb579}.wav arrived with the 3 Dec merge: say which tool/voice made them.
- [ ] **V13.5** Check the terms of FLUX.2 klein 4B and Leonardo Phoenix 1.0 (a few portraits) and record them in docs/CREDITS.md.
- [ ] **V13.5** Add a LICENSE file (MIT is what README says you intend) before making the repo public.
- [ ] **V17.2** Music, optional, needs an account: Freesound (free account + API key) for CC0 oud/ney loops per era to replace the synth music (drop files + ATTRIBUTION rows into tools/assets/_raw_audio, then `python tools/import_raw_audio.py` and `python tools/gen_free_audio.py status`).