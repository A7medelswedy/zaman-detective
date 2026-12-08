#!/usr/bin/env python
"""List what takes the space inside a Godot 4 .pck (V13.4). Usage: python tools/qa/pck_report.py dist/web/index.pck [N]"""
import collections
import re
import struct
import sys


def entries(path):
    with open(path, "rb") as f:
        assert f.read(4) == b"GDPC", "not a pck"
        version = struct.unpack("<I", f.read(4))[0]
        f.read(12)  # engine version
        flags, base = struct.unpack("<IQ", f.read(12))
        if version >= 3:
            f.seek(struct.unpack("<Q", f.read(8))[0])
        else:
            f.read(64)
        for _ in range(struct.unpack("<I", f.read(4))[0]):
            n = struct.unpack("<I", f.read(4))[0]
            name = f.read(n).rstrip(b"\0").decode("utf-8", "replace")
            _off, size = struct.unpack("<QQ", f.read(16))
            f.read(20)  # md5 + flags
            yield name, size


def main():
    items = list(entries(sys.argv[1]))
    top = int(sys.argv[2]) if len(sys.argv) > 2 else 25
    kinds = collections.Counter()
    for name, size in items:
        kinds[name.rsplit(".", 1)[-1]] += size
    print("files", len(items), "total MB", round(sum(s for _, s in items) / 1e6, 1))
    print("by type:", {k: round(v / 1e6, 1) for k, v in kinds.most_common(8)})
    for name, size in sorted(items, key=lambda e: -e[1])[:top]:
        print(f"{size / 1e6:6.2f}  " + re.sub(r"-[0-9a-f]{32}", "", name))


if __name__ == "__main__":
    main()
