"""Starts and health-checks the local model server (llama.cpp) when this machine has the binary and the model.

On a host without them (Render) every function is a no-op. LOCAL_AUTOSTART=0 switches the autostart off.
"""
import logging
import os
import subprocess
import time
from pathlib import Path
from urllib.parse import urlsplit

import httpx

log = logging.getLogger("zaman.local")
ROOT = Path(__file__).resolve().parents[2]
DEFAULT_URL = "http://127.0.0.1:8081/v1"
MODELS = ROOT / "models"
# V15.1: the retrained v2 beats the first model (guard pass 100% vs 91%, era leaks 0% vs 7%); the old file stays
# as a fallback for machines that only have it. LOCAL_MODEL_FILE overrides both.
MODEL_FILE = Path(os.environ.get("LOCAL_MODEL_FILE") or next(
    (p for p in (MODELS / "zaman-npc-1p5b-v3-q8_0.gguf", MODELS / "zaman-npc-1p5b-v2-q8_0.gguf",
                MODELS / "zaman-npc-1p5b-q8_0.gguf") if p.is_file()),  # V24: v3 won the base/v2/v3 eval (docs/EVAL_V3_COMPARE.md)
    MODELS / "zaman-npc-1p5b-q8_0.gguf"))
# One prompt-cache slot per NPC of an era (eras have 6-7; see TalkService.warm). A first-turn system prompt is
# 690-800 tokens (measured with /tokenize), so 2048 per slot leaves room for 6 history turns and the reply.
SLOTS = 7
CTX_PER_SLOT = 2048


def gpu_device(binary: Path) -> str:
    """V20: the discrete GPU llama.cpp sees (an NVIDIA/AMD Vulkan or CUDA device), or "" for CPU.
    LOCAL_GPU=0 forces CPU; LOCAL_GPU_DEVICE names a device by hand."""
    if os.environ.get("LOCAL_GPU", "1") == "0" or binary.parent.name != "bin-gpu":
        return ""
    if os.environ.get("LOCAL_GPU_DEVICE"):
        return os.environ["LOCAL_GPU_DEVICE"]
    try:
        out = subprocess.run([str(binary), "--list-devices"], capture_output=True, text=True, timeout=20,
                             creationflags=getattr(subprocess, "CREATE_NO_WINDOW", 0)).stdout
    except (OSError, subprocess.SubprocessError):
        return ""
    for line in out.splitlines():
        name, _, desc = line.strip().partition(":")
        if any(v in desc for v in ("NVIDIA", "AMD", "Radeon")):
            return name.strip()
    return ""


def server_args(binary: Path, port: int) -> list[str]:
    args = [str(binary), "-m", str(MODEL_FILE), "-c", str(SLOTS * CTX_PER_SLOT), "-np", str(SLOTS),
            "--host", "127.0.0.1", "--port", str(port)]
    dev = gpu_device(binary)
    if dev:  # the whole 1.5B model fits in 4 GB of VRAM
        args += ["--device", dev, "-ngl", "99"]
    return args
RETRY_S = 60.0
_last_start = -RETRY_S


def find_binary() -> Path | None:
    """The GPU build (training/llama.cpp/bin-gpu, Vulkan) when present, else the CPU build."""
    for sub in ("bin-gpu", "bin"):
        d = ROOT / "training" / "llama.cpp" / sub
        if d.is_dir() and (os.environ.get("LOCAL_GPU", "1") != "0" or sub == "bin"):
            hit = next(d.rglob("llama-server.exe"), None)
            if hit is not None:
                return hit
    return None


def is_alive(url: str, timeout: float = 0.8) -> bool:
    u = urlsplit(url)
    try:
        return httpx.get(f"{u.scheme}://{u.netloc}/health", timeout=timeout, trust_env=False).status_code == 200
    except httpx.HTTPError:
        return False


def ensure() -> str:
    """Returns "alive", "starting" or "unavailable". Sets LOCAL_LLM_URL when it can serve the local layer."""
    global _last_start
    url = os.environ.get("LOCAL_LLM_URL") or DEFAULT_URL
    if is_alive(url):
        os.environ["LOCAL_LLM_URL"] = url
        return "alive"
    u = urlsplit(url)
    binary = find_binary()
    if (
        os.environ.get("LOCAL_AUTOSTART", "1") == "0"
        or u.hostname not in ("127.0.0.1", "localhost")  # only ever start a server for this machine
        or binary is None
        or not MODEL_FILE.is_file()
    ):
        return "unavailable"
    os.environ["LOCAL_LLM_URL"] = url
    if time.monotonic() - _last_start < RETRY_S:
        return "starting"
    _last_start = time.monotonic()
    try:
        subprocess.Popen(
            server_args(binary, u.port or 8081),
            stdin=subprocess.DEVNULL,
            stdout=subprocess.DEVNULL,
            stderr=subprocess.DEVNULL,
            creationflags=getattr(subprocess, "CREATE_NO_WINDOW", 0),
        )
    except OSError as e:
        log.warning("llama-server did not start: %s", type(e).__name__)
        return "unavailable"
    return "starting"
