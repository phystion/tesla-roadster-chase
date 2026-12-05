# Contract T1 (plan only): the plan picture reports/T1_plan.png, drawn from the design's own data (tools/t1_data/design.json,
# written by t1_design.py) and the world (tools/t1_data/world.json; contract X's land grid). Read only but for the PNG.
#   python -I tools/t1_plan.py
# Every panel is drawn on its own image and pasted (nothing spills over its border).
import json, os, math, csv
import numpy as np
from PIL import Image, ImageDraw, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
MX = os.path.dirname(HERE)
D = json.load(open(os.path.join(HERE, "t1_data", "design.json")))
W = json.load(open(os.path.join(HERE, "t1_data", "world.json")))
K = D["consts"]
X0g, Z0g, STEPg, NXg, NZg = -19200, -10304, 32, 1357, 658
land = np.fromfile(os.path.join(HERE, "x_dump", "land32.f32"), dtype="<f4").reshape(NZg, NXg)
OUT = os.path.join(MX, "reports", "T1_plan.png")


def font(n, bold=False):
    for f in (("arialbd.ttf" if bold else "arial.ttf"), "segoeui.ttf", "DejaVuSans.ttf"):
        try:
            return ImageFont.truetype(f, n)
        except Exception:
            pass
    return ImageFont.load_default()


F = {k: font(v) for k, v in (("xs", 12), ("s", 14), ("m", 16), ("l", 20))}
FB = {k: font(v, True) for k, v in (("xs", 12), ("s", 14), ("m", 17), ("l", 22), ("xl", 30), ("h", 38), ("n", 26))}
INK = (28, 30, 36)
SOFT = (95, 95, 100)
SEA = (198, 223, 240)
LAND = (229, 231, 218)
SNOW = (240, 242, 247)
COL = {"LOOP": (214, 40, 150), "HARBOUR": (0, 138, 190), "ICE": (55, 85, 215)}
WATER = (120, 175, 215)
EARTHF = (236, 226, 205)
EARTHL = (176, 150, 116)
PIECE = {P["id"]: P for P in D["pieces"]}
BUD = D["budget"]
RES = D["results"]
NUM = {"LOOP": "1", "HARBOUR": "2", "ICE": "3"}


class Pane:
    """a sub-image with its own draw; the rect / ellipse calls take corners in any order"""

    def __init__(self, w, h, bg=(255, 255, 255)):
        self.w, self.h = int(w), int(h)
        self.img = Image.new("RGB", (self.w, self.h), bg)
        self.dr = ImageDraw.Draw(self.img)

    def rect(self, a, b, **kw):
        self.dr.rectangle([min(a[0], b[0]), min(a[1], b[1]), max(a[0], b[0]), max(a[1], b[1])], **kw)

    def oval(self, a, b, **kw):
        self.dr.ellipse([min(a[0], b[0]), min(a[1], b[1]), max(a[0], b[0]), max(a[1], b[1])], **kw)

    def line(self, pts, **kw):
        if len(pts) >= 2:
            self.dr.line(pts, **kw)

    def poly(self, pts, **kw):
        if len(pts) >= 3:
            self.dr.polygon(pts, **kw)

    def text(self, xy, s, f, fill=INK, anchor=None):
        self.dr.text(xy, s, font=f, fill=fill, anchor=anchor)

    def label(self, xy, s, fill, f, anchor="lm", bg=(255, 255, 255)):
        bb = self.dr.textbbox(xy, s, font=f, anchor=anchor)
        if bg:
            self.dr.rectangle([bb[0] - 3, bb[1] - 2, bb[2] + 3, bb[3] + 2], fill=bg)
        self.dr.text(xy, s, font=f, fill=fill, anchor=anchor)

    def dashed(self, pts, fill, width, dash=14, gap=9):
        acc, on = 0.0, True
        for i in range(len(pts) - 1):
            a, b = pts[i], pts[i + 1]
            L = math.hypot(b[0] - a[0], b[1] - a[1])
            if L < 1e-6:
                continue
            t = 0.0
            while t < L:
                seg = (dash if on else gap) - acc
                t2 = min(L, t + seg)
                if on:
                    self.dr.line([(a[0] + (b[0] - a[0]) * t / L, a[1] + (b[1] - a[1]) * t / L),
                                  (a[0] + (b[0] - a[0]) * t2 / L, a[1] + (b[1] - a[1]) * t2 / L)], fill=fill, width=width)
                acc += t2 - t
                if acc >= (dash if on else gap) - 1e-9:
                    acc, on = 0.0, not on
                t = t2

    def frame(self, title=None, sub=None):
        self.dr.rectangle([0, 0, self.w - 1, self.h - 1], outline=(185, 185, 185), width=2)
        if title:
            self.label((14, 18), title, INK, FB["m"])
        if sub:
            self.label((14, 40), sub, SOFT, F["xs"])


big = Image.new("RGB", (2600, 3700), (250, 250, 248))
bd = ImageDraw.Draw(big)


def paste(p, x, y):
    big.paste(p.img, (int(x), int(y)))


def btext(xy, s, f, fill=INK):
    bd.text(xy, s, font=f, fill=fill)


def landfill(p, bx0, bz0, S, snow_x=None, area=None):
    x0, y0, x1, y1 = area or (0, 0, p.w, p.h)
    px = p.img.load()
    for j in range(y0, y1):
        z = bz0 + (j - y0 + 0.5) * S
        iz = int((z - Z0g) / STEPg)
        for i in range(x0, x1):
            x = bx0 + (i - x0 + 0.5) * S
            ix = int((x - X0g) / STEPg)
            if 0 <= iz < NZg and 0 <= ix < NXg and land[iz, ix] < 0:
                px[i, j] = SNOW if (snow_x and x > snow_x) else LAND
            else:
                px[i, j] = SEA


def all_chains():
    for r, R in W["regions"].items():
        for ch in R["chains"]:
            yield r, ch


obstacles = []
with open(os.path.join(MX, "reports", "X_obstacles_from_studio.csv"), newline="") as fh:
    for row in csv.DictReader(fh):
        obstacles.append(row)
