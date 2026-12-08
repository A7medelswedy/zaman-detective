# Runs the autopilot through AgentRouter (fallback when the Claude limit is used up).
# The key is typed at the prompt, kept only in this PowerShell session, never written to disk.
param(
    [string]$UntilTask = "V19.5",
    [int]$TimeoutMin = 45
)
$ErrorActionPreference = "Stop"
Set-Location (Split-Path -Parent $PSScriptRoot)

$sec = Read-Host "AgentRouter key (hidden)" -AsSecureString
$bstr = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($sec)
$env:ANTHROPIC_AUTH_TOKEN = [Runtime.InteropServices.Marshal]::PtrToStringBSTR($bstr)
[Runtime.InteropServices.Marshal]::ZeroFreeBSTR($bstr)
$env:ANTHROPIC_BASE_URL = "https://agentrouter.org/"

# Keep Gemini keys away from the third-party gateway: park backend\.env while the run lasts.
$envFile = "backend\.env"
$parked = Join-Path $env:TEMP "zaman_backend_env.parked"
$moved = $false
if (Test-Path $envFile) { Move-Item $envFile $parked -Force; $moved = $true }

try {
    powershell -ExecutionPolicy Bypass -File tools\autopilot_v2.ps1 -UntilTask $UntilTask -TimeoutMin $TimeoutMin
}
finally {
    if ($moved -and (Test-Path $parked)) { Move-Item $parked $envFile -Force }
    Remove-Item Env:ANTHROPIC_AUTH_TOKEN -ErrorAction SilentlyContinue
    Remove-Item Env:ANTHROPIC_BASE_URL -ErrorAction SilentlyContinue
}
