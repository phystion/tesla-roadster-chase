# tools/f2_look_junction.py (contract F2): a top-down picture of one slip join as the dump has it (decks, slip pieces,
# barriers, the nose, bays, pads) with the slip curves of the road data. Read only; writes a PNG where it is told.
#   python -I tools/f2_look_junction.py <side index 1..79 | node name> <out.png> [half window, default 170]
import sys, os, math
import numpy as np
from PIL import Image, ImageDraw
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import f2_geom as G

rows = G.load_dump()
net = G.load_net()
key = sys.argv[1]
out = sys.argv[2]
HW = float(sys.argv[3]) if len(sys.argv) > 3 else 170.0
sides = net["sides"]
side = None
if "," in key:
    # an arbitrary centre "x,z"
    x, z = (float(v) for v in key.split(","))
    side = {"J": [x, 0.0, z], "S": [x, 0.0, z], "node": "point", "street": key, "edge": {"width": 0, "road": "-"}, "inEdge": {"width": 0}}
elif key.isdigit():
    side = sides[int(key) - 1]
else:
    for s in sides:
        if s["node"] == key or s["street"] == key:
            side = s
            break
assert side, "no such side"
J = np.array(side["J"])
SCALE = 4.0  # px per stud
N = int(2 * HW * SCALE)
img = Image.new("RGB", (N, N), (34, 70, 40))
d = ImageDraw.Draw(img)


def px(x, z):
    return ((x - J[0] + HW) * SCALE, (z - J[2] + HW) * SCALE)


def near(b):
    return abs(b.p[0] - J[0]) < HW + 60 and abs(b.p[2] - J[2]) < HW + 60


col = {"deck": (110, 110, 112), "slip": (80, 80, 84), "barrier": (230, 60, 60), "nose": (255, 0, 255), "bay": (240, 160, 40), "pad": (60, 220, 255)}
order = ["deck", "slip", "bay", "pad", "barrier", "nose"]
allb = G.boxes(rows)
for k in order:
    for b in allb:
        if b.k != k or not near(b):
            continue
        poly = [px(x, z) for x, z in b.footprint()]
        if len(poly) >= 3:
            if k in ("deck", "slip"):
                d.polygon(poly, fill=col[k], outline=(60, 60, 60))
            else:
                d.polygon(poly, fill=col[k])
for c in net["curves"]:
    if c["node"] == side["node"] and c["street"] == side["street"]:
        pts = [px(p[0], p[2]) for p in c["pts"]]
        d.line(pts, fill=(255, 255, 0) if c["kind"] == "exit" else (0, 255, 120), width=1)
d.ellipse([px(J[0] - 2, J[2] - 2), px(J[0] + 2, J[2] + 2)], fill=(255, 255, 255))
S = side["S"]
d.line([px(J[0], J[2]), px(S[0], S[2])], fill=(255, 255, 255), width=1)
# a 50-stud scale bar
d.line([(10, N - 12), (10 + 50 * SCALE, N - 12)], fill=(255, 255, 255), width=3)
d.text((12, N - 30), "50 studs  %s | %s  road w %s  hw w %s" % (side["node"], side["street"], side["edge"]["width"], side["inEdge"]["width"]), fill=(255, 255, 255))
img.save(out)
print("saved", out, "J", J, "street", side["street"], "edge", side["edge"]["road"], side["edge"]["width"])
