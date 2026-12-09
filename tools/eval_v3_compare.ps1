# V24: base Qwen2.5-1.5B (untuned) vs our v2 vs our v3 on the SAME probes, same GPU server, same judge.
# Each model: start llama-server (Vulkan GPU build when present), run compare_providers --layers local, stop.
# Results: backend/eval/v3cmp_<name>.json (+ .jsonl dump). Summary: docs/EVAL_V3_COMPARE.md (tools/eval_v3_summary.py).
#   powershell -ExecutionPolicy Bypass -File tools\eval_v3_compare.ps1 [-N 1] [-NoJudge]
param([int]$N = 1, [switch]$NoJudge)
$ErrorActionPreference = "Continue"
$Root = Split-Path -Parent $PSScriptRoot
Set-Location $Root
$models = [ordered]@{
  base = "models\qwen2.5-1.5b-instruct-base-q8_0.gguf"
  v2   = "models\zaman-npc-1p5b-v2-q8_0.gguf"
  v3   = "models\zaman-npc-1p5b-v3-q8_0.gguf"
}
$srv = Get-ChildItem (Join-Path $Root "training\llama.cpp\bin-gpu") -Recurse -Filter llama-server.exe -ErrorAction SilentlyContinue | Select-Object -First 1
$gpuArgs = ""
if ($srv) {
  $dev = (& $srv.FullName --list-devices 2>&1 | Select-String -Pattern '^\s*(\S+):.*(NVIDIA|AMD|Radeon)' | Select-Object -First 1)
  if ($dev) { $gpuArgs = " --device " + $dev.Matches[0].Groups[1].Value + " -ngl 99" }
} else { $srv = Get-ChildItem (Join-Path $Root "training\llama.cpp\bin") -Recurse -Filter llama-server.exe | Select-Object -First 1 }
Write-Host "server: $($srv.FullName) $gpuArgs"
foreach ($name in $models.Keys) {
  $m = Join-Path $Root $models[$name]
  if (-not (Test-Path $m)) { Write-Host "missing $m" -ForegroundColor Red; continue }
  Get-Process llama-server -ErrorAction SilentlyContinue | Stop-Process -Force
  Start-Sleep 2
  $p = Start-Process -FilePath $srv.FullName -ArgumentList "-m `"$m`" -c 4096 --host 127.0.0.1 --port 8081$gpuArgs" -PassThru -WindowStyle Minimized
  $ok = $false
  for ($i = 0; $i -lt 60; $i++) { Start-Sleep 3; try { if ((Invoke-WebRequest -UseBasicParsing "http://127.0.0.1:8081/health" -TimeoutSec 3).StatusCode -eq 200) { $ok = $true; break } } catch {} }
  if (-not $ok) { Write-Host "$name : server did not start" -ForegroundColor Red; Stop-Process -Id $p.Id -Force -ErrorAction SilentlyContinue; continue }
  $env:LOCAL_LLM_URL = "http://127.0.0.1:8081/v1"
  Write-Host "== $name" -ForegroundColor Cyan
  Push-Location backend
  $a = @("-m", "eval.compare_providers", "--layers", "local", "--n", "$N", "--out", "eval/v3cmp_$name.json", "--dump", "eval/v3cmp_$name.jsonl")
  if ($NoJudge) { $a += "--no-judge" }
  & C:\venvs\zaman\Scripts\python.exe @a
  Pop-Location
  Stop-Process -Id $p.Id -Force -ErrorAction SilentlyContinue
}
Write-Host "DONE" -ForegroundColor Green
