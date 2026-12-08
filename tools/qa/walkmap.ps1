# QA: can the player reach every place, person and clue? (windowed: the 3D realm is off when headless)
$Repo = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
Set-Location $Repo
$Godot = $env:GODOT_PATH
if (-not $Godot) { $Godot = "C:\Users\amras\bin\Godot_v4.7.2-stable_win64.exe" }
$realAppData = $env:APPDATA
foreach ($era in "prehistoric", "pharaonic", "fatimid") {
  $tmp = Join-Path $env:TEMP "zaman_walk"
  New-Item -ItemType Directory -Force (Join-Path $tmp "appdata") | Out-Null
  $env:ZAMAN_NO_TOUR = "1"; $env:ZAMAN_DEBUG_ERA = $era; $env:ZAMAN_PERF_WALKMAP = "1"
  $env:ZAMAN_BACKEND = "http://127.0.0.1:9"
  $env:APPDATA = Join-Path $tmp "appdata"
  $log = Join-Path $tmp "log.txt"
  $p = Start-Process -FilePath $Godot -ArgumentList @("--path", "game", "res://scripts/qa/perf_probe.tscn") -PassThru -RedirectStandardOutput $log -RedirectStandardError "$log.err"
  if (-not $p.WaitForExit(120000)) { Stop-Process -Id $p.Id -Force; Write-Host "$era timeout" }
  $env:APPDATA = $realAppData
  Get-Content $log, "$log.err" | Select-String "\[WALK\]|SCRIPT ERROR" | ForEach-Object { Write-Host $_.Line }
  Remove-Item -Recurse -Force $tmp -ErrorAction SilentlyContinue
}
Get-ChildItem Env:ZAMAN_* | ForEach-Object { Remove-Item ("Env:" + $_.Name) }
