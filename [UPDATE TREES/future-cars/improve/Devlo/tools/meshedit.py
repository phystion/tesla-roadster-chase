"""meshedit: editing an uploaded OBJ while keeping every untouched triangle exactly as it was (positions, normals, vertex
colours), plain numpy (no Blender): clip it against convex regions, add new triangles, write it back in the uploader's form.

A Mesh holds per-vertex arrays (V world positions, N normals, C colours) and faces F (0-based), like the file.
"""
import math
import numpy as np


class Mesh:
    def __init__(self, V, N, C, F, name=""):
        self.V, self.N, self.C, self.F = (np.asarray(V, float).reshape(-1, 3), np.asarray(N, float).reshape(-1, 3),
                                          np.asarray(C, float).reshape(-1, 3), np.asarray(F, np.int64).reshape(-1, 3))
        self.name = name

    @staticmethod
    def read(path, name=""):
        V, N, F, C, c = [], [], [], [], np.zeros(3)
        for line in open(path):
            if line.startswith("v "):
                q = line.split()
                V.append([float(x) for x in q[1:4]]); C.append([float(x) for x in q[4:7]] if len(q) >= 7 else [1, 1, 1])
            elif line.startswith("vn "):
                N.append([float(x) for x in line.split()[1:4]])
            elif line.startswith("f "):
                F.append([int(x.split("/")[0]) - 1 for x in line.split()[1:4]])
            elif line.startswith("# center"):
                c = np.array([float(x) for x in line.split()[2:5]])
        m = Mesh(np.array(V) + c, N, C, F, name)
        m.center0 = c
        return m

    def copy(self):
        m = Mesh(self.V.copy(), self.N.copy(), self.C.copy(), self.F.copy(), self.name)
        if hasattr(self, "center0"):
            m.center0 = self.center0
        return m

    def add(self, V, N, F, colour=(1.0, 1.0, 1.0)):
        """Append triangles: V / N per new vertex, F indexing the new vertices (0-based)."""
        base = len(self.V)
        V = np.asarray(V, float).reshape(-1, 3)
        self.V = np.vstack([self.V, V]); self.N = np.vstack([self.N, np.asarray(N, float).reshape(-1, 3)])
        self.C = np.vstack([self.C, np.tile(np.asarray(colour, float), (len(V), 1))])
        self.F = np.vstack([self.F, np.asarray(F, np.int64).reshape(-1, 3) + base])
        return self

    def compact(self):
        used = np.unique(self.F)
        remap = -np.ones(len(self.V), np.int64); remap[used] = np.arange(len(used))
        self.V, self.N, self.C, self.F = self.V[used], self.N[used], self.C[used], remap[self.F]
        return self

    def write(self, path, title):
        # normals already unit to the file's 4 decimals (today's vertices) are written as they are, so untouched triangles keep
        # their exact text; only off-unit ones (new pieces) are normalised
        L = np.linalg.norm(self.N, axis=1)
        nrm = np.where((np.abs(L - 1.0) < 2e-3)[:, None], self.N, self.N / np.maximum(L, 1e-12)[:, None])
        lo, hi = self.V.min(0), self.V.max(0)
        c, s = (lo + hi) / 2, hi - lo
        c0 = getattr(self, "center0", None)
        if c0 is not None and np.abs(c - c0).max() < 1e-5:
            c = c0                      # the file's own centre: today's positions come back as the same text
        with open(path, "w", newline="\n") as f:
            f.write("# %s\n" % title)
            f.write("# center %.6f %.6f %.6f\n# size %.6f %.6f %.6f\n" % (*c, *s))
            for p, col in zip(self.V - c, self.C):
                f.write("v %.5f %.5f %.5f %.4f %.4f %.4f\n" % (*p, *col))
            for n in nrm:
                f.write("vn %.4f %.4f %.4f\n" % tuple(n))
            for a, b, d in self.F + 1:
                f.write("f %d/%d/%d %d/%d/%d %d/%d/%d\n" % (a, a, a, b, b, b, d, d, d))
        back = Mesh.read(path)
        assert len(back.F) == len(self.F) and np.abs(back.V - self.V).max() < 2e-5, (path, "read-back")
        fn = np.cross(back.V[back.F[:, 1]] - back.V[back.F[:, 0]], back.V[back.F[:, 2]] - back.V[back.F[:, 0]])
        agree = float(((fn * back.N[back.F].mean(1)).sum(1) > 0).mean())
        return {"tris": int(len(self.F)), "verts": int(len(self.V)), "center": c.round(4).tolist(), "size": s.round(4).tolist(),
                "faces_agreeing_with_normals": round(agree, 4)}


def _split_poly(P, plane):
    """Split a convex polygon P (list of (pos, nrm, col) tuples) by a plane (n, d): n.x <= d is 'in'. -> (in, out) polygons."""
    n, d = plane
    ins, outs = [], []
    k = len(P)
    for i in range(k):
        a, b = P[i], P[(i + 1) % k]
        da, db = float(n @ a[0]) - d, float(n @ b[0]) - d
        if da <= 0:
            ins.append(a)
        if da >= 0:
            outs.append(a)
        if (da < 0 < db) or (db < 0 < da):
            t = da / (da - db)
            q = tuple(x + (y - x) * t for x, y in zip(a, b))
            q = (q[0], q[1] / max(np.linalg.norm(q[1]), 1e-12), q[2])
            ins.append(q); outs.append(q)
    return ins, outs


def cut_region(mesh, planes, keep_inside=False, eps=1e-7):
    """Remove from `mesh` everything inside the convex region {x: n.x <= d for every (n, d) in planes} (keep_inside: keep only
    that). Triangles wholly outside are kept untouched (same vertices); triangles crossing the region's boundary are split
    exactly (new vertices interpolated: position, normal, colour), the pieces outside kept. Returns (mesh, counts)."""
    planes = [(np.asarray(n, float), float(d)) for n, d in planes]
    V, F = mesh.V, mesh.F
    P = V[F]                                                    # (t, 3, 3)
    side = np.stack([P @ n - d for n, d in planes], 0)          # (planes, t, 3)
    inside_all = (side <= eps).all(0).all(1)                    # every corner inside every plane
    outside_any = (side >= -eps).all(2).any(0)                  # wholly outside some plane
    keep = outside_any if not keep_inside else inside_all
    cross = ~(inside_all | outside_any)
    out = mesh.copy()
    out.F = F[keep]
    newV, newN, newC, newF = [], [], [], []
    for t in np.nonzero(cross)[0]:
        poly = [(V[i].copy(), mesh.N[i] / max(np.linalg.norm(mesh.N[i]), 1e-12), mesh.C[i].copy()) for i in F[t]]
        pieces_out, rest = [], poly
        for pl in planes:
            if len(rest) < 3:
                break
            ins, outs = _split_poly(rest, pl)
            if len(outs) >= 3:
                pieces_out.append(outs)
            rest = ins
        pieces = pieces_out if not keep_inside else ([rest] if len(rest) >= 3 else [])
        for pc in pieces:
            # drop slivers
            base = len(newV)
            for q in pc:
                newV.append(q[0]); newN.append(q[1]); newC.append(q[2])
            for j in range(1, len(pc) - 1):
                a, b, c = pc[0][0], pc[j][0], pc[j + 1][0]
                if np.linalg.norm(np.cross(b - a, c - a)) > 1e-10:
                    newF.append((base, base + j, base + j + 1))
    if newF:
        b0 = len(out.V)
        out.V = np.vstack([out.V, np.array(newV)]); out.N = np.vstack([out.N, np.array(newN)]); out.C = np.vstack([out.C, np.array(newC)])
        out.F = np.vstack([out.F, np.array(newF) + b0])
    out.compact()
    return out, {"kept_whole": int(keep.sum()), "split": int(cross.sum()), "removed_whole": int((~keep & ~cross).sum()), "pieces": len(newF)}


def box_planes(lo, hi):
    """A box as half-spaces n.x <= d."""
    (x0, y0, z0), (x1, y1, z1) = lo, hi
    return [((1, 0, 0), x1), ((-1, 0, 0), -x0), ((0, 1, 0), y1), ((0, -1, 0), -y0), ((0, 0, 1), z1), ((0, 0, -1), -z0)]


def prism_planes(poly_xz, y0, y1):
    """A vertical prism over a convex polygon in plan (x, z), counter-clockwise seen from above (+Y), y0 .. y1."""
    pts = np.asarray(poly_xz, float)
    # orientation: make it counter-clockwise in the (x, -z) plane seen from above... use the signed area in (x, z)
    area = 0.5 * sum(pts[i][0] * pts[(i + 1) % len(pts)][1] - pts[(i + 1) % len(pts)][0] * pts[i][1] for i in range(len(pts)))
    planes = []
    for i in range(len(pts)):
        a, b = pts[i], pts[(i + 1) % len(pts)]
        e = b - a
        # outward normal in (x, z): for a polygon with positive area in (x, z), the outward normal of edge e is (e_z, -e_x)
        nx, nz = (e[1], -e[0]) if area > 0 else (-e[1], e[0])
        L = math.hypot(nx, nz)
        n = np.array((nx / L, 0.0, nz / L))
        planes.append((n, float(n @ np.array((a[0], 0.0, a[1])))))
    planes += [((0, 1, 0), y1), ((0, -1, 0), -y0)]
    return planes
