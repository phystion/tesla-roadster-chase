"""maps-server/tools/build.py: the main game's scripts, as they run in the [MAPS] Testing Server places.

Reads (never writes) the main game's `src/` and `build/manifest.json`; writes `maps-server/src/` (the same tree) and
`maps-server/manifest.json` (the same rows: path = the same DataModel path, file = the copy). A file is copied byte for
byte unless `PATCHES` names it: then each (old, new) pair must be found exactly once (the build stops if the main game's
text moved on, so a patch can never silently miss). `own/` holds this server's own modules (added to the manifest as
OWN says). Nothing here touches the main game's place or its files.

  python -I "[update 2 tree/maps-server/tools/build.py"            build
  python -I "[update 2 tree/maps-server/tools/build.py" check      only say what would change
"""
import hashlib
import io
import json
import os
import sys
import zlib

HERE = os.path.dirname(os.path.abspath(__file__))
KIT = os.path.dirname(HERE)
ROOT = os.path.dirname(os.path.dirname(KIT))  # Roadster Escape
OUT = os.path.join(KIT, "src")
OWN = os.path.join(KIT, "own")
REL = os.path.relpath(KIT, ROOT).replace("\\", "/")  # "[update 2 tree/maps-server"

sys.path.insert(0, HERE)
from patches import PATCHES, OWN_ROWS, SKIP, TRANSFORMS  # noqa: E402


def read(path):
    return io.open(path, "rb").read().decode("utf8")


def main():
    check = len(sys.argv) > 1 and sys.argv[1] == "check"
    manifest = json.load(open(os.path.join(ROOT, "build", "manifest.json")))
    rows, changed, used = [], [], set()
    for row in manifest:
        rel = row["file"]  # "src/Shared/Config.lua"
        if rel in SKIP:
            continue
        text = read(os.path.join(ROOT, rel))
        nl = "\r\n" if "\r\n" in text else "\n"
        tf = TRANSFORMS.get(rel)
        if tf:
            text = tf(text.replace(chr(13) + chr(10), chr(10))).replace(chr(10), nl)
            changed.append(rel)
        rules = PATCHES.get(rel)
        if rules:
            used.add(rel)
            for old, new in rules:
                o, n = old.replace("\n", nl), new.replace("\n", nl)
                count = text.count(o)
                if count != 1:
                    raise SystemExit("PATCH MISS in %s (%d matches): %r" % (rel, count, old[:90]))
                text = text.replace(o, n)
            changed.append(rel)
        dst = os.path.join(OUT, rel[len("src/"):])
        if not check:
            os.makedirs(os.path.dirname(dst), exist_ok=True)
            io.open(dst, "wb").write(text.encode("utf8"))
        data = text.replace("\r\n", "\n").encode("utf8")
        rows.append({"path": row["path"], "class": row["class"], "file": REL + "/src/" + rel[len("src/"):], "len": len(data),
                     "hash": zlib.adler32(data) & 0xFFFFFFFF, "sha1": hashlib.sha1(data).hexdigest(), "patched": rel in used})
    missing = set(PATCHES) - used
    if missing:
        raise SystemExit("PATCHES names files the main game no longer has: %s" % sorted(missing))
    for path, cls, name in OWN_ROWS:
        text = read(os.path.join(OWN, name))
        data = text.replace("\r\n", "\n").encode("utf8")
        rows.append({"path": path, "class": cls, "file": REL + "/own/" + name, "len": len(data), "hash": zlib.adler32(data) & 0xFFFFFFFF,
                     "sha1": hashlib.sha1(data).hexdigest(), "own": True})
    if not check:
        json.dump(rows, open(os.path.join(KIT, "manifest.json"), "w"), indent=0)
    print("%d scripts (%d patched: %s; %d own; %d left out)" % (len(rows), len(changed), ", ".join(os.path.basename(c) for c in changed), len(OWN_ROWS), len(SKIP)))


if __name__ == "__main__":
    main()
