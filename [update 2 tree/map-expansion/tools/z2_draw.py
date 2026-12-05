r"""tools/z2_draw.py (contract Z2, 2026-11-22): the plan picture of Jackpot City, top down, TODAY beside WITH Z2.
What stands is grey (roads, sidewalks, the fill buildings from the place file, the bank); this contract's work is in
colour (the Skyway orange with its piers, the new streets blue, the plates, courts and lanes, the places by district,
the catalogue buildings' lots, the landmarks); the fill buildings prep moves out are left out of the right half.

    python -I tools/z2_draw.py <old layout.json> <new layout.json> <plan.json> <place dump.json> <moved names file> <out.png>
"""
import json
import math
import sys

from PIL import Image, ImageDraw, ImageFont

OLD = json.load(open(sys.argv[1]))
NEW = json.load(open(sys.argv[2]))
PLAN = json.load(open(sys.argv[3]))
DUMP = json.load(open(sys.argv[4]))
MOVED = set(open(sys.argv[5]).read().split())
OUT = sys.argv[6]
X0, X1, Z0, Z1 = -800, 1500, -7700, -3940
S = 0.3
PW, PH = int((X1 - X0) * S), int((Z1 - Z0) * S)
TOPBAR, BOTTOM, GAP = 64, 250, 24
W, H = PW * 2 + GAP + 40, TOPBAR + PH + BOTTOM
img = Image.new("RGB", (W, H), (24, 24, 28))
d = ImageDraw.Draw(img)


def font(sz, bold=False):
    for name in (("arialbd.ttf" if bold else "arial.ttf"), "DejaVuSans.ttf"):
        try:
            return ImageFont.truetype(name, sz)
        except OSError:
            pass
    return ImageFont.load_default()


F_T, F_H, F_S, F_XS = font(22, True), font(15, True), font(13), font(11)
BG = (40, 38, 36)
GREY_ROAD, GREY_WALK, GREY_BLDG = (92, 92, 98), (128, 126, 120), (74, 74, 80)
DIST = {"OldTown": (205, 120, 82), "ResortRow": (150, 104, 214), "DesertEdge": (226, 186, 112), "SouthGate": (156, 186, 214)}
LOOK = {"road": (96, 140, 196), "walk": (176, 172, 160), "plaza": (214, 196, 156), "lawn": (88, 160, 72), "water": (64, 150, 214),
        "stone": (210, 200, 180), "dark": (90, 84, 110), "deck": (150, 146, 140), "metal": (60, 60, 70), "glass": (50, 80, 110),
        "gold": (230, 186, 80), "white": (236, 232, 222)}
GROUP = {"OldTown": "OldTown", "Courtyard": "OldTown", "ResortRow": "ResortRow", "SkywayPark": "ResortRow", "DesertEdge": "DesertEdge",
         "CarPark": "DesertEdge", "SouthGate": "SouthGate"}


def panel(ox):
    """(each panel is drawn on its own image, clipped to it, then pasted at its place)"""
    def P(x, z):
        return ((x - X0) * S, (z - Z0) * S)
    return P


def seg_poly(P, a, b, half):
    dx, dz = b[0] - a[0], b[2] - a[2]
    L = math.hypot(dx, dz)
    if L < 1e-6:
        return None
    nx, nz = -dz / L * half, dx / L * half
    return [P(a[0] + nx, a[2] + nz), P(b[0] + nx, b[2] + nz), P(b[0] - nx, b[2] - nz), P(a[0] - nx, a[2] - nz)]


def trimmed(ch):
    pts = [list(p) for p in ch["pts"]]
    for key, i, j in (("trim0", 0, 1), ("trim1", -1, -2)):
        t = ch.get(key)
        if t:
            a, b = pts[i], pts[j]
            L = math.dist(a, b)
            pts[i] = [a[k] + (b[k] - a[k]) * t / L for k in range(3)]
    return pts


def chains(P, lay, colour_of):
    order = sorted(lay["chains"], key=lambda c: 1 if c.get("raised") else 0)
    for ch in order:
        col = colour_of(ch)
        if col is None:
            continue
        pts = trimmed(ch)
        for i in range(len(pts) - 1):
            q = seg_poly(P, pts[i], pts[i + 1], ch["width"] / 2)
            if q:
                d.polygon(q, fill=col)
        if ch.get("barriers") and ch.get("mine"):
            for i in range(len(pts) - 1):
                for side in (1, -1):
                    a, b = pts[i], pts[i + 1]
                    dx, dz = b[0] - a[0], b[2] - a[2]
                    L = math.hypot(dx, dz)
                    nx, nz = -dz / L * side * (ch["width"] / 2 + 1), dx / L * side * (ch["width"] / 2 + 1)
                    d.line([P(a[0] + nx, a[2] + nz), P(b[0] + nx, b[2] + nz)], fill=(90, 230, 255), width=1)


def walks(P, lay):
    for w in lay["walks"]:
        d.rectangle([P(w["x0"], w["z0"]), P(w["x1"], w["z1"])], fill=GREY_WALK)


def rect_pts(P, cx, cz, ux, uz, hw, hd):
    nx, nz = uz, -ux
    return [P(cx + ux * hw + nx * hd, cz + uz * hw + nz * hd), P(cx - ux * hw + nx * hd, cz - uz * hw + nz * hd),
            P(cx - ux * hw - nx * hd, cz - uz * hw - nz * hd), P(cx + ux * hw - nx * hd, cz + uz * hw - nz * hd)]


def fill_buildings(P, skip):
    for m in DUMP["models"]:
        if m["folder"] != "FillJ" or m["name"] in skip:
            continue
        cx, cz, ux, uz, hw, hd = m["rect"]
        d.polygon(rect_pts(P, cx, cz, ux, uz, hw, hd), fill=GREY_BLDG, outline=(110, 110, 118))
    for pl in DUMP["places"]:
        x0, x1, z0, z1 = pl["box"]
        d.rectangle([P(x0, z0), P(x1, z1)], fill=(96, 92, 70), outline=(150, 140, 90))


def hull2(points):
    pts = sorted(set((round(x, 3), round(z, 3)) for x, z in points))
    if len(pts) < 3:
        return pts

    def cross(o, a, b):
        return (a[0] - o[0]) * (b[1] - o[1]) - (a[1] - o[1]) * (b[0] - o[0])
    lo, up = [], []
    for p in pts:
        while len(lo) >= 2 and cross(lo[-2], lo[-1], p) <= 0:
            lo.pop()
        lo.append(p)
    for p in reversed(pts):
        while len(up) >= 2 and cross(up[-2], up[-1], p) <= 0:
            up.pop()
        up.append(p)
    return lo[:-1] + up[:-1]


def plan_items(P):
    for it in PLAN["items"]:
        if it["k"] == "slab":
            g = GROUP.get(it["group"])
            col = LOOK.get(it["look"], (200, 0, 200))
            if it["look"] == "walk":
                col = (186, 182, 168)
            elif it["look"] == "road":
                col = (104, 120, 150) if it["group"] in ("Plates", "Courts", "CarPark", "DesertEdge", "Courtyard", "ResortRow", "SouthGate") else (110, 110, 140)
            d.polygon([P(x, z) for x, z in it["poly"]], fill=col)
    for it in PLAN["items"]:
        if it["k"] in ("box", "cyl") and not it.get("deco") and it["c"][1] < 60:
            h = hull2([(c[0], c[2]) for c in it["corners"]])
            if len(h) >= 3:
                g = GROUP.get(it["group"])
                col = DIST.get(g) if g and it.get("look") in ("dark", "white", "deck") and it.get("name") in ("PodiumWall", "Wall", "HallWall", "Level1", "LandingWall") else LOOK.get(it["look"], (200, 0, 200))
                if it["group"] == "Landmarks":
                    col = (240, 200, 90)
                d.polygon([P(x, z) for x, z in h], fill=col, outline=(30, 30, 30))
    for it in PLAN["items"]:
        if it["k"] == "bldg":
            cx, cz = it["c"]
            fx, fz = it["f"]
            q = rect_pts(P, cx, cz, fz, -fx, it["w"] / 2, it["d"] / 2)
            d.polygon(q, fill=DIST.get(it["district"], (150, 150, 150)), outline=(30, 30, 30))
    for it in PLAN["items"]:
        if it["k"] == "palm":
            x, z = it["p"][0], it["p"][2]
            d.ellipse([P(x - 4, z - 4), P(x + 4, z + 4)], fill=(60, 170, 80))
        elif it["k"] in ("umbrella", "bench", "crate"):
            x, z = it["p"][0], it["p"][2]
            d.ellipse([P(x - 3, z - 3), P(x + 3, z + 3)], fill=(255, 110, 170))
    for pr in PLAN["piers"]:
        x, z = pr["p"]
        d.rectangle([P(x - 4, z - 4), P(x + 4, z + 4)], fill=(230, 60, 50))


def label(P, x, z, text, f, col=(255, 255, 255), anchor="mm"):
    px, pz = P(x, z)
    d.text((px + 1, pz + 1), text, font=f, fill=(0, 0, 0), anchor=anchor)
    d.text((px, pz), text, font=f, fill=col, anchor=anchor)


def scale_bar(P):
    x, z = -760, -3990
    a, b = P(x, z), P(x + 500, z)
    d.rectangle([a[0], a[1] - 4, b[0], a[1]], fill=(240, 240, 240))
    for k in range(6):
        px = a[0] + (b[0] - a[0]) * k / 5
        d.line([px, a[1] - 8, px, a[1]], fill=(240, 240, 240), width=1)
    d.text((a[0], a[1] - 22), "0", font=F_XS, fill=(240, 240, 240))
    d.text((b[0] - 30, a[1] - 22), "500 studs", font=F_XS, fill=(240, 240, 240))
    n = P(1440, -7640)
    d.polygon([(n[0], n[1] - 14), (n[0] - 7, n[1] + 6), (n[0] + 7, n[1] + 6)], fill=(240, 240, 240))
    d.text((n[0] - 4, n[1] + 8), "N", font=F_XS, fill=(240, 240, 240))


# --- the two panels ---
canvas, cd = img, d
for k, title in ((0, "TODAY (the place file of 2026-11-22 21:02Z, the layout as it stands)"), (1, "WITH Z2 (the new layouts/main.lua block + 71_structure_J.lua's plan)")):
    ox = 20 + k * (PW + GAP)
    P = panel(ox)
    pimg = Image.new("RGB", (PW, PH), BG)
    d = ImageDraw.Draw(pimg)
    lay = OLD if k == 0 else NEW
    walks(P, lay)
    if k == 0:
        chains(P, lay, lambda ch: GREY_ROAD if ch["kind"] == "road" else (110, 110, 90))
        fill_buildings(P, set())
    else:
        chains(P, lay, lambda ch: None if ch.get("mine") else (GREY_ROAD if ch["kind"] == "road" else (110, 110, 90)))
        fill_buildings(P, MOVED)
        plan_items(P)
        chains(P, {"chains": [c for c in lay["chains"] if c.get("mine") and not c.get("raised")]}, lambda ch: (70, 150, 225))
        chains(P, {"chains": [c for c in lay["chains"] if c.get("mine") and c.get("raised")]}, lambda ch: (240, 150, 40))
        for pr in PLAN["piers"]:
            x, z = pr["p"]
            d.rectangle([P(x - 3.5, z - 3.5), P(x + 3.5, z + 3.5)], fill=(230, 60, 50))
        # districts and landmarks
        for x0, z0, x1, z1, name in ((-310, -7410, 410, -6110, "OLD TOWN"), (-310, -6110, 410, -4830, ""), (410, -5490, 1310, -4830, ""),
                                     (410, -7410, 1310, -5490, "DESERT EDGE"), (-310, -4830, 1310, -4190, "SOUTH GATE")):
            pass
        label(P, 40, -7330, "OLD TOWN", F_H, (255, 190, 150))
        label(P, 760, -7330, "DESERT EDGE", F_H, (255, 225, 160))
        label(P, 60, -5560, "RESORT ROW", F_H, (205, 170, 255))
        label(P, 860, -4980, "RESORT ROW", F_XS, (205, 170, 255))
        label(P, 60, -4380, "SOUTH GATE", F_H, (190, 215, 240))
        for x, z, t in ((400, -7545, "THE NEEDLE"), (400, -4055, "WELCOME SIGN"), (292, -7172, "LUCKY STAR SQ."), (985, -6522, "THE ARROW"),
                        (770, -5160, "CHIP STACK (FOUNTAIN COURT)")):
            px, pz = P(x, z)
            d.regular_polygon((px, pz, 6), 5, fill=(255, 220, 90), outline=(0, 0, 0))
            label(P, x, z + (40 if z < -5000 else -40), t, F_XS, (255, 235, 150))
        label(P, -470, -5960, "SKYWAY", F_XS, (255, 190, 90))
        label(P, -560, -5875, "<- North Spur (exit + merge)", F_XS, (255, 190, 90), "lm")
    scale_bar(P)
    canvas.paste(pimg, (ox, TOPBAR))
    d = cd
    d.text((ox, 16), title, font=F_H, fill=(240, 240, 240))
# --- the legend ---
ly = TOPBAR + PH + 16
items = [((92, 92, 98), "roads that stand"), (GREY_WALK, "sidewalks"), (GREY_BLDG, "fill buildings that stand"), ((96, 92, 70), "the bank"),
         ((240, 150, 40), "THE SKYWAY (raised, y 21; cyan: its barriers' neon)"), ((230, 60, 50), "its piers"), ((70, 150, 225), "new streets (ground)"),
         ((104, 120, 150), "plates, courts, lanes, car parks (0.05 under the road)"), ((186, 182, 168), "new sidewalks / cut corners laid again"),
         ((214, 196, 156), "plazas"), ((88, 160, 72), "lawns"), ((64, 150, 214), "water"),
         (DIST["OldTown"], "OLD TOWN buildings"), (DIST["ResortRow"], "RESORT ROW"), (DIST["DesertEdge"], "DESERT EDGE"), (DIST["SouthGate"], "SOUTH GATE"),
         ((60, 170, 80), "palms (crashable)"), ((255, 110, 170), "stalls, parasols, benches, crates (crashable)"), ((255, 220, 90), "landmarks")]
cols = 3
for i, (c, t) in enumerate(items):
    x = 24 + (i % cols) * ((W - 40) // cols)
    y = ly + (i // cols) * 22
    d.rectangle([x, y + 3, x + 16, y + 15], fill=c, outline=(20, 20, 20))
    d.text((x + 22, y + 1), t, font=F_S, fill=(230, 230, 230))
note = ("Grey = what stands; colour = contract Z2. Right half: the fill buildings prep moves out (to ServerStorage.MXRemoved.StructJ) are not drawn; "
        "catalogue buildings are drawn as their lots (each building fits inside).")
d.text((24, H - 34), note, font=F_XS, fill=(200, 200, 200))
d.text((W - 20, 16), "JACKPOT CITY", font=F_T, fill=(255, 215, 120), anchor="ra")
img.save(OUT)
print(OUT, W, H)
