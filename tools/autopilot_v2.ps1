# Zaman Detective autopilot v3: runs Claude Code headless, one fresh session per run (no compaction).
# - Picks the next task itself, SKIPPING tasks listed under "## Blockers" in docs/TASKS_V2.md and
#   tasks that 2 different models failed to finish (skipped for 3 hours).
# - Routes by difficulty tier (A hard / B medium / W Arabic writing); own Claude first for A/B
#   unless AUTOPILOT_NO_CLAUDE exists or its usage is >= 97%; then freellmapi models interleaved by family.
# - Every run has a hard timeout (default 30 min): the whole process tree is killed if it hangs.
# Stops when the target task is ticked, or if AUTOPILOT_STOP exists.
param(
  [string]$UntilTask = "V13.6",
  [int]$MaxRuns = 200,
  [int]$MaxTurns = 250,
  [int]$TimeoutMin = 90,
  [int]$IdleMin = 25,
  [string]$ClaudeModel = "sonnet"   # model used on your own Claude account (opus | sonnet)
)
$ErrorActionPreference = "Continue"
# Turn off console QuickEdit: clicking/selecting text in this window would otherwise FREEZE the script until Enter is pressed.
try {
  Add-Type -TypeDefinition @"
using System; using System.Runtime.InteropServices;
public static class ConQE {
  [DllImport("kernel32.dll")] static extern IntPtr GetStdHandle(int n);
  [DllImport("kernel32.dll")] static extern bool GetConsoleMode(IntPtr h, out uint m);
  [DllImport("kernel32.dll")] static extern bool SetConsoleMode(IntPtr h, uint m);
  public static void Off() { IntPtr h = GetStdHandle(-10); uint m; if (GetConsoleMode(h, out m)) { m = (m & ~0x0040u) | 0x0080u; SetConsoleMode(h, m); } }
}
"@
  [ConQE]::Off()
} catch {}
$Repo = Split-Path -Parent $PSScriptRoot
Set-Location $Repo
if (git status --porcelain 2>$null) { git add -A 2>$null; git commit -q -m "autopilot: checkpoint before start (config/task edits)" 2>$null }
$LogDir = Join-Path $Repo "tools\autopilot_logs"
New-Item -ItemType Directory -Force $LogDir | Out-Null

# Make Blender callable as `blender`; re-checked before every run so a later install is picked up.
function Ensure-Blender {
if (-not (Get-Command blender -ErrorAction SilentlyContinue)) {
  # Fast and bounded: a remembered path first, then shallow searches only (a deep -Recurse over wildcard folders can run for many minutes).
  $bl = @()
  $cache = Join-Path $Repo "tools\blender_path.txt"
  if (Test-Path $cache) { $cp = (Get-Content $cache -Raw).Trim(); if ($cp -and (Test-Path $cp)) { $bl = @(Get-Item $cp) } }
  if ($bl.Count -eq 0) {
    foreach ($root in @("D:\blender42", "C:\Program Files\Blender Foundation", "$env:LOCALAPPDATA\Programs\Blender Foundation", "C:\Program Files (x86)\Steam\steamapps\common\Blender")) {
      if (-not (Test-Path $root)) { continue }
      $f = Get-ChildItem $root -Filter blender.exe -Recurse -Depth 3 -ErrorAction SilentlyContinue | Sort-Object FullName -Descending | Select-Object -First 1
      if ($f) { $bl = @($f); Set-Content -Path $cache -Value $f.FullName; break }
    }
  }
  if ($bl.Count -eq 0) {
    $sh = New-Object -ComObject WScript.Shell
    foreach ($lnk in (Get-ChildItem "$env:APPDATA\Microsoft\Windows\Start Menu\Programs\Blender*","$env:ProgramData\Microsoft\Windows\Start Menu\Programs\Blender*" -Filter *.lnk -Recurse -ErrorAction SilentlyContinue)) {
      $tp = $sh.CreateShortcut($lnk.FullName).TargetPath
      if ($tp -and (Test-Path $tp) -and ($tp -match 'blender\.exe$')) { $bl = @(Get-Item $tp); break }
    }
  }
  if ($bl.Count -gt 0) { $env:Path += ";" + $bl[0].DirectoryName; Write-Host "Blender: $($bl[0].FullName)" }
  else { Write-Host "Blender not found (V12.2 and V12.5 will use fallbacks)" -ForegroundColor Yellow }
}
}
Ensure-Blender
if (-not (Get-Command claude -ErrorAction SilentlyContinue)) { $env:Path += ";$env:USERPROFILE\.local\bin" }
$ClaudeExe = (Get-Command claude -ErrorAction SilentlyContinue).Source
if (-not $ClaudeExe) { Write-Host "claude CLI not found." -ForegroundColor Red; exit 1 }
$HasSettingSources = ((& $ClaudeExe --help 2>&1 | Out-String) -match 'setting-sources')

