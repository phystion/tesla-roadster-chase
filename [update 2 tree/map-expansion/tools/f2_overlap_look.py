# tools/f2_overlap_look.py (contract F2, a look): which corner polygons overlap which slip pieces' TOP faces, by how
# much, and a picture of the worst. Read only; the picture goes where it is told.
#   python -I tools/f2_overlap_look.py <out.png>
import sys, os, json, math, collections
import numpy as np
from PIL import Image, ImageDraw
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import f2_geom as G
import f2_slip as S

corners = json.load(open(os.path.join(G.DATA, "corners.json"), encoding="utf-8"))["sides"]
slips = [b for b in G.boxes(S.rows) if b.k == "slip"]


def top_face(b):
    hx, hy, hz = b.s / 2
    return [tuple(b.to_world((sx * hx, hy, sz * hz))[[0, 2]]) for sx, sz in ((-1, -1), (1, -1), (1, 1), (-1, 1))]


res = []
for s in corners:
    for c in s["corners"]:
        if "poly" not in c:
            continue
        P = [(p[0], p[2]) for p in c["poly"]]
        cx = sum(p[0] for p in P) / len(P)
        cz = sum(p[1] for p in P) / len(P)
        for b in slips:
            if abs(b.p[0] - cx) > 80 or abs(b.p[2] - cz) > 80:
                continue
            ov_top = G.fan_overlap(P, top_face(b))
            ov_fp = G.fan_overlap(P, b.footprint())
            if ov_fp > 0.01:
                res.append((ov_fp, ov_top, s["key"], c["kind"], b.p.round(1).tolist(), b.s.round(2).tolist(), b.up.round(3).tolist()))
res.sort(reverse=True)
print("overlaps (footprint area, top-face area):", len(res), "total footprint %.2f, total top face %.2f" % (sum(r[0] for r in res), sum(r[1] for r in res)))
for r in res[:20]:
    print("  fp %.3f top %.3f  %s %s  piece at %s size %s up %s" % r)
if res and len(sys.argv) > 1:
    worst = res[0]
    key = worst[2]
    s = next(x for x in corners if x["key"] == key)
    c = next(x for x in s["corners"] if x["kind"] == worst[3])
    P = [(p[0], p[2]) for p in c["poly"]]
    cx = sum(p[0] for p in P) / len(P)
    cz = sum(p[1] for p in P) / len(P)
    SC, HW = 12.0, 30.0
    img = Image.new("RGB", (int(2 * HW * SC), int(2 * HW * SC)), (40, 60, 40))
    d = ImageDraw.Draw(img)

    def px(x, z):
        return ((x - cx + HW) * SC, (z - cz + HW) * SC)
    for b in slips:
        if abs(b.p[0] - cx) < 60 and abs(b.p[2] - cz) < 60:
            d.polygon([px(x, z) for x, z in b.footprint()], fill=(90, 90, 96), outline=(200, 200, 200))
            d.polygon([px(x, z) for x, z in top_face(b)], outline=(255, 255, 0))
    d.polygon([px(x, z) for x, z in P], outline=(255, 140, 0))
    for p in c["near"]:
        q = px(p[0], p[2])
        d.ellipse([q[0] - 3, q[1] - 3, q[0] + 3, q[1] + 3], fill=(0, 200, 255))
    img.save(sys.argv[1])
    print("saved", sys.argv[1])
