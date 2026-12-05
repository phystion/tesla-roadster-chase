"""Small mesh-building helpers (numpy; game frame). Each piece is (V, F); a Builder collects pieces per role."""
import math

import numpy as np


def rrect(x0, x1, y0, y1, r, n=2):
    """A convex rounded rectangle outline (counter-clockwise in its own (u, v) plane)."""
    r = min(r, (x1 - x0) / 2 - 1e-6, (y1 - y0) / 2 - 1e-6)
    pts = []
    for cx, cy, a0 in ((x1 - r, y0 + r, -90), (x1 - r, y1 - r, 0), (x0 + r, y1 - r, 90), (x0 + r, y0 + r, 180)):
        for k in range(n + 1):
            a = math.radians(a0 + 90 * k / n)
            pts.append((cx + r * math.cos(a), cy + r * math.sin(a)))
    return np.array(pts)


def chamfer_rect(x0, x1, y0, y1, c):
    """A rectangle with its four corners cut at 45 degrees by c (convex, counter-clockwise)."""
    return np.array([(x0 + c, y0), (x1 - c, y0), (x1, y0 + c), (x1, y1 - c), (x1 - c, y1), (x0 + c, y1), (x0, y1 - c), (x0, y0 + c)])


def prism(outline, a0, a1, axis):
    """A closed prism: a convex 2D outline (u, v) extruded from a0 to a1 along axis 'x', 'y' or 'z'.
    'y': (u, v) = (x, z); 'x': (u, v) = (y, z); 'z': (u, v) = (x, y)."""
    o = np.asarray(outline, float)
    n = len(o)

    def place(u, v, a):
        if axis == "y":
            return (u, a, v)
        if axis == "x":
            return (a, u, v)
        return (u, v, a)
    V = [place(u, v, a0) for u, v in o] + [place(u, v, a1) for u, v in o]
    V += [place(*o.mean(0), a0), place(*o.mean(0), a1)]
    F = []
    for i in range(n):
        j = (i + 1) % n
        F += [(i, j, n + j), (i, n + j, n + i), (2 * n, j, i), (2 * n + 1, n + i, n + j)]
    return orient_closed(np.array(V, float), np.array(F))


def loft(rings, cap=True):
    """Rings (k, n, 3) of equal count joined in order; closed with fan caps at both ends."""
    R = np.asarray(rings, float)
    k, n = R.shape[0], R.shape[1]
    V = R.reshape(-1, 3)
    F = []
    for a in range(k - 1):
        for i in range(n):
            j = (i + 1) % n
            F += [(a * n + i, a * n + j, (a + 1) * n + j), (a * n + i, (a + 1) * n + j, (a + 1) * n + i)]
    V = list(V)
    if cap:
        c0 = len(V)
        V.append(R[0].mean(0))
        c1 = len(V)
        V.append(R[-1].mean(0))
        for i in range(n):
            j = (i + 1) % n
            F += [(c0, j, i), (c1, (k - 1) * n + i, (k - 1) * n + j)]
    return orient_closed(np.array(V, float), np.array(F))


def box(lo, hi):
    lo, hi = np.asarray(lo, float), np.asarray(hi, float)
    c = np.array([(x, y, z) for x in (lo[0], hi[0]) for y in (lo[1], hi[1]) for z in (lo[2], hi[2])])
    F = [(0, 1, 3), (0, 3, 2), (4, 6, 7), (4, 7, 5), (0, 4, 5), (0, 5, 1), (2, 3, 7), (2, 7, 6), (0, 2, 6), (0, 6, 4),
         (1, 5, 7), (1, 7, 3)]
    return orient_closed(c, np.array(F))


def obox(centre, axes, half):
    c, A, h = np.asarray(centre, float), np.asarray(axes, float), np.asarray(half, float)
    V, F = box(-h, h)
    return orient_closed(V @ A + c, F)


def lathe(profile, n, axis_from, axis_dir):
    """A closed solid of revolution: profile [(r, t)] (t along the axis from axis_from), n segments."""
    d = np.asarray(axis_dir, float) / np.linalg.norm(axis_dir)
    u = np.cross(d, (0, 1, 0) if abs(d[1]) < 0.9 else (1, 0, 0))
    u /= np.linalg.norm(u)
    w = np.cross(d, u)
    rings = []
    for r, t in profile:
        ang = np.linspace(0, 2 * math.pi, n, endpoint=False)
        rings.append(np.asarray(axis_from) + d * t + r * (np.cos(ang)[:, None] * u + np.sin(ang)[:, None] * w))
    return loft(rings)


def tri_normals(V, F):
    n = np.cross(V[F[:, 1]] - V[F[:, 0]], V[F[:, 2]] - V[F[:, 0]])
    a = np.linalg.norm(n, axis=1)
    return n / np.maximum(a, 1e-12)[:, None], a / 2


