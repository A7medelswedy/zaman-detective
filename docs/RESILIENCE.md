# Resilience: fault-injection table (V17.4)

"100 percent" here means **the game never breaks**, which we can prove by injecting each fault and playing.
It does not mean third parties (Gemini, the network, the host) never fail; they do, and the game hides it.

## How it is measured

`powershell -File tools\qa\chaos.ps1` (about 25 minutes; `-Window 20 -Rows baseline,slow_15s` for a subset).
For every row it:

1. starts **the real backend** (`tools/qa/run_backend.py`, port 8020, keys from `backend/.env`) with the fault in
   its environment, plus a fault proxy (`tools/qa/chaos_proxy.py`) when the row needs one: a delay in front of
   `/npc/talk`, or a fake Gemini endpoint (`GEMINI_BASE_URL`) that answers 429 or 401 to every key;
2. runs **the game** headless on `game/qa/chaos_run.tscn`, which applies the client-side fault (damaged or
   deleted `user://` files, missing assets), boots the title on those files, opens the Pharaonic era, walks up to
   the first NPC and **types three questions into the real dialogue panel** (panel → `AIClient` over HTTP →
   `AIRouter` + TruthGate → panel), then keeps the scene running until the window after the fault has passed;
3. records who served each reply, the music that played, the time from "send" to the first text, every frame
   time, any visible text that looks like an error (error/null/HTTP/429/timeout/خطأ/فشل...), any popup window,
   voice overlap (two voices together for 250 ms or more) and music silence longer than 1 s;
4. writes `docs/resilience/<row>.json`; `tools/qa/chaos_table.py` rebuilds the table below.

A row **passes** when all three replies are shown, no frame is over 50 ms, the first text arrives within 8 s,
there is no error text, popup, voice overlap or music gap over 1 s. Every `user://` file is backed up first and
restored after the row.

**Limits (honest):** frame times are measured headless, so they catch main-thread stalls (script, file IO, HTTP
handling, JSON) but not GPU rendering; the GPU side is covered by the perf gate (docs/QUALITY_GATE.md).
Audio runs on Godot's dummy driver, so "music playing" means the player node is playing, not that a speaker
made sound.

## What each row injects

| row | fault (how) |
|---|---|
| baseline | nothing: real backend with the keys in backend/.env (local layer pinned to a dead port in every row) |
| no_internet | backend's outbound HTTP(S) goes through a dead proxy (`HTTPS_PROXY=http://127.0.0.1:9`) |
| no_keys | every key and the local URL blank: the backend only has its mock layer |
| wrong_keys_401 | `GEMINI_BASE_URL` = fake endpoint answering 401 "API key not valid" to every key |
| gemini_429_all | `GEMINI_BASE_URL` = fake endpoint answering 429 RESOURCE_EXHAUSTED to every key and model |
| backend_down | no backend process at all (the client points at a closed port) |
| local_down | `PRIMARY_PROVIDER=local` with llama-server down: the local layer fails first, Gemini behind it |
| slow_6s / slow_15s | a proxy between game and backend delays every `/npc/talk` by 6 s / 15 s (`/health` stays fast, the worst case: the game believes it is online) |
| tts_down | the game has no live TTS yet (V17.3 is open): AI replies are text by design, scripted clips are local files, so no network voice can fail. The row runs the normal scene to prove nothing waits on voice |
| missing_audio | music, SFX, voice line and NPC clip requested by ids that have no file |
| missing_image | portrait for an unknown NPC and a missing image path |
| corrupt_save | save slots 1-3 damaged three ways (wrong types everywhere, cut off mid-write, binary junk), prefs/audio/quality files with wrong types |
| settings_deleted | prefs.json, audio.json, quality.cfg deleted |
| first_launch | every user:// profile file removed (first run on a new machine) |
| web_no_backend | the client's backend URL is empty, as in a web build with no backend configured: no request is ever sent. The real web build was also checked in headless Chromium with the backend down (V13.4, docs/screens/v13/web) |

## Fixes made by this task (each found by a row or by test_resilience.gd)

1. **slow_15s**: before this task the game waited up to 10 s (the HTTP timeout) for a slow reply; with a first
   7 s deadline the trial run still waited again on the third question, because the fast `/health` probe
   switched the AI back on at once. Now `AIRouter` stops waiting after 6 s (the bank answers, the late
   reply is dropped) and skips the remote for 60 s after a missed deadline.
2. **no_keys**: the backend answered with its mock ("اسأل بوضوح يا غريب...") to every question, a monotone
   reply with no clues, worse than the bank. The client now treats a mock-only `/health` chain as offline.
3. **corrupt_save**: a save with wrong types raised script errors in `load_game` and in `EvidenceBoard`,
   `ItemEngine`, `NpcBrain`, `Rumors`... (`from_dict`), and loading stopped half way. All loaders now go
   through `SaveSafe` (keeps the sane part, drops the rest) and parse quietly; prefs, audio and quality
   files fall back to defaults per field.
