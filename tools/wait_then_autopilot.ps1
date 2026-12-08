# Waits until LoRA training is finished (GPU memory drops), then starts the autopilot by itself.
# Usage: powershell -ExecutionPolicy Bypass -File tools\wait_then_autopilot.ps1
param(
  [int]$GpuFreeMiB = 1500,     # below this = training is not holding the GPU
  [int]$QuietChecks = 4,       # consecutive 60 s checks that must be quiet
  [int]$MaxWaitHours = 6
)
$ErrorActionPreference = 'Continue'
$root = Split-Path -Parent $PSScriptRoot
Set-Location $root
$log = Join-Path $root 'tools\wait_log.txt'
function Log($m) { $l = "{0} {1}" -f (Get-Date -Format 'yyyy-MM-dd HH:mm:ss'), $m; Write-Host $l -ForegroundColor Cyan; Add-Content -Path $log -Value $l }

# keep the laptop awake while plugged in
try { powercfg /change standby-timeout-ac 0 | Out-Null; powercfg /change monitor-timeout-ac 0 | Out-Null; powercfg /change hibernate-timeout-ac 0 | Out-Null; Log 'sleep disabled on AC power' } catch { Log 'could not change power settings' }

function GpuUsed {
  try { $v = & nvidia-smi --query-gpu=memory.used --format=csv,noheader,nounits 2>$null | Select-Object -First 1; return [int]($v.Trim()) } catch { return -1 }
}

$start = Get-Date
$quiet = 0
Log ("waiting for training to finish (GPU below {0} MiB for {1} minutes)" -f $GpuFreeMiB, $QuietChecks)
while ($true) {
  if (Test-Path (Join-Path $root 'AUTOPILOT_STOP')) { Log 'AUTOPILOT_STOP found, leaving'; exit 0 }
  if (((Get-Date) - $start).TotalHours -gt $MaxWaitHours) { Log 'waited too long, starting anyway'; break }
  $used = GpuUsed
  if ($used -ge 0 -and $used -lt $GpuFreeMiB) { $quiet++ } else { $quiet = 0 }
  Log ("gpu used {0} MiB, quiet checks {1}/{2}" -f $used, $quiet, $QuietChecks)
  if ($quiet -ge $QuietChecks) { break }
  Start-Sleep -Seconds 60
}

Log 'training looks finished, committing and starting the autopilot'
git add -A 2>&1 | Out-Null
git commit -m "chore: snapshot before autopilot (auto start after training)" 2>&1 | Out-Null
& powershell -ExecutionPolicy Bypass -File (Join-Path $root 'tools\autopilot_v2.ps1') -MaxRuns 200
