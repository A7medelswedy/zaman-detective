# Network autopilot: separate from the Zaman autopilot. Runs Claude Code headless (Opus), one FRESH session per phase,
# phases hand over through files in %USERPROFILE%\net_autopilot (outside any git repo).
#   Phase 1 diagnose (read-only) -> Phase 2 apply SAFE fixes with rollback log -> Phase 3 verify + final report.
# Usage:  powershell -ExecutionPolicy Bypass -File tools\net_autopilot.ps1            (add -ReadOnly to skip phase 2)
# Run it in an ADMIN PowerShell so phase 2 can apply adapter/TCP/DNS changes. Without admin it still diagnoses and writes needs_admin.ps1.
param(
  [string]$Model = "opus",
  [int]$MaxTurns = 150,
  [int]$TimeoutMin = 40,
  [switch]$ReadOnly,
  [switch]$NoRouter
)
$ErrorActionPreference = "Continue"
# The Windows console cannot shape Arabic (letters come out broken), so this script prints ENGLISH/ASCII only to the console.
# Arabic goes only into UTF-8 .md files (open them in Notepad).
try { chcp 65001 | Out-Null; [Console]::OutputEncoding = [Text.Encoding]::UTF8; $OutputEncoding = [Text.Encoding]::UTF8 } catch {}
try {
  Add-Type -TypeDefinition @"
using System; using System.Runtime.InteropServices;
public static class ConQE2 {
  [DllImport("kernel32.dll")] static extern IntPtr GetStdHandle(int n);
  [DllImport("kernel32.dll")] static extern bool GetConsoleMode(IntPtr h, out uint m);
  [DllImport("kernel32.dll")] static extern bool SetConsoleMode(IntPtr h, uint m);
  public static void Off() { IntPtr h = GetStdHandle(-10); uint m; if (GetConsoleMode(h, out m)) { m = (m & ~0x0040u) | 0x0080u; SetConsoleMode(h, m); } }
}
"@
  [ConQE2]::Off()
} catch {}

$Work = Join-Path $env:USERPROFILE "net_autopilot"
$Logs = Join-Path $Work "logs"
$Snap = Join-Path $Work "before_state"
New-Item -ItemType Directory -Force $Work, $Logs, $Snap | Out-Null
Set-Location $Work

if (-not (Get-Command claude -ErrorAction SilentlyContinue)) { $env:Path += ";$env:USERPROFILE\.local\bin" }
$ClaudeExe = (Get-Command claude -ErrorAction SilentlyContinue).Source
if (-not $ClaudeExe) { Write-Host "claude CLI not found." -ForegroundColor Red; exit 1 }
$HasSettingSources = ((& $ClaudeExe --help 2>&1 | Out-String) -match 'setting-sources')

$IsAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
if (-not $IsAdmin) { Write-Host "NOT running as Administrator: phase 2 will only prepare needs_admin.ps1 for the changes that need it." -ForegroundColor Yellow }

# ---------- Snapshot of the CURRENT state, taken once, so every change can be rolled back ----------
if (-not (Test-Path (Join-Path $Snap "DONE"))) {
  Write-Host "Saving a snapshot of the current network settings (for rollback)..." -ForegroundColor Cyan
  try { ipconfig /all | Out-File (Join-Path $Snap "ipconfig_all.txt") -Encoding utf8 } catch {}
  try { netsh int tcp show global | Out-File (Join-Path $Snap "tcp_global.txt") -Encoding utf8 } catch {}
  try { netsh int ip show global | Out-File (Join-Path $Snap "ip_global.txt") -Encoding utf8 } catch {}
  try { netsh wlan show interfaces | Out-File (Join-Path $Snap "wlan_interfaces.txt") -Encoding utf8 } catch {}
  try { Get-DnsClientServerAddress | Format-List * | Out-File (Join-Path $Snap "dns_servers.txt") -Encoding utf8 } catch {}
  try { Get-NetAdapter | Format-List * | Out-File (Join-Path $Snap "net_adapters.txt") -Encoding utf8 } catch {}
  try { Get-NetAdapterAdvancedProperty | Format-Table -AutoSize | Out-String -Width 300 | Out-File (Join-Path $Snap "adapter_advanced.txt") -Encoding utf8 } catch {}
  try { Get-NetAdapterPowerManagement | Format-List * | Out-File (Join-Path $Snap "adapter_power.txt") -Encoding utf8 } catch {}
  try { Get-NetTCPSetting | Format-List * | Out-File (Join-Path $Snap "tcp_settings.txt") -Encoding utf8 } catch {}
  try { powercfg /getactivescheme | Out-File (Join-Path $Snap "powercfg.txt") -Encoding utf8 } catch {}
  New-Item -ItemType File -Force (Join-Path $Snap "DONE") | Out-Null
}