& $ClaudeExe mcp remove playwright -s user 2>$null | Out-Null
& $ClaudeExe mcp remove context7 -s local 2>$null | Out-Null

# ---------------- Routing tables ----------------
$Tiers = @{
  # Removed on purpose: glm-5.3 and gemini-3.8-flash (Claude Code rejects them instantly: unrecognized_model)
  # and the claude-* aliases of the router (they burned tokens and wrote junk when used as free models).
  "A" = @("deepseek-v4-pro", "kimi-k3-nvidia-direct", "qwen3.8-max", "qwen3-coder-480b-a35b-instruct",
          "minimax-m3", "glm-5.2", "nemotron-3-ultra-550b", "qwen3.5-397b", "glm-4.7")
  "B" = @("deepseek-v4-pro", "glm-5.2", "qwen3-coder-plus", "minimax-m3",
          "kimi-k3-nvidia-direct", "devstral-2", "gpt-oss-120b", "glm-4.7-flash", "qwen3-coder",
          "deepseek-v4-flash", "gemma-4-31b", "mistral-large-4")
  "W" = @("qwen3.8-max", "deepseek-v4-pro", "gpt-oss-120b", "glm-4.7-flash", "gemma-4-31b", "gemini-3.5-flash")
}
$TaskTier = @{
  "V0.1" = "A"; "V1.1" = "A"; "V1.2" = "A"; "V1.3" = "A"; "V1.4" = "A";
  "V2.1" = "A"; "V2.2" = "A"; "V2.3" = "B";
  "V3.1" = "A"; "V3.2" = "A"; "V3.3" = "A"; "V3.4" = "A"; "V3.5" = "A"; "V3.6" = "B";
  "V4.1" = "B"; "V4.2" = "B"; "V4.3" = "B";
  "V5.1" = "B"; "V5.2" = "B"; "V5.3" = "A"; "V6.1" = "A"; "V6.2" = "B"
}
$Cooldown = @{}      # model -> time it can be used again
$NoProgFor = @{}     # "task|model" -> runs without progress
$TaskFails = @{}     # task -> set of models that failed it
$SkipUntil = @{}     # task -> time until which it is skipped
$UsageThreshold = 100   # percent of the 5-hour SESSION limit (the weekly limit is ignored)

