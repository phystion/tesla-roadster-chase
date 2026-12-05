# Contract G2: a look at the land for choosing places (not the plan picture): relief, roads, side-road places,
# obstacles, quest spots. python -I tools/g2_look.py <out.png> [x0 z0 x1 z1 studs_per_px]
import sys, os, json, math
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np
from PIL import Image, ImageDraw, ImageFont
from g2_world import World, X0, Z0, STEP, NX, NZ

w = World()
out = sys.argv[1]
if len(sys.argv) >= 7:
    bx0, bz0, bx1, bz1, S = [float(a) for a in sys.argv[2:7]]
else:
    bx0, bz0, bx1, bz1, S = -19200, -10300, 24200, 10700, 20.0
W_, H_ = int((bx1 - bx0) / S), int((bz1 - bz0) / S)
img = Image.new("RGB", (W_, H_), (40, 70, 110))
px = img.load()
# relief: sample the 32 grid
for j in range(H_):
    z = bz0 + (j + 0.5) * S
    iz = int((z - Z0) / STEP)
    if iz < 0 or iz >= NZ:
        continue
    for i in range(W_):
        x = bx0 + (i + 0.5) * S
        ix = int((x - X0) / STEP)
        if ix < 0 or ix >= NX:
            continue
        if w.land[iz, ix] < 0:
            h = w.height[iz, ix]
            # slope shade
            hx = w.height[iz, min(ix + 1, NX - 1)] - w.height[iz, max(ix - 1, 0)]
            hz = w.height[min(iz + 1, NZ - 1), ix] - w.height[max(iz - 1, 0), ix]
            sh = max(-40, min(40, (hx - hz) * 3))
            base = 120 + min(90, h * 1.2)
            c = int(max(0, min(255, base + sh)))
            reg = w.region[iz, ix]
            if reg == 4:
                px[i, j] = (min(255, c + 40), min(255, c + 40), min(255, c + 50))
            else:
                px[i, j] = (int(c * 0.55), c, int(c * 0.5))
d = ImageDraw.Draw(img)

def P(x, z):
    return ((x - bx0) / S, (z - bz0) / S)

# x_dump's road data (as of 11-22 18:15: the old map, Halo City, the new land before the reworks)
xw = json.load(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "x_dump", "world.json")))
nodes = xw["roads"]["nodes"]
for e in xw["roads"]["edges"]:
    a, b = nodes.get(e[0]), nodes.get(e[1])
    if a and b:
        wd = max(1, int((e[3] or 30) / S))
        d.line([P(a[0], a[2]), P(b[0], b[2])], fill=(70, 70, 70), width=wd)
# the standing layouts' chains (current)
for r, ch in w.chains():
    pts = [P(p[0], p[2]) for p in ch["pts"]]
    col = {"rural": (230, 200, 90), "sky": (255, 140, 255)}.get(r, (30, 30, 30))
    if len(pts) >= 2:
        d.line(pts, fill=col, width=max(1, int(ch["width"] / S)))
# side-road places
for p in w.rural["places"]:
    f, n = p["front"], p["n"]
    nx_, nz_ = n[0], n[2]
    rx, rz = -nz_, nx_
    cx, cz = f[0] + nx_ * p["d"] / 2, f[2] + nz_ * p["d"] / 2
    hw, hd = p["w"] / 2, p["d"] / 2
    corners = [(cx + rx * a * hw + nx_ * b * hd, cz + rz * a * hw + nz_ * b * hd) for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
    d.polygon([P(*c) for c in corners], outline=(255, 120, 0))
# obstacles
for o in w.obstacles:
    cx, cz, sx, sz, yaw = o["centre_x"], o["centre_z"], o["box_size_x"], o["box_size_z"], math.radians(o["yaw_deg"])
    c, s = math.cos(yaw), math.sin(yaw)
    pts = []
    for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
        lx, lz = a * sx / 2, b * sz / 2
        pts.append(P(cx + lx * c + lz * s, cz - lx * s + lz * c))
    d.polygon(pts, outline=(255, 0, 0))
# quest spots
for name, x, z in w.spot_points():
    q = P(x, z)
    d.ellipse([q[0] - 3, q[1] - 3, q[0] + 3, q[1] + 3], fill=(255, 0, 255))
# grid marks every 2,000
for gx in range(-18000, 24001, 2000):
    if bx0 <= gx <= bx1:
        d.line([P(gx, bz0), P(gx, bz1)], fill=(255, 255, 255), width=1)
        d.text((P(gx, bz0)[0] + 2, 2), str(gx), fill=(255, 255, 255))
for gz in range(-10000, 10001, 2000):
    if bz0 <= gz <= bz1:
        d.line([P(bx0, gz), P(bx1, gz)], fill=(255, 255, 255), width=1)
        d.text((2, P(bx0, gz)[1] + 2), str(gz), fill=(255, 255, 255))
img.save(out)
print("saved", out, img.size)
