"""Variant B: the roof panel over the cabin turned from paint into glass (numpy only).

The panel is the box P = { |x| <= X_CUT, z <= Z_CUT, y >= Y_MIN } (game frame). Every Paint triangle is cut by P's planes
(Sutherland-Hodgman, a triangle against half-spaces): its pieces outside P stay Paint, its pieces inside P go to the glass
roof when they are part of the outside surface (seen from outside: the roof's skin and the exposed fronts of its stepped
chevron panels), and are dropped otherwise (the inner skin 0.18 under the skin, the walls between the panels).
A new corner on a cut gets its parent triangle's normal by barycentric weights, so a piece shades as its parent did.
Triangles that do not meet P are kept exactly (same corners, same normals). Every piece records its parent's index.

The roof is a slab of panels (two halves meeting on the middle line, each a row of stepped chevron panels, an outer skin
0.17 .. 0.18 over an inner skin); the cut leaves the slab open on P's faces where it goes on past P (the side rails, the
roof's painted rear part). section_seals() closes those faces: on each cut plane, the polygon between the outer skin's cut
line and the inner skin's (the upper and lower envelopes of every Paint triangle's crossing of the plane), triangulated,
so the closing face meets both cut skins edge to edge.
"""
import math

import numpy as np

X_CUT = 1.72      # the side rails stay paint from here out to the side glass (0.25 .. 0.35 wide in plan)
Z_CUT = 1.62      # the panel's back edge, a straight line just in front of the roof's own irregular rear edge (z 1.65 .. 1.84)
Y_MIN = 3.25      # only the roof: nothing of the body under this height is touched
SEAL_FOOT = 0.03  # the closing faces reach this far under the inner skin's cut line


def planes():
    """Half-spaces (normal, offset): inside when n . p <= d."""
    return [(np.array((1.0, 0.0, 0.0)), X_CUT), (np.array((-1.0, 0.0, 0.0)), X_CUT),
            (np.array((0.0, 0.0, 1.0)), Z_CUT), (np.array((0.0, -1.0, 0.0)), -Y_MIN)]


def clip(poly, n, d, keep_inside):
    """Sutherland-Hodgman of a polygon [(p, normal)] against n . p <= d (keep_inside) or its complement."""
    out = []
    m = len(poly)
    for i in range(m):
        a, na = poly[i]
        b, nb = poly[(i + 1) % m]
        da, db = float(n @ a) - d, float(n @ b) - d
        ina = da <= 0 if keep_inside else da >= 0
        inb = db <= 0 if keep_inside else db >= 0
        if ina:
            out.append((a, na))
        if ina != inb:
            t = da / (da - db)
            p = a + (b - a) * t
            q = na + (nb - na) * t
            out.append((p, q / max(np.linalg.norm(q), 1e-12)))
    return out


def split(tri_pts, tri_nrm):
    """A triangle split by the panel box: (inside polygon or None, [outside polygons]). Polygons are [(p, normal)]."""
    rem = [(np.asarray(p, float), np.asarray(q, float)) for p, q in zip(tri_pts, tri_nrm)]
    outs = []
    for n, d in planes():
        o = clip(rem, n, d, False)
        if len(o) >= 3 and polygon_area(o) > 1e-9:
            outs.append(o)
        rem = clip(rem, n, d, True)
        if len(rem) < 3:
            return None, [[(np.asarray(p, float), np.asarray(q, float)) for p, q in zip(tri_pts, tri_nrm)]]
    if polygon_area(rem) <= 1e-9:
        return None, [[(np.asarray(p, float), np.asarray(q, float)) for p, q in zip(tri_pts, tri_nrm)]]
    return rem, outs


def polygon_area(poly):
    P = np.array([p for p, _ in poly])
    s = np.zeros(3)
    for i in range(1, len(P) - 1):
        s += np.cross(P[i] - P[0], P[i + 1] - P[0])
    return float(np.linalg.norm(s) / 2)


def fan(poly):
    """Triangles [(3 points, 3 normals)] of a convex polygon, winding kept."""
    out = []
    for i in range(1, len(poly) - 1):
        out.append(([poly[0][0], poly[i][0], poly[i + 1][0]], [poly[0][1], poly[i][1], poly[i + 1][1]]))
    return out


