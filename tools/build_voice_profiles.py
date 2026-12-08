"""V17.3: compile content/voice_live.yaml -> game/data/voice_profiles.json (the client sends a profile with each
/tts request and derives its engine voice from it). Fails on an unknown voice, a bad rate/pitch or an NPC in
content/voices.yaml without a profile.

    python tools/build_voice_profiles.py
"""
import json
import re
import sys
from pathlib import Path

import yaml

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "backend"))
from app.tts import EDGE_VOICES, GEMINI_VOICES  # noqa: E402

RATE = re.compile(r"^[+-]\d{1,2}%$")
PITCH = re.compile(r"^[+-]\d{1,2}Hz$")


def engine_params(p: dict) -> dict:
    """Godot DisplayServer.tts_speak: rate 1.0 = normal, pitch 1.0 = normal (0..2). Same direction as edge."""
    rate = 1.0 + int(p["rate"].rstrip("%")) / 100.0
    pitch = 1.0 + int(p["pitch"].rstrip("Hz")) / 50.0
    if p["gender"] == "child":
        pitch = max(pitch, 1.5)
    return {"engine_rate": round(min(max(rate, 0.5), 2.0), 2), "engine_pitch": round(min(max(pitch, 0.2), 2.0), 2)}


def build() -> dict:
    src = yaml.safe_load((ROOT / "content" / "voice_live.yaml").read_text(encoding="utf-8"))
    out: dict = {"npcs": {}, "default": {}}
    errors = []
    rows = dict(src["npcs"])
    rows["__default__"] = src["default"]
    for npc, p in rows.items():
        if p.get("edge") not in EDGE_VOICES:
            errors.append(f"{npc}: edge voice {p.get('edge')}")
        if p.get("gemini") not in GEMINI_VOICES:
            errors.append(f"{npc}: gemini voice {p.get('gemini')}")
        if not RATE.match(str(p.get("rate"))) or not PITCH.match(str(p.get("pitch"))):
            errors.append(f"{npc}: rate/pitch")
        if p.get("gender") not in ("m", "f", "child"):
            errors.append(f"{npc}: gender")
        if errors:
            continue
        row = {k: p[k] for k in ("gender", "edge", "rate", "pitch", "gemini", "style")} | engine_params(p)
        if npc == "__default__":
            out["default"] = row
        else:
            out["npcs"][npc] = row
    voices = yaml.safe_load((ROOT / "content" / "voices.yaml").read_text(encoding="utf-8"))
    for npc in voices.get("npcs", {}):
        if npc not in out["npcs"]:
            errors.append(f"{npc}: no live voice profile")
    if errors:
        raise SystemExit("voice profiles invalid:\n" + "\n".join(errors))
    return out


def main() -> None:
    data = build()
    path = ROOT / "game" / "data" / "voice_profiles.json"
    path.write_text(json.dumps(data, ensure_ascii=False, indent=1, sort_keys=True) + "\n", encoding="utf-8")
    print(f"wrote {path.relative_to(ROOT)} ({len(data['npcs'])} characters)")


if __name__ == "__main__":
    main()
