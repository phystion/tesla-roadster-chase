r"""tools/z1c_plan.py (contract Z1c, 2026-11-23): the two pictures, drawn from the design's own data.
  reports/Z1c_plan.png    Bowline TODAY (flat, as built this morning) beside Bowline REVISED, one scale, from above: the
                          streets (the standing ones grey), sidewalks, every lot by kind, every building's footprint (Pack /
                          the kit's; the optional tier outlined), the retaining walls, THE CHANDLER BRIDGE, THE MARKET, THE
                          QUARTERDECK.
  reports/Z1c_relief.png  the revised district coloured by height with contour lines (every 2, heavy every 10), the walls,
                          the junction heights; four street profiles (length against height, the bridge drawn); a section
                          across the district (height x5) and THE CHANDLER BRIDGE at true scale with a car on each road.
    python -I tools/z1c_plan.py
"""
import json
import math
import os
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFont

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from z1c_lib import add, sub, mul, dot, length, unit, lerp, deck, inside  # noqa: E402
from z1b_geom import seg_hit  # noqa: E402
from z1c_ground import Ground  # noqa: E402

HERE = os.path.dirname(os.path.abspath(__file__))
MX = os.path.dirname(HERE)
DATA = os.path.join(HERE, "z1c_data")
R = json.load(open(os.path.join(DATA, "z1c_roads.json")))
B = json.load(open(os.path.join(DATA, "z1c_blocks.json")))
F = json.load(open(os.path.join(DATA, "z1c_fill.json")))
Z = json.load(open(os.path.join(HERE, "z1b_data", "z1b_district.json")))
OLD = json.load(open(os.path.join(HERE, "z1b_data", "z1b_blocks.json")))
BUILT = json.load(open(os.path.join(DATA, "west_built_dump.json")))
KREAL = {}
kr = os.path.join(DATA, "kit_real.json")
if os.path.exists(kr):
    KREAL = {r["name"]: r for r in json.load(open(kr))}


def font(sz, bold=False):
    for name in (("arialbd.ttf" if bold else "arial.ttf"), ("segoeuib.ttf" if bold else "segoeui.ttf")):
        try:
            return ImageFont.truetype(name, sz)
        except OSError:
            continue
    return ImageFont.load_default()


BG = (18, 20, 26)
PANEL = (28, 31, 39)
TXT = (232, 232, 236)
SUB = (170, 174, 186)
GREY_ROAD = (88, 90, 98)
NEW_ROAD = {52: (246, 166, 48), 36: (70, 170, 236), 24: (236, 110, 190)}
WALKC = (150, 146, 138)
KIND = {"court": (112, 86, 72), "yard": (128, 104, 86), "carpark": (52, 56, 66), "garden": (50, 104, 64), "pocket": (50, 104, 64),
        "square": (176, 156, 120), "market": (96, 70, 104)}
PACKC = (236, 168, 116)
KITC = (214, 120, 92)
WALLC = (16, 16, 18)
X0, X1, Z0, Z1 = -15060, -12750, -2480, -240
FLAT = set(c["name"] for c in Z["chains"])


def standing_chains():
    out = []
    for c in BUILT["chains"]:
        if c["name"] in FLAT:
            continue
        pts = [(p[0], p[2]) for p in c["pts"]]
        if max(p[0] for p in pts) < X0 - 300 or min(p[0] for p in pts) > X1 + 300 or max(p[1] for p in pts) < Z0 - 300 or min(p[1] for p in pts) > Z1 + 300:
            continue
        out.append(c)
    return out


STAND = standing_chains()


def quads_of(c, flat=False):
    if flat:
        p3 = [(p[0], 0.0, p[1]) for p in c["pts"]]
    else:
        p3 = [(p[0], p[1], p[2]) for p in c["pts"]]
    w = max(c["widths"]) if c.get("widths") else c["width"]
    return deck(p3, w, c.get("trim0"), c.get("trim1"), c.get("lowStart", False))[2]


class View:
    def __init__(self, img, ox, oy, s):
        self.d = ImageDraw.Draw(img)
        self.ox, self.oy, self.s = ox, oy, s

    def P(self, p):
        return (self.ox + (p[0] - X0) * self.s, self.oy + (p[1] - Z0) * self.s)

    def poly(self, pts, fill=None, outline=None, width=1):
        self.d.polygon([self.P(p) for p in pts], fill=fill, outline=outline, width=width)

    def line(self, pts, fill, width=1):
        self.d.line([self.P(p) for p in pts], fill=fill, width=width)