function Get-ClaudeUsagePct {
  try {
    $o = (& $ClaudeExe -p "/usage" --setting-sources project,local --max-turns 1 2>&1 | Out-String)
    [IO.File]::WriteAllText((Join-Path $LogDir "last_usage_check.txt"), $o)
    $nums = @()
    foreach ($line in ($o -split "`n")) {
      if ($line -match '(?i)current session.*used') {
        foreach ($m in [regex]::Matches($line, '(\d{1,3})\s*%')) { $nums += [int]$m.Groups[1].Value }
      }
    }
    if ($nums.Count -gt 0) { return ($nums | Measure-Object -Maximum).Maximum }
  } catch {}
  return $null
}
function Get-OpenCount { (Select-String -Path "docs\TASKS_V2.md" -Pattern '^- \[ \] \*\*V').Count }
function Get-BlockedTasks {
  $txt = Get-Content "docs\TASKS_V2.md" -Raw -Encoding UTF8
  $i = $txt.IndexOf("## Blockers")
  if ($i -lt 0) { return @() }
  return @([regex]::Matches($txt.Substring($i), '\*\*(V[0-9.]+)') | ForEach-Object { $_.Groups[1].Value } | Select-Object -Unique)
}
function Test-TemplatesInstalled { return Test-Path "$env:APPDATA\Godot\export_templates\4.7.2.stable\web_nothreads_release.zip" }
function Get-NextTaskId {
  $blocked = Get-BlockedTasks
  if (Test-TemplatesInstalled) { $blocked = @($blocked | Where-Object { $_ -ne "T1.5" }) }
  foreach ($m in (Select-String -Path "docs\TASKS_V2.md" -Pattern '^- \[ \] \*\*(V[0-9.]+)\*\*' -Encoding UTF8)) {
    $t = $m.Matches[0].Groups[1].Value
    if ($blocked -contains $t) { continue }
    if ($SkipUntil.ContainsKey($t) -and (Get-Date) -lt $SkipUntil[$t]) { continue }
    if ((Test-ClaudeBusy) -and ($ClaudeOnly -contains $t)) { continue }
    return $t
  }
  return $null
}
function Test-TargetDone {
  $m = Select-String -Path "docs\TASKS_V2.md" -Pattern ("\*\*" + [regex]::Escape($UntilTask) + "\*\*") -Encoding UTF8
  return ($m -and ($m[0].Line -match '^- \[x\]'))
}
function Test-ClaudeBusy { return ($Cooldown.ContainsKey("own-claude") -and ((Get-Date) -lt $Cooldown["own-claude"])) }
function Test-Available($model) { return (-not $Cooldown.ContainsKey($model)) -or ((Get-Date) -ge $Cooldown[$model]) }

# Tasks that need Claude-quality Egyptian Arabic or careful engineering: never given to free models (they wait for Claude instead).
$ClaudeOnly = @("V7.11","V7.12","V7.13","V7.14","V7.15","V7.4","V7.7","V8.0","V8.2","V8.3","V8.4","V8.8","V9.1","V9.2","V9.3","V9.4","V10.4","V10.5","V10.6","V10.7","V10.0","V10.1","V10.2","V10.3","V11.1","V12.1","V12.2","V12.3","V12.4","V12.5","V12.6","V12.7","V12.8","V11.2","V11.3","V11.4","V13.1","V13.2","V13.3","V13.4","V13.5","V13.6","V14.1","V14.2","V14.3","V14.4","V14.5","V14.6","V15.1","V15.2","V16.1","V16.2","V16.3","V16.4","V16.5","V16.6","V17.1","V17.2","V17.3","V17.4")
function Select-Backend([string]$task, [int]$run) {
  $tier = if ($TaskTier.ContainsKey($task)) { $TaskTier[$task] } else { "A" }
  $noClaude = Test-Path "AUTOPILOT_NO_CLAUDE"
  if (-not $noClaude -and $HasSettingSources -and $tier -ne "W") {
    while ($true) {
      if (Test-Path "AUTOPILOT_STOP") { return $null }
      if (Test-Available "own-claude") {
        $pct = Get-ClaudeUsagePct
        if ($pct -ne $null) { Write-Host "  Claude usage: $pct%" }
        if ($pct -eq $null -or $pct -lt $UsageThreshold) {
          $m = if ($task -match '^V(12|14|15|16|17)\.|^V13\.1$') { "opus" } else { $ClaudeModel }; return @{ name = "own-claude"; model = $m; args = @("--setting-sources", "project,local"); tier = $tier }
        }
        $script:Cooldown["own-claude"] = (Get-Date).AddMinutes(20)
        Write-Host "  Claude at $pct% -> free models for 20 min, then re-check the 5-hour session usage" -ForegroundColor Yellow
      }
      if ($ClaudeOnly -contains $task) {
        Write-Host "  $task needs Claude quality -> deferred until Claude is back; running other tasks on free models meanwhile" -ForegroundColor Yellow
        $script:SkipUntil[$task] = $script:Cooldown["own-claude"]
        return @{ name = "defer" }
      }
      break
    }
  }
  $list = @($Tiers[$tier])
  if ($list.Count -ge 2 -and ($run % 2 -eq 0)) { $list = @($list[1], $list[0]) + $list[2..($list.Count - 1)] }
  foreach ($m in $list) {
    if ((Test-Available $m) -and -not ($NoProgFor["$task|$m"] -ge 2)) {
      return @{ name = "freellmapi"; model = $m; args = @(); tier = $tier }
    }
  }
  return $null
}

