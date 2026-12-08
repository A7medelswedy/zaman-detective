# V15.1 retrain (RTX 3050 Ti, 4 GB). The earlier runs used --max-seq 512 and cut off the replies.
# Usage:  powershell -ExecutionPolicy Bypass -File tools\retrain_v15.ps1
# Needs C:\venvs\zaman-train (made by tools\train_local.ps1). Uses data\dialogues\dataset_v2 when
# tools\gen_weak_data.py has made it, else the original split. The old model files are not touched.
$ErrorActionPreference = "Continue"
$Root = Split-Path -Parent $PSScriptRoot
Set-Location $Root
$py = "C:\venvs\zaman-train\Scripts\python.exe"
if (-not (Test-Path $py)) { Write-Host "Missing $py - run tools\train_local.ps1 once to build it." -ForegroundColor Red; exit 2 }
$Data = "data\dialogues\dataset_v2"
if (-not (Test-Path "$Data\train.jsonl")) { $Data = "data\dialogues\dataset" }
Write-Host "Training on $Data (several hours). On out-of-memory add: --rank 8" -ForegroundColor Cyan
& $py training\train_lora.py --base unsloth/Qwen2.5-1.5B-Instruct-bnb-4bit --data-dir $Data `
    --out training\outputs\zaman-lora-1p5b-v2 --max-seq 1152 --batch 1 --grad-accum 16 --rank 16 --gguf=
if ($LASTEXITCODE -ne 0) { Write-Host "Training failed." -ForegroundColor Red; exit 3 }
& powershell -ExecutionPolicy Bypass -File tools\export_gguf_1p5b.ps1 -Run zaman-lora-1p5b-v2 -Gguf zaman-npc-1p5b-v2-q8_0.gguf
if ($LASTEXITCODE -ne 0) { exit 4 }
Write-Host "Now evaluate:" -ForegroundColor Green
Write-Host "  C:\venvs\zaman\Scripts\python.exe tools\qa\local_eval.py v2 --layers local hybrid --model models\zaman-npc-1p5b-v2-q8_0.gguf"
Write-Host "  C:\venvs\zaman\Scripts\python.exe tools\qa\judge_dump.py backend\eval\local_v2.jsonl"
