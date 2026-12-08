# What is NOT in the slim archive, and how it was made

The slim copy of the project (`zaman-v2-slim.zip`) leaves out the large binary files and the build caches, so it can be uploaded over a slow line. This file says what each excluded item is, how we produced it, and how to rebuild it. The full copy (`zaman-v2.rar`) contains everything.

| Excluded path | Size (approx.) | What it is | Rebuildable? |
|---|---|---|---|
| `training/outputs/zaman-lora/merged/` | ~1.0 GB | Our fine-tuned model merged into the fp16 base (safetensors) | Yes, from the LoRA adapter |
| `models/zaman-npc-q8_0.gguf` | ~0.53 GB | The model the game runs locally (GGUF, Q8_0) | Yes, from `merged/` |
| `training/outputs/zaman-lora/checkpoint-345/`, `checkpoint-690/` | ~0.1 GB | Training checkpoints (optimizer state, adapter) | Only by retraining; not needed to run |
| `dist/windows/ZamanDetective.exe` | ~0.13 GB | Windows build of the game | Yes, Godot export |
| `dist/web/` | ~0.06 GB | Web build (wasm + pck) of the demo | Yes, Godot export |
| `training/llama.cpp/` | ~0.15 GB | Third-party llama.cpp source and prebuilt Windows binaries | Yes, downloaded by script |
| `game/.godot/` | a few hundred MB | Godot import cache | Yes, regenerated on first open |
| `unsloth_compiled_cache/`, `__pycache__/`, `.pytest_cache/` | small | Auto-generated caches | Yes |

What **is** in the slim archive and is small: the LoRA adapter (`training/outputs/zaman-lora/lora/`, ~47 MB, if you keep that folder), all source code, the dataset files, tests, docs, art and audio assets, `render.yaml` and the proposal builder.

## 1. The model (Zaman NPC)

**What it is.** A small Egyptian-Arabic dialogue model that voices the era-bounded NPCs (Prehistoric, Pharaonic, Fatimid). It never decides what is true: truth lives in deterministic game code, and every reply passes the same guards as the cloud model's. Full details, metrics and limitations are in `docs/MODEL_CARD.md`; the training plan and what was actually run are in `docs/FINETUNE.md`; the data is described in `docs/DATASET.md`.

