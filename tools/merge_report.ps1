# Compares Instinct's snapshot with our repo and writes docs\collab\MERGE_REPORT.md. Changes NOTHING.
# Usage: powershell -ExecutionPolicy Bypass -File tools\merge_report.ps1
$ErrorActionPreference = "Stop"
$A = "C:\Projects\zaman-v2"            # ours
$B = "C:\Projects\zaman-v2-instinct"   # Instinct's snapshot
$skip = '\\(\.git|\.godot|node_modules|__pycache__|\.pytest_cache|\.agent|\.claude|logs)(\\|$)|^\\(models|training\\outputs|training\\llama\.cpp|training\\\.venv)(\\|$)'
function Get-Rel($root) {
  $len = $root.Length
  Get-ChildItem $root -Recurse -File -Force -ErrorAction SilentlyContinue | ForEach-Object {
    $rel = $_.FullName.Substring($len)
    if ($rel -notmatch $skip) { [pscustomobject]@{ Rel = $rel; Size = $_.Length; Full = $_.FullName } }
  }
}
Write-Host "Scanning both folders (a few minutes) ..." -ForegroundColor Cyan
$fa = @{}; Get-Rel $A | ForEach-Object { $fa[$_.Rel] = $_ }
$fb = @{}; Get-Rel $B | ForEach-Object { $fb[$_.Rel] = $_ }
$onlyB = @(); $onlyA = @(); $diff = @(); $same = 0
foreach ($k in $fb.Keys) {
  if (-not $fa.ContainsKey($k)) { $onlyB += $k; continue }
  if ($fa[$k].Size -ne $fb[$k].Size) { $diff += $k; continue }
  if ((Get-FileHash $fa[$k].Full -Algorithm MD5).Hash -ne (Get-FileHash $fb[$k].Full -Algorithm MD5).Hash) { $diff += $k } else { $same++ }
}
foreach ($k in $fa.Keys) { if (-not $fb.ContainsKey($k)) { $onlyA += $k } }
function Top($p) { $s = $p.TrimStart('\').Split('\'); if ($s.Count -gt 1) { $s[0] } else { '(root)' } }
function Group($list, $title) {
  $out = @("", "## $title ($($list.Count))", "")
  foreach ($g in ($list | Group-Object { Top $_ } | Sort-Object Name)) {
    $out += "### $($g.Name) ($($g.Count))"
    if ($g.Name -eq 'game' -and $g.Count -gt 80) {
      $out += ($g.Group | Group-Object { ($_.TrimStart('\').Split('\') | Select-Object -First 3) -join '/' } | Sort-Object Name | ForEach-Object { "- $($_.Name)/ : $($_.Count) files" })
    } else { $out += ($g.Group | Sort-Object | Select-Object -First 150 | ForEach-Object { "- $($_.TrimStart('\') -replace '\\','/')" }) }
    $out += ""
  }
  $out
}
$md = @("# Merge report: zaman-v2 (ours) vs zaman-v2-instinct (Instinct snapshot e8a175c / ed170f7)",
 "", "Generated $(Get-Date -Format 'yyyy-MM-dd HH:mm'). Nothing was changed.",
 "", "- identical files: $same", "- only in Instinct's snapshot: $($onlyB.Count)", "- only in ours: $($onlyA.Count)", "- same path, different content: $($diff.Count)")
$md += Group $diff "Different content"
$md += Group $onlyB "Only in Instinct's snapshot"
$md += Group $onlyA "Only in ours"
$dest = Join-Path $A "docs\collab\MERGE_REPORT.md"
[IO.File]::WriteAllLines($dest, $md)
Write-Host "Done: $dest  (identical $same, different $($diff.Count), only-instinct $($onlyB.Count), only-ours $($onlyA.Count))" -ForegroundColor Green
