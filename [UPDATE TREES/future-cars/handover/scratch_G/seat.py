# Run G: where the Roadster's driver sits in each new car in third person (no seat offset per body exists: every body rides on the
# Roadster's seat). In the visual's frame (road y = 0; the visual sits DriveConfig.RideHeight 2.2 under the chassis): VehicleService
# SEATS.DriverSeat (-1.3, -1.25, 0.6) chassis = (-1.3, 0.95, 0.6); the seat of the pants at MinButt -1.02 = y 1.18; a seated head's top
# at most MaxHead 1.98 = y 4.18 (taller avatars are scaled down to it); the Roadster's own first-person eye (-1.3, 3.45, 1.05) stands for
# the head of a default-size driver (its top ~0.5 over the eye). For each point: what is straight above (roof / glass), below (floor),
# and out to the left (door), from every mesh incl. the Glass.
# python -I seat.py <future-cars dir> <Car>
import json, os, sys
import numpy as np

ROOT, CAR = sys.argv[1], sys.argv[2]
rec = json.load(open(os.path.join(ROOT, "upload", "records.json")))
T0, E1, E2, RL = [], [], [], []
for role in ["Paint", "Trim", "Accent", "HeadLamp", "TailLamp", "Glass", "Interior"]:
    c = np.array(rec[CAR + "/" + role]["center"])
    vs = []
    fs = []
    for l in open(os.path.join(ROOT, "upload", CAR, role + ".obj")):
        a = l.split()
        if not a:
            continue
        if a[0] == "v":
            vs.append([float(a[1]), float(a[2]), float(a[3])])
        elif a[0] == "f":
            idx = [int(t.split("/")[0]) - 1 for t in a[1:]]
            for i in range(1, len(idx) - 1):
                fs.append((idx[0], idx[i], idx[i + 1]))
    vs = np.array(vs) + c
    for f in fs:
        T0.append(vs[f[0]])
        E1.append(vs[f[1]] - vs[f[0]])
        E2.append(vs[f[2]] - vs[f[0]])
        RL.append(role)
T0, E1, E2, RL = np.array(T0), np.array(E1), np.array(E2), np.array(RL)


def hits(o, d):
    # every hit along the ray (distance, role), nearest first
    p = np.cross(d, E2)
    det = np.einsum("jk,jk->j", p, E1)
    ok = np.abs(det) > 1e-12
    inv = np.where(ok, 1.0 / np.where(ok, det, 1), 0)
    tv = o - T0
    u = np.einsum("jk,jk->j", p, tv) * inv
    q = np.cross(tv, E1)
    v = (q @ d) * inv
    t = np.einsum("jk,jk->j", E2, q) * inv
    m = ok & (u >= 0) & (v >= 0) & (u + v <= 1) & (t > 1e-6)
    order = np.argsort(t[m])
    return list(zip(t[m][order], RL[m][order]))


POINTS = [
    ("seat of the pants", np.array([-1.3, 1.18, 0.6])),
    ("default driver's eye (the Roadster's FP eye)", np.array([-1.3, 3.45, 1.05])),
    ("default head top (eye + 0.5)", np.array([-1.3, 3.95, 1.0])),
    ("tallest head top allowed (MaxHead)", np.array([-1.3, 4.18, 0.9])),
]
print(CAR)
for name, p in POINTS:
    up = hits(p, np.array([0, 1.0, 0]))
    dn = hits(p, np.array([0, -1.0, 0]))
    lf = hits(p, np.array([-1.0, 0, 0]))
    fw = hits(p, np.array([0, 0, -1.0]))
    f = lambda h: "%.3f %s (%d crossings)" % (h[0][0], h[0][1], len(h)) if h else "nothing"
    print("  %-46s (%.2f, %.2f, %.2f): up %s | down %s | left %s | forward %s" % (name, *p, f(up), f(dn), f(lf), f(fw)))
