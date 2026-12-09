# Gives Claude Code EYES: runs the real game in a window, saves PNG screenshots, so the images can be read and judged.
# Usage: powershell -File tools\capture_views.ps1 -Out docs\screens\v12\baseline [-Only title,fatimid_1_arrival] [-List]
# Needs a display (a Godot window opens for a few seconds per view). Views run ONE AT A TIME.
# Each run gets an empty temporary APPDATA, so the player's real save/settings are never read or written.
param(
  [string]$Out = "docs\screens\v12\current",
  [int]$Frames = 150,
  [int]$Fps = 30,
  [string[]]$Only = @(),
  [string]$Res = "1280x720",   # window size, e.g. 1920x1080
  [string]$Extra = "",   # extra debug variable for every view, e.g. ZAMAN_DEBUG_LOW=1
  [switch]$List
)
$ErrorActionPreference = "Continue"
$Repo = Split-Path -Parent $PSScriptRoot
Set-Location $Repo
if ($Only.Count -eq 1) { $Only = $Only[0].Split(",") }

function V($name, $scene, $vars = @{}) { [pscustomobject]@{ name = $name; scene = $scene; vars = $vars } }

$Views = @(
  (V "title" "res://scenes/main.tscn"),
  (V "intro_clock_room" "res://scenes/ui_clock_preview.tscn"),
  (V "hub" "res://scenes/hub.tscn"),
  (V "finale" "res://scenes/ui_finale_preview.tscn"),
  (V "intro_write" "res://scenes/ui_intro_preview.tscn" @{ ZAMAN_INTRO_PHASE = "2" }),
  (V "intro_portal" "res://scenes/ui_intro_preview.tscn" @{ ZAMAN_INTRO_PHASE = "4" })
)
# era -> two extra locations and one NPC for the dialogue view
$Eras = @(
  @{ id = "prehistoric"; a = "cave"; b = "riverbank"; npc = "oba" },
  @{ id = "pharaonic"; a = "temple_corner"; b = "nile_dock"; npc = "neferet" },
  @{ id = "fatimid"; a = "qadi_court"; b = "river_dock"; npc = "umm_hamdan" }
)
foreach ($e in $Eras) {
  $id = $e.id; $s = "res://scenes/eras/$id.tscn"
  $Views += V "${id}_1_arrival" $s
  $Views += V "${id}_2_$($e.a)" $s @{ ZAMAN_DEBUG_LOC = $e.a }
  $Views += V "${id}_3_$($e.b)" $s @{ ZAMAN_DEBUG_LOC = $e.b }
  $Views += V "${id}_4_wide" $s @{ ZAMAN_DEBUG_CAM = "18,0.6" }
  $Views += V "${id}_5_closeup" $s @{ ZAMAN_DEBUG_CAM = "4,0.15" }
  $Views += V "${id}_6_dialogue" $s @{ ZAMAN_DEBUG_DIALOGUE = $e.npc }
}
# cast lineups (every character side by side, front)
$casts = @{ pharaonic = "senenmut,neferet,bata,hori,meryt,khenti,ptahmose"; prehistoric = "oba,tita,mimo,kabo,sosa,ramo,gaba"; fatimid = "ayyub,hasan,tariq,umm_hamdan,qadi_ibrahim,nassim,detective" }
foreach ($k in $casts.Keys) {
  $Views += V "cast_$k" "res://scenes/showcase.tscn" @{ ZAMAN_SHOWCASE = $casts[$k] }
  $Views += V "cast_${k}_side" "res://scenes/showcase.tscn" @{ ZAMAN_SHOWCASE = $casts[$k]; ZAMAN_SHOWCASE_YAW = "55" }
  $first = ($casts[$k].Split(",")[0..3]) -join ","
  $rest = ($casts[$k].Split(",")[4..6]) -join ","
  $Views += V "cast_${k}_faces1" "res://scenes/showcase.tscn" @{ ZAMAN_SHOWCASE = $first; ZAMAN_SHOWCASE_CLOSE = "1" }
  $Views += V "cast_${k}_faces2" "res://scenes/showcase.tscn" @{ ZAMAN_SHOWCASE = $rest; ZAMAN_SHOWCASE_CLOSE = "1" }
}
# UI screens, staged on the Fatimid era
$fat = "res://scenes/eras/fatimid.tscn"
foreach ($panel in "notebook", "cases", "confront", "accuse", "court", "settings", "map", "endcard") {
  $Views += V "ui_$panel" $fat @{ ZAMAN_DEBUG_OPEN = $panel }
}
$Views += V "ui_verdict" $fat @{ ZAMAN_DEBUG_END = "1" }
# V24: the court in every era, and the judge's dialogue (with the "المحكمة" button)
foreach ($j in @(@{ id = "prehistoric"; npc = "kabo" }, @{ id = "pharaonic"; npc = "khenti" }, @{ id = "fatimid"; npc = "qadi_ibrahim" })) {
  $Views += V "court_$($j.id)" "res://scenes/eras/$($j.id).tscn" @{ ZAMAN_DEBUG_OPEN = "court" }
  $Views += V "judge_$($j.id)" "res://scenes/eras/$($j.id).tscn" @{ ZAMAN_DEBUG_DIALOGUE = $j.npc }
}

