# AI service: layers, settings, resilience

## The chain
1. **Gemini**, all keys: for each model, every usable key round-robin, then the next model.
2. **OpenAI-compatible providers** from `OPENAI_COMPAT_PROVIDERS`, in list order.
3. **OpenAI**, only if `OPENAI_API_KEY` is set (paid).
4. **Local model** (our fine-tune on llama.cpp).
5. **Offline bank**, inside the game client. The backend answers 503 and the game carries on.

Every LLM reply from layers 1 to 4 passes the same guards (schema, allowed facts, semantic leak check).
`PRIMARY_PROVIDER=gemini|openai|local` moves one layer to the front. The repeated-question cache runs before layer 1.

## Failure rules
| Event | Effect |
|---|---|
| Gemini 429, per minute | that key is parked for that model for the rest of the minute; next key, then next model |
| Gemini 429, daily quota | the same, for one hour |
| Gemini 401/403 or invalid key | the key is dropped until restart |
| Gemini 404 / 5xx / timeout | the model is dropped / rested 60 s / skipped for this turn |
| Compat provider 429 / 401 / 403 | parked as above / dropped until restart |
| A layer raises | it is skipped for 60 s (never the last layer) |

Quota is counted per Google project and per model, so parking is per (key, model). Extra keys only help when
they come from different projects.

Time budget: 9.5 s per turn on the server. The primary gets `PRIMARY_TIMEOUT` (default 6 s), capped at
5 s when the local model is the last layer. A hanging middle layer gets 60% of what is left.
V17.4: the **game** stops waiting after 6 s (`AIRouter.REMOTE_DEADLINE_S`): the offline bank answers, the late
reply is dropped, and the remote is skipped for 60 s (`SLOW_COOLDOWN_S`) so a slow link costs one slower turn,
not one per question. A backend whose `/health` chain is only `mock` (no keys, no local model) counts as
offline in the game, because the bank is case-aware and the mock is one canned line.

## Environment (backend/.env and the Render dashboard only)
`GEMINI_API_KEY`, `GEMINI_API_KEYS` (comma list), `GEMINI_MODELS`, `OPENAI_API_KEY`, `OPENAI_MODEL`,
`OPENAI_COMPAT_PROVIDERS`, `PRIMARY_PROVIDER`, `PRIMARY_TIMEOUT`, `LOCAL_LLM_URL`, `LOCAL_LLM_MODEL`,
`LOCAL_AUTOSTART`, `CORS_ORIGINS`, `GEMINI_BASE_URL` (default `https://generativelanguage.googleapis.com`;
only the fault-injection run points it at `tools/qa/chaos_proxy.py`). A blank (spaces only) key or
`LOCAL_LLM_URL` counts as not configured. See docs/RESILIENCE.md.

`OPENAI_COMPAT_PROVIDERS` is one line of JSON. `key_env` names the variable that holds the key.
Model ids change often: **check each provider's model list before using these examples** (not verified here, no keys).

```
OPENAI_COMPAT_PROVIDERS=[{"name":"groq","base_url":"https://api.groq.com/openai/v1","key_env":"GROQ_API_KEY","model":"llama-3.3-70b-versatile"},{"name":"openrouter","base_url":"https://openrouter.ai/api/v1","key_env":"OPENROUTER_API_KEY","model":"meta-llama/llama-3.3-70b-instruct:free"},{"name":"cerebras","base_url":"https://api.cerebras.ai/v1","key_env":"CEREBRAS_API_KEY","model":"llama-3.3-70b"},{"name":"mistral","base_url":"https://api.mistral.ai/v1","key_env":"MISTRAL_API_KEY","model":"mistral-small-latest"},{"name":"cloudflare","base_url":"https://api.cloudflare.com/client/v4/accounts/ACCOUNT_ID/ai/v1","key_env":"CLOUDFLARE_API_TOKEN","model":"@cf/meta/llama-3.3-70b-instruct-fp8-fast"}]
```

