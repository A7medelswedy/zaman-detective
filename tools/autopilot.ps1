# Zaman Detective autopilot v3: runs Claude Code headless, one fresh session per run (no compaction).
# - Picks the next task itself, SKIPPING tasks listed under "## Blockers" in docs/TASKS.md and
#   tasks that 2 different models failed to finish (skipped for 3 hours).
# - Routes by difficulty tier (A hard / B medium / W Arabic writing); own Claude first for A/B
#   unless AUTOPILOT_NO_CLAUDE exists or its usage is >= 97%; then freellmapi models interleaved by family.
# - Every run has a hard timeout (default 30 min): the whole process tree is killed if it hangs.
# Stops when the target task is ticked, or if AUTOPILOT_STOP exists.
param(
  [string]$UntilTask = "T3.4",
  [int]$MaxRuns = 80,
  [int]$MaxTurns = 150,
  [int]$TimeoutMin = 30,
  [string]$ClaudeModel = "sonnet"   # model used on your own Claude account (opus | sonnet)
)
$ErrorActionPreference = "Continue"
$Repo = Split-Path -Parent $PSScriptRoot
Set-Location $Repo
if (git status --porcelain 2>$null) { git add -A 2>$null; git commit -q -m "autopilot: checkpoint before start (config/task edits)" 2>$null }
$LogDir = Join-Path $Repo "tools\autopilot_logs"
New-Item -ItemType Directory -Force $LogDir | Out-Null

if (-not (Get-Command claude -ErrorAction SilentlyContinue)) { $env:Path += ";$env:USERPROFILE\.local\bin" }
$ClaudeExe = (Get-Command claude -ErrorAction SilentlyContinue).Source
if (-not $ClaudeExe) { Write-Host "claude CLI not found." -ForegroundColor Red; exit 1 }
$HasSettingSources = ((& $ClaudeExe --help 2>&1 | Out-String) -match 'setting-sources')

& $ClaudeExe mcp remove playwright -s user 2>$null | Out-Null
& $ClaudeExe mcp remove context7 -s local 2>$null | Out-Null

# ---------------- Routing tables ----------------
$Tiers = @{
  "A" = @("claude-opus-4-5", "glm-5.3", "deepseek-v4-pro", "kimi-k3-nvidia-direct", "claude-sonnet-4-5",
          "qwen3.8-max", "qwen3-coder-480b-a35b-instruct", "minimax-m3", "glm-5.2")
  "B" = @("claude-sonnet-4-5", "deepseek-v4-pro", "glm-5.2", "qwen3-coder-plus", "minimax-m3",
          "kimi-k3-nvidia-direct", "devstral-2", "glm-5.3", "gpt-oss-120b")
  "W" = @("claude-sonnet-4-5", "gemini-3.8-flash", "qwen3.8-max", "glm-5.3", "claude-opus-4-5",
          "deepseek-v4-pro", "gemini-3.5-flash")
}
$TaskTier = @{
  "T1.2" = "A"; "T1.3" = "A"; "T1.4" = "B"; "T1.5" = "B";
  "T2.1" = "W"; "T2.2" = "A"; "T2.3" = "B"; "T2.4" = "A"; "T2.5" = "B";
  "T3.1" = "A"; "T3.2" = "W"
}
$Cooldown = @{}      # model -> time it can be used again
$NoProgFor = @{}     # "task|model" -> runs without progress
$TaskFails = @{}     # task -> set of models that failed it
$SkipUntil = @{}     # task -> time until which it is skipped
$UsageThreshold = 97

