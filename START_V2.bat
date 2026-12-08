@echo off
REM Starts the v2 autopilot in a separate git worktree (branch v2) so main (the submission) is never touched.
cd /d "%~dp0"
set V2=C:\Projects\zaman-v2
if not exist "%V2%\game" (
  git worktree add -b v2 "%V2%" HEAD
)
if not exist "%V2%\tools" mkdir "%V2%\tools"
copy /Y tools\autopilot_v2.ps1 "%V2%\tools\autopilot_v2.ps1" >nul
if not exist "%V2%\docs\TASKS_V2.md" copy docs\TASKS_V2.md "%V2%\docs\TASKS_V2.md" >nul
if not exist "%V2%\docs\STATUS_V2.md" copy docs\STATUS_V2.md "%V2%\docs\STATUS_V2.md" >nul
if not exist "%V2%\NEEDS_REVIEW.md" copy NEEDS_REVIEW.md "%V2%\NEEDS_REVIEW.md" >nul
if exist backend\.env copy /Y backend\.env "%V2%\backend\.env" >nul
cd /d "%V2%"
echo [v2] Importing Godot project (max 4 minutes, please wait)...
powershell -NoProfile -Command "$p = Start-Process godot -ArgumentList '--headless','--path','game','--import' -PassThru -WindowStyle Hidden; if (-not $p.WaitForExit(240000)) { Stop-Process -Id $p.Id -Force; Write-Host 'import timed out, continuing' } else { Write-Host 'import done' }"
echo [v2] Starting autopilot...
powershell -ExecutionPolicy Bypass -File "%V2%\tools\autopilot_v2.ps1" %*
pause
