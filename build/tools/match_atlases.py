"""Find the CarPack gem atlases in Studio's content cache by matching a reference screenshot.

Usage: python -I match_atlases.py <grid screenshot.jpg> <out dir> [x0 pitchX y0 pitchY cell]
The screenshot shows the 25 gem atlases (TrafficCars names, sorted) on a 7-wide grid, mirrored
left-right (camera looked down +Z at Front-face decals). Each 1024x1024 BC1 KTX2 in the cache
is decoded, shrunk to 32x32 grey and correlated with every cell. Read only on the cache.
"""
import json
import os
import struct
import sys

import numpy as np
from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from ktx2_decode import MAGIC, decode, parse  # noqa: E402

CACHE = os.path.join(os.environ["LOCALAPPDATA"], "Roblox", "rbx-storage")
NAMES = sorted([
    "917", "ARMG GT-L", "BKM M4", "Bettle", "Boaty", "Cully", "GT-S", "Gatti Chiroko", "Gatti Vekron",
    "Horse GT", "Huraya", "KIVIK", "Kamar", "Kooper", "Korolla", "Laventador", "Mc740S", "Off-Roader",
    "R-3", "Rarri 444", "Rarri S100", "SKT R10", "Sterlatto", "Supwa", "Tesla",
])
CELL_X = [270 + c * 120 for c in range(7)]
CELL_Y = [80 + r * 120 for r in range(4)]
CELL = 108
N = 32


def sig(img):
    # colour, not grey: a car's coloured Main atlas and its grey gem atlas share one layout
    g = np.asarray(Image.fromarray(img).convert("RGB").resize((N, N), Image.BILINEAR), np.float64)
    g -= g.mean()
    return g / (np.linalg.norm(g) + 1e-9)


def cells(shot):
    global CELL_X, CELL_Y, CELL
    if len(sys.argv) > 7:
        x0, px, y0, py, CELL = (float(v) for v in sys.argv[3:8])
        CELL = int(CELL)
        CELL_X = [int(x0 + c * px) for c in range(7)]
        CELL_Y = [int(y0 + r * py) for r in range(4)]
    im = np.asarray(Image.open(shot).convert("RGB"))
    out = {}
    for i, name in enumerate(NAMES):
        col, row = i % 7, i // 7
        sc = 6 - col  # mirrored
        m = max(1, CELL // 30)
        x, y = CELL_X[sc] + m, CELL_Y[row] + m
        out[name] = sig(im[y:y + CELL - 2 * m, x:x + CELL - 2 * m])
    return out


def excluded():
    # EXCLUDE=<match.json of another run>: never pick those files (e.g. the gem atlases
    # when matching the Main ones, which share their layout)
    path = os.environ.get("EXCLUDE")
    if not path:
        return set()
    return {os.path.normcase(v["file"]) for v in json.load(open(path)).values() if v.get("file")}


def candidates():
    skip = excluded()
    for d in os.listdir(CACHE):
        dp = os.path.join(CACHE, d)
        if not os.path.isdir(dp):
            continue
        for f in os.listdir(dp):
            p = os.path.join(dp, f)
            if os.path.getsize(p) < 60000 or os.path.normcase(p) in skip:
                continue
            with open(p, "rb") as fh:
                head = fh.read(200)
            k = head.find(MAGIC)
            if k < 0:
                continue
            vk, _ts, w, h = struct.unpack_from("<4I", head, k + 12)
            if w == 1024 and h == 1024 and vk in (131, 133, 137):
                yield p


def main():
    ref = cells(sys.argv[1])
    outdir = sys.argv[2]
    os.makedirs(outdir, exist_ok=True)
    best = {n: (-2, None) for n in NAMES}
    count = 0
    for p in candidates():
        try:
            vk, levels = parse(open(p, "rb").read())
            w, h, data = levels[0]
            img = decode(vk, w, h, data)
        except Exception as e:  # noqa: BLE001
            print("skip", p, e)
            continue
        count += 1
        s = sig(img)
        for n in NAMES:
            score = float((s * ref[n]).sum())
            if score > best[n][0]:
                best[n] = (score, p)
    print("decoded", count)
    result = {}
    for n in NAMES:
        score, p = best[n]
        print("%-14s %.3f %s" % (n, score, p))
        result[n] = {"score": score, "file": p}
        if p:
            vk, levels = parse(open(p, "rb").read())
            w, h, data = levels[0]
            Image.fromarray(decode(vk, w, h, data)).save(os.path.join(outdir, n.replace(" ", "_") + "_raw.png"))
    json.dump(result, open(os.path.join(outdir, "match.json"), "w"), indent=1)


if __name__ == "__main__":
    main()
