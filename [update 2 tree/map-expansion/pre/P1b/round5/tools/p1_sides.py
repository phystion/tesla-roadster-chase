# P1 (walking people in every city), 2026-11-24. PEDS EVERYWHERE 2026-11-24.
# Step 1 of the sidewalk-width tool: for every street edge (not a highway) and each side of it, where the measured
# sidewalk parts are. Every STEP studs along the edge a flat ray goes out square from the centre line on that side; the
# parts it passes through are clipped analytically (each footprint a rectangle); the run of sidewalk that starts at the
# kerb (within KERB_IN .. KERB_OUT of the road's half width) gives the kerb offset and the outer edge there.
# Samples within the junction mouth (the other roads' half width + MOUTH of a 3+ way node) are left out of the width
# (sidewalks stop short of junctions), but counted apart.
# Writes tools/p1_data/sides.json: per edge side { samples, covered, inner, outer, kerb tops }.
#   python -I p1_sides.py
import json
import math
import os
import sys
from collections import defaultdict

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import p1_geom

HERE = os.path.dirname(os.path.abspath(__file__))
STEP = 4.0
KERB_IN, KERB_OUT = -2.0, 6.0  # the run must start within hw + these
REACH = 40.0  # studs past the half width a ray looks
MOUTH = 6.0
GAP = 0.6  # gaps up to this inside a run are joined (seams between pieces)


def clip(f, px, pz, dx, dz, t0, t1):
    # the part [a, b] of the ray p + d t (t in [t0, t1]) inside footprint f, or None (Liang-Barsky in its local frame)
    lx, lz = px - f.cx, pz - f.cz
    a0, a1 = lx * f.ax + lz * f.az, dx * f.ax + dz * f.az
    b0, b1 = lx * f.bx + lz * f.bz, dx * f.bx + dz * f.bz
    lo, hi = t0, t1
    for c, k, h in ((a0, a1, f.ha), (b0, b1, f.hb)):
        if abs(k) < 1e-12:
            if c < -h or c > h:
                return None
        else:
            u0, u1 = (-h - c) / k, (h - c) / k
            if u0 > u1:
                u0, u1 = u1, u0
            lo, hi = max(lo, u0), min(hi, u1)
    if lo > hi:
        return None
    return lo, hi


def runs_on_ray(idx, px, pz, dx, dz, t0, t1, city_only=True):
    mx, mz = px + dx * (t0 + t1) / 2, pz + dz * (t0 + t1) / 2
    ivs = []
    for f in idx.near(mx, mz, (t1 - t0) / 2 + 2):
        if city_only and f.city is None:
            continue
        r = clip(f, px, pz, dx, dz, t0, t1)
        if r:
            ivs.append((r[0], r[1], f))
    ivs.sort(key=lambda v: v[0])
    runs = []
    for a, b, f in ivs:
        if runs and a <= runs[-1][1] + GAP:
            runs[-1][1] = max(runs[-1][1], b)
            runs[-1][2].append(f)
        else:
            runs.append([a, b, [f]])
    return runs


def main():
    net = p1_geom.load_net()
    nodes = net["nodes"]
    foots = p1_geom.load_foots()
    idx = p1_geom.Index([f for f in foots if f.city])
    adj = defaultdict(list)
    for e in net["edges"]:
        adj[e["a"]].append(e)
        adj[e["b"]].append(e)
    out = {}
    nE = 0
    for e in net["edges"]:
        if e["kind"] == "highway":
            continue
        A, B = nodes[e["a"]], nodes[e["b"]]
        dx, dz = B[0] - A[0], B[2] - A[2]
        L = math.hypot(dx, dz)
        if L < 1e-6:
            continue
        ux, uz = dx / L, dz / L
        nx, nz = -uz, ux  # Peds' left(u)
        hw = e["width"] / 2
        # quick reject: no city part near the edge
        if not idx.near((A[0] + B[0]) / 2, (A[2] + B[2]) / 2, L / 2 + hw + REACH):
            continue
        # the junction mouths at each end
        def mouth(nm, other):
            if len(adj[nm]) < 3:
                return 0.0
            return max(x["width"] / 2 for x in adj[nm] if x is not e) + MOUTH
        m0, m1 = mouth(e["a"], e["b"]), mouth(e["b"], e["a"])
        climb = None
        if abs(B[1] - A[1]) > 1e-6:
            climb = (ux, uz) if B[1] > A[1] else (-ux, -uz)
        n = max(2, int(L // STEP))
        res = {}
        for side, sg in (("L", 1), ("R", -1)):
            samples = []
            for i in range(n + 1):
                s = L * i / n
                px, pz = A[0] + ux * s, A[2] + uz * s
                ry = A[1] + (B[1] - A[1]) * s / L + net["ROAD_TOP"]
                mouthy = s < m0 or s > L - m1
                runs = runs_on_ray(idx, px, pz, nx * sg, nz * sg, hw + KERB_IN, hw + REACH)
                hit = None
                for a, b, fs in runs:
                    if a <= hw + KERB_OUT:
                        hit = (a, b, fs)
                        break
                if hit:
                    a, b, fs = hit
                    mid = (a + b) / 2
                    qx, qz = px + nx * sg * mid, pz + nz * sg * mid
                    best, bf = math.inf, None
                    for f in fs:
                        d = f.dist(qx, qz)
                        if d < best:
                            best, bf = d, f
                    top = bf.top_at(qx, qz, climb) if bf else None
                    samples.append([round(s, 2), 1 if mouthy else 0, round(a, 3), round(b, 3), round(top - ry, 3) if top is not None else None, bf.city if bf else None])
                else:
                    samples.append([round(s, 2), 1 if mouthy else 0, None, None, None, None])
            res[side] = samples
        out[str(e["index"])] = {"road": e["road"], "a": e["a"], "b": e["b"], "len": round(L, 2), "hw": hw, "kind": e["kind"], "m0": m0, "m1": m1, "sides": res}
        nE += 1
    with open(os.path.join(HERE, "p1_data", "sides.json"), "w", encoding="utf-8") as f:
        json.dump(out, f)
    print("edges measured", nE)


if __name__ == "__main__":
    main()
