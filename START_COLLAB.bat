@echo off
cd /d %~dp0
C:\venvs\zaman\Scripts\python.exe tools\collab_bridge.py serve %*
pause