spots = {}
for nm, s in (W["places"]["missions"].get("Spots") or {}).items():
    cf = s.get("cf") if isinstance(s, dict) else None
    if isinstance(cf, dict) and "cf" in cf:
        spots[nm] = (cf["cf"][0], cf["cf"][2])
NICE = {"spot_jackpot_east": "DICE", "spot_jackpot_strip": "ACE", "spot_neon_docks": "NIKO", "spot_summit_east": "ELKE", "spot_summit_west": "BRAM"}

# ======================================================================================================================
# TITLE
btext((40, 20), "T1: TUNNELS AND AN UNDERGROUND SYSTEM  -  a plan to choose from (nothing is built)", FB["h"])
btext((40, 68), "Three pieces, each entered from a road that stands today, each changing level inside. Underground dashed, open cuttings and "
                "ramps solid, ways in as dots, today's roads grey. Every number comes from the plan's own data.", F["m"], SOFT)

# ======================================================================================================================
# MAP
mx0, mz0, mx1, mz1 = -16300, -9450, 20700, 7950
MW = 1680
S1 = (mx1 - mx0) / MW
MH = int((mz1 - mz0) / S1)
pm = Pane(MW, MH)
landfill(pm, mx0, mz0, S1, snow_x=14500)


def P1(x, z):
    return ((x - mx0) / S1, (z - mz0) / S1)


for r, ch in all_chains():
    pm.line([P1(p[0], p[2]) for p in ch["pts"]], fill=(172, 172, 172) if r != "sky" else (205, 185, 220), width=max(1, int(ch["width"] / S1) + 1))
nodes = W["roads"]["nodes"]
for e in W["roads"]["edges"]:
    a, b = nodes.get(e[0]), nodes.get(e[1])
    if a and b and -2400 < a[0] < 5200 and -1700 < a[2] < 3000:
        pm.line([P1(a[0], a[2]), P1(b[0], b[2])], fill=(176, 176, 176), width=1)
for nm, x, z in (("NEON HARBOR", -13100, -4100), ("JACKPOT CITY", 520, -7900), ("DOWNTOWN", 1350, 700), ("HALO CITY", 10950, -6500),
                 ("SUMMIT CITY", 17300, -2150), ("CORAL KEY", 7500, 7450), ("CLOUD NINE", 2000, 3750)):
    pm.label(P1(x, z), nm, (110, 110, 110), FB["s"], anchor="mm", bg=None)
for P in D["pieces"]:
    c = COL[P["id"]]
    for r in P["runs"] + P["helices"]:
        pm.line([P1(p[0], p[2]) for p in r["pts"]], fill=c, width=7)
    for pt in P["portals"]:
        q = P1(*pt["at"])
        pm.oval((q[0] - 7, q[1] - 7), (q[0] + 7, q[1] + 7), fill=c, outline=(255, 255, 255), width=2)
badge = {"LOOP": (2300, -5250), "HARBOUR": (-9200, 1250), "ICE": (17450, 2500)}
for pid, (x, z) in badge.items():
    q = P1(x, z)
    c = COL[pid]
    pm.oval((q[0] - 22, q[1] - 22), (q[0] + 22, q[1] + 22), fill=c, outline=(255, 255, 255), width=3)
    pm.text(q, NUM[pid], FB["n"], (255, 255, 255), anchor="mm")
pm.rect((20, MH - 46), (20 + 2000 / S1, MH - 40), fill=INK)
pm.text((20, MH - 36), "2,000 studs", F["s"])
pm.frame()
paste(pm, 40, 110)
MAP_BOTTOM = 110 + MH

# KEY
kp = Pane(2560 - 1740, MH)
kp.frame()
y = 14
kp.text((16, y), "THE THREE PIECES", FB["l"])
y += 36
desc = {
    "LOOP": ("THE LOOP, under Jackpot City", "the system: a round hall under the bank where three", "ways meet; a cutting, a spiral, a storm drain"),
    "HARBOUR": ("THE HARBOUR TUBE", "Neon Harbor's docks <-> the west town: a glass", "tube in a trench in the sea bed beside the bridge"),
    "ICE": ("THE ICE LINE, under Summit's ridge", "west half <-> east half, a climb inside the", "mountain to an ice cavern; a corkscrew (optional)"),
}
for P in D["pieces"]:
    pid = P["id"]
    c = COL[pid]
    R = RES[pid]
    Bd = BUD[pid]
    sec = R["sections"]
    under = sec.get("tube", 0) + sec.get("glass", 0) + sec.get("shaft", 0)
    kp.oval((16, y), (46, y + 30), fill=c)
    kp.text((31, y + 15), NUM[pid], FB["m"], (255, 255, 255), anchor="mm")
    kp.text((58, y + 2), desc[pid][0], FB["m"], c)
    kp.text((58, y + 26), desc[pid][1], F["s"])
    kp.text((58, y + 44), desc[pid][2], F["s"])
    kp.text((58, y + 64), "%s studs (%s of it underground); decks %+.0f .. %+.0f" % (format(round(R["len"]), ","), format(round(under), ","),
                                                                                     R["deepest"], R["highest"]), F["s"], SOFT)
    kp.text((58, y + 82), "about %s parts, %d real lights; most within 1,024 studs: %s" % (format(Bd["parts"], ","), Bd["lights"],
                                                                                         format(Bd["dense"]["after"], ",")), F["s"], SOFT)
    y += 112
kp.text((16, y), "HOW TO READ THE CLOSE-UPS", FB["m"])
y += 28
for sample, words in (("dash", "underground: a covered tube"), ("solid", "open: a cutting, a ramp, a gate road"), ("dot", "a way in, on a road that stands"),
                      ("glass", "glass sides, in the sea"), ("ring", "60 studs round a quest person")):
    if sample == "dash":
        kp.dashed([(18, y + 9), (80, y + 9)], COL["LOOP"], 7)
    elif sample == "solid":
        kp.line([(18, y + 9), (80, y + 9)], fill=COL["LOOP"], width=7)
        kp.line([(18, y + 9), (80, y + 9)], fill=(255, 255, 255), width=2)
    elif sample == "dot":
        kp.oval((41, y + 1), (57, y + 17), fill=COL["LOOP"], outline=(255, 255, 255), width=2)
    elif sample == "glass":
        kp.dashed([(18, y + 9), (80, y + 9)], COL["HARBOUR"], 7, 4, 4)
    else:
        kp.oval((40, y), (58, y + 18), outline=(230, 130, 0), width=2)
    kp.text((96, y), words, F["s"])
    y += 26
