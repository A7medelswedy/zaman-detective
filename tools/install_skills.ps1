# Optional: also install the three docs/skills files as real Claude Code project skills.
$r = "C:\Projects\zaman-v2"
foreach ($n in "zaman-art-director","zaman-ui-designer","zaman-game-feel") {
  New-Item -ItemType Directory -Force "$r\.claude\skills\$n" | Out-Null
  Copy-Item "$r\docs\skills\$n.md" "$r\.claude\skills\$n\SKILL.md" -Force
}
Write-Host "skills installed"
