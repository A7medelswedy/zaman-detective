# Merges Instinct's snapshot into zaman-v2 on a NEW git branch (main work is untouched; undo = switch branch back).
# Rules: game/ and content/ come from Instinct (their superset); backend/, training/, models/, data/ stay ours.
# Usage: powershell -ExecutionPolicy Bypass -File tools\merge_instinct.ps1
$ErrorActionPreference = "Stop"
$A = "C:\Projects\zaman-v2"; $B = "C:\Projects\zaman-v2-instinct"
Set-Location $A
if (git status --porcelain) { Write-Host "Uncommitted changes exist. Commit or stash first (git status)." -ForegroundColor Red; git status --short | Select-Object -First 20; exit 2 }
$branch = "merge/instinct-" + (Get-Date -Format "yyyyMMdd-HHmm")
git checkout -b $branch | Out-Null
Write-Host "On branch $branch" -ForegroundColor Cyan
function Rc($src, $dst, $extra) { robocopy $src $dst /E /NFL /NDL /NJH /NJS /NP @extra | Out-Null; if ($LASTEXITCODE -ge 8) { throw "robocopy failed ($LASTEXITCODE): $src" } }
# 1) the game and the case content: Instinct's version (a strict superset of ours, checked file by file)
Rc "$B\game" "$A\game" @("/XD", ".godot")
Rc "$B\content" "$A\content" @()
# 2) tools: only the files where Instinct is ahead (validator and build_content understand side cases) plus their new folders
Copy-Item "$B\tools\validator.py" "$A\tools\validator.py" -Force
Copy-Item "$B\tools\build_content.py" "$A\tools\build_content.py" -Force
foreach ($d in "art", "blender") { if (Test-Path "$B\tools\$d") { Rc "$B\tools\$d" "$A\tools\$d" @() } }
# 3) docs that exist only at Instinct, and ARCHITECTURE.md (theirs is newer). Our versions of the others are kept.
foreach ($f in "3D_WORLD.md","ART_DIRECTION_V2.md","COSTUME_RESEARCH.md","EVAL_ADVERSARIAL.md","INTRO_NARRATION.txt","JUDGING_MAP.md","V2_CASES.md","ARCHITECTURE.md") {
  if (Test-Path "$B\docs\$f") { Copy-Item "$B\docs\$f" "$A\docs\$f" -Force }
}
foreach ($f in "COSTUMES.md","HANDOFF_STATE.md","PLAY_AND_MEASURE.md") { if (Test-Path "$B\$f") { Copy-Item "$B\$f" "$A\$f" -Force } }
# 4) files we do NOT overwrite: keep Instinct's copy next to ours for a manual look
New-Item -ItemType Directory -Force "$A\docs\collab\instinct_copy" | Out-Null
foreach ($f in "CLAUDE.md","README.md","NEEDS_HUMAN.md","NEEDS_REVIEW.md") { Copy-Item "$B\$f" "$A\docs\collab\instinct_copy\$f" -Force }
git add -A
git commit -q -m "Merge Instinct snapshot (e8a175c / ed170f7): game, content, validator, new docs. backend/training/models kept ours.`n`nCo-Authored-By: Claude Sonnet 5.5 <noreply@anthropic.com>`nClaude-Session: https://claude.ai/code/session_01NC6vVYniG5MqhNXkJj7w2r"
Write-Host "Committed on $branch. Next: rebuild content, run the validator, GUT and pytest (see the plan)." -ForegroundColor Green
git log --oneline -1
git diff --stat HEAD~1 | Select-Object -Last 3
