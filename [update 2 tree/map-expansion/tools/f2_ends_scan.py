# tools/f2_ends_scan.py (contract F2, first look): every barrier piece's two ends, which are free (no other barrier box
# holds them), and how each free end relates to the nearest other free end: joined (one line: within 1 stud, under 20
# degrees, lateral offset under 0.3), a step, a gap (under 14), or alone. Read only; prints a summary and a list.
import sys, os, math, collections
import numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import f2_geom as G

rows = G.load_dump()
B = G.boxes(rows)
bars = [b for b in B if b.k in ("barrier", "nose") or (b.k == "bay" and b.n in ("Barrier",))]


def inside(b, q, pad=0.05):
    lq = b.to_local(q)
    return abs(lq[0]) <= b.s[0] / 2 + pad and abs(lq[1]) <= b.s[1] / 2 + pad and abs(lq[2]) <= b.s[2] / 2 + pad


cell = 64.0
grid = collections.defaultdict(list)
for i, b in enumerate(bars):
    a0, a1 = b.ends()
    lo = np.minimum(a0, a1) - 3
    hi = np.maximum(a0, a1) + 3
    for cx in range(int(math.floor(lo[0] / cell)), int(math.floor(hi[0] / cell)) + 1):
        for cz in range(int(math.floor(lo[2] / cell)), int(math.floor(hi[2] / cell)) + 1):
            grid[(cx, cz)].append(i)


def near(q, r=0):
    out = set()
    for dx in (-1, 0, 1):
        for dz in (-1, 0, 1):
            out |= set(grid.get((int(math.floor(q[0] / cell)) + dx, int(math.floor(q[2] / cell)) + dz), []))
    return out


free = []
for i, b in enumerate(bars):
    d, h = b.long_axis()
    for sgn in (-1, 1):
        q = b.p + d * h * sgn
        held = any(j != i and inside(bars[j], q, 0.1) for j in near(q))
        if not held:
            free.append(dict(i=i, sgn=sgn, q=q, d=d * sgn))  # d: the outward direction of the end (along the piece)
print("barrier-like pieces:", len(bars), " free ends:", len(free))
fe = np.array([[f["q"][0], f["q"][2]] for f in free])
cls = collections.Counter()
for k, f in enumerate(free):
    dd = np.hypot(fe[:, 0] - f["q"][0], fe[:, 1] - f["q"][2])
    dd[k] = 1e9
    best = None
    for m in np.argsort(dd)[:4]:
        if free[m]["i"] != f["i"]:
            best = int(m)
            break
    f["partner"] = best
    f["dist"] = float(dd[best]) if best is not None else 1e9
    if best is not None and f["dist"] < 14:
        g = free[best]
        a, b = bars[f["i"]], bars[g["i"]]
        da, _ = a.long_axis()
        db, _ = b.long_axis()
        ang = math.degrees(math.acos(min(1, abs(float(da @ db)))))
        # lateral offset: the partner's end from this piece's centre line
        rel = G.flat(g["q"] - f["q"])
        lat = abs(float(rel @ np.array([-da[2], 0, da[0]])))
        along = float(rel @ (f["d"]))
        f.update(ang=ang, lat=lat, along=along)
        if f["dist"] < 1.0 and ang < 20 and lat < 0.3:
            c = "joined"
        elif ang < 20 and lat >= 0.3 and abs(along) < 14:
            c = "step"
        elif along > 0.5:
            c = "gap"
        else:
            c = "overlap/other"
    else:
        c = "alone"
    f["cls"] = c
    cls[c] += 1
print(dict(cls))
for c in ("step", "gap", "overlap/other"):
    lst = [f for f in free if f["cls"] == c]
    byf = collections.Counter(bars[f["i"]].f for f in lst)
    print("\n==", c, len(lst), byf.most_common(40))
    for f in sorted(lst, key=lambda f: (bars[f["i"]].f, f["q"][0]))[:200]:
        b = bars[f["i"]]
        print("  %-18s %-10s q=(%9.1f %6.1f %9.1f) dist %.2f along %.2f lat %.2f ang %.1f partner %s" % (
            b.f, b.n, f["q"][0], f["q"][1], f["q"][2], f["dist"], f["along"], f["lat"], f["ang"], bars[free[f["partner"]]["i"]].f))
lst = [f for f in free if f["cls"] == "alone"]
print("\n== alone", len(lst), collections.Counter(bars[f["i"]].f for f in lst).most_common(70))