4. Backend: a blank `OPENAI_API_KEY` or `LOCAL_LLM_URL` used to build a provider that could never work; blank
   now means not configured. `GEMINI_BASE_URL` added for fault injection.

## Results

<!-- CHAOS:START -->
| fault | playable | served the 3 replies | sound | first text max (ms) | frame max ms / over 50 ms | error text or popups | worst case | result |
|---|---|---|---|---|---|---|---|---|
| baseline | yes | bank (deadline), bank (slow_cooldown), bank (slow_cooldown) | music:pharaonic=playing | 6017 | 21.7 / 0 | 0 | slower reply (6.0 s) | PASS |
| no_internet | yes | bank (deadline), bank (slow_cooldown), bank (slow_cooldown) | music:pharaonic=playing | 6019 | 20.9 / 0 | 0 | slower reply (6.0 s) | PASS |
| no_keys | yes | bank (no_backend), bank (no_backend), bank (no_backend) | music:pharaonic=playing | 295 | 20.8 / 0 | 0 | none | PASS |
| wrong_keys_401 | yes | bank (backend_failed), bank (no_backend), bank (backend_failed) | music:pharaonic=playing | 5099 | 20.7 / 0 | 0 | slower reply (5.1 s) | PASS |
| gemini_429_all | yes | bank (deadline), bank (slow_cooldown), bank (slow_cooldown) | music:pharaonic=playing | 6016 | 20.9 / 0 | 0 | slower reply (6.0 s) | PASS |
| backend_down | yes | bank (no_backend), bank (no_backend), bank (no_backend) | music:pharaonic=playing | 296 | 20.7 / 0 | 0 | none | PASS |
| local_down | yes | gemini, gemini, gemini | music:pharaonic=playing | 3921 | 24.0 / 0 | 0 | slower reply (3.9 s) | PASS |
| slow_6s | yes | bank (deadline), bank (slow_cooldown), bank (slow_cooldown) | music:pharaonic=playing | 6016 | 20.9 / 0 | 0 | slower reply (6.0 s) | PASS |
| slow_15s | yes | bank (deadline), bank (slow_cooldown), bank (slow_cooldown) | music:pharaonic=playing | 6016 | 20.8 / 0 | 0 | slower reply (6.0 s) | PASS |
| tts_down | yes | gemini, gemini, gemini | music:pharaonic=playing | 1863 | 23.3 / 0 | 0 | none | PASS |
| missing_audio | yes | gemini, gemini, gemini | music:chaos_missing_track=playing | 2091 | 23.6 / 0 | 0 | none | PASS |
| missing_image | yes | bank (deadline), bank (slow_cooldown), bank (slow_cooldown) | music:pharaonic=playing | 6017 | 20.7 / 0 | 0 | slower reply (6.0 s) | PASS |
| corrupt_save | yes | bank (deadline), bank (slow_cooldown), bank (slow_cooldown) | music:pharaonic=playing | 6016 | 20.8 / 0 | 0 | slower reply (6.0 s) | PASS |
| settings_deleted | yes | gemini, gemini, gemini | music:pharaonic=playing | 2425 | 24.1 / 0 | 0 | none | PASS |
| first_launch | yes | gemini, gemini, gemini | music:pharaonic=playing | 2132 | 23.2 / 0 | 0 | none | PASS |
| web_no_backend | yes | bank (no_backend), bank (no_backend), bank (no_backend) | music:pharaonic=playing | 295 | 21.6 / 0 | 0 | none | PASS |
<!-- CHAOS:END -->

## Reading the run of 5 Dec 2026 (16 rows, 16 PASS)

- During this run Gemini itself was slow (backend log: `TimeoutError` at 5 s on several turns), so rows that
  should be served by Gemini (baseline, missing_image, corrupt_save) hit the 6 s client deadline on the first
  question and the bank answered the next two (60 s cooldown). That is the real-world slow-provider case, and it
  passed: the player waited at most 6.0 s once and never saw an error. On an earlier trial the same baseline
  row was served by Gemini three times (2.3 s max).
- Worst first text across all rows: 6.02 s (limit 8 s). Worst frame across all rows: 24.1 ms (limit 50 ms),
  0 frames over 50 ms, 0 error texts, 0 popups, 0 voice overlap, no music gap over 1 s.
- Row names in the sound column are the ids the scene asked for (`chaos_missing_track` has no file; the row's
  notes say the music player was still playing afterwards and the measured music gap was 0 ms).
- Remaining (honest): fail-fast on 429/401 would cut the 5-6 s wait on those rows (the backend now walks every
  key/provider before the client deadline fires); TTS rows will need a re-run when live TTS (V17.3) lands.
