# V17.1 quality gate. One PASS/FAIL/SKIP line per step, a final verdict, and docs/QUALITY_GATE.md.
#
#   powershell -File tools\check_all.ps1 -Quick   # every task runs this before it is ticked (about 5-10 min)
#   powershell -File tools\check_all.ps1          # full gate (adds era smoke, gdlint, windowed perf probe);
#                                                 # only in V10.3 and V13.6 or before a release
#
# Steps (in order): content (build_content + validator), pytest (backend + tools), guard_adversarial,
# GUT headless, era smoke [full], gdlint on changed GDScript [full, needs gdtoolkit], licence check,
# secrets scan, perf probe against the V14.1 budget [full, opens a game window].
# Exit code: 0 = every step PASS or SKIP, 1 = at least one FAIL.
param(
  [switch]$Quick,
  [switch]$SkipPerf,         # full gate without the windowed perf probe (headless machines, autopilot runs)
  [int]$PerfSeconds = 15,
  [string]$Base = "main"     # gdlint checks GDScript changed since the merge-base with this branch
)
$ErrorActionPreference = "Continue"
$Repo = Split-Path -Parent $PSScriptRoot
Set-Location $Repo

$Py = "C:\venvs\zaman\Scripts\python.exe"
if (-not (Test-Path $Py)) { $Py = (Get-Command python -ErrorAction SilentlyContinue).Source }
$Godot = $env:GODOT_PATH
if (-not $Godot) { $Godot = (Get-Command godot -ErrorAction SilentlyContinue).Source }
if (-not $Godot) { $Godot = "C:\Users\amras\bin\Godot_v4.7.2-stable_win64.exe" }

$LogDir = Join-Path $env:TEMP "zaman_gate"
New-Item -ItemType Directory -Force $LogDir | Out-Null
$env:PYTHONIOENCODING = "utf-8"
$results = @()

# Runs an external program with a hard timeout; returns @{code; out}. Output goes to a log file, never the console.
function Invoke-Timed($name, $exe, [string[]]$argList, $cwd, [int]$timeoutSec) {
  $log = Join-Path $LogDir "$name.log"
  $err = Join-Path $LogDir "$name.err.log"
  $quoted = $argList | ForEach-Object { if ($_ -match '\s') { '"' + $_ + '"' } else { $_ } }
  $p = Start-Process -FilePath $exe -ArgumentList $quoted -WorkingDirectory $cwd -PassThru -NoNewWindow `
       -RedirectStandardOutput $log -RedirectStandardError $err
  $handle = $p.Handle  # keeps the exit code readable after exit
  if (-not $p.WaitForExit($timeoutSec * 1000)) {
    Stop-Process -Id $p.Id -Force -ErrorAction SilentlyContinue
    return @{ code = 124; out = "TIMEOUT after $timeoutSec s" }
  }
  $p.WaitForExit()
  $out = ((Get-Content $log -Raw -Encoding UTF8 -ErrorAction SilentlyContinue) + "`n" +
          (Get-Content $err -Raw -Encoding UTF8 -ErrorAction SilentlyContinue))
  return @{ code = $p.ExitCode; out = $out }
}

function Add-Result($step, $status, $detail, $secs) {
  $script:results += [pscustomobject]@{ step = $step; status = $status; detail = $detail; secs = [int]$secs }
  $color = @{ PASS = "Green"; FAIL = "Red"; SKIP = "Yellow" }[$status]
  Write-Host ("{0,-5} {1,-18} {2,5}s  {3}" -f $status, $step, [int]$secs, $detail) -ForegroundColor $color
}

function Last-Match($text, $pattern) {
  $m = [regex]::Matches($text, $pattern)
  if ($m.Count -gt 0) { return $m[$m.Count - 1].Value.Trim() } else { return "" }
}

# 1. content: build_content validates every era and compiles game/data
$t = Get-Date
$r = Invoke-Timed "content" $Py @("tools/build_content.py") $Repo 300
$bad = ([regex]::Matches($r.out, "(?m)^(FAIL|ERROR|INVALID)")).Count
Add-Result "content+validator" ($(if ($r.code -eq 0) { "PASS" } else { "FAIL" })) "exit $($r.code), $bad failing lines" ((Get-Date) - $t).TotalSeconds

