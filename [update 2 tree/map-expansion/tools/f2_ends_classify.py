# tools/f2_ends_classify.py (contract F2, a look): every barrier end of the dump sorted into what F2 does with it:
#   slip-interior   the piece lies between a slip join's two lanes (the staged slip builder drops it)
#   slip-opening    the end borders a slip lane's corridor (the staged slip builder flares it)
#   held            the end lies inside another barrier's box (a joint; lateral steps checked separately)
#   joint           another piece's end is within 2.5 (a corner or a kink: its lip on the traffic side measured)
#   gap             another free end within 14 along the line, floor between
#   open            nothing within 14, floor continues past the end on the traffic side
#   closed          nothing within 14, no floor past the end
# Read only; prints counts and the non-slip ends.
import sys, os, math, collections
import numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import f2_geom as G
import f2_slip as S
from f2_floor import Floor

rows = S.rows
B = G.boxes(rows)
bars = [b for b in B if b.k in ("barrier", "nose") or (b.k == "bay" and b.n == "Barrier")]
floor = Floor(S.net, rows)


def inside(b, q, pad=0.05):
    lq = b.to_local(q)
    return abs(lq[0]) <= b.s[0] / 2 + pad and abs(lq[1]) <= b.s[1] / 2 + pad and abs(lq[2]) <= b.s[2] / 2 + pad


cell = 64.0
grid = collections.defaultdict(list)
for i, b in enumerate(bars):
    a0, a1 = b.ends()
    lo = np.minimum(a0, a1) - 16
    hi = np.maximum(a0, a1) + 16
    for cx in range(int(math.floor(lo[0] / cell)), int(math.floor(hi[0] / cell)) + 1):
        for cz in range(int(math.floor(lo[2] / cell)), int(math.floor(hi[2] / cell)) + 1):
            grid[(cx, cz)].append(i)


def near(q):
    return grid.get((int(math.floor(q[0] / cell)), int(math.floor(q[2] / cell))), [])


ends = []
for i, b in enumerate(bars):
    d, h = b.long_axis()
    n = G.unit(np.cross(d, [0, 1, 0]))  # horizontal normal (one side)
    deck = b.p[1] - 1.1
    mid = b.p
    sides = []
    for sg in (1, -1):
        q = mid + n * sg * (b.s[0] / 2 + 3)
        f = floor.probe(q[0], q[2], deck, 1.6)
        sides.append(f is not None)
    tside = 1 if sides[0] and not sides[1] else -1 if sides[1] and not sides[0] else 0
    for sgn in (-1, 1):
        q = b.p + d * h * sgn
        rec = dict(i=i, b=b, q=q, d=d * sgn, n=n, tside=tside, deck=deck)
        if b.k == "nose":
            rec["cls"] = "slip-nose"
        elif S.interior_of(b.p[0], b.p[2]):
            rec["cls"] = "slip-interior"
        elif S.in_corridor(q + d * sgn * 1.0, S.CORRIDOR_PAD + b.s[0] / 2):
            rec["cls"] = "slip-opening"
        elif any(j != i and inside(bars[j], q, 0.1) for j in near(q)):
            rec["cls"] = "held"
        else:
            rec["cls"] = None
        ends.append(rec)
free = [e for e in ends if e["cls"] is None]
fq = np.array([[e["q"][0], e["q"][2]] for e in free]) if free else np.zeros((0, 2))
for k, e in enumerate(free):
    dd = np.hypot(fq[:, 0] - e["q"][0], fq[:, 1] - e["q"][2])
    dd[k] = 1e9
    order = np.argsort(dd)
    part = None
    for m in order[:4]:
        if free[m]["i"] != e["i"]:
            part = int(m)
            break
    dist = float(dd[part]) if part is not None else 1e9
    e["partner"], e["dist"] = part, dist
    if dist < 2.5:
        e["cls"] = "joint"
        continue
    # beyond the end, on the traffic side (both sides when unknown), a car's width in
    found = False
    for sg in ([e["tside"]] if e["tside"] != 0 else [1, -1]):
        for along in (3, 6):
            q = e["q"] + e["d"] * along + e["n"] * sg * (e["b"].s[0] / 2 + 1.5)
            if floor.probe(q[0], q[2], e["deck"], 1.6):
                found = True
    if part is not None and dist < 14:
        g = free[part]
        rel = G.flat(g["q"] - e["q"])
        e["cls"] = "gap" if float(rel @ G.flat(e["d"])) > 0.5 else "joint-far"
    else:
        e["cls"] = "open" if found else "closed"
cnt = collections.Counter(e["cls"] for e in ends)
print("ends:", len(ends), dict(cnt))
for c in ("joint", "joint-far", "gap", "open", "closed"):
    lst = [e for e in ends if e["cls"] == c]
    print("\n==", c, len(lst), collections.Counter(e["b"].f for e in lst).most_common(40))
    if c in ("gap", "open", "joint-far"):
        for e in sorted(lst, key=lambda e: (e["b"].f, e["q"][0])):
            print("   %-18s %-8s (%9.1f %6.1f %9.1f) tside %d dist %.1f" % (e["b"].f, e["b"].n, e["q"][0], e["q"][1], e["q"][2], e["tside"], e["dist"]))
