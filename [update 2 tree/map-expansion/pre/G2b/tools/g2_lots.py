# Contract G2: free lots beside the side roads (offline, read only). For each side road, every STEP studs along it and
# on each side: a rectangle `along` x `deep` whose near edge stands `gap` off the deck's edge; reports the clear ones
# (tools/g2_conflicts.py: decks, places, obstacles, banks / stores, quest people, cities, re-laid districts, shore), with
# the ground's rise inside and the groves' trees / rocks inside, the FLATTEST first per land.
#   python -I tools/g2_lots.py <along> <deep> [gap] [land|road ...]
import sys, os, math
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from g2_conflicts import Conflicts

K = Conflicts()
w = K.w
ALONG = float(sys.argv[1]) if len(sys.argv) > 1 else 400
DEEP = float(sys.argv[2]) if len(sys.argv) > 2 else 300
GAP = float(sys.argv[3]) if len(sys.argv) > 3 else 24
ONLY = set(sys.argv[4:])
STEP = 50


def check_rect(cx, cz, ux, uz, along, deep):
    nx, nz = -uz, ux
    hx, hz = along / 2, deep / 2
    hs = []
    k = 9
    for i in range(k):
        for j in range(k):
            a = -hx + 2 * hx * i / (k - 1)
            b = -hz + 2 * hz * j / (k - 1)
            x, z = cx + ux * a + nx * b, cz + uz * a + nz * b
            why = K.point(x, z)
            if why:
                return None, why
            hs.append(w.ground(x, z))
    inside = lambda x, z: abs((x - cx) * ux + (z - cz) * uz) <= hx and abs((x - cx) * nx + (z - cz) * nz) <= hz
    tr, rk = K.trees_in(inside)
    return (min(hs), max(hs), len(tr), len(rk)), None


rows = []
for rd in w.rural["roads"]:
    if ONLY and rd["name"] not in ONLY and rd["region"] not in ONLY:
        continue
    pts = rd["pts"]
    acc = 0.0
    for i in range(len(pts) - 1):
        ax, ay, az = pts[i]
        bx, by, bz = pts[i + 1]
        L = math.hypot(bx - ax, bz - az)
        if L < 1e-6:
            continue
        ux, uz = (bx - ax) / L, (bz - az) / L
        t = (STEP - acc) % STEP
        while t <= L:
            x, z = ax + ux * t, az + uz * t
            y = ay + (by - ay) * t / L
            for side in (-1, 1):
                nx, nz = -uz * side, ux * side
                off = 14 + GAP + DEEP / 2
                cx, cz = x + nx * off, z + nz * off
                res, why = check_rect(cx, cz, ux * side, uz * side, ALONG, DEEP)
                if res:
                    rows.append((rd["region"], rd["name"], round(x), round(z), side, round(cx), round(cz), round(y, 1), res))
            t += STEP
        acc = (acc + L) % STEP
by_land = {}
for r in rows:
    by_land.setdefault(r[0], []).append(r)
for land, lst in sorted(by_land.items()):
    lst.sort(key=lambda r: (r[8][1] - r[8][0], r[8][2]))
    print("== %s: %d clear lots of %d x %d" % (land, len(lst), ALONG, DEEP))
    shown = []
    for r in lst:
        if any(math.hypot(r[5] - s[5], r[6] - s[6]) < 600 for s in shown):
            continue
        shown.append(r)
        print("  %-15s side %+d at (%6d, %6d) lot (%6d, %6d) road y %5.1f  ground %5.1f..%5.1f  trees %d rocks %d" % (
            r[1], r[4], r[2], r[3], r[5], r[6], r[7], r[8][0], r[8][1], r[8][2], r[8][3]))
        if len(shown) >= 14:
            break