function Get-ClaudeUsagePct {
  try {
    $o = (& $ClaudeExe -p "/usage" --setting-sources project,local --max-turns 1 2>&1 | Out-String)
    [IO.File]::WriteAllText((Join-Path $LogDir "last_usage_check.txt"), $o)
    $nums = @()
    foreach ($line in ($o -split "`n")) {
      if ($line -match '(?i)current (session|week).*used') {
        foreach ($m in [regex]::Matches($line, '(\d{1,3})\s*%')) { $nums += [int]$m.Groups[1].Value }
      }
    }
    if ($nums.Count -gt 0) { return ($nums | Measure-Object -Maximum).Maximum }
  } catch {}
  return $null
}
function Get-OpenCount { (Select-String -Path "docs\TASKS.md" -Pattern '^- \[ \] \*\*T').Count }
function Get-BlockedTasks {
  $txt = Get-Content "docs\TASKS.md" -Raw -Encoding UTF8
  $i = $txt.IndexOf("## Blockers")
  if ($i -lt 0) { return @() }
  return @([regex]::Matches($txt.Substring($i), '\*\*(T[0-9.]+)') | ForEach-Object { $_.Groups[1].Value } | Select-Object -Unique)
}
function Test-TemplatesInstalled { return Test-Path "$env:APPDATA\Godot\export_templates\4.7.2.stable\web_nothreads_release.zip" }
function Get-NextTaskId {
  $blocked = Get-BlockedTasks
  if (Test-TemplatesInstalled) { $blocked = @($blocked | Where-Object { $_ -ne "T1.5" }) }
  foreach ($m in (Select-String -Path "docs\TASKS.md" -Pattern '^- \[ \] \*\*(T[0-9.]+)\*\*' -Encoding UTF8)) {
    $t = $m.Matches[0].Groups[1].Value
    if ($blocked -contains $t) { continue }
    if ($SkipUntil.ContainsKey($t) -and (Get-Date) -lt $SkipUntil[$t]) { continue }
    return $t
  }
  return $null
}
function Test-TargetDone {
  $m = Select-String -Path "docs\TASKS.md" -Pattern ("\*\*" + [regex]::Escape($UntilTask) + "\*\*") -Encoding UTF8
  return ($m -and ($m[0].Line -match '^- \[x\]'))
}
function Test-Available($model) { return (-not $Cooldown.ContainsKey($model)) -or ((Get-Date) -ge $Cooldown[$model]) }