# ---- Optional Telegram: tools/notify.local.json = { "bot_token": "...", "chat_id": "..." } ----
$Tg = $null; $TgOffset = 0
$TgFile = Join-Path $Repo "tools\notify.local.json"
if (Test-Path $TgFile) { $Tg = Get-Content $TgFile -Raw | ConvertFrom-Json }
function Send-Tg([string]$msg) {
  if (-not $Tg) { return }
  try { Invoke-RestMethod -Method Post "https://api.telegram.org/bot$($Tg.bot_token)/sendMessage" -Body @{ chat_id = $Tg.chat_id; text = $msg } | Out-Null } catch {}
}
function Read-TgCommands {
  if (-not $Tg) { return }
  try {
    $r = Invoke-RestMethod "https://api.telegram.org/bot$($Tg.bot_token)/getUpdates?offset=$script:TgOffset&timeout=0"
    foreach ($u in $r.result) {
      $script:TgOffset = $u.update_id + 1
      if ("$($u.message.chat.id)" -ne "$($Tg.chat_id)") { continue }
      $c = "$($u.message.text)".Trim().ToLower()
      switch -Regex ($c) {
        '^stop'     { New-Item -ItemType File -Force "AUTOPILOT_STOP" | Out-Null; Send-Tg "OK: will stop after this run." }
        '^noclaude' { New-Item -ItemType File -Force "AUTOPILOT_NO_CLAUDE" | Out-Null; Send-Tg "OK: freellmapi only." }
        '^claude'   { Remove-Item "AUTOPILOT_NO_CLAUDE" -ErrorAction SilentlyContinue; Send-Tg "OK: Claude allowed again." }
        '^status'   { $st = (Get-Content "docs\STATUS_V2.md" -Tail 6 -Encoding UTF8) -join "`n"; Send-Tg "Open tasks: $(Get-OpenCount)`n$st" }
        '^note (.+)' { Add-Content "docs\PLAN_LOG.md" "`n- $(Get-Date -Format 'yyyy-MM-dd HH:mm') HUMAN NOTE: $($Matches[1])" -Encoding UTF8; Send-Tg "OK: note saved for the next run." }
        default     { Send-Tg "Commands: status | stop | noclaude | claude | note <text>" }
      }
    }
  } catch {}
}
Send-Tg "Autopilot started (target $UntilTask). Send: status | stop | noclaude | claude | note <text>"

$Allowed = @(
  "Bash(git *)","Bash(cat *)","Bash(head *)","Bash(tail *)","Bash(grep *)","Bash(find *)",
  "Bash(cp *)","Bash(mv *)","Bash(echo *)","Bash(where *)","Bash(which *)","Bash(cd *)",
  "Bash(claude mcp *)","Bash(C:/venvs/zaman/*)","Bash(powershell *)","Bash(unzip *)",
  "Bash(curl *)","Bash(godot *)","Bash(blender *)","Bash(ffmpeg *)","Bash(ffprobe *)","mcp__godot","mcp__blender","Bash(godot)","Bash(C:/Users/amras/bin/Godot_v4.7.2-stable_win64.exe *)","Bash(C:/Users/amras/bin/Godot_v4.7.2-stable_win64_console.exe *)",
  "Bash(/c/Users/amras/bin/Godot_v4.7.2-stable_win64.exe *)","Bash(/c/Users/amras/bin/Godot_v4.7.2-stable_win64_console.exe *)",
  "Bash(python *)","Bash(pytest *)","Bash(C:/venvs/zaman/Scripts/python.exe *)","Bash(/c/venvs/zaman/Scripts/python.exe *)","Bash(uvicorn *)","Bash(timeout *)",
  "WebFetch(domain:docs.godotengine.org)","WebFetch(domain:github.com)","WebFetch(domain:kenney.nl)","WebFetch(domain:opengameart.org)","WebFetch(domain:itch.io)","WebFetch(domain:ai.google.dev)"
)
function Quote([string]$s) { return '"' + ($s -replace '"', '\"') + '"' }

