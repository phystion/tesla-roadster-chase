# No clipping: what can be seen of the insides from outside? An id buffer from 48 cameras all round and above the car, lid shut and lid up. Glass counts as opaque here (near-black at 0.02), one-sided faces as Roblox draws them.
# Anything of the cabin, or of the wing's cavity with the lid shut, in the picture is poking through or showing through a gap.
import json, os, sys, numpy as np
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
CAR = r"C:\Users\physt\Desktop\Roblox Games\Fast Games\Roadster Escape\[UPDATE TREES\car\assets"
CAR = os.environ.get("CLIP_ASSETS", CAR)  # another folder of RearDiffuser / RearPanel / FrontMouth OBJs (a backup such as pre_v11)
INT =r"C:\Users\physt\Desktop\Roblox Games\Fast Games\Roadster Escape\assets\interior"
WHEELS = r"C:\Users\physt\Desktop\Roblox Games\Fast Games\Roadster Escape\assets\wheels"
d = json.load(open(os.path.join(HERE, "dump", sys.argv[1] if len(sys.argv) > 1 else "v6.json"), encoding="utf-8"))
def group(name):
    g = d["groups"][name]
    return name, np.array(g["verts"], float).reshape(-1, 3), np.array(g["tris"], int).reshape(-1, 3)
def obj(path, name, at=None, R=None):
    pos, tris, center = [], [], np.zeros(3)
    for line in open(path, encoding="ascii"):
        if line.startswith("v "):
            pos.append([float(x) for x in line.split()[1:4]])
        elif line.startswith("f "):
            tris.append([int(t.split("/")[0]) - 1 for t in line.split()[1:4]])
        elif line.startswith("# center"):
            center = np.array([float(x) for x in line.split()[2:5]])
    v = np.array(pos)
    if at is None:
        v = v + center
    else:
        if R is not None:
            v = v @ R.T
        v = v + np.array(at)
    return name, v, np.array(tris)
TILT = np.array([[1, 0, 0], [0, 0.939693, 0.34202], [0, -0.34202, 0.939693]])
CABIN = {"CabinShell": ((0, 2.089149, -0.640379), None), "CabinTrim": ((-0.463175, 1.941736, -0.621862), None), "CabinLeather": ((0, 2.149157, 0.971818), None),
         "DoorTrimL": ((-2.728386, 1.85, -0.21), None), "DoorTrimR": ((2.728386, 1.85, -0.21), None),
         "YokeSoft": ((-1.3, 2.592825, -0.357292), TILT), "YokeMetal": ((-1.3, 2.580818, -0.371642), TILT), "MirrorMount": ((0.007548, 3.768236, -0.721229), None)}
body = [group(n) for n in d["groups"] if n not in ("WingBlade", "WingUnder", "GlassDeck")]
# (eleventh version) GlassDeck holds the deck's glass (behind z 4.1) and the glass-look strips under every glass seam and edge: split them, so a strip
# showing through the paint counts on its own ("Backers"). The cut glass pieces and GlassShut are the same surface; both stay in, the check treats glass as opaque.
if "GlassDeck" in d["groups"]:
    _n, _v, _t = group("GlassDeck")
    _c = _v[_t].mean(axis=1)
    _deck = _c[:, 2] > 4.05
    body.append(("GlassDeck", _v, _t[_deck]))
    body.append(("Backers", _v, _t[~_deck]))
rear = [obj(os.path.join(CAR, n + ".obj"), n) for n in ("RearDiffuser", "RearPanel", "FrontMouth")]
cabin = [obj(os.path.join(INT, n + ".obj"), n, at, R) for n, (at, R) in CABIN.items()]
def box(name, a, b):
    xs, ys, zs = (a[0], b[0]), (a[1], b[1]), (a[2], b[2])
    v = np.array([(x, y, z) for x in xs for y in ys for z in zs], float)
    q = [(0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3)]
    t, c = [], v.mean(0)
    for f in q:
        for tr in ((f[0], f[1], f[2]), (f[0], f[2], f[3])):
            n = np.cross(v[tr[1]] - v[tr[0]], v[tr[2]] - v[tr[0]])
            if n @ (v[tr[0]] - c) < 0:
                tr = (tr[0], tr[2], tr[1])
            t.append(tr)
    return name, v, np.array(t)
zl = 6.9 - 0.31 * (3.24 - 3.1)
parts = [box("LampBand", (-3.17, 2.96, zl - 0.09), (3.17, 3.2, zl)), box("Lens", (-3.16, 3.03, zl), (3.16, 3.17, zl + 0.02)), box("RearHole", (-2.7, 0.39, 5.70), (2.7, 1.63, 5.72))]
for e in d.get("strips", []):
    if e["name"] not in ("TailBlock", "TailRed", "Plate", "LED"):
        parts.append(box(e["name"], e["a"], e["b"]))
for z, front in ((d["P"]["ZF"], True), (d["P"]["ZR"], False)):
    for side in (1, -1):
        n, v, t = obj(os.path.join(WHEELS, "WheelTyre.obj"), "Tyre", (0, 0, 0))
        if not front:
            v = v * np.array([d["P"]["TWR"] / d["P"]["TW"], 1, 1])
        if side < 0:
            v = v * np.array([-1, 1, -1])
        parts.append(("Tyre", v + np.array([side * d["P"]["WX"], d["P"]["RW"], z]), t))
