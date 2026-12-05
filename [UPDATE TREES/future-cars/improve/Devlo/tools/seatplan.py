"""Where the Devlo's own seat shell has to go for the game's seated driver (numpy only): for a shell moved by (0, -dy, dz) and the
driver's hip at z, the torso's gap to the backrest, the seat of the pants over the cushion, the legs against the shell, and
whether the cushion stays over the floor (y 0.75).

    python seatplan.py
"""
import os, sys
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import meshedit as M
import r15
from shells import shell_faces, UP


def pt_tri_dist(P, T):
    """least distance from each point P (n, 3) to triangles T (m, 3, 3) -> (n,), and the nearest triangle"""
    best = np.full(len(P), 9e9)
    who = np.zeros(len(P), int)
    for j, (a, b, c) in enumerate(T):
        ab, ac = b - a, c - a
        ap = P - a
        d1, d2 = ap @ ab, ap @ ac
        bp = P - b
        d3, d4 = bp @ ab, bp @ ac
        cp = P - c
        d5, d6 = cp @ ab, cp @ ac
        va = d3 * d6 - d5 * d4
        vb = d5 * d2 - d1 * d6
        vc = d1 * d4 - d3 * d2
        denom = va + vb + vc
        v = np.where(np.abs(denom) > 1e-12, vb / np.where(np.abs(denom) > 1e-12, denom, 1), 0)
        w = np.where(np.abs(denom) > 1e-12, vc / np.where(np.abs(denom) > 1e-12, denom, 1), 0)
        Q = a + ab * v[:, None] + ac * w[:, None]
        # regions (clamped barycentric fallback: project onto edges when outside)
        out = (v < 0) | (w < 0) | (v + w > 1)
        if out.any():
            Po = P[out]
            cands = []
            for e0, e1 in ((a, b), (b, c), (c, a)):
                e = e1 - e0
                t = np.clip(((Po - e0) @ e) / max(e @ e, 1e-12), 0, 1)
                cands.append(e0 + t[:, None] * e)
            cands = np.stack(cands, 1)
            dd = np.linalg.norm(cands - Po[:, None], axis=2)
            Q[out] = cands[np.arange(len(Po)), dd.argmin(1)]
        d = np.linalg.norm(P - Q, axis=1)
        m = d < best
        best[m], who[m] = d[m], j
    return best, who


def surface_y(T, X, Z, below):
    """for each (X[i], Z[i]): the highest y of the triangles T on that vertical line under below[i] (NaN: none)"""
    a, b, c = T[:, 0], T[:, 1], T[:, 2]
    v0x, v0z = (b - a)[:, 0], (b - a)[:, 2]
    v1x, v1z = (c - a)[:, 0], (c - a)[:, 2]
    den = v0x * v1z - v1x * v0z
    ok = np.abs(den) > 1e-12
    den = np.where(ok, den, 1.0)
    px = X[:, None] - a[None, :, 0]
    pz = Z[:, None] - a[None, :, 2]
    u = (px * v1z[None] - v1x[None] * pz) / den[None]
    v = (v0x[None] * pz - px * v0z[None]) / den[None]
    inside = ok[None] & (u >= -1e-9) & (v >= -1e-9) & (u + v <= 1 + 1e-9)
    Y = a[None, :, 1] + u * (b - a)[None, :, 1] + v * (c - a)[None, :, 1]
    Y = np.where(inside & (Y <= below[:, None]), Y, -np.inf)
    out = Y.max(1)
    return np.where(np.isfinite(out), out, np.nan)


def ray_down(T, x, z, y0=5.0):
    best = None
    for a, b, c in T:
        e1, e2 = b - a, c - a
        d = np.array((0.0, -1.0, 0.0))
        p = np.cross(d, e2)
        det = e1 @ p
        if abs(det) < 1e-12:
            continue
        o = np.array((x, y0, z))
        s = o - a
        u = (s @ p) / det
        q = np.cross(s, e1)
        v = (d @ q) / det
        t = (e2 @ q) / det
        if u >= 0 and v >= 0 and u + v <= 1 and t > 0:
            y = y0 - t
            best = y if best is None else max(best, y)
    return best


def main():
    trim = M.Mesh.read(os.path.join(UP, "Trim.obj"), "Trim")
    sh = shell_faces(trim)
    T0 = trim.V[trim.F[sh["left"]]]
    yk = {"at": np.array((-1.0, 2.6, -2.7)), "tilt": 20.0}
    print("dy    dz   hipz | backrest gap (UT/LT back to shell, least)  | butt over cushion (least, thighs' footprint) | shins/feet to shell | cushion low point")
    for dy in (0.40, 0.45):
        for dz in (0.0, -0.1, -0.2, -0.3):
            T = T0 + np.array((0.0, -dy, dz))
            low = T.reshape(-1, 3)[:, 1]
            for hz in (-1.6, -1.5, -1.45, -1.4, -1.3):
                seat = {"hip": (-1.0, 1.35, hz), "headTop": 3.55, "elbow": (0, -1, 0)}
                b = r15.seated(seat, False, yk)
                B = r15.boxes(b)
                # torso back face points (the box's +z face in its own frame = the back)
                back = []
                for n in ("UpperTorso", "LowerTorso"):
                    c, Ax, h = B[n]
                    P = r15.box_points(c, Ax, h, 0.05)
                    loc = (P - c) @ Ax.T
                    back.append(P[loc[:, 2] > h[2] - 1e-6])
                back = np.vstack(back)
                db, _ = pt_tri_dist(back, T)
                # is the back point in front of the shell (the shell's front face is behind it)? sign by a ray backward
                legs = []
                for n in ("LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot"):
                    c, Ax, h = B[n]
                    legs.append(r15.box_points(c, Ax, h, 0.05, inside=True))
                dl, _ = pt_tri_dist(np.vstack(legs), T)
                # the seat of the pants over the cushion: thighs' and pelvis' lowest points vs the cushion under them
                worst = 9e9
                for n in ("LeftUpperLeg", "RightUpperLeg", "LowerTorso"):
                    c, Ax, h = B[n]
                    P = r15.box_points(c, Ax, h, 0.06)
                    for p in P[P[:, 1] < b["hip_mid"][1]]:
                        y = ray_down(T, p[0], p[2])
                        if y is not None:
                            worst = min(worst, p[1] - y)
                print("%.2f %5.2f %5.2f | %6.3f | %6.3f | %6.3f | %5.2f" % (dy, dz, hz, db.min(), worst, dl.min(), low.min()))


if __name__ == "__main__":
    main()
