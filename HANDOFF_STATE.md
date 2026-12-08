# Handoff state, Zaman Detective v2 (محقق الزمن)
As of Dec 3, 2026, 1:00 AM (Cairo). HEAD ed170f7. Working tree clean. GUT: 46 scripts, 200 of 200 tests, 1913 asserts.
Deadlines: formal submission Dec 10. Finals Dec 28 to 29, Cairo. Event: AOU AI Summit 2026 Hackathon.

## Recent commit history (newest first)
- ed170f7 Era title card fades out as soon as a dialogue, notebook, inventory, trade, confront or accuse panel opens (no overlapping text).
- 6429596 Original intro narration (text and male voice) and the 4 original NPC greetings restored. demo_flow tour mode kept as a QA aid.
- 727401f Arrival inner voice waits for the museum intro (they overlapped).
- 57064f2 Rewritten intro and 4 re-voiced greetings (reverted in 6429596, history kept).
- 93a168e Judge scene: no second inner-voice panel over the end card. Fatimid year card no longer says Cairo twice.
- 86a8120 12 clips re-voiced and STT-checked. 5 clips that spoke the TTS style prompt aloud removed or regenerated. 6 stale clips removed.
- e9d750a, de252de Demo director (scripted player, env-gated, no effect in normal play).
- 25eeffb Voice fade in and out, music and ambience ducking under speech (voice_gate.gd). Anachronistic inner-voice jokes rewritten (WiFi, Tagamoa transport, tuk-tuk, Facebook).
- 22e7562 Leaked "verify before delivery" tags stripped from history text. Prehistoric history_note date fixed (7000 BC).
- 60e3cda, 16c3814, 834b736 Audio fixes: ambience layers low-passed and rebalanced, hard limiter on Master, one voice at a time.
Full history: `git log` (173 commits).

## Done
- Three eras (Fatimid Cairo, Pharaonic Giza, Prehistoric Nile) in 3D with a 2D illustrated fallback, tutorial, case board, court, finale, Clock Room hub.
- Voice system: one voice at a time, fades, ducking, limiter. Intro narration is the original voice.
- Wrong-era lines fixed: WiFi (prehistoric arrival), Tagamoa traffic (Pharaonic arrival), tuk-tuk (Fatimid arrival). A search of data/ and scripts/ for these words finds them only in forbidden-word lists.

## Open items
1. Clock Room Archivist: 5 lines have text and music only, no voice. Voice them after the Gemini free-tier TTS quota resets (10 requests per day per model, all four models returned 429 on Dec 2). Voice is Kore, which Ahmed has NOT picked for narrator-type lines: flag it for his ear when delivering. STT-check every clip.
2. Headless launch checks: the Pharaonic and Fatimid scenes ran clean for 150 frames. Prehistoric rendered 130 frames with no script errors. A launch of all three in one sandbox call timed out, so run them one at a time.
3. 16 old NPC greetings stay as they are (Ahmed, Dec 2, 10:01 PM). Do not re-voice.
4. AOU application needs a separate demo clip of the working project, up to 5 minutes, due with the Dec 10 application (https://www.arabou.edu.kw/AI-summit-2026/hackathon.html). Ahmed cancelled the in-progress recording on Dec 2 and told us not to raise video again. Resurface only as a pre-submit checklist item. Not production work for the build.
5. No answer yet from Ahmed on: icons, backend hosting, RTX 3050 Ti FPS measurement, application form Google sign-in, demo zip delivery (61 MB web build exceeds the Drive upload cap).
6. Model-export files (gguf, safetensors, adapter, lora) are not in the Drive v2 folder. A quiet watch on the two Drive folders keeps running and reports only if new files appear.

## Process notes
- Judge committee passes and the 6-minute capture cadence ran briefly on Dec 3 and were stopped on Ahmed's order. Passes 1 (code) and 2 (story) found nothing to change.
- Reports to Ahmed need real evidence: exact HEAD, test counts, touched files.
