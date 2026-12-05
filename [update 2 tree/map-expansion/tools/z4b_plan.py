"""tools/z4b_plan.py (contract Z4b, 2026-11-23): the two plan pictures of Highstep, drawn from the data:
  reports/Z4b_plan.png      TODAY (the place dump + layouts/east.lua) beside RE-LAID (layouts/east_z4b.lua + the blocks), one
                            scale; standing in grey, new in colour; the ground shaded from each layout's own W.height
  reports/Z4b_plan_big.png  the district alone at twice the scale: the street classes and widths, the walls, every block's
                            use, every footprint turned to its street, Bell Square's furniture

    python -I tools/z4b_plan.py <place_east.json> <east_built.json> <east_z4b.json> <z4b_blocks.json> <reports dir>"""
import json
import math
import os
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFont

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from z4b_geom import deck_quads, quad_poly, rect_corners, add, sub, mul, unit  # noqa: E402

FONT = r"C:\Windows\Fonts\arial.ttf"
FONTB = r"C:\Windows\Fonts\arialbd.ttf"
BG = (22, 24, 30)
STAND_ROAD = (104, 106, 114)
STAND_BLD = (64, 66, 76)
COL = {
    "spine": (255, 168, 40), "over": (250, 200, 70), "foot": (70, 190, 255), "terrace": (60, 225, 210), "bend": (190, 120, 255),
    "link": (120, 240, 110), "lane": (255, 110, 200), "leg": (110, 160, 255), "walk": (150, 146, 140), "wall": (150, 92, 52),
    "chalet": (236, 168, 120), "pack": (222, 200, 150), "hall": (255, 120, 90), "inn": (255, 140, 110), "barn": (176, 120, 80),
    "square": (214, 190, 120), "court": (120, 96, 78), "carpark": (52, 54, 62), "yard": (112, 92, 70), "tree": (70, 150, 90), "seam": (235, 70, 70),
}


def font(sz, bold=False):
    try:
        return ImageFont.truetype(FONTB if bold else FONT, sz)
    except OSError:
        return ImageFont.load_default()


def chain_class(name):
    if name == "EOver2":
        return "spine"
    if name.startswith("EOver"):
        return "over"
    if name == "Z4Foot":
        return "foot"
    if name.startswith("Z4T"):
        return "terrace"
    if name.startswith("Z4Bend"):
        return "bend"
    if name.startswith("Z4Link"):
        return "link"
    if name.startswith("Z4Lane"):
        return "lane"
    if name.startswith("Z4Leg"):
        return "leg"
    return None


class Canvas:
    def __init__(self, box, scale, ox, oy, img):
        self.box, self.s, self.ox, self.oy, self.img = box, scale, ox, oy, img
        self.d = ImageDraw.Draw(img, "RGBA")

    def P(self, x, z):
        return (self.ox + (x - self.box[0]) * self.s, self.oy + (z - self.box[2]) * self.s)

    def poly(self, pts, fill=None, outline=None, width=1):
        self.d.polygon([self.P(*p) for p in pts], fill=fill, outline=outline, width=width)

    def line(self, pts, fill, width):
        self.d.line([self.P(*p) for p in pts], fill=fill, width=max(1, int(round(width))), joint="curve")

    def dot(self, x, z, r, fill):
        cx, cy = self.P(x, z)
        self.d.ellipse([cx - r, cy - r, cx + r, cy + r], fill=fill)


def relief(field, box, scale, ox, oy, img, tint=True):
    """the layout's ground (W.height sampled) shaded, lighter with height"""
    H = np.array([[c[0] for c in row] for row in field["rows"]], dtype=float)
    fb = field["box"]
    step = fb["step"]
    gy, gx = np.gradient(H, step)
    slope = np.arctan(np.hypot(gx, gy))
    aspect = np.arctan2(-gx, gy)
    az, alt = math.radians(315), math.radians(45)
    sh = np.clip(math.sin(alt) * np.cos(slope) + math.cos(alt) * np.sin(slope) * np.cos(az - aspect), 0, 1)
    hn = np.clip(H / 92.0, 0, 1)
    base = np.stack([34 + 70 * hn, 38 + 70 * hn, 48 + 64 * hn], -1)
    rgb = (base * (0.45 + 0.55 * sh[..., None])).clip(0, 255).astype(np.uint8)
    im = Image.fromarray(rgb)
    # place it: the field's box in world -> the canvas
    x0, z0 = fb["x0"], fb["z0"]
    w = int(round((rgb.shape[1] - 1) * step * scale))
    h = int(round((rgb.shape[0] - 1) * step * scale))
    im = im.resize((max(1, w), max(1, h)), Image.BILINEAR)
    px = int(round(ox + (x0 - box[0]) * scale))
    py = int(round(oy + (z0 - box[2]) * scale))
    img.paste(im, (px, py))


def draw_roads(C, chains, mine, standing_only=False):
    for c in chains:
        cls = chain_class(c["name"]) if mine else None
        if standing_only and cls:
            continue
        pts = [(p[0], p[2]) for p in c["pts"]]
        xs = [p[0] for p in pts]
        zs = [p[1] for p in pts]
        if max(xs) < C.box[0] - 400 or min(xs) > C.box[1] + 400 or max(zs) < C.box[2] - 400 or min(zs) > C.box[3] + 400:
            continue
        quads, _ = deck_quads(pts, c["width"], c.get("trim0"), c.get("trim1"), c.get("widths"))
        col = COL[cls] if cls else STAND_ROAD
        for q in quads:
            C.poly(quad_poly(q), fill=col)


def main():
    place = json.load(open(sys.argv[1]))
    built = json.load(open(sys.argv[2]))
    new = json.load(open(sys.argv[3]))
    B = json.load(open(sys.argv[4]))
    out = sys.argv[5]
    Z = new["z4b"]
    poly = [(Z["ground"]["poly"][i], Z["ground"]["poly"][i + 1]) for i in range(0, len(Z["ground"]["poly"]), 2)]

    def inside(x, z):
        ins = False
        n = len(poly)
        for i in range(n):
            a, b = poly[i], poly[(i + 1) % n]
            if (a[1] > z) != (b[1] > z) and x < a[0] + (b[0] - a[0]) * (z - a[1]) / (b[1] - a[1]):
                ins = not ins
        return ins

    # ================================================ 1. TODAY BESIDE RE-LAID ===========================================
    box = (15240, 17560, -1760, 2120)
    s = 0.33
    pw, ph = int((box[1] - box[0]) * s), int((box[3] - box[2]) * s)
    W, H = 2 * pw + 60, ph + 330
    img = Image.new("RGB", (W, H), BG)
    left = Canvas(box, s, 20, 90, img)
    right = Canvas(box, s, 40 + pw, 90, img)
    relief(built["field"], box, s, left.ox, left.oy, img)
    relief(new["field"], box, s, right.ox, right.oy, img)
    # today: every road grey, the fill buildings, the trees
    draw_roads(left, built["chains"], False)
    for m in place["models"]:
        r = m["rect"]
        left.poly(rect_corners(r[0], r[1], r[2], r[3], r[4], r[5]), fill=STAND_BLD)
    for t in place["trees"]:
        left.dot(t["x"], t["z"], 1.2, (60, 110, 80))
    # re-laid: the standing roads grey, the district's in colour
    draw_roads(right, new["chains"], True, standing_only=True)
    for m in place["models"]:
        r = m["rect"]
        if not inside(r[0], r[1]):
            right.poly(rect_corners(r[0], r[1], r[2], r[3], r[4], r[5]), fill=STAND_BLD)
    for t in place["trees"]:
        if not inside(t["x"], t["z"]):
            right.dot(t["x"], t["z"], 1.2, (60, 110, 80))
    for wk in B["walks"]:
        right.poly(wk["poly"], fill=COL["walk"])
    for pv in B["pavings"]:
        if "tris" in pv:
            for tri in pv["tris"]:
                right.poly(tri, fill=COL[pv["kind"]])
        else:
            b = pv["box"]
            right.poly(rect_corners(b["c"][0], b["c"][1], b["u"][0], b["u"][1], b["hw"], b["hd"]), fill=COL[pv["kind"]])
    for wl in B["walls"]:
        right.line([wl["a"], wl["b"]], COL["wall"], wl["t"] * s + 1)
    draw_roads(right, new["chains"], True)
    for b in B["buildings"]:
        u = (-b["fz"], b["fx"])
        right.poly(rect_corners(b["cx"], b["cz"], u[0], u[1], b["w"] / 2, b["d"] / 2), fill=COL.get(b["kind"], COL["chalet"]))
    for t in B["trees"]:
        right.dot(t["x"], t["z"], 1.3, COL["tree"])
    for c in (left, right):
        c.poly(poly, outline=COL["seam"], width=2)
    d = ImageDraw.Draw(img)
    d.text((20, 18), "TODAY (Summit City's west flank grid column and the ridge's west flank)", font=font(22, True), fill=(240, 240, 240))
    d.text((20, 50), "the grid's east column as built, the bare flank of the ridge (y 0 .. 90) crossed by three straight streets", font=font(15), fill=(190, 190, 190))
    d.text((40 + pw, 18), "RE-LAID: \"HIGHSTEP\", the terraces", font=font(22, True), fill=(240, 240, 240))
    d.text((40 + pw, 50), "the flank made steps (0 / 30 / 60 / 90) behind stone walls; contour streets bow round it, switchbacks climb between", font=font(15), fill=(190, 190, 190))
    # legend
    ly = 90 + ph + 18
    items = [("standing roads", STAND_ROAD), ("standing buildings", STAND_BLD), ("the seam (the district's outline)", COL["seam"]),
             ("Grand Stair (the spine, 52)", COL["spine"]), ("North / South Stair (36)", COL["over"]), ("Foot Road (36)", COL["foot"]),
             ("Lower / Upper Terrace (36)", COL["terrace"]), ("North / South Bend (36)", COL["bend"]), ("Goat / Bell Steps: switchbacks (28)", COL["link"]),
             ("lanes (24)", COL["lane"]), ("lower town rows (36)", COL["leg"]), ("terrace walls (16 thick, 30 high)", COL["wall"]),
             ("chalets (built of parts)", COL["chalet"]), ("lower town (catalogue)", COL["pack"]), ("Bell Square", COL["square"]), ("courts / car parks / yards", COL["court"])]
    for i, (lab, col) in enumerate(items):
        x = 20 + (i % 4) * ((W - 40) // 4)
        y = ly + (i // 4) * 28
        d.rectangle([x, y + 4, x + 26, y + 18], fill=col)
        d.text((x + 34, y + 2), lab, font=font(15), fill=(220, 220, 220))
    nb = len(B["buildings"])
    road_len = 0.0
    for c in new["chains"]:
        if chain_class(c["name"]) and not c["name"].startswith("EOver"):
            pts = c["pts"]
            road_len += sum(math.dist(pts[i - 1], pts[i]) for i in range(1, len(pts)))
    d.text((20, ly + 4 * 28 + 6), f"{len([c for c in new['chains'] if chain_class(c['name']) and not c['name'].startswith('EOver')])} new chains, {road_len:,.0f} studs of new road "
           f"(and the three streets over the ridge laid again: their west halves stepped, their east halves as they stand); {len(B['walls'])} wall stretches; "
           f"{nb} buildings; {len(B['trees'])} trees", font=font(15), fill=(220, 220, 220))
    # scale bar (500 studs)
    bx, by = 20, H - 34
    d.line([(bx, by), (bx + 500 * s, by)], fill=(240, 240, 240), width=3)
    d.text((bx + 500 * s + 10, by - 9), "500 studs   (north is up)", font=font(15), fill=(220, 220, 220))
    img.save(os.path.join(out, "Z4b_plan.png"))

    # ================================================ 2. THE DISTRICT, TWICE THE SCALE ==================================
    box2 = (15700, 17340, -1660, 1960)
    s2 = 0.66
    pw2, ph2 = int((box2[1] - box2[0]) * s2), int((box2[3] - box2[2]) * s2)
    W2, H2 = pw2 + 40, ph2 + 260
    img2 = Image.new("RGB", (W2, H2), BG)
    C = Canvas(box2, s2, 20, 80, img2)
    relief(new["field"], box2, s2, C.ox, C.oy, img2)
    draw_roads(C, new["chains"], True, standing_only=True)
    for wk in B["walks"]:
        C.poly(wk["poly"], fill=COL["walk"])
    for pv in B["pavings"]:
        if "tris" in pv:
            for tri in pv["tris"]:
                C.poly(tri, fill=COL[pv["kind"]])
        else:
            b = pv["box"]
            C.poly(rect_corners(b["c"][0], b["c"][1], b["u"][0], b["u"][1], b["hw"], b["hd"]), fill=COL[pv["kind"]])
    for (a, b, y) in B["bays"]:
        C.line([a, b], (220, 220, 220), 1)
    for wl in B["walls"]:
        C.line([wl["a"], wl["b"]], COL["wall"], wl["t"] * s2)
    for pr in B["piers"]:
        t = pr["t"]
        n = (-t[1], t[0])
        h = pr["s"] / 2
        c = pr["p"]
        C.poly([add(add(c, mul(t, h)), mul(n, h)), add(sub(c, mul(t, h)), mul(n, h)), sub(sub(c, mul(t, h)), mul(n, h)), sub(add(c, mul(t, h)), mul(n, h))], fill=(120, 74, 44))
    draw_roads(C, new["chains"], True)
    for b in B["buildings"]:
        u = (-b["fz"], b["fx"])
        C.poly(rect_corners(b["cx"], b["cz"], u[0], u[1], b["w"] / 2, b["d"] / 2), fill=COL.get(b["kind"], COL["chalet"]), outline=(40, 30, 26))
        # the front: a short tick
        f = (b["fx"], b["fz"])
        fc = (b["cx"] + f[0] * b["d"] / 2, b["cz"] + f[1] * b["d"] / 2)
        C.line([fc, (fc[0] + f[0] * 3, fc[1] + f[1] * 3)], (255, 255, 255), 2)
    for t in B["trees"]:
        C.dot(t["x"], t["z"], 2.2, COL["tree"])
    for p in B["props"]:
        if p["kind"] == "bench":
            C.dot(p["x"], p["z"], 1.6, (200, 160, 110))
        elif p["kind"] == "lamp":
            C.dot(p["x"], p["z"], 2.0, (255, 250, 200))
        elif p["kind"] == "stall":
            C.dot(p["x"], p["z"], 2.4, (230, 80, 80))
        elif p["kind"] == "fence":
            C.line([p["a"], p["b"]], (120, 80, 50), 1.5)
    for st in B["structs"]:
        if st["kind"] == "fountain":
            C.dot(st["x"], st["z"], st["r"] * s2, (150, 200, 240))
        elif st["kind"] == "belltower":
            h = st["s"] / 2
            C.poly([(st["x"] - h, st["z"] - h), (st["x"] + h, st["z"] - h), (st["x"] + h, st["z"] + h), (st["x"] - h, st["z"] + h)], fill=(200, 60, 50), outline=(255, 255, 255))
    C.poly(poly, outline=COL["seam"], width=2)
    d2 = ImageDraw.Draw(img2)
    # the streets' names along them
    names = {}
    for nm, lab in Z["names"]:
        names[nm] = lab
    done = set()
    for c in new["chains"]:
        lab = names.get(c["name"])
        if not lab or lab in done and lab not in ("Lower Terrace", "Upper Terrace"):
            continue
        done.add(lab)
        pts = [(p[0], p[2]) for p in c["pts"]]
        mid = pts[len(pts) // 2]
        x, y = C.P(*mid)
        tw = d2.textlength(lab, font=font(13, True))
        d2.rectangle([x - tw / 2 - 4, y - 9, x + tw / 2 + 4, y + 9], fill=(20, 20, 24))
        d2.text((x - tw / 2, y - 8), lab, font=font(13, True), fill=(250, 250, 250))
    # the blocks' uses (at the middle of what each block holds)
    centres = {}
    for b in B["buildings"]:
        centres.setdefault(b["block"], []).append((b["cx"], b["cz"]))
    kinds = {b["id"]: b["kind"] for b in B["blocks"]}
    for bid, pts in centres.items():
        if bid in kinds:
            x = sum(p[0] for p in pts) / len(pts)
            z = sum(p[1] for p in pts) / len(pts)
            X, Y = C.P(x, z)
            d2.text((X - 20, Y - 7), kinds[bid].upper(), font=font(11, True), fill=(255, 255, 210))
    sx, sz = B["square"]["c"]
    X, Y = C.P(sx, sz)
    d2.text((X - 40, Y + 22), "BELL SQUARE", font=font(14, True), fill=(255, 240, 160))
    d2.text((20, 14), "HIGHSTEP, Summit City's terraced district (twice the scale)", font=font(24, True), fill=(240, 240, 240))
    d2.text((20, 46), "shelves at 0 / 30 / 60 / 90 behind stone walls (piers at the joints); every footprint turned to its street (tick = front); the seam in red",
            font=font(14), fill=(190, 190, 190))
    ly = 80 + ph2 + 14
    leg = [("Grand Stair 52 (spine)", COL["spine"]), ("Stairs 36 (over the ridge)", COL["over"]), ("Foot Road 36", COL["foot"]), ("terraces 36", COL["terrace"]),
           ("bends 36", COL["bend"]), ("switchbacks 28", COL["link"]), ("lanes 24", COL["lane"]), ("lower town 36", COL["leg"]), ("sidewalks 12", COL["walk"]),
           ("terrace walls", COL["wall"]), ("chalets", COL["chalet"]), ("lower town buildings", COL["pack"]), ("town hall / inn", COL["hall"]), ("barns", COL["barn"]),
           ("Bell Square", COL["square"]), ("courts / yards", COL["court"]), ("car parks (bays)", COL["carpark"]), ("pines", COL["tree"])]
    for i, (lab, col) in enumerate(leg):
        x = 20 + (i % 4) * ((W2 - 40) // 4)
        y = ly + (i // 4) * 26
        d2.rectangle([x, y + 4, x + 24, y + 17], fill=col)
        d2.text((x + 30, y + 2), lab, font=font(14), fill=(220, 220, 220))
    bx, by = 20, H2 - 30
    d2.line([(bx, by), (bx + 200 * s2, by)], fill=(240, 240, 240), width=3)
    d2.text((bx + 200 * s2 + 10, by - 9), "200 studs   (north is up)", font=font(14), fill=(220, 220, 220))
    img2.save(os.path.join(out, "Z4b_plan_big.png"))
    print(f"wrote {out}/Z4b_plan.png ({W} x {H}) and Z4b_plan_big.png ({W2} x {H2})")


if __name__ == "__main__":
    main()
