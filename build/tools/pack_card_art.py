"""Pack card-art PNGs for upload from Studio (ART agent, 2026-10-21), same format as pack_menu.py.

    python -I build/tools/pack_card_art.py <png> [<png> ...]

Each image keeps its canvas (never trimmed: stacked layers must stay aligned), scaled so the long side
is at most 512 (premultiplied, so transparent edges don't darken), then raw RGBA -> zstd -> base64 into
build/upload/menu_<stem>.b64. Entries {name, file, w, h} are merged into build/upload/menu_manifest.json
(entries of other names are kept), so build/tools/upload_menu.lua uploads them by name.
"""
import base64
import json
import os
import sys

import zstandard
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
OUT = os.path.join(ROOT, "build", "upload")
MAX = 512


def pack(path: str) -> dict:
    name = os.path.splitext(os.path.basename(path))[0]
    img = Image.open(path).convert("RGBA")
    k = min(1.0, MAX / max(img.size))
    w, h = max(1, round(img.width * k)), max(1, round(img.height * k))
    if (w, h) != img.size:
        img = img.convert("RGBa").resize((w, h), Image.LANCZOS).convert("RGBA")
    img.save(os.path.join(OUT, f"menu_{name}.png"))
    raw = img.tobytes()
    packed = zstandard.ZstdCompressor(level=19, write_content_size=True).compress(raw)
    fname = f"menu_{name}.b64"
    with open(os.path.join(OUT, fname), "wb") as fh:
        fh.write(base64.b64encode(packed))
    print(f"{fname}: {w}x{h} {len(raw)} -> {len(packed)}")
    return {"name": name, "file": "build/upload/" + fname, "w": w, "h": h}


def main() -> None:
    os.makedirs(OUT, exist_ok=True)
    entries = [pack(p) for p in sys.argv[1:]]
    mpath = os.path.join(OUT, "menu_manifest.json")
    old = []
    if os.path.exists(mpath):
        with open(mpath) as fh:
            old = [e for e in json.load(fh) if e["name"] not in {x["name"] for x in entries}]
    with open(mpath, "w") as fh:
        json.dump(old + entries, fh, indent=1)
    print(len(entries), "packed")


if __name__ == "__main__":
    main()
