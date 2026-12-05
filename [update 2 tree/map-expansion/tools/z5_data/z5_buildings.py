# Z5 (Halo City), phase 1: Halo City's standing buildings from files only.
# Source: src/Client/UI/MapData.lua, the --[[C2B]] .. --[[C2E]] piece of `buildings` (written by city2/75_map.lua from
# every building's C2Rect, moved by 35_halo_move.lua "data"): { cx, cz, w, d, rot }, w = the design's width x its scale.
# Each footprint is matched to the builder's own wishes (city2/55_buildings.lua) to get its design and scale.
# Read-only on src/. Writes tools/z5_data/buildings.json. Run: python -I z5_buildings.py
import json
import math
import os
import re

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.normpath(os.path.join(HERE, "..", "..", "..", ".."))
MAPDATA = os.path.join(ROOT, "src", "Client", "UI", "MapData.lua")
DUMP = os.path.join(HERE, "..", "..", "fixes", "dump_building_scale.json")

CX, CZ = 10948.0, -4544.0  # the core's middle after the move (8900 + 2048, 576 - 5120)
LEAST = 0.62  # the scale rule for the Pack (76_scale_fix.lua F.LEAST.Pack)

protos = {p["n"]: p for p in json.load(open(DUMP, encoding="utf-8"))["prototypes"] if p.get("group") == "Pack"}
SIZE = {n: (p["sx"], p["sz"], p["sy"], p.get("door"), p["parts"]) for n, p in protos.items()}

# 55_buildings.lua's wishes
LOWER = [[("building_08", 0.66), ("building_01", 0.76)], [("building_05", 0.8), ("building_02", 0.5)],
         [("building_07", 0.66), ("building_03", 0.62)], [("building_08", 0.6), ("building_02", 0.78)],
         [("building_05", 0.72), ("building_01", 0.5)], [("building_07", 0.7), ("building_12", 0.5)]]
SHORE = [("building_02", 0.6), ("building_03", 0.7), ("building_12", 0.58), ("building_09", 0.56), ("building_01", 0.58)]
by_h = sorted(SIZE, key=lambda n: (-SIZE[n][2], n))
OUTER_BV = by_h[0:6]   # names[1..6]: the six tallest (boulevards), scale 0.70 .. 0.95
OUTER_ST = by_h[4:]    # names[5..]: the lower ones (streets), scale 0.55 .. 0.80


def rects():
    s = open(MAPDATA, encoding="utf-8").read()
    line = [l for l in s.split("\n") if l.lstrip().startswith("buildings = {")][0]
    seg = re.search(r"--\[\[C2B\]\](.*?)--\[\[C2E\]\]", line, re.S).group(1)
    out = []
    for m in re.finditer(r"\{(-?[\d.]+),(-?[\d.]+),(-?[\d.]+),(-?[\d.]+),(-?[\d.]+)\}", seg):
        out.append(tuple(float(v) for v in m.groups()))
    return out


def match(w, d, cands):
    """cands: [(proto, scale)] exact wishes -> the one whose footprint is nearest"""
    best = None
    for n, sc in cands:
        e = abs(SIZE[n][0] * sc - w) + abs(SIZE[n][1] * sc - d)
        if best is None or e < best[0]:
            best = (e, n, sc)
    return best


def classify(r):
    cx, cz, w, d, rot = r
    rad = math.hypot(cx - CX, cz - CZ)
    if abs(w - 88) < 0.2 and abs(d - 88) < 0.2 and rad < 1:
        return {"folder": "Spire", "kind": "lib"}
    if rad < 300 and ((abs(w - 58) < 0.2 and abs(d - 58) < 0.2) or (abs(w - 138) < 0.2 and abs(d - 40) < 0.2) or (abs(w - 40) < 0.2 and abs(d - 40) < 0.2)):
        return {"folder": "Core", "kind": "lib"}
    if abs(w - 118) < 0.2 and abs(d - 48) < 0.2 and rad < 420:
        return {"folder": "Market", "kind": "lib"}
    # the Pack: Lower (between the Halo and Shore Drive), Shore (just outside Shore Drive), else Outer
    if rad < 640:
        c = []
        for row in LOWER:
            for n, sc in row:
                for f in (1, 0.88, 0.76):
                    c.append((n, sc * f))
        e, n, sc = match(w, d, c)
        return {"folder": "Lower", "kind": "Pack", "design": n, "scale": round(sc, 4), "err": round(e, 2)}
    if rad < 800:
        c = [(n, sc * f) for n, sc in SHORE for f in (1, 0.85, 0.72)]
        e, n, sc = match(w, d, c)
        if e < 1.0:
            return {"folder": "Shore", "kind": "Pack", "design": n, "scale": round(sc, 4), "err": round(e, 2)}
    # Outer: a free scale; the design from the footprint's shape (w / d), the scale from its width
    opts = []
    for n in set(OUTER_BV + OUTER_ST):
        sc = w / SIZE[n][0]
        e = abs(SIZE[n][1] * sc - d)
        lo, hi = (0.55, 0.95)
        if e < 0.35 and lo - 0.005 <= sc <= hi + 0.005:
            opts.append((n, sc))
    opts.sort()
    scs = [sc for _, sc in opts]
    return {"folder": "Outer", "kind": "Pack", "designs": [n for n, _ in opts], "scale_lo": round(min(scs), 4) if scs else None,
            "scale_hi": round(max(scs), 4) if scs else None}


def main():
    rs = rects()
    rows = []
    for r in rs:
        c = classify(r)
        c.update({"x": r[0], "z": r[1], "w": r[2], "d": r[3], "rot": r[4]})
        rows.append(c)
    json.dump({"rows": rows, "size": SIZE, "outer_bv": OUTER_BV, "outer_st": OUTER_ST}, open(os.path.join(HERE, "buildings.json"), "w", encoding="utf-8"))
    print("footprints", len(rows))
    for f in ("Spire", "Core", "Market", "Lower", "Shore", "Outer"):
        sub = [r for r in rows if r["folder"] == f]
        print("==", f, len(sub))
        if f in ("Lower", "Shore"):
            under = [r for r in sub if r["scale"] < LEAST - 1e-6]
            print("   under x0.62:", len(under), " worst err", max(r["err"] for r in sub))
            for r in sorted(sub, key=lambda r: r["scale"]):
                door = SIZE[r["design"]][3]
                print("   %s x%.3f  %5.1f x %5.1f  door %s  at (%.0f, %.0f)" % (r["design"], r["scale"], r["w"], r["d"],
                      ("%.1f" % (door * r["scale"])) if door else "none", r["x"], r["z"]))
        if f == "Outer":
            none = [r for r in sub if not r["designs"]]
            sure_under = [r for r in sub if r["designs"] and r["scale_hi"] < LEAST - 1e-6]
            sure_ok = [r for r in sub if r["designs"] and r["scale_lo"] >= LEAST - 1e-6]
            maybe = [r for r in sub if r["designs"] and r not in sure_under and r not in sure_ok]
            print("   no design matched:", len(none), [(r["w"], r["d"]) for r in none][:8])
            print("   surely under x0.62: %d, surely at or over: %d, either (two designs share the shape): %d" % (len(sure_under), len(sure_ok), len(maybe)))
            hist = {}
            for r in sub:
                if r["designs"]:
                    k = "/".join(n[-2:] for n in r["designs"])
                    hist[k] = hist.get(k, 0) + 1
            print("   by design:", dict(sorted(hist.items())))
            lo = sorted(r["scale_lo"] for r in sub if r["designs"])
            print("   scale (low reading): min %.3f, median %.3f, max %.3f" % (lo[0], lo[len(lo) // 2], lo[-1]))


if __name__ == "__main__":
    main()