function Select-Backend([string]$task, [int]$run) {
  $tier = if ($TaskTier.ContainsKey($task)) { $TaskTier[$task] } else { "A" }
  $noClaude = Test-Path "AUTOPILOT_NO_CLAUDE"
  if (-not $noClaude -and $HasSettingSources -and $tier -ne "W" -and (Test-Available "own-claude") `
      -and -not ($NoProgFor["$task|own-claude"] -ge 2)) {
    $pct = Get-ClaudeUsagePct
    if ($pct -ne $null) { Write-Host "  Claude usage: $pct%" }
    if ($pct -eq $null -or $pct -lt $UsageThreshold) {
      return @{ name = "own-claude"; model = $ClaudeModel; args = @("--setting-sources", "project,local"); tier = $tier }
    }
    $script:Cooldown["own-claude"] = (Get-Date).AddMinutes(60)
    Write-Host "  Claude at $pct% -> freellmapi for the next hour" -ForegroundColor Yellow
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
        '^status'   { $st = (Get-Content "docs\STATUS.md" -Tail 6 -Encoding UTF8) -join "`n"; Send-Tg "Open tasks: $(Get-OpenCount)`n$st" }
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
  "Bash(godot *)","Bash(godot)","Bash(C:/Users/amras/bin/Godot_v4.7.2-stable_win64.exe *)","Bash(C:/Users/amras/bin/Godot_v4.7.2-stable_win64_console.exe *)",
  "Bash(/c/Users/amras/bin/Godot_v4.7.2-stable_win64.exe *)","Bash(/c/Users/amras/bin/Godot_v4.7.2-stable_win64_console.exe *)",
  "Bash(python *)","Bash(pytest *)","Bash(C:/venvs/zaman/Scripts/python.exe *)","Bash(/c/venvs/zaman/Scripts/python.exe *)","Bash(uvicorn *)","Bash(timeout *)",
  "WebFetch(domain:docs.godotengine.org)","WebFetch(domain:github.com)"
)
function Quote([string]$s) { return '"' + ($s -replace '"', '\"') + '"' }

function Get-Prompt([string]$task) {
@"
You are running HEADLESS from an autopilot script. No human is watching and nobody will answer questions.
YOUR TASK THIS RUN: $task (in docs/TASKS.md). Work only on it.
1) Read CLAUDE.md, docs/STATUS.md, docs/TASKS.md and any HUMAN NOTE lines at the end of docs/PLAN_LOG.md (especially the How to work section). Read other docs only as needed.
2) If the task has a Before: step, do it first exactly as written.
3) Meet the acceptance criteria, run the tests (GUT headless + pytest), then git add -A, git commit -m '${task}: <summary>',
   tick $task in docs/TASKS.md, append 2-3 lines to docs/STATUS.md, and commit again.
4) If the task is too big for one run: finish a clean, tested, committed sub-part, write exactly what remains under
   $task in docs/STATUS.md, and stop. Never leave the repo broken.
5) If truly blocked on the human: add it under Blockers in docs/TASKS.md (mention **$task**) and in NEEDS_HUMAN.md, commit, stop.
Rules: Python venv at C:\venvs\zaman. Godot: run it as the plain command godot (e.g. godot --headless --path game ...), which is on PATH; if not found use /c/Users/amras/bin/Godot_v4.7.2-stable_win64.exe. ALWAYS use --headless
and never launch the game window or long-running servers without a timeout (they hang the run). Run --headless --import after
adding class_name scripts. Godot 4 only (check docs.godotengine.org via WebFetch). Keep command output short. Never print whole files.
End with one line in Egyptian Arabic summarizing what you did.
"@
}

for ($i = 1; $i -le $MaxRuns; $i++) {
  Read-TgCommands
  if (Test-Path "AUTOPILOT_STOP") { Write-Host "AUTOPILOT_STOP found. Stopping."; Send-Tg "Autopilot stopped (AUTOPILOT_STOP)."; Remove-Item "AUTOPILOT_STOP"; break }
  if (Test-TargetDone) { Write-Host "Target $UntilTask is done. Stopping." -ForegroundColor Green; break }

  $task = Get-NextTaskId
  if (-not $task) {
    Write-Host "  No runnable tasks (all done, blocked, or skipped). Sleeping 30 min then re-checking..." -ForegroundColor Yellow
    Start-Sleep -Seconds 1800; $SkipUntil = @{}; continue
  }
  $be = Select-Backend $task $i
  if (-not $be) {
    Write-Host "  Every model is cooling down or failed $task. Skipping $task for 3 hours." -ForegroundColor Yellow
    $SkipUntil[$task] = (Get-Date).AddHours(3); continue
  }

  $before = Get-OpenCount
  $stamp = Get-Date -Format "yyyyMMdd-HHmmss"
  $safeModel = $be.model -replace '[^a-zA-Z0-9.\-]', '_'
  $log = Join-Path $LogDir "run-$stamp-$task-$($be.name)-$safeModel.log"
  $errLog = "$log.err"
  $promptFile = Join-Path $LogDir "prompt-current.txt"
  [IO.File]::WriteAllText($promptFile, (Get-Prompt $task))
  Write-Host "[$stamp] Run $i - $task (tier $($be.tier)) - $($be.name) / $($be.model) - open: $before" -ForegroundColor Cyan

  $argList = @("-p", "--model", $be.model, "--max-turns", "$MaxTurns", "--permission-mode", "acceptEdits", "--allowedTools") + $Allowed + $be.args
  $argStr = ($argList | ForEach-Object { Quote $_ }) -join ' '
  $p = Start-Process -FilePath $ClaudeExe -ArgumentList $argStr -RedirectStandardInput $promptFile `
       -RedirectStandardOutput $log -RedirectStandardError $errLog -NoNewWindow -PassThru
  if (-not $p.WaitForExit($TimeoutMin * 60 * 1000)) {
    Write-Host "  Run exceeded $TimeoutMin min -> killing it (and its child processes)" -ForegroundColor Red
    & taskkill /PID $p.Id /T /F 2>$null | Out-Null
  }
  $text = ""
  if (Test-Path $log) { $text += (Get-Content $log -Raw -Encoding UTF8 -ErrorAction SilentlyContinue) }
  if (Test-Path $errLog) { $text += (Get-Content $errLog -Raw -Encoding UTF8 -ErrorAction SilentlyContinue) }
  $lastLine = (($text -split "`n") | Where-Object { $_.Trim() } | Select-Object -Last 1)
  if ($lastLine) { Write-Host "  says: $lastLine" }
  $key = if ($be.name -eq "own-claude") { "own-claude" } else { $be.model }

  $limited = $text -match '(?i)usage limit|rate limit|limit reached|limit will reset|\b429\b|quota exceeded|overloaded'
  $broken  = $text -match '(?i)\b401\b|\b403\b|invalid api key|please run /login|not logged in|model not found|no such model|ECONNREFUSED|API Error: 5\d\d'
  if ($limited) { $Cooldown[$key] = (Get-Date).AddMinutes(60); Write-Host "  $key rate-limited -> cooldown 60 min" -ForegroundColor Yellow }
  elseif ($broken) { $Cooldown[$key] = (Get-Date).AddHours(6); Write-Host "  $key unavailable -> cooldown 6 h" -ForegroundColor Yellow }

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
