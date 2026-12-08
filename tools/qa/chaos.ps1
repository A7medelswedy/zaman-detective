# V17.4 fault-injection table. For each row: start the real backend (tools/qa/run_backend.py) with the fault
# in its environment, start a fault proxy when the row needs one, then run the game's chaos scene
# (game/qa/chaos_run.tscn) which plays a scripted scene and writes docs/resilience/<row>.json.
# Finally tools/qa/chaos_table.py writes the table in docs/RESILIENCE.md.
#
#   powershell -File tools\qa\chaos.ps1                 # every row, 60 s window after each fault (~25 min)
#   powershell -File tools\qa\chaos.ps1 -Window 20 -Rows baseline,backend_down
param(
    [int]$Window = 60,
    [string[]]$Rows = @()
)
$ErrorActionPreference = "Stop"
$root = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
$py = "C:\venvs\zaman\Scripts\python.exe"
if (-not (Test-Path $py)) { $py = "python" }
$godot = (Get-Command godot -ErrorAction SilentlyContinue).Source
if (-not $godot) { $godot = "C:\Users\amras\bin\Godot_v4.7.2-stable_win64.exe" }
$outDir = Join-Path $root "docs\resilience"
New-Item -ItemType Directory -Force $outDir | Out-Null

$BACK = 8020; $SLOW = 8021; $FAKE = 8031; $DEAD = 8029
$deadLocal = "http://127.0.0.1:8099/v1"
# backend env per row ($null = do not start a backend); every row pins the local layer to a dead port and
# switches llama-server autostart off, so a model left running by another session cannot change the result.
$base = @{ LOCAL_LLM_URL = $deadLocal; LOCAL_AUTOSTART = "0" }
$table = [ordered]@{
    baseline         = @{ env = @{}; client = "http://127.0.0.1:$BACK" }
    no_internet      = @{ env = @{ HTTPS_PROXY = "http://127.0.0.1:9"; HTTP_PROXY = "http://127.0.0.1:9"; NO_PROXY = "127.0.0.1,localhost" }; client = "http://127.0.0.1:$BACK" }
    no_keys          = @{ env = @{ GEMINI_API_KEY = ""; GEMINI_API_KEYS = ""; OPENAI_API_KEY = ""; OPENAI_COMPAT_PROVIDERS = ""; LOCAL_LLM_URL = "" }; client = "http://127.0.0.1:$BACK" }
    wrong_keys_401   = @{ env = @{ GEMINI_BASE_URL = "http://127.0.0.1:$FAKE"; OPENAI_COMPAT_PROVIDERS = "" }; fake = 401; client = "http://127.0.0.1:$BACK" }
    gemini_429_all   = @{ env = @{ GEMINI_BASE_URL = "http://127.0.0.1:$FAKE"; OPENAI_COMPAT_PROVIDERS = "" }; fake = 429; client = "http://127.0.0.1:$BACK" }
    backend_down     = @{ env = $null; client = "http://127.0.0.1:$DEAD" }
    local_down       = @{ env = @{ PRIMARY_PROVIDER = "local" }; client = "http://127.0.0.1:$BACK" }
    slow_6s          = @{ env = @{}; slow = 6; client = "http://127.0.0.1:$SLOW" }
    slow_15s         = @{ env = @{}; slow = 15; client = "http://127.0.0.1:$SLOW" }
    tts_down         = @{ env = @{ TTS_DISABLED = "1" }; client = "http://127.0.0.1:$BACK" }
    missing_audio    = @{ env = @{}; client = "http://127.0.0.1:$BACK" }
    missing_image    = @{ env = @{}; client = "http://127.0.0.1:$BACK" }
    corrupt_save     = @{ env = @{}; client = "http://127.0.0.1:$BACK" }
    settings_deleted = @{ env = @{}; client = "http://127.0.0.1:$BACK" }
    first_launch     = @{ env = @{}; client = "http://127.0.0.1:$BACK" }
    web_no_backend   = @{ env = $null; client = "none" }
}
if ($Rows.Count -gt 0) {
    $Rows = $Rows | ForEach-Object { $_ -split "," } | Where-Object { $_ }
    foreach ($k in @($table.Keys)) { if ($k -notin $Rows) { $table.Remove($k) } }
}

function Start-Py([string[]]$argv, [hashtable]$envs) {
    $saved = @{}
    foreach ($k in $envs.Keys) { $saved[$k] = [Environment]::GetEnvironmentVariable($k); [Environment]::SetEnvironmentVariable($k, $envs[$k]) }
    try { return Start-Process -FilePath $py -ArgumentList $argv -WorkingDirectory $root -PassThru -WindowStyle Hidden }
    finally { foreach ($k in $saved.Keys) { [Environment]::SetEnvironmentVariable($k, $saved[$k]) } }
}

function Wait-Health([string]$url, [int]$secs) {
    $t = [Diagnostics.Stopwatch]::StartNew()
    while ($t.Elapsed.TotalSeconds -lt $secs) {
        try { $r = Invoke-RestMethod "$url/health" -TimeoutSec 3; if ($r.status -eq "ok") { return $true } } catch { }
        Start-Sleep -Milliseconds 500
    }
    return $false
}

foreach ($row in $table.Keys) {
    $cfg = $table[$row]
    $procs = @()
    Write-Host "== $row"
    try {
        if ($null -ne $cfg.env) {
            $envs = $base.Clone(); foreach ($k in $cfg.env.Keys) { $envs[$k] = $cfg.env[$k] }
            # an empty value must still shadow backend/.env (python-dotenv never overrides a set variable)
            foreach ($k in @($envs.Keys)) { if ($envs[$k] -eq "") { $envs[$k] = " " } }
            $procs += Start-Py @("tools/qa/run_backend.py", "$BACK") $envs
            if (-not (Wait-Health "http://127.0.0.1:$BACK" 120)) { Write-Host "  backend did not come up" }
        }
        if ($cfg.fake) { $procs += Start-Py @("tools/qa/chaos_proxy.py", "status", "$FAKE", "$($cfg.fake)") @{} }
        if ($cfg.slow) { $procs += Start-Py @("tools/qa/chaos_proxy.py", "delay", "$SLOW", "http://127.0.0.1:$BACK", "$($cfg.slow)", "/npc/talk") @{} }
        Start-Sleep -Seconds 1
        $out = (Join-Path $outDir "$row.json") -replace "\\", "/"
        $g = Start-Process -FilePath $godot -PassThru -WindowStyle Hidden -WorkingDirectory $root `
            -ArgumentList @("--headless", "--path", "game", "res://qa/chaos_run.tscn", "--", "--row=$row", "--out=$out", "--backend=$($cfg.client)", "--window=$Window") `
            -RedirectStandardOutput (Join-Path $outDir "$row.log") -RedirectStandardError (Join-Path $outDir "$row.err.log")
        if (-not $g.WaitForExit(($Window + 150) * 1000)) { Write-Host "  godot timed out"; $g.Kill() }
        Select-String -Path (Join-Path $outDir "$row.log") -Pattern "^CHAOS" | ForEach-Object { Write-Host "  $($_.Line)" }
    }
    finally {
        foreach ($p in $procs) { try { Stop-Process -Id $p.Id -Force -ErrorAction SilentlyContinue } catch { } }
        Start-Sleep -Seconds 1
    }
}
& $py (Join-Path $root "tools/qa/chaos_table.py")