y += 8
kp.text((16, y), "THE SAME FOR ALL THREE", FB["m"])
y += 26
for line in ("40 wide x 18 clear inside (the halls 26): the chase camera rides",
             "  6.6 over the road, 14.3 at most, so the roof never pushes it in",
             "lit by self-lit faces (no Neon: your rule), 8 real lights in all",
             "no AI cars inside; police can follow you in by road, never by",
             "  teleport; the helicopter cannot see you or rappel down",
             "on the maps: a dashed line and its name, no new icon"):
    kp.text((22, y), line, F["s"])
    y += 20
paste(kp, 1740, 110)


# ======================================================================================================================
# close-up helpers
def closeup(w, h, cb, snow_x=None, regions=None):
    p = Pane(w, h)
    bx0, bz0, bx1, bz1 = cb
    top = 58
    S = max((bx1 - bx0) / (w - 20), (bz1 - bz0) / (h - top - 12))
    ox = 10 + ((w - 20) - (bx1 - bx0) / S) / 2
    oz = top + ((h - top - 12) - (bz1 - bz0) / S) / 2

    def M(x, z):
        return (ox + (x - bx0) / S, oz + (z - bz0) / S)
    area = (int(ox), int(oz), int(ox + (bx1 - bx0) / S), int(oz + (bz1 - bz0) / S))
    landfill(p, bx0, bz0, S, snow_x, area)
    for r, ch in all_chains():
        if regions and r not in regions:
            continue
        pts = ch["pts"]
        xs = [q[0] for q in pts]; zs = [q[2] for q in pts]
        if max(xs) < bx0 - 200 or min(xs) > bx1 + 200 or max(zs) < bz0 - 200 or min(zs) > bz1 + 200:
            continue
        col = (200, 200, 200) if not ch.get("raised") else (228, 172, 172)
        p.line([M(q[0], q[2]) for q in pts], fill=col, width=max(1, int(ch["width"] / S)))
    return p, M, S, area


