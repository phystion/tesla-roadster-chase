"""Track-card screenshots (races local copy, 2026-11-06): the 15 shots -> one 1024 x 1024 atlas + its upload pack.

    python -I "[UPDATE TREES/races/tools/shots_atlas.py"

Reads [UPDATE TREES/races/shots/cards/<TrackId>.png (16:9) and the track ids / orders from
src/ReplicatedStorage/Shared/Race/Tracks/*.lua. Layout (the ui agent codes against it): cell index = order - 1,
col = index % 3, row = index // 3, cell top-left = (col * 342, row * 204), cell 340 x 192. Each cell = its shot
cropped to 340:192 (a hair narrower than 16:9) and scaled with Lanczos. Every pixel outside the cells (the 2-px and
12-px gaps, the bottom 16 rows) copies the nearest cell's edge pixel, so a bilinear ImageRect sample at a cell's edge
never pulls in a neighbour. The atlas is fully opaque.

Writes upload/trackshots.png, and in the format of tools/main_pack_icons.py: raw RGBA (top row first) -> zstd level 19
with the content size -> base64 = upload/trackshots.b64, and upload/trackshots.json = { w, h, sum_a, sum_ra, opaque }.
"""
import base64
import glob
import json
import os
import re

import numpy as np
import zstandard
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
RACES = os.path.dirname(HERE)
SHOTS = os.environ.get("SHOTS_DIR") or os.path.join(RACES, "shots", "cards")
OUT = os.environ.get("SHOTS_OUT") or os.path.join(RACES, "upload")
TRACKS = os.path.join(RACES, "src", "ReplicatedStorage", "Shared", "Race", "Tracks")
SIDE = 1024
CW, CH = 340, 192
SX, SY = 342, 204


def tracks():
    out = {}
    for path in glob.glob(os.path.join(TRACKS, "*.lua")):
        src = open(path, encoding="utf-8").read()
        tid = re.search(r'\bid\s*=\s*"([A-Za-z]+)"', src).group(1)
        order = int(re.search(r"\border\s*=\s*(\d+)", src).group(1))
        out[order] = tid
    assert sorted(out) == list(range(1, 16)), sorted(out)
    return out


def cell_image(tid):
    im = Image.open(os.path.join(SHOTS, tid + ".png")).convert("RGB")
    w, h = im.size
    want = CW / CH  # 1.7708
    if w / h > want:  # wider than the cell: trim the sides evenly
        nw = h * want
        box = ((w - nw) / 2, 0, (w + nw) / 2, h)
    else:
        nh = w / want
        box = (0, (h - nh) / 2, w, (h + nh) / 2)
    return im.resize((CW, CH), Image.LANCZOS, box=box)


def build():
    order_to_id = tracks()
    atlas = np.zeros((SIDE, SIDE, 3), np.uint8)
    rects = {}
    cells = {}
    for order, tid in order_to_id.items():
        i = order - 1
        col, row = i % 3, i // 3
        x0, y0 = col * SX, row * SY
        rects[i] = (x0, y0)
        cells[i] = np.asarray(cell_image(tid))
        atlas[y0:y0 + CH, x0:x0 + CW] = cells[i]
    # every other pixel: the nearest cell's nearest edge pixel (distance to the cell rectangle)
    ys, xs = np.mgrid[0:SIDE, 0:SIDE]
    best = np.full((SIDE, SIDE), np.inf)
    owner = np.full((SIDE, SIDE), -1)
    for i, (x0, y0) in rects.items():
        dx = np.maximum(np.maximum(x0 - xs, xs - (x0 + CW - 1)), 0)
        dy = np.maximum(np.maximum(y0 - ys, ys - (y0 + CH - 1)), 0)
        d = dx * dx + dy * dy
        better = d < best
        best[better] = d[better]
        owner[better] = i
    for i, (x0, y0) in rects.items():
        sel = (owner == i) & (best > 0)
        cx = np.clip(xs[sel], x0, x0 + CW - 1) - x0
        cy = np.clip(ys[sel], y0, y0 + CH - 1) - y0
        atlas[ys[sel], xs[sel]] = cells[i][cy, cx]
    rgba = np.dstack([atlas, np.full((SIDE, SIDE), 255, np.uint8)])
    img = Image.fromarray(rgba, "RGBA")
    os.makedirs(OUT, exist_ok=True)
    img.save(os.path.join(OUT, "trackshots.png"))
    raw = img.tobytes()
    a = np.frombuffer(raw, dtype=np.uint8).reshape(SIDE, SIDE, 4).astype(np.int64)
    info = {
        "w": SIDE, "h": SIDE,
        "sum_a": int(a[:, :, 3].sum()),
        "sum_ra": int((a[:, :, 0] * a[:, :, 3]).sum()),
        "opaque": int((a[:, :, 3] >= 250).sum()),
    }
    packed = zstandard.ZstdCompressor(level=19, write_content_size=True).compress(raw)
    with open(os.path.join(OUT, "trackshots.b64"), "wb") as fh:
        fh.write(base64.b64encode(packed))
    with open(os.path.join(OUT, "trackshots.json"), "w") as fh:
        json.dump(info, fh)
    # round trip: decode the pack and compare with the PNG
    back = zstandard.ZstdDecompressor().decompress(base64.b64decode(open(os.path.join(OUT, "trackshots.b64"), "rb").read()))
    assert back == raw
    print("atlas", len(raw), "->", len(packed), "bytes zstd,", info)
    for order in sorted(order_to_id):
        i = order - 1
        print("  order %2d %-14s cell %2d at (%d, %d)" % (order, order_to_id[order], i, *rects[i]))


if __name__ == "__main__":
    build()
