# tools/f2_proof_turns.py (contract F2, follow-up 2026-11-23): the dump's barrier pieces too short for a 16-stud flare at
# their one free end (the place's "3 too short to flare"): 73's new "turn" (the whole piece turned about its other end's
# inner corner, its free end min(2, len / 6) away from the traffic, 0.5 back past the pivot). Checks on the dump: the
# joint at the pivot end stays inside the turned piece; a ray along the old line toward the old end (73's exposure, from
# 12 out) meets no end face; the turn's slope. Read only.
#   python -I tools/f2_proof_turns.py
import sys, os, math
import numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import f2_geom as G
import f2_slip as S
from f2_proof_lib import traffic_sign, _box
from f2_proof_corners import bars, near, inside, end_of, ray_box, unit, flat

CASES = [("Bayline", (3334.86, 344.75)), ("ZHarborLine", (-11064.55, -888.58))]


def turned(p, sgn, ts):
    L = p.s[2]
    zf = sgn * L / 2
    inner = ts * p.s[0] / 2
    off = min(2.0, L / 6)
    a = np.array([inner, 0.0, -zf])
    b = np.array([inner - ts * off, 0.0, zf])
    u = unit(b - a)
    a = a - u * 0.5
    l = b - a
    n = np.linalg.norm(l)
    u = l / n
    m = np.array([-u[2], 0.0, u[0]])
    if m[0] * -ts < 0:
        m = -m
    c = (a + b) / 2 + m * (p.s[0] / 2)
    # the box's frame in p's local frame: z along u, x along m (sign free), y up
    zax = u
    xax = np.cross([0.0, 1.0, 0.0], zax)
    xax = xax / np.linalg.norm(xax)
    R_local = np.column_stack([xax, [0.0, 1.0, 0.0], zax])
    R = p.R @ R_local
    pos = p.to_world(c)
    return _box(pos, R, np.array([p.s[0], p.s[1], n + 0.1])), off


for name, at in CASES:
    at = np.array([at[0], 0, at[1]])
    p = sgn = None
    for b in bars:
        if b.f == name:
            for s in (-1, 1):
                E = end_of(b, s)
                if np.linalg.norm(flat(E - at)) < 0.1:
                    p, sgn = b, s
    if p is None:
        print("%s: not found" % name)
        continue
    ts = traffic_sign(p)
    box, off = turned(p, sgn, ts)
    # the joint partner at the other end: its end inside p; is it inside the turned box too?
    Eo = end_of(p, -sgn)
    partners = [q for q in near(Eo) if q is not p and any(inside(p, end_of(q, s), 0.1) and np.linalg.norm(end_of(q, s) - Eo) < 3 for s in (-1, 1))]
    held = []
    for q in partners:
        for s in (-1, 1):
            Eq = end_of(q, s)
            if inside(p, Eq, 0.1) and np.linalg.norm(Eq - Eo) < 3:
                held.append((q.f, inside(box, Eq, 0.1)))
    # rays along the old line toward the old end, from 12 out (73's exposure), against the turned piece + its neighbours
    d = p.back * (1 if sgn > 0 else -1)
    solids = [q for q in near(end_of(p, sgn)) if q is not p] + [box]
    hits_face = 0
    for w in (0.15, 0.4, 0.8, 1.2, 1.6):
        x = ts * (p.s[0] / 2 - w)
        for hh in (1.6, 2.6, 3.6):
            o = p.to_world(np.array([x, -p.s[1] / 2 + hh, sgn * (p.s[2] / 2 + 12)]))
            best, who = 1e18, None
            for q in solids:
                r = ray_box(o, -d, q)
                if r and r[0] < best:
                    best, who = r[0], (q, r)
            # an END face of the turned piece met head on (its local z axis)?
            if who and who[0] is box and who[1][1] == 2:
                hits_face += 1
    slope = off / p.s[2]
    print("%s piece %.2f long, its free end at (%.1f, %.1f): turned %.2f away over %.2f (1 in %.1f); the joint partner's end inside the turned piece: %s; rays along the old line meeting an end face: %d"
          % (name, p.s[2], at[0], at[2], off, p.s[2], 1 / slope, ", ".join("%s %s" % (f, "yes" if ok else "NO") for f, ok in held) or "-", hits_face))
