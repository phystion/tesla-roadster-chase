# s4_plan.py  (contract S4, phase 1, 2026-11-24): draws reports/S4_plan.png from the S4 tools' own data (s4_budget.json,
# s4_shops.json, s4_bank.json, s4_economy.json) and the Z5 layout dump. Everything to scale. Pillow, via S1's drawing
# helpers (tools/s1_data/s1_draw.py: the same look as S1's plan).
#   python -I -B s4_plan.py [out.png]
import json
import math
import os
import sys

from PIL import ImageDraw

HERE = os.path.dirname(os.path.abspath(__file__))
TOOLS = os.path.normpath(os.path.join(HERE, ".."))
sys.path.insert(0, HERE)
sys.path.insert(0, os.path.join(TOOLS, "s1_data"))
sys.path.insert(0, TOOLS)
import s4_shops  # noqa: E402,F401  (registers the two Halo floors in s1_floors.FLOORS)
import s4_common as C  # noqa: E402
import s1_draw as D  # noqa: E402
import s1_floors as F  # noqa: E402

OUT = sys.argv[1] if len(sys.argv) > 1 else os.path.normpath(os.path.join(TOOLS, "..", "reports", "S4_plan.png"))
BUD = json.load(open(os.path.join(HERE, "s4_budget.json")))
SHOPS = json.load(open(os.path.join(HERE, "s4_shops.json")))
BANK = json.load(open(os.path.join(HERE, "s4_bank.json")))
ECON = json.load(open(os.path.join(HERE, "s4_economy.json")))
PLAN_A = BUD["plans"][1]

W, H = 3000, 2330
cv = D.Canvas(W, H)
INK, SOFT = D.INK, D.SOFT
CYAN = (40, 170, 210)
BANKC, SHOP1C, SHOP2C = (40, 86, 190), (120, 64, 180), (196, 64, 128)
ORANGE = (226, 120, 20)
GREENL = (214, 232, 196)
GOOD, BAD = (30, 120, 60), (214, 52, 52)
RED = (226, 40, 40)
WHITE = (255, 255, 255)
D.KIND["basket"] = ((206, 170, 112), (128, 94, 50))
for k in ("robots", "balloons"):
    F.FLOORS[k]["today"] = {"u": 0.0, "d0": 0.0, "d1": 0.0}


def money(v):
    return "${:,}".format(int(round(v)))


def heading(c, x, y, letter, text, sub=None, px=27):
    c.rrect(x, y, x + 44, y + 44, 10, fill=INK)
    c.text(x + 22, y + 21, letter, px=26, fill=WHITE, bold=True, anchor="mm")
    c.text(x + 58, y + 21, text, px=px, fill=INK, bold=True, anchor="lm")
    if sub:
        c.text(x + 58 + c.text_w(text, px, True) + 16, y + 23, sub, px=17, fill=SOFT, anchor="lm")


def panel(x0, y0, x1, y1):
    cv.rrect(x0, y0, x1, y1, 14, fill=D.PANEL, outline=D.LINE, width=1.5)


# ===================================================================================================================
cv.text(40, 20, "S4  Halo City's bank and two shops on the Double Helix's lots", px=40, bold=True)
cv.text(42, 74, "Phase 1: the plan to look at before anything is built. Every number from the S4 tools (tools/s4_data). "
        "Names, themes, floors and numbers are the S4 agent's proposals; nothing is built.", px=20, fill=SOFT)

# ===================================================================================================================
# A. THE DISTRICT: the lots, the diet, the light rule (drawn on its own canvas, pasted: nothing leaves its frame)
# ===================================================================================================================
AX0, AY0, AX1, AY1 = 30, 116, 1250, 1450
panel(AX0, AY0, AX1, AY1)
heading(cv, AX0 + 18, AY0 + 14, "A", "Where they stand", "the Double Helix round HALO GREEN, north up")
MW, MH = 1180, 1180
MX, MY = AX0 + 20, AY0 + 72
SC = 0.88
X0, Z0 = 11390.0, -5120.0
mc = D.Canvas(MW, MH, bg=(236, 238, 228))


def M(x, z):
    return ((x - X0) * SC, (z - Z0) * SC)


g = C.GEN["green"] if "green" in C.GEN else C.LAYOUT["green"]
p0, p1 = M(g["x0"], g["zn"]), M(g["x1"], g["zs"])
mc.rect(p0[0], p0[1], p1[0], p1[1], fill=GREENL)
for pv in C.LAYOUT["pavings"]:
    q = pv["q"]
    mc.poly([M(q[2 * i], q[2 * i + 1]) for i in range(4)], fill=(214, 212, 204))
for r in C.LAYOUT["walkQ"]:
    mc.poly([M(r[0], r[1]), M(r[2], r[3]), M(r[4], r[5]), M(r[6], r[7])], fill=(198, 198, 192))
for r in C.LAYOUT["walkP"]:
    vs = [M(r[k], r[k + 1]) for k in range(1, len(r) - 1, 3)]
    if len(vs) >= 3:
        mc.poly(vs, fill=(198, 198, 192))
segs = []
for ch in C.LAYOUT["chains"]:
    col = (128, 132, 140)
    if ch["name"].startswith("HelixCyan"):
        col = (98, 142, 160)
    elif ch["name"].startswith("HelixMagenta"):
        col = (156, 108, 142)
    pts = ch["pts"]
    for i in range(len(pts) - 1):
        a, b = pts[i], pts[i + 1]
        segs.append(((a[1] + b[1]) / 2, a, b, ch["width"], col))
