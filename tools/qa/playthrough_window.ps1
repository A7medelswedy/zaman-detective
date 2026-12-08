# V14.4: full first-time-player run of the real game in a real window, fresh temporary profile (the player's
# saves are never touched), no debug variables. Start the AI stack first: tools\start_stack.ps1 -NoGame
# Usage: powershell -File tools\qa\playthrough_window.ps1 [-Out docs\screens\playtest] [-Minutes 25]
param([string]$Out = "docs\screens\playtest", [int]$Minutes = 25, [string]$Backend = "http://127.0.0.1:8000")
$ErrorActionPreference = "Continue"
$Repo = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
Set-Location $Repo
$Godot = $env:GODOT_PATH
if (-not $Godot) { $Godot = "C:\Users\amras\bin\Godot_v4.7.2-stable_win64.exe" }
if (-not (Test-Path $Godot)) { $Godot = (Get-Command godot -ErrorAction SilentlyContinue).Source }
if (-not $Godot) { Write-Host "Godot not found (set GODOT_PATH)"; exit 1 }
$outDir = Join-Path $Repo $Out
New-Item -ItemType Directory -Force $outDir | Out-Null
Remove-Item (Join-Path $outDir "*.jpg"), (Join-Path $outDir "events.jsonl"), (Join-Path $outDir "log.txt*") -ErrorAction SilentlyContinue
Set-Content -Path (Join-Path $outDir ".gdignore") -Value "" -Encoding Ascii
$tmp = Join-Path $env:TEMP ("zaman_pt_" + [guid]::NewGuid().ToString("N"))
New-Item -ItemType Directory -Force (Join-Path $tmp "appdata") | Out-Null
Get-ChildItem Env:ZAMAN_* | ForEach-Object { Remove-Item ("Env:" + $_.Name) }
$realAppData = $env:APPDATA
$env:APPDATA = Join-Path $tmp "appdata"
$env:ZAMAN_PT_OUT = $outDir
$env:ZAMAN_BACKEND = $Backend  # the same variable start_stack.ps1 sets for the player
$log = Join-Path $outDir "log.txt"
$p = Start-Process -FilePath $Godot -ArgumentList @("--path", "game", "res://scripts/qa/playthrough_driver.tscn") -PassThru -RedirectStandardOutput $log -RedirectStandardError "$log.err"
$null = $p.Handle
$code = 1
if ($p.WaitForExit($Minutes * 60000)) { $code = $p.ExitCode } else { Stop-Process -Id $p.Id -Force; Write-Host "timeout" }
$env:APPDATA = $realAppData
Remove-Item Env:ZAMAN_PT_OUT, Env:ZAMAN_BACKEND
Get-Content $log -Encoding UTF8 -ErrorAction SilentlyContinue | Select-String '"kind":"(problem|result)"' | Select-Object -First 40 | ForEach-Object { Write-Host $_.Line }
$errs = Get-Content $log, "$log.err" -ErrorAction SilentlyContinue | Select-String "SCRIPT ERROR|^ERROR:"
Write-Host ("script/engine error lines: " + @($errs).Count)
$errs | Group-Object Line | Select-Object -First 8 | ForEach-Object { Write-Host ("  " + $_.Count + "x " + $_.Name) }
Remove-Item -Recurse -Force $tmp -ErrorAction SilentlyContinue
exit $code
