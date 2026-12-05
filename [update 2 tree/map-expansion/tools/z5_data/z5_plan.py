# Z5 (Halo City), phase 1: draws reports/Z5_plan.png from tools/z5_data/design.json (z5_design.py), net.json (z5_net.py)
# and buildings.json (z5_buildings.py). Pillow only. Run: python -I z5_plan.py
import json
import math
import os

from PIL import Image, ImageDraw, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
D = json.load(open(os.path.join(HERE, "design.json"), encoding="utf-8"))
NET = json.load(open(os.path.join(HERE, "net.json"), encoding="utf-8"))
BLD = json.load(open(os.path.join(HERE, "buildings.json"), encoding="utf-8"))
OUT = os.path.normpath(os.path.join(HERE, "..", "..", "reports", "Z5_plan.png"))

SS = 2
W, H = 3000, 2190
OX, OZ = D["O"]
KN = D["KN"]
KNP = D["nodes"]

# ---------------------------------------------------------------- colours
BG = (247, 245, 240)
LAND = (236, 233, 224)
INK = (30, 34, 40)
SOFT = (92, 98, 108)
GREY_ROAD = (176, 178, 182)
GREY_BLD = (205, 205, 204)
GONE = (222, 132, 132)
C_CYAN = (0, 166, 214)
C_MAG = (214, 40, 150)
C_AERO = (235, 160, 28)
C_RUNG = (46, 142, 78)
C_LANE = (126, 92, 190)
C_PACK = (86, 112, 160)
C_KIT = (232, 140, 72)
C_COURT = (242, 222, 190)
C_BANK = (206, 160, 20)
C_SHOP = (204, 52, 60)
C_GREEN = (206, 228, 192)
C_GARDEN = (196, 222, 184)
C_LENS = (228, 222, 202)
C_UP = (238, 208, 150)
C_DOWN = (156, 170, 194)
C_OUTLINE = (214, 60, 50)


def font(size, bold=False):
    for name in (("segoeuib.ttf" if bold else "segoeui.ttf"), ("arialbd.ttf" if bold else "arial.ttf")):
        p = os.path.join("C:\\Windows\\Fonts", name)
        if os.path.exists(p):
            return ImageFont.truetype(p, int(size * SS))
    return ImageFont.load_default()


def thin(pts, step):
    out = [tuple(pts[0])]
    acc = 0.0
    for a, b in zip(pts, pts[1:]):
        acc += math.dist(a, b)
        if acc >= step:
            out.append(tuple(b))
            acc = 0.0
    if out[-1] != tuple(pts[-1]):
        out.append(tuple(pts[-1]))
    return out


class Panel:
    def __init__(self, x0, y0, w, h, wx0, wz0, wx1, wz1):
        self.x0, self.y0, self.w, self.h = x0, y0, w, h
        self.wx0, self.wz0 = wx0, wz0
        self.s = min(w / (wx1 - wx0), h / (wz1 - wz0))
        self.img = Image.new("RGB", (w * SS, h * SS), LAND)
        self.d = ImageDraw.Draw(self.img)

    def p(self, x, z):
        return ((x - self.wx0) * self.s * SS, (z - self.wz0) * self.s * SS)

    def px(self, studs):
        return studs * self.s * SS

    def road(self, pts, width, fill, minpx=1.0, step=18.0):
        w = max(minpx * SS, self.px(width))
        q = [self.p(*a) for a in thin(pts, step)]
        self.d.line(q, fill=fill, width=int(round(w)), joint="curve")
        r = w / 2
        for a in (q[0], q[-1]):
            self.d.ellipse([a[0] - r, a[1] - r, a[0] + r, a[1] + r], fill=fill)

    def dashed(self, pts, width_px, fill, dash=10, gap=8):
        q = [self.p(*a) for a in pts]
        dash, gap = dash * SS, gap * SS
        on, left = True, dash
        for a, b in zip(q, q[1:]):
            L = math.dist(a, b)
            pos = 0.0
            while pos < L - 1e-9:
                step = min(left, L - pos)
                if on:
                    t0, t1 = pos / L, (pos + step) / L
                    self.d.line([(a[0] + (b[0] - a[0]) * t0, a[1] + (b[1] - a[1]) * t0), (a[0] + (b[0] - a[0]) * t1, a[1] + (b[1] - a[1]) * t1)], fill=fill, width=int(width_px * SS))
                pos += step
                left -= step
                if left <= 1e-6:
                    on = not on
                    left = dash if on else gap

    def poly(self, pts, fill, outline=None, width=1):
        q = [self.p(*a) for a in pts]
        self.d.polygon(q, fill=fill, outline=outline)
        if outline and width > 1:
            self.d.line(q + [q[0]], fill=outline, width=int(width * SS), joint="curve")

    def circle(self, x, z, r_px, fill=None, outline=None, width=1):
        c = self.p(x, z)
        r = r_px * SS
        self.d.ellipse([c[0] - r, c[1] - r, c[0] + r, c[1] + r], fill=fill, outline=outline, width=int(width * SS))

    def text(self, x, z, s, size=18, fill=INK, bold=False, anchor="mm", halo=True, dx=0, dy=0):
        c = self.p(x, z)
        self.d.text((c[0] + dx * SS, c[1] + dy * SS), s, font=font(size, bold), fill=fill, anchor=anchor, stroke_width=(3 * SS if halo else 0), stroke_fill=LAND if halo else None)

    def tag(self, x, z, s, size=15, fill=(255, 255, 255), ink=INK, dx=0, dy=0, bold=True, border=INK):
        c = self.p(x, z)
        f = font(size, bold)
        cx, cy = c[0] + dx * SS, c[1] + dy * SS
        l, t, r, b = self.d.textbbox((cx, cy), s, font=f, anchor="mm")
        pad = 4 * SS
        self.d.rounded_rectangle([l - pad, t - pad, r + pad, b + pad], radius=5 * SS, fill=fill, outline=border, width=SS)
        self.d.text((cx, cy), s, font=f, fill=ink, anchor="mm")

    def badge(self, x, z, s, fill=INK, ink=(255, 255, 255), r_px=13, dx=0, dy=0, size=15):
        c = self.p(x, z)
        cx, cy = c[0] + dx * SS, c[1] + dy * SS
        r = r_px * SS
        self.d.ellipse([cx - r, cy - r, cx + r, cy + r], fill=fill, outline=(255, 255, 255), width=2 * SS)
        self.d.text((cx, cy), s, font=font(size, True), fill=ink, anchor="mm")

    def rot_text(self, x, z, s, size, tangent, fill, bold=True):
        f = font(size, bold)
        l, t, r, b = f.getbbox(s)
        tile = Image.new("RGBA", (r - l + 8 * SS, b - t + 8 * SS), (0, 0, 0, 0))
        ImageDraw.Draw(tile).text((4 * SS - l, 4 * SS - t), s, font=f, fill=fill)
        ang = -math.degrees(math.atan2(tangent[1], tangent[0]))
        if ang > 90:
            ang -= 180
        if ang < -90:
            ang += 180
        tile = tile.rotate(ang, expand=True, resample=Image.BICUBIC)
        c = self.p(x, z)
        self.img.paste(tile, (int(c[0] - tile.width / 2), int(c[1] - tile.height / 2)), tile)

    def paste(self, base):
        base.paste(self.img, (self.x0 * SS, self.y0 * SS))
        ImageDraw.Draw(base).rectangle([self.x0 * SS, self.y0 * SS, (self.x0 + self.w) * SS, (self.y0 + self.h) * SS], outline=(120, 122, 126), width=SS)


def rect_pts(r):
    ux, uz = r["ux"], r["uz"]
    vx, vz = -uz, ux
    hw, hd = r["w"] / 2, r["d"] / 2
    return [(r["x"] + ux * a * hw + vx * b * hd, r["z"] + uz * a * hw + vz * b * hd) for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1))]


