r"""tools/z2_piers.py (contract Z2, 2026-11-22): where 40_roads.lua would stand the Skyway's piers for a range of
`pierStep`s (its own rule: every step along the deck's 3D arc where the deck's underside is over 4 above the ground; none
where its ray from the deck down meets a road first), and which steps keep every pier (6 x 6) and its cap (30 across,
7 along) off every sidewalk and off every other deck.

    python -I tools/z2_piers.py <new layout.json> [step0 step1 by]
"""
import json
import math
import sys

LAY = json.load(open(sys.argv[1]))
s0, s1, by = (float(v) for v in sys.argv[2:5]) if len(sys.argv) > 4 else (60.0, 84.0, 0.5)
TOP, THICK, GROUND = 0.4, 2.0, -0.2


def inside(poly, x, z):
    sgn = 0
    for i in range(len(poly)):
        ax, az = poly[i]
        bx, bz = poly[(i + 1) % len(poly)]
        c = (bx - ax) * (z - az) - (bz - az) * (x - ax)
        if abs(c) < 1e-9:
            continue
        if sgn == 0:
            sgn = 1 if c > 0 else -1
        elif (c > 0) != (sgn > 0):
            return False
    return True


def sq(x, z, ux, uz, w, d):
    nx, nz = uz, -ux
    return [(x + ux * w / 2 + nx * d / 2, z + uz * w / 2 + nz * d / 2), (x - ux * w / 2 + nx * d / 2, z - uz * w / 2 + nz * d / 2),
            (x - ux * w / 2 - nx * d / 2, z - uz * w / 2 - nz * d / 2), (x + ux * w / 2 - nx * d / 2, z + uz * w / 2 - nz * d / 2)]


def sep(p, q):
    """True when two convex polygons are apart (separating axis)"""
    for poly in (p, q):
        for i in range(len(poly)):
            ax, az = poly[i]
            bx, bz = poly[(i + 1) % len(poly)]
            nx, nz = -(bz - az), bx - ax
            pa = [nx * x + nz * z for x, z in p]
            qa = [nx * x + nz * z for x, z in q]
            if max(pa) <= min(qa) + 1e-6 or max(qa) <= min(pa) + 1e-6:
                return True
    return False


sky = next(c for c in LAY["chains"] if c["name"] == "JSkyway")
pts = sky["pts"]
arc = [0.0]
for i in range(1, len(pts)):
    arc.append(arc[-1] + math.dist(pts[i], pts[i - 1]))
decks = []
for c in LAY["chains"]:
    if c["name"] == "JSkyway" or not any(-1400 < p[0] < 2400 and -8700 < p[2] < -2900 for p in c["pts"]):
        continue
    w = c["width"]
    P = c["pts"]
    for i in range(len(P) - 1):
        dx, dz = P[i + 1][0] - P[i][0], P[i + 1][2] - P[i][2]
        L = math.hypot(dx, dz)
        if L < 0.05:
            continue
        decks.append((c["name"], sq((P[i][0] + P[i + 1][0]) / 2, (P[i][2] + P[i + 1][2]) / 2, dx / L, dz / L, L, w)))
walks = [[(w["x0"], w["z0"]), (w["x1"], w["z0"]), (w["x1"], w["z1"]), (w["x0"], w["z1"])] for w in LAY["walks"]]
results = []
step = s0
while step <= s1 + 1e-9:
    piers, onWalk, onDeck = [], [], []
    k = 1
    while k * step < arc[-1]:
        s = k * step
        for i in range(1, len(pts)):
            if s <= arc[i]:
                t = (s - arc[i - 1]) / (arc[i] - arc[i - 1])
                p = [pts[i - 1][j] + (pts[i][j] - pts[i - 1][j]) * t for j in range(3)]
                under = p[1] + TOP - THICK
                dx, dz = pts[i][0] - pts[i - 1][0], pts[i][2] - pts[i - 1][2]
                L = math.hypot(dx, dz)
                ux, uz = dx / L, dz / L
                if under - GROUND > 4 and not any(inside(d, p[0], p[2]) for _, d in decks):
                    pier = sq(p[0], p[2], ux, uz, 6, 6)
                    cap = sq(p[0], p[2], ux, uz, 7, 30)
                    piers.append((p[0], p[2]))
                    for name, d in decks:
                        if not sep(pier, d):
                            onDeck.append("%s at (%.0f, %.0f)" % (name, p[0], p[2]))
                    for wk in walks:
                        if not sep(pier, wk):
                            onWalk.append("(%.0f, %.0f)" % (p[0], p[2]))
                break
        k += 1
    results.append((step, len(piers), onWalk, onDeck))
    step += by
best = [r for r in results if not r[2] and not r[3]]
for step, n, w, d in results:
    print("pierStep %5.1f: %2d piers; on a sidewalk %d %s; touching another deck %d %s" % (step, n, len(w), " ".join(w[:4]), len(d), " ".join(d[:3])))
print("steps with no pier on a sidewalk or another deck: " + (", ".join("%.1f" % r[0] for r in best) if best else "none"))
