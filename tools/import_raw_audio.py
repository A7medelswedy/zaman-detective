"""Drop-in importer for CC0/CC-BY audio the human adds.

1. Put files in tools/assets/_raw_audio/ named after the game ids: music_<era>.ogg, amb_<layer>.ogg,
   sfx_<id>.wav (see game/scripts/core/sound.gd header). Formats: ogg, wav, mp3.
2. Put a text file next to them: ATTRIBUTION.txt with one line per file:
   `file | title | author | license | source url`
3. Run: python tools/import_raw_audio.py
Files are copied to game/assets/audio/raw/ (they override the synthesised sounds) and the attribution
lines are appended to docs/CREDITS.md. Only CC0 / CC-BY material; no recordings of real music or recitations.
"""
import shutil
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SRC = ROOT / "tools/assets/_raw_audio"
DST = ROOT / "game/assets/audio/raw"
EXTS = {".ogg", ".wav", ".mp3"}
PREFIXES = ("music_", "amb_", "sfx_")


def main() -> int:
    SRC.mkdir(parents=True, exist_ok=True)
    attr_file = SRC / "ATTRIBUTION.txt"
    attr = {}
    if attr_file.exists():
        for line in attr_file.read_text(encoding="utf-8").splitlines():
            parts = [p.strip() for p in line.split("|")]
            if len(parts) >= 4 and parts[0]:
                attr[parts[0]] = parts
    files = [f for f in sorted(SRC.iterdir()) if f.suffix.lower() in EXTS]
    errors = []
    for f in files:
        if not f.name.startswith(PREFIXES):
            errors.append(f"{f.name}: name must start with music_, amb_ or sfx_")
        if f.name not in attr:
            errors.append(f"{f.name}: no line in ATTRIBUTION.txt (license required)")
        elif not any(k in attr[f.name][3].upper() for k in ("CC0", "CC-BY", "CC BY", "OFL", "MIT")):
            errors.append(f"{f.name}: license '{attr[f.name][3]}' is not CC0/CC-BY")
    if errors:
        print("\n".join(errors))
        return 1
    if not files:
        print("no audio in", SRC)
        return 0
    DST.mkdir(parents=True, exist_ok=True)
    credits = ROOT / "docs/CREDITS.md"
    text = credits.read_text(encoding="utf-8")
    add = []
    for f in files:
        shutil.copy2(f, DST / f.name)
        p = attr[f.name]
        entry = f"- Audio `{f.name}`: {p[1]} by {p[2]} ({p[3]}) {p[4] if len(p) > 4 else ''}".rstrip()
        if entry not in text:
            add.append(entry)
    if add:
        credits.write_text(text.rstrip() + "\n\n## Imported audio (raw drop-in)\n" + "\n".join(add) + "\n", encoding="utf-8")
    print(f"imported {len(files)} file(s); run godot --headless --path game --import")
    return 0


if __name__ == "__main__":
    sys.exit(main())
