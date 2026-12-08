# Local QLoRA training for the Zaman NPC model (RTX 3050 Laptop, 4 GB VRAM).
# Usage:  powershell -File tools\train_local.ps1 [-Detach] [-Base 1.5b]
# -Detach opens the training in its own visible PowerShell window and returns.
# Needs data/dialogues/dataset/{train,val,test}.jsonl (V7.15). Installs only into C:\venvs\zaman-train and the repo.
param([switch]$Detach, [ValidateSet("0.5b", "1.5b")][string]$Base = "0.5b")
$ErrorActionPreference = "Stop"
$Root = Split-Path -Parent $PSScriptRoot
$Data = Join-Path $Root "data\dialogues\dataset"
foreach ($s in "train", "val", "test") {
    if (-not (Test-Path (Join-Path $Data "$s.jsonl"))) {
        Write-Host "Missing $Data\$s.jsonl - run the dataset merge (tools/merge_dataset.py) first." -ForegroundColor Red
        exit 2
    }
}
if ($Detach) {
    $args2 = "-NoExit -ExecutionPolicy Bypass -File `"$PSCommandPath`" -Base $Base"
    Start-Process powershell -ArgumentList $args2
    Write-Host "Training launched in a new window. Logs: training\logs\"
    exit 0
}
$ErrorActionPreference = "Continue"   # pip/native warnings must not abort the run
$Venv = "C:\venvs\zaman-train"
$Logs = Join-Path $Root "training\logs"
New-Item -ItemType Directory -Force $Logs | Out-Null
$Log = Join-Path $Logs ("train_" + (Get-Date -Format "yyyyMMdd_HHmm") + ".log")
Start-Transcript -Path $Log | Out-Null
nvidia-smi --query-gpu=name,memory.total,memory.used --format=csv
$py = "$Venv\Scripts\python.exe"
# CUDA torch wheels exist only for Python 3.10-3.13 (NOT 3.14): rebuild the venv if it uses another version.
if (Test-Path $py) {
    $ver = (& $py -c "import sys;print('%d.%d' % sys.version_info[:2])").Trim()
    if (@("3.10", "3.11", "3.12", "3.13") -notcontains $ver) {
        Write-Host "venv uses Python $ver (no CUDA torch for it) -> rebuilding with Python 3.12" -ForegroundColor Yellow
        Remove-Item -Recurse -Force $Venv
    }
}
if (-not (Test-Path $py)) {
    $made = $false
    if (Get-Command py -ErrorAction SilentlyContinue) {
        foreach ($v in "3.12", "3.11", "3.13", "3.10") {
            & py "-$v" -c "import sys" 2>$null
            if ($LASTEXITCODE -eq 0) { & py "-$v" -m venv $Venv; $made = $true; break }
        }
    }
    if (-not $made -and (Test-Path "C:\venvs\zaman\Scripts\python.exe")) {
        & "C:\venvs\zaman\Scripts\python.exe" -m venv $Venv; $made = $true
    }
    if (-not $made) { python -m venv $Venv }
}
& $py -m pip install --upgrade pip
$torchIdx = $null
foreach ($idx in "cu128", "cu126", "cu124") {
    & $py -m pip install torch --index-url "https://download.pytorch.org/whl/$idx"
    if ($LASTEXITCODE -eq 0) { $torchIdx = $idx; break }
}
function Test-Cuda { & $py -c "import sys,torch; sys.exit(0 if torch.cuda.is_available() else 3)" 2>$null; return ($LASTEXITCODE -eq 0) }
if (-not $torchIdx -or -not (Test-Cuda)) {
    Write-Host "CUDA torch is NOT available in $Venv (python $((& $py -V))). Stopping before wasting time." -ForegroundColor Red
    Stop-Transcript | Out-Null; exit 3
}
& $py -m pip install unsloth datasets trl
if ($LASTEXITCODE -ne 0) {
    Write-Host "unsloth failed; falling back to transformers+peft+trl+bitsandbytes" -ForegroundColor Yellow
    & $py -m pip install transformers peft trl bitsandbytes datasets accelerate
}
if (-not (Test-Cuda)) {
    Write-Host "A package replaced CUDA torch with a CPU build -> reinstalling CUDA torch" -ForegroundColor Yellow
    & $py -m pip install --force-reinstall torch --index-url "https://download.pytorch.org/whl/$torchIdx"
    if (-not (Test-Cuda)) { Write-Host "CUDA torch still unavailable; stopping." -ForegroundColor Red; Stop-Transcript | Out-Null; exit 3 }
}
# torchvision is not needed for text training and its wheel needs a newer torch than the CUDA build -> breaks peft/transformers import
& $py -m pip uninstall -y torchvision
Write-Host "CUDA torch OK ($torchIdx): $(& $py -c 'import torch;print(torch.__version__, torch.cuda.get_device_name(0))')" -ForegroundColor Green
$BaseId = if ($Base -eq "1.5b") { "unsloth/Qwen2.5-1.5B-Instruct-bnb-4bit" } else { "unsloth/Qwen2.5-0.5B-Instruct-bnb-4bit" }
$Out = Join-Path $Root "training\outputs\zaman-lora"
& $py (Join-Path $Root "training\train_lora.py") --base $BaseId --out $Out --max-seq 1152 --batch 1 --grad-accum 16 --gguf q4_k_m
$Models = Join-Path $Root "models"
New-Item -ItemType Directory -Force $Models | Out-Null
Get-ChildItem (Join-Path $Out "gguf*") -Recurse -Filter *.gguf -ErrorAction SilentlyContinue |
    ForEach-Object { Copy-Item $_.FullName $Models -Force }
$Llama = Join-Path $Root "training\llama.cpp"
$Merged = Join-Path $Out "merged"
if ((-not (Get-ChildItem $Models -Filter *.gguf -ErrorAction SilentlyContinue)) -and (Test-Path $Merged)) {
    # llama.cpp GitHub release: prebuilt Windows binaries (quantize, server) + source for convert_hf_to_gguf.py
    New-Item -ItemType Directory -Force $Llama | Out-Null
    $rel = Invoke-RestMethod "https://api.github.com/repos/ggml-org/llama.cpp/releases/latest"
    $asset = $rel.assets | Where-Object { $_.name -match "bin-win-cpu-x64\.zip$" } | Select-Object -First 1
    if (-not (Test-Path "$Llama\llama-quantize.exe")) {
        Invoke-WebRequest $asset.browser_download_url -OutFile "$Llama\bin.zip"
        Expand-Archive "$Llama\bin.zip" $Llama -Force
    }
    if (-not (Test-Path "$Llama\src")) {
        Invoke-WebRequest $rel.zipball_url -OutFile "$Llama\src.zip"
        Expand-Archive "$Llama\src.zip" "$Llama\src_x" -Force
        Move-Item (Get-ChildItem "$Llama\src_x" | Select-Object -First 1).FullName "$Llama\src"
    }
    & $py -m pip install -r "$Llama\src\requirements\requirements-convert_hf_to_gguf.txt" --extra-index-url https://download.pytorch.org/whl/cpu
    $f16 = Join-Path $Models "zaman-npc-f16.gguf"
    & $py "$Llama\src\convert_hf_to_gguf.py" $Merged --outfile $f16 --outtype f16
    $q4 = Join-Path $Models "zaman-npc-q4_k_m.gguf"
    & "$Llama\llama-quantize.exe" $f16 $q4 Q4_K_M
    if (Test-Path $q4) { Remove-Item $f16 }
}
$gguf = Get-ChildItem $Models -Filter *.gguf | Select-Object -First 1
if ($gguf) {
    Write-Host "Serve with (cpu build of llama-server from the same folder; add -ngl 99 if you use a CUDA build):"
    Write-Host "  $Llama\llama-server.exe -m `"$($gguf.FullName)`" -c 2048 --port 8081"
} else { Write-Host "No GGUF produced; see $Log" -ForegroundColor Red }
Stop-Transcript | Out-Null
