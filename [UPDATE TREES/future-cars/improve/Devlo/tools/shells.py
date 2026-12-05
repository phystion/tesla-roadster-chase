"""The Devlo's own seat shells inside its Trim mesh (plain numpy): which triangles they are (connected pieces whose box lies in
the cabin), their shape (the cushion's top and the back's front face along the seat's centre line), and a ray helper.

    python shells.py            prints the two shells and their profiles
"""
import os
import sys
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import meshedit as M

ROOT = os.path.abspath(os.path.join(HERE, "..", "..", ".."))
UP = os.path.join(ROOT, "upload", "Devlo")


def pieces(mesh):
    key = {}
    vid = np.array([key.setdefault(tuple(np.round(p, 4)), len(key)) for p in mesh.V])
    parent = list(range(len(key)))

    def find(a):
        while parent[a] != a:
            parent[a] = parent[parent[a]]
            a = parent[a]
        return a
    for f in mesh.F:
        a, b, c = vid[f]
        for u, v in ((a, b), (b, c)):
            ru, rv = find(u), find(v)
            if ru != rv:
                parent[ru] = rv
    comp = np.array([find(vid[f[0]]) for f in mesh.F])
    out = []
    for k in np.unique(comp):
        idx = np.nonzero(comp == k)[0]
        P = mesh.V[mesh.F[idx]].reshape(-1, 3)
        out.append((idx, P.min(0), P.max(0)))
    return out


def shell_faces(mesh):
    """The two seat shells: pieces inside the cabin box (|x| 0.25 .. 1.9, y from the floor, z -2.7 .. -0.25) reaching from the
    floor (y < 0.8) to a headrest (y > 3.0)."""
    out = {}
    for idx, lo, hi in pieces(mesh):
        if lo[1] < 0.8 and hi[1] > 3.0 and lo[2] > -2.7 and hi[2] < -0.25 and 0.25 < min(abs(lo[0]), abs(hi[0])) and max(abs(lo[0]), abs(hi[0])) < 1.95:
            out["left" if hi[0] < 0 else "right"] = idx
    return out


def ray_tris(T, o, d):
    """first hit distance of a ray against triangles T (n, 3, 3), or None"""
    e1, e2 = T[:, 1] - T[:, 0], T[:, 2] - T[:, 0]
    p = np.cross(d, e2)
    det = (e1 * p).sum(1)
    ok = np.abs(det) > 1e-12
    inv = np.where(ok, 1.0 / np.where(ok, det, 1.0), 0.0)
    s = o - T[:, 0]
    u = (s * p).sum(1) * inv
    q = np.cross(s, e1)
    v = (q * d).sum(1) * inv
    t = (e2 * q).sum(1) * inv
    hit = ok & (u >= 0) & (v >= 0) & (u + v <= 1) & (t > 1e-9)
    return float(t[hit].min()) if hit.any() else None


if __name__ == "__main__":
    trim = M.Mesh.read(os.path.join(UP, "Trim.obj"), "Trim")
    sh = shell_faces(trim)
    for side, idx in sh.items():
        T = trim.V[trim.F[idx]]
        P = T.reshape(-1, 3)
        print(side, len(idx), "tris  box", P.min(0).round(3), P.max(0).round(3), " colours", np.unique(trim.C[trim.F[idx]].reshape(-1, 3).round(3), axis=0))
        cx = (P.min(0)[0] + P.max(0)[0]) / 2
        print("  centre x %.3f" % cx)
        for x in (cx - 0.5, cx - 0.25, cx, cx + 0.25, cx + 0.5):
            row = []
            for z in np.arange(-2.6, -0.25, 0.15):
                t = ray_tris(T, np.array((x, 4.0, z)), np.array((0.0, -1.0, 0.0)))
                row.append("%.2f" % (4.0 - t) if t is not None else "  - ")
            print("  top x %.2f: " % x + " ".join(row))
        print("  z: " + " ".join("%5.2f" % z for z in np.arange(-2.6, -0.25, 0.15)))
        for y in np.arange(0.8, 3.25, 0.15):
            t = ray_tris(T, np.array((cx, y, -3.0)), np.array((0.0, 0.0, 1.0)))
            t2 = ray_tris(T, np.array((cx, y, 0.5)), np.array((0.0, 0.0, -1.0)))
            print("  y %.2f: front face z %s, rear face z %s" % (y, "%.3f" % (-3.0 + t) if t else "-", "%.3f" % (0.5 - t2) if t2 else "-"))
