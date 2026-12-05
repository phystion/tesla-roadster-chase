# f5_design_lib.py (F5, 2026-11-24): the pieces as they would stand after the proposed fix, as profiles for f5_geom
# (kicker out, launch plate in its place, landing filled / lengthened). Used by f5_design.py and f5_try.py.
import os, sys, math
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import f5_geom as g

U = g.load_units()


def ground(y, cx, cz):
    return g.Solid({"n": "Ground", "k": "Block", "cf": [cx, y - 1, cz, 1, 0, 0, 0, 1, 0, 0, 0, 1], "s": [4000, 2, 4000], "cc": True})


def wedge_up(name, line, s0, s1, h, y_base, half=22):
    """a solid wedge rising along the line from (s0, y_base) to (s1, y_base + h)"""
    sm = (s0 + s1) / 2
    x, z = line.at(sm)
    d = line.d
    X = (d[1], 0.0, -d[0])
    Z = (d[0], 0.0, d[1])  # the wedge's +Z (its high edge) along the travel
    cf = [x, y_base + h / 2, z, X[0], 0.0, Z[0], X[1], 1.0, Z[1], X[2], 0.0, Z[2]]
    return g.Solid({"n": name, "k": "WedgePart", "cf": cf, "s": [2 * half, h, s1 - s0], "cc": True})


def rings_of(unit, line):
    acc = {}
    for p in U[unit]["parts"]:
        if p["n"] == "Ring" and p.get("p"):
            acc.setdefault(p["p"], []).append(p["cf"][:3])
    out = []
    for k, pts in acc.items():
        x = sum(q[0] for q in pts) / len(pts)
        y = sum(q[1] for q in pts) / len(pts)
        z = sum(q[2] for q in pts) / len(pts)
        s, t = line.st(x, z)
        out.append((round(s, 1), round(y, 1), k))
    return sorted(out)


def wedge_down(name, line, s0, s1, h, y_base, half=22):
    """a solid wedge falling along the line from (s0, y_base + h) to (s1, y_base)"""
    sm = (s0 + s1) / 2
    x, z = line.at(sm)
    d = line.d
    X = (-d[1], 0.0, d[0])
    Z = (-d[0], 0.0, -d[1])  # the wedge's +Z (its high edge) against the travel
    cf = [x, y_base + h / 2, z, X[0], 0.0, Z[0], X[1], 1.0, Z[1], X[2], 0.0, Z[2]]
    return g.Solid({"n": name, "k": "WedgePart", "cf": cf, "s": [2 * half, h, s1 - s0], "cc": True})


LONG_LANDING = 140.0  # proposed: the bays' landing from its high edge (16.6) down to the apron over this many studs (6.6 deg)


def bay_profile(bay, back_deg=12.0, long_landing=None):
    k = [g.Solid(p) for p in U[bay]["parts"] if p["n"] == "Kicker"][0]
    lk = k.look()
    line = g.Line(k.c[0], k.c[2], lk[0], lk[2])
    land = [g.Solid(p) for p in U[bay]["parts"] if p["n"] == "MegaLanding"][0]
    sl, _ = line.st(land.c[0], land.c[2])
    s_hi_edge, s_lo_end = sl - 40.0, sl + 40.0
    skip = ("Kicker", "MegaLanding") if long_landing else ("Kicker",)
    sol = g.solids_of(U, [bay], skip_names=skip) + [ground(0.37, k.c[0], k.c[2])]
    if long_landing:
        s_lo_end = s_hi_edge + long_landing
        sol.append(wedge_down("MegaLanding", line, s_hi_edge, s_lo_end, 16.6 - 0.37, 0.37, half=22))
    if back_deg:
        h = 16.2
        sol.append(wedge_up("LandingBack", line, s_hi_edge - h / math.tan(math.radians(back_deg)), s_hi_edge, h, 0.37, half=21))
    prof = g.Profile(sol, line, -60, 470, 0.5, (-2.5, 0, 2.5))
    return prof, (round(s_hi_edge, 1), round(s_lo_end, 1))


def ring_misses(path, rings, tol=8.5):
    miss = 0
    for (rs, ry, rn) in rings:
        y = None
        for (a0, b0), (a1, b1) in zip(path, path[1:]):
            if (a0 - rs) * (a1 - rs) <= 0 and a1 != a0:
                y = b0 + (b1 - b0) * (rs - a0) / (a1 - a0)
                break
        if y is None or abs(y + g.CHASSIS_Y - ry) > tol:
            miss += 1
    return miss