function Get-Prompt([string]$task) {
@"
You are running HEADLESS from an autopilot script. No human is watching and nobody will answer questions.
YOUR TASK THIS RUN: $task (in docs/TASKS_V2.md). Work only on it.
0) You are on the current git branch (merge/instinct-* or v2, a separate worktree). Stay on it. Never switch to, touch or merge into main. Also read docs/CLAUDE_CODE_PLAN.md and docs/EVAL_FINDINGS.md when the task mentions them. For V12 tasks also read the paragraph that starts with "Common rules for every V12 task" in docs/TASKS_V2.md and follow it.
1) Read CLAUDE.md, docs/STATUS.md (baseline), docs/STATUS_V2.md (v2 progress), docs/TASKS_V2.md and any HUMAN NOTE lines at the end of docs/PLAN_LOG.md (especially the How to work section). Read other docs only as needed.
2) If the task has a Before: step, do it first exactly as written.
3) Meet the acceptance criteria, run the tests (GUT headless + pytest), then git add -A, git commit -m '${task}: <summary>',
   tick $task in docs/TASKS_V2.md, append 2-3 lines to docs/STATUS_V2.md, and commit again.
4) If the task is too big for one run: finish a clean, tested, committed sub-part, write exactly what remains under
   $task in docs/STATUS_V2.md, and stop. Never leave the repo broken.
5) If truly blocked on the human: add it under Blockers in docs/TASKS_V2.md (mention **$task**) and in NEEDS_HUMAN.md, commit, stop.
6) WORK SMART. (a) If the acceptance criterion cannot be reached in one run, do the largest reachable part, write a short "remaining" list in docs/STATUS_V2.md, and tick the task when its main part is done; never repeat a pass without new evidence. (b) Before the next pass read your previous pass notes in docs/STATUS_V2.md: if the remaining list is the same, CHANGE the approach instead of repeating it. (c) When blocked (missing key, blocked download, server down, a tool refuses) look for another way first (another provider or source, build it yourself, a subagent, a smaller scope) and only then log it for the human. (d) Judge by measurable checks (FPS numbers, test counts, montages), never by taste alone. (e) A task that needs an unreachable ideal (for example "every view at least 7") must be closed with an honest remaining list, not looped.
7) RESUMABLE WORK (a run can be killed at any moment by a timeout, an idle watchdog or the usage limit). At the start read docs/progress/<task>.md if it exists (and the last lines of docs/STATUS_V2.md) and CONTINUE from there; never redo a finished part. After every finished sub-step, append to docs/progress/<task>.md what is done and what is next (one or two lines) and git commit; commit at least every 15 minutes of work. Do not wait on anything for more than a few minutes: if a command or process hangs, stop it, note it in the progress file and move to another part. Never start a long job (training, full-capture) without a timeout and without writing its command and expected duration in the progress file first.
Rules: Python venv at C:\venvs\zaman. Godot: run it as the plain command godot (e.g. godot --headless --path game ...), which is on PATH; if not found use /c/Users/amras/bin/Godot_v4.7.2-stable_win64.exe. ALWAYS use --headless
and never launch the game window or long-running servers without a timeout (the one exception is powershell -File tools\capture_views.ps1, which has its own timeout and is how you SEE the game) (they hang the run). Run --headless --import after
adding class_name scripts. Godot 4 only (check docs.godotengine.org via WebFetch). Keep command output short. Never print whole files.
ASSETS: only CC0/own/AI-generated; fetch from kenney.nl, opengameart.org, itch.io (check license is CC0) or generate images with the Gemini API from a Python script (key in backend/.env, never print it); record source+license in docs/ASSETS.md and CREDITS.md. If backend/.env is missing, use CC0 packs only.
HUMAN REVIEW: anything the human must SEE or HEAR to judge (look, art style, sound, feel), add a line to NEEDS_REVIEW.md: '- [ ] ${task}: what to look at + exact command to run it (e.g. godot --path game scenes/...)', then keep going; do not wait.
End with one line in Egyptian Arabic summarizing what you did.
"@
}

