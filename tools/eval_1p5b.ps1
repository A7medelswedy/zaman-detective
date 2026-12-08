# Runs the same eval as the 0.5B on the 1.5B model, by itself: starts llama-server, waits, runs the eval,
# saves the results as *_1p5b, puts the 0.5B result files back, stops the server.
# Usage: powershell -ExecutionPolicy Bypass -File tools\eval_1p5b.ps1
$ErrorActionPreference = "Continue"
$Root = Split-Path -Parent $PSScriptRoot
Set-Location $Root
$srv = Get-ChildItem (Join-Path $Root "training\llama.cpp\bin") -Recurse -Filter llama-server.exe -ErrorAction SilentlyContinue | Select-Object -First 1
$model = Join-Path $Root "models\zaman-npc-1p5b-q8_0.gguf"
if (-not $srv -or -not (Test-Path $model)) { Write-Host "llama-server or the 1.5B model is missing." -ForegroundColor Red; exit 2 }
Get-Process llama-server -ErrorAction SilentlyContinue | Stop-Process -Force
Write-Host "Starting the 1.5B model server ..." -ForegroundColor Cyan
$p = Start-Process -FilePath $srv.FullName -ArgumentList "-m `"$model`" -c 2048 --port 8081" -PassThru -WindowStyle Minimized
$ok = $false
for ($i = 0; $i -lt 60; $i++) { Start-Sleep 3; try { $r = Invoke-WebRequest -UseBasicParsing "http://127.0.0.1:8081/health" -TimeoutSec 3; if ($r.StatusCode -eq 200) { $ok = $true; break } } catch {} }
if (-not $ok) { Write-Host "Server did not start." -ForegroundColor Red; Stop-Process -Id $p.Id -Force -ErrorAction SilentlyContinue; exit 3 }
$env:LOCAL_LLM_URL = "http://127.0.0.1:8081/v1"
$before = (Get-Item "docs\EVAL_LOCAL_VS_CLOUD.md").LastWriteTime
Write-Host "Running the eval (10-25 min) ..." -ForegroundColor Cyan
Push-Location backend
& C:\venvs\zaman\Scripts\python.exe -m eval.compare_providers
Pop-Location
Stop-Process -Id $p.Id -Force -ErrorAction SilentlyContinue
if ((Get-Item "docs\EVAL_LOCAL_VS_CLOUD.md").LastWriteTime -gt $before) {
  Copy-Item docs\EVAL_LOCAL_VS_CLOUD.md docs\EVAL_LOCAL_1P5B.md -Force
  Copy-Item backend\eval\compare_report.json backend\eval\compare_report_1p5b.json -Force
  git checkout -- docs/EVAL_LOCAL_VS_CLOUD.md backend/eval/compare_report.json
  Write-Host "Done: docs\EVAL_LOCAL_1P5B.md (0.5B results restored)" -ForegroundColor Green
} else { Write-Host "The eval did not finish; nothing saved." -ForegroundColor Red; exit 4 }
