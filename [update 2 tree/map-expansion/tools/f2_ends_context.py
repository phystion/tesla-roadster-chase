# tools/f2_ends_context.py (contract F2, a look): every free barrier end of the dump with what stands round it: a slip
# join's lanes, a stunt bay / stop / road stunt, or other. Read only.
import sys, os, math, collections
import numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import f2_geom as G

rows = G.load_dump()
net = G.load_net()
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


def near(q):
    out = set()
    for dx in (-1, 0, 1):
        for dz in (-1, 0, 1):
            out |= set(grid.get((int(math.floor(q[0] / cell)) + dx, int(math.floor(q[2] / cell)) + dz), []))
    return out


slipPts = []
for c in net["curves"]:
    for p in c["pts"]:
        slipPts.append((p[0], p[2]))
slipPts = np.array(slipPts)
bayParts = [b for b in B if b.k == "bay"]
bayPts = np.array([[b.p[0], b.p[2]] for b in bayParts])
J = np.array([[s["J"][0], s["J"][2]] for s in net["sides"]])
free = []
for i, b in enumerate(bars):
    d, h = b.long_axis()
    for sgn in (-1, 1):
        q = b.p + d * h * sgn
        if not any(j != i and inside(bars[j], q, 0.1) for j in near(q)):
            free.append((i, q))
ctx = collections.Counter()
other = []
for i, q in free:
    b = bars[i]
    ds = np.min(np.hypot(slipPts[:, 0] - q[0], slipPts[:, 1] - q[2]))
    dj = np.min(np.hypot(J[:, 0] - q[0], J[:, 1] - q[2]))
    db = np.min(np.hypot(bayPts[:, 0] - q[0], bayPts[:, 1] - q[2]))
    if b.k == "nose" or dj < 60 or ds < 16:
        c = "slip"
    elif db < 40 or b.k == "bay":
        c = "bay/stop/stunt"
    else:
        c = "other"
        other.append((b.f, b.g, q))
    ctx[c] += 1
print("free ends", len(free), dict(ctx))
oc = collections.Counter((f, g) for f, g, _ in other)
print("other by folder:", oc.most_common())
for f, g, q in sorted(other, key=lambda x: (x[0], x[2][0])):
    print("  %-20s %-10s (%9.1f %6.1f %9.1f)" % (f, g, q[0], q[1], q[2]))