def sample_points(poly):
    """Points spread over a convex polygon [(p, normal)] or a point list: its centre, its corners pulled 0.5 %, 10 % and
    50 % inward, and five points along each edge pulled 0.5 % and 10 % inward (a lip a few thousandths tall along an edge,
    where a panel's wall stands proud of the next panel's skin, is still met)."""
    P = np.array([p for p, _ in poly]) if isinstance(poly[0], tuple) else np.asarray(poly, float)
    c = P.mean(0)
    pts = [c] + [c + (p - c) * k for p in P for k in (0.995, 0.9, 0.5)]
    for i in range(len(P)):
        a, b = P[i], P[(i + 1) % len(P)]
        for s in (0.02, 0.25, 0.5, 0.75, 0.98):
            e = a + (b - a) * s
            pts += [c + (e - c) * 0.995, c + (e - c) * 0.9]
    return pts


def hemisphere_dirs(n, rings=(10.0, 25.0, 40.0, 55.0), az=16, min_y=-0.40):
    """The normal and rings of directions round it (degrees from it), only those not looking down more than min_y (an
    outside viewer is above the road: a camera on the road 8 studs off sees the roof at about -0.36). Up to 55 degrees off
    the face: a face seen only edge-on (the inner skin, at a slit between the bulkhead and the engine cover) is not
    outside surface."""
    n = np.asarray(n, float) / max(np.linalg.norm(n), 1e-12)
    u = np.cross(n, (0.0, 1.0, 0.0) if abs(n[1]) < 0.9 else (1.0, 0.0, 0.0))
    u /= np.linalg.norm(u)
    w = np.cross(n, u)
    out = [n] if n[1] > min_y else []
    for ang in rings:
        a = math.radians(ang)
        for k in range(az):
            b = 2 * math.pi * k / az
            d = math.cos(a) * n + math.sin(a) * (math.cos(b) * u + math.sin(b) * w)
            if d[1] > min_y:
                out.append(d)
    return out


def cut_paint(V, N, F, outer_fn=None):
    """The uploaded Paint (V absolute, N per vertex, F) cut by the panel. Returns dict with lists of triangles
    (points 3x3, normals 3x3, parent index): 'paint' (kept: whole or pieces), 'glass' (the panel's outside surface),
    'dropped' (the inner skin and the walls inside the panel), and 'whole' = indices kept untouched.
    outer_fn(t, inside_polygon, face_normal) -> True when that part of the face is seen from outside (without it: the faces
    looking up are the outside)."""
    res = {"paint": [], "glass": [], "dropped": [], "whole": []}
    a, b, c = V[F[:, 0]], V[F[:, 1]], V[F[:, 2]]
    fn = np.cross(b - a, c - a)
    fn /= np.maximum(np.linalg.norm(fn, axis=1), 1e-12)[:, None]
    lo, hi = V[F].min(1), V[F].max(1)
    for t in range(len(F)):
        # a triangle wholly outside the box is kept as it is
        if lo[t][1] > 1e9 or hi[t][1] < Y_MIN or lo[t][2] > Z_CUT or lo[t][0] > X_CUT or hi[t][0] < -X_CUT:
            res["whole"].append(t)
            res["paint"].append((V[F[t]], N[F[t]], t))
            continue
        inside, outs = split(V[F[t]], N[F[t]])
        if inside is None:
            res["whole"].append(t)
            res["paint"].append((V[F[t]], N[F[t]], t))
            continue
        for o in outs:
            for pts, nrm in fan(o):
                res["paint"].append((np.array(pts), np.array(nrm), t))
        if outer_fn is None:
            verdict = bool(fn[t][1] > 0.2)
        else:
            verdict = outer_fn(t, inside, fn[t])
        if verdict is True or verdict is False:
            for pts, nrm in fan(inside):
                res["glass" if verdict else "dropped"].append((np.array(pts), np.array(nrm), t))
        else:
            # a wall seen only above some height (the lip of a stepped panel): glass above it, dropped below
            up_ = clip(inside, np.array((0.0, -1.0, 0.0)), -float(verdict), True)
            lo_ = clip(inside, np.array((0.0, -1.0, 0.0)), -float(verdict), False)
            for poly_, key in ((up_, "glass"), (lo_, "dropped")):
                if len(poly_) >= 3 and polygon_area(poly_) > 1e-9:
                    for pts, nrm in fan(poly_):
                        res[key].append((np.array(pts), np.array(nrm), t))
    return res


def grid_points(poly, n=9):
    """A barycentric grid over each fan triangle of a convex polygon [(p, normal)] (corners pulled 0.5 % inward)."""
    out = []
    for tri, _ in fan(poly):
        A, B, C = (np.asarray(p, float) for p in tri)
        c = (A + B + C) / 3
        for i in range(n + 1):
            for j in range(n + 1 - i):
                u, v = i / n, j / n
                p = A + (B - A) * u + (C - A) * v
                out.append(c + (p - c) * 0.995)
    return out