def old_rect(r):
    a = math.radians(r["rot"])
    return rect_pts({"x": r["x"], "z": r["z"], "ux": math.cos(a), "uz": math.sin(a), "w": r["w"], "d": r["d"]})


NODES = NET["nodes"]
GONE_CHAINS = {"Av9800N", "Av9800S", "St0E", "St1152E"}
CUT_CHAINS = {"OuterN", "OuterS"}       # their parts east of the forks (x 11674) go
FORK_X = KNP["NF"][0]
OUTLINE = [tuple(p) for p in D["OUTLINE"]]
GOES = {(r["x"], r["z"]) for r in D["goes_b"]}
CY, MG = D["CY"], D["MG"]
HS = D["hsamples"]


def chain_width(c):
    o = c["opt"]
    return 66 if o.get("kind") == "highway" else o.get("width", 36)


def h_at(key, a):
    hs = HS[key]
    i = min(len(hs) - 2, max(0, int(a / 4.0)))
    f = min(1.0, max(0.0, a / 4.0 - i))
    return hs[i][1] + (hs[i + 1][1] - hs[i][1]) * f


def runs_by_height(key, st, test):
    runs, cur = [], []
    for p, a in zip(st["pts"], st["arc"]):
        if test(h_at(key, a)):
            cur.append(tuple(p))
        else:
            if len(cur) > 1:
                runs.append(cur)
            cur = []
    if len(cur) > 1:
        runs.append(cur)
    return runs


def near_station(st, s0, half):
    return [tuple(p) for p, s in zip(st["pts"], st["s"]) if abs(s - s0) <= half]


def at_station(st, s0):
    i = min(range(len(st["s"])), key=lambda j: abs(st["s"][j] - s0))
    j = min(len(st["pts"]) - 1, i + 2)
    k = max(0, i - 2)
    t = (st["pts"][j][0] - st["pts"][k][0], st["pts"][j][1] - st["pts"][k][1])
    n = math.hypot(*t)
    return tuple(st["pts"][i]), (t[0] / n, t[1] / n)


def lens_poly(a, b):
    return [tuple(p) for p, s in zip(CY["pts"], CY["s"]) if KN[a] <= s <= KN[b]] + [tuple(p) for p, s in reversed(list(zip(MG["pts"], MG["s"]))) if KN[a] <= s <= KN[b]]


OVER = {"N2": "MG", "N1": "CY", "S1": "MG", "S2": "CY"}
BRIDGES = [("1", "N2", "DOCK BRIDGE"), ("2", "N1", "LAB BRIDGE"), ("3", "S1", "CAPE BRIDGE"), ("4", "S2", "GARDEN BRIDGE")]
LANE_LETTER = {"Dock Lane": "A", "Lab Lane": "B", "Cape Lane": "C", "Garden Lane": "D"}


