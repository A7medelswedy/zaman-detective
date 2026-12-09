# Cut the 5-minute video from video/shotlist.yaml (ffmpeg). Cards first, then the cut:
#   powershell -ExecutionPolicy Bypass -File tools/video/edit.ps1
# Needs Python with pyyaml, playwright (Chrome installed) and imageio-ffmpeg (or ffmpeg on PATH / $env:FFMPEG).
$root = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
$env:PYTHONUTF8 = "1"
Push-Location $root
try {
    python tools/video/make_cards.py
    if ($LASTEXITCODE -ne 0) { throw "make_cards failed" }
    python tools/video/edit.py @args
    if ($LASTEXITCODE -ne 0) { throw "edit failed" }
} finally { Pop-Location }