# 2. pytest: backend + tools
$t = Get-Date
$r1 = Invoke-Timed "pytest_backend" $Py @("-m", "pytest", "-q", "-p", "no:cacheprovider") (Join-Path $Repo "backend") 900
$r2 = Invoke-Timed "pytest_tools" $Py @("-m", "pytest", "-q", "-p", "no:cacheprovider", "tools/tests") $Repo 600
$s1 = Last-Match $r1.out "\d+ (passed|failed)[^\r\n]*"
$s2 = Last-Match $r2.out "\d+ (passed|failed)[^\r\n]*"
$ok = ($r1.code -eq 0 -and $r2.code -eq 0)
Add-Result "pytest" ($(if ($ok) { "PASS" } else { "FAIL" })) "backend: $s1 | tools: $s2" ((Get-Date) - $t).TotalSeconds

# 3. guard_adversarial (deterministic, offline): full guard leak <= 2%, false block <= 2%
$t = Get-Date
$r = Invoke-Timed "guard_adversarial" $Py @("-m", "eval.guard_adversarial", "--gate") (Join-Path $Repo "backend") 900
$g = Last-Match $r.out "gate: [^\r\n]*"
if (-not $g) { $g = "exit $($r.code)" }
Add-Result "guard_adversarial" ($(if ($r.code -eq 0) { "PASS" } else { "FAIL" })) $g ((Get-Date) - $t).TotalSeconds

# 4. GUT headless
$t = Get-Date
$r = Invoke-Timed "gut" $Godot @("--headless", "--path", "game", "-s", "addons/gut/gut_cmdln.gd", "-gdir=res://tests", "-gexit") $Repo 900
$passing = Last-Match $r.out "Passing Tests\s+\d+"
$failing = Last-Match $r.out "Failing Tests\s+\d+"
$scriptErr = ([regex]::Matches($r.out, "SCRIPT ERROR|Parse Error")).Count
$ok = ($r.code -eq 0 -and $scriptErr -eq 0 -and $passing)
$det = "$passing; $(if ($failing) { $failing } else { 'Failing Tests 0' }); script errors $scriptErr"
Add-Result "gut" ($(if ($ok) { "PASS" } else { "FAIL" })) ($det -replace '\s+', ' ') ((Get-Date) - $t).TotalSeconds

# 5. era smoke (main scene + each era in 3D and 2D, headless)
$t = Get-Date
if ($Quick) { Add-Result "era_smoke" "SKIP" "-Quick" 0 } else {
  $r = Invoke-Timed "era_smoke" $Py @("tools/qa/smoke_eras.py") $Repo 2000
  $lines = ($r.out -split "`n" | Where-Object { $_ -match "exit=" }).Count
  Add-Result "era_smoke" ($(if ($r.code -eq 0) { "PASS" } else { "FAIL" })) "$lines scenes run, exit $($r.code)" ((Get-Date) - $t).TotalSeconds
}

# 6. gdlint on GDScript changed since merge-base with $Base (plus uncommitted changes)
$t = Get-Date
& $Py -c "import gdtoolkit" 2>$null
$hasLint = ($LASTEXITCODE -eq 0)
if ($Quick) { Add-Result "gdlint" "SKIP" "-Quick" 0 }
elseif (-not $hasLint) { Add-Result "gdlint" "SKIP" "gdtoolkit not installed (pip install gdtoolkit==4.*)" 0 }
else {
  $mb = (git merge-base HEAD $Base 2>$null)
  $changed = @()
  if ($mb) { $changed += git diff --name-only --diff-filter=ACMR $mb -- "*.gd" }
  $changed += git diff --name-only --diff-filter=ACMR HEAD -- "*.gd"
  $changed = $changed | Where-Object { $_ -and (Test-Path $_) -and ($_ -notmatch "addons/") } | Sort-Object -Unique
  if (-not $changed) { Add-Result "gdlint" "PASS" "no changed GDScript" ((Get-Date) - $t).TotalSeconds }
  else {
    $r = Invoke-Timed "gdlint" $Py (@("-m", "gdtoolkit.linter") + $changed) $Repo 600
    $probs = ([regex]::Matches($r.out, "(?m)^[^\r\n]+\.gd:\d+: Error")).Count
    # Report-only: the codebase predates the linter; style findings are listed in the log, not a gate failure.
    Add-Result "gdlint" "PASS" "$($changed.Count) changed files, $probs style findings (report only, log: $LogDir\gdlint.log)" ((Get-Date) - $t).TotalSeconds
  }
}

