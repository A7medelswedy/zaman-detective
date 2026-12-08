# V14.1: measures the real windowed game. Walks each era and appends one JSON line per run.
# Usage: powershell -File tools\qa\perf_probe.ps1 [-Seconds 60] [-Eras prehistoric] [-Levels default,high,web,low]
#        [-Sizes 1280x720,1920x1080] [-Out docs\perf\run.jsonl]
param(
  [int]$Seconds = 60,
  [string]$Eras = "prehistoric,pharaonic,fatimid",
  [string]$Levels = "default",
  [string]$Sizes = "1280x720,1920x1080",
  [string]$Out = "docs\perf\latest.jsonl",
  [string]$Driver = ""    # e.g. opengl3_angle; empty = the project default
)
$ErrorActionPreference = "Continue"
$Repo = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
Set-Location $Repo
$others = @(Get-Process -ErrorAction SilentlyContinue | Where-Object { $_.ProcessName -like "Godot*" })
if ($others.Count -gt 0) { Write-Host "Another Godot process is running ($($others.Id -join ',')): close it first." -ForegroundColor Red; exit 2 }
$Godot = $env:GODOT_PATH
if (-not $Godot) { $Godot = "C:\Users\amras\bin\Godot_v4.7.2-stable_win64.exe" }
if (-not (Test-Path $Godot)) { $Godot = (Get-Command godot -ErrorAction SilentlyContinue).Source }
if (-not $Godot) { Write-Host "Godot not found (set GODOT_PATH)" -ForegroundColor Red; exit 1 }
New-Item -ItemType Directory -Force (Split-Path -Parent $Out) | Out-Null
Remove-Item $Out -ErrorAction SilentlyContinue
$OutFull = Join-Path $Repo $Out
$realAppData = $env:APPDATA
$failed = 0
foreach ($size in $Sizes.Split(",")) {
  foreach ($level in $Levels.Split(",")) {
    foreach ($era in $Eras.Split(",")) {
      $tmp = Join-Path $env:TEMP "zaman_perf"
      Remove-Item -Recurse -Force $tmp -ErrorAction SilentlyContinue
      New-Item -ItemType Directory -Force (Join-Path $tmp "appdata") | Out-Null
      Get-ChildItem Env:ZAMAN_* | ForEach-Object { Remove-Item ("Env:" + $_.Name) }
      $env:ZAMAN_NO_TOUR = "1"
      $env:ZAMAN_BACKEND = "http://127.0.0.1:9"
      $env:ZAMAN_DEBUG_ERA = $era
      $env:ZAMAN_PERF_LEVEL = $level
      $env:ZAMAN_PERF_SIZE = $size
      $env:ZAMAN_PERF_SECONDS = "$Seconds"
      $env:ZAMAN_PERF_OUT = $OutFull
      $env:APPDATA = Join-Path $tmp "appdata"
      $log = Join-Path $tmp "log.txt"
      $godotArgs = @("--path", "game", "res://scripts/qa/perf_probe.tscn")
      if ($Driver) { $godotArgs += @("--rendering-driver", $Driver) }
      $p = Start-Process -FilePath $Godot -ArgumentList $godotArgs -PassThru -RedirectStandardOutput $log -RedirectStandardError "$log.err"
      if (-not $p.WaitForExit(($Seconds + 60) * 1000)) { Stop-Process -Id $p.Id -Force; Write-Host "$era $level ${size}: timeout"; $failed++ }
      $env:APPDATA = $realAppData
      $line = Get-Content $log -ErrorAction SilentlyContinue | Select-String "\[PERF\]" | Select-Object -Last 1
      if ($line) {
        $r = ($line.Line -replace "^\[PERF\] ", "") | ConvertFrom-Json
        Write-Host ("{0,-11} {1,-7} {2,-9} L{3} avg {4} low1 {5} min {6} | draws {7} prims {8} gpu {9}ms cpu {10}ms vram {11}MB | {12}" -f $era, $level, $r.size, $r.applied_level, $r.avg_fps, $r.low1_fps, $r.min_fps, $r.draw_calls, $r.primitives, $r.gpu_ms, $r.cpu_ms, $r.video_mb, $r.gpu)
      } else { Write-Host "$era $level ${size}: no result"; $failed++ }
      Get-Content $log, "$log.err" -ErrorAction SilentlyContinue | Select-String "SCRIPT ERROR" | Select-Object -First 3 | ForEach-Object { Write-Host "  $_" }
      Remove-Item -Recurse -Force $tmp -ErrorAction SilentlyContinue
    }
  }
}
Get-ChildItem Env:ZAMAN_* | ForEach-Object { Remove-Item ("Env:" + $_.Name) }
exit $failed
