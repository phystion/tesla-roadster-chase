# Contract T1 (plan only): working looks at the world from the dump (tools/t1_data/world.json) + contract X's land grid,
# for choosing places. Not the deliverable (that is t1_plan.py). Read only; writes PNGs into the scratch folder given.
#   python -I tools/t1_look.py <out.png> [x0 z0 x1 z1] [px_width]
import json, os, sys, math, csv
import numpy as np
from PIL import Image, ImageDraw, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
MX = os.path.dirname(HERE)
W = json.load(open(os.path.join(HERE, "t1_data", "world.json")))
X0, Z0, STEP, NX, NZ = -19200, -10304, 32, 1357, 658
xd = os.path.join(HERE, "x_dump")
land = np.fromfile(os.path.join(xd, "land32.f32"), dtype="<f4").reshape(NZ, NX)
out = sys.argv[1]
if len(sys.argv) >= 6:
    bx0, bz0, bx1, bz1 = [float(v) for v in sys.argv[2:6]]
else:
    bx0, bz0, bx1, bz1 = -19200, -10300, 24200, 10700
PXW = int(sys.argv[6]) if len(sys.argv) >= 7 else 2400
S = (bx1 - bx0) / PXW
PXH = int((bz1 - bz0) / S)


def P(x, z):
    return ((x - bx0) / S, (z - bz0) / S)


def font(n, bold=False):
    for f in (("arialbd.ttf" if bold else "arial.ttf"), "DejaVuSans.ttf"):
        try:
            return ImageFont.truetype(f, n)
        except Exception:
            pass
    return ImageFont.load_default()


img = Image.new("RGB", (PXW, PXH), (196, 222, 240))
px = img.load()
for j in range(PXH):
    z = bz0 + (j + 0.5) * S
    iz = int((z - Z0) / STEP)
    if iz < 0 or iz >= NZ:
        continue
    for i in range(PXW):
        x = bx0 + (i + 0.5) * S
        ix = int((x - X0) / STEP)
        if 0 <= ix < NX and land[iz, ix] < 0:
            px[i, j] = (226, 230, 214)
d = ImageDraw.Draw(img)
COL = {"south": (200, 120, 60), "main": (90, 90, 90), "west": (60, 90, 170), "east": (60, 150, 150), "sky": (170, 120, 200), "rural": (150, 140, 110)}
for r, R in W["regions"].items():
    for ch in R["chains"]:
        pts = [P(p[0], p[2]) for p in ch["pts"]]
        if len(pts) < 2:
            continue
        c = COL.get(r, (0, 0, 0))
        if ch.get("raised"):
            c = (200, 60, 60)
        d.line(pts, fill=c, width=max(1, int(ch["width"] / S)))
# the old map's roads (src RoadNetwork edges not in any layout: draw all edges thin)
nodes = W["roads"]["nodes"]
for e in W["roads"]["edges"]:
    a, b = nodes.get(e[0]), nodes.get(e[1])
    if a and b:
        d.line([P(a[0], a[2]), P(b[0], b[2])], fill=(120, 120, 120), width=1)
f = font(max(9, int(11 * 2400 / PXW * (1 if PXW >= 2400 else 1))), False)
fb = font(12, True)
# quest people
M = W["places"].get("missions", {})
spots = M.get("Spots") or M.get("spots") or {}
for name, s in spots.items():
    cf = s.get("cf") if isinstance(s, dict) else None
    if isinstance(cf, dict) and "cf" in cf:
        x, z = cf["cf"][0], cf["cf"][2]
    else:
        continue
    q = P(x, z)
    if 0 <= q[0] < PXW and 0 <= q[1] < PXH:
        d.ellipse([q[0] - 4, q[1] - 4, q[0] + 4, q[1] + 4], fill=(230, 120, 0))
        d.text((q[0] + 5, q[1] - 6), name.replace("spot_", ""), fill=(160, 80, 0), font=f)
# obstacles (banks, stores, stunt pieces, stops, windmills)
with open(os.path.join(MX, "reports", "X_obstacles_from_studio.csv"), newline="") as fh:
    for row in csv.DictReader(fh):
        x, z = float(row["centre_x"]), float(row["centre_z"])
        sx, sz = float(row["box_size_x"]), float(row["box_size_z"])
        q0, q1 = P(x - sx / 2, z - sz / 2), P(x + sx / 2, z + sz / 2)
        col = {"Bank": (200, 30, 30), "Store": (200, 30, 150)}.get(row["kind"], (120, 60, 160))
        d.rectangle([min(q0[0], q1[0]), min(q0[1], q1[1]), max(q0[0], q1[0]) + 1, max(q0[1], q1[1]) + 1], outline=col)
        q = P(x, z)
        if 0 <= q[0] < PXW and 0 <= q[1] < PXH:
            d.text((q[0] + 3, q[1] + 2), row["name"], fill=col, font=f)
# activities (G2)
acts = W["places"].get("activities") or {}
items = acts.items() if isinstance(acts, dict) else enumerate(acts)
for k, a in items:
    if not isinstance(a, dict):
        continue
    ap = a.get("apron") or a.get("at") or a.get("pos")
    if isinstance(ap, list) and len(ap) >= 3:
        q = P(ap[0], ap[2])
    elif isinstance(ap, dict) and "cf" in ap:
        q = P(ap["cf"][0], ap["cf"][2])
    else:
        continue
    d.rectangle([q[0] - 4, q[1] - 4, q[0] + 4, q[1] + 4], fill=(0, 150, 150))
    d.text((q[0] + 5, q[1] + 2), str(a.get("name") or a.get("id") or k), fill=(0, 110, 110), font=f)
# rural places
for p in W["regions"]["rural"].get("places", []):
    q = P(p["front"][0], p["front"][2])
    if 0 <= q[0] < PXW and 0 <= q[1] < PXH:
        d.rectangle([q[0] - 2, q[1] - 2, q[0] + 2, q[1] + 2], fill=(110, 100, 60))
        d.text((q[0] + 3, q[1] - 10), p["id"], fill=(110, 100, 60), font=f)
# grid
step = 500 if (bx1 - bx0) < 8000 else 2000
for gx in range(int(math.ceil(bx0 / step)) * step, int(bx1), step):
    q = P(gx, bz0)
    d.line([q, (q[0], PXH)], fill=(170, 170, 200), width=1)
    d.text((q[0] + 2, 2), str(gx), fill=(90, 90, 140), font=f)
for gz in range(int(math.ceil(bz0 / step)) * step, int(bz1), step):
    q = P(bx0, gz)
    d.line([q, (PXW, q[1])], fill=(170, 170, 200), width=1)
    d.text((2, q[1] + 2), str(gz), fill=(90, 90, 140), font=f)
img.save(out)
print("written", out, PXW, PXH, "scale", S)