An entry whose key variable is empty is skipped with a warning.

## Live voice for NPC replies (V17.3)
Client `game/scripts/ai/voice_chain.gd`, called by `era_scene.gd` right after a reply's text is shown (the text
never waits for voice). The reply it speaks is `AIRouter`'s final `say`, which already passed the schema and truth
guard, so a blocked line is never spoken. Levels, best first, each falls silently to the next:
1. **clip**: a pre-generated clip for that exact line (`Sound.has_voice`, offline).
2. **cloud**: `POST /tts {npc_id, text, voice}` -> 200 mono 16-bit WAV (speech RMS normalised to -20 dBFS, so no
   provider is louder) or 204 (no voice in budget; never an error). Backend `backend/app/tts.py`: Gemini TTS
   on every key (each failing key is retried once after a 0.4 s pause; a second 429 parks it until the next
   UTC day). Order overall: cached or pre-generated clip, Gemini TTS, device voice, text only. edge-tts is the
   last resort and is OFF unless `ENABLE_EDGE_TTS=1` (and `pip install edge-tts`). Results are cached on disk
   by (npc, voice, text); a late answer keeps running and fills the cache. `/tts/warm` pre-generates the era's
   greeting and "don't know" lines at scene load. The client waits 2.0 s, keeps its own breaker and memory cache.
3. **engine**: `DisplayServer.tts_speak` with the best Arabic device/browser voice (ar-EG first), rate and pitch
   from the NPC profile, music ducked for its estimated length (`project.godot audio/general/text_to_speech=true`).
4. **text** only.
Voice identity per character: `content/voice_live.yaml` -> `python tools/build_voice_profiles.py` ->
`game/data/voice_profiles.json` (edge voice + rate + pitch, closest Gemini voice, derived engine rate/pitch).
Rules: one voice at a time through `VoiceGate` (fades, ducking); a new question, closing the dialogue or any other
voice cancels a pending reply voice; anything later than 2.5 s is skipped for that reply and never played late.
Settings: "صوت الشخصيات في الحوار" (`prefs.voice_replies`); the offline toggle also stops the cloud level.
Test switches: env `ZAMAN_VOICE_OFF=clip,cloud,engine` (client). Client log: `user://logs/voice.jsonl`
(`added_ms` per reply); backend log: `backend/logs/tts.jsonl`. Measured numbers: `docs/VOICE_LIVE.md`
(`python tools/qa/tts_latency.py`).

Env (backend): `TTS_ENABLED` (1), `TTS_PROVIDERS` (`gemini,edge`; `edge` ignored unless `ENABLE_EDGE_TTS=1`), `TTS_PROVIDER_TIMEOUT` (1.5), `TTS_BUDGET` (2.5),
`TTS_LATE_TIMEOUT` (15, how long a late answer may run to fill the cache), `TTS_BREAKER_FAILS` (2),
`TTS_BREAKER_SECS` (60), `TTS_CACHE_DIR` (`backend/cache/tts`), `GEMINI_TTS_MODEL`
(`gemini-3.8-flash-tts`, same as tools/gen_gemini_voice.py); keys from `GEMINI_API_KEYS` / `GEMINI_API_KEY`.

## Local model
On startup, and again from `/health` when it is down (at most once a minute), the backend starts
`training/llama.cpp/bin/llama-server.exe` with `models/zaman-npc-1p5b-q8_0.gguf` on port 8081. It only does this
for a loopback `LOCAL_LLM_URL`, and does nothing where the files are missing (Render).

## Checking
- `GET /health`: `status`, `chain`, and `layers` (Gemini keys alive, compat providers, local, offline bank).
  Cloud layers are not pinged, so "alive" means "not known to be bad".
- `python tools/qa/ai_check.py`: one real request per layer.
- `python tools/qa/local_autostart_check.py`: really starts and stops a second model server on port 8082.
- `powershell -ExecutionPolicy Bypass -File tools\start_stack.ps1 -NoGame`: starts the whole stack.
