"""Pack the main-menu art (assets/menu/*.png, the finished frames / logo) for upload from Studio.

Unlike pack_uploads.py (square icons) this keeps each image's aspect: trims to the alpha bounding
box (+ PAD px), scales so the longer side is at most MAX (premultiplied, so transparent edges
don't darken), then raw RGBA -> zstd -> base64 into build/upload/menu_<name>.b64, and writes
build/upload/menu_manifest.json ({name, file, w, h}). Studio decodes with
EncodingService:Base64Decode + DecompressBuffer(Zstd) -> EditableImage:WritePixelsBuffer.

Usage: python -I build/tools/pack_menu.py [name ...]   (no names = every PNG in assets/menu)
Per-image size overrides: SIZES below (longer side).
"""
import base64
import glob
import json
import os
import sys

import zstandard
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
SRC = os.path.join(ROOT, "assets", "menu")
OUT = os.path.join(ROOT, "build", "upload")
MAX = 1024
PAD = 4
SIZES: dict = {"garage": 512, "bestchase": 512, "trophy": 512, "wing": 512, "upgrades": 512, "rims": 512, "doors": 512, "cabin": 512, "callcar": 512, "lock": 512, "loading_pattern": 512, "bucket_body": 512, "bucket_paint": 512}  # name -> longer side
TILES = {"loading_pattern", "bucket_body", "bucket_paint"}  # tiles / stacked layers: never trimmed, kept at 512
ICONS = ["garage", "bestchase", "wing", "upgrades", "rims", "doors", "cabin", "callcar", "lock"]  # square icons: never trimmed (keeps the set's margins)


def pack(path: str) -> dict:
    name = os.path.splitext(os.path.basename(path))[0]
    img = Image.open(path).convert("RGBA")
    box = img.getchannel("A").point(lambda a: 255 if a > 2 else 0).getbbox()
    if box and name not in ICONS and name not in TILES:
        l, t, r, b = box
        img = img.crop((max(0, l - PAD), max(0, t - PAD), min(img.width, r + PAD), min(img.height, b + PAD)))
    side = SIZES.get(name, MAX)
    k = min(1.0, side / max(img.size))
    w, h = max(1, round(img.width * k)), max(1, round(img.height * k))
    img = img.convert("RGBa").resize((w, h), Image.LANCZOS).convert("RGBA")
    img.save(os.path.join(OUT, f"menu_{name}.png"))
    raw = img.tobytes()
    packed = zstandard.ZstdCompressor(level=19, write_content_size=True).compress(raw)
    fname = f"menu_{name}.b64"
    with open(os.path.join(OUT, fname), "wb") as fh:
        fh.write(base64.b64encode(packed))
    print(f"{fname}: {w}x{h} {len(raw)} -> {len(packed)}")
    return {"name": name, "file": "build/upload/" + fname, "w": w, "h": h}


def main():
    os.makedirs(OUT, exist_ok=True)
    names = sys.argv[1:]
    paths = sorted(glob.glob(os.path.join(SRC, "*.png")))
    # the menu-only icons live with the icon set (square 512, like pack_uploads.py)
    for icon in ICONS:
        p = os.path.join(ROOT, "assets", "icons", icon + ".png")
        if os.path.exists(p):
            paths.append(p)
    # the two-layer paint bucket (build/tools/split_paint_bucket.py): same canvas, so never trimmed
    for layer in ("bucket_body", "bucket_paint"):
        p = os.path.join(ROOT, "assets", "icons", "paintbucket", layer + ".png")
        if os.path.exists(p):
            paths.append(p)
    if names:
        paths = [p for p in paths if os.path.splitext(os.path.basename(p))[0] in names]
    entries = [pack(p) for p in paths]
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
