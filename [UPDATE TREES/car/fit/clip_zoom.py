import os, sys
src = open("clip_check.py", encoding="utf-8").read()
src = src[:src.index('cab = ["CabinShell"')]
sys.argv = ["clip_check.py", "v6.json"]
g = {"__file__": os.path.abspath("clip_check.py"), "__name__": "x"}
exec(compile(src, "clip_check.py", "exec"), g)
np = g["np"]
meshes = g["body"] + g["rear"] + g["cabin"] + [g["lid"]]
names = [m[0] for m in meshes]
g["W"], g["H"] = 900, 600
from PIL import Image
pal = {}
def color(n):
    if n in ("WingWell",): return (255, 40, 40)
    if n in ("WingHole",): return (255, 200, 0)
    if n == "WingBlade": return (120, 170, 255)
    if n == "Paint": return (210, 210, 215)
    if n.startswith("Door"): return (170, 230, 170)
    if n == "RearPanel": return (240, 160, 240)
    if n == "RearDiffuser": return (70, 70, 70)
    return (110, 110, 110)
for label, at, elev, az, zoom in (("A", (3.31, 3.03, 5.8), 6, 0, 90), ("B", (-3.31, 3.03, 5.8), 6, 0, 90), ("C", (3.3, 2.9, 6.1), 12, 40, 60)):
    at = np.array(at, float)
    e, a2 = np.radians(elev), np.radians(az)
    eye = at + 34 * np.array([np.cos(e) * np.sin(a2), np.sin(e), np.cos(e) * np.cos(a2)])
    ib, zb, R, t = g["idbuf"](meshes, eye, at, 34 * zoom)
    W, H = g["W"], g["H"]
    img = np.zeros((H, W, 3), np.uint8)
    for i, n in enumerate(names):
        img[ib == i] = color(n)
    Image.fromarray(img).save("frames/clip_%s.png" % label)
    ids, cnt = np.unique(ib[ib >= 0], return_counts=True)
    print(label, {names[i]: int(c) for i, c in zip(ids, cnt)})
