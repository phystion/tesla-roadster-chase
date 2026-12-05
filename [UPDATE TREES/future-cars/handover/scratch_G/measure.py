# Run G: the glow outline numbers of Nightfall / Solara from the uploaded meshes (upload\<Car>\*.obj, each centred on its box; placed at
# its records.json `center` = the template's frame: nose -Z, road y = 0). z slices every 0.02 cut through every triangle of the body roles.
# python -I measure.py <project future-cars dir>
import json, sys, os

ROOT = sys.argv[1]
ROLES = ["Paint", "Trim", "Accent", "HeadLamp", "TailLamp", "Glass", "Interior"]
rec = json.load(open(os.path.join(ROOT, "upload", "records.json")))


def load(car, role):
    c = rec[car + "/" + role]["center"]
    vs, tris = [], []
    for l in open(os.path.join(ROOT, "upload", car, role + ".obj")):
        a = l.split()
        if not a:
            continue
        if a[0] == "v":
            vs.append((float(a[1]) + c[0], float(a[2]) + c[1], float(a[3]) + c[2]))
        elif a[0] == "f":
            idx = [int(t.split("/")[0]) - 1 for t in a[1:]]
            for i in range(1, len(idx) - 1):
                tris.append((vs[idx[0]], vs[idx[i]], vs[idx[i + 1]]))
    return tris


def cut(tris, z):
    # the slice's segments' points (each edge crossing z, and the segment sampled every 0.02)
    pts = []
    for t in tris:
        cr = []
        for i in range(3):
            p, q = t[i], t[(i + 1) % 3]
            if (p[2] - z) * (q[2] - z) < 0 or p[2] == z:
                s = (z - p[2]) / (q[2] - p[2]) if q[2] != p[2] else 0
                cr.append((p[0] + s * (q[0] - p[0]), p[1] + s * (q[1] - p[1])))
        if len(cr) >= 2:
            a, b = cr[0], cr[1]
            n = max(1, int(((a[0] - b[0]) ** 2 + (a[1] - b[1]) ** 2) ** 0.5 / 0.02))
            for k in range(n + 1):
                pts.append((a[0] + (b[0] - a[0]) * k / n, a[1] + (b[1] - a[1]) * k / n))
    return pts


def run(car):
    tris = []
    for r in ROLES:
        if car + "/" + r in rec:
            tris += load(car, r)
    zs = [v[2] for t in tris for v in t]
    xs = [abs(v[0]) for t in tris for v in t]
    ys = [v[1] for t in tris for v in t]
    front, back, halfX = min(zs), max(zs), max(xs)
    print(car, "front %.3f back %.3f halfX %.3f  y %.3f .. %.3f" % (front, back, halfX, min(ys), max(ys)))
    prof = {}
    z = round(front + 0.01, 2)
    while z < back:
        pts = cut(tris, z)
        if pts:
            half = max(abs(p[0]) for p in pts)
            low = min(p[1] for p in pts)
            prof[z] = (half, low, pts)
        z = round(z + 0.02, 2)
    return front, back, halfX, prof


def half_at(prof, z):
    k = min(prof, key=lambda q: abs(q - z))
    return prof[k][0]


def corner_fit(prof, front, back, halfX):
    # the largest corner radius whose rounded rectangle (half halfX, ends front / back) still holds the plan at every slice
    best = {}
    for end, sgn in (("front", 1), ("back", -1)):
        e = front if end == "front" else back
        c = 0.05
        ok_c = 0
        while c <= halfX:
            good = True
            for z, (h, _, _) in prof.items():
                d = (z - e) * sgn
                if d < c:
                    w = halfX - c + (c * c - (c - d) ** 2) ** 0.5 if d >= 0 else 0
                    if w + 1e-3 < h:
                        good = False
                        break
            if good:
                ok_c = c
            c = round(c + 0.05, 2)
        best[end] = ok_c
    return best


def underside(prof, z0, z1, xin, xout):
    # lowest y of the body between z0..z1 for |x| in xin..xout
    lo = 99
    for z, (h, _, pts) in prof.items():
        if z0 <= z <= z1:
            for p in pts:
                if xin <= abs(p[0]) <= xout:
                    lo = min(lo, p[1])
    return lo


for car in sys.argv[2:] if len(sys.argv) > 2 else ["Nightfall", "Solara"]:
    front, back, halfX, prof = run(car)
    print(" corner fit (largest radius that holds the plan):", corner_fit(prof, front, back, halfX))
    print(" plan half at nose+0.75 %.3f, tail-0.15 %.3f" % (half_at(prof, front + 0.75), half_at(prof, back - 0.15)))
    # the plan and underside along the car, every 0.5
    for zz in [x * 0.5 for x in range(int(front * 2), int(back * 2) + 1)]:
        k = min(prof, key=lambda q: abs(q - zz))
        h, low, pts = prof[k]
        outer = [p[1] for p in pts if abs(p[0]) >= h - 0.7]
        print("  z %6.2f half %.3f low %.3f low(outer 0.7) %.3f" % (k, h, low, min(outer) if outer else -1))
    if car == "Nightfall":
        z0, z1 = -4.9 + 0.92 + 0.15, 4.85 - 0.92 - 0.15
    else:
        # the wheel wells at the sill: slices where the outer 0.7 of the plan has no body under y 1.0
        wells = [z for z, (h, _, pts) in prof.items() if not [p for p in pts if abs(p[0]) >= h - 0.7 and p[1] < 1.0]]
        fw = [z for z in wells if z < 0]
        rw = [z for z in wells if z > 0]
        print(" front well z %.2f .. %.2f, rear well z %.2f .. %.2f" % (min(fw), max(fw), min(rw), max(rw)))
        z0, z1 = max(fw) + 0.15, min(rw) - 0.15
    if z0 is not None:
        narrow = min(h for z, (h, _, _) in prof.items() if z0 <= z <= z1)
        sx = narrow - 0.3
        print(" side z %.2f .. %.2f: narrowest plan %.3f -> sillX %.3f; underside at |x| sillX+-0.2: %.3f; nose underside (front..+1) %.3f; tail underside (back-1..back) %.3f"
              % (z0, z1, narrow, sx, underside(prof, z0, z1, sx - 0.2, sx + 0.2), underside(prof, front, front + 1, 0, 3), underside(prof, back - 1, back, 0, 3)))