def draw_standing(v):
    for c in STAND:
        for q in quads_of(c):
            v.poly(q, fill=GREY_ROAD)


def draw_plan_flat(v):
    for blk in OLD["blocks"]:
        v.poly(blk["kerb"], fill=WALKC)
        if blk.get("lot"):
            v.poly(blk["lot"], fill=KIND.get(blk["kind"], (90, 90, 90)))
    for c in Z["chains"]:
        for q in quads_of({"pts": c["pts"], "width": c["width"], "widths": c.get("widths"), "trim0": c.get("trim0"), "trim1": c.get("trim1")}, flat=True):
            v.poly(q, fill=NEW_ROAD.get(c["width"], (200, 200, 200)))
    for bd in OLD["buildings"]:
        v.poly(bd["fp"], fill=PACKC, outline=(120, 80, 60))


def kit_box(bd):
    r = KREAL.get(bd["id"])
    f = bd["f"]
    ux, uz = -f[1], f[0]
    if r:
        e = r["extent"]
        wc = bd.get("wc", bd["c"])
        cx, cz = (e[0] + e[1]) / 2, (e[2] + e[3]) / 2
        ctr = add(wc, add(mul((ux, uz), cx), mul(f, -cz)))
        hw, hd = (e[1] - e[0]) / 2, (e[3] - e[2]) / 2
    else:
        ctr, hw, hd = bd["c"], bd["w"] / 2, bd["d"] / 2
    return [add(ctr, add(mul((ux, uz), hw * a), mul(f, hd * b))) for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1))]


def wall_poly(w):
    if w.get("centred"):
        a = add(w["a"], mul(w["n"], -w["thick"] / 2))
        b = add(w["b"], mul(w["n"], -w["thick"] / 2))
    else:
        a, b = w["a"], w["b"]
    return [a, b, add(b, mul(w["n"], w["thick"])), add(a, mul(w["n"], w["thick"]))]


def draw_plan_new(v):
    for blk in B["blocks"]:
        v.poly(blk["kerb"], fill=WALKC)
        kind = "market" if blk["id"] == B["ramp"]["block"] else blk["kind"]
        v.poly(blk["lot"], fill=KIND.get(kind, (90, 90, 90)))
    for pv in B["pavings"]:
        col = (60, 64, 76) if pv["kind"] != "square" else (196, 178, 140)
        v.poly(pv["poly"], fill=col)
    order = sorted(R["chains"], key=lambda c: (c["name"] == "TC1e", c["width"] != 52))
    for c in order:
        if c["name"] == "TC1e":
            # the bridge's walks under its deck in the drawing (they lie beside it)
            for w in B["walks"]:
                if w.get("bridge"):
                    v.poly(w["q"], fill=(214, 206, 190))
        col = NEW_ROAD.get(c["width"], (200, 200, 200))
        for q in quads_of(c):
            v.poly(q, fill=col)
    for pp in B["parapets"]:
        v.line([pp["a"], pp["b"]], (250, 250, 250), 2)
    for a in B["abutments"]:
        p0, p1, n = a["a"], a["b"], a["n"]
        v.poly([p0, p1, add(p1, mul(n, a["thick"])), add(p0, mul(n, a["thick"]))], fill=(60, 52, 46))
    for w in B["walls"]:
        v.poly(wall_poly(w), fill=WALLC)
    rp = B["ramp"]
    s, d = rp["start"], rp["dir"]
    n = (-d[1], d[0])
    hw = rp["w"] / 2
    v.poly([add(s, mul(n, -hw)), add(s, mul(n, hw)), add(add(s, mul(d, rp["len"])), mul(n, hw)), add(add(s, mul(d, rp["len"])), mul(n, -hw))], fill=(150, 146, 140))
    for bd in F["buildings"]:
        box = bd["box"] if bd["kind"] == "Pack" else kit_box(bd)
        col = PACKC if bd["kind"] == "Pack" else KITC
        if bd.get("optional"):
            v.poly(box, fill=None, outline=col, width=3)
        else:
            v.poly(box, fill=col, outline=(110, 70, 50))
    for t in F["trees"]:
        x, y = v.P(t["p"])
        v.d.ellipse([x - 3, y - 3, x + 3, y + 3], fill=(84, 170, 92))


