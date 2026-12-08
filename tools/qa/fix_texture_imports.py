"""V12.2: 3D texture import settings (resolution is never touched).

Every image under game/assets/3d gets:
  compress/mode=2          VRAM compressed (BC1/BC3 on desktop and web, about 4-8x less GPU memory
                           than Lossless RGBA8; same pixel size)
  mipmaps/generate=true    no shimmer or moire at distance, faster sampling
  compress/normal_map=1    for normal maps only (BC5 two-channel; Godot rebuilds Z in the shader)
Godot's headless import never runs the editor's "detect 3D" step, so these files stayed Lossless
without mipmaps. Usage: python tools/qa/fix_texture_imports.py [--dry]
Then run: godot --headless --path game --import
"""
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
BASE = os.path.join(ROOT, "game", "assets", "3d")
IMG_EXT = (".png", ".jpg", ".jpeg", ".webp", ".tga")
NORMAL_RE = re.compile(r"(normal|_nor(_|\.|gl)|_nrm|_n\.)", re.I)


def fix(text, is_normal):
    changes = {"compress/mode": "2", "mipmaps/generate": "true"}
    if is_normal:
        changes["compress/normal_map"] = "1"
    out = text
    for key, val in changes.items():
        out = re.sub(r"(?m)^%s=.*$" % re.escape(key), "%s=%s" % (key, val), out)
    # The remap block caches the old flag; Godot rewrites it on import, keep it consistent.
    out = out.replace('"vram_texture": false', '"vram_texture": true')
    return out


def main():
    dry = "--dry" in sys.argv
    changed = normals = 0
    for dp, _dn, fn in os.walk(BASE):
        for f in fn:
            if not f.lower().endswith(IMG_EXT):
                continue
            imp = os.path.join(dp, f) + ".import"
            if not os.path.exists(imp):
                continue
            with open(imp, encoding="utf-8") as fh:
                text = fh.read()
            if 'importer="texture"' not in text:
                continue
            is_normal = bool(NORMAL_RE.search(f))
            new = fix(text, is_normal)
            if new != text:
                changed += 1
                normals += int(is_normal)
                if not dry:
                    with open(imp, "w", encoding="utf-8", newline="\n") as fh:
                        fh.write(new)
    print("%s %d texture imports (%d normal maps)" % ("would change" if dry else "changed", changed, normals))


if __name__ == "__main__":
    main()