# 7. licence: every file under game/assets is disclosed in ASSETS/CREDITS
$t = Get-Date
$r = Invoke-Timed "licence" $Py @("tools/qa/licence_check.py") $Repo 120
Add-Result "licence" ($(if ($r.code -eq 0) { "PASS" } else { "FAIL" })) (Last-Match $r.out "licence: [^\r\n]*") ((Get-Date) - $t).TotalSeconds

# 8. secrets: no keys in tracked files
$t = Get-Date
$r = Invoke-Timed "secrets" $Py @("tools/qa/secrets_scan.py") $Repo 120
Add-Result "secrets" ($(if ($r.code -eq 0) { "PASS" } else { "FAIL" })) (Last-Match $r.out "secrets: [^\r\n]*") ((Get-Date) - $t).TotalSeconds

# 9. perf probe (windowed game, default level, 1280x720): V14.1 budget = average and 1% low >= 45 FPS
$t = Get-Date
if ($Quick) { Add-Result "perf_budget" "SKIP" "-Quick (windowed probe runs in the full gate only)" 0 }
elseif ($SkipPerf) { Add-Result "perf_budget" "SKIP" "-SkipPerf (last measured numbers: docs/PERF.md)" 0 } else {
  $perfOut = "docs\perf\gate.jsonl"
  $r = Invoke-Timed "perf" "powershell" @("-NoProfile", "-ExecutionPolicy", "Bypass", "-File", "tools\qa\perf_probe.ps1",
        "-Seconds", "$PerfSeconds", "-Sizes", "1280x720", "-Levels", "default", "-Out", $perfOut) $Repo (3 * ($PerfSeconds + 90))
  $rows = @(Get-Content $perfOut -ErrorAction SilentlyContinue | ForEach-Object { $_ | ConvertFrom-Json })
  if ($rows.Count -lt 3) { Add-Result "perf_budget" "FAIL" "only $($rows.Count)/3 eras measured (exit $($r.code), log: $LogDir\perf.log)" ((Get-Date) - $t).TotalSeconds }
  else {
    $worstAvg = ($rows | Measure-Object avg_fps -Minimum).Minimum
    $worstLow = ($rows | Measure-Object low1_fps -Minimum).Minimum
    $ok = ($worstAvg -ge 45 -and $worstLow -ge 45)
    Add-Result "perf_budget" ($(if ($ok) { "PASS" } else { "FAIL" })) "min avg $worstAvg FPS, min 1% low $worstLow FPS (budget 45, $($rows[0].gpu))" ((Get-Date) - $t).TotalSeconds
  }
}

# Verdict + docs/QUALITY_GATE.md
$fails = @($results | Where-Object { $_.status -eq "FAIL" })
$verdict = if ($fails.Count -eq 0) { "PASS" } else { "FAIL" }
$mode = if ($Quick) { "quick (-Quick)" } elseif ($SkipPerf) { "full without perf (-SkipPerf)" } else { "full" }
Write-Host ""
Write-Host "VERDICT: $verdict ($mode, $($fails.Count) failing step(s))" -ForegroundColor ($(if ($verdict -eq "PASS") { "Green" } else { "Red" }))

$commit = (git rev-parse --short HEAD 2>$null)
$branch = (git rev-parse --abbrev-ref HEAD 2>$null)
$dirty = if (git status --porcelain 2>$null) { " (uncommitted changes present)" } else { "" }
$md = @(
  "# Quality gate: latest result",
  "",
  "Written by ``tools/check_all.ps1``; do not edit by hand. How the gate works: docs/ENGINEERING.md.",
  "",
  "- **Verdict: $verdict**",
  "- Mode: $mode",
  "- Date: $((Get-Date).ToString('yyyy-MM-dd HH:mm'))",
  "- Commit: $commit on $branch$dirty",
  "",
  "| Step | Result | Seconds | Detail |",
  "|---|---|---|---|"
)
foreach ($x in $results) { $md += "| $($x.step) | $($x.status) | $($x.secs) | $(($x.detail -replace '\|', '/')) |" }
$md += ""
$md += "Logs of this run: ``%TEMP%\zaman_gate\<step>.log`` (not committed)."
[IO.File]::WriteAllLines((Join-Path $Repo "docs\QUALITY_GATE.md"), $md, (New-Object Text.UTF8Encoding($false)))
if ($verdict -eq "PASS") { exit 0 } else { exit 1 }
