@echo off
cd /d C:\Projects\zaman-v2
powershell -ExecutionPolicy Bypass -File tools\characters_autopilot.ps1 %*
pause