$Allowed = @(
  "Bash(powershell *)","Bash(pwsh *)","Bash(ping *)","Bash(tracert *)","Bash(pathping *)","Bash(nslookup *)",
  "Bash(netsh *)","Bash(ipconfig *)","Bash(netstat *)","Bash(tasklist *)","Bash(typeperf *)","Bash(powercfg *)",
  "Bash(curl *)","Bash(cat *)","Bash(echo *)","Bash(ls *)","Bash(grep *)","Bash(head *)","Bash(tail *)","Bash(cd *)","Bash(where *)","Bash(timeout *)",
  "WebFetch(domain:speed.cloudflare.com)","WebFetch(domain:learn.microsoft.com)"
)
function Quote([string]$s) { return '"' + ($s -replace '"', '\"') + '"' }

$Common = @'
You are running HEADLESS from a script. Nobody is watching and nobody will answer questions. ultrathink: reason carefully and verify before you conclude.
Machine: Windows 11 laptop in Egypt, PowerShell/cmd available (Bash tool runs Git Bash: wrap Windows commands as powershell -NoProfile -Command "..."). Work folder: __WORK__ (put all files there). Before-state snapshot: __WORK__\before_state (never modify it).
THE PROBLEM: uploading a 2 GB file to Google Drive from the browser runs at only ~80 KB/s (~0.64 Mbps): 7 hours. The upload is probably STILL RUNNING while you work: that is fine and useful (do not stop it), but it competes with your speed tests, so account for it.
Admin rights in this session: __ADMIN__.

HARD RULES (they override everything):
- NEVER do anything that drops or interrupts the connection: no disabling/restarting adapters, no netsh winsock/ip reset, no Wi-Fi disconnect/reconnect, no sleep/hibernate changes that kill the link. If a fix needs that, list it under HUMAN-ONLY with exact steps and stop short.
- ROUTER: you may log in to the router ONLY in the phases whose title says ROUTER. In ROUTER phase 1 you only READ settings. In ROUTER phase 2 you change ONLY the items that the human approved in router_approved.json, nothing else. Router access: __ROUTER__
  Router passwords/tokens: never print them, never write them to any file or log, never put them in command lines you echo. Never change the router admin password, Wi-Fi password/SSID/security mode (never weaken WPA2/WPA3), remote management/WAN access, port forwarding, UPnP, DMZ, firmware, or factory-reset. Never save a router config backup that contains passwords to disk unprotected.
- CONSOLE: the console shows Arabic broken. Everything you print to stdout must be plain ASCII English. Arabic text goes ONLY into .md files, never to stdout.
- NEVER kill, stop, pause or uninstall any process or service (OneDrive, Chrome, Drive, updaters...). Only REPORT them. The human decides.
- NEVER touch the Registry directly, the Firewall, Defender, hosts file, proxy settings, VPN, certificates, BIOS or drivers. Do not install any software or download executables.
- NEVER print or save Wi-Fi passwords, tokens, cookies, browser data or any personal file contents. Do not read the user's documents.
- Be honest: if the limit is the ISP plan or the router/Wi-Fi, SAY SO. Do not pretend you fixed something that you did not measure.
- Keep command output short; write details into files instead of dumping them.
'@