# the era scenes take their era from ZAMAN_DEBUG_ERA (main.gd normally sets it)
foreach ($v in $Views) { if ($v.scene -match "eras/(\w+)\.tscn") { $v.vars["ZAMAN_DEBUG_ERA"] = $Matches[1] } }

if ($List) { $Views | ForEach-Object { $_.name }; exit 0 }

$Godot = $env:GODOT_PATH
if (-not $Godot) { $Godot = "C:\Users\amras\bin\Godot_v4.7.2-stable_win64.exe" }
if (-not (Test-Path $Godot)) { $Godot = (Get-Command godot -ErrorAction SilentlyContinue).Source }
if (-not $Godot) { Write-Host "Godot not found (set GODOT_PATH)" -ForegroundColor Red; exit 1 }
New-Item -ItemType Directory -Force $Out | Out-Null
$realAppData = $env:APPDATA
$failed = 0

foreach ($v in $Views) {
  if ($Only.Count -gt 0 -and ($Only -notcontains $v.name)) { continue }
  $tmp = Join-Path $env:TEMP ("zaman_cap_" + $v.name)
  Remove-Item -Recurse -Force $tmp -ErrorAction SilentlyContinue
  New-Item -ItemType Directory -Force (Join-Path $tmp "appdata") | Out-Null
  Get-ChildItem Env:ZAMAN_* | ForEach-Object { Remove-Item ("Env:" + $_.Name) }
  $env:ZAMAN_NO_TOUR = "1"
  $env:ZAMAN_BACKEND = "http://127.0.0.1:9"   # unreachable on purpose: offline, repeatable text
  foreach ($k in $v.vars.Keys) { Set-Item ("Env:" + $k) $v.vars[$k] }
  $env:APPDATA = Join-Path $tmp "appdata"
  if ($Extra) { $kv = $Extra.Split("=", 2); Set-Item ("Env:" + $kv[0]) $kv[1] }
  $movie = Join-Path $tmp "f.png"
  $log = Join-Path $tmp "log.txt"
  $godotArgs = @("--path", "game", $v.scene, "--resolution", $Res, "--write-movie", "`"$movie`"", "--fixed-fps", "$Fps", "--quit-after", "$Frames")
  $p = Start-Process -FilePath $Godot -ArgumentList $godotArgs -PassThru -RedirectStandardOutput $log -RedirectStandardError "$log.err"
  if (-not $p.WaitForExit(180000)) { Stop-Process -Id $p.Id -Force; Write-Host "$($v.name): timeout" -ForegroundColor Yellow }
  $env:APPDATA = $realAppData
  $errs = @(Get-Content $log, "$log.err" -ErrorAction SilentlyContinue | Select-String "SCRIPT ERROR")
  $last = Get-ChildItem $tmp -Filter f*.png | Sort-Object Name | Select-Object -Last 1
  if ($last) {
    Copy-Item $last.FullName (Join-Path $Out ($v.name + ".png")) -Force
    Write-Host "$($v.name) OK (script errors: $($errs.Count))"
  } else { Write-Host "$($v.name): no frames captured" -ForegroundColor Red; $failed++ }
  if ($errs.Count -gt 0) { $errs | Select-Object -First 3 | ForEach-Object { Write-Host "  $_" } }
  Remove-Item -Recurse -Force $tmp -ErrorAction SilentlyContinue
}
Get-ChildItem Env:ZAMAN_* | ForEach-Object { Remove-Item ("Env:" + $_.Name) }
Write-Host "Done ($failed failed). Read the PNGs in $Out with the Read tool."
exit $failed