segs.sort(key=lambda s: s[0])
for (_y, a, b, w, col) in segs:
    pa, pb = M(a[0], a[2]), M(b[0], b[2])
    mc.line([pa, pb], fill=(250, 250, 248), width=w * SC + 3)
    mc.line([pa, pb], fill=col, width=w * SC)
chosen = {k["id"] for k in PLAN_A["kits"]}
for b in C.LAYOUT["buildings"]:
    fx, fz = b["fx"], b["fz"]
    rx, rz = -fz, fx
    hw, hd = b["w"] / 2, b["d"] / 2
    cs = [(b["x"] + rx * su * hw + fx * sd * hd, b["z"] + rz * su * hw + fz * sd * hd) for (su, sd) in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
    fill = (156, 162, 176) if b["kind"] == "Kit" else (184, 180, 170)
    mc.poly([M(x, z) for (x, z) in cs], fill=fill, outline=(110, 114, 124), width=1)
    if b["id"] in chosen:
        mc.poly([M(x, z) for (x, z) in cs], fill=None, outline=ORANGE, width=3.4)
        q = M(b["x"], b["z"])
        mc.text(q[0], q[1], b["id"], px=13, fill=ORANGE, bold=True, anchor="mm", stroke=2.5, stroke_fill=WHITE)
rg = C.LAYOUT["ring"]
a, b2 = M(rg["x"], rg["z"] - rg["rOut"]), M(rg["x"], rg["z"] + rg["rOut"])
mc.line([a, b2], fill=CYAN, width=4)
pl = C.LAYOUT["plaza"]
c = M(pl["x"], pl["z"])
mc.circle(c[0], c[1], pl["r"] * SC, fill=(222, 222, 214), outline=(170, 170, 160), width=1)
mc.circle(c[0], c[1], 10 * SC, fill=(150, 196, 220))
for t in C.LAYOUT["trees"]:
    q = M(t[0], t[1])
    mc.circle(q[0], q[1], 3.2, fill=(110, 160, 90))
for l in C.lamps():
    q = M(l["x"], l["z"])
    mc.circle(q[0], q[1], 2.8, fill=(240, 196, 40), outline=(150, 110, 10), width=0.8)
LOTS = {"bank": (C.LOTS["bank"]["c"], 50, 80, BANKC, "HALO CITY BANK"),
        "shop1": (C.LOTS["shop1"]["c"], 50, 50, SHOP1C, "ROBOT WORKS"),
        "shop2": (tuple(BUD["green_lot"]), 50, 50, SHOP2C, "BALLOON OUTFITTER")}
for k, (cc, w, d, col, nm) in LOTS.items():
    p0, p1 = M(cc[0] - w / 2, cc[1] - d / 2), M(cc[0] + w / 2, cc[1] + d / 2)
    mc.rect(p0[0], p0[1], p1[0], p1[1], fill=col, outline=WHITE, width=1.5)
z5 = C.LOTS["shop2"]["c"]
p0, p1 = M(z5[0] - 25, z5[1] - 25), M(z5[0] + 25, z5[1] + 25)
mc.dash([(p0[0], p0[1]), (p1[0], p0[1]), (p1[0], p1[1]), (p0[0], p1[1]), (p0[0], p0[1])], fill=SHOP2C, width=2.2, on=6, off=4)
q = M(z5[0], z5[1] + 30)
mc.text(q[0], q[1], "Z5's shop-2 lot", px=14, fill=SHOP2C, bold=True, anchor="mt", stroke=2.5, stroke_fill=WHITE)
mc.text(q[0], q[1] + 16, "stays a paved square", px=14, fill=SHOP2C, anchor="mt", stroke=2.5, stroke_fill=WHITE)
qa, qb = M(z5[0] + 30, z5[1] + 6), M(BUD["green_lot"][0] - 30, BUD["green_lot"][1] + 6)
mc.dash([qa, qb], fill=SHOP2C, width=2.0, on=7, off=5)
mc.head(qa[0], qa[1], qb[0], qb[1], fill=SHOP2C, head=11)
cb = LOTS["bank"][0]
q = M(cb[0], cb[1] - 52)
mc.text(q[0], q[1], "HALO CITY BANK", px=16, fill=BANKC, bold=True, anchor="mb", stroke=3, stroke_fill=WHITE)
c1 = LOTS["shop1"][0]
q = M(c1[0] + 26, c1[1] + 30)
mc.text(q[0], q[1], "ROBOT WORKS", px=16, fill=SHOP1C, bold=True, anchor="lt", stroke=3, stroke_fill=WHITE)
c2 = LOTS["shop2"][0]
q = M(c2[0] - 26, c2[1] + 30)
mc.text(q[0], q[1], "BALLOON OUTFITTER", px=16, fill=SHOP2C, bold=True, anchor="rt", stroke=3, stroke_fill=WHITE)
for k, (cc, w, d, col, nm) in LOTS.items():
    r = BUD["client_r"][k]
    q = M(cc[0], cc[1])
    pts = [(q[0] + r * SC * math.cos(t / 72 * 2 * math.pi), q[1] + r * SC * math.sin(t / 72 * 2 * math.pi)) for t in range(73)]
    mc.dash(pts, fill=col, width=1.4, on=5, off=5)
for r in PLAN_A["rows"]:
    q = M(r["x"], r["z"])
    if r["today"][1] >= 165:
        mc.circle(q[0], q[1], 9.5, fill=None, outline=BAD, width=2.4)
    mc.circle(q[0], q[1], 3, fill=INK)
    if r["after"][0] >= 11800:
        mc.text(q[0] + 7, q[1] - 6, "{:,}".format(r["after"][0]), px=14, fill=BAD if r["after"][0] > 12400 else INK, bold=True, anchor="lb",
                stroke=2.5, stroke_fill=WHITE)
for nm, x, z in (("AERO EAST", 11700, -4544), ("CYAN WAY", 12455, -4960), ("MAGENTA WAY", 12210, -4300)):
    q = M(x, z)
    mc.text(q[0], q[1], nm, px=14, fill=WHITE, bold=True, anchor="mm", stroke=2.5, stroke_fill=(90, 94, 104))
q = M(12405, -4690)
mc.text(q[0], q[1], "HALO GREEN", px=15, fill=(70, 110, 50), bold=True, anchor="mm", stroke=2.5, stroke_fill=WHITE)
q = M(12288, -4600)
mc.text(q[0] + 4, q[1] - 6, "THE RING", px=13, fill=CYAN, bold=True, anchor="lb", stroke=2.5, stroke_fill=WHITE)
q = M(11560, -4990)
mc.text(q[0], q[1], "the core's edge: 165 to 192 lights today", px=14, fill=BAD, bold=True, anchor="lm", stroke=2.5, stroke_fill=WHITE)
sx, sy = MW - 250, MH - 30
mc.line([(sx, sy), (sx + 200 * SC, sy)], fill=INK, width=2.5)
for t in (0, 100, 200):
    mc.line([(sx + t * SC, sy - 6), (sx + t * SC, sy + 6)], fill=INK, width=2)
mc.text(sx + 100 * SC, sy - 10, "200 studs", px=15, fill=INK, bold=True, anchor="mb", stroke=2.5, stroke_fill=WHITE)
mc.text(MW - 30, 26, "N", px=22, fill=INK, bold=True, anchor="mm")
mc.arrow(MW - 30, 72, MW - 30, 42, fill=INK, width=2.5, head=10)
cv.im.paste(mc.im, (int(MX * D.SS), int(MY * D.SS)))
cv.d = ImageDraw.Draw(cv.im)
cv.rect(MX, MY, MX + MW, MY + MH, fill=None, outline=D.LINE, width=1)
# the key, under the map
ky = MY + MH + 22
items = [
    ("rect", BANKC, "the lots: bank 50 x 80, shops 50 x 50"),
    ("ring", BAD, "a grid point over 165 lights today"),
    ("dash", BANKC, "room lamps drawn by a client: bank 170, shop 300"),
    ("kit", ORANGE, "kit building to the kit's own detail cap"),
    ("dot", (240, 196, 40), "a street lamp (none is taken out)"),
    ("num", INK, "parts within 1,024 after the plan (11,800+)"),
]
for i, (kind, col, txt) in enumerate(items):
    x = AX0 + 30 + (i % 3) * 400
    y = ky + (i // 3) * 30
    if kind == "rect":
        cv.rect(x, y - 8, x + 22, y + 8, fill=col)
    elif kind == "ring":
        cv.circle(x + 11, y, 8, outline=col, width=2.2)
    elif kind == "dash":
        cv.dash([(x, y), (x + 24, y)], fill=col, width=1.6, on=5, off=4)
    elif kind == "kit":
        cv.rect(x, y - 8, x + 22, y + 8, fill=(156, 162, 176), outline=col, width=2.6)
    elif kind == "dot":
        cv.circle(x + 11, y, 3.6, fill=col, outline=(150, 110, 10), width=0.8)
    else:
        cv.text(x + 11, y, "12,390", px=11, fill=col, bold=True, anchor="mm")
    cv.text(x + 34, y, txt, px=15, fill=INK, anchor="lm")

# ===================================================================================================================
# B. THE BANK
# ===================================================================================================================
BX0, BY0, BX1, BY1 = 1270, 116, 2970, 1000
panel(BX0, BY0, BX1, BY1)
heading(cv, BX0 + 18, BY0 + 14, "B", "HALO CITY BANK: \"THE DOUBLE HELIX\"", "its first three crossings are PAIRS that trade places, as the district's boulevards do")
K = 6.4
bx, by = BX0 + 215, BY0 + 640


def Bp(u, d):
    return (bx + u * K, by - d * K)


def brect(u0, u1, d0, d1, **kw):
    a, b = Bp(u0, d0), Bp(u1, d1)
    cv.rect(a[0], a[1], b[0], b[1], **kw)


brect(-31, 31, -12, -4, fill=D.ROAD)
brect(-31, 31, -4, 0, fill=D.WALK)
brect(-25, 25, 0, 80, fill=D.LOT)
brect(-17, 17, 0.2, 11, fill=(214, 216, 222))
brect(-22.5, 22.5, 9.5, 77, fill=(70, 76, 88))
brect(-19.5, 19.5, 12.5, 34, fill=(226, 222, 212))
brect(-19.5, 19.5, 35, 62, fill=(96, 100, 110))
brect(-19.5, 19.5, 63, 74, fill=(120, 124, 132))
for (u0, u1, d0, d1) in ((-19.5, -16, 34, 35), (-11, 19.5, 34, 35), (-7, -6, 35, 56), (6, 7, 41, 62), (-19.5, 10.5, 62, 63), (15.5, 19.5, 62, 63)):
    brect(u0, u1, d0, d1, fill=(40, 42, 50))
for (u0, u1, d0, d1) in ((-2.4, 2.4, 11, 12.5), (-16, -11, 34, 35), (10.5, 15.5, 62, 63)):
    brect(u0, u1, d0, d1, fill=(150, 210, 230))
brect(11.0, 15.0, 19.0, 27.0, fill=(150, 120, 90))
q = Bp(17.2, 23)
cv.circle(q[0], q[1], 4.5, fill=(96, 64, 46))
q = Bp(-8, 68.5)
cv.rect(q[0] - 3, q[1] - 9, q[0] + 3, q[1] + 9, fill=D.GOLD, outline=D.GOLD_EDGE, width=1)
cv.rect(q[0] - 4.5, q[1] - 1.8, q[0] + 4.5, q[1] + 1.8, fill=CYAN)
cv.text(q[0] + 10, q[1], "the CORE", px=13, fill=(120, 86, 10), bold=True, anchor="lm", stroke=2, stroke_fill=WHITE)
LZ = BANK["lasers_in"]
LANES = {1: (-19.5, -7), 2: (-6, 6), 3: (7, 19.5)}
for l in LZ:
    u0, u1 = LANES[l["lane"]]
    if l["kind"] in ("rise", "blink", "bar"):
        a, b = Bp(u0, l["d"]), Bp(u1, l["d"])
        if l["kind"] == "blink":
            cv.dash([a, b], fill=RED, width=3.4, on=5, off=3)
        else:
            cv.line([a, b], fill=RED, width=2.8)
    elif l["kind"] == "sweep":
        a, b = Bp(u0 + 0.3, l["d0"]), Bp(u1 - 0.3, l["d1"])
        lay = cv.layer()
        cv.rect(a[0], a[1], b[0], b[1], fill=RED + (50,), d=ImageDraw.Draw(lay))
        cv.put(lay)
        yy = Bp(0, l["d0"] + (l["d1"] - l["d0"]) * (0.3 if l["y"] < 1.5 else 0.7))[1]
        cv.line([(a[0] + 2, yy), (b[0] - 2, yy)], fill=RED, width=2.6)
    elif l["kind"] == "post":
        a, b = Bp(u0 + 0.8, l["d"]), Bp(u1 - 0.8, l["d"])
        cv.line([a, b], fill=(255, 170, 170), width=1.2)
        cv.head(a[0] + 9, a[1], a[0], a[1], fill=RED, head=7)
        cv.head(b[0] - 9, b[1], b[0], b[1], fill=RED, head=7)
        m = Bp((u0 + u1) / 2, l["d"])
        cv.circle(m[0], m[1], 4.2, fill=RED)
route = [(0, 0), (-13.25, 30), (-13.25, 59), (0, 59), (0, 38), (13.25, 38), (13.25, 62.5), (13, 66), (-6, 68.5)]
cv.dash([Bp(u, d) for (u, d) in route], fill=D.THIEF, width=2.2, on=7, off=4)
for i in (1, 3, 5):
    a, b = Bp(*route[i]), Bp(*route[i + 1])
    m = ((a[0] + b[0]) / 2, (a[1] + b[1]) / 2)
    cv.head(a[0], a[1], m[0], m[1], fill=D.THIEF, head=10)
for nm, (u, d) in (("1", (-13.25, 37)), ("2", (0, 57.6)), ("3", (13.25, 39.6))):
    q = Bp(u, d)
    cv.circle(q[0], q[1], 8, fill=D.THIEF)
    cv.text(q[0], q[1], nm, px=13, fill=WHITE, bold=True, anchor="mm")
cv.text(Bp(-19, 23)[0], Bp(0, 23)[1], "lobby", px=14, fill=SOFT, anchor="lm")
cv.text(Bp(-19, 71)[0], Bp(0, 71)[1], "vault", px=14, fill=(240, 240, 240), anchor="lm")
cv.text(Bp(0, -8)[0], Bp(0, -8)[1], "AERO EAST", px=13, fill=WHITE, bold=True, anchor="mm")
cv.text(bx, BY0 + 78, "the standing banks' hall, 50 x 80 lot, front south", px=14.5, fill=SOFT, anchor="ma")
cv.text(bx, Bp(0, -12)[1] + 8, "out of the door with the CORE = the getaway (5:00, as every bank)", px=14, fill=INK, anchor="ma")
NAMES = [("THE STRANDS", 1, 41.5, "lane 1: two bars at one place, one rising as", "the other sinks; walk under as they cross"),
         ("THE OVERPASS", 1, 50, "two low bars sliding past each other, one", "over the other: one hop as they cross"),
         ("THE SPINDLE", 2, 52, "lane 2: an upright beam crossing and a bar", "lifting at one place: the bar up, the beam away"),
         ("THE RUNG", 2, 45, "a gate", ""),
         ("THE ORBIT", 3, 42.5, "lane 3, the last stretch: a slow upright beam", ""),
         ("THE RING", 3, 46.5, "a gate", ""),
         ("THE LIFT", 3, 50.5, "a bar from the floor to over a head", ""),
         ("THE SCANNER", 3, 55.5, "a low bar sliding, 5 from the vault's wall", "")]
lx = BX0 + 430
yy = BY0 + 108
for (nm, lane, d, t1, t2) in NAMES:
    q = Bp(LANES[lane][1], d)
    cv.line([(q[0] + 2, q[1]), (lx - 8, yy + 9)], fill=(214, 170, 170), width=1)
    cv.text(lx, yy, nm, px=16, fill=RED, bold=True, anchor="la")
    cv.text(lx, yy + 20, t1, px=13.5, fill=SOFT, anchor="la")
    if t2:
        cv.text(lx, yy + 37, t2, px=13.5, fill=SOFT, anchor="la")
    yy += 62 if t2 else 46
# ---- the halo shell, front elevation (to scale)
ex, ey, EK = BX0 + 1010, BY0 + 400, 4.8


def E(u, y):
    return (ex + u * EK, ey - y * EK)


cv.text(ex, BY0 + 78, "the halo shell, front (to scale)", px=16, fill=INK, bold=True, anchor="ma")
cv.rect(E(-30, -2)[0], E(0, 0)[1], E(30, 0)[0], E(0, -2)[1], fill=D.WALK)
a, b = E(-22.5, 0), E(22.5, 15)
cv.rect(a[0], a[1], b[0], b[1], fill=(84, 90, 102))
for u0 in (-21.5, -14, 8, 15.5):
    a, b = E(u0, 3), E(u0 + 6, 12)
    cv.rect(a[0], a[1], b[0], b[1], fill=(96, 150, 180))
a, b = E(-2.4, 0.2), E(2.4, 9.2)
cv.rect(a[0], a[1], b[0], b[1], fill=(150, 210, 230))
a, b = E(-4.5, 10), E(4.5, 12.6)
cv.rect(a[0], a[1], b[0], b[1], fill=(16, 20, 28))
cv.text(E(0, 11.3)[0], E(0, 11.3)[1], "BANK", px=11, fill=(110, 230, 255), bold=True, anchor="mm")
a, b = E(-17, 15), E(17, 16.2)
cv.rect(a[0], a[1], b[0], b[1], fill=(214, 216, 222))
for u in (-13.5, 13.5):
    a, b = E(u - 0.6, 0), E(u + 0.6, 15)
    cv.rect(a[0], a[1], b[0], b[1], fill=(214, 216, 222))
a, b = E(-22.5, 16.2), E(22.5, 45)
cv.rect(a[0], a[1], b[0], b[1], fill=(52, 84, 110))
for u in (-22.5, -15, -7.5, 0, 7.5, 15, 22.5):
    a, b = E(u - 0.5, 16.2), E(u + 0.5, 45)
    cv.rect(a[0], a[1], b[0], b[1], fill=(30, 34, 42))
for y in (30, 45):
    a, b = E(-22.5, y - 0.6), E(22.5, y + 0.6)
    cv.rect(a[0], a[1], b[0], b[1], fill=(196, 200, 208))
for u in (-12, 12):
    a, b = E(u - 0.35, 45.6), E(u + 0.35, 50.0)
    cv.rect(a[0], a[1], b[0], b[1], fill=(196, 200, 208))
a, b = E(-20, 50.0), E(20, 51.6)
cv.rect(a[0], a[1], b[0], b[1], fill=CYAN)
cv.text(E(0, 54)[0], E(0, 54)[1], "THE HALO: one ring on four masts", px=13, fill=CYAN, bold=True, anchor="mb")
cv.text(E(26, 30)[0], E(0, 30)[1], "glass curtain", px=13, fill=SOFT, anchor="lm")
cv.text(E(26, 26.5)[0], E(0, 26.5)[1], "and fins", px=13, fill=SOFT, anchor="lm")
cv.text(E(26, 7)[0], E(0, 7)[1], "the kit's ground", px=13, fill=SOFT, anchor="lm")
cv.text(E(26, 3.5)[0], E(0, 3.5)[1], "storey, as today", px=13, fill=SOFT, anchor="lm")
LB = BUD["lean_bank"]
lines = ["The same building inside (lobby, vault door, hall, lanes, vault, clerk, desk,",
         "8 room lamps), so the course, the walker and every check fit unchanged.",
         "Out: the kit's two upper rings (~%d parts), its cornice (~%d), columns and" % (LB["kit_upper"], LB["kit_cap"]),
         "pediment (%d). In: glass curtain, fins, bands (%d), the ring + masts (%d)," % (LB["classical"], LB["halo_upper"], LB["halo_crown"]),
         "a canopy on two piers (%d). About %d parts against a standing bank's 324." % (LB["halo_front"], LB["lean"])]
for i, s in enumerate(lines):
    cv.text(BX0 + 790, BY0 + 480 + i * 21, s, px=14.2, fill=INK if i < 4 else BANKC, bold=(i == 4), anchor="la")
# ---- the two pairs over time


def tri(x):
    f = x - math.floor(x)
    return 2 * f if f < 0.5 else 2 - 2 * f


def chart(x0, y0, wpx, hpx, title, tmax, ylo, yhi, curves, bands, ylabel):
    cv.rect(x0, y0, x0 + wpx, y0 + hpx, fill=(248, 248, 244), outline=D.LINE, width=1)

    def P(t, v):
        return (x0 + t / tmax * wpx, y0 + hpx - (v - ylo) / (yhi - ylo) * hpx)
    for (v0, v1, col) in bands:
        a, b = P(0, v0), P(tmax, v1)
        cv.rect(a[0], a[1], b[0], b[1], fill=col)
    for (fn, col, wd) in curves:
        cv.line([P(tmax * i / 240, fn(tmax * i / 240)) for i in range(241)], fill=col, width=wd)
    cv.text(x0, y0 - 6, title, px=14.5, fill=INK, bold=True, anchor="lb")
    cv.text(x0 + wpx, y0 + hpx + 4, "%g s" % tmax, px=12, fill=SOFT, anchor="ra")
    cv.text(x0 - 5, y0 + hpx / 2, ylabel, px=12, fill=SOFT, anchor="rm")
    return P


s1 = [l for l in LZ if l["name"] == "THE STRANDS"]
s2 = [l for l in LZ if l["name"] == "THE OVERPASS"]


def wave(l, key0, key1):
    return lambda t: l[key0] + (l[key1] - l[key0]) * tri(t / l["period"] + l["phase"])


fa, fb = wave(s1[0], "y0", "y1"), wave(s1[1], "y0", "y1")
gx0, gy0 = BX0 + 1310, BY0 + 140
P1 = chart(gx0, gy0, 330, 120, "THE STRANDS: their heights over a turn", s1[0]["period"], 0, 12,
           [(fa, RED, 2.4), (fb, (150, 20, 20), 2.4)], [(0, 5.42, (232, 226, 214))], "y")
for i in range(240):
    t = s1[0]["period"] * i / 240
    if fa(t) > 5.42 and fb(t) > 5.42:
        a = P1(t, 0)
        cv.line([(a[0], a[1] - 2), (a[0], a[1] - 14)], fill=D.THIEF, width=1.6)
cv.text(gx0, gy0 + 140, "shaded: a standing body (5.3 tall); green: both bars over a head", px=13, fill=SOFT, anchor="la")
ga, gb = wave(s2[0], "d0", "d1"), wave(s2[1], "d0", "d1")
gy1 = gy0 + 220
chart(gx0, gy1, 330, 120, "THE OVERPASS: where each low bar is", s2[0]["period"], 45, 55, [(ga, RED, 2.4), (gb, (150, 20, 20), 2.4)], [], "d")
cv.text(gx0, gy1 + 140, "1.0 and 1.9 high: one slides over the other", px=13, fill=SOFT, anchor="la")
cv.text(gx0, gy1 + 158, "the hop that clears both: as they cross", px=13, fill=SOFT, anchor="la")
w = BANK["walker"]
nums = [("door to item (the walker)", "%.2f s (%.2f .. %.2f)" % (w["mean"], w["min"], w["max"])),
        ("the five banks", "12.59 .. 12.88 s"),
        ("tightest way through", "%.3f s (the overpass)" % w["offered"]),
        ("the five banks", "0.775 .. 1.700 s"),
        ("a new bank's checks", "%d of %d pass" % (BANK["checks"] - len(BANK["fails"]), BANK["checks"])),
        ("server", "no new rule (as every course)")]
for i, (a, b) in enumerate(nums):
    y = gy1 + 196 + i * 23
    cv.text(gx0 - 10, y, a, px=14.5, fill=SOFT, anchor="la")
    cv.text(gx0 + 180, y, b, px=14.5, fill=INK, bold=(i % 2 == 0), anchor="la")
cv.text(BX0 + 30, BY1 - 58, "Item: the CORE (a gold capsule, a cyan band: the Spire's power core). Clerk: \"helix\" (Purple and Teal Top, Black Jeans with "
        "Sneakers, Lavender Updo: IntroCast's free lists, none worn by another clerk).", px=14.5, fill=INK, anchor="la")
cv.text(BX0 + 30, BY1 - 34, "Frame (12192, 2.3, -4584) front SOUTH, +u east; mark (12192, 2.3, -4594); id \"halo\", quest bankjob_halo, BankReadyAt_halo: all new.",
        px=14.5, fill=SOFT, anchor="la")

# ===================================================================================================================
# C. THE TWO SHOPS
# ===================================================================================================================
CX0, CY0, CX1, CY1 = 1270, 1016, 2970, 1770
panel(CX0, CY0, CX1, CY1)
heading(cv, CX0 + 18, CY0 + 14, "C", "The two shops, to scale on their 50 x 50 lots",
        "street at the bottom; S1's floor form, S2's takes, S3's charge")
k = 9.0
for i, (key, moment, col) in enumerate((("robots", 0.42, SHOP1C), ("balloons", 0.18, SHOP2C))):
    res = SHOPS["sim"][key]
    ox = CX0 + 285 + i * 830
    oy = CY0 + 82 + 50.5 * k
    fl = F.FLOORS[key]
    t = res["fit"]["period"] * moment
    # the lot, Aero East's 14-wide sidewalk and a strip of the boulevard (S1's helper draws a store's own street)
    for (u0, u1, d0, d1, fill) in ((-28, 28, -18, -14, D.ROAD), (-28, 28, -14, 0, D.WALK), (-25, 25, 0, 50, D.LOT)):
        cv.rect(ox + u0 * k, oy - d0 * k, ox + u1 * k, oy - d1 * k, fill=fill)
    cv.dash([(ox - 25 * k, oy), (ox - 25 * k, oy - 50 * k), (ox + 25 * k, oy - 50 * k), (ox + 25 * k, oy)], fill=(120, 140, 110), width=1.2, on=7, off=5)
    cv.text(ox, oy + 7 * k, "Aero East's sidewalk", px=13, fill=SOFT, anchor="mm")
    D.floor_plan(cv, key, res, ox, oy, k, moments=[(t, "")], thief="careful", show_lot=False, labels=True)
    if key == "robots":
        lay = cv.layer()
        cv.rect(ox - 8.97 * k, oy - 30.62 * k, ox + 8.97 * k, oy - 19.38 * k, fill=(120, 190, 230, 46), d=ImageDraw.Draw(lay))
        cv.put(lay)
        cv.text(ox - 6.6 * k, oy - 21.0 * k, "the clean room", px=13, fill=(30, 90, 130), bold=True, anchor="lm", stroke=2, stroke_fill=WHITE)
    c, f = res["careful"], res["fit"]
    sh = res["shares"]
    tx = ox + 268
    cv.text(tx, CY0 + 88, fl["name"], px=21, fill=col, bold=True, anchor="la")
    cv.text(tx, CY0 + 116, "THE CLEAN ROOM" if key == "robots" else "THE BASKET FIELD", px=16, fill=INK, bold=True, anchor="la")
    lines = (["a room inside the room: four shelf", "walls facing in, doorways at two", "opposite corners, a corridor all", "round it to dodge him in"]
             if key == "robots" else
             ["low balloon baskets fill the floor:", "he sees over them, but every", "basket ENDS his straight charge:", "seen easily, caught seldom"])
    for j, s in enumerate(lines):
        cv.text(tx, CY0 + 140 + j * 19, s, px=14, fill=SOFT, anchor="la")
    nums = [("things", "%d, first hold %.2f s" % (res["N"], res["first_hold"])),
            ("his round", "%.1f s, %.0f studs" % (f["period"], f["length"])),
            ("careful, all N", "%.1f s (%.1f .. %.1f)" % (c["mean"], c["min"], c["max"])),
            ("quickest", "%.1f s" % res["perfect"]["mean"]),
            ("careless caught", "%d of 8 (charge)" % res["charge_caught"]),
            ("charge lands", "%.0f %% of his spots" % (100 * sh["land_share"])),
            ("dodged", "%.0f %% (%.0f %% late)" % (100 * sh["dodge_0"], 100 * sh["dodge_0.25"])),
            ("back on round", "%.1f s after a miss" % sh["worst_back"]),
            ("parts, lamps", "about %d, 3" % f["parts"])]
    for j, (a, b) in enumerate(nums):
        y = CY0 + 232 + j * 23
        cv.text(tx, y, a, px=14, fill=SOFT, anchor="la")
        cv.text(tx + 112, y, b, px=14, fill=INK, bold=True, anchor="la")
cv.text(CX0 + 30, CY1 - 30, "Gold = a thing to Steal (its prompt on the shelf's open side), numbered in the careful thief's order; green = his way; "
        "hatched = low (seen over); blue dashes = the guard's round, white squares his stops; yellow = his light at one moment.", px=14, fill=SOFT, anchor="la")

# ===================================================================================================================
# D. THE NUMBERS
# ===================================================================================================================
DX0, DY0, DX1, DY1 = 30, 1466, 1250, 2310
panel(DX0, DY0, DX1, DY1)
heading(cv, DX0 + 18, DY0 + 14, "D", "Parts and lights within 1,024 studs", "the 128 grid's densest points; caps 12,500 / 165")
hdr = ["point (x, z)", "today", "+ the three", "- the diet", "after", "lights today, after"]
cx = [DX0 + 30, DX0 + 230, DX0 + 370, DX0 + 520, DX0 + 660, DX0 + 800]
y = DY0 + 78
for x, h in zip(cx, hdr):
    cv.text(x, y, h, px=15, fill=SOFT, bold=True, anchor="la")
rows = sorted(PLAN_A["rows"], key=lambda r: -r["today"][0])[:9]
for i, r in enumerate(rows):
    y = DY0 + 106 + i * 26
    vals = ["(%d, %d)" % (r["x"], r["z"]), "{:,}".format(r["today"][0]), "+%d" % r["add"][0], "-%d" % r["take"][0], "{:,}".format(r["after"][0]),
            "%d, %d" % (r["today"][1], r["after"][1])]
    for j, (x, v) in enumerate(zip(cx, vals)):
        col = INK
        if j == 4:
            col = BAD if r["after"][0] > 12500 else GOOD
        if j == 5 and r["today"][1] > 165:
            col = BAD
        cv.text(x, y, v, px=15.5, fill=col, bold=(j in (0, 4)), anchor="la")
s = PLAN_A["summary"]
worst = max(PLAN_A["rows"], key=lambda r: r["today"][0])
y = DY0 + 106 + 9 * 26 + 12
notes = [
    ("Today the worst point is (11796, -4664): 12,561 parts, 61 over. The three as the standing kinds (324 + 98 + 98) would make it 13,042.", INK, False),
    ("THE THREE: the bank about %d (the halo shell), ROBOT WORKS about %d, BALLOON OUTFITTER about %d = +%d there (all three within reach)." % (
        LB["lean"], BUD["shop_parts"]["robots"], BUD["shop_parts"]["balloons"], worst["add"][0]), INK, False),
    ("THE DIET: 6 kit buildings to the kit's own detail cap (-%d: H17, H11, H54, H58, H16, H65; side walls plain, fronts stay) and what" % s["kit_parts"], INK, False),
    ("stands on the lots goes with each build (-%d: Lot pavings, 4 benches, 5 trees). No sidewalk, street lamp or catalogue building." % s["lot_parts"], INK, False),
    ("After: %s at (%d, %d), %d under the cap; 0 grid points over 12,400 (my margin for a peak between points)." % (
        "{:,}".format(s["most_parts"]), s["most_at"][0], s["most_at"][1], 12500 - s["most_parts"]), GOOD, True),
    ("LIGHTS: every one of the three lots is within 1,024 of all 13 points at or over 165 today, not shop 2 alone. Plan A adds no", INK, False),
    ("server light: each place's room lamps are drawn by a client only near it (the bank within 170, as its beams are; a shop", INK, False),
    ("within 300), where the grid's count is 151 at most today: 154 with them. Light rule broken at 0 points; 0 lamps out.", GOOD, True),
]
for i, (t, col, bold) in enumerate(notes):
    cv.text(DX0 + 30, y + i * 24, t, px=14.6, fill=col, bold=bold, anchor="la")
y2 = y + len(notes) * 24 + 18
cv.text(DX0 + 30, y2, "the plans", px=15, fill=SOFT, bold=True, anchor="la")
for j, hh in enumerate(["most parts", "kit caps", "lamps out", "light rule"]):
    cv.text(DX0 + 610 + j * 150, y2, hh, px=15, fill=SOFT, bold=True, anchor="la")
labels = ["0  the standing kinds, nothing taken", "A  RECOMMENDED: shop 2 in the green, client lamps", "B  shop 2 on Z5's lot with its 3 lamps",
          "C  every room lamp a server light", "D  as A with the standing bank (324)"]
for i, P in enumerate(BUD["plans"]):
    yy = y2 + 26 + i * 25
    sm = P["summary"]
    cv.text(DX0 + 30, yy, labels[i], px=15, fill=INK, bold=(i == 1), anchor="la")
    vals = ["{:,}".format(sm["most_parts"]), str(sm["kits"]), str(sm["lamps_out"]), ("broken at %d" % sm["light_rule_broken"]) if sm["light_rule_broken"] else "kept"]
    for j, v in enumerate(vals):
        col = INK
        if j == 0:
            col = BAD if sm["most_parts"] > 12500 else GOOD
        if j == 3:
            col = BAD if sm["light_rule_broken"] else GOOD
        cv.text(DX0 + 610 + j * 150, yy, v, px=15, fill=col, bold=(i == 1), anchor="la")

# ===================================================================================================================
# E. THE FARMER
# ===================================================================================================================
EX0, EY0, EX1, EY1 = 1270, 1786, 2970, 2310
panel(EX0, EY0, EX1, EY1)
heading(cv, EX0 + 18, EY0 + 14, "E", "The best farmer an hour, adversarially", "robberies are quest pay: no cash multiplier touches them")
t0 = ECON["today / perfect"]
t1 = ECON["with Halo City's three / perfect"]
c0 = ECON["today / careful"]
c1 = ECON["with Halo City's three / careful"]
h0 = ECON["halo only / perfect"]["rate"]
hdr = ["", "today", "with the three", "change"]
cx = [EX0 + 30, EX0 + 580, EX0 + 780, EX0 + 990]
y = EY0 + 78
for x, hh in zip(cx, hdr):
    cv.text(x, y, hh, px=15.5, fill=SOFT, bold=True, anchor="la")
rowsE = [("stores only (the quickest thief, any shops)", t0["stores_only"], t1["stores_only"]),
         ("stores only, the careful thief", c0["stores_only"], c1["stores_only"]),
         ("banks only", t0["banks_only"], t1["banks_only"]),
         ("banks and stores: THE BEST FARMER", t0["mixed"], t1["mixed"]),
         ("the same if a drive between cities costs 40 s", t0["mixed_drive40"], t1["mixed_drive40"]),
         ("HALO CITY ONLY (its bank and 2 shops, no drive)", None, h0)]
for i, (lab, a, b) in enumerate(rowsE):
    yy = EY0 + 106 + i * 29
    cv.text(cx[0], yy, lab, px=16, fill=INK, bold=(i in (3, 5)), anchor="la")
    cv.text(cx[1], yy, money(a) if a else "-", px=16, fill=INK, anchor="la")
    cv.text(cx[2], yy, money(b), px=16, fill=INK, bold=True, anchor="la")
    if a:
        cv.text(cx[3], yy, "%+.1f %%" % (100 * (b / a - 1)), px=16, fill=INK, anchor="la")
notesE = [
    "The game's rules, modelled: a place's wait counts from its getaway's CLEAR (bank 30:00, store 10:00); one robbery at a time; a bank's cycle",
    "about 330 s, a shop's about 137 s. With five banks the bank farmer waits (4 others x 330 s < 1,800 s); a sixth bank fills that wait: +22 %,",
    "as any sixth bank would. (The quoted $250,000, each bank twice an hour, is what the sixth makes true.) The two shops are no quicker than",
    "the five quickest standing ones: stores +0.8 %. HALO CITY ONLY: the short drive buys nothing (a drive already fits inside every getaway)",
    "and the waits bind: idle more than half the hour. Nothing to move: pay, waits, getaways and the lots stay the game's.",
]
for i, t in enumerate(notesE):
    cv.text(EX0 + 30, EY0 + 300 + i * 24, t, px=14.6, fill=INK, anchor="la")
cv.text(EX0 + 30, EY0 + 300 + len(notesE) * 24 + 12, "With every cash multiplier on (2x Cash and VIP passes x3, a timed x2, Admin Abuse's x), a free chase pays far more than any robbery;",
        px=14.6, fill=SOFT, anchor="la")
cv.text(EX0 + 30, EY0 + 300 + len(notesE) * 24 + 36, "the multiplied farmer chases, and the three change nothing for him.", px=14.6, fill=SOFT, anchor="la")

size = cv.save(OUT)
print("written", OUT, size)
