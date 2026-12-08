@echo off
cd /d C:\Projects\zaman-v2
echo === 1/3 eval of the 1.5B model ===
powershell -ExecutionPolicy Bypass -File tools\eval_1p5b.ps1
echo === 2/3 GPU speed test ===
powershell -ExecutionPolicy Bypass -File tools\bench_gpu.ps1
echo === 3/3 3D characters (runs until 16:00) ===
powershell -ExecutionPolicy Bypass -File tools\characters_autopilot.ps1
echo ALL DONE
pause
