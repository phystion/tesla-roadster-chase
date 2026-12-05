# tools/f2_proof_corners.py (contract F2, follow-up 2026-11-23): the corners where a road's edge barrier and a bay's /
# stop's slanted barrier end in each other. On the dump: for each, 73_road_fixes.lua's cornerFill (the same steps, in
# numpy), and what a car hugging either wall meets BEFORE (as dumped), with the OLD fix (the road piece's end flared:
# what the place got from the first two applies) and with the NEW fix (the notch filled): rays along each line toward
# its end face, from 3 studs out, at 0.15 .. 1.6 in from its traffic face and 1.6 .. 3.6 over its foot (73's
# exposure), and whether the end face they meet faces the line's real traffic (right-hand traffic: the traffic on a
# barrier's traffic side runs with the barrier on its right). Read only.
#   python -I tools/f2_proof_corners.py
import sys, os, json, math
import numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import f2_geom as G
import f2_slip as S
from f2_proof_lib import traffic_sign, flare_boxes

B = G.boxes(S.rows)
bars = [b for b in B if b.k == "barrier" or (b.k == "bay" and b.n == "Barrier")]
grid = {}
for b in bars:
    a0, a1 = b.ends()
    for t in np.linspace(0, 1, max(2, int(b.s[2] // 16) + 2)):
        q = a0 + (a1 - a0) * t
        grid.setdefault((int(q[0] // 32), int(q[2] // 32)), set()).add(id(b))
byid = {id(b): b for b in bars}


def near(q):
    out = set()
    cx, cz = int(q[0] // 32), int(q[2] // 32)
    for dx in (-1, 0, 1):
        for dz in (-1, 0, 1):
            out |= grid.get((cx + dx, cz + dz), set())
    return [byid[i] for i in out]


def inside(b, q, pad=0.1, ypad=None):
    lq = b.to_local(q)
    yp = pad if ypad is None else ypad
    return abs(lq[0]) <= b.s[0] / 2 + pad and abs(lq[1]) <= b.s[1] / 2 + yp and abs(lq[2]) <= b.s[2] / 2 + pad


def flat(v):
    return np.array([v[0], 0.0, v[2]])


def unit(v):
    n = np.linalg.norm(v)
    return v / n if n > 1e-9 else v


def cross2(a, b):
    return a[0] * b[2] - a[2] * b[0]


def end_of(b, sgn):
    return b.p + b.back * (sgn * b.s[2] / 2)


def ts_of(b):
    t = traffic_sign(b)
    if t != 0:
        return t
    # (73: a road surface 3 studs off one side only; here: the dump's decks, aprons and slip pieces)
    right = G.unit(G.flat(b.right))
    hits = {}
    for s in (1, -1):
        q = b.p + right * s * (b.s[0] / 2 + 3)
        hits[s] = any(abs(d.to_local(q)[0]) <= d.s[0] / 2 and abs(d.to_local(q)[2]) <= d.s[2] / 2
                      for d in B if d.k in ("deck", "slip") or (d.k == "bay" and d.n == "Apron"))
    if hits[1] and not hits[-1]:
        return 1
    if hits[-1] and not hits[1]:
        return -1
    return 0


def corner_fill(p, sgn, ts, q):
    """73's cornerFill on dumped boxes: (triangle at the top [3 x xyz], height) or None"""
    E = end_of(p, sgn)
    qEnd, qOut = None, None
    for qs in (-1, 1):
        Eq = end_of(q, qs)
        if inside(p, Eq, 0.1, 0.5) and np.linalg.norm(flat(Eq - E)) < p.s[0] + q.s[0]:
            qEnd, qOut = Eq, unit(flat(q.back * qs))
    if qEnd is None:
        return None
    pr, qr = unit(flat(p.right)), unit(flat(q.right))
    pOut = unit(flat(p.back * sgn))
    A = flat(E) + pr * (ts * p.s[0] / 2)
    c1, c2 = flat(qEnd) + qr * (q.s[0] / 2), flat(qEnd) - qr * (q.s[0] / 2)
    y = E[1]
    in1 = inside(p, np.array([c1[0], y, c1[2]]), 0.01, 0.5)
    in2 = inside(p, np.array([c2[0], y, c2[2]]), 0.01, 0.5)
    if in1 and not in2:
        Bq = c2
    elif in2 and not in1:
        Bq = c1
    else:
        return None
    if (Bq - flat(E)) @ (pr * ts) <= 0:
        return None
    cr = cross2(pr, qr)
    if abs(cr) < 0.05:
        return None
    t = cross2(flat(qEnd) - flat(E), qr) / cr
    if abs(t) > p.s[0] / 2 + 0.05:
        return None
    Cc = flat(E) + pr * t
    if abs((Cc - flat(qEnd)) @ qr) > q.s[0] / 2 + 0.05:
        return None
    if abs(cross2(Bq - A, Cc - A)) / 2 < 0.02:
        return None
    A = A - pOut * 0.03
    Bq = Bq - qOut * 0.03
    Cc = Cc - (pOut + qOut) * 0.03
    return [A, Bq, Cc], abs(cross2(Bq - A, Cc - A)) / 2


def ray_box(o, d, b):
    lo = b.to_local(o)
    ld = b.R.T @ d
    h = b.s / 2
    tmin, tmax, ax, sg = -1e18, 1e18, -1, 0
    for i in range(3):
        if abs(ld[i]) < 1e-12:
            if abs(lo[i]) > h[i]:
                return None
        else:
            t1, t2 = (-h[i] - lo[i]) / ld[i], (h[i] - lo[i]) / ld[i]
            s = -1 if t1 < t2 else 1
            if t1 > t2:
                t1, t2 = t2, t1
            if t1 > tmin:
                tmin, ax, sg = t1, i, s
            tmax = min(tmax, t2)
    if tmin > tmax or tmax < 0 or tmin < 0:
        return None
    return tmin, ax, sg


def ray_tri2d(o, d, tri):
    """first t >= 0 where the flat ray enters the flat triangle (None if it misses or starts inside)"""
    P = [np.array([v[0], v[2]]) for v in tri]
    oo, dd = np.array([o[0], o[2]]), np.array([d[0], d[2]])

    def inside2(q):
        s = [np.sign((P[(k + 1) % 3] - P[k])[0] * (q - P[k])[1] - (P[(k + 1) % 3] - P[k])[1] * (q - P[k])[0]) for k in range(3)]
        return all(x >= 0 for x in s) or all(x <= 0 for x in s)

    if inside2(oo):
        return None
    best = None
    for k in range(3):
        a, b = P[k], P[(k + 1) % 3]
        e = b - a
        den = dd[0] * e[1] - dd[1] * e[0]
        if abs(den) < 1e-12:
            continue
        w = a - oo
        t = (w[0] * e[1] - w[1] * e[0]) / den
        u = (w[0] * dd[1] - w[1] * dd[0]) / den
        if t >= 0 and 0 <= u <= 1 and (best is None or t < best):
            best = t
    return best


def heading_of(b, ts):
    """the real traffic's heading along b (right-hand traffic: the barrier on the traffic's right)"""
    nT = unit(flat(b.right)) * ts
    return unit(np.cross(nT, [0.0, 1.0, 0.0]))


def met(b, sgn, ts, solids, tris, ahead=3.0):
    """the deepest in-from-the-traffic-face position (0.15 .. 1.6) at which a ray along b's line toward its end face at sgn,
    from `ahead` out, hits that end face first (0 = none) -- 73's exposure, with triangle prisms among the solids"""
    d = b.back * (1 if sgn > 0 else -1)
    depth = 0.0
    bottom = -b.s[1] / 2
    for w in (0.15, 0.4, 0.8, 1.2, 1.6):
        x = ts * (b.s[0] / 2 - w)
        for hh in (1.6, 2.6, 3.6):
            if hh > b.s[1] - 0.1:
                continue
            o = b.to_world(np.array([x, bottom + hh, sgn * (b.s[2] / 2 + ahead)]))
            if any(inside(q, o, 0.0) for q in solids if q is not b):
                continue
            best, who = 1e18, None
            for q in solids:
                r = ray_box(o, -d, q)
                if r and r[0] < best:
                    best, who = r[0], (q, r)
            for t in tris:
                r = ray_tri2d(o, -d, t)
                if r is not None and r < best:
                    best, who = r, ("tri", None)
            if who and who[0] is b and best < ahead + 0.6 and who[1][1] == 2:
                depth = max(depth, w)
    return depth



def main():
    proof = json.load(open(os.path.join(G.DATA, "proof.json"), encoding="utf-8"))
    corners = [e for e in proof["ends"] if e["kind"] == "corner"]
    # (the short Eastway piece at (7641, 542) is among them: the place counted it "too short to flare")
    rows = []
    for e in corners:
        at = np.array(e["at"])
        H = Hs = None
        for b in bars:
            if b.f == e["f"]:
                for sgn in (-1, 1):
                    if np.linalg.norm(end_of(b, sgn) - at) < 0.1:
                        H, Hs = b, sgn
        if H is None:
            rows.append((e, "piece not found"))
            continue
        E = end_of(H, Hs)
        holders = [q for q in near(E) if q is not H and inside(q, E, 0.1)]
        Sq = next((q for q in holders if abs(float(unit(flat(H.back)) @ unit(flat(q.back)))) < math.cos(math.radians(20))), None)
        if Sq is None:
            rows.append((e, "no slanted holder"))
            continue
        Ss = next(s for s in (-1, 1) if inside(H, end_of(Sq, s), 0.1, 0.5)) if any(inside(H, end_of(Sq, s), 0.1, 0.5) for s in (-1, 1)) else None
        tsH = ts_of(H)
        tsS = ts_of(Sq)
        fill = corner_fill(H, Hs, tsH, Sq)
        if fill is None and Ss is not None and tsS != 0:
            fill = corner_fill(Sq, Ss, tsS, H)
        head = heading_of(H, tsH)
        outH = unit(flat(H.back * Hs))
        kind = "exit (the road's traffic comes at the corner)" if float(head @ outH) < 0 else "entry (the road's traffic leaves the corner)"
        solids0 = [q for q in near(E)]
        before_H = met(H, Hs, tsH, solids0, [])
        before_S = met(Sq, Ss, tsS, solids0, []) if Ss is not None and tsS != 0 else 0.0
        # the OLD fix: H's end flared (a trimmed copy + the turned piece), the original gone
        fb = flare_boxes(H, Hs, tsH)
        solids1 = [q for q in solids0 if q is not H] + [bx for bx, k in fb]
        old_S = met(Sq, Ss, tsS, solids1, []) if Ss is not None and tsS != 0 else 0.0
        # (does the slanted piece's end now stand free: inside none of the solids?)
        sEnd = end_of(Sq, Ss) if Ss is not None else None
        old_free = sEnd is not None and not any(inside(q, sEnd, 0.1) for q in solids1 if q is not Sq)
        # and whether its end face then faces the road's traffic (its outward normal against the heading)
        old_faces = sEnd is not None and float(unit(flat(Sq.back * Ss)) @ head) < 0
        # the NEW fix: everything as dumped + the fill prism
        tris = [fill[0]] if fill else []
        new_H = met(H, Hs, tsH, solids0, tris)
        new_S = met(Sq, Ss, tsS, solids0, tris) if Ss is not None and tsS != 0 else 0.0
        rows.append((e, dict(H=H, S=Sq, kind=kind, fill=fill, before=(before_H, before_S), old=(old_free, old_faces, old_S), new=(new_H, new_S))))

    print("CORNERS where a road's barrier and a bay's / stop's slanted barrier end in each other: %d" % len(rows))
    n_fill = n_entry = n_old_bad = n_new_bad = 0
    for e, r in rows:
        if isinstance(r, str):
            print("  %s.%s (%.0f, %.0f): %s" % (e["g"], e["f"], e["at"][0], e["at"][2], r))
            continue
        n_fill += r["fill"] is not None
        n_entry += r["kind"].startswith("entry")
        old_bad = r["old"][0] and r["old"][1]
        n_old_bad += old_bad
        n_new_bad += (r["new"][0] > 0.05 or r["new"][1] > 0.05)
        print("  %s.%s (%.0f, %.0f) with %s/%s: %s; fill %s; BEFORE the road end's face met to %.2f in, the slanted end's to %.2f; OLD FIX: the slanted end %s%s; NEW: faces met to %.2f / %.2f"
              % (e["g"], e["f"], e["at"][0], e["at"][2], r["S"].g, r["S"].f, r["kind"],
                 ("%.2f studs^2" % r["fill"][1]) if r["fill"] else "NONE",
                 r["before"][0], r["before"][1],
                 "stood free" if r["old"][0] else "stayed held",
                 (", its blunt face toward the road's traffic" if r["old"][1] else ", facing downstream") if r["old"][0] else "",
                 r["new"][0], r["new"][1]))
    print("filled: %d of %d; entry corners %d; the old fix left a slanted end free and blunt toward the traffic at %d; the new fix leaves an end face met at %d"
          % (n_fill, len(rows), n_entry, n_old_bad, n_new_bad))



if __name__ == "__main__":
    main()
