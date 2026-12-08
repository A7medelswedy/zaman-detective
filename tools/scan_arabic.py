"""V7.4: scan all content YAML (and optionally GDScript UI strings) for foreign-script words in Arabic text."""
import pathlib
import re
import sys

import yaml

sys.path.insert(0, str(pathlib.Path(__file__).parent))
import validator as v  # noqa: E402

ROOT = pathlib.Path(__file__).resolve().parent.parent
GD_STR = re.compile(r'"((?:[^"\\\n]|\\.)*)"')
KEY_NAMES = re.compile(r"(?<![A-Za-z])(?:Shift|Enter|[A-Z])(?![A-Za-z])")


def scan_yaml() -> list:
    out = []
    for f in sorted((ROOT / "content").rglob("*.yaml")):
        data = yaml.safe_load(open(f, encoding="utf-8"))
        out += [f"{f.name}: {e}" for e in v.check_arabic_text(data)]
    return out


def scan_gd() -> list:
    out = []
    for f in sorted((ROOT / "game").rglob("*.gd")):
        if "addons" in f.parts or "tests" in f.parts:  # tests are not player-visible
            continue
        for n, line in enumerate(f.read_text(encoding="utf-8").splitlines(), 1):
            if line.lstrip().startswith("#"):
                continue
            for s in GD_STR.findall(line):
                # keyboard key names in control hints are what is printed on the key
                s = KEY_NAMES.sub("", s)
                out += [f"{f.relative_to(ROOT)}:{n}: {e}" for e in v.check_arabic_text(s)]
    return out


if __name__ == "__main__":
    errs = scan_yaml() + (scan_gd() if "--gd" in sys.argv else [])
    for e in errs:
        print(e[:220])
    print(f"{len(errs)} problem(s)")
    sys.exit(1 if errs else 0)
