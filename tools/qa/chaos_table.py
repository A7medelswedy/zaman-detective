"""V17.4: turn docs/resilience/<row>.json (written by game/qa/chaos_run.tscn via tools/qa/chaos.ps1) into the
table between the CHAOS markers in docs/RESILIENCE.md. Usage: python tools/qa/chaos_table.py"""
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
RES = ROOT / "docs" / "resilience"
DOC = ROOT / "docs" / "RESILIENCE.md"
START, END = "<!-- CHAOS:START -->", "<!-- CHAOS:END -->"
ORDER = ["baseline", "no_internet", "no_keys", "wrong_keys_401", "gemini_429_all", "backend_down", "local_down",
         "slow_6s", "slow_15s", "tts_down", "missing_audio", "missing_image", "corrupt_save", "settings_deleted",
         "first_launch", "web_no_backend"]


def served(turns: list) -> str:
    out = []
    for t in turns:
        who = t.get("layer") or t.get("source", "?")
        if t.get("source") == "offline":
            who = "bank"
            if t.get("offline_reason"):
                who += f" ({t['offline_reason']})"
        out.append(who)
    return ", ".join(out) or "-"


def worst(r: dict) -> str:
    bits = []
    if not r.get("playable"):
        bits.append("NOT PLAYABLE")
    if r.get("frames_over_50ms"):
        bits.append(f"{r['frames_over_50ms']} frames > 50 ms (max {r['frame_max_ms']})")
    if r.get("ttf_max_ms", 0) > 8000:
        bits.append(f"reply after {r['ttf_max_ms'] / 1000:.1f} s")
    elif r.get("ttf_max_ms", 0) > 3000:
        bits.append(f"slower reply ({r['ttf_max_ms'] / 1000:.1f} s)")
    if r.get("visible_errors"):
        bits.append("error text: " + "; ".join(r["visible_errors"])[:80])
    if r.get("popups"):
        bits.append("popup: " + "; ".join(r["popups"])[:60])
    if r.get("voice_overlap_ms"):
        bits.append(f"voice overlap {r['voice_overlap_ms']} ms")
    if r.get("music_gap_worst_ms", 0) > 1000:
        bits.append(f"music silent {r['music_gap_worst_ms'] / 1000:.1f} s")
    return "; ".join(bits) or "none"


def main() -> None:
    rows = []
    for name in ORDER + sorted(p.stem for p in RES.glob("*.json") if p.stem not in ORDER):
        f = RES / f"{name}.json"
        if not f.exists():
            continue
        r = json.loads(f.read_text(encoding="utf-8"))
        sounds = ", ".join(r.get("sounds", [])) or "-"
        rows.append(
            f"| {name} | {'yes' if r.get('playable') else 'NO'} | {served(r.get('turns', []))} | {sounds} | "
            f"{r.get('ttf_max_ms', -1)} | {r.get('frame_max_ms', -1)} / {r.get('frames_over_50ms', 0)} | "
            f"{len(r.get('visible_errors', [])) + len(r.get('popups', []))} | {worst(r)} | "
            f"{'PASS' if r.get('ok') else 'FAIL'} |"
        )
    head = ("| fault | playable | served the 3 replies | sound | first text max (ms) | frame max ms / over 50 ms "
            "| error text or popups | worst case | result |\n|---|---|---|---|---|---|---|---|---|")
    table = f"{START}\n{head}\n" + "\n".join(rows) + f"\n{END}"
    doc = DOC.read_text(encoding="utf-8")
    a, b = doc.index(START), doc.index(END) + len(END)
    DOC.write_text(doc[:a] + table + doc[b:], encoding="utf-8")
    print(f"RESILIENCE: {len(rows)} rows, {sum('| PASS |' in r for r in rows)} pass")


if __name__ == "__main__":
    main()
