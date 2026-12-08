# Downloads Instinct's snapshot from Google Drive (files are shared "anyone with the link") and unzips it into one folder.
# The list of files comes from docs\collab\drive_manifest.json (Claude refreshes it when Instinct uploads a new snapshot).
# Usage: powershell -ExecutionPolicy Bypass -File tools\fetch_instinct.ps1 [-IncludeOptional] [-Dest C:\Projects\zaman-v2-instinct] [-Fresh]
param(
  [string]$Dest = "C:\Projects\zaman-v2-instinct",
  [switch]$IncludeOptional,
  [switch]$Fresh
)
$ErrorActionPreference = "Stop"
$ProgressPreference = "SilentlyContinue"
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
$Repo = Split-Path -Parent $PSScriptRoot
$manPath = Join-Path $Repo "docs\collab\drive_manifest.json"
if (-not (Test-Path $manPath)) { Write-Host "Manifest not found: $manPath" -ForegroundColor Red; exit 2 }
$man = Get-Content $manPath -Raw -Encoding UTF8 | ConvertFrom-Json
$zips = Join-Path $Dest "_zips"
if ($Fresh -and (Test-Path $Dest)) { Remove-Item $Dest -Recurse -Force }
New-Item -ItemType Directory -Force $zips | Out-Null
$files = @($man.files | Where-Object { $IncludeOptional -or -not $_.optional })
Write-Host "Snapshot: $($man.snapshot)"
Write-Host "Downloading $($files.Count) files into $Dest ..." -ForegroundColor Cyan
foreach ($f in $files) {
  $out = Join-Path $zips $f.title
  if ((Test-Path $out) -and ((Get-Item $out).Length -eq [int64]$f.size)) { Write-Host "  have  $($f.title)"; continue }
  $ok = $false
  foreach ($url in @("https://drive.usercontent.google.com/download?id=$($f.id)&export=download&confirm=t", "https://drive.google.com/uc?export=download&id=$($f.id)")) {
    try {
      Invoke-WebRequest -UseBasicParsing -Uri $url -OutFile $out -TimeoutSec 600
      if ((Get-Item $out).Length -eq [int64]$f.size) { $ok = $true; break }
      Write-Host "  size mismatch for $($f.title) ($((Get-Item $out).Length) vs $($f.size)), trying next url" -ForegroundColor Yellow
    } catch { Write-Host "  failed: $($_.Exception.Message)" -ForegroundColor Yellow }
  }
  if (-not $ok) { Write-Host "Could not download $($f.title). The file may have been replaced; ask Claude to refresh drive_manifest.json." -ForegroundColor Red; exit 3 }
  Write-Host "  ok    $($f.title)"
}
Write-Host "Unzipping (code first, then assets) ..." -ForegroundColor Cyan
foreach ($f in $files) {
  Expand-Archive -Path (Join-Path $zips $f.title) -DestinationPath $Dest -Force
}
Remove-Item $zips -Recurse -Force -ErrorAction SilentlyContinue
$n = (Get-ChildItem $Dest -Recurse -File -ErrorAction SilentlyContinue | Measure-Object).Count
Write-Host "Done: $n files in $Dest" -ForegroundColor Green
if (-not (Test-Path (Join-Path $Dest "game"))) { Write-Host "Warning: no game\ folder found in $Dest" -ForegroundColor Yellow }