**How we made it.**
1. **Data.** `tools/gen_dataset.py` and `tools/merge_dataset.py` build `data/dialogues/`: 1,070 gold rows authored by Claude (Anthropic) and validated by our guards (`tools/validator.py`), plus 3,536 template rows composed from our own era YAML. Split by held-out NPC (one NPC per era never appears in training): 5,590 train rows (3,840 unique, gold rows repeated 3x) / 202 validation / 564 test. About 31.9% of training rows are adversarial (anachronism probes and prompt-injection attempts with in-character refusals). No personal data; no Gemini-generated rows.
2. **Training.** `tools/train_local.ps1` runs `training/train_lora.py`: QLoRA (4-bit) with Unsloth and TRL on the base `unsloth/Qwen2.5-0.5B-Instruct-bnb-4bit` (Qwen2.5-0.5B-Instruct, Apache-2.0 per its model card; verify on Hugging Face before redistributing weights). LoRA rank 16, learning rate 2e-4, 2 epochs, max sequence 512, batch 1 with gradient accumulation 16, seed 42. Hardware: one NVIDIA RTX 3050 Ti Laptop GPU (4 GB). Final eval loss 0.0156 (see `training/outputs/zaman-lora/train_metrics.json`). Checkpoints were saved at steps 345 and 690 (the end of epochs 1 and 2).
3. **Merge and export.** `tools/export_gguf.ps1` merges the LoRA into the fp16 base on CPU (`merged/`), then converts with llama.cpp `convert_hf_to_gguf.py --outtype q8_0` to `models/zaman-npc-q8_0.gguf` (about 525 MB). We used Q8_0 because it is near-lossless and needs no separate quantize binary; the plan's Q4_K_M was not used.
4. **Serving.** `tools/get_llama_server.ps1` downloads a prebuilt Windows CPU `llama-server` into `training/llama.cpp/bin` and prints the command. We serve on port 8081 (`-c 2048`); the backend reads `LOCAL_LLM_URL=http://127.0.0.1:8081/v1`. Speed on a laptop CPU: about 36 to 42 tokens/s, about 2 s per reply.
5. **Evaluation.** `backend/eval/compare_providers.py` runs the same probes and guards against the local model, Gemini and the offline bank, and writes `docs/EVAL_LOCAL_VS_CLOUD.md` and `backend/eval/compare_report.json`. Honest result: the local model did **not** meet our promotion gate for primary (schema validity below 98%, era leak above the cloud's), so it is the **second layer** after Gemini and a fully offline fallback.

**Where it sits in the system.** Conversation chain: Gemini, then this model, then OpenAI (optional), then the offline bank of pre-written replies. The offline bank keeps the game playable with no network.

**Rebuild the model from scratch.**
```powershell
# 1) train (needs the CUDA venv C:\venvs\zaman-train and a GPU)
powershell -ExecutionPolicy Bypass -File tools\train_local.ps1
# 2) merge + GGUF (uses training\outputs\zaman-lora\lora)
powershell -ExecutionPolicy Bypass -File tools\export_gguf.ps1
# 3) llama-server
powershell -ExecutionPolicy Bypass -File tools\get_llama_server.ps1
# 4) measure
cd backend; python -m eval.compare_providers
```
If only the LoRA adapter is kept, steps 2 to 4 are enough: step 2 recreates `merged/` and the `.gguf` (it downloads the base model and the llama.cpp conversion script, so it needs internet).

**Hosting the weights.** GitHub rejects files over 100 MB, so the `.gguf` and `merged/` weights are not committed. Plan: upload `zaman-npc-q8_0.gguf` to a Hugging Face model repo and link it from the README: `HF_LINK_TODO`. Before publishing, double-check the Qwen2.5-0.5B-Instruct licence on its model card.

**Integrity check (run on the full copy).**
```powershell
Get-FileHash models\zaman-npc-q8_0.gguf -Algorithm SHA256
Get-FileHash training\outputs\zaman-lora\merged\model.safetensors -Algorithm SHA256
```
Paste the hashes here once computed:
- `zaman-npc-q8_0.gguf` SHA-256: `TODO`
- `merged/model.safetensors` SHA-256: `TODO`

## 2. Game builds (`dist/`)

- **Windows exe** (`dist/windows/ZamanDetective.exe`, ~126 MB): a Godot 4 export using the presets in `game/export_presets.cfg`. Rebuild with the Godot console binary, for example `godot --headless --path game --export-release "<preset name>" ..\dist\windows\ZamanDetective.exe` (use the preset names from `export_presets.cfg`). Requires the export templates installed.
- **Web build** (`dist/web/`: `index.html`, `index.js`, `index.pck` ~17 MB, `index.wasm` ~40 MB): Godot web export with lossy texture import (quality 0.85) to keep the size reasonable. A web page cannot read environment variables, so the backend URL comes from `?backend=https://...`, `window.ZAMAN_BACKEND` or the `WEB_BACKEND` constant in `game/scripts/ai/ai_client.gd`. The backend itself deploys on Render using `render.yaml`. A free Render instance sleeps when idle, so the first request after a pause is slow.
- To rebuild after changing the game, re-export both presets; the autopilot task V9.4 does this and rebuilds the proposal.

## 3. Generated images

The art in `game/assets/art/generated/` **is** included in the slim archive. It was generated with FLUX.1 schnell through the Cloudflare route of our router and, for some portraits, Pollinations; every asset's provenance is logged in `docs/ASSETS.md` and `docs/CREDITS.md`. Regenerate one asset with `python tools/assets/gen_images.py --only <asset_id> --force` (needs the matching API key in your own environment; keys are never committed).

## 4. Third-party tools in `training/llama.cpp/`

llama.cpp (ggml-org, MIT licence) is used only as a tool: the `convert_hf_to_gguf.py` script and the prebuilt `llama-server.exe`. It is not our work and is downloaded by `tools/get_llama_server.ps1` and `tools/export_gguf.ps1`; the `src.zip` and `bin.zip` inside are just download leftovers.

## 5. Secrets

The full copy (`zaman-v2.rar`) contains `backend/.env` and `tools/providers.local.json`. The slim copy may too. **Share either only with a specific person, never with "anyone with the link", and delete it after use.** Keys must never be committed to git; `.gitignore` covers them.
