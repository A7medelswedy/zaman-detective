# Downloads a prebuilt Windows llama-server (CPU build) into training\llama.cpp\bin and prints the serve command.
$ErrorActionPreference = "Continue"
$Root = Split-Path -Parent $PSScriptRoot
$Llama = Join-Path $Root "training\llama.cpp"
$Model = Get-ChildItem (Join-Path $Root "models") -Filter *.gguf | Select-Object -First 1
New-Item -ItemType Directory -Force $Llama | Out-Null
$srv = Get-ChildItem $Llama -Recurse -Filter llama-server.exe -ErrorAction SilentlyContinue | Select-Object -First 1
if (-not $srv) {
    $rels = Invoke-RestMethod "https://api.github.com/repos/ggml-org/llama.cpp/releases?per_page=30"
    $asset = $null
    foreach ($r in $rels) {
        $asset = $r.assets | Where-Object { $_.name -match "win" -and $_.name -match "cpu" -and $_.name -match "x64" -and $_.name -match "\.zip$" } | Select-Object -First 1
        if (-not $asset) { $asset = $r.assets | Where-Object { $_.name -match "win" -and $_.name -match "x64" -and $_.name -match "\.zip$" -and $_.name -notmatch "cudart|cuda|hip|sycl|opencl" } | Select-Object -First 1 }
        if ($asset) { Write-Host "Using release $($r.tag_name): $($asset.name)"; break }
    }
    if (-not $asset) { Write-Host "No Windows zip found in the last 30 releases." -ForegroundColor Red; exit 2 }
    Invoke-WebRequest $asset.browser_download_url -OutFile "$Llama\bin.zip"
    Expand-Archive "$Llama\bin.zip" "$Llama\bin" -Force
    $srv = Get-ChildItem $Llama -Recurse -Filter llama-server.exe | Select-Object -First 1
}
if ($srv) {
    Write-Host "Serve with:" -ForegroundColor Green
    Write-Host "  $($srv.FullName) -m `"$($Model.FullName)`" -c 2048 --port 8081"
} else { Write-Host "llama-server.exe not found after extraction." -ForegroundColor Red }