def orient_closed(V, F):
    """Turn every triangle of a closed, star-shaped solid outward (away from its centroid)."""
    V, F = np.asarray(V, float), np.asarray(F, int).copy()
    c = V.mean(0)
    n, _ = tri_normals(V, F)
    cen = V[F].mean(1)
    flip = (n * (cen - c)).sum(1) < 0
    F[flip] = F[flip][:, ::-1]
    return V, F


def orient_toward(V, F, target_fn):
    """Turn each triangle of an open surface so its normal points toward target_fn(centre) (a direction)."""
    V, F = np.asarray(V, float), np.asarray(F, int).copy()
    n, _ = tri_normals(V, F)
    cen = V[F].mean(1)
    want = np.array([target_fn(c) for c in cen])
    flip = (n * want).sum(1) < 0
    F[flip] = F[flip][:, ::-1]
    return V, F


def grid_surface(P):
    """A (rows, cols, 3) grid of points as triangles (two per cell, split along the shorter diagonal)."""
    P = np.asarray(P, float)
    r, c = P.shape[:2]
    V = P.reshape(-1, 3)
    F = []
    for i in range(r - 1):
        for j in range(c - 1):
            a, b, d, e = i * c + j, i * c + j + 1, (i + 1) * c + j, (i + 1) * c + j + 1
            if np.linalg.norm(V[a] - V[e]) <= np.linalg.norm(V[b] - V[d]):
                F += [(a, b, e), (a, e, d)]
            else:
                F += [(a, b, d), (b, e, d)]
    return V, np.array(F)


def join(pieces):
    Vs, Fs, off = [], [], 0
    for V, F in pieces:
        Vs.append(np.asarray(V, float))
        Fs.append(np.asarray(F, int) + off)
        off += len(V)
    return np.vstack(Vs), np.vstack(Fs)


def mirror_x(V, F):
    V = np.asarray(V, float).copy()
    V[:, 0] *= -1
    return V, np.asarray(F, int)[:, ::-1].copy()


def weld(V, F, tol=1e-5):
    key = np.round(np.asarray(V) / tol).astype(np.int64)
    _, idx, inv = np.unique(key, axis=0, return_index=True, return_inverse=True)
    inv = inv.ravel()
    F2 = inv[np.asarray(F)]
    keep = (F2[:, 0] != F2[:, 1]) & (F2[:, 1] != F2[:, 2]) & (F2[:, 0] != F2[:, 2])
    return np.asarray(V)[idx], F2[keep]


def thicken(V, F, t):
    """A one-sided surface made a closed slab: the surface stays where it is, a reversed copy t behind it (against its
    normals), side walls along its open edges."""
    V, F = weld(V, F, 1e-6)
    n, a = tri_normals(V, F)
    acc = np.zeros_like(V)
    for k, tri in enumerate(F):
        for v in tri:
            acc[v] += n[k] * a[k]
    vn = acc / np.maximum(np.linalg.norm(acc, axis=1), 1e-12)[:, None]
    m = len(V)
    V2 = np.vstack([V, V - vn * t])
    edges = {}
    for tri in F:
        for i in range(3):
            e = (int(tri[i]), int(tri[(i + 1) % 3]))
            edges.setdefault(tuple(sorted(e)), []).append(e)
    side = []
    for es in edges.values():
        if len(es) == 1:
            p, q = es[0]
            side += [(q, p, p + m), (q, p + m, q + m)]
    return V2, np.vstack([F, F[:, ::-1] + m, np.array(side, int).reshape(-1, 3)])


def corner_normals(V, F, crease_deg=35.0):
    """Per-corner normals: area-weighted over the faces round the same vertex whose normals lie within crease_deg of this
    face's (hard edges where faces meet at more). Returns (n_corners = len(F) * 3, 3)."""
    V, F = np.asarray(V, float), np.asarray(F, int)
    n, a = tri_normals(V, F)
    cos_t = math.cos(math.radians(crease_deg))
    out = np.zeros((len(F), 3, 3))
    around = [[] for _ in range(len(V))]
    for t, tri in enumerate(F):
        for v in tri:
            around[v].append(t)
    for t, tri in enumerate(F):
        for k, v in enumerate(tri):
            s = np.zeros(3)
            for u in around[v]:
                if (n[u] * n[t]).sum() >= cos_t:
                    s += n[u] * max(a[u], 1e-9)
            ln = np.linalg.norm(s)
            out[t, k] = s / ln if ln > 1e-12 else n[t]
    return out.reshape(-1, 3)


def quality(V, F):
    V, F = np.asarray(V, float), np.asarray(F, int)
    _, area = tri_normals(V, F)
    keys = {tuple(sorted(t)) for t in F.tolist()}
    e = np.sort(np.vstack([F[:, [0, 1]], F[:, [1, 2]], F[:, [2, 0]]]), 1)
    _, cnt = np.unique(e[:, 0] * (len(V) + 1) + e[:, 1], return_counts=True)
    return {"tris": int(len(F)), "degenerate": int((area < 1e-9).sum()), "doubled": int(len(F) - len(keys)),
            "open_edges": int((cnt == 1).sum()), "non_manifold_edges": int((cnt > 2).sum())}
