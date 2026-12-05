# P1 (walking people in every city), 2026-11-24. PEDS EVERYWHERE 2026-11-24.
# Reads the measured sidewalk parts (stage_readback/P1_sidewalks.lua + _2: Studio, edit mode, read only, 2026-11-24)
# into plain rows. Columns: path, name, class, centre xyz, size xyz, r00 r02 r20 r22 of the rotation, the up vector's Y.
# Library + a summary when run: python -I p1_parts.py
import math
import os

HERE = os.path.dirname(os.path.abspath(__file__))
MX = os.path.normpath(os.path.join(HERE, ".."))
FILES = [os.path.join(MX, "stage_readback", "P1_sidewalks.lua"), os.path.join(MX, "stage_readback", "P1_sidewalks_2.lua")]


def load():
    rows = []
    for fn in FILES:
        with open(fn, encoding="utf-8") as f:
            for i, ln in enumerate(f):
                ln = ln.rstrip("\n").rstrip("\r")
                if not ln or ln.startswith("path\t"):
                    continue
                c = ln.split("\t")
                if len(c) < 14:
                    continue
                r = {
                    "path": c[0], "name": c[1], "cls": c[2],
                    "x": float(c[3]), "y": float(c[4]), "z": float(c[5]),
                    "sx": float(c[6]), "sy": float(c[7]), "sz": float(c[8]),
                    "r00": float(c[9]), "r02": float(c[10]), "r20": float(c[11]), "r22": float(c[12]),
                    "upY": float(c[13]),
                }
                rows.append(r)
    return rows


def walk_rows(rows):
    # the walkable sidewalk / walk pieces (not palms, not runway kerbs, not activity landings)
    out = []
    for r in rows:
        if r["name"] in ("Sidewalk", "Walkway", "MarketWalkS", "MarketWalkN"):
            out.append(r)
    return out


if __name__ == "__main__":
    rows = load()
    print("rows", len(rows))
    w = walk_rows(rows)
    print("walk rows", len(w))
    from collections import Counter, defaultdict
    c = Counter()
    ups = defaultdict(list)
    for r in w:
        top = r["path"].split(".")[1]
        c[(top, r["cls"])] += 1
        ups[(top, r["cls"])].append(r["upY"])
    for k, n in sorted(c.items()):
        u = ups[k]
        flat = sum(1 for v in u if v > 0.999)
        tilt = sum(1 for v in u if 0.05 < v <= 0.999)
        side = sum(1 for v in u if v <= 0.05)
        print(k, n, "flat", flat, "tilted", tilt, "on its side", side)
    # sizes of the wedges lying on their side (vertical thickness = the size along the vertical axis)
    sample = [r for r in w if r["cls"] == "WedgePart"][:12]
    for r in sample:
        print(r["path"], r["x"], r["y"], r["z"], r["sx"], r["sy"], r["sz"], r["r00"], r["r02"], r["r20"], r["r22"], r["upY"])
    tilted = [r for r in w if r["cls"] == "Part" and 0.05 < r["upY"] <= 0.999][:10]
    for r in tilted:
        print("tilted part", r["path"], r["x"], r["y"], r["z"], r["sx"], r["sy"], r["sz"], r["r00"], r["r02"], r["r20"], r["r22"], r["upY"])
