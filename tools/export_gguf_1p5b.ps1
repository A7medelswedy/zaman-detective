# 1.5B variant: exports training\outputs\zaman-lora-1p5b\lora to models\zaman-npc-1p5b-q8_0.gguf. Does NOT touch the 0.5B model files.
# Usage: powershell -ExecutionPolicy Bypass -File tools\export_gguf_1p5b.ps1
param([ValidateSet("0.5b", "1.5b")][string]$Base = "1.5b", [string]$Run = "zaman-lora-1p5b",
      [string]$Gguf = "zaman-npc-1p5b-q8_0.gguf")
$ErrorActionPreference = "Continue"
$Root = Split-Path -Parent $PSScriptRoot
$py = "C:\venvs\zaman-train\Scripts\python.exe"
$Out = Join-Path $Root "training\outputs\$Run"
$Lora = Join-Path $Out "lora"
$Merged = Join-Path $Out "merged"
$Models = Join-Path $Root "models"
$Llama = Join-Path $Root "training\llama.cpp"
if (-not (Test-Path $Lora)) { Write-Host "No LoRA at $Lora - train first." -ForegroundColor Red; exit 2 }
New-Item -ItemType Directory -Force $Models | Out-Null
$HfBase = if ($Base -eq "1.5b") { "Qwen/Qwen2.5-1.5B-Instruct" } else { "Qwen/Qwen2.5-0.5B-Instruct" }
$code = @"
import torch, sys
from transformers import AutoModelForCausalLM, AutoTokenizer
from peft import PeftModel
base, lora, out = sys.argv[1:4]
tok = AutoTokenizer.from_pretrained(lora)
m = AutoModelForCausalLM.from_pretrained(base, torch_dtype=torch.float16, device_map={'': 'cpu'})
m = PeftModel.from_pretrained(m, lora).merge_and_unload()
m.save_pretrained(out); tok.save_pretrained(out)
print('merged ok ->', out)
"@
$tmp = Join-Path $env:TEMP "zaman_merge.py"
Set-Content -Path $tmp -Value $code -Encoding UTF8
# a half-written merge (disk full) leaves config.json without the weights: treat it as missing and redo it
if ((Test-Path $Merged) -and -not (Test-Path (Join-Path $Merged "model.safetensors")) -and -not (Test-Path (Join-Path $Merged "model-00001-of-00002.safetensors"))) {
    Write-Host "Removing the incomplete merged folder from the failed run." -ForegroundColor Yellow
    Remove-Item -Recurse -Force $Merged -ErrorAction SilentlyContinue
}
$free = [math]::Round((Get-PSDrive -Name ($Root.Substring(0,1))).Free / 1GB, 1)
Write-Host "Free disk space: $free GB (needs about 8 GB for the merge, the GGUF and the base model cache)" -ForegroundColor Cyan
if (-not (Test-Path (Join-Path $Merged "model.safetensors")) -and $free -lt 8) { Write-Host "Not enough free space. Free at least 8 GB and run this again." -ForegroundColor Red; exit 5 }
if (-not (Test-Path (Join-Path $Merged "model.safetensors"))) { & $py $tmp $HfBase $Lora $Merged }
if (-not (Test-Path (Join-Path $Merged "config.json")) -or -not (Test-Path (Join-Path $Merged "tokenizer.json"))) { Write-Host "Merge failed." -ForegroundColor Red; exit 3 }
New-Item -ItemType Directory -Force $Llama | Out-Null
$rel = Invoke-RestMethod "https://api.github.com/repos/ggml-org/llama.cpp/releases/latest"
# 1) conversion script (source)
if (-not (Test-Path "$Llama\src\convert_hf_to_gguf.py")) {
    Remove-Item -Recurse -Force "$Llama\src", "$Llama\src_x" -ErrorAction SilentlyContinue
    Invoke-WebRequest $rel.zipball_url -OutFile "$Llama\src.zip"
    Expand-Archive "$Llama\src.zip" "$Llama\src_x" -Force
    Move-Item (Get-ChildItem "$Llama\src_x" | Select-Object -First 1).FullName "$Llama\src"
}
& $py -m pip install gguf sentencepiece
# 2) convert straight to Q8_0 (near-lossless, ~0.5 GB, no quantize binary needed)
$out = Join-Path $Models $Gguf
& $py "$Llama\src\convert_hf_to_gguf.py" $Merged --outfile $out --outtype q8_0
if (-not (Test-Path $out)) { Write-Host "GGUF not produced." -ForegroundColor Red; exit 4 }
Write-Host "DONE: $out" -ForegroundColor Green
# 3) llama-server (optional; asset names change between releases)
$srv = Get-ChildItem $Llama -Recurse -Filter llama-server.exe -ErrorAction SilentlyContinue | Select-Object -First 1
if (-not $srv) {
    $asset = $rel.assets | Where-Object { $_.name -match "win" -and $_.name -match "cpu" -and $_.name -match "x64" -and $_.name -match "\.zip$" } | Select-Object -First 1
    if ($asset) {
        Invoke-WebRequest $asset.browser_download_url -OutFile "$Llama\bin.zip"
        Expand-Archive "$Llama\bin.zip" "$Llama\bin" -Force
        $srv = Get-ChildItem $Llama -Recurse -Filter llama-server.exe | Select-Object -First 1
    } else { Write-Host "No Windows CPU zip found; assets: $(($rel.assets.name) -join ', ')" -ForegroundColor Yellow }
}
if ($srv) { Write-Host "Serve: $($srv.FullName) -m `"$out`" -c 2048 --port 8081" }
