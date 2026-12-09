---
title: Zaman Detective AI
emoji: 🏺
colorFrom: yellow
colorTo: red
sdk: docker
app_port: 7860
pinned: false
license: mit
short_description: AI service (NPC dialogue) for the Zaman Detective game
---

# Zaman Detective AI service

FastAPI service that phrases NPC dialogue for the game Zaman Detective (AOU AI Hackathon 2026, team Vape Coders).
The game decides every fact; this service only writes the words, and the game falls back to its offline bank
if the service is down. Health check: `/health`.

Secrets (Space settings > Variables and secrets, never in files): `GEMINI_API_KEYS` (comma-separated, rotated on 429).
Optional: `OPENAI_COMPAT_PROVIDERS` + `GROQ_API_KEY` / `OPENROUTER_API_KEY` as a free fallback.