def draw_standing(pn, x0, x1, z0, z1, minpx, show_gone):
    for c in NET["chains"]:
        pts = [(NODES[n][0], NODES[n][2]) for n in c["nodes"] if n in NODES]
        if len(pts) < 2 or not any(x0 <= x <= x1 and z0 <= z <= z1 for x, z in pts):
            continue
        nm = c["name"]
        if nm == "AeroEast":
            continue
        if nm in GONE_CHAINS:
            if show_gone:
                pn.dashed(pts, 2, GONE, 7, 7)
            continue
        if nm in CUT_CHAINS:
            if show_gone:
                pn.dashed([q for q in pts if q[0] >= FORK_X - 1], 2, GONE, 7, 7)
            pts = [q for q in pts if q[0] <= FORK_X + 1]
        if c["block"] == "MX RURAL":
            pn.road(pts, 28, (208, 205, 196), minpx)
        elif c["opt"].get("kind") == "highway":
            pn.road(pts, 66, GREY_ROAD, minpx + 1)
        else:
            pn.road(pts, chain_width(c), GREY_ROAD, minpx)
    for r in BLD["rows"]:
        if (r["x"], r["z"]) in GOES:
            if show_gone:
                q = old_rect(r)
                pn.dashed(q + [q[0]], 1, GONE, 5, 4)
        else:
            pn.poly(old_rect(r), GREY_BLD, (150, 150, 150))


def draw_district(pn, detail):
    if detail:
        pn.poly(lens_poly("S1", "N1"), C_GREEN)
        pn.poly(lens_poly("N1", "N2"), C_LENS)
        pn.poly(lens_poly("S2", "S1"), C_LENS)
        pn.poly(lens_poly("N2", "NF"), C_GARDEN)
        pn.poly(lens_poly("SF", "S2"), C_GARDEN)
        # where a boulevard runs high on its bank (tan) or deep in its cutting (slate): the wider, the further off the ground
        for key, st in (("CY", CY), ("MG", MG)):
            for lo, extra in ((3.0, 22), (9.0, 52)):
                for run in runs_by_height(key, st, lambda h, lo=lo: h > lo):
                    pn.road(run, 52 + 28 + extra, C_UP)
            for lo, extra in ((-3.0, 16), (-6.0, 34)):
                for run in runs_by_height(key, st, lambda h, lo=lo: h < lo):
                    pn.road(run, 52 + 28 + extra, C_DOWN)
        for c in D["courts"]:
            pn.poly(rect_pts(c), C_COURT, (170, 150, 120))
    for name, r in D["LANES"].items():
        pn.road(r["pts"], 24, C_LANE, 2.0, step=10)
    for k, r in D["RUNGS"].items():
        pn.road(r["pts"], 36, C_RUNG, 2.5)
    pn.road(D["GATE_N"], 40, GREY_ROAD, 2.0)
    pn.road(D["GATE_S"], 40, GREY_ROAD, 2.0)
    pn.road(D["AERO"], 52, C_AERO, 3.0)
    pn.road(CY["pts"], 52, C_CYAN, 3.0)
    pn.road(MG["pts"], 52, C_MAG, 3.0)
    # each bridge: the upper boulevard drawn again over a pale gap, the way a knot is drawn
    for node, key in OVER.items():
        st = CY if key == "CY" else MG
        pn.road(near_station(st, KN[node], 44), 52 + (24 if detail else 34), (252, 250, 244), 5.0, step=8)
        pn.road(near_station(st, KN[node], 62), 52, C_CYAN if key == "CY" else C_MAG, 3.0, step=8)
    if detail:
        for st in (CY, MG):
            pn.dashed(thin(st["pts"], 12), 1, (255, 255, 255), 9, 9)
        pn.dashed([tuple(p) for p in D["AERO"]], 1, (255, 255, 255), 9, 9)