# ---------------------------------------------------------------- closing the shells left open on the panel's faces
SEAL_PLANES = {
    # name: (axis of the plane, its value, the 2-D axes (u, v) on it, the panel face's limits as half-planes a.u + b.v <= c,
    #        the direction the closing face looks: into the panel)
    "seal_rail_L": (0, -X_CUT, (2, 1), [(1.0, 0.0, Z_CUT), (0.0, -1.0, -Y_MIN)], (1.0, 0.0, 0.0)),
    "seal_rail_R": (0, X_CUT, (2, 1), [(1.0, 0.0, Z_CUT), (0.0, -1.0, -Y_MIN)], (-1.0, 0.0, 0.0)),
    "seal_rear": (2, Z_CUT, (0, 1), [(1.0, 0.0, X_CUT), (-1.0, 0.0, X_CUT), (0.0, -1.0, -Y_MIN)], (0.0, 0.0, -1.0)),
}


def plane_segments(V, F, tris, axis, value):
    """Each triangle's crossing of the plane coordinate[axis] = value: a segment (two points), the cut's own arithmetic."""
    segs = []
    for t in tris:
        P = V[F[t]]
        d = P[:, axis] - value
        pts = []
        for i in range(3):
            a, b = P[i], P[(i + 1) % 3]
            da, db = d[i], d[(i + 1) % 3]
            if (da < 0) != (db < 0):
                s = da / (da - db)
                pts.append(a + (b - a) * s)
        if len(pts) == 2 and np.linalg.norm(pts[0] - pts[1]) > 1e-9:
            segs.append((pts[0], pts[1]))
    return segs


def envelopes(segs, lo, hi):
    """The upper and lower envelopes of 2-D segments [((u, v), (u, v))] over u in [lo, hi], each a polyline [(u, v)] from
    the lowest u to the highest; a jump (a step in the section) is kept as a vertical edge. Corners are the segments' own
    end points (where an envelope changes segment), so the polylines run exactly along the skins' cut lines."""
    S, verts = [], []
    for p, q in segs:
        if p[0] > q[0]:
            p, q = q, p
        if q[0] < lo or p[0] > hi:
            continue
        if q[0] - p[0] < 1e-12:
            verts.append((p[0], min(p[1], q[1]), max(p[1], q[1])))
            continue

        def at(u, p=p, q=q):
            return p[1] + (q[1] - p[1]) * (u - p[0]) / (q[0] - p[0])
        a_u, b_u = max(p[0], lo), min(q[0], hi)
        S.append(((a_u, at(a_u)), (b_u, at(b_u))))
    st = sorted(set([s[0][0] for s in S] + [s[1][0] for s in S] + [v[0] for v in verts]))
    top, bot = [], []
    for u in st:
        left = [s[0][1] + (s[1][1] - s[0][1]) * (u - s[0][0]) / (s[1][0] - s[0][0]) for s in S if s[0][0] < u <= s[1][0]]
        right = [s[0][1] + (s[1][1] - s[0][1]) * (u - s[0][0]) / (s[1][0] - s[0][0]) for s in S if s[0][0] <= u < s[1][0]]
        vv = [v for v in verts if abs(v[0] - u) < 1e-12]
        allv = left + right + [v[1] for v in vv] + [v[2] for v in vv]
        for seq, pick in ((top, max), (bot, min)):
            col = []
            if left:
                col.append(pick(left))
            col.append(pick(allv))
            if right:
                col.append(pick(right))
            for v in col:
                if not seq or abs(seq[-1][0] - u) > 1e-12 or abs(seq[-1][1] - v) > 1e-12:
                    seq.append((u, v))
    return top, bot


def _drop_collinear(poly):
    out = list(poly)
    changed = True
    while changed and len(out) > 3:
        changed = False
        for i in range(len(out)):
            a, b, c = out[i - 1], out[i], out[(i + 1) % len(out)]
            if abs(_cross2(a, b, c)) < 1e-11 and (min(a[0], c[0]) - 1e-12 <= b[0] <= max(a[0], c[0]) + 1e-12):
                out.pop(i)
                changed = True
                break
    return out


def _cross2(o, a, b):
    return (a[0] - o[0]) * (b[1] - o[1]) - (a[1] - o[1]) * (b[0] - o[0])


