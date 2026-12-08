# V17.3 live voice: measured latency and loudness

**V18.1 (5 Dec):** edge-tts is now disabled by default (`ENABLE_EDGE_TTS=1` re-enables it). The chain is: cached or pre-generated clip, Gemini TTS (all keys, one retry per key), device voice, text. The tables below were measured while edge-tts was on and are kept as history: Gemini alone rarely answers inside 1.5 s from this connection (4-15 s), so a first-time free-form line now usually gets the device voice or text, and the late Gemini answer is cached for the next time. Not re-measured since the change.

Measured 2026-12-05 18:44 by `python tools/qa/tts_latency.py` on the dev laptop (home internet). Gemini keys configured: 4. Reproduce with the same command.

## Each provider alone (no timeout; time from request to normalised WAV)

| npc | provider | seconds | speech RMS dBFS | result |
|---|---|---|---|---|
| oba | gemini | 15.00 | - | TimeoutError |
| oba | edge | 2.55 | -20.0 | ok |
| tita | gemini | 15.00 | - | TimeoutError |
| tita | edge | 1.48 | -20.0 | ok |
| senenmut | gemini | 15.02 | - | TimeoutError |
| senenmut | edge | 8.01 | -20.0 | ok |
| meryt | gemini | 15.00 | - | TimeoutError |
| meryt | edge | 1.41 | -20.1 | ok |
| tariq | gemini | 15.00 | - | TimeoutError |
| tariq | edge | 1.53 | -20.0 | ok |
| qadi_ibrahim | gemini | 12.61 | -20.0 | ok |
| qadi_ibrahim | edge | 9.56 | -20.0 | ok |

- gemini: 1/6 ok, median 12.61 s, max 12.61 s

- edge: 6/6 ok, median 2.04 s, max 9.56 s
- loudness after normalisation: spread 0.09 dB over 7 results (target -20 dBFS speech RMS)

## The real chain (first provider 1.5 s, total 2.5 s, raced in order): fresh cache, then the same line 15 s later

| npc | first: source | first: seconds | repeat: source | repeat: seconds |
|---|---|---|---|---|
| oba | edge | 1.86 | cache | 0.000 |
| tita | edge | 1.80 | cache | 0.000 |
| senenmut | edge | 1.45 | cache | 0.000 |
| meryt | none | 1.50 | cache | 0.000 |
| tariq | edge | 1.45 | cache | 0.000 |
| qadi_ibrahim | none | 1.50 | cache | 0.000 |

- chain voiced 4/6 new lines inside the budget; worst 1.86 s; repeats served from cache in at most 0 ms.
- Added latency for the player: none for the text (it is shown first, voice starts when ready). In the client the cloud gets 2.0 s, then the device voice; anything later than 2.5 s is skipped for that reply.

One-off model check (same day, one short line, 25 s timeout): gemini-3.8-flash-tts 4.05 s, gemini-2.5-flash-preview-tts 15.56 s. The default is now gemini-3.8-flash-tts; the tables above used 2.5-flash-preview-tts. Either way Gemini rarely wins the 1.5 s race from this connection, so edge-tts answers first and Gemini late answers fill the cache.