$P1 = @'
PHASE 1 of 3: DIAGNOSE. READ-ONLY. Change NOTHING on the system in this phase.
Do all of this and write the results to __WORK__\findings.md (numbers, not guesses):
1. Connection type: Wi-Fi vs Ethernet; for Wi-Fi: band (2.4 vs 5 GHz), channel, signal %, receive/transmit rate, radio type, and how many neighbouring networks share the channel (netsh wlan show interfaces / show networks mode=bssid).
2. Speed measurements with NO extra installs, using Cloudflare from PowerShell (Invoke-WebRequest to https://speed.cloudflare.com/__down?bytes=25000000 timed; upload by POSTing a ~10-25 MB buffer to https://speed.cloudflare.com/__up). Run download + upload 3 times each, report Mbps and the best. Also latency/jitter/packet loss: ping 1.1.1.1 and 8.8.8.8 (30 packets each) and the default gateway.
3. Compare: Cloudflare upload Mbps vs the observed ~0.64 Mbps Drive upload. If Cloudflare upload is also tiny, the limit is the ISP plan or the Wi-Fi link. If Cloudflare upload is much higher, the problem is Google-specific (DNS/route/browser/competition).
4. Who is using the network: top 10 processes by upload bytes/connections (Get-NetTCPConnection + Get-Process; typeperf network counters; Get-NetAdapterStatistics sampled twice 10 seconds apart). Specifically check OneDrive, Windows Update / Delivery Optimization, Google Drive, Dropbox, Steam, torrents, git/python/node, any sync or backup tool.
5. Adapter settings: power management (allowed to turn off the device?), Wi-Fi power saving, link speed/duplex, driver date/version (Get-NetAdapterAdvancedProperty, Get-NetAdapterPowerManagement, Get-NetAdapter | driver info).
6. TCP: netsh int tcp show global, Get-NetTCPSetting (autotuning, ECN, RSS, timestamps, congestion provider).
7. DNS: time 10 lookups of google.com / drive.google.com / www.googleapis.com against the current DNS, 1.1.1.1, 8.8.8.8, 9.9.9.9 (Resolve-DnsName -Server ... with Measure-Command). Report the fastest.
8. MTU: find the largest unfragmented payload with ping -f -l toward 8.8.8.8; compare with the adapter MTU (netsh int ipv4 show subinterfaces).
9. Route: tracert -d to 8.8.8.8 and pathping -q 10 -p 250 to 1.1.1.1; say where latency or loss starts (own router / ISP / beyond).
Then write __WORK__\plan.md: a ranked list of probable causes with evidence, and a numbered fix list. Tag every fix with ONE of:
 [SAFE-AUTO]  reversible, no disconnect, allowed in phase 2 (only these kinds are allowed: change DNS servers of the ACTIVE adapter to the fastest measured; turn OFF "allow the computer to turn off this device" on the active adapter; set Wi-Fi power saving to max performance on the active adapter via advanced property; netsh int tcp set global autotuninglevel=normal / ecncapability / rss=enabled; set active power plan's wireless adapter setting to maximum performance; set the MTU only if clearly wrong via netsh without reconnecting).
 [NEEDS-ADMIN] same kinds as above but they need an elevated shell and this session is not admin.
 [HUMAN-ONLY] anything else (pause OneDrive, move closer to the router, switch Wi-Fi band/channel, use Ethernet, router settings or restart, call the ISP, use mobile hotspot, upload at another time...).
For each fix give: exact command, exact rollback command, expected gain in plain words.
End by creating the file __WORK__\DONE_PHASE_1 (empty) and print ONE ENGLISH line (ASCII only) with the single most probable cause. Put the same cause in Egyptian Arabic inside findings.md (file only).
'@

$P2 = @'
PHASE 2 of 3: APPLY SAFE FIXES. Read __WORK__\findings.md and __WORK__\plan.md first.
Apply ONLY items tagged [SAFE-AUTO] (and [NEEDS-ADMIN] only if Admin is "yes" in this session). One at a time. Before each: read the current value. After each: confirm the connection is still up (ping 1.1.1.1 works) and the value really changed. If anything looks wrong, run its rollback immediately and record that.
Log every change in __WORK__\changes.md: what, old value, new value, exact rollback command, result. Also write __WORK__\rollback_all.ps1 containing every rollback command in reverse order.
If Admin is "no": do not try to elevate. Write the commands for the admin-only items into __WORK__\needs_admin.ps1 (with a header comment explaining it must be run in an Administrator PowerShell) and move on.
Do NOT touch HUMAN-ONLY items. Do not apply any change that is not in plan.md. Do not change anything that could interrupt the running upload.
End by creating __WORK__\DONE_PHASE_2 (empty) and print ONE ENGLISH line (ASCII only) saying what was changed (or that nothing needed changing).
'@

$R1 = @'
ROUTER PHASE 1 of 2: INSPECT THE ROUTER, READ-ONLY. Change NOTHING on the router.
Read __WORK__\findings.md first. Then log in to the router web admin (details in the ROUTER rule above; the password is in environment variable NET_ROUTER_PASS; username in NET_ROUTER_USER; address in NET_ROUTER_IP). Use curl or PowerShell Invoke-WebRequest with a session cookie. Many home routers use a JavaScript login: inspect the login page and the form/API calls it makes and replicate them. If you truly cannot log in or read settings after a serious attempt (for example the login needs a browser-side encryption you cannot reproduce), write that clearly into router_notes.md with the router model and what blocked you, write router_proposals.json as an empty array [], and still create the DONE marker. Do not guess.
Look for what can throttle or hurt UPLOAD for this laptop (find its IP/MAC from ipconfig /all): QoS / bandwidth control / speed limit rules per device, parental control or access schedules, Wi-Fi band and channel and channel width (2.4 vs 5 GHz, overlapping channels, 40 MHz vs 20 MHz), band steering, Wi-Fi mode (n/ac/ax), WMM, transmit power, MTU / WAN connection type, router DNS, IPv6 mismatch, DoS/SPI features that slow throughput, firmware/model notes, WAN link speed/sync rate (for ADSL/VDSL: upload sync rate: this is the true ceiling of the plan).
Write __WORK__\router_notes.md (English, with the router model, WAN sync/upload rate if shown, and what you found).
Write __WORK__\router_proposals.json: a JSON array (UTF-8, ASCII text only) of proposed changes, max 8, each object exactly: {"id":"R1","title":"short English title","current":"current value","proposed":"new value","why":"one English sentence, with evidence","interrupts_connection":true or false (true if Wi-Fi may drop for a few seconds, which would pause the Drive upload),"how":"exact UI path or request that will be used","rollback":"exact steps to restore the old value"}. Only propose things that your measurements or the router state justify. Never propose anything in the forbidden list. If the router is fine, return [].
End by creating __WORK__\DONE_ROUTER_1 (empty) and print ONE ENGLISH ASCII line.
'@

$R2 = @'
ROUTER PHASE 2 of 2: APPLY THE APPROVED ROUTER CHANGES.
Read __WORK__\router_proposals.json and __WORK__\router_approved.json (a JSON array of approved ids). Apply ONLY approved ids, one at a time, exactly as described in "how". Before each, read and save the current value. After each, re-read the setting to confirm, and check the connection (ping 1.1.1.1). If the connection drops, wait up to 60 seconds for it to return; if something looks wrong, run the rollback immediately.
Log everything in __WORK__\router_changes.md: id, old value, new value, how to roll back, result. Do not include any password or token anywhere. If an approved item cannot be applied through scripting, do NOT improvise: write the exact manual steps for the human in router_changes.md under MANUAL.
End by creating __WORK__\DONE_ROUTER_2 (empty) and print ONE ENGLISH ASCII line.
'@

$P3 = @'
PHASE 3 of 3: VERIFY AND REPORT. Read findings.md, plan.md, changes.md first, and router_notes.md, router_changes.md, router_proposals.json if they exist (include router findings/changes in the report; if router access was not possible, say what the human must check by hand in the router UI).
Re-run the same speed measurements as phase 1 (download + upload 3 times each via Cloudflare, ping/jitter/loss, DNS timing for the chosen DNS) and compare BEFORE vs AFTER in numbers. Do not claim improvement unless the numbers show it (the running upload adds noise: say so).
Write __WORK__\FINAL_REPORT.md with: (1) the real bottleneck in one paragraph, with evidence; (2) before/after table; (3) what was changed and how to roll it back (rollback_all.ps1); (4) a numbered HUMAN-ONLY checklist ordered by expected gain, each with exact steps (for example: pause OneDrive, which process was uploading, move to 5 GHz or Ethernet, what to tell the ISP including the measured numbers, mobile hotspot test, best hours to upload); (5) a realistic estimate of how long a 2 GB upload would take at the measured upload speed.
Then add at the top of FINAL_REPORT.md a 5-line summary in simple Egyptian Arabic for a non-expert. Finish by creating __WORK__\DONE_PHASE_3 (empty).
'@

# ---------- Router credentials: typed by YOU, kept only in this process's environment (never written to disk) ----------
$RouterInfo = "NOT PROVIDED: do not attempt any router access."
if (-not $NoRouter) {
  $gw = $null
  try { $gw = (Get-NetRoute -DestinationPrefix "0.0.0.0/0" | Sort-Object RouteMetric | Select-Object -First 1).NextHop } catch {}
  Write-Host ""
  Write-Host "Router access (optional). Press Enter at the username prompt to skip the router." -ForegroundColor Cyan
  $rip = Read-Host "Router address [$gw]"
  if (-not $rip) { $rip = $gw }
  $ruser = Read-Host "Router admin username (Enter = skip router)"
  if ($ruser -and $rip) {
    $sec = Read-Host "Router admin password" -AsSecureString
    $bstr = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($sec)
    $env:NET_ROUTER_PASS = [Runtime.InteropServices.Marshal]::PtrToStringAuto($bstr)
    [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($bstr)
    $env:NET_ROUTER_USER = $ruser
    $env:NET_ROUTER_IP = $rip
    $RouterInfo = "web admin at http://$rip (try https too). Username is in env NET_ROUTER_USER, password in env NET_ROUTER_PASS, address in env NET_ROUTER_IP. Read them from the environment, never echo them."
  }
}

function Approve-RouterChanges {
  $pf = Join-Path $Work "router_proposals.json"
  $af = Join-Path $Work "router_approved.json"
  $items = @()
  try { $items = @(Get-Content $pf -Raw -Encoding UTF8 | ConvertFrom-Json) } catch {}
  if ($items.Count -eq 0) { Set-Content $af "[]"; Write-Host "No router changes proposed." -ForegroundColor Yellow; return $false }
  $ok = @()
  Write-Host ""
  Write-Host "=== Router changes proposed: you decide each one ===" -ForegroundColor Cyan
  foreach ($it in $items) {
    Write-Host ""
    Write-Host "[$($it.id)] $($it.title)" -ForegroundColor White
    Write-Host "  now:      $($it.current)"
    Write-Host "  proposed: $($it.proposed)"
    Write-Host "  why:      $($it.why)"
    Write-Host "  how:      $($it.how)"
    Write-Host "  rollback: $($it.rollback)"
    if ($it.interrupts_connection) { Write-Host "  WARNING: may drop the connection for a few seconds and pause your Drive upload." -ForegroundColor Yellow }
    $a = Read-Host "  Apply $($it.id)? [y/N]"
    if ($a -match '^(y|yes)$') { $ok += $it.id }
  }
  Set-Content $af (ConvertTo-Json -InputObject @($ok)) -Encoding UTF8
  Write-Host "Approved: $($ok -join ', ')" -ForegroundColor Green
  return ($ok.Count -gt 0)
}

function Run-Phase([string]$n, [string]$text) {
  $marker = Join-Path $Work "DONE_$n"
  if (Test-Path $marker) { Write-Host "Phase $n already done, skipping." -ForegroundColor DarkGray; return }
  for ($try = 1; $try -le 2; $try++) {
    $stamp = Get-Date -Format "yyyyMMdd-HHmmss"
    $log = Join-Path $Logs "phase$n-try$try-$stamp.log"
    $promptFile = Join-Path $Logs "prompt-current.txt"
    $admin = if ($IsAdmin) { "yes" } else { "no" }
    $full = (($Common + "`n`n" + $text).Replace("__ROUTER__", $RouterInfo).Replace("__WORK__", $Work).Replace("__ADMIN__", $admin))
    if ($try -eq 2) { $full += "`n`nNOTE: a previous attempt of this phase did not finish. Look at what files already exist in __WORK__ and continue from there instead of starting over.".Replace("__WORK__", $Work) }
    [IO.File]::WriteAllText($promptFile, $full)
    Write-Host "[$stamp] Phase $n (try $try) - model $Model" -ForegroundColor Cyan
    $argList = @("-p", "--model", $Model, "--max-turns", "$MaxTurns", "--permission-mode", "acceptEdits", "--allowedTools") + $Allowed
    if ($HasSettingSources) { $argList += @("--setting-sources", "project,local") }
    $argStr = ($argList | ForEach-Object { Quote $_ }) -join ' '
    $p = Start-Process -FilePath $ClaudeExe -ArgumentList $argStr -RedirectStandardInput $promptFile `
         -RedirectStandardOutput $log -RedirectStandardError "$log.err" -NoNewWindow -PassThru -WorkingDirectory $Work
    if (-not $p.WaitForExit($TimeoutMin * 60 * 1000)) {
      Write-Host "  Phase exceeded $TimeoutMin min -> killing it" -ForegroundColor Red
      & taskkill /PID $p.Id /T /F 2>$null | Out-Null
    }
    $text2 = ""
    if (Test-Path $log) { $text2 = (Get-Content $log -Raw -Encoding UTF8 -ErrorAction SilentlyContinue) }
    $last = (($text2 -split "`n") | Where-Object { $_.Trim() } | Select-Object -Last 1)
    if ($last) { Write-Host "  says: $last" }
    if (Test-Path $marker) { Write-Host "  Phase $n done." -ForegroundColor Green; return }
    if ($text2 -match '(?i)usage limit reached|you.ve hit your|limit will reset|5-hour limit') {
      Write-Host "  Claude usage limit reached. Re-run this script later; finished phases are skipped." -ForegroundColor Yellow
      exit 2
    }
  }
  Write-Host "  Phase $n did not finish after 2 tries. Check $Logs. Stopping." -ForegroundColor Red
  exit 3
}

Run-Phase "PHASE_1" $P1
if ($ReadOnly) { Write-Host "ReadOnly: skipping phase 2." -ForegroundColor Yellow; Set-Content (Join-Path $Work "DONE_PHASE_2") "skipped" }
else { Run-Phase "PHASE_2" $P2 }

if ($env:NET_ROUTER_PASS) {
  Run-Phase "ROUTER_1" $R1
  if (-not (Test-Path (Join-Path $Work "DONE_ROUTER_2"))) {
    if ($ReadOnly) { Set-Content (Join-Path $Work "DONE_ROUTER_2") "skipped (ReadOnly)" }
    elseif (Approve-RouterChanges) { Run-Phase "ROUTER_2" $R2 }
    else { Set-Content (Join-Path $Work "DONE_ROUTER_2") "nothing approved" }
  }
}

Run-Phase "PHASE_3" $P3
Remove-Item Env:NET_ROUTER_PASS, Env:NET_ROUTER_USER, Env:NET_ROUTER_IP -ErrorAction SilentlyContinue

Write-Host ""
Write-Host "Done. Report: $Work\FINAL_REPORT.md" -ForegroundColor Green
Start-Process notepad.exe (Join-Path $Work "FINAL_REPORT.md")
