"""The top-down drawing of the map update's layout, from the data (PIL; matplotlib is not installed here).
  python draw_layout.py [heights.csv] [network.json] [rail.json] [out.png] [scale]
Old roads grey, new roads by kind, tunnels dashed, rail, sites, the old and new bounds. Also prints every new
chain's length."""
import json
import math
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from draw_terrain import Canvas, read_heights, terrain_image  # noqa: E402

RECV = os.path.join(HERE, "recv")
args = sys.argv[1:]
hpath = args[0] if len(args) > 0 else os.path.join(RECV, "heights.csv")
npath = args[1] if len(args) > 1 else os.path.join(RECV, "network.json")
rpath = args[2] if len(args) > 2 else os.path.join(RECV, "rail.json")
out = args[3] if len(args) > 3 else os.path.join(HERE, "..", "shots", "layout.png")
scale = float(args[4]) if len(args) > 4 else 0.2

H, W, grid = read_heights(hpath)
view = (-4300, 5300, -5300, 3700)
im = terrain_image(H, W, grid, view, scale)
c = Canvas(im, view, scale)
c.grid(500)
net = json.load(open(npath))
nodes = net["nodes"]
exp = net.get("expansion", {})
first_new = exp.get("FirstEdge", 10 ** 9)

OLD = (120, 120, 124, 255)
COL = {"highway": (235, 60, 50, 255), "blvd": (255, 170, 40, 255), "road": (250, 240, 120, 255), "dirt": (190, 130, 70, 255),
       "tunnel": (60, 220, 255, 255), "air": (255, 120, 220, 255)}


def style(e):
    if e.get("deck") == "tunnel":
        return COL["tunnel"], 5
    if e.get("deck") == "air":
        return COL["air"], 4 if e["kind"] == "highway" else 3
    if e["kind"] == "highway":
        return COL["highway"], 5
    if e["kind"] == "dirt":
        return COL["dirt"], 2
    if e["width"] >= 50:
        return COL["blvd"], 4
    return COL["road"], 3


lengths = {}
for i, e in enumerate(net["edges"], start=1):
    a, b = nodes[e["a"]], nodes[e["b"]]
    if i < first_new:
        c.line([(a[0], a[2]), (b[0], b[2])], OLD, 3 if e["kind"] == "highway" else 2)
    else:
        col, w = style(e)
        c.line([(a[0], a[2]), (b[0], b[2])], col, w)
        L = math.dist(a, b)
        lengths[e["road"]] = lengths.get(e["road"], 0) + L

# rail
if os.path.exists(rpath):
    rail = json.load(open(rpath))
    pts = rail["points"]
    for i in range(len(pts) - 1):
        a, b = pts[i], pts[i + 1]
        col = (255, 255, 255, 255) if a[1] < 6 else (200, 255, 200, 255)
        c.line([(a[0], a[2]), (b[0], b[2])], (10, 10, 10, 255), 5)
        c.line([(a[0], a[2]), (b[0], b[2])], col, 2)
    for st in rail.get("stations", []):
        c.dot(st["pos"][0], st["pos"][2], 6, (255, 255, 255, 255), (0, 0, 0, 255))
        c.text(st["pos"][0] + 40, st["pos"][2] - 40, "station " + st["name"], font=c.small)
    for t in rail.get("tunnels", []):
        c.line([(t["a"][0], t["a"][2]), (t["b"][0], t["b"][2])], COL["tunnel"], 3)

# sites
for name, s in (exp.get("Sites") or {}).items():
    c.rect(s["x0"], s["z0"], s["x1"], s["z1"], (80, 255, 120, 255), (80, 255, 120, 60), 2)
    c.text((s["x0"] + s["x1"]) / 2, (s["z0"] + s["z1"]) / 2, name.upper() + " site", anchor="mm", font=c.small)

# bounds
ob = exp.get("OldBounds")
if ob:
    c.rect(ob["min"][0], ob["min"][2], ob["max"][0], ob["max"][2], (255, 255, 255, 140), None, 1)
    c.text(ob["min"][0] + 10, ob["max"][2] - 60, "old bounds", font=c.small, bg=None, fill=(255, 255, 255, 200))
b = net["bounds"]
c.rect(b[0], b[2], b[3], b[5], (255, 0, 255, 255), None, 3)
c.text(b[0] + 10, b[2] + 10, "new bounds x %d..%d, z %d..%d" % (b[0], b[3], b[2], b[5]), fill=(255, 160, 255))

# labels
LABELS = [
    ("NJ_TOP", "Northgate Junction (loop +28 over North Ave)"), ("LP_TOLL", "toll plaza"), ("LP_PA1", "parking area 1"), ("LP_PA2", "parking area 2"),
    ("NT_S", "North Tunnel"), ("ET_S", "East Tunnel"), ("UP_E", "underpass + loop ramp"), ("SP_TOP", "Summit Pass saddle 136"),
    ("NG_C2", "NORTHGATE grid"), ("SR_B", "Sports Road"), ("WJ", "WJ"),
]
for n, text in LABELS:
    if n in nodes:
        p = nodes[n]
        c.dot(p[0], p[2], 5, (255, 255, 255, 255), (0, 0, 0, 255))
        c.text(p[0] + 45, p[2] + 25, text, font=c.small)

# legend
lx, lz = view[0] + 60, view[3] - 950
items = [("old roads", OLD), ("expressway (66)", COL["highway"]), ("boulevard (52)", COL["blvd"]), ("street / road (36)", COL["road"]),
         ("dirt trail (28)", COL["dirt"]), ("tunnel / underpass", COL["tunnel"]), ("raised deck / ramp on piers", COL["air"]), ("rail (white = ground, green = viaduct)", (255, 255, 255, 255))]
for k, (t, col) in enumerate(items):
    z = lz + k * 105
    c.line([(lx, z), (lx + 260, z)], col, 5)
    c.text(lx + 300, z, t, anchor="lm")
c.text((view[0] + view[1]) / 2, view[2] + 60, "MAP UPDATE layout (local copy) - 500-stud grid, north up", font=c.big, anchor="ma")
im.save(out)
print("saved", os.path.normpath(out), im.size)
tot = 0
for k in sorted(lengths, key=lambda k: -lengths[k]):
    print("  %-16s %7.0f" % (k, lengths[k]))
    tot += lengths[k]
print("  new total %.0f; old %.0f" % (tot, net["stats"]["length"] - tot))
