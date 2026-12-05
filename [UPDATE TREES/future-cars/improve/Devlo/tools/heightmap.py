"""Heightmap of a set of OBJs seen from above (the first opaque hit's y and its role), for planning; two parts:
  blender --background --python tools/heightmap.py -- --set DIR --out JSON [--x0 -2.6 --x1 2.6 --z0 -1 --z1 3.6 --step 0.02]
  python tools/heightmap.py --draw JSON --out PNG [--levels 3.3,3.5,3.7,3.83,3.93,4.0]
"""
import json, math, os, sys

A = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else sys.argv[1:]


def opt(n, d=None):
    return A[A.index(n) + 1] if n in A else d


ROLES = ("Paint", "Trim", "Accent", "HeadLamp", "TailLamp", "Interior")


def grab():
    import numpy as np
    sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
    import carlib as C
    parts, names = [], []
    for k, r in enumerate(ROLES):
        p = os.path.join(opt("--set"), r + ".obj")
        if os.path.exists(p):
            parts.append(C.obj_part(p, k))
    allp = C.join_parts(parts)
    tree = C.bvh(allp)
    x0, x1, z0, z1, st = (float(opt(k, d)) for k, d in (("--x0", -2.6), ("--x1", 2.6), ("--z0", -1.0), ("--z1", 3.6), ("--step", 0.02)))
    xs, zs = np.arange(x0, x1 + 1e-9, st), np.arange(z0, z1 + 1e-9, st)
    H, R = [], []
    for z in zs:
        hr, rr = [], []
        for x in xs:
            h = tree.ray_cast((x, 9.0, z), (0, -1, 0))
            if h[0] is None:
                hr.append(None); rr.append(-1)
            else:
                hr.append(round(h[0][1], 3)); rr.append(int(allp.mi[h[2]]))
        H.append(hr); R.append(rr)
    json.dump({"xs": xs.round(3).tolist(), "zs": zs.round(3).tolist(), "H": H, "R": R, "roles": ROLES}, open(opt("--out"), "w"))
    print("heightmap", len(zs), "x", len(xs))


def draw():
    import numpy as np
    from PIL import Image, ImageDraw
    d = json.load(open(opt("--draw")))
    xs, zs = np.array(d["xs"]), np.array(d["zs"])
    H = np.array([[v if v is not None else np.nan for v in row] for row in d["H"]])
    S = 4      # pixels per sample
    lo, hi = 2.9, 4.25
    img = Image.new("RGB", (len(xs) * S, len(zs) * S), (255, 255, 255))
    px = img.load()
    for j in range(len(zs)):
        for i in range(len(xs)):
            h = H[j, i]
            if np.isnan(h):
                c = (255, 255, 255)
            else:
                t = min(max((h - lo) / (hi - lo), 0), 1)
                c = (int(40 + 200 * t), int(60 + 120 * (1 - abs(t - 0.5) * 2)), int(220 - 190 * t))
            for a in range(S):
                for b in range(S):
                    px[i * S + a, j * S + b] = c
    dr = ImageDraw.Draw(img)
    levels = [float(v) for v in opt("--levels", "3.3,3.5,3.7,3.83,3.93,4.0,4.1").split(",")]
    for lv in levels:
        for j in range(len(zs) - 1):
            for i in range(len(xs) - 1):
                a, b, c_ = H[j, i], H[j, i + 1], H[j + 1, i]
                if not np.isnan(a) and not np.isnan(b) and (a - lv) * (b - lv) < 0:
                    px[i * S + S, j * S] = (0, 0, 0)
                if not np.isnan(a) and not np.isnan(c_) and (a - lv) * (c_ - lv) < 0:
                    px[i * S, j * S + S] = (0, 0, 0)

    def P(x, z):
        return ((x - xs[0]) / (xs[1] - xs[0]) * S, (z - zs[0]) / (zs[1] - zs[0]) * S)
    for gx in np.arange(math.ceil(xs[0] * 2) / 2, xs[-1], 0.5):
        dr.line([P(gx, zs[0]), P(gx, zs[-1])], fill=(120, 120, 120))
        dr.text(P(gx + 0.02, zs[0] + 0.05), "%.1f" % gx, fill=(0, 0, 0))
    for gz in np.arange(math.ceil(zs[0] * 2) / 2, zs[-1], 0.5):
        dr.line([P(xs[0], gz), P(xs[-1], gz)], fill=(120, 120, 120))
        dr.text(P(xs[0] + 0.02, gz + 0.02), "z %.1f" % gz, fill=(0, 0, 0))
    # the head boxes and the capsule heads in plan
    for sx in (-1, 1):
        dr.rectangle([P(sx * 1.3 - 0.55, 0.57), P(sx * 1.3 + 0.55, 1.67)], outline=(255, 120, 0), width=2)
        c = P(sx * 1.3, 1.38); r = 0.65 / (xs[1] - xs[0]) * S
        dr.ellipse([c[0] - r, c[1] - r, c[0] + r, c[1] + r], outline=(255, 0, 140), width=2)
    for extra in [e for e in (opt("--poly") or "").split(";") if e]:
        pts = [tuple(float(v) for v in q.split(",")) for q in extra.split(" ")]
        dr.line([P(*p) for p in pts + pts[:1]], fill=(0, 160, 0), width=2)
    dr.text((6, img.height - 14), "from above, nose at the top (z down); colour: y %.2f (blue) .. %.2f (red); contours %s" % (lo, hi, levels), fill=(0, 0, 0))
    img.save(opt("--out"))
    print("wrote", opt("--out"), img.size)


if opt("--draw"):
    draw()
else:
    grab()