for ($i = 1; $i -le $MaxRuns; $i++) {
  Read-TgCommands
  if (Test-Path "AUTOPILOT_STOP") { Write-Host "AUTOPILOT_STOP found. Stopping."; Send-Tg "Autopilot stopped (AUTOPILOT_STOP)."; Remove-Item "AUTOPILOT_STOP"; break }
  if (Test-TargetDone) { Write-Host "Target $UntilTask is done. Stopping." -ForegroundColor Green; break }

  $task = Get-NextTaskId
  if (-not $task) {
    Write-Host "  No runnable tasks right now (only Claude-only tasks left while Claude is limited, or all done/blocked). Re-checking in 10 min..." -ForegroundColor Yellow
    Start-Sleep -Seconds 600; $SkipUntil = @{}; continue
  }
  $be = Select-Backend $task $i
  if ($be -and $be.name -eq "defer") { continue }
  if (-not $be) {
    Write-Host "  Every model is cooling down or failed $task. Skipping $task for 3 hours." -ForegroundColor Yellow
    $SkipUntil[$task] = (Get-Date).AddHours(3); continue
  }

  $before = Get-OpenCount
  $stamp = Get-Date -Format "yyyyMMdd-HHmmss"
  $safeModel = $be.model -replace '[^a-zA-Z0-9.\-]', '_'
  $log = Join-Path $LogDir "run-$stamp-$task-$($be.name)-$safeModel.log"
  $errLog = "$log.err"
  Ensure-Blender
  $promptFile = Join-Path $LogDir "prompt-current.txt"
  [IO.File]::WriteAllText($promptFile, (Get-Prompt $task))
  Write-Host "[$stamp] Run $i - $task (tier $($be.tier)) - $($be.name) / $($be.model) - open: $before" -ForegroundColor Cyan

  $argList = @("-p", "--model", $be.model, "--max-turns", "$MaxTurns", "--permission-mode", "acceptEdits", "--allowedTools") + $Allowed + $be.args
  $argStr = ($argList | ForEach-Object { Quote $_ }) -join ' '
  $p = Start-Process -FilePath $ClaudeExe -ArgumentList $argStr -RedirectStandardInput $promptFile `
       -RedirectStandardOutput $log -RedirectStandardError $errLog -NoNewWindow -PassThru
  $killReason = ""
  $startT = Get-Date; $lastFp = ""; $lastChange = Get-Date
  while (-not $p.WaitForExit(60000)) {
    $fp = "" + (git rev-parse HEAD 2>$null) + (git status --porcelain 2>$null | Out-String) + (git diff --shortstat 2>$null | Out-String)
    if ($fp -ne $lastFp) { $lastFp = $fp; $lastChange = Get-Date }
    if (((Get-Date) - $startT).TotalMinutes -ge $TimeoutMin) { $killReason = "exceeded $TimeoutMin min"; break }
    if (((Get-Date) - $lastChange).TotalMinutes -ge $IdleMin) { $killReason = "idle for $IdleMin min (no file or commit change)"; break }
  }
  if ($killReason) {
    Write-Host "  Run killed: $killReason (and its child processes)" -ForegroundColor Red
    & taskkill /PID $p.Id /T /F 2>$null | Out-Null
    Add-Content "docs\STATUS_V2.md" "`n- $task run killed ($killReason) at $(Get-Date -Format 'yyyy-MM-dd HH:mm'). Resume from the last commit and docs/progress/$task.md; do not redo finished parts."
  }
  $text = ""
  if (Test-Path $log) { $text += (Get-Content $log -Raw -Encoding UTF8 -ErrorAction SilentlyContinue) }
  if (Test-Path $errLog) { $text += (Get-Content $errLog -Raw -Encoding UTF8 -ErrorAction SilentlyContinue) }
  $lastLine = (($text -split "`n") | Where-Object { $_.Trim() } | Select-Object -Last 1)
  if ($lastLine) { Write-Host "  says: $lastLine" }
  $key = if ($be.name -eq "own-claude") { "own-claude" } else { $be.model }

  $tail = if ($text.Length -gt 1200) { $text.Substring($text.Length - 1200) } else { $text }
  # own Claude: only real account-limit messages count (the agent's own summary may mention 429/rate limit of other APIs)
  if ($be.name -eq 'own-claude') { $limited = $tail -match '(?i)usage limit reached|you.ve hit your|limit will reset|claude usage limit|5-hour limit' }
  else { $limited = $tail -match '(?i)usage limit|rate limit|limit reached|limit will reset|\b429\b|quota exceeded|overloaded' }
  $broken  = $tail -match '(?i)API Error: (401|403)|401 Unauthorized|403 Forbidden|invalid api key|please run /login|not logged in|model not found|no such model|ECONNREFUSED|API Error: 5\d\d'
  if ($limited) { $Cooldown[$key] = (Get-Date).AddMinutes(60); Write-Host "  $key rate-limited -> cooldown 60 min" -ForegroundColor Yellow }
  elseif ($broken) { $Cooldown[$key] = (Get-Date).AddMinutes(45); Write-Host "  $key unavailable -> cooldown 45 min" -ForegroundColor Yellow }

  if (git status --porcelain) { git add -A 2>$null; git commit -q -m "autopilot: checkpoint after run $i ($task, $($be.model))" 2>$null }

  $after = Get-OpenCount
  Send-Tg "Run $i | $task | $($be.model) | open tasks: $before -> $after`n$lastLine"
  if ($after -lt $before) {
    Write-Host "  -> progress! open tasks now: $after" -ForegroundColor Green
  } elseif (-not $limited -and -not $broken) {
    $NoProgFor["$task|$key"] = 1 + [int]$NoProgFor["$task|$key"]
    if (-not $TaskFails.ContainsKey($task)) { $TaskFails[$task] = @{} }
    $TaskFails[$task][$key] = $true
    Write-Host "  -> $task not finished yet with $key ($($NoProgFor["$task|$key"])x)"
    if ($key -eq "own-claude" -and $NoProgFor["$task|$key"] -ge 3) {
      $tf = "docs\TASKS_V2.md"
      $c = Get-Content $tf -Raw -Encoding UTF8
      $pat = '(?m)^- \[ \] (\*\*' + [regex]::Escape($task) + '\*\*)'
      $c2 = [regex]::Replace($c, $pat, '- [x] $1(AUTO-CLOSED after 3 passes without finishing; remaining work is listed in docs/STATUS_V2.md) ')
      if ($c2 -ne $c) {
        [IO.File]::WriteAllText($tf, $c2, (New-Object Text.UTF8Encoding($false)))
        git add -A 2>$null; git commit -q -m "autopilot: auto-close $task after 3 passes" 2>$null
        Add-Content "NEEDS_HUMAN.md" "`n- [ ] $(Get-Date -Format 'yyyy-MM-dd HH:mm') Autopilot auto-closed $task after 3 passes (loop guard). Read its remaining list in docs/STATUS_V2.md."
        Write-Host "  LOOP GUARD: $task closed after 3 passes, moving on" -ForegroundColor Yellow
      }
    }
    if ($TaskFails[$task].Count -ge 3) {
      $SkipUntil[$task] = (Get-Date).AddHours(3); $TaskFails[$task] = @{}
      Write-Host "  3 models could not finish $task -> skipping it for 3 hours" -ForegroundColor Yellow
      Add-Content "NEEDS_HUMAN.md" "`n- [ ] $(Get-Date -Format 'yyyy-MM-dd HH:mm') Autopilot: $task not finished after several models; skipped for 3h. See docs/STATUS.md."
    }
  }
  Start-Sleep -Seconds 10
}
Send-Tg "Autopilot finished. Open tasks: $(Get-OpenCount)"
Write-Host "Autopilot finished." -ForegroundColor Green