def main():
    base = Image.new("RGB", (W * SS, H * SS), BG)
    bd = ImageDraw.Draw(base)

    def T(x, y, s, size=20, fill=INK, bold=False, anchor="la"):
        bd.text((x * SS, y * SS), s, font=font(size, bold), fill=fill, anchor=anchor)

    T(40, 20, "HALO CITY: its east side re-laid as  DOUBLE HELIX", 46, bold=True)
    T(40, 84, "A PLAN: nothing is built.  Two boulevards wind round each other like a strand of DNA; four times one climbs over the other on a bridge.  North is up.", 22, SOFT)

    # ================================================================ panel 1: the whole city today
    T(40, 136, "HALO CITY TODAY (grey), with the district as planned (colour)", 23, bold=True)
    p1 = Panel(40, 172, 1404, 1143, 8850, -6330, 13050, -2910)
    draw_standing(p1, 8700, 13200, -6500, -2800, 1.5, False)
    draw_district(p1, False)
    p1.dashed(OUTLINE + [OUTLINE[0]], 2, C_OUTLINE, 9, 6)
    p1.circle(OX, OZ, 7, fill=INK)
    p1.text(OX, OZ, "the Spire", 19, bold=True, dy=-22)
    p1.text(OX, OZ, "ARIA and her quests (all stay)", 15, fill=SOFT, dy=24)
    p1.text(OX, OZ - 474, "the raised Halo road (stays)", 15, fill=SOFT)
    p1.text(10288, OZ, "West Gate", 15, fill=SOFT, dy=-22)
    p1.text(9300, OZ, "to Jackpot City", 16, fill=SOFT, dy=-22)
    p1.text(9790, OZ, "main boulevard", 15, fill=SOFT, dy=21)
    p1.text(10948, -3010, "Halo Spur (to the Eastway)", 16, fill=SOFT, dy=12)
    p1.text(13040, -4153, "to ROADSTER LABS", 15, fill=SOFT, dx=-4, dy=22, anchor="rm")
    p1.text(9120, -6240, "the BELTWAY (a highway: stays, with every join on it)", 16, fill=SOFT, anchor="lm")
    p1.text(11000, -5670, "Outer Avenue", 15, fill=SOFT, dy=-15)
    for n in ("C2BS_63", "C2BS_50", "C2BN_34", "C2BN_18", "C2BN_66", "C2BS_04"):
        p1.circle(NODES[n][0], NODES[n][2], 6, fill=(255, 255, 255), outline=INK, width=2)
    p1.text(NODES["C2BN_34"][0], NODES["C2BN_34"][2], "North Coast Road", 14, fill=SOFT, dx=86, dy=-16)
    p1.text(NODES["C2BN_18"][0], NODES["C2BN_18"][2], "Upland Road", 14, fill=SOFT, dx=-58, dy=-14)
    p1.text(NODES["C2BS_63"][0], NODES["C2BS_63"][2], "Orchard Road", 14, fill=SOFT, dx=58, dy=18)
    p1.text(NODES["C2BS_50"][0], NODES["C2BS_50"][2], "Mill Road", 14, fill=SOFT, dx=50, dy=-12)
    p1.text(NODES["C2BN_66"][0], NODES["C2BN_66"][2], "Cape Road", 14, fill=SOFT, dx=-50, dy=-14)
    p1.tag(12560, -3170, "DOUBLE HELIX", 20, fill=(255, 255, 255), ink=C_OUTLINE, border=C_OUTLINE)
    p1.text(12560, -3080, "inside the red line", 14, fill=C_OUTLINE)
    x0, z0 = 9000, -3010
    p1.d.line([p1.p(x0, z0), p1.p(x0 + 1000, z0)], fill=INK, width=3 * SS)
    for k in range(0, 1001, 500):
        p1.d.line([p1.p(x0 + k, z0 - 18), p1.p(x0 + k, z0 + 18)], fill=INK, width=2 * SS)
    p1.text(x0 + 500, z0, "1,000 studs", 16, dy=-18)
    p1.paste(base)

    # ================================================================ panel 2: the district
    T(1486, 136, "THE DISTRICT, closer (red line: its edge)", 23, bold=True)
    p2 = Panel(1486, 172, 936, 1900, 11395, -6235, 12965, -3049)
    draw_standing(p2, 11200, 13100, -6400, -2900, 2.0, True)
    draw_district(p2, True)
    for r in D["placed"]:
        p2.poly(rect_pts(r), C_PACK if r["kind"] == "pack" else C_KIT, (40, 44, 52))
    for L in D["LOTS"]:
        p2.poly(rect_pts(L["rect"]), C_BANK if L["id"] == "bank" else C_SHOP, INK, 2)
    rx, rz = D["RING"]
    p2.circle(rx, rz, 15, fill=None, outline=INK, width=6)
    p2.circle(rx, rz, 15, fill=None, outline=(130, 236, 255), width=2)
    p2.dashed(OUTLINE + [OUTLINE[0]], 2, C_OUTLINE, 10, 7)

    # names written on the roads themselves
    aero_mid = ((D["X_CY"] + 12898) / 2, OZ)
    p2.rot_text(aero_mid[0] - 8, OZ, "AEROEAST", 13, (1, 0), (60, 36, 0))
    p2.rot_text((11568 + D["X_MG"]) / 2 + 40, OZ, "AEROEAST", 13, (1, 0), (60, 36, 0))
    for st, nm, stations in ((CY, "CYAN WAY", (150.0, -640.0, 1120.0)), (MG, "MAGENTA WAY", (-170.0, 640.0, -1120.0))):
        for s0 in stations:
            (x, z), t = at_station(st, s0)
            p2.rot_text(x, z, nm, 12, t, (255, 255, 255))
    for k, nm in (("N", "NORTH RUNG"), ("S", "SOUTH RUNG")):
        r = D["RUNGS"][k]
        a, b = r["pts"]
        p2.rot_text((a[0] + b[0]) / 2, (a[1] + b[1]) / 2, nm, 11, (b[0] - a[0], b[1] - a[1]), (255, 255, 255))
    # the bridges: a ring round each and its number in the lens tip beside it
    for num, node, nm in BRIDGES:
        x, z = KNP[node]
        p2.circle(x, z, 33, fill=None, outline=INK, width=2)
        th = KN[node] / D["RA"]
        ax, az = -math.sin(th), -math.cos(th)   # northward along the middle line
        sgn = 1 if node in ("N2", "S1") else -1
        p2.badge(x + ax * sgn * 74, z + az * sgn * 74, num)
    # the lanes' letters, on the lanes
    for name, r in D["LANES"].items():
        bx, bz = r["bow"]
        p2.badge(bx, bz, LANE_LETTER[name], fill=(84, 56, 150), r_px=12, size=14)
    # the lots and the square
    for L in D["LOTS"]:
        r = L["rect"]
        if L["id"] == "bank":
            p2.tag(r["x"], r["z"], "BANK", 14, fill=(255, 244, 200), dx=0, dy=-38)
        elif L["id"] == "shop1":
            p2.tag(r["x"], r["z"], "SHOP 1", 14, fill=(255, 228, 228), dx=0, dy=30)
        else:
            p2.tag(r["x"], r["z"], "SHOP 2", 14, fill=(255, 228, 228), dx=0, dy=30)
    p2.text(rx + 72, rz - 96, "HALO GREEN", 14, bold=True, fill=(30, 100, 40))
    p2.text(rx - 70, rz + 62, "THE RING", 13, bold=True)
    p2.d.line([p2.p(rx - 40, rz + 52), p2.p(rx - 12, rz + 18)], fill=INK, width=SS)
    # the forks and what stands round the district
    p2.tag(KNP["NF"][0], KNP["NF"][1], "NORTH FORK", 13, dx=52, dy=-40)
    p2.tag(KNP["SF"][0], KNP["SF"][1], "SOUTH FORK", 13, dx=52, dy=40)
    p2.text(11520, -5670, "Outer Avenue", 12, fill=SOFT, dy=-16)
    p2.text(11520, -3418, "Outer Avenue", 12, fill=SOFT, dy=17)
    p2.text(12770, -5950, "BELTWAY", 15, fill=SOFT)
    p2.text(12890, OZ, "east", 12, fill=SOFT, dy=-34, dx=-2)
    p2.text(12890, OZ, "gate", 12, fill=SOFT, dy=-20, dx=-2)
    p2.text(11455, OZ, "to the Spire", 12, fill=SOFT, dy=-24)
    p2.text(11500, -4700, "standing rows", 12, fill=SOFT, dx=18)
    p2.text(11500, -4700, "(stay)", 12, fill=SOFT, dx=18, dy=15)
    # heights: a tag where each boulevard is level at a named place
    tags = [("CY", KN["N1"], "+15", (30, -30)), ("MG", KN["N1"], "-9", (-30, -30)), ("MG", KN["N2"], "+15", (-34, 24)), ("CY", KN["N2"], "-9", (34, 26)),
            ("MG", KN["S1"], "+15", (-30, 30)), ("CY", KN["S1"], "-9", (30, 30)), ("CY", KN["S2"], "+15", (40, 6)), ("MG", KN["S2"], "-9", (34, -26)),
            ("CY", 0.0, "0", (26, -22)), ("MG", 0.0, "0", (-26, -22)),
            ("CY", D["RUNGS"]["N"]["s"], "+3", (-24, 4)), ("MG", D["RUNGS"]["N"]["s"], "+3", (24, 0)),
            ("CY", D["RUNGS"]["S"]["s"], "+3", (-24, 0)), ("MG", D["RUNGS"]["S"]["s"], "+3", (24, 0))]
    for key, s0, lab, (dx, dy) in tags:
        st = CY if key == "CY" else MG
        if key == "CY" and abs(s0 - KN["N1"]) < 1 or key == "MG" and abs(s0 - KN["N2"]) < 1 or key == "MG" and abs(s0 - KN["S1"]) < 1 or key == "CY" and abs(s0 - KN["S2"]) < 1:
            s_use = s0 + (58 if s0 > 0 else -58)   # the upper one: just past the bridge
        elif lab == "-9":
            s_use = s0 + (-58 if s0 > 0 else 58)
        else:
            s_use = s0
        (x, z), _ = at_station(st, s_use)
        p2.tag(x, z, lab, 12, dx=dx, dy=dy, fill=(255, 255, 255))
    x0, z0 = 11440, -3110
    p2.d.line([p2.p(x0, z0), p2.p(x0 + 400, z0)], fill=INK, width=3 * SS)
    for k in range(0, 401, 100):
        p2.d.line([p2.p(x0 + k, z0 - 10), p2.p(x0 + k, z0 + 10)], fill=INK, width=2 * SS)
    p2.text(x0 + 200, z0, "400 studs", 15, dy=-16)
    p2.paste(base)

    # ================================================================ the height along the two boulevards
    cx0, cy0, cw, chh = 40, 1392, 1404, 318
    T(cx0, cy0 - 42, "HOW HIGH EACH BOULEVARD RUNS, from the south fork to the north fork (heights drawn 8 times too tall)", 22, bold=True)
    bd.rectangle([cx0 * SS, cy0 * SS, (cx0 + cw) * SS, (cy0 + chh) * SS], fill=(255, 255, 255), outline=(120, 122, 126), width=SS)
    s_min, s_max = KN["SF"], KN["NF"]
    hmin, hmax = -16.0, 22.0

    def cp(s, h):
        return ((cx0 + 96 + (s - s_min) / (s_max - s_min) * (cw - 150)) * SS, (cy0 + 20 + (hmax - h) / (hmax - hmin) * (chh - 62)) * SS)
    for hh in (-9, 0, 15):
        a, b = cp(s_min, hh), cp(s_max, hh)
        bd.line([(a[0] - 10 * SS, a[1]), (b[0] + 10 * SS, b[1])], fill=(210, 210, 210) if hh else (128, 116, 96), width=(1 if hh else 2) * SS)
        bd.text((a[0] - 16 * SS, a[1]), ("%+d" % hh) if hh else "ground 0", font=font(14), fill=SOFT, anchor="rm")
    for key, st, col in (("CY", CY, C_CYAN), ("MG", MG, C_MAG)):
        pts = [cp(s, h_at(key, a)) for s, a in zip(st["s"], st["arc"])]
        bd.line(pts, fill=col, width=4 * SS, joint="curve")
    for num, node, nm in BRIDGES:
        s = KN[node]
        a, b = cp(s, -9), cp(s, 15)
        bd.line([(a[0], a[1] - 4 * SS), (b[0], b[1] + 4 * SS)], fill=INK, width=SS)
        for q, up in ((a, -1), (b, 1)):
            bd.polygon([(q[0], q[1] + up * 4 * SS), (q[0] - 4 * SS, q[1] + up * 11 * SS), (q[0] + 4 * SS, q[1] + up * 11 * SS)], fill=INK)
        bd.text((a[0], a[1] + 14 * SS), "%s  %s" % (num, nm), font=font(14, True), fill=INK, anchor="mt")
        left = node in ("S1", "N2")
        bd.text((a[0] + (-8 if left else 8) * SS, (a[1] + b[1]) / 2 + 26 * SS), "22 clear", font=font(13), fill=INK, anchor="rm" if left else "lm")
    a = cp(0, 0)
    bd.ellipse([a[0] - 7 * SS, a[1] - 7 * SS, a[0] + 7 * SS, a[1] + 7 * SS], fill=C_AERO, outline=INK)
    bd.text((a[0], a[1] - 14 * SS), "AeroEast: both at ground level", font=font(14, True), fill=(120, 76, 0), anchor="mb")
    for k in ("N", "S"):
        a = cp(D["RUNGS"][k]["s"], D["RUNG_H"])
        bd.ellipse([a[0] - 6 * SS, a[1] - 6 * SS, a[0] + 6 * SS, a[1] + 6 * SS], fill=C_RUNG, outline=INK)
        bd.text((a[0], a[1] - 12 * SS), "rung, +3", font=font(13, True), fill=(20, 96, 48), anchor="mb")
    a = cp(s_min, 0)
    bd.text((a[0] + 4 * SS, a[1] - 34 * SS), "south fork", font=font(13), fill=SOFT, anchor="lb")
    a = cp(s_max, 0)
    bd.text((a[0] - 4 * SS, a[1] - 34 * SS), "north fork", font=font(13), fill=SOFT, anchor="rb")
    lx = cx0 + cw - 300
    yy = cy0 + chh - 20
    bd.line([(lx * SS, yy * SS), ((lx + 36) * SS, yy * SS)], fill=C_CYAN, width=4 * SS)
    bd.text(((lx + 44) * SS, yy * SS), "Cyan Way", font=font(15, True), fill=INK, anchor="lm")
    bd.line([((lx + 140) * SS, yy * SS), ((lx + 176) * SS, yy * SS)], fill=C_MAG, width=4 * SS)
    bd.text(((lx + 184) * SS, yy * SS), "Magenta Way", font=font(15, True), fill=INK, anchor="lm")

    # ================================================================ a bridge, true scale
    sx0, sy0, sw, sh = 40, 1800, 760, 330
    T(sx0, sy0 - 42, "AT A BRIDGE (true scale): one over, one under", 22, bold=True)
    bd.rectangle([sx0 * SS, sy0 * SS, (sx0 + sw) * SS, (sy0 + sh) * SS], fill=(255, 255, 255), outline=(120, 122, 126), width=SS)
    k = 3.25  # px a stud

    def sp(u, h):
        return ((sx0 + sw / 2 + u * k) * SS, (sy0 + 172 - h * k) * SS)

    def box(u0, h1, u1, h0, fill, outline=None):
        a, b = sp(u0, h1), sp(u1, h0)
        bd.rectangle([a[0], a[1], b[0], b[1]], fill=fill, outline=outline, width=SS if outline else 0)
    EARTH, FILL, WALL, ROAD, WALK = (202, 190, 166), (236, 226, 204), (150, 146, 140), (70, 72, 78), (176, 174, 166)
    box(-115, 13.4, -64, 0, FILL)            # the bank the upper boulevard climbs on
    box(64, 13.4, 115, 0, FILL)
    bd.polygon([sp(-115, 0), sp(-58, 0), sp(-58, -9.4), sp(58, -9.4), sp(58, 0), sp(115, 0), sp(115, -24), sp(-115, -24)], fill=EARTH)
    box(-64, 13.4, -58, -11, WALL)
    box(58, 13.4, 64, -11, WALL)
    box(-26, -8.6, 26, -9.4, ROAD)
    box(-40, -8.2, -26, -9.4, WALK)
    box(26, -8.2, 40, -9.4, WALK)
    box(-115, 15.4, 115, 13.4, ROAD)
    box(-115, 19, 115, 15.4, None, (120, 122, 128))
    # the ground's own level, dashed across
    x = -115.0
    while x < 115:
        a, b = sp(x, 0), sp(min(115, x + 5), 0)
        bd.line([a, b], fill=(110, 96, 70), width=2 * SS)
        x += 9
    a, b = sp(-12, -4.6), sp(-5, -8.6)
    bd.rounded_rectangle([a[0], a[1], b[0], b[1]], radius=3 * SS, fill=C_MAG)
    a, b = sp(-34, 19.4), sp(-19.4, 15.4)
    bd.rounded_rectangle([a[0], a[1], b[0], b[1]], radius=3 * SS, fill=C_CYAN)
    a, b = sp(12, -8.6), sp(12, 13.4)
    bd.line([a, b], fill=INK, width=2 * SS)
    for q in (a, b):
        bd.line([(q[0] - 6 * SS, q[1]), (q[0] + 6 * SS, q[1])], fill=INK, width=2 * SS)
    bd.text((a[0] + 10 * SS, (a[1] + b[1]) / 2 - 8 * SS), "22 studs clear", font=font(16, True), fill=INK, anchor="lm")
    bd.text(sp(-112, 23.5), "the upper boulevard on its bridge: 15 over the ground", font=font(15, True), fill=INK, anchor="lb")
    bd.text(sp(-112, -13.5), "the lower boulevard in its cutting: 9 under the ground, a wall each side", font=font(15, True), fill=INK, anchor="lt")
    bd.text(sp(-112, 6.5), "bank (built up)", font=font(13), fill=SOFT, anchor="lm")
    bd.text(sp(112, 6.5), "bank (built up)", font=font(13), fill=SOFT, anchor="rm")
    bd.text(sp(-112, -4.5), "ground level: 0", font=font(13, True), fill=(90, 76, 50), anchor="lm")
    bd.text(sp(112, -20), "a Roadster is 7 wide, 14.6 long, 4 tall", font=font(13), fill=SOFT, anchor="rm")

    # ================================================================ what changes
    nx, ny = 836, 1758
    T(nx, ny, "WHAT CHANGES", 22, bold=True)
    n_new = D["n_pack"] + D["n_kit"]
    lines = [
        ("GOES", "(kept for undo): 6,550 studs of flat grid street (the Outer"),
        ("", "Avenue's east end, the east avenue, two short streets), the"),
        ("", "%d buildings along them and the trees between." % len(D["goes_b"])),
        ("STAYS", ": the beltway with every join, AeroEast's line and level,"),
        ("", "the Spire, the Halo, every quest, the rows of buildings on the"),
        ("", "streets round the district."),
        ("COMES", ": two boulevards (3,340 and 3,260 studs, never steeper"),
        ("", "than 6 in 100), four bridges, two rungs, four lanes that pass"),
        ("", "the bridges at ground level, a green with a ring a car can fly"),
        ("", "through, about %d buildings at the right size." % n_new),
        ("", "63 in 100 of its street length climbs or falls; its streets run"),
        ("", "from 9 under the ground to 15 over it."),
    ]
    for i, (b_, s) in enumerate(lines):
        y = ny + 42 + i * 27
        if b_:
            T(nx, y, b_, 17, bold=True)
            wpx = bd.textlength(b_, font=font(17, True)) / SS
            T(nx + wpx + 1, y, " " + s if not s.startswith(":") else s, 17, fill=(52, 56, 64))
        else:
            T(nx, y, s, 17, fill=(52, 56, 64))

    # ================================================================ legend
    lx0, ly = 2462, 136
    T(lx0, ly, "WHAT THE COLOURS MEAN", 23, bold=True)
    ly += 48

    def road_row(col, wpx, text1, text2=None):
        nonlocal ly
        bd.line([(lx0 * SS, (ly + 12) * SS), ((lx0 + 70) * SS, (ly + 12) * SS)], fill=col, width=int(wpx * SS))
        T(lx0 + 84, ly, text1, 17, bold=True)
        if text2:
            T(lx0 + 84, ly + 23, text2, 15, fill=SOFT)
        ly += 52 if text2 else 34

    def box_row(col, text1, text2=None, outline=INK):
        nonlocal ly
        bd.rectangle([(lx0 + 14) * SS, ly * SS, (lx0 + 56) * SS, (ly + 26) * SS], fill=col, outline=outline, width=SS)
        T(lx0 + 84, ly, text1, 17, bold=True)
        if text2:
            T(lx0 + 84, ly + 23, text2, 15, fill=SOFT)
        ly += 52 if text2 else 36

    T(lx0, ly, "Streets (drawn at their true width)", 17, fill=SOFT)
    ly += 30
    road_row(C_CYAN, 16, "Cyan Way: boulevard, 52 wide", "new, four lanes")
    road_row(C_MAG, 16, "Magenta Way: boulevard, 52 wide", "new, four lanes")
    road_row(C_AERO, 16, "AeroEast: main boulevard, 52 wide", "stays where it is, level")
    road_row(C_RUNG, 11, "two rungs: streets, 36 wide", "from one boulevard to the other")
    road_row(C_LANE, 8, "four lanes, 24 wide (A to D)", "each passes one bridge at ground level")
    road_row(GREY_ROAD, 12, "standing roads (they stay)")
    bd.line([(lx0 * SS, (ly + 12) * SS), ((lx0 + 28) * SS, (ly + 12) * SS)], fill=GONE, width=2 * SS)
    bd.line([((lx0 + 40) * SS, (ly + 12) * SS), ((lx0 + 68) * SS, (ly + 12) * SS)], fill=GONE, width=2 * SS)
    T(lx0 + 84, ly, "today's streets and buildings that go", 17, bold=True)
    ly += 46
    T(lx0, ly, "Height", 17, fill=SOFT)
    ly += 30
    box_row(C_UP, "up on a bank", "the boulevard runs over the ground", outline=None)
    box_row(C_DOWN, "down in a cutting", "the boulevard runs under the ground", outline=None)
    bd.rounded_rectangle([(lx0 + 10) * SS, ly * SS, (lx0 + 60) * SS, (ly + 26) * SS], radius=5 * SS, fill=(255, 255, 255), outline=INK, width=SS)
    bd.text(((lx0 + 35) * SS, (ly + 13) * SS), "+15", font=font(14, True), fill=INK, anchor="mm")
    T(lx0 + 84, ly, "studs over (+) or under (-) the ground", 17, bold=True)
    ly += 42
    bd.ellipse([(lx0 + 20) * SS, (ly - 2) * SS, (lx0 + 50) * SS, (ly + 28) * SS], outline=INK, width=2 * SS)
    T(lx0 + 84, ly, "a bridge: one road over the other", 17, bold=True)
    T(lx0 + 84, ly + 23, "no junction; 22 studs clear under it", 15, fill=SOFT)
    ly += 60
    T(lx0, ly, "The four bridges, north to south", 17, fill=SOFT)
    ly += 28
    for num, node, nm in BRIDGES:
        over = "Cyan" if OVER[node] == "CY" else "Magenta"
        under = "Magenta" if over == "Cyan" else "Cyan"
        bd.ellipse([(lx0 + 22) * SS, ly * SS, (lx0 + 48) * SS, (ly + 26) * SS], fill=INK)
        bd.text(((lx0 + 35) * SS, (ly + 13) * SS), num, font=font(15, True), fill=(255, 255, 255), anchor="mm")
        T(lx0 + 84, ly + 1, "%s: %s over %s" % (nm, over, under), 16, bold=True)
        ly += 31
    ly += 8
    T(lx0, ly, "The four lanes", 17, fill=SOFT)
    ly += 28
    for name, letter in sorted(LANE_LETTER.items(), key=lambda kv: kv[1]):
        bd.ellipse([(lx0 + 22) * SS, ly * SS, (lx0 + 48) * SS, (ly + 26) * SS], fill=(84, 56, 150))
        bd.text(((lx0 + 35) * SS, (ly + 13) * SS), letter, font=font(14, True), fill=(255, 255, 255), anchor="mm")
        num = [n for n, node, _ in BRIDGES if node == D["LANES"][name]["round"][:2]][0]
        T(lx0 + 84, ly + 1, "%s, round bridge %s" % (name.upper(), num), 16, bold=True)
        ly += 31
    ly += 14
    T(lx0, ly, "Buildings and places", 17, fill=SOFT)
    ly += 30
    box_row(C_PACK, "the city's own big buildings", "its catalogue, at the game's scale or more")
    box_row(C_KIT, "city-kit buildings, look \"halo\"", "3 to 6 storeys, doors 7.5 tall")
    box_row(C_COURT, "a paved court, three round it", "six such groups")
    box_row(C_GREEN, "HALO GREEN: the furnished square", "benches, a fountain, THE RING over the road", outline=None)
    box_row(C_LENS, "the two rung courts, raised 3", None, outline=None)
    box_row(C_GARDEN, "the two tip gardens", None, outline=None)
    box_row(GREY_BLD, "standing buildings (they stay)", None, outline=(150, 150, 150))
    bd.line([(lx0 * SS, (ly + 12) * SS), ((lx0 + 28) * SS, (ly + 12) * SS)], fill=C_OUTLINE, width=2 * SS)
    bd.line([((lx0 + 40) * SS, (ly + 12) * SS), ((lx0 + 68) * SS, (ly + 12) * SS)], fill=C_OUTLINE, width=2 * SS)
    T(lx0 + 84, ly, "the district's edge", 17, bold=True)
    ly += 52
    T(lx0, ly, "THREE LOTS (a proposal, not asked for)", 21, bold=True)
    ly += 38
    lot_txt = {"bank": ("BANK", "HALO CITY BANK", C_BANK), "shop1": ("SHOP 1", "ROBOT WORKS (robots and their parts)", C_SHOP), "shop2": ("SHOP 2", "BALLOON OUTFITTER (hot-air balloon gear)", C_SHOP)}
    for L in D["LOTS"]:
        tag_, nm, col = lot_txt[L["id"]]
        bd.rectangle([(lx0 + 14) * SS, (ly + 2) * SS, (lx0 + 56) * SS, (ly + 28) * SS], fill=col, outline=INK, width=SS)
        T(lx0 + 84, ly, "%s: %s" % (tag_, nm), 16, bold=True)
        side = "north" if L["front"][1] > 0 else "south"
        T(lx0 + 84, ly + 23, "lot %g x %g, its door on AeroEast's %s sidewalk" % (L["w"], L["d"], side), 15, fill=SOFT)
        ly += 56

    out = base.resize((W, H), Image.LANCZOS)
    out.save(OUT, optimize=True)
    print("wrote", OUT, out.size, "legend ends at y", ly)


if __name__ == "__main__":
    main()
