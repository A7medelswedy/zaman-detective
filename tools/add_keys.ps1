# Adds your API keys to backend\.env WITHOUT printing them (input is hidden). Existing lines are kept.
# Run: powershell -ExecutionPolicy Bypass -File tools\add_keys.ps1
$Root = Split-Path -Parent $PSScriptRoot
$envFile = Join-Path $Root "backend\.env"
if (-not (Test-Path $envFile)) { New-Item $envFile -ItemType File | Out-Null }

function Read-Secret([string]$prompt) {
  $s = Read-Host $prompt -AsSecureString
  $b = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($s)
  try { return [Runtime.InteropServices.Marshal]::PtrToStringBSTR($b).Trim() } finally { [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($b) }
}
function Set-EnvLine([string]$name, [string]$value) {
  $lines = @(Get-Content $envFile -Encoding UTF8 -ErrorAction SilentlyContinue | Where-Object { $_ -notmatch ("^\s*" + [regex]::Escape($name) + "\s*=") })
  $lines += "$name=$value"
  [IO.File]::WriteAllLines($envFile, $lines, (New-Object Text.UTF8Encoding($false)))
}
function Has-EnvLine([string]$name) { return [bool](Select-String -Path $envFile -Pattern ("^\s*" + [regex]::Escape($name) + "\s*=") -Quiet) }

Write-Host "Paste each Gemini key (AI Studio), Enter after each. Empty line = done." -ForegroundColor Cyan
$gem = @()
while ($true) { $k = Read-Secret ("Gemini key #" + ($gem.Count + 1)); if (-not $k) { break }; $gem += $k }
if ($gem.Count -gt 0) {
  Set-EnvLine "GEMINI_API_KEYS" ($gem -join ",")
  if (-not (Has-EnvLine "GEMINI_API_KEY")) { Set-EnvLine "GEMINI_API_KEY" $gem[0] }
}
if (-not (Has-EnvLine "GEMINI_MODELS")) { Set-EnvLine "GEMINI_MODELS" "gemini-3.1-flash-lite,gemini-3.5-flash-lite,gemini-3-flash-preview" }
$o = Read-Secret "OpenAI key (Enter to skip)"; if ($o) { Set-EnvLine "OPENAI_API_KEY" $o }
$g = Read-Secret "Groq key (Enter to skip)"; if ($g) { Set-EnvLine "GROQ_API_KEY" $g }
$r = Read-Secret "OpenRouter key (Enter to skip)"; if ($r) { Set-EnvLine "OPENROUTER_API_KEY" $r }
Write-Host ("Saved: " + $gem.Count + " Gemini key(s)" + $(if ($o) { ", OpenAI" }) + $(if ($g) { ", Groq" }) + $(if ($r) { ", OpenRouter" }) + ". Nothing was printed.") -ForegroundColor Green
$chk = Join-Path $Root "tools\qai_check.py"
if (Test-Path $chk) { & "C:\venvs\zaman\Scripts\python.exe" $chk }