def ear_clip(poly):
    """Triangles (index triples) of a simple 2-D polygon [(u, v)], any winding; collinear corners are skipped."""
    P = [tuple(map(float, p)) for p in poly]
    clean = []
    for p in P:                                   # drop repeated corners
        if not clean or math.hypot(p[0] - clean[-1][0], p[1] - clean[-1][1]) > 1e-9:
            clean.append(p)
    while len(clean) > 1 and math.hypot(clean[0][0] - clean[-1][0], clean[0][1] - clean[-1][1]) <= 1e-9:
        clean.pop()
    P = clean
    if len(P) < 3:
        return P, []
    area = sum(P[i][0] * P[(i + 1) % len(P)][1] - P[(i + 1) % len(P)][0] * P[i][1] for i in range(len(P))) / 2
    if abs(area) < 1e-12:
        return P, []
    idx = list(range(len(P))) if area > 0 else list(range(len(P)))[::-1]
    tris = []
    guard = 0
    while len(idx) > 3 and guard < 10 * len(P) + 50:
        guard += 1
        found = False
        for k in range(len(idx)):
            i0, i1, i2 = idx[k - 1], idx[k], idx[(k + 1) % len(idx)]
            a, b, c = P[i0], P[i1], P[i2]
            if _cross2(a, b, c) <= 1e-12:
                continue
            blocked = False
            for j in idx:
                if j in (i0, i1, i2):
                    continue
                q = P[j]
                if (_cross2(a, b, q) >= -1e-12 and _cross2(b, c, q) >= -1e-12 and _cross2(c, a, q) >= -1e-12
                        and min(math.hypot(q[0] - r[0], q[1] - r[1]) for r in (a, b, c)) > 1e-9):
                    blocked = True
                    break
            if blocked:
                continue
            tris.append((i0, i1, i2))
            idx.pop(k)
            found = True
            break
        if not found:
            # no ear: a corner on a straight line (from the clip) is taken out, else stop
            k = min(range(len(idx)), key=lambda k: abs(_cross2(P[idx[k - 1]], P[idx[k]], P[idx[(k + 1) % len(idx)]])))
            if abs(_cross2(P[idx[k - 1]], P[idx[k]], P[idx[(k + 1) % len(idx)]])) > 1e-9:
                break
            idx.pop(k)
    if len(idx) == 3 and _cross2(P[idx[0]], P[idx[1]], P[idx[2]]) > 1e-12:
        tris.append(tuple(idx))
    return P, tris


def section_seals(V, F):
    """The closing faces on the panel's three cut faces: {plane name: (points (n, 3, 3), info)}. On each plane, the roof
    slab's section is every Paint triangle's crossing of it (above Y_MIN, inside the face's span); the closing face is the
    polygon between the section's upper envelope (the outer skin's cut line) and its lower one (the inner skin's), so it
    meets both cut skins edge to edge. (Today's Paint is not a closed mesh: 3,531 open and 577 non-manifold edges, so the
    section is taken as this envelope, not as chained loops.)"""
    out = {}
    for name, (axis, value, (ua, va), limits, look) in SEAL_PLANES.items():
        lo, hi = (-9.0, Z_CUT) if axis == 0 else (-X_CUT, X_CUT)
        segs = []
        for p, q in plane_segments(V, F, range(len(F)), axis, value):
            if max(p[va], q[va]) < Y_MIN:
                continue
            segs.append(((p[ua], p[va]), (q[ua], q[va])))
        top, bot = envelopes(segs, lo, hi)
        # the foot goes SEAL_FOOT below the inner skin's cut line: it covers the slot between that line and the dark liner
        # 0.02 .. 0.025 under the kept inner skin (the rails' inner liner, the rear headliner)
        bot = [(u, v - SEAL_FOOT) for u, v in bot]
        info = {"segments": len(segs), "top_corners": len(top), "bottom_corners": len(bot)}
        if len(top) < 2 or len(bot) < 2:
            info["triangles"] = 0
            out[name] = (np.zeros((0, 3, 3)), info)
            continue
        info["span"] = [round(top[0][0], 4), round(top[-1][0], 4)]
        poly = _drop_collinear(top + bot[::-1])
        P2, tri_idx = ear_clip(poly)
        tris3 = []
        for i0, i1, i2 in tri_idx:
            T = np.zeros((3, 3))
            for r, i in enumerate((i0, i1, i2)):
                T[r, axis] = value
                T[r, ua], T[r, va] = P2[i]
            n = np.cross(T[1] - T[0], T[2] - T[0])
            if n @ np.asarray(look) < 0:
                T = T[::-1].copy()
            tris3.append(T)
        a2 = sum(abs(_cross2(P2[i0], P2[i1], P2[i2])) / 2 for i0, i1, i2 in tri_idx)
        area_poly = abs(sum(P2[i][0] * P2[(i + 1) % len(P2)][1] - P2[(i + 1) % len(P2)][0] * P2[i][1]
                            for i in range(len(P2)))) / 2
        info.update(triangles=len(tris3), polygon_area=round(area_poly, 5), triangles_area=round(a2, 5))
        out[name] = (np.array(tris3).reshape(-1, 3, 3), info)
    return out
