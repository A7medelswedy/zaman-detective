# Start (or resume) the v3 LoRA run as a standalone Windows process, so it keeps going if the Claude session ends.
# Launched through WMI (Win32_Process.Create): the process is not a child of this shell, so closing the session
# or its job object does not stop it. train_lora.py resumes from the newest checkpoint-N under --out.
#   powershell -ExecutionPolicy Bypass -File tools/train_v3_detached.ps1
# Log: training/logs/train_v3_run3.log    Stop: Stop-Process -Id <python pid>
$root = Split-Path -Parent $PSScriptRoot
$py = "C:\venvs\zaman-train\Scripts\python.exe"
$log = Join-Path $root "training\logs\train_v3_run3.log"
$train = "`"$py`" training\train_lora.py --base unsloth/Qwen2.5-1.5B-Instruct-bnb-4bit " +
         "--data-dir data/dialogues/dataset_v3 --out training/outputs/zaman-lora-1p5b-v3 " +
         "--max-seq 1536 --batch 1 --grad-accum 16 --gguf `"`""
$cmd = "cmd.exe /c `"set PYTHONUTF8=1&& set PYTHONIOENCODING=utf-8&& $train >> `"$log`" 2>&1`""
$r = Invoke-CimMethod -ClassName Win32_Process -MethodName Create -Arguments @{
    CommandLine = $cmd; CurrentDirectory = $root }
"return $($r.ReturnValue), cmd pid $($r.ProcessId); log $log"
