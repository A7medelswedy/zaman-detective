# NEEDS_HUMAN (rewritten 30 Nov 2026 night; everything not listed here is done or assigned to the autopilot)

Deadline: Thu 3 Dec 2026, 23:59 Cairo. Plan to submit on the morning of 3 Dec. Team and dean's letter are already handled.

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
