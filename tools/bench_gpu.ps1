# Extra measurement: speed of the local models on the NVIDIA GPU (CUDA build of llama.cpp) vs CPU.
# Downloads the CUDA build once into training\llama.cpp\bin-cuda, then runs llama-bench and writes docs\BENCH_GPU.md.
# Run AFTER the eval is finished and llama-server is closed.
# Usage: powershell -ExecutionPolicy Bypass -File tools\bench_gpu.ps1
$ErrorActionPreference = "Continue"
$ProgressPreference = "SilentlyContinue"
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
$Root = Split-Path -Parent $PSScriptRoot
$Llama = Join-Path $Root "training\llama.cpp"
$Cuda = Join-Path $Llama "bin-cuda"
$Report = Join-Path $Root "docs\BENCH_GPU.md"

$bench = Get-ChildItem $Cuda -Recurse -Filter llama-bench.exe -ErrorAction SilentlyContinue | Select-Object -First 1
if (-not $bench) {
  Write-Host "Downloading the CUDA build of llama.cpp (needs internet, about 0.5-1 GB) ..." -ForegroundColor Cyan
  $rels = $null
  for ($i = 1; $i -le 5 -and -not $rels; $i++) {
    try { $rels = Invoke-RestMethod "https://api.github.com/repos/ggml-org/llama.cpp/releases?per_page=30" -TimeoutSec 60 }
    catch { Write-Host "  Network error (try $i of 5): $($_.Exception.Message)" -ForegroundColor Yellow; Start-Sleep -Seconds 5 }
  }
  if (-not $rels) { Write-Host "Could not reach api.github.com (the network cut the connection). Try again on a better connection or a phone hotspot." -ForegroundColor Red; exit 4 }
  $main = $null; $rel = $null
  foreach ($r in $rels) {
    $m = $r.assets | Where-Object { $_.name -match 'bin-win-cuda' -and $_.name -match 'x64' -and $_.name -notmatch '^cudart' -and $_.name -match '\.zip$' } | Select-Object -First 1
    if ($m) { $main = $m; $rel = $r; break }
  }
  if (-not $main) { Write-Host "No release with a Windows CUDA build among the last 30 releases." -ForegroundColor Red; exit 2 }
  Write-Host "Using release $($rel.tag_name)"
  $ver = [regex]::Match($main.name, 'cuda-[0-9.]+').Value
  $rt = $rel.assets | Where-Object { $_.name -match '^cudart' -and $_.name -match [regex]::Escape($ver) -and $_.name -match 'x64' } | Select-Object -First 1
  New-Item -ItemType Directory -Force $Cuda | Out-Null
  foreach ($a in @($main, $rt) | Where-Object { $_ }) {
    $zip = Join-Path $Llama $a.name
    Write-Host "  $($a.name) ($([math]::Round($a.size/1MB)) MB)"
    Invoke-WebRequest -UseBasicParsing $a.browser_download_url -OutFile $zip
    Expand-Archive $zip $Cuda -Force
    Remove-Item $zip -Force
  }
  $bench = Get-ChildItem $Cuda -Recurse -Filter llama-bench.exe | Select-Object -First 1
  if (-not $bench) { Write-Host "llama-bench.exe not found after download." -ForegroundColor Red; exit 3 }
}

$models = @(
  @{ name = "0.5B (Qwen2.5-0.5B + our LoRA, Q8_0)"; path = Join-Path $Root "models\zaman-npc-q8_0.gguf" },
  @{ name = "1.5B (Qwen2.5-1.5B + our LoRA, Q8_0)"; path = Join-Path $Root "models\zaman-npc-1p5b-q8_0.gguf" }
)
$gpu = (& nvidia-smi --query-gpu=name,memory.total --format=csv,noheader 2>$null) -join "; "
$lines = @("# Local model speed: GPU vs CPU (extra measurement)", "",
  "Measured $(Get-Date -Format 'yyyy-MM-dd HH:mm') with llama.cpp llama-bench ($($bench.Directory.Name)). GPU: $gpu.",
  "pp256 = reading a 256-token prompt, tg64 = writing 64 tokens; t/s = tokens per second (higher is faster).",
  "The default claim stays the CPU number (runs on any laptop); the GPU number is extra and needs an NVIDIA card with the CUDA build.", "")
foreach ($m in $models) {
  if (-not (Test-Path $m.path)) { $lines += "- $($m.name): model file missing, skipped"; continue }
  foreach ($ngl in @(99, 0)) {
    $label = if ($ngl -eq 99) { "GPU (all layers on the card)" } else { "CPU only" }
    Write-Host "Benchmark: $($m.name) on $label ..." -ForegroundColor Cyan
    $out = & $bench.FullName -m $m.path -ngl $ngl -p 256 -n 64 -r 3 -o md 2>&1 | Out-String
    $lines += "## $($m.name), $label", "", ($out.Trim()), ""
  }
}
[IO.File]::WriteAllLines($Report, $lines)
Write-Host "Done: $Report" -ForegroundColor Green
