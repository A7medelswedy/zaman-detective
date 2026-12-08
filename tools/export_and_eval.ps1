# Export the v2 LoRA to GGUF, then run the local eval and the judge dump, one after the other.
# Runs at low priority so the autopilot is not starved. Log: tools\export_eval_log.txt
# Usage: powershell -ExecutionPolicy Bypass -File tools\export_and_eval.ps1
$ErrorActionPreference = 'Continue'
$root = Split-Path -Parent $PSScriptRoot
Set-Location $root
$log = Join-Path $root 'tools\export_eval_log.txt'
function Log($m) { $l = "{0} {1}" -f (Get-Date -Format 'yyyy-MM-dd HH:mm:ss'), $m; Write-Host $l -ForegroundColor Cyan; Add-Content -Path $log -Value $l }
try { (Get-Process -Id $PID).PriorityClass = 'BelowNormal' } catch {}

Log 'step 1: export GGUF'
& powershell -ExecutionPolicy Bypass -File (Join-Path $root 'tools\export_gguf_1p5b.ps1') -Run zaman-lora-1p5b-v2 -Gguf zaman-npc-1p5b-v2-q8_0.gguf
$gguf = Join-Path $root 'models\zaman-npc-1p5b-v2-q8_0.gguf'
if (-not (Test-Path $gguf)) { Log 'GGUF missing, stopping. See the messages above.'; exit 4 }
Log 'export done'

Log 'step 2: local eval (CPU, takes a while)'
& 'C:\venvs\zaman\Scripts\python.exe' tools\qa\local_eval.py v2 --layers local hybrid --model $gguf
Log "local eval exit code $LASTEXITCODE"

Log 'step 3: judge dump'
& 'C:\venvs\zaman\Scripts\python.exe' tools\qa\judge_dump.py backend\eval\local_v2.jsonl
Log "judge exit code $LASTEXITCODE"
Log 'ALL DONE. Send the numbers from the last lines above.'
