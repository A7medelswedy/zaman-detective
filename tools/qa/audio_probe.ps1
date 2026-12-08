# V14.2: windowed audio check of the real game, with a temporary APPDATA (the player's profile is never touched).
# Usage: powershell -File tools\qa\audio_probe.ps1 [-Settings '{"muted":false,"music":0.6}']
#   -Settings writes that JSON as the "existing" user://audio.json before the run; empty = fresh profile.
param([string]$Settings = "")
$ErrorActionPreference = "Continue"
$Repo = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
Set-Location $Repo
$Godot = $env:GODOT_PATH
if (-not $Godot) { $Godot = "C:\Users\amras\bin\Godot_v4.7.2-stable_win64.exe" }
if (-not (Test-Path $Godot)) { $Godot = (Get-Command godot -ErrorAction SilentlyContinue).Source }
if (-not $Godot) { Write-Host "Godot not found (set GODOT_PATH)"; exit 1 }
$tmp = Join-Path $env:TEMP ("zaman_audio_" + [guid]::NewGuid().ToString("N"))
$userDir = Join-Path $tmp "appdata\Godot\app_userdata\Zaman Detective"
New-Item -ItemType Directory -Force $userDir | Out-Null
if ($Settings) { Set-Content -Path (Join-Path $userDir "audio.json") -Value $Settings -Encoding Ascii }
$realAppData = $env:APPDATA
Get-ChildItem Env:ZAMAN_* | ForEach-Object { Remove-Item ("Env:" + $_.Name) }
$env:ZAMAN_BACKEND = "http://127.0.0.1:9"
$env:APPDATA = Join-Path $tmp "appdata"
$log = Join-Path $tmp "log.txt"
$p = Start-Process -FilePath $Godot -ArgumentList @("--path", "game", "res://scripts/qa/audio_probe.tscn") -PassThru -RedirectStandardOutput $log -RedirectStandardError "$log.err"
$null = $p.Handle
$code = 1
if ($p.WaitForExit(120000)) { $code = $p.ExitCode } else { Stop-Process -Id $p.Id -Force; Write-Host "timeout" }
$env:APPDATA = $realAppData
Remove-Item Env:ZAMAN_BACKEND
Get-Content $log -ErrorAction SilentlyContinue | Select-String "\[AUDIO" | ForEach-Object { Write-Host $_.Line }
Get-Content $log, "$log.err" -ErrorAction SilentlyContinue | Select-String "SCRIPT ERROR" | Select-Object -First 3 | ForEach-Object { Write-Host "  $_" }
Remove-Item -Recurse -Force $tmp -ErrorAction SilentlyContinue
exit $code
