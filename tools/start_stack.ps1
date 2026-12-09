# Starts EVERYTHING the game needs, then the game: local model server (8081) -> backend (8000) -> Godot window.
# Usage: powershell -ExecutionPolicy Bypass -File tools\start_stack.ps1          (add -NoGame to start only the servers)
param([switch]$NoGame, [string]$Era = "", [switch]$LocalVoice)
$ErrorActionPreference = "Continue"
$Root = Split-Path -Parent $PSScriptRoot
Set-Location $Root

function Test-Url($u) { try { (Invoke-WebRequest -UseBasicParsing $u -TimeoutSec 3).StatusCode -eq 200 } catch { $false } }

# 1) local model server (our fine-tuned Qwen 1.5B)
# V20: prefer the GPU (Vulkan) build in training\llama.cpp\bin-gpu and put the whole model on the discrete GPU
$gpuArgs = ""
$srv = Get-ChildItem (Join-Path $Root "training\llama.cpp\bin-gpu") -Recurse -Filter llama-server.exe -ErrorAction SilentlyContinue | Select-Object -First 1
if ($srv -and $env:LOCAL_GPU -ne "0") {
  $dev = (& $srv.FullName --list-devices 2>&1 | Select-String -Pattern '^\s*(\S+):.*(NVIDIA|AMD|Radeon)' | Select-Object -First 1)
  if ($dev) { $gpuArgs = " --device " + $dev.Matches[0].Groups[1].Value + " -ngl 99" }
} else { $srv = $null }
if (-not $srv) { $srv = Get-ChildItem (Join-Path $Root "training\llama.cpp\bin") -Recurse -Filter llama-server.exe -ErrorAction SilentlyContinue | Select-Object -First 1 }
$model = Join-Path $Root "models\zaman-npc-1p5b-v3-q8_0.gguf"  # V24: v3 won base/v2/v3 (docs/EVAL_V3_COMPARE.md)
if (-not (Test-Path $model)) { $model = Join-Path $Root "models\zaman-npc-1p5b-v2-q8_0.gguf" }  # V15.1: retrained v2
if (-not (Test-Path $model)) { $model = Join-Path $Root "models\zaman-npc-1p5b-q8_0.gguf" }
if (Test-Url "http://127.0.0.1:8081/health") { Write-Host "Model server already running." -ForegroundColor Green }
elseif ($srv -and (Test-Path $model)) {
  Write-Host "Starting the model server ..." -ForegroundColor Cyan
  Start-Process -FilePath $srv.FullName -ArgumentList "-m `"$model`" -c 14336 -np 7 --host 127.0.0.1 --port 8081$gpuArgs" -WindowStyle Minimized | Out-Null
  for ($i = 0; $i -lt 40; $i++) { Start-Sleep 3; if (Test-Url "http://127.0.0.1:8081/health") { Write-Host "Model server ready." -ForegroundColor Green; break } }
} else { Write-Host "Model server NOT started (llama-server.exe or the .gguf is missing); the game uses Gemini then the offline bank." -ForegroundColor Yellow }
if (Test-Url "http://127.0.0.1:8081/health") { $env:LOCAL_LLM_URL = "http://127.0.0.1:8081/v1" }

# 1b) V19 local Arabic voice (Piper, offline), ONLY with -LocalVoice: the owner judged its Arabic too weak (8 Dec),
#     so by default NPC replies keep the per-character Gemini voices.
$piperPy = if ($env:PIPER_PY) { $env:PIPER_PY } else { "D:\zaman-tts\venv\Scripts\python.exe" }
$piperVoice = if ($env:PIPER_VOICE) { $env:PIPER_VOICE } else { "D:\zaman-tts\voices\ar_JO-kareem-medium.onnx" }
if ($LocalVoice -and -not (Test-Url "http://127.0.0.1:8765/health") -and (Test-Path $piperPy) -and (Test-Path $piperVoice)) {
  Write-Host "Starting the local voice (Piper) ..." -ForegroundColor Cyan
  $env:PYTHONUTF8 = "1"
  Start-Process -FilePath $piperPy -ArgumentList "tools\voice_local\piper_server.py --voice `"$piperVoice`"" -WorkingDirectory $Root -WindowStyle Minimized | Out-Null
  for ($i = 0; $i -lt 15; $i++) { Start-Sleep 2; if (Test-Url "http://127.0.0.1:8765/health") { break } }
}
if ($LocalVoice -and (Test-Url "http://127.0.0.1:8765/health")) { $env:PIPER_URL = "http://127.0.0.1:8765"; Write-Host "Local voice ready." -ForegroundColor Green }
elseif ($LocalVoice) { Write-Host "Local voice NOT running; NPC replies use the cloud or device voice." -ForegroundColor Yellow }

# 2) backend (reads backend\.env itself; never print it)
if (Test-Url "http://127.0.0.1:8000/health") { Write-Host "Backend already running." -ForegroundColor Green }
else {
  $py = "C:\venvs\zaman\Scripts\python.exe"; if (-not (Test-Path $py)) { $py = "python" }
  Write-Host "Starting the backend ..." -ForegroundColor Cyan
  $uv = "-m uvicorn app.main:app --port 8000"
  if (Test-Path (Join-Path $Root "backend\.env")) { $uv += " --env-file .env" }  # V14.4: without it the Gemini key is never read
  Start-Process -FilePath $py -ArgumentList $uv -WorkingDirectory (Join-Path $Root "backend") -WindowStyle Minimized | Out-Null
  for ($i = 0; $i -lt 20; $i++) { Start-Sleep 2; if (Test-Url "http://127.0.0.1:8000/health") { Write-Host "Backend ready." -ForegroundColor Green; break } }
}
try { Write-Host ("Layers: " + (Invoke-WebRequest -UseBasicParsing "http://127.0.0.1:8000/health" -TimeoutSec 3).Content) } catch { Write-Host "Backend not answering (game falls back to the offline bank)." -ForegroundColor Yellow }

# 3) the game
if (-not $NoGame) {
  $Godot = $env:GODOT_PATH
  if (-not $Godot) { $Godot = "C:\Users\amras\bin\Godot_v4.7.2-stable_win64.exe" }
  if (-not (Test-Path $Godot)) { $Godot = (Get-Command godot -ErrorAction SilentlyContinue).Source }
  $env:ZAMAN_BACKEND = "http://127.0.0.1:8000"
  if ($Era) { $env:ZAMAN_DEBUG_ERA = $Era }
  Start-Process -FilePath $Godot -ArgumentList "--path game"
}
