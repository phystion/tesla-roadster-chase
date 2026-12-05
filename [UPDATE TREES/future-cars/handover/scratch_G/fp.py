# Run G: the first-person view from a row's eye against the car's own meshes (upload\<Car>\*.obj at their records' centres; the Glass is
# left out: KitCar.setInteriorView hides it in first person). Run F1's test: the camera at the eye, rest pitch -5 degrees, vertical FOV
# clamp(2 atan(tan 50 / aspect), 56, 74 + 10 x narrow) (+ 36 for zoom + speed), aspects phone 2.17, PC 16:9, tablet 4:3; a 64 x 36 ray grid
# over the frame (60 studs). Limits: nothing nearer than 0.6 (the nearest ray hit in view), at most 10 % of the rays above the horizon
# blocked. Also the nearest surface in any direction (the near plane is 0.1).
# python -I fp.py <future-cars dir> <Car> x y z [x y z ...]
import json, math, os, sys
import numpy as np

ROOT, CAR = sys.argv[1], sys.argv[2]
EYES = [np.array([float(v) for v in sys.argv[i:i + 3]]) for i in range(3, len(sys.argv), 3)]
rec = json.load(open(os.path.join(ROOT, "upload", "records.json")))
tris, roles = [], []
for role in ["Paint", "Trim", "Accent", "HeadLamp", "TailLamp", "Interior"]:
    c = np.array(rec[CAR + "/" + role]["center"])
    vs = []
    for l in open(os.path.join(ROOT, "upload", CAR, role + ".obj")):
        a = l.split()
        if not a:
            continue
        if a[0] == "v":
            vs.append([float(a[1]), float(a[2]), float(a[3])])
        elif a[0] == "f":
            idx = [int(t.split("/")[0]) - 1 for t in a[1:]]
            for i in range(1, len(idx) - 1):
                tris.append((idx[0], idx[i], idx[i + 1], len(vs)))
                roles.append(role)
    vs = np.array(vs) + c
    # resolve this role's faces now (indices are per file)
    for k in range(len(tris) - 1, -1, -1):
        t = tris[k]
        if len(t) == 4:
            tris[k] = (vs[t[0]], vs[t[1]], vs[t[2]])
        else:
            break
T0 = np.array([t[0] for t in tris])
E1 = np.array([t[1] for t in tris]) - T0
E2 = np.array([t[2] for t in tris]) - T0
roles = np.array(roles)


def cast(o, d):
    # Moller-Trumbore, every ray against every triangle; returns the nearest t (inf = none) and the role hit
    best = np.full(len(d), np.inf)
    who = np.array([""] * len(d), dtype=object)
    for s in range(0, len(T0), 500):
        e1, e2, t0 = E1[s:s + 500], E2[s:s + 500], T0[s:s + 500]
        p = np.cross(d[:, None, :], e2[None, :, :])
        det = np.einsum("ijk,jk->ij", p, e1)
        ok = np.abs(det) > 1e-12
        inv = np.where(ok, 1.0 / np.where(ok, det, 1), 0)
        tv = o - t0
        u = np.einsum("ijk,jk->ij", p, tv) * inv
        q = np.cross(tv, e1)
        v = np.einsum("ik,jk->ij", d, q) * inv
        t = np.einsum("jk,jk->j", e2, q)[None, :] * inv
        hit = ok & (u >= 0) & (v >= 0) & (u + v <= 1) & (t > 1e-6) & (t < 60)
        t = np.where(hit, t, np.inf)
        j = np.argmin(t, axis=1)
        tm = t[np.arange(len(d)), j]
        better = tm < best
        best = np.where(better, tm, best)
        who = np.where(better, roles[s + j], who)
    return best, who


def nearest_surface(o):
    # the least distance from o to any triangle (sampled every 0.02 on triangles within 2 studs)
    lo = np.minimum(np.minimum(T0, T0 + E1), T0 + E2)
    hi = np.maximum(np.maximum(T0, T0 + E1), T0 + E2)
    m = np.all((lo < o + 2) & (hi > o - 2), axis=1)
    best = np.inf
    for a, e1, e2 in zip(T0[m], E1[m], E2[m]):
        n = int(max(np.linalg.norm(e1), np.linalg.norm(e2), np.linalg.norm(e2 - e1)) / 0.02) + 1
        u, v = np.meshgrid(np.arange(n + 1), np.arange(n + 1))
        k = (u + v) <= n
        p = a + np.outer(u[k] / n, e1) + np.outer(v[k] / n, e2)
        best = min(best, np.min(np.linalg.norm(p - o, axis=1)))
    return best


def vfov(a):
    narrow = min(max((16 / 9 - a) / (16 / 9 - 4 / 3), 0), 1)
    return min(max(math.degrees(2 * math.atan(math.tan(math.radians(50)) / a)), 56), 74 + 10 * narrow)


pitch = math.radians(-5)
for eye in EYES:
    print("%s eye (%.3f, %.3f, %.3f): nearest surface any way %.3f" % (CAR, *eye, nearest_surface(eye)))
    for a in (2.17, 16 / 9, 4 / 3):
        for extra in (0, 36):
            V = vfov(a) + extra
            tv = math.tan(math.radians(V / 2))
            th = tv * a
            ds = []
            for i in range(64):
                for j in range(36):
                    d = np.array([-th + 2 * th * i / 63, -tv + 2 * tv * j / 35, -1.0])
                    d /= np.linalg.norm(d)
                    # pitch about x (nose down)
                    y = d[1] * math.cos(pitch) - d[2] * math.sin(pitch)
                    z = d[1] * math.sin(pitch) + d[2] * math.cos(pitch)
                    ds.append([d[0], y, z])
            ds = np.array(ds)
            t, who = cast(eye, ds)
            up = ds[:, 1] > 0
            hitn = np.isfinite(t)
            near = t[hitn].min() if hitn.any() else np.inf
            nearrole = who[np.argmin(t)] if hitn.any() else "-"
            blocked = (hitn & up).sum() / max(up.sum(), 1)
            byrole = {}
            for r in who[hitn & up]:
                byrole[r] = byrole.get(r, 0) + 1
            print("  aspect %.2f V %.1f: nearest hit %.3f (%s), above horizon blocked %.1f %% of %d %s, all %.0f %%"
                  % (a, V, near, nearrole, 100 * blocked, up.sum(), byrole, 100 * hitn.mean()))
            if (hitn & up).any():
                hp = eye + ds[hitn & up] * t[hitn & up][:, None]
                print("    blocked rays meet x %.2f .. %.2f, y %.2f .. %.2f, z %.2f .. %.2f" % (hp[:, 0].min(), hp[:, 0].max(), hp[:, 1].min(),
                      hp[:, 1].max(), hp[:, 2].min(), hp[:, 2].max()))