def piece_lines(p, P, M, S, wscale=1.0):
    c = COL[P["id"]]
    for r in P["runs"] + P["helices"]:
        pts, sec = r["pts"], r["section"]
        w = max(4, int(K["WIDTH"] / S * wscale))
        i = 0
        while i < len(pts) - 1:
            j = i
            while j < len(pts) - 1 and sec[j + 1] == sec[i]:
                j += 1
            seg = [M(q[0], q[2]) for q in pts[i:j + 1]]
            k = sec[i]
            if len(seg) >= 2:
                if k == "tube":
                    p.dashed(seg, c, w, 12, 8)
                elif k == "glass":
                    p.dashed(seg, c, w, 5, 5)
                else:
                    p.line(seg, fill=c, width=w)
                    p.line(seg, fill=(255, 255, 255), width=max(1, w // 4))
            i = j if j > i else i + 1


def fixed_things(p, M, S, cb):
    for row in obstacles:
        x, z = float(row["centre_x"]), float(row["centre_z"])
        if not (cb[0] - 300 < x < cb[2] + 300 and cb[1] - 300 < z < cb[3] + 300):
            continue
        sx, sz = float(row["box_size_x"]), float(row["box_size_z"])
        a = math.radians(float(row["yaw_deg"]))
        ca, sa = math.cos(a), math.sin(a)
        cs = []
        for ux, uz in ((1, 1), (1, -1), (-1, -1), (-1, 1)):
            lx, lz = ux * sx / 2, uz * sz / 2
            cs.append(M(x + lx * ca + lz * sa, z - lx * sa + lz * ca))
        col = {"Bank": (200, 40, 40), "Store": (190, 40, 140)}.get(row["kind"], (130, 90, 170))
        p.poly(cs, outline=col, width=2)
        q = M(x, z)
        p.label((q[0], q[1]), {"Bank": "BANK", "Store": "store"}.get(row["kind"], row["name"]), col, FB["xs"], anchor="mm", bg=None)
    for nm, (x, z) in spots.items():
        if cb[0] < x < cb[2] and cb[1] < z < cb[3]:
            q = M(x, z)
            r60 = 60 / S
            p.oval((q[0] - r60, q[1] - r60), (q[0] + r60, q[1] + r60), outline=(230, 130, 0), width=2)
            p.oval((q[0] - 5, q[1] - 5), (q[0] + 5, q[1] + 5), fill=(230, 130, 0))
            p.label((q[0] + 8, q[1] - 10), NICE.get(nm, nm), (180, 90, 0), FB["xs"], anchor="lm", bg=None)


def portal_dots(p, P, M):
    c = COL[P["id"]]
    for pt in P["portals"]:
        q = M(*pt["at"])
        p.oval((q[0] - 9, q[1] - 9), (q[0] + 9, q[1] + 9), fill=c, outline=(255, 255, 255), width=3)


def long_section(w, h, runs, ymin, ymax, title, c, notes=(), water=False, halls=(), crossings=(), sub=None):
    p = Pane(w, h)
    x0p, x1p = 66, w - 18
    y0p, y1p = 62, h - 40
    total = sum(r["len"] for r in runs)
    sx = (x1p - x0p) / total
    sy = (y1p - y0p) / (ymax - ymin)

    def Q(s, yy):
        return (x0p + s * sx, y1p - (yy - ymin) * sy)
    step = 10 if ymax - ymin <= 70 else 30
    for yv in range(int(math.ceil(ymin / step) * step), int(ymax) + 1, step):
        a, b = Q(0, yv), Q(total, yv)
        p.line([a, b], fill=(236, 236, 236) if yv else (196, 196, 196), width=1)
        p.text((12, a[1] - 8), ("%+d" % yv) if yv else "0", F["xs"], (120, 120, 120))
    base = 0.0
    for r in runs:
        s, g, sec, pts = r["s"], r["ground"], r["section"], r["pts"]
        ground = [Q(base + s[i], max(g[i], ymin)) for i in range(len(s))]
        if water:
            for i in range(len(s) - 1):
                if r["shore"][i] > 0:
                    p.poly([Q(base + s[i], -3), Q(base + s[i + 1], -3), ground[i + 1], ground[i]], fill=(206, 229, 246))
        p.poly(ground + [Q(base + s[-1], ymin), Q(base + s[0], ymin)], fill=EARTHF)
        # the trench the glass part lies in: water from its bed to the old sea bed
        if water:
            for i in range(len(s) - 1):
                if sec[i] == "glass":
                    bed = pts[i][1] - 4
                    p.poly([Q(base + s[i], g[i]), Q(base + s[i + 1], g[i + 1]), Q(base + s[i + 1], pts[i + 1][1] - 4), Q(base + s[i], bed)],
                           fill=(206, 229, 246))
        p.line(ground, fill=EARTHL, width=3)
        deck = [Q(base + s[i], pts[i][1] + 0.4) for i in range(len(s))]
        roof = [Q(base + s[i], pts[i][1] + 0.4 + K["CLEAR"]) for i in range(len(s))]
        i = 0
        while i < len(s) - 1:
            j = i
            while j < len(s) - 1 and sec[j + 1] == sec[i]:
                j += 1
            k = sec[i]
            if k in ("tube", "glass", "shaft"):
                p.poly(roof[i:j + 1] + list(reversed(deck[i:j + 1])), fill=(255, 255, 255) if k != "glass" else (226, 246, 255), outline=c)
            p.line(deck[i:j + 1], fill=c, width=4)
            i = j if j > i else i + 1
        base += r["len"]
    for (s0, s1, y0, y1, nm) in halls:
        a, b = Q(s0, y0), Q(s1, y1)
        p.rect(a, b, fill=(250, 226, 242) if c == COL["LOOP"] else (222, 236, 252), outline=c, width=3)
        p.label(((a[0] + b[0]) / 2, b[1] - 12), nm, c, FB["xs"], anchor="mm", bg=None)
    for (s, yy, nm) in crossings:
        q = Q(s, yy)
        p.line([q, (q[0], q[1] - 12)], fill=(110, 110, 110), width=2)
        p.label((q[0], q[1] - 22), nm, (90, 90, 90), F["xs"], anchor="mm", bg=None)
    for (s, yy, nm, anchor) in notes:
        p.label(Q(s, yy), nm, INK, F["xs"], anchor=anchor)
    sb = 500 if total > 1500 else 200
    p.rect((x0p, h - 26), (x0p + sb * sx, h - 21), fill=INK)
    p.text((x0p + sb * sx + 8, h - 31), "%d studs along the road; heights drawn x%.1f" % (sb, sy / sx), F["xs"])
    p.frame(title, sub)
    return p


def cross_section(w, h, title, c, kind, cam=True):
    """one tube across, to scale: the labels on the left, the section on the right"""
    p = Pane(w, h)
    hw = K["WIDTH"] / 2
    clear = K["CLEAR"]
    wall = K["WALL"] if kind != "glass" else K["GLASS"]
    above = (K["SLAB"] + K["EARTH"] + 2.5) if kind == "tube" else (K["GLASS"] + 21)
    span = 2 * hw + 2 * wall + 16
    sc = min((w - 250) / span, (h - 104) / (clear + above + 6))
    cx = w - 20 - span * sc / 2
    floor_y = h - 50
    LX = 14

    def Q(x, y):
        return (cx + x * sc, floor_y - y * sc)

    def lab(yv, s, col, xs=None):
        q = Q(-hw - wall - 2, yv)
        p.line([(LX + 170, q[1]), (q[0], q[1])], fill=(210, 210, 210), width=1)
        p.text((LX, q[1] - 8), s, F["xs"], col)
    if kind == "glass":
        p.rect(Q(-hw - 8, -6), Q(hw + 8, clear + above), fill=(206, 229, 246))
        p.line([Q(-hw - 8, clear + above - 0.4), Q(hw + 8, clear + above - 0.4)], fill=WATER, width=3)
        p.poly([Q(-hw - 8, -6), Q(-hw - 3, -6), Q(-hw - 8, 5)], fill=EARTHF)
        p.poly([Q(hw + 8, -6), Q(hw + 3, -6), Q(hw + 8, 5)], fill=EARTHF)
        lab(clear + above - 0.4, "the sea's surface -3", WATER)
        lab(clear + 10, "20 of water over the roof", WATER)
        lab(clear + 2, "glass shell 4 (ribbed)", SOFT)
    else:
        top = clear + K["SLAB"] + K["EARTH"]
        p.rect(Q(-hw - 8, -6), Q(hw + 8, top), fill=EARTHF)
        p.rect(Q(-hw - 8, top), Q(hw + 8, top + 2), fill=(118, 118, 124))
        lab(top + 1, "a street over it (its bed)", SOFT)
        lab(top - 2, "4+ of ground: one terrain cell", EARTHL)
        lab(clear + 1.5, "roof slab 3", SOFT)
    shell = (150, 150, 152) if kind != "glass" else (150, 206, 232)
    p.rect(Q(-hw - wall, -2), Q(-hw, clear + 3), fill=shell)
    p.rect(Q(hw, -2), Q(hw + wall, clear + 3), fill=shell)
    p.rect(Q(-hw - wall, clear), Q(hw + wall, clear + (3 if kind != "glass" else 4)), fill=(130, 130, 132) if kind != "glass" else shell)
    p.rect(Q(-hw - wall, -2), Q(hw + wall, 0), fill=(95, 95, 100))
    p.rect(Q(-hw, 0), Q(hw, clear), fill=(252, 252, 252))
    p.rect(Q(-hw, 0), Q(-hw + 4, 0.6), fill=(170, 170, 170))
    p.rect(Q(hw - 4, 0), Q(hw, 0.6), fill=(170, 170, 170))
    for sx_ in (-1, 1):
        p.rect(Q(sx_ * (hw - 0.3), clear - 1.2), Q(sx_ * (hw - 1.4), clear - 4), fill=c)
    lane = 8
    p.rect(Q(lane - 3.5, 0.6), Q(lane + 3.5, 4.6), fill=(40, 40, 46))
    for hh, s in ((14.3, "camera at most 14.3 (tablet, top speed, looking down)"), (6.6, "chase camera 6.6 over the road (level)")):
        q = Q(lane, hh)
        p.oval((q[0] - 4, q[1] - 4), (q[0] + 4, q[1] + 4), fill=(235, 140, 0))
        if cam:
            lab(hh, s, (170, 95, 0))
    lab(2.6, "the car 7 x 4", INK)
    a, b = Q(hw + wall + 1.5, 0.4), Q(hw + wall + 1.5, clear)
    p.line([a, b], fill=INK, width=1)
    p.text((a[0] - 3, (a[1] + b[1]) / 2 - 7), "%.0f" % clear, FB["xs"], INK, anchor="ra")
    a, b = Q(-hw, -4.4), Q(hw, -4.4)
    p.line([a, b], fill=INK, width=1)
    p.text(((a[0] + b[0]) / 2, a[1] + 3), "40 inside: road 32 (2 lanes of 16) + walkways 4", F["xs"], INK, anchor="mt")
    p.rect((14, h - 20), (14 + 10 * sc, h - 16), fill=INK)
    p.text((14 + 10 * sc + 6, h - 25), "10 studs, true scale", F["xs"])
    p.frame(title)
    return p


def cavern_section(w, h, title, c):
    """THE ICE CAVERN across, to scale, with a car"""
    p = Pane(w, h)
    sc = min((w - 270) / 130, (h - 90) / 62)
    cx = w - 20 - 65 * sc
    fy = h - 40

    def Q(x, y):
        return (cx + x * sc, fy - (y - 15) * sc)
    p.rect(Q(-65, 11), Q(65, 15 + 52), fill=(160, 150, 140))
    p.poly([Q(-50, 15), Q(-46, 31), Q(-34, 47), Q(-14, 55), Q(14, 55), Q(34, 47), Q(46, 31), Q(50, 15)], fill=(224, 240, 253), outline=(140, 190, 245))
    p.rect(Q(-50, 11), Q(50, 15), fill=(120, 120, 126))
    p.rect(Q(-16, 15), Q(16, 15.4), fill=(90, 90, 96))
    p.rect(Q(4.5, 15.6), Q(11.5, 19.6), fill=(40, 40, 46))
    for x_ in (-40, -33, 33, 40):
        p.poly([Q(x_ - 2, 15), Q(x_ + 2, 15), Q(x_, 27)], fill=(190, 225, 250), outline=(140, 190, 245))
    for x_, y_ in ((-44, 36), (40, 40), (-20, 52), (22, 51)):
        p.line([Q(x_, y_), Q(x_ + 6, y_ - 4)], fill=c, width=3)
    LX = 14
    for yy, s in ((15 + 50, "rock over it to the crest road: 35+"), (55, "roof +55 (40 high)"), (38, "blue self-lit veins in the ice"),
                  (24, "ice columns: crashable"), (16.5, "the road +15, 32 wide")):
        q = Q(-52, yy)
        p.line([(LX + 200, q[1]), (q[0], q[1])], fill=(210, 210, 210), width=1)
        p.text((LX, q[1] - 8), s, F["xs"], INK)
    p.rect((14, h - 20), (14 + 10 * sc, h - 16), fill=INK)
    p.text((14 + 10 * sc + 6, h - 25), "10 studs, true scale", F["xs"])
    p.frame(title)
    return p


def notes_pane(w, h, title, lines):
    p = Pane(w, h)
    y = 46
    for ln in lines:
        p.text((16, y), ln, F["s"])
        y += 21
    p.frame(title)
    return p


# ======================================================================================================================
# 1  THE LOOP
L = PIECE["LOOP"]
c = COL["LOOP"]
y0 = MAP_BOTTOM + 26
btext((40, y0), "1  THE LOOP  -  Jackpot City's underground system", FB["xl"], c)
btext((40, y0 + 40), "Like the Las Vegas Loop under the real Strip: lit tunnels under the Strip, a round hall under the bank (THE VAULT) where "
                     "three ways meet, and three ways in: a cutting, a spiral, a storm drain.", F["m"], SOFT)
yA = y0 + 74
cb = (-440, -5990, 1440, -4250)
p, M, S, area = closeup(1040, 915, cb, regions=("main",))
for r, ch in all_chains():
    if ch["name"] == "JSkyway":
        p.line([M(q[0], q[2]) for q in ch["pts"]], fill=(226, 150, 150), width=max(2, int(32 / S)))
fixed_things(p, M, S, cb)
piece_lines(p, L, M, S)
hl = L["halls"][0]
q = M(*hl["c"])
rr = hl["r"] / S
p.oval((q[0] - rr, q[1] - rr), (q[0] + rr, q[1] + rr), fill=(252, 222, 242), outline=c, width=4)
rd = hl["drum"] / S
p.oval((q[0] - rd, q[1] - rd), (q[0] + rd, q[1] + rd), fill=(248, 200, 80), outline=(170, 120, 20), width=2)
h_ = L["helices"][0]
qh = M(*h_["centre"])
rh = (h_["r"] + 18) / S
p.oval((qh[0] - rh, qh[1] - rh), (qh[0] + rh, qh[1] + rh), outline=c, width=4)
portal_dots(p, L, M)
p.label((q[0], q[1] - rr - 46), "THE VAULT", c, FB["m"], anchor="mm")
p.label((q[0], q[1] - rr - 26), "a round hall under the bank, floor -36", INK, F["xs"], anchor="mm")
p.label((q[0], q[1] - rr - 10), "a roundabout round a gold vault drum", INK, F["xs"], anchor="mm")
p.label((qh[0] - 20, qh[1] - rh - 44), "THE SPIRAL", c, FB["m"], anchor="mm")
p.label((qh[0] - 20, qh[1] - rh - 25), "1.25 turns down an open shaft, 0 to -36", INK, F["xs"], anchor="mm")
pw = M(-300, -5720)
p.label((pw[0] + 14, pw[1] - 40), "WEST GATE", c, FB["m"], anchor="lm")
p.label((pw[0] + 14, pw[1] - 21), "a T on AvWest, a cutting in the Skyway Park", INK, F["xs"], anchor="lm")
pe = M(1300, -5604)
p.label((pe[0] - 6, pe[1] + 40), "a T on AvEast: the way in", INK, F["xs"], anchor="rm")
p.label((pe[0] - 6, pe[1] + 56), "is the Skyway Car Park's spiral", INK, F["xs"], anchor="rm")
pwl = M(-180.3, -4448.6)
p.label((pwl[0] + 8, pwl[1] + 30), "THE WELL", c, FB["m"], anchor="lm")
p.label((pwl[0] + 8, pwl[1] + 49), "Token Lane's court (-12): an open storm", INK, F["xs"], anchor="lm")
p.label((pwl[0] + 8, pwl[1] + 64), "channel into a culvert under the rim", INK, F["xs"], anchor="lm")
for nm, x, z in (("the Strip", 470, -5420), ("THE PIT", 150, -4960), ("Jackpot Circus", 400, -4840), ("AvWest", -340, -5300), ("AvEast", 1350, -5300),
                 ("Skyway Park", 80, -5800), ("Skyway Car Park", 760, -5600), ("the Skyway +21", -230, -5940), ("Starburst", 1000, -4350)):
    p.label(M(x, z), nm, (125, 125, 125), F["xs"], anchor="mm", bg=None)
p.rect((area[0] + 12, area[3] - 26), (area[0] + 12 + 200 / S, area[3] - 21), fill=INK)
p.text((area[0] + 12, area[3] - 18), "200 studs", F["xs"])
p.frame("PLAN", "Jackpot City's south middle; today's streets faint, the Skyway pink, the bank red, quest people orange")
paste(p, 40, yA)

runsWE = [L["runs"][0], L["runs"][1]]
lw = runsWE[0]["len"]
le = runsWE[1]["len"]
p = long_section(1460, 300, runsWE, -44, 8, "LONG SECTION, west -> east: the West Gate's cutting, the tube, THE VAULT, the east arm to THE SPIRAL's foot", c,
                 halls=((lw - 90, lw + 90, -35.6, -9.6, "THE VAULT"),),
                 crossings=((lw + 2, 0.4, "the Strip"), (40, 0.4, "AvWest")),
                 notes=((150, -9, "open cutting at 8 %", "lm"), (380, -34, "a tube: 18 clear, 4+ of ground over the roof", "lm"),
                        (lw + le - 10, -40, "THE SPIRAL's foot, -36", "rm"), (lw + 300, -23, "a hump to -30 between", "mm")))
paste(p, 1100, yA)
runS = [L["runs"][3]]
ls = runS[0]["len"]
p = long_section(1460, 300, runS, -44, 8, "LONG SECTION, THE VAULT -> south: under the Strip, under THE PIT and the rim, the culvert mouth, THE WELL", c,
                 crossings=((150, 0.4, "the wide street"), (840, -7.4, "THE PIT -8"), (ls - 330, -3, "the rim")),
                 notes=((12, -40, "THE VAULT", "lm"), (ls - 170, -33, "culvert mouth", "mm"), (ls - 4, -7, "THE WELL's court -12", "rm"),
                        (ls - 70, -24, "open storm", "rm"), (ls - 70, -28, "channel 9 %", "rm")))
paste(p, 1100, yA + 315)

# the levels pulled apart
p = Pane(780, 300)
ex0, ez0, ex1, ez1 = -330, -6010, 1360, -4380


def EX(x, z, lvl):
    u = (x - ex0) / (ex1 - ex0)
    v = (z - ez0) / (ez1 - ez0)
    return (150 + u * 440 + v * 160, 52 + v * 52 + {2: 0, 1: 80, 0: 160}[lvl] - u * 10)


for lvl, nm, colr in ((2, "+21  the Skyway", (205, 100, 100)), (1, "0  the streets", (110, 110, 110)), (0, "-30  THE LOOP", c)):
    cs = [EX(ex0, ez0, lvl), EX(ex1, ez0, lvl), EX(ex1, ez1, lvl), EX(ex0, ez1, lvl)]
    p.poly(cs, fill=(249, 249, 249), outline=(205, 205, 205))
    p.text((14, (cs[0][1] + cs[3][1]) / 2 - 8), nm, FB["s"], colr)
for r, ch in all_chains():
    if ch["name"] == "JSkyway":
        p.line([EX(q[0], q[2], 2) for q in ch["pts"] if ez0 - 20 < q[2] < ez1], fill=(210, 110, 110), width=3)
    elif ch["name"] in ("JAvWest", "JAvEast", "JStrip", "JStarN", "JSt2_0", "JSt2_1", "JStarCircus", "JStarOutWa", "JStarOutWb", "JStarLaneSW",
                        "JStarS", "JStarOutEa", "JStarOutEb", "JSt3_0", "JSt3_1"):
        pts = [q for q in ch["pts"] if ex0 - 30 < q[0] < ex1 + 30 and ez0 - 30 < q[2] < ez1 + 30]
        p.line([EX(q[0], q[2], 1) for q in pts], fill=(178, 178, 178), width=2)
for rr_ in L["runs"]:
    p.line([EX(q[0], q[2], 0) for q in rr_["pts"]], fill=c, width=4)
p.poly([EX(400 + 90 * math.cos(a), -5720 + 90 * math.sin(a), 0) for a in [i * math.pi / 18 for i in range(37)]], fill=(250, 205, 235), outline=c)
hx, hz = L["helices"][0]["centre"]
prev = None
for k in range(25):
    t = k / 24
    ang = t * 1.2 * 2 * math.pi
    a_ = EX(hx + 60 * math.cos(ang), hz + 60 * math.sin(ang), 1)
    b_ = EX(hx + 60 * math.cos(ang), hz + 60 * math.sin(ang), 0)
    qq = (a_[0] + (b_[0] - a_[0]) * t, a_[1] + (b_[1] - a_[1]) * t)
    if prev:
        p.line([prev, qq], fill=c, width=3)
    prev = qq
for pt in L["portals"]:
    a1 = EX(pt["at"][0], pt["at"][1], 1)
    a0 = EX(pt["mouth"][0], pt["mouth"][1], 0)
    p.line([a1, a0], fill=c, width=2)
    p.oval((a1[0] - 5, a1[1] - 5), (a1[0] + 5, a1[1] + 5), fill=c)
qv = EX(400, -5720, 0)
p.label((qv[0], qv[1] + 18), "THE VAULT", c, FB["xs"], anchor="mm", bg=None)
qb = EX(330, -5626, 1)
p.label((qb[0] - 6, qb[1]), "bank", (200, 40, 40), FB["xs"], anchor="rm", bg=None)
p.frame("THE LEVELS PULLED APART: the bank's block is three roads deep")
paste(p, 1100, yA + 615)
p = cross_section(665, 300, "ACROSS: a tube under a street (all three pieces; the light bands in colour)", c, "tube")
paste(p, 1895, yA + 615)
yB = yA + 935

# ======================================================================================================================
# 2  THE HARBOUR TUBE
Hp = PIECE["HARBOUR"]
c = COL["HARBOUR"]
btext((40, yB), "2  THE HARBOUR TUBE  -  under the strait, beside the Westway bridge", FB["xl"], c)
btext((40, yB + 40), "From Neon Harbor's dock road down a cutting, under the beach, then a glass tube lying in a trench in the sea bed with the "
                     "sea all round it, a wide gallery at the deepest point (THE DEEP), up into the west town's street 2.", F["m"], SOFT)
yH = yB + 74
cb = (-11000, -1450, -7250, 950)
p, M, S, area = closeup(1040, 600, cb)
run = Hp["runs"][0]
gp = [M(q[0], q[2]) for q, s_ in zip(run["pts"], run["section"]) if s_ == "glass"]
p.line(gp, fill=(168, 198, 224), width=max(6, int(150 / S)))
fixed_things(p, M, S, cb)
piece_lines(p, Hp, M, S, 1.6)
portal_dots(p, Hp, M)
deep = [q for q, sv in zip(run["pts"], run["s"]) if 1550 <= sv <= 1850]
p.line([M(q[0], q[2]) for q in deep], fill=c, width=max(8, int(80 / S)))
qd = M(deep[len(deep) // 2][0], deep[len(deep) // 2][2])
p.label((qd[0] + 18, qd[1] + 22), "THE DEEP: a 300-long glass gallery, deck -46", c, FB["s"], anchor="lm")
qa = M(-10700, -840)
p.label((qa[0] - 4, qa[1] - 52), "DOCK GATE", c, FB["m"], anchor="lm")
p.label((qa[0] - 4, qa[1] - 33), "a T on WDock3, a cutting over the dock apron", INK, F["xs"], anchor="lm")
qt = M(-7400, 600)
p.label((qt[0] - 4, qt[1] + 30), "TOWN GATE", c, FB["m"], anchor="rm")
p.label((qt[0] - 4, qt[1] + 49), "the west town's street 2 goes on into a cutting", INK, F["xs"], anchor="rm")
for nm, x, z in (("NEON HARBOR", -10870, -1250), ("the docks", -10180, -1080), ("Westway bridge, up to +42", -9200, -820), ("the strait", -8700, 650),
                 ("the west town", -7330, 900), ("Westway", -7600, -60)):
    p.label(M(x, z), nm, (115, 115, 115), F["xs"], anchor="mm", bg=None)
p.rect((area[0] + 12, area[3] - 26), (area[0] + 12 + 500 / S, area[3] - 21), fill=INK)
p.text((area[0] + 12, area[3] - 18), "500 studs", F["xs"])
p.frame("PLAN", "the bridge pink; the tube's glass part dotted on its trench (blue band)")
paste(p, 40, yH)
lr = run["len"]
p = long_section(1460, 330, [run], -54, 8, "LONG SECTION, Neon Harbor -> the west town: down 8 %, under the beach, the glass tube in its trench, up 8 %", c,
                 water=True, halls=((1550, 1850, -45.6, -25, "THE DEEP"),),
                 notes=((40, 4, "WDock3 T", "lm"), (lr * 0.42, -50, "deck -46: the game's floor is -60", "mm"), (lr - 30, 4, "street 2's end", "rm"),
                        (lr * 0.3, -5.5, "the sea's surface -3", "mm"), (lr * 0.3, -20, "the old sea bed -22", "mm"), (lr * 0.66, -28.5, "trench", "mm")))
paste(p, 1100, yH)
p = cross_section(700, 255, "ACROSS: the glass part in its trench", c, "glass", cam=False)
paste(p, 1100, yH + 345)
p = notes_pane(745, 255, "WHY THE SEA RULES LEAVE IT ALONE", (
    "inside is dry air: every 4-stud cell within 2 studs of the",
    "  inside cleared of water (CarPhysics.inWater reads the cell)",
    "the server's sea check casts down onto the deck: a road",
    "  (VehicleService.lua:991), never the water",
    "deepest deck -46; the game puts a car back below -60",
    "a car that falls in the sea above goes back to an open",
    "  road, never into the tube (VehicleService.lua:893)",
    "the glass is 4 thick: the water's own face sits inside it",
    "one glass bay is built and photographed for you first"))
paste(p, 1815, yH + 345)
yC = yH + 620

# ======================================================================================================================
# 3  THE ICE LINE
I = PIECE["ICE"]
c = COL["ICE"]
btext((40, yC), "3  THE ICE LINE  -  under Summit's ridge, a quick way across the city", FB["xl"], c)
btext((40, yC + 40), "From Foot Road through an arch in Highstep's bottom terrace wall, level under the Lower Terrace, a climb inside the "
                     "mountain to THE ICE CAVERN under the crest road, down to a cutting on the east flank.", F["m"], SOFT)
yI = yC + 74
cb = (16060, 640, 18520, 1480)
p, M, S, area = closeup(1040, 520, cb, snow_x=14000, regions=("east",))
for w_ in W["regions"]["east"]["Z4b"].get("walls", []):
    if isinstance(w_, list) and len(w_) >= 5:
        p.line([M(w_[1], w_[2]), M(w_[3], w_[4])], fill=(150, 128, 105), width=3)
fixed_things(p, M, S, cb)
run = I["runs"][0]
cav = [q for q, sv in zip(run["pts"], run["s"]) if 990 <= sv <= 1250]
p.line([M(q[0], q[2]) for q in cav], fill=(150, 196, 246), width=max(8, int(100 / S)))
piece_lines(p, I, M, S)
portal_dots(p, I, M)
qc = M(cav[len(cav) // 2][0], cav[len(cav) // 2][2])
p.label((qc[0], qc[1] + 66), "THE ICE CAVERN", c, FB["m"], anchor="mm")
p.label((qc[0], qc[1] + 86), "260 long, 40 high, floor +15", INK, F["xs"], anchor="mm")
hc = I["helices"][0]["centre"]
qk = M(*hc)
p.label((qk[0] - 30, qk[1] - 72), "THE CORKSCREW (optional)", c, FB["s"], anchor="mm")
p.label((qk[0] - 30, qk[1] - 55), "1.75 turns, +15 to +60, out to Woodpile Lane", INK, F["xs"], anchor="mm")
q0 = M(16148.2, 1060)
p.label((q0[0] + 6, q0[1] - 44), "BREWERY GATE", c, FB["m"], anchor="lm")
p.label((q0[0] + 6, q0[1] - 25), "Foot Road, then an arch in the terrace wall", INK, F["xs"], anchor="lm")
q1 = M(18400, 1150)
p.label((q1[0] - 4, q1[1] + 34), "FLANK GATE", c, FB["m"], anchor="rm")
p.label((q1[0] - 4, q1[1] + 53), "a T on EEAv1, a cutting into the flank", INK, F["xs"], anchor="rm")
for nm, x, z in (("Foot Road 0", 16160, 1410), ("Lower Terrace 30", 16540, 1410), ("Upper Terrace 60", 16900, 1410), ("crest road 90", 17300, 1410),
                 ("the east flank, 90 -> 0", 17850, 1410)):
    p.label(M(x, z), nm, (115, 115, 115), F["xs"], anchor="mm", bg=None)
p.rect((area[2] - 12 - 200 / S, area[1] + 12), (area[2] - 12, area[1] + 17), fill=INK)
p.text((area[2] - 12 - 200 / S, area[1] + 20), "200 studs", F["xs"])
p.frame("PLAN", "Highstep's terraces faint, its stone walls brown")
paste(p, 40, yI)
p = long_section(1460, 300, [run], -8, 96, "LONG SECTION, west -> east: level under the Lower Terrace, up to the cavern at +15, down to the flank", c,
                 halls=((990, 1250, 15.4, 55, "THE ICE CAVERN"),),
                 crossings=((420, 30.4, "Lower Terrace 30"), (760, 60.4, "Upper Terrace 60"), (1150, 90.4, "crest road 90")),
                 notes=((16, 5, "Foot Road", "lm"), (318, -5, "the arch in the wall", "mm"), (run["len"] - 18, 5, "EEAv1 T", "rm")))
paste(p, 1100, yI)
p = cavern_section(700, 250, "ACROSS: THE ICE CAVERN", c)
paste(p, 1100, yI + 315)
p = notes_pane(745, 250, "THE CAVERN AND THE CORKSCREW", (
    "THE ICE CAVERN: 260 long, 100 wide, 40 high, its floor +15,",
    "  35+ of rock over it; walls of ice (Glacier), blue self-lit",
    "  veins, a frozen waterfall, ice columns you can smash",
    "THE CORKSCREW (optional): from the cavern 1.75 turns up",
    "  inside the crest, 7.4 %, 25.7 between turns, to an arch",
    "  in the top terrace wall on Woodpile Lane: one chalet",
    "  there (H298) makes room for it",
    "the west gate road takes Highstep's barn H006 and chalet",
    "  H047 (kept in a record, as the districts keep theirs)"))
paste(p, 1815, yI + 315)
yF = yI + 585

# ======================================================================================================================
# FOOTER
fp = Pane(2520, 160)
fp.frame("WHAT IT TOUCHES IN THE GAME  (the report T1.md, section 2, has every file and line)")
yy = 46
for ln in (
    "Build order: 1  PILOT: the Loop's VAULT LINE (west gate, THE VAULT, the east arm, THE SPIRAL): one through route that proves the ground over the roof, a "
    "portal, the light, the camera, the police and the map;  2  THE WELL's storm drain;  3  THE ICE LINE (the corkscrew last);  4  THE HARBOUR TUBE, one glass bay first.",
    "Ground: the districts write terrain as a height field, so a tube is parts (deck, walls, roof) with the earth carved round it in 3D: every 4-stud cell "
    "within 2 studs of the inside cleared, 4+ of ground over the roof (terrain's surface reaches 2 into an empty cell).",
    "Police follow you in by the road data (the new roads carry traffic = false, police may use them) but cannot teleport in; two spawn helpers get a guard "
    "so no cop appears on the ground over you. AI traffic: none inside, the planner untouched; its seed is checked after each piece.",
    "Size: about %s parts and 8 real lights for all three. The Loop sits by Starburst, the city's densest spot: %s within 1,024 studs after it (Downtown has 13,146)." % (
        format(sum(b["parts"] for b in BUD.values()), ","), format(BUD["LOOP"]["dense"]["after"], ","))):
    fp.text((16, yy), ln, F["s"])
    yy += 24
paste(fp, 40, yF)
H = yF + 160 + 24
big = big.crop((0, 0, 2600, H))
big.save(OUT)
print("written", OUT, big.size)
