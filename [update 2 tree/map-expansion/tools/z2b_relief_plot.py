r"""tools/z2b_relief_plot.py (contract Z2b, relief revision 2026-11-23, contracts/G1_relief_rule.md): reports/Z2b_relief.png:
the plan coloured by the ground's height (the layout's own W.height, tools/z2b_data/z2b_ground.json) with contour lines
every 2 studs, the decks in their streets' height, the retaining walls, the buildings' footprints and the pieces named;
four street profiles (length against height, the junctions ticked; no over / under crossing in Starburst); one
cross-section through the district (z -4,840, AvWest to AvEast) with a car for scale.
    python -I tools/z2b_relief_plot.py
"""
import json
import math
import os
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import z2b_gen as G  # noqa: E402
import z2b_blocks as B  # noqa: E402
import z2b_relief as RL  # noqa: E402
from z2b_geom import deck_quads  # noqa: E402

OUT = os.path.join(os.path.dirname(HERE), "reports", "Z2b_relief.png")
GJ = json.load(open(os.path.join(G.DATA, "z2b_ground.json")))
FILL = json.load(open(os.path.join(G.DATA, "z2b_fill.json")))
FONT = "C:/Windows/Fonts/arial.ttf"
FONTB = "C:/Windows/Fonts/arialbd.ttf"


def font(sz, bold=False):
    try:
        return ImageFont.truetype(FONTB if bold else FONT, sz)
    except OSError:
        return ImageFont.load_default()


LO, HI = -13.0, 17.0


def ramp(h):
    """the height's colour: deep blue-teal (low) through sand to terracotta-brown (high)"""
    t = max(0.0, min(1.0, (h - LO) / (HI - LO)))
    stops = [(0.0, (40, 86, 128)), (0.25, (88, 150, 160)), (0.43, (226, 222, 196)), (0.6, (230, 200, 140)), (0.8, (206, 140, 86)), (1.0, (140, 72, 52))]
    for k in range(len(stops) - 1):
        a, ca = stops[k]
        b, cb = stops[k + 1]
        if a <= t <= b:
            u = (t - a) / (b - a)
            return tuple(int(ca[i] + (cb[i] - ca[i]) * u) for i in range(3))
    return stops[-1][1]


# ------------------------------------------------------------------------------------------------------------- the plan
X0, Z0 = GJ["x0"], GJ["z0"]
SC = 1.0  # (px per stud)
H = np.array(GJ["h"], dtype=float)
nz, nx = H.shape
PW, PH = int((nx - 1) * GJ["step"] * SC), int((nz - 1) * GJ["step"] * SC)
TOPM = 90
W_ = PW + 2 * 60 + 300
img = Image.new("RGB", (W_, TOPM + PH + 60 + 4 * 250 + 420 + 40), (250, 248, 242))
dr = ImageDraw.Draw(img)
OX, OY = 60, TOPM


def P(x, z):
    return (OX + (x - X0) * SC, OY + (z - Z0) * SC)


# the ground, pixel by pixel from the grid (bilinear)
xs = np.linspace(0, nx - 1, PW)
zs = np.linspace(0, nz - 1, PH)
xi = np.clip(np.floor(xs).astype(int), 0, nx - 2)
zi = np.clip(np.floor(zs).astype(int), 0, nz - 2)
fx = xs - xi
fz = zs - zi
Hp = (H[zi][:, xi] * (1 - fx)[None, :] * (1 - fz)[:, None] + H[zi][:, xi + 1] * fx[None, :] * (1 - fz)[:, None]
      + H[zi + 1][:, xi] * (1 - fx)[None, :] * fz[:, None] + H[zi + 1][:, xi + 1] * fx[None, :] * fz[:, None])
lut = np.array([ramp(LO + (HI - LO) * k / 255) for k in range(256)], dtype=np.uint8)
idx = np.clip(((Hp - LO) / (HI - LO) * 255).astype(int), 0, 255)
rgb = lut[idx]
# contour lines every 2 studs (darker where the 2-stud band changes)
band = np.floor(Hp / 2.0)
edge = np.zeros_like(band, dtype=bool)
edge[:, 1:] |= band[:, 1:] != band[:, :-1]
edge[1:, :] |= band[1:, :] != band[:-1, :]
rgb[edge] = (rgb[edge] * 0.55).astype(np.uint8)
img.paste(Image.fromarray(rgb, "RGB"), (OX, OY))
# the decks in their street's height (each quad its mean), outlined
for c in G.CH:
    if c.get("again"):
        continue
    ys = [p[1] for p in c["pts"]]
    for i, q in enumerate(deck_quads(c)):
        y = (ys[min(i, len(ys) - 1)] + ys[min(i + 1, len(ys) - 1)]) / 2 + 0.4
        col = ramp(y)
        col = tuple(int(v * 0.8) for v in col)
        dr.polygon([P(*p) for p in q], fill=col)
for c in G.CH:
    if c.get("again"):
        continue
    for side in (1, -1):
        from z2b_geom import deck_edge
        pl = deck_edge(c, side)
        dr.line([P(*p) for p in pl], fill=(60, 52, 44), width=1)
# the retaining walls
for w in RL.WALLS:
    dr.line([P(w[1], w[2]), P(w[3], w[4])], fill=(36, 30, 26), width=4)
# the buildings' footprints
for b in FILL["buildings"]:
    dr.polygon([P(*p) for p in b["rect"]], outline=(70, 70, 76), fill=None)
# the Mound, the Pit's ramp
m = RL.MOUND
cx, cz = P(*m["c"])
for r_, wdt in ((m["r"], 3), (m["rOut"], 2)):
    dr.ellipse([cx - r_ * SC, cz - r_ * SC, cx + r_ * SC, cz + r_ * SC], outline=(36, 30, 26), width=wdt)
th = RL.PIT_DIR
nr = (-th[1], th[0])
r0, r1 = RL.PIT_PTS[0][0], RL.PIT_PTS[-1][0]
hw = RL.PIT["w"] / 2
pq = [(G.O[0] + th[0] * r + nr[0] * k * hw, G.O[1] + th[1] * r + nr[1] * k * hw) for r, k in ((r0, -1), (r0, 1), (r1, 1), (r1, -1))]
dr.polygon([P(*p) for p in pq], outline=(36, 30, 26), width=3)
# the seams
dr.rectangle([P(-300, -5480), P(1300, -4200)], outline=(200, 40, 40), width=2)
# the pieces named
fL = font(26, True)
fS = font(17)


def label(x, z, text, sub=None):
    px, pz = P(x, z)
    tw = dr.textlength(text, font=fL)
    dr.rectangle([px - tw / 2 - 6, pz - 16, px + tw / 2 + 6, pz + 14 + (20 if sub else 0)], fill=(255, 255, 255))
    dr.text((px - tw / 2, pz - 15), text, fill=(20, 20, 20), font=fL)
    if sub:
        sw = dr.textlength(sub, font=fS)
        dr.text((px - sw / 2, pz + 13), sub, fill=(40, 40, 40), font=fS)


crest = [c for c in G.CH if c["name"] == "JStarFeedE"][0]["pts"][0][1]
label(1010, -4975, "THE CREST", "the Golden Ring at %.1f" % crest)
label(10, -4930, "THE WASH", "the ground down to -10")
label(150, -5120, "THE CAUSEWAY", "the Crown Ring level at 0")
label(205, -4900, "THE PIT", "a car park at -8, its ramp")
label(400, -4985, "THE MOUND", "the Lucky Star's plaza +6")
k = RL.KICKER
label(k["crest"][0] - 30, k["crest"][1] - 60, "THE KICKER", "a crest that lifts a fast car")
wl = [c for c in G.CH if c["name"] == "JStarLaneSW"][0]["pts"][-1]
label(wl[0] + 20, wl[2] + 55, "THE WELL", "a sunken court at -12")
# the title, the scale bar, the legend
dr.text((OX, 18), "STARBURST'S RELIEF (contract Z2b, revised for G1): the ground the layout writes, coloured by height, contour lines every 2 studs",
        fill=(20, 20, 20), font=font(30, True))
dr.text((OX, 56), "decks in their street's height, outlined; retaining walls black; building footprints grey; red: the seams (the standing streets, level at 0); north up",
        fill=(60, 60, 60), font=font(19))
sx, sy = OX + 20, OY + PH - 40
dr.rectangle([sx - 8, sy - 30, sx + 220, sy + 18], fill=(255, 255, 255))
dr.line([(sx, sy), (sx + 200 * SC, sy)], fill=(20, 20, 20), width=5)
for t in range(0, 201, 50):
    dr.line([(sx + t * SC, sy - 7), (sx + t * SC, sy + 7)], fill=(20, 20, 20), width=2)
dr.text((sx, sy - 28), "200 studs", fill=(20, 20, 20), font=font(18, True))
lx, ly = OX + PW + 40, OY + 40
dr.text((lx, ly - 30), "height (studs)", fill=(20, 20, 20), font=font(20, True))
for k2 in range(0, 301):
    hh = HI - (HI - LO) * k2 / 300
    dr.line([(lx, ly + k2 * 2), (lx + 40, ly + k2 * 2)], fill=ramp(hh))
for hh in range(-12, 18, 4):
    yy = ly + (HI - hh) / (HI - LO) * 600
    dr.line([(lx + 40, yy), (lx + 52, yy)], fill=(20, 20, 20), width=2)
    dr.text((lx + 58, yy - 11), "%+d" % hh, fill=(20, 20, 20), font=font(18))


# ------------------------------------------------------------------------------------------------------------- profiles
def chain_profile(names):
    """a line of chains (name, reversed?) end to end: (s, y) and the junctions' s"""
    pts, s, ticks = [], 0.0, []
    users = {}
    for c in G.CH:
        for n in c["nodes"]:
            users.setdefault(n, set()).add(c["name"])
    for nm, rv in names:
        c = [x for x in G.CH if x["name"] == nm][0]
        pp = list(reversed(c["pts"])) if rv else list(c["pts"])
        nn = list(reversed(c["nodes"])) if rv else list(c["nodes"])
        for i, p in enumerate(pp):
            if pts and i == 0:
                continue
            if pts:
                s += math.hypot(p[0] - pts[-1][2], p[2] - pts[-1][3])
            pts.append((s, p[1], p[0], p[2]))
            if len(users.get(nn[i], ())) > 2 or (len(users.get(nn[i], ())) == 2 and 0 < i < len(nn) - 1):
                ticks.append(s)
    return [(q[0], q[1]) for q in pts], ticks


def draw_profile(y0, title, prof, ticks, note):
    x0, x1 = OX + 60, W_ - 80
    h = 160
    s_max = max(q[0] for q in prof)
    yl, yh = -14.0, 18.0

    def Q(s, y):
        return (x0 + (x1 - x0) * s / s_max, y0 + 40 + h - (y - yl) / (yh - yl) * h)
    dr.text((OX, y0), title, fill=(20, 20, 20), font=font(22, True))
    dr.text((OX + dr.textlength(title, font=font(22, True)) + 16, y0 + 3), note, fill=(70, 70, 70), font=font(17))
    for yy in range(-12, 17, 4):
        a, b2 = Q(0, yy), Q(s_max, yy)
        dr.line([a, b2], fill=(220, 216, 206), width=1)
        dr.text((x0 - 44, a[1] - 9), "%+d" % yy, fill=(90, 90, 90), font=font(15))
    zero_a, zero_b = Q(0, 0), Q(s_max, 0)
    dr.line([zero_a, zero_b], fill=(170, 160, 140), width=2)
    for t in ticks:
        a, b2 = Q(t, yl), Q(t, yh)
        dr.line([a, b2], fill=(200, 120, 120), width=1)
    dr.line([Q(s, y + 0.4) for s, y in prof], fill=(30, 30, 30), width=4)
    for k2 in range(0, int(s_max) + 1, 500):
        a = Q(k2, yl)
        dr.text((a[0] - 10, a[1] + 4), "%d" % k2, fill=(90, 90, 90), font=font(15))


Y1 = OY + PH + 60
prof, ticks = chain_profile([("JStarOutEa", False), ("JStarOutEmid", False), ("JStarOutEb", True), ("JStarOutWb", False), ("JStarOutWmid", False), ("JStarOutWa", True)])
draw_profile(Y1, "THE GOLDEN RING", prof, ticks, "clockwise from the Strip north (s 0) through the crest at Spade Street's T, the Strip south, the wash; red: its junctions (vertical x5)")
prof, ticks = chain_profile([("JStarIn0a", False), ("JStarIn0b", True), ("JStarIn1a", False), ("JStarIn1b", True), ("JStarIn2a", False), ("JStarIn2b", True),
                             ("JStarIn3a", False), ("JStarIn3b", True), ("JStarIn4a", False), ("JStarIn4b", True), ("JStarIn5a", False), ("JStarIn5b", True)])
draw_profile(Y1 + 250, "THE CROWN RING", prof, ticks, "clockwise from the Strip north: over the crest's flank east, THE CAUSEWAY level at 0 west")
prof, ticks = chain_profile([("JStarFeedW", True), ("JStarRaySWb", False), ("JStarRaySWa", True), ("JStarRayNEa", False), ("JStarRayNEb", True), ("JStarFeedE", False)])
draw_profile(Y1 + 500, "THE WAY ACROSS (AI traffic, set A)", prof, ticks,
             "AvWest - Club Street - the rim - Queen Avenue - the circus - Ace Avenue - the rim - Spade Street - AvEast (the circus itself not drawn)")
prof, ticks = chain_profile([("JStarLaneNW", False)])
prof2, ticks2 = chain_profile([("JStarLaneSW", False)])
draw_profile(Y1 + 750, "CHIP LANE (THE KICKER) and TOKEN LANE (THE WELL)", prof, ticks, "from the rim: Chip Lane over its crest (black), Token Lane down to its court (grey)")
x0p, x1p = OX + 60, W_ - 80
s2 = max(q[0] for q in prof)
dr.line([(x0p + (x1p - x0p) * s / s2, Y1 + 750 + 40 + 160 - (y + 0.4 + 14) / 32 * 160) for s, y in prof2], fill=(150, 150, 150), width=4)
dr.text((OX, Y1 + 1000 - 12), "No street passes over or under another in Starburst: every crossing is a junction at one level (each road level across its box).",
        fill=(40, 40, 40), font=font(18))

# ------------------------------------------------------------------------------------------------------------- the cross-section
YS = Y1 + 1030
dr.text((OX, YS), "A CROSS-SECTION ON z -4,840 (AvWest to AvEast), vertical x3, with a car (14.6 x 4) for scale", fill=(20, 20, 20), font=font(22, True))
xa, xb = -320, 1320
y_lo, y_hi = -16.0, 22.0
x0p, x1p = OX + 20, W_ - 40
hgt = 300


def S(x, y):
    return (x0p + (x - xa) / (xb - xa) * (x1p - x0p), YS + 40 + hgt - (y - y_lo) / (y_hi - y_lo) * hgt)


line = []
for k2 in range(0, int((xb - xa) / 2) + 1):
    x = xa + 2 * k2
    i = (x - X0) / GJ["step"]
    z = -4840
    kz = (z - Z0) / GJ["step"]
    i0, k0 = int(i), int(kz)
    u = i - i0
    h_ = H[k0][i0] * (1 - u) + H[k0][min(i0 + 1, nx - 1)] * u
    line.append((x, h_))
dr.polygon([S(xa, y_lo)] + [S(x, y) for x, y in line] + [S(xb, y_lo)], fill=(214, 196, 160))
dr.line([S(x, y) for x, y in line], fill=(90, 70, 50), width=2)
# the decks cut by the line (their tops), the walls cut by it
for c in G.CH:
    if c.get("again"):
        continue
    p = c["pts"]
    for i in range(len(p) - 1):
        a, b2 = p[i], p[i + 1]
        if (a[2] + 4840) * (b2[2] + 4840) <= 0 and abs(b2[2] - a[2]) > 1e-6:
            t = (-4840 - a[2]) / (b2[2] - a[2])
            x = a[0] + (b2[0] - a[0]) * t
            y = a[1] + (b2[1] - a[1]) * t + 0.4
            # (the deck's width along the line)
            dx, dz = b2[0] - a[0], b2[2] - a[2]
            ang = abs(dz) / math.hypot(dx, dz)
            half = c["width"] / 2 / max(0.2, ang)
            dr.rectangle([S(x - half, y)[0], S(x - half, y)[1], S(x + half, y - 2)[0], S(x + half, y - 2)[1]], fill=(56, 56, 60))
        elif abs(a[2] + 4840) < 1e-6 and abs(b2[2] + 4840) < 1e-6:
            dr.rectangle([S(min(a[0], b2[0]), max(a[1], b2[1]) + 0.4)[0], S(0, max(a[1], b2[1]) + 0.4)[1],
                          S(max(a[0], b2[0]), 0)[0], S(0, min(a[1], b2[1]) - 1.6)[1]], fill=(56, 56, 60))
for w in RL.WALLS:
    if (w[2] + 4840) * (w[4] + 4840) <= 0 and abs(w[4] - w[2]) > 1e-6:
        t = (-4840 - w[2]) / (w[4] - w[2])
        x = w[1] + (w[3] - w[1]) * t
        dr.rectangle([S(x - 2.5, max(w[7], w[8]))[0], S(0, max(w[7], w[8]))[1], S(x + 2.5, 0)[0], S(0, min(w[5], w[6]))[1]], fill=(36, 30, 26))
# the car, on Spade Street's climb
cx_ = 1050
cy_ = [y for x, y in line if abs(x - cx_) < 1.01][0] + 1.4 + 0.4
dr.rectangle([S(cx_ - 7.3, cy_ + 4)[0], S(0, cy_ + 4)[1], S(cx_ + 7.3, 0)[0], S(0, cy_)[1]], fill=(200, 30, 30))
dr.text((S(cx_, cy_ + 6)[0] - 20, S(cx_, cy_ + 6)[1] - 24), "a car", fill=(200, 30, 30), font=font(17, True))
for xx, name in ((-300, "AvWest"), (-100, "the rim (Club Street's T)"), (80, "the Crown Ring (the causeway)"), (400, "the circus' island: THE MOUND"),
                 (720, "the Crown Ring"), (900, "the rim: THE CREST"), (1150, "Spade Street x the hooks"), (1300, "AvEast")):
    a = S(xx, y_hi)
    dr.line([(a[0], a[1] + 30), S(xx, y_lo)], fill=(200, 190, 170), width=1)
    dr.text((a[0] - dr.textlength(name, font=font(15)) / 2, a[1] + 8), name, fill=(60, 60, 60), font=font(15))
for yy in (-10, 0, 10, 20):
    a = S(xa, yy)
    dr.text((a[0] - 4, a[1] - 9), "%+d" % yy, fill=(90, 90, 90), font=font(14))
img.save(OUT)
print(OUT, img.size)
