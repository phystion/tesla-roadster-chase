# Z-fighting check: pairs of triangles (different pieces, or the same piece) that lie on top of each other, facing the same way, closer than TOL:
# the renderer can't tell which is in front, so the pair flickers in dashes ("line streaks"). Body groups from a dump (tools\body_dump.lua) and the rear OBJs.
# python -I zfight_check.py <dump json> [assets dir]
import json, os, sys
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
dump = sys.argv[1]
ASSETS = sys.argv[2] if len(sys.argv) > 2 else os.path.join(os.path.dirname(HERE), "assets")
TOL = 0.006  # how close two surfaces can be (studs) before they fight
MIN_OVERLAP = 0.0004  # square studs of shared area worth reporting

d = json.load(open(os.path.join(HERE, "dump", dump) if not os.path.isabs(dump) else dump, encoding="utf-8"))["groups"]


def tris_of(g):
    t = g["tris"]
    return [t[i:i + 3] for i in range(0, len(t), 3)] if isinstance(t[0], int) else t


def verts_of(g):
    v = g["verts"]
    return np.array([v[i:i + 3] for i in range(0, len(v), 3)] if isinstance(v[0], (int, float)) else v, dtype=float)


pieces = []  # (name, tris as N x 3 x 3)
for name, g in d.items():
    V = verts_of(g)
    T = np.array(tris_of(g), dtype=int)
    if len(T):
        pieces.append((name, V[T]))


def read_obj(path):
    vs, fs = [], []
    for line in open(path, encoding="utf-8"):
        if line.startswith("v "):
            vs.append([float(x) for x in line.split()[1:4]])
        elif line.startswith("f "):
            idx = [int(p.split("/")[0]) - 1 for p in line.split()[1:]]
            for k in range(1, len(idx) - 1):
                fs.append([idx[0], idx[k], idx[k + 1]])
    return np.array(vs), np.array(fs, dtype=int)


man = json.load(open(os.path.join(ASSETS, "rear_manifest.json"), encoding="utf-8"))
for name in ("RearDiffuser", "RearPanel"):
    V, F = read_obj(os.path.join(ASSETS, name + ".obj"))
    c = np.array(man[name]["center"])
    pieces.append((name, V[F] + c))

allT, owner = [], []
for i, (name, T) in enumerate(pieces):
    allT.append(T)
    owner += [i] * len(T)
allT = np.concatenate(allT)
owner = np.array(owner)
n = np.cross(allT[:, 1] - allT[:, 0], allT[:, 2] - allT[:, 0])
area2 = np.linalg.norm(n, axis=1)
ok = area2 > 1e-9
nu = np.zeros_like(n)
nu[ok] = n[ok] / area2[ok][:, None]
cen = allT.mean(axis=1)
lo, hi = allT.min(axis=1) - TOL, allT.max(axis=1) + TOL

# grid of 0.25 cells over the triangles' boxes
CELL = 0.25
grid = {}
for i in np.nonzero(ok)[0]:
    a = np.floor(lo[i] / CELL).astype(int)
    b = np.floor(hi[i] / CELL).astype(int)
    for x in range(a[0], b[0] + 1):
        for y in range(a[1], b[1] + 1):
            for z in range(a[2], b[2] + 1):
                grid.setdefault((x, y, z), []).append(i)


def project_area(t1, t2, normal):
    """Shared area of two triangles laid flat on the plane across normal (both projected), by clipping one by the other."""
    ax = np.argmax(np.abs(normal))
    keep = [k for k in range(3) if k != ax]
    p = [tuple(v[keep]) for v in t1]
    q = [tuple(v[keep]) for v in t2]

    def area(poly):
        s = 0.0
        for k in range(len(poly)):
            x1, y1 = poly[k]
            x2, y2 = poly[(k + 1) % len(poly)]
            s += x1 * y2 - x2 * y1
        return s / 2

    if area(p) < 0:
        p = p[::-1]
    if area(q) < 0:
        q = q[::-1]
    out = p
    for k in range(3):
        A, B = q[k], q[(k + 1) % 3]
        inp, out = out, []
        if not inp:
            break

        def side(P):
            return (B[0] - A[0]) * (P[1] - A[1]) - (B[1] - A[1]) * (P[0] - A[0])

        for m in range(len(inp)):
            P, Q = inp[m], inp[(m + 1) % len(inp)]
            sp, sq = side(P), side(Q)
            if sp >= 0:
                out.append(P)
            if (sp >= 0) != (sq >= 0):
                t = sp / (sp - sq)
                out.append((P[0] + (Q[0] - P[0]) * t, P[1] + (Q[1] - P[1]) * t))
    if len(out) < 3:
        return 0.0
    return abs(area(out)) / max(1e-9, abs(normal[ax]))


seen = set()
found = {}
for cell, ids in grid.items():
    m = len(ids)
    for x in range(m):
        i = ids[x]
        for y in range(x + 1, m):
            j = ids[y]
            key = (i, j) if i < j else (j, i)
            if key in seen:
                continue
            seen.add(key)
            if np.dot(nu[i], nu[j]) < 0.985:  # facing the same way (within 10 degrees)
                continue
            if np.any(lo[i] > hi[j]) or np.any(lo[j] > hi[i]):
                continue
            # the second triangle's corners within TOL of the first's plane (and some apart: shared triangles with the same corners are one surface)
            dist = np.abs((allT[j] - allT[i][0]) @ nu[i])
            if dist.max() > TOL:
                continue
            if np.allclose(np.sort(allT[i], axis=0), np.sort(allT[j], axis=0), atol=1e-4):
                continue  # the same triangle twice (a deliberate copy)
            a = project_area(allT[i], allT[j], nu[i])
            if a < MIN_OVERLAP:
                continue
            k2 = (pieces[owner[i]][0], pieces[owner[j]][0])
            f = found.setdefault(k2, {"pairs": 0, "area": 0.0, "where": []})
            f["pairs"] += 1
            f["area"] += a
            if len(f["where"]) < 4:
                f["where"].append(tuple(np.round((cen[i] + cen[j]) / 2, 2)) + (round(float(dist.max()), 4),))

for (a, b), f in sorted(found.items(), key=lambda kv: -kv[1]["area"]):
    print("%-14s %-14s pairs %4d  area %.4f  e.g. %s" % (a, b, f["pairs"], f["area"], f["where"]))
print("done", len(found), "kinds")