rear = rear + parts
lid = group("WingBlade")
under = group("WingUnder")
# the lid raised (Visuals WING: meshLift, meshBack, meshAoa, about its front edge)
# (eleventh version: the tenth's pose, WING meshLift 0.8, meshBack 0.45, meshAoa -8, about Visuals' pivot (0, edgeY(0, 5.66), 5.66) = the lowered deck's 3.308; the sixth's 0.337 / 1.25 / -11.6 about 3.385 until then)
piv = np.array([0, 3.308, 5.66]); a = np.radians(-8.0); c, s = np.cos(a), np.sin(a)
Rx = np.array([[1, 0, 0], [0, c, -s], [0, s, c]])
def up(m):
    return m[0], (m[1] - piv) @ Rx.T + piv + np.array([0, 0.8, 0.45]), m[2]
def lookat(eye, at):
    f = at - eye; f /= np.linalg.norm(f)
    r = np.cross(f, [0, 1, 0]); r /= np.linalg.norm(r)
    u = np.cross(r, f)
    return np.array([r, -u, f])
W, H = 440, 300
def idbuf(meshes, eye, at, focal):
    R = lookat(eye, at); t = -R @ eye
    zb = np.full((H, W), 1e18); ib = np.full((H, W), -1, int)
    for mi, (name, v, tr) in enumerate(meshes):
        V = (R @ v.T).T + t
        px = focal * V[:, 0] / V[:, 2] + W / 2; py = focal * V[:, 1] / V[:, 2] + H / 2; z = V[:, 2]
        n = np.cross(v[tr[:, 1]] - v[tr[:, 0]], v[tr[:, 2]] - v[tr[:, 0]])
        front = np.einsum("ij,ij->i", n, eye - v[tr[:, 0]]) > 0
        for k in np.nonzero(front)[0]:
            a, b, c = tr[k]
            xs = (px[a], px[b], px[c]); ys = (py[a], py[b], py[c])
            x0, x1 = max(int(min(xs)), 0), min(int(max(xs)) + 1, W - 1)
            y0, y1 = max(int(min(ys)), 0), min(int(max(ys)) + 1, H - 1)
            if x0 > x1 or y0 > y1:
                continue
            det = (ys[1] - ys[2]) * (xs[0] - xs[2]) + (xs[2] - xs[1]) * (ys[0] - ys[2])
            if abs(det) < 1e-9:
                continue
            gx, gy = np.meshgrid(np.arange(x0, x1 + 1) + 0.5, np.arange(y0, y1 + 1) + 0.5)
            l0 = ((ys[1] - ys[2]) * (gx - xs[2]) + (xs[2] - xs[1]) * (gy - ys[2])) / det
            l1 = ((ys[2] - ys[0]) * (gx - xs[2]) + (xs[0] - xs[2]) * (gy - ys[2])) / det
            l2 = 1 - l0 - l1
            ins = (l0 >= 0) & (l1 >= 0) & (l2 >= 0)
            if not ins.any():
                continue
            zz = l0 * z[a] + l1 * z[b] + l2 * z[c]
            sub = zb[y0:y1 + 1, x0:x1 + 1]
            vis = ins & (zz < sub)
            if vis.any():
                sub[vis] = zz[vis]
                ib[y0:y1 + 1, x0:x1 + 1][vis] = mi
    return ib, zb, R, t
def sweep(meshes, label, watch):
    names = [m[0] for m in meshes]
    tot = {n: 0 for n in watch}; worst = {n: (0, None) for n in watch}
    at = np.array([0, 2.0, 0.3]); dist = 34; focal = 34 * 13.0
    for elev in (6, 20, 40, 65):
        for az in range(0, 360, 30):
            e, a2 = np.radians(elev), np.radians(az)
            eye = at + dist * np.array([np.cos(e) * np.sin(a2), np.sin(e), np.cos(e) * np.cos(a2)])
            ib, zb, R, t = idbuf(meshes, eye, at, focal)
            ids, cnt = np.unique(ib[ib >= 0], return_counts=True)
            for i, c2 in zip(ids, cnt):
                n = names[i]
                if n in tot:
                    tot[n] += int(c2)
                    if c2 > worst[n][0]:
                        ys, xs = np.nonzero(ib == i)
                        zz = zb[ys, xs]
                        P = np.c_[(xs + 0.5 - W / 2) / focal * zz, (ys + 0.5 - H / 2) / focal * zz, zz]
                        X = (P - t) @ R
                        worst[n] = (int(c2), "elev %d az %d x %.2f..%.2f y %.2f..%.2f z %.2f..%.2f" % (elev, az, X[:, 0].min(), X[:, 0].max(), X[:, 1].min(), X[:, 1].max(), X[:, 2].min(), X[:, 2].max()))
    print(label)
    for n in watch:
        print("   %-13s %6d px in all  worst %s" % (n, tot[n], worst[n]))
cab = ["CabinShell", "CabinTrim", "CabinLeather", "DoorTrimL", "DoorTrimR", "YokeSoft", "YokeMetal", "MirrorMount", "Cabin", "DoorCardL", "DoorCardR"]
sweep(body + rear + cabin + [lid], "lid shut (the deck whole):", cab + ["WingWell", "WingHole", "Backers"])
sweep(body + rear + cabin + [up(lid), up(under)], "lid up:", cab)
