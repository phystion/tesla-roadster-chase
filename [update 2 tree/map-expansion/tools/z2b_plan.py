r"""tools/z2b_plan.py (contract Z2b, 2026-11-23): the pictures. Jackpot City's south half today (left: the grid as Z2
left it, every road and building standing, in grey) beside STARBURST (right: what stands in grey, what is new in
colour: the Strip, the circus, the avenues, the rings and lanes, the blocks by kind, the buildings, the trees, the Lucky
Star), the same scale, north up.
    python -I tools/z2b_plan.py   -> reports/Z2b_plan.png, reports/Z2b_plan_big.png
"""
import json
import math
import os
import sys

from PIL import Image, ImageDraw, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import z2b_gen as G  # noqa: E402
import z2b_blocks as B  # noqa: E402
from z2b_geom import deck_quads, rect  # noqa: E402

WORK = os.path.dirname(HERE)
BUILT = json.load(open(os.path.join(G.DATA, "main_built.json")))
NEW = json.load(open(os.path.join(G.DATA, "main_z2b.json")))
FILL = json.load(open(os.path.join(G.DATA, "z2b_fill.json")))
DUMP = json.load(open(os.path.join(HERE, "z2_out", "place_j.json")))
PLAN = json.load(open(os.path.join(HERE, "z2_out", "plan.json")))
MOVED = set(open(os.path.join(HERE, "z2_out", "z2_moved_fill.txt")).read().split())
VIEW = (-640, 1640, -5760, -3920)  # x0, x1, z0, z1
DX0, DX1, DZ0, DZ1 = -300, 1300, -5480, -4200

BG = (238, 234, 226)
ROAD_OLD = (150, 150, 152)
WALK_OLD = (205, 203, 198)
BLD_OLD = (176, 176, 180)
BLD_OLD_EDGE = (132, 132, 136)
SEAM = (220, 60, 60)
COL = {
    "The Strip": (214, 160, 40), "Jackpot Circus": (200, 60, 50), "Crown Ring": (40, 110, 180), "Golden Ring": (20, 150, 160),
    "Ace Avenue": (210, 110, 60), "King Avenue": (210, 110, 60), "Queen Avenue": (210, 110, 60), "Jack Avenue": (210, 110, 60),
    "Diamond Lane": (140, 80, 170), "Heart Lane": (140, 80, 170), "Chip Lane": (140, 80, 170), "Token Lane": (140, 80, 170),
    "Spade Street": (60, 120, 50), "Club Street": (60, 120, 50),
}
KIND = {"court": (226, 170, 140), "carpark": (120, 122, 130), "yard": (220, 200, 160), "square": (236, 222, 190), "garden": (150, 196, 120)}
WALK_NEW = (226, 214, 190)
BLD_NEW = (96, 132, 196)
BLD_EDGE = (40, 64, 120)
GROUP = (60, 90, 170)
TREE = (60, 140, 60)


def font(size, bold=False):
    for f in (("arialbd.ttf" if bold else "arial.ttf"), "DejaVuSans.ttf"):
        try:
            return ImageFont.truetype(f, size)
        except OSError:
            pass
    return ImageFont.load_default()


def panel(scale, after, labels):
    x0, x1, z0, z1 = VIEW
    img = Image.new("RGB", (int((x1 - x0) * scale), int((z1 - z0) * scale)), BG)
    d = ImageDraw.Draw(img)

    def T(p):
        return ((p[0] - x0) * scale, (p[1] - z0) * scale)

    def poly(pts, fill, outline=None, width=1):
        d.polygon([T(p) for p in pts], fill=fill, outline=outline)

    lay = NEW if after else BUILT
    mine = set(NEW["z2b"]["chains"]) if after else set()
    # (outside the district: the place's grid lots and buildings as they stand, in grey)
    for m in DUMP["models"]:
        if m["folder"] != "FillJ" or m["name"] in MOVED:
            continue
        cx, cz, ux, uz, hw, hd = m["rect"]
        if after and DX0 < cx < DX1 and DZ0 < cz < DZ1:
            continue
        poly(rect(cx, cz, ux, uz, hw, hd), BLD_OLD, BLD_OLD_EDGE)
    for it in PLAN["items"]:
        if it["k"] == "bldg":
            c, f = it["c"], it["f"]
            if after and DX0 < c[0] < DX1 and DZ0 < c[1] < DZ1:
                continue
            u = (-f[1], f[0])
            poly(rect(c[0], c[1], u[0], u[1], it["w"] / 2, it["d"] / 2), BLD_OLD, BLD_OLD_EDGE)
        elif it["k"] == "slab" and it.get("group") in ("Courts", "Pavings", "Plazas", "Plates", "Squares"):
            ps = it["poly"]
            cx = sum(p[0] for p in ps) / len(ps)
            cz = sum(p[1] for p in ps) / len(ps)
            if after and DX0 < cx < DX1 and DZ0 < cz < DZ1:
                continue
            poly(ps, (214, 210, 200))
    # the district's blocks (after): sidewalks, pavings / gardens
    if after:
        for b in B.BLOCKS:
            for q in b["walks"]:
                poly(q, WALK_NEW)
            poly(b["lot"], KIND[b["kind"]])
        for ln in FILL["bays"]:
            d.line([T((ln[0], ln[1])), T((ln[2], ln[3]))], fill=(236, 236, 236), width=1)
    # the roads: standing grey, new in colour
    for c in lay["chains"]:
        col = COL.get(G.BYNAME[c["name"]]["label"], (200, 100, 60)) if (c["name"] in mine and c["name"] in G.BYNAME) else ROAD_OLD
        for q in deck_quads(c):
            poly(q, col)
    if after:
        for c in G.CH:
            if c.get("court"):
                cc, r = c["court"]["at"], c["court"]["r"]
                poly([(cc[0] + r * math.cos(2 * math.pi * k / 24), cc[1] + r * math.sin(2 * math.pi * k / 24)) for k in range(24)], COL[c["label"]])
        for b in FILL["buildings"]:
            poly(b["rect"], GROUP if b["group"] else BLD_NEW, BLD_EDGE)
        for t in FILL["trees"] + FILL["circus"]["palms"]:
            p = T((t[0], t[1]))
            r = max(1.5, 4 * scale)
            d.ellipse([p[0] - r, p[1] - r, p[0] + r, p[1] + r], fill=TREE)
        # the Lucky Star in its basin
        c = T(G.O)
        rb = 36 * scale
        d.ellipse([c[0] - rb, c[1] - rb, c[0] + rb, c[1] + rb], fill=(110, 170, 200), outline=(150, 130, 100))
        pts = []
        for k in range(10):
            a = -math.pi / 2 + k * math.pi / 5
            rr = (18 if k % 2 == 0 else 7.5) * scale
            pts.append((c[0] + rr * math.cos(a), c[1] + rr * math.sin(a)))
        d.polygon(pts, fill=(232, 186, 40), outline=(150, 110, 20))
    # the seams
    d.rectangle([T((DX0, DZ0)), T((DX1, DZ1))], outline=SEAM, width=max(2, int(3 * scale)))
    # a scale bar: 500 studs, ticks every 100
    bx, bz = x0 + 60, z1 - 50
    a0, a1 = T((bx, bz)), T((bx + 500, bz))
    d.rectangle([a0[0], a0[1] - 3 * max(1, scale), a1[0], a0[1] + 3 * max(1, scale)], fill=(30, 30, 30))
    for k in range(6):
        q = T((bx + 100 * k, bz))
        d.line([q[0], q[1] - 8 * max(1, scale), q[0], q[1] + 8 * max(1, scale)], fill=(30, 30, 30), width=max(1, int(2 * scale)))
    fsb = font(max(11, int(16 * scale)), True)
    d.text((a0[0], a0[1] - 28 * max(1, scale)), "500 studs", fill=(30, 30, 30), font=fsb)
    if labels:
        f = font(max(11, int(22 * scale)), True)
        fs = font(max(10, int(16 * scale)))
        if after:
            for txt, p in (("JACKPOT CIRCUS", (400, -4842)), ("CROWN RING", G.polar(G.R1, 208)), ("GOLDEN RING", G.polar(G.R2, 212)),
                           ("ACE AV", G.polar(400, G.RAYS[1])), ("KING AV", G.polar(400, G.RAYS[2])), ("QUEEN AV", G.polar(400, G.RAYS[4])),
                           ("JACK AV", G.polar(400, G.RAYS[5])), ("DIAMOND LANE", (1060, -5190)), ("HEART LANE", (1060, -4500)),
                           ("CHIP LANE", G.polar(640, G.RAYS[5])), ("TOKEN LANE", G.polar(640, G.RAYS[4])), ("SPADE ST", (1220, -4855)),
                           ("CLUB ST", (-210, -4855)), ("THE STRIP", (400, -5420)), ("THE STRIP", (400, -4260))):
                q = T(p)
                w = d.textlength(txt, font=fs)
                d.rectangle([q[0] - w / 2 - 3, q[1] - 9 * max(1, scale), q[0] + w / 2 + 3, q[1] + 9 * max(1, scale)], fill=(255, 255, 255))
                d.text((q[0] - w / 2, q[1] - 8 * max(1, scale)), txt, fill=(30, 30, 30), font=fs)
            for b in B.BLOCKS:
                if b["id"] == "island":
                    continue
                cx = sum(p[0] for p in b["lot"]) / len(b["lot"])
                cz = sum(p[1] for p in b["lot"]) / len(b["lot"])
                q = T((cx, cz))
                d.text((q[0] - 10, q[1] - 6), b["kind"], fill=(20, 20, 20), font=fs)
    return img


def compose(scale, labels, path):
    a = panel(scale, False, labels)
    b = panel(scale, True, labels)
    pad = int(60 * max(1, scale))
    W = a.width + b.width + 3 * 20
    H = a.height + pad + int(70 * max(1, scale))
    out = Image.new("RGB", (W, H), (255, 255, 255))
    out.paste(a, (20, pad))
    out.paste(b, (a.width + 40, pad))
    d = ImageDraw.Draw(out)
    ft = font(int(26 * max(1, scale * 1.2)), True)
    fs = font(int(17 * max(1, scale * 1.2)))
    d.text((20, 8), "JACKPOT CITY'S SOUTH HALF TODAY (the grid, as Z2 left it)", fill=(30, 30, 30), font=ft)
    d.text((a.width + 40, 8), "STARBURST (contract Z2b): a circus, six avenues, two rings", fill=(30, 30, 30), font=ft)
    d.text((20, pad - 26 * max(1, scale)), "the same scale, north up; red: the seams (AvWest x -300, the wide street z -5,480, AvEast x 1,300, street 0 z -4,200); everything grey stands as it is",
           fill=(90, 90, 90), font=fs)
    leg = [("the Strip (spine, 52)", COL["The Strip"]), ("the circus (40)", COL["Jackpot Circus"]), ("avenues (36)", COL["Ace Avenue"]),
           ("Crown Ring (36)", COL["Crown Ring"]), ("Golden Ring (36)", COL["Golden Ring"]), ("legs (36)", COL["Spade Street"]), ("lanes (24)", COL["Diamond Lane"]),
           ("buildings", BLD_NEW), ("L / U / pair groups", GROUP), ("courts", KIND["court"]), ("car parks", KIND["carpark"]), ("gardens", KIND["garden"])]
    x0 = a.width + 40
    x, y = x0, H - 62 * max(1, scale)
    for txt, c in leg:
        w = 30 + d.textlength(txt, font=fs)
        if x + w > W - 10:
            x, y = x0, y + 26 * max(1, scale)
        d.rectangle([x, y, x + 16, y + 14], fill=c)
        d.text((x + 20, y - 2), txt, fill=(40, 40, 40), font=fs)
        x += w
    out.save(path)
    print(path, out.size)


compose(0.42, False, os.path.join(WORK, "reports", "Z2b_plan.png"))
compose(0.95, True, os.path.join(WORK, "reports", "Z2b_plan_big.png"))