def scale_bar(d, x, y, s, studs, f):
    d.line([(x, y), (x + studs * s, y)], fill=TXT, width=3)
    for k in range(0, studs + 1, 100):
        d.line([(x + k * s, y - 5), (x + k * s, y + 5)], fill=TXT, width=2)
    d.text((x + studs * s + 10, y - 9), "%d studs (north is up)" % studs, fill=TXT, font=f)


def label(d, x, y, txt, f, dx=0, dy=0, bg=(250, 240, 200), fg=(30, 30, 30)):
    tw = d.textlength(txt, font=f)
    bx, by = x + dx, y + dy
    if dx or dy:
        d.line([(x, y), (bx + tw / 2, by + 10)], fill=bg, width=2)
    d.rectangle([bx - 4, by - 2, bx + tw + 4, by + 20], fill=bg)
    d.text((bx, by), txt, fill=fg, font=f)


# ------------------------------------------------------------------------------------------------- the plan picture
def plan_picture(path):
    s = 0.5
    pw, ph = int((X1 - X0) * s), int((Z1 - Z0) * s)
    W, H = 2 * pw + 88, ph + 330
    img = Image.new("RGB", (W, H), BG)
    d = ImageDraw.Draw(img)
    ft, fb, fs = font(30, True), font(19), font(16)
    nP = sum(1 for b in F["buildings"] if b["kind"] == "Pack")
    nK = len(F["buildings"]) - nP
    nO = sum(1 for b in F["buildings"] if b.get("optional"))
    d.text((24, 16), "BOWLINE (Neon Harbor's south-west): today, flat  |  revised: on its ground, its buildings at the game's scale", fill=TXT, font=ft)
    d.text((24, 56), "one scale, north up; standing streets grey; new decks by width; lots by kind; buildings: Pack (light), city kit (dark), the optional tier outlined; walls black",
           fill=SUB, font=fb)
    osc = [b["scale"] for b in OLD["buildings"]]
    panels = (("TODAY: flat (every street at 0), %d buildings at x%.2f .. %.2f (the catalogue's doors ~10 at x1: %.1f .. %.1f)" % (
        len(OLD["buildings"]), min(osc), max(osc), 10 * min(osc), 10 * max(osc)), draw_plan_flat),
              ("REVISED: %d buildings (%d Pack x0.62 .. 0.8, %d city kit; %d of them optional), lots in terraces" % (len(F["buildings"]), nP, nK, nO), draw_plan_new))
    for k, (title, fn) in enumerate(panels):
        ox, oy = 24 + k * (pw + 40), 120
        panel = Image.new("RGB", (pw, ph), PANEL)
        v = View(panel, 0, 0, s)
        draw_standing(v)
        fn(v)
        img.paste(panel, (ox, oy))
        d.text((ox + 8, oy + ph + 8), title, fill=TXT, font=fb)
    ox = 24 + pw + 40
    v = View(img, ox, 120, s)
    bx, by = v.P(R["bridge"]["p"])
    label(d, bx, by, "THE CHANDLER BRIDGE: Broadway passes under (22 clear)", fs, 40, -120)
    rx, ry = v.P(B["ramp"]["start"])
    label(d, rx, ry, "THE MARKET (-12, a ramp down)", fs, -40, 50)
    sq = next(b["c"] for b in B["blocks"] if b["id"] == "B03")
    qx, qy = v.P(sq)
    label(d, qx, qy, "THE QUARTERDECK (+6)", fs, -60, -80)
    lx, ly_ = v.P((-14560, -1720))
    label(d, lx, ly_, "THE BLUFF (crest 22)", fs)
    lx, ly_ = v.P((-13380, -1020))
    label(d, lx, ly_, "THE BASIN (down to -5.5)", fs)
    lx, ly_ = v.P((-14250, -1300))
    label(d, lx, ly_, "THE CHANDLER RAMP", fs, -260, 40)
    ly = 120 + ph + 44
    items = [("Broadway 52 (line and level kept)", NEW_ROAD[52]), ("streets 36", NEW_ROAD[36]), ("lanes 24", NEW_ROAD[24]), ("standing streets", GREY_ROAD),
             ("sidewalks", WALKC), ("court / yard (paved)", KIND["court"]), ("car park", KIND["carpark"]), ("garden / pocket park", KIND["garden"]),
             ("the market", KIND["market"]), ("Pack building", PACKC), ("city-kit building", KITC), ("retaining wall", WALLC)]
    for i, (txt, col) in enumerate(items):
        x = 24 + (i % 4) * 560
        y = ly + (i // 4) * 30
        d.rectangle([x, y, x + 26, y + 18], fill=col, outline=(200, 200, 200))
        d.text((x + 36, y - 1), txt, fill=TXT, font=fs)
    S = R["summary"]
    d.text((24, ly + 104), "Revised: %.0f %% of the %d studs of street on a grade or a vertical curve, the streets from %.1f to %.1f; Chandler Avenue over Broadway at %g (no junction);"
           % (100 * S["graded_share"], S["length"], S["y_min"], S["y_max"], R["bridge"]["y"]), fill=SUB, font=fs)
    d.text((24, ly + 128), "%d retaining-wall pieces; lots levelled (one level or terraces); a paved bank or a thickened sidewalk where a lot is a little off its street." % len(B["walls"]),
           fill=SUB, font=fs)
    scale_bar(d, W - 560, ly + 124, s, 400, fs)
    img.save(path)
    print("saved", path, img.size)


# ------------------------------------------------------------------------------------------------- the relief picture
def cmap(h):
    stops = [(-12, (34, 74, 150)), (-6, (60, 130, 190)), (-1, (90, 170, 150)), (0, (110, 176, 110)), (6, (170, 200, 100)), (12, (226, 204, 92)),
             (18, (236, 150, 70)), (24, (210, 76, 60)), (30, (160, 40, 60))]
    if h <= stops[0][0]:
        return stops[0][1]
    for (a, ca), (b, cb) in zip(stops[:-1], stops[1:]):
        if h <= b:
            t = (h - a) / (b - a)
            return tuple(int(ca[i] + (cb[i] - ca[i]) * t) for i in range(3))
    return stops[-1][1]


def top_surface(G, step):
    """the plan's top surface every `step`: decks' and sidewalks' tops where they stand (the higher), else the ground"""
    xs = np.arange(X0, X1, step)
    zs = np.arange(Z0, Z1, step)
    Hs = np.full((len(zs), len(xs)), np.nan)
    for j, z in enumerate(zs):
        for i, x in enumerate(xs):
            p = (x + step / 2, z + step / 2)
            if not inside(Z["seam"], p):
                continue
            g = G.at(p[0], p[1])
            if g is not None:
                Hs[j, i] = g[0]
    tops = np.full_like(Hs, np.nan)
    items = []
    for c in R["chains"]:
        p3 = [(p[0], p[1], p[2]) for p in c["pts"]]
        _, secs, quads = deck(p3, max(c["widths"]) if c.get("widths") else c["width"], c.get("trim0"), c.get("trim1"), c.get("lowStart", False))
        for k, q in enumerate(quads):
            items.append((q, secs[k][0], secs[k + 1][0], c["pts"][k][1] + 0.4, c["pts"][k + 1][1] + 0.4))
    for w in B["walks"]:
        items.append((w["q"], w["q"][0], w["q"][1], w["h0"], w["h1"]))
    for q, a, b, y0, y1 in items:
        qx, qz = [p[0] for p in q], [p[1] for p in q]
        i0, i1 = int((min(qx) - X0) / step), int((max(qx) - X0) / step) + 1
        j0, j1 = int((min(qz) - Z0) / step), int((max(qz) - Z0) / step) + 1
        dd = sub(b, a)
        L2 = dd[0] ** 2 + dd[1] ** 2
        for j in range(max(0, j0), min(len(zs), j1 + 1)):
            for i in range(max(0, i0), min(len(xs), i1 + 1)):
                p = (xs[i] + step / 2, zs[j] + step / 2)
                if inside(q, p):
                    s = max(0, min(1, dot(sub(p, a), dd) / L2)) if L2 > 0 else 0
                    y = y0 + (y1 - y0) * s
                    if np.isnan(tops[j, i]) or y > tops[j, i]:
                        tops[j, i] = y
    return xs, zs, np.where(np.isnan(tops), Hs, tops)


def relief_picture(path):
    G = Ground(R, B)
    step = 4.0
    xs, zs, show = top_surface(G, step)
    s = 0.46
    pw, ph = int((X1 - X0) * s), int((Z1 - Z0) * s)
    colw = 1220
    W = 20 + pw + 30 + colw + 20
    sec_h = 470
    H = 100 + max(ph + 70, 4 * 250) + sec_h + 40
    img = Image.new("RGB", (W, H), BG)
    d = ImageDraw.Draw(img)
    ft, fb, fs, fx = font(28, True), font(18), font(15), font(13)
    d.text((20, 14), "BOWLINE's RELIEF (contracts G1 / Z1c): the ground, every deck and sidewalk coloured by height; contours every 2 studs (heavy every 10)", fill=TXT, font=ft)
    d.text((20, 52), "THE BLUFF north-west of Broadway (crest 22 on Chandler Avenue); Broadway level at 0 along its foot, UNDER Chandler's bridge (24); THE BASIN south-east"
           " (-5.5); THE MARKET sunk to -12; THE QUARTERDECK raised to +6; walls black; yellow tags: junction heights", fill=SUB, font=fb)
    ox, oy = 20, 100
    panel = Image.new("RGB", (pw, ph), PANEL)
    v = View(panel, 0, 0, s)
    draw_standing(v)
    rgb = np.zeros((len(zs), len(xs), 3), dtype=np.uint8)
    mask = np.zeros((len(zs), len(xs)), dtype=bool)
    for j in range(len(zs)):
        for i in range(len(xs)):
            h = show[j, i]
            if not np.isnan(h):
                rgb[j, i] = cmap(h)
                mask[j, i] = True
    im = Image.fromarray(rgb, "RGB").resize((pw, ph), Image.NEAREST)
    mk = Image.fromarray((mask * 255).astype(np.uint8), "L").resize((pw, ph), Image.NEAREST)
    panel.paste(im, (0, 0), mk)
    v = View(panel, 0, 0, s)
    pd = v.d
    for lev in range(-12, 30, 2):
        heavy = lev % 10 == 0
        col = (16, 16, 20) if heavy else (48, 52, 60)
        for j in range(len(zs) - 1):
            for i in range(len(xs) - 1):
                a, b, c_ = show[j, i], show[j, i + 1], show[j + 1, i]
                if np.isnan(a):
                    continue
                if not np.isnan(b) and (a - lev) * (b - lev) < 0:
                    x = (i + 1) * step * s
                    pd.line([(x, j * step * s), (x, (j + 1) * step * s)], fill=col, width=2 if heavy else 1)
                if not np.isnan(c_) and (a - lev) * (c_ - lev) < 0:
                    y = (j + 1) * step * s
                    pd.line([(i * step * s, y), ((i + 1) * step * s, y)], fill=col, width=2 if heavy else 1)
    for w in B["walls"]:
        v.poly(wall_poly(w), fill=WALLC)
    for a in B["abutments"]:
        p0, p1, n = a["a"], a["b"], a["n"]
        v.poly([p0, p1, add(p1, mul(n, a["thick"])), add(p0, mul(n, a["thick"]))], fill=WALLC)
    for bd in F["buildings"]:
        v.poly(bd["box"] if bd["kind"] == "Pack" else kit_box(bd), outline=(30, 30, 34), width=1)
    for j in Z["junctions"]:
        if j["name"] == R["bridge"]["node"]:
            continue
        y = R["JH"][j["name"]]
        x_, y_ = v.P(j["p"])
        txt = "%g" % y
        tw = pd.textlength(txt, font=fx)
        pd.ellipse([x_ - tw / 2 - 5, y_ - 9, x_ + tw / 2 + 5, y_ + 9], fill=(250, 232, 150), outline=(60, 50, 20))
        pd.text((x_ - tw / 2, y_ - 8), txt, fill=(30, 30, 30), font=fx)
    img.paste(panel, (ox, oy))
    bx, by = ox + (R["bridge"]["p"][0] - X0) * s, oy + (R["bridge"]["p"][1] - Z0) * s
    label(d, bx, by, "Chandler 24 OVER Broadway 0 (22 clear, no junction)", fs, 30, -80, bg=(150, 40, 50), fg=(255, 255, 255))
    ky = oy + ph + 18
    for k in range(-12, 31):
        d.rectangle([20 + (k + 12) * 12, ky, 20 + (k + 13) * 12, ky + 16], fill=cmap(k))
    for k in range(-12, 31, 6):
        d.text((16 + (k + 12) * 12, ky + 20), "%d" % k, fill=TXT, font=fx)
    scale_bar(d, 620, ky + 8, s, 400, fs)
    # --------------------------------------------------------------------------------------------- the profiles
    px0 = ox + pw + 30
    pwid = colw
    panels = [("TC1", "CHANDLER AVENUE (AI traffic), the bluff's spine: from the seam (0) up to the crest at Linden Row (22), OVER Broadway on its bridge (24), down its embankment to Wharf Street (0)"),
              ("TL6", "MILL STREET (AI traffic), a hill street: from the seam (0) over the bluff, 18 at Chandler Avenue, down to the seam (0)"),
              ("TL7", "COOPER STREET, the bluff's south shoulder: from the seam (0) up to 16, along it, down to the seam (0)"),
              ("TL9", "QUAY STREET (AI traffic) through THE BASIN: from the seam (0) down to -5.5 at Grove Avenue, up to Chandler Avenue (0)")]
    py = 100
    phh = 236
    for sname, title in panels:
        ln = R["lines"][sname]
        S_ = ln["S"]
        ys = ln["ys"]
        L = S_[-1]
        d.rectangle([px0, py, px0 + pwid, py + phh], fill=PANEL)
        d.text((px0 + 10, py + 6), title, fill=TXT, font=fs)
        ymin, ymax = -14, 28
        gx0, gx1 = px0 + 44, px0 + pwid - 16
        gy0, gy1 = py + 36, py + phh - 24

        def X(sv, gx0=gx0, gx1=gx1, L=L):
            return gx0 + (gx1 - gx0) * sv / L

        def Y(yv, gy0=gy0, gy1=gy1):
            return gy1 - (gy1 - gy0) * (yv - ymin) / (ymax - ymin)
        for yy in range(-10, 30, 5):
            d.line([(gx0, Y(yy)), (gx1, Y(yy))], fill=(46, 50, 60), width=1)
            d.text((px0 + 10, Y(yy) - 8), "%d" % yy, fill=SUB, font=fx)
        for side, col in ((40, (110, 160, 110)), (-40, (90, 130, 170))):
            gpts = []
            for k in range(0, int(L), 6):
                for i in range(len(S_) - 1):
                    if S_[i] <= k <= S_[i + 1]:
                        t = (k - S_[i]) / (S_[i + 1] - S_[i]) if S_[i + 1] > S_[i] else 0
                        a, b = ln["pts"][i], ln["pts"][i + 1]
                        dd = unit(sub(b, a))
                        p = add(lerp(a, b, t), mul((-dd[1], dd[0]), side))
                        g = G.at(p[0], p[1])
                        if g:
                            gpts.append((X(k), Y(g[0])))
                        break
            if len(gpts) > 1:
                d.line(gpts, fill=col, width=1)
        d.line([(X(S_[i]), Y(ys[i])) for i in range(len(S_))], fill=(250, 214, 90), width=3)
        for j in Z["junctions"]:
            if sname in j["on"] and j["name"] in ln["names"]:
                k = ln["names"].index(j["name"])
                x_ = X(S_[k])
                d.line([(x_, gy0), (x_, gy1)], fill=(120, 124, 136), width=1)
                lab = ("Broadway" if j["name"] == R["bridge"]["node"] else j["name"][-3:]) + " " + ("%g" % ys[k])
                d.text((x_ + 3, gy0 - 2), lab, fill=SUB, font=fx)
        if sname == "TC1":
            k = ln["names"].index(R["bridge"]["node"])
            x_ = X(S_[k])
            hw = 40 * (gx1 - gx0) / L
            d.rectangle([x_ - hw, Y(0.8), x_ + hw, Y(-1.6)], fill=(246, 166, 48))
            d.text((x_ - 70, Y(-2.5) + 2), "Broadway (0) under the bridge", fill=(246, 166, 48), font=fx)
        note = "%d studs long; height drawn x%.1f; thin lines: the ground 40 each side" % (L, ((gy1 - gy0) / (ymax - ymin)) / ((gx1 - gx0) / L))
        d.text((gx1 - d.textlength(note, font=fx), gy1 + 4), note, fill=SUB, font=fx)
        py += phh + 14
    # --------------------------------------------------------------------------------------------- the two sections
    sy = 100 + max(ph + 70, 4 * 250)
    secw = (W - 60) // 2
    # A: across the district, north-west to south-east (height x5)
    ax0 = 20
    d.rectangle([ax0, sy, ax0 + secw, sy + sec_h], fill=PANEL)
    p0, p1 = (-14900, -2330), (-13560, -470)
    Ls = length(sub(p1, p0))
    gx0, gx1 = ax0 + 40, ax0 + secw - 20
    gy1 = sy + sec_h - 40
    EXA = round(((gy1 - (sy + 70)) / 44.0) / ((gx1 - gx0) / Ls))
    d.text((ax0 + 10, sy + 6), "A SECTION across the district, north-west to south-east (the bluff, Broadway, the market, the basin); height drawn x%d" % EXA, fill=TXT, font=fs)

    def SX(u):
        return gx0 + (gx1 - gx0) * u / Ls

    def SYa(y):
        return gy1 - (y + 14) * EXA * (gx1 - gx0) / Ls

    pts = []
    for u in np.arange(0, Ls, 4):
        p = lerp(p0, p1, u / Ls)
        g = G.at(p[0], p[1])
        if g:
            pts.append((SX(u), SYa(g[0])))
    if len(pts) > 1:
        poly = pts + [(pts[-1][0], gy1 + 10), (pts[0][0], gy1 + 10)]
        d.polygon(poly, fill=(92, 112, 84))
        d.line(pts, fill=(140, 180, 120), width=2)
    # the decks the section crosses (their tops), the labels staggered where they crowd
    hits = []
    for c in R["chains"]:
        P = [(p[0], p[2]) for p in c["pts"]]
        for i in range(len(P) - 1):
            h = seg_hit(p0, p1, P[i], P[i + 1])
            if h:
                t, u2, q = h
                y = c["pts"][i][1] + (c["pts"][i + 1][1] - c["pts"][i][1]) * u2 + 0.4
                hits.append((t * Ls, y, c))
    hits.sort(key=lambda r: r[0])
    last_x, row = -1e9, 0
    for u, y, c in hits:
        x_ = SX(u)
        half = (c["width"] / 2) * (gx1 - gx0) / Ls
        d.rectangle([x_ - max(2, half), SYa(y), x_ + max(2, half), SYa(y - 2)], fill=NEW_ROAD.get(c["width"], (200, 200, 200)))
        row = row + 1 if x_ - last_x < 110 else 0
        last_x = x_
        ly = SYa(y) - 20 - 18 * row
        d.line([(x_, SYa(y)), (x_, ly + 16)], fill=(120, 124, 136), width=1)
        d.text((x_ - 18, ly), "%s %g" % (c["label"].split()[0], round(y - 0.4, 1)), fill=TXT, font=fx)
    for yy in (-10, 0, 10, 20):
        d.line([(gx0, SYa(yy)), (gx1, SYa(yy))], fill=(60, 64, 74), width=1)
        d.text((ax0 + 8, SYa(yy) - 8), "%d" % yy, fill=SUB, font=fx)
    d.text((gx0, gy1 + 14), "%d studs, north-west (left) to south-east" % Ls, fill=SUB, font=fx)
    # B: THE CHANDLER BRIDGE at true scale, cut along Chandler's middle line (Broadway seen in its cross-section)
    bx0 = ax0 + secw + 20
    d.rectangle([bx0, sy, bx0 + secw, sy + sec_h], fill=PANEL)
    d.text((bx0 + 10, sy + 6), "THE CHANDLER BRIDGE at true scale, cut along Chandler Avenue's middle line: Broadway (0) under it between its abutments; a Roadster on each road", fill=TXT, font=fs)
    jx = tuple(R["bridge"]["p"])
    U, V_ = B["U"], B["V"]
    ch = next(c for c in R["chains"] if c["name"] == "TC1e")
    P = [(p[0], p[2]) for p in ch["pts"]]
    k = min(range(len(P) - 1), key=lambda i: length(sub(lerp(P[i], P[i + 1], 0.5), jx)))
    cdir = unit(sub(P[k + 1], P[k]))
    half = 75.0
    sc = (secw - 60) / (2 * half)
    cx0 = bx0 + 30
    base = sy + sec_h - 50

    def BX(u):
        return cx0 + (u + half) * sc

    def BY(y):
        return base - (y + 3) * sc
    gpts = []
    for u in np.arange(-half, half + 0.1, 1):
        p = add(jx, mul(cdir, u))
        g = G.at(p[0], p[1])
        if g:
            gpts.append((BX(u), BY(g[0])))
    if len(gpts) > 1:
        d.polygon(gpts + [(gpts[-1][0], base + 30), (gpts[0][0], base + 30)], fill=(92, 112, 84))
    # Broadway's deck, walks and the abutments behind them, as the cut along Chandler's line meets them (it crosses
    # Broadway at an angle: each width along the cut is the square one / sin of it)
    sn = abs(U[0] * cdir[1] - U[1] * cdir[0])
    k_ = 1.0 / max(0.2, sn)
    d.rectangle([BX(-26 * k_), BY(0.4), BX(26 * k_), BY(-1.6)], fill=(246, 166, 48))
    for sgn in (-1, 1):
        w0, w1 = sorted((sgn * 26 * k_, sgn * 40 * k_))
        d.rectangle([BX(w0), BY(0.8), BX(w1), BY(-1.2)], fill=WALKC)
        a0, a1 = sorted((sgn * 40 * k_, sgn * 46 * k_))
        d.rectangle([BX(a0), BY(R["bridge"]["y"] + 0.4 - 2), BX(a1), BY(-1.4)], fill=(112, 106, 100))
    d.text((BX(-half) + 4, base + 34), "Chandler crosses Broadway at %.0f degrees: the widths along the cut are x%.2f" % (math.degrees(math.asin(min(1.0, sn))), k_), fill=SUB, font=fx)
    yb = R["bridge"]["y"]
    d.rectangle([BX(-half), BY(yb + 0.4), BX(half), BY(yb - 1.6)], fill=(70, 170, 236))
    d.line([(BX(0), BY(0.4)), (BX(0), BY(yb - 1.6))], fill=(250, 250, 250), width=1)
    d.text((BX(2), BY(17)), "%.1f clear over Broadway's deck (%.1f over its walks)" % (yb - 1.6 - 0.4, yb - 1.6 - 0.8), fill=TXT, font=fs)
    d.text((BX(-half) + 4, BY(yb + 0.4) - 22), "Chandler Avenue at %g (its deck 2 thick)" % yb, fill=(160, 210, 250), font=fs)
    d.text((BX(47 * k_) + 4, BY(10)), "abutment", fill=TXT, font=fx)
    d.text((BX(-47 * k_) - 4 - d.textlength("abutment", font=fx), BY(10)), "abutment", fill=TXT, font=fx)

    def car_side(u, y, col):
        d.rectangle([BX(u - 7.3), BY(y + 3.2), BX(u + 7.3), BY(y + 0.9)], fill=col)
        d.rectangle([BX(u - 3.6), BY(y + 4.3), BX(u + 2.6), BY(y + 3.2)], fill=(30, 30, 34))
        for wx in (u - 4.7, u + 4.7):
            d.ellipse([BX(wx - 1.4), BY(y + 1.9), BX(wx + 1.4), BY(y - 0.9)], fill=(16, 16, 16))

    def car_rear(u, y, col):
        d.rectangle([BX(u - 3.5), BY(y + 3.4), BX(u + 3.5), BY(y + 0.9)], fill=col)
        d.rectangle([BX(u - 2.6), BY(y + 4.3), BX(u + 2.6), BY(y + 3.4)], fill=(30, 30, 34))
        for wx in (u - 2.9, u + 2.9):
            d.rectangle([BX(wx - 0.6), BY(y + 1.4), BX(wx + 0.6), BY(y)], fill=(16, 16, 16))
    car_side(-30, yb + 0.4, (220, 40, 40))
    car_rear(-8, 0.4, (220, 40, 40))
    d.line([(BX(-half), base + 22), (BX(-half + 10), base + 22)], fill=TXT, width=3)
    d.text((BX(-half + 11), base + 14), "10 studs", fill=TXT, font=fx)
    img.save(path)
    print("saved", path, img.size)


if __name__ == "__main__":
    os.makedirs(os.path.join(MX, "reports"), exist_ok=True)
    which = sys.argv[1] if len(sys.argv) > 1 else "both"
    if which in ("both", "plan"):
        plan_picture(os.path.join(MX, "reports", "Z1c_plan.png"))
    if which in ("both", "relief"):
        relief_picture(os.path.join(MX, "reports", "Z1c_relief.png"))
