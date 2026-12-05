# tools/z5_built_plan.py (contract Z5, phase 2): reports/Z5_built_plan.png, WHAT 72_district_H.lua WILL LAY, drawn from
# the builder's own data (tools/z5_data/layout_dump.json: the layout's Z5 block as loaded, tools/z5_layout_check.luau) with
# Halo City's standing roads round it (the delivered road data, tools/z5_data/RoadNetwork_z5_B.lua.txt), and the part and
# light counts within 1,024 of the district's seven circles (tools/z5_data/budget.json, tools/z5_budget.py).
#   python -I z5_built_plan.py
import json
import math
import os
import re

from PIL import Image, ImageDraw, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
MX = os.path.normpath(os.path.join(HERE, ".."))
DATA = os.path.join(HERE, "z5_data")
D = json.load(open(os.path.join(DATA, "layout_dump.json"), encoding="utf-8"))
B = json.load(open(os.path.join(DATA, "budget.json"), encoding="utf-8"))
RN = open(os.path.join(DATA, "RoadNetwork_z5_B.lua.txt"), encoding="utf-8").read()
ODDS = open(os.path.join(DATA, "z5_odds_last.txt"), encoding="utf-8").read() if os.path.exists(os.path.join(DATA, "z5_odds_last.txt")) else ""

X0, X1, Z0, Z1 = 11380.0, 12980.0, -6260.0, -2980.0
S = 0.72
PAD = 40
PANEL = 760
W = int((X1 - X0) * S) + 2 * PAD + PANEL
H = int((Z1 - Z0) * S) + 2 * PAD + 70


def font(size, bold=False):
    for name in (("arialbd.ttf" if bold else "arial.ttf"), "calibri.ttf"):
        try:
            return ImageFont.truetype(os.path.join("C:/Windows/Fonts", name), size)
        except OSError:
            continue
    return ImageFont.load_default()


F = {k: font(v, b) for k, (v, b) in {"t": (30, True), "h": (20, True), "b": (16, False), "s": (13, False), "sb": (13, True), "l": (15, True)}.items()}


def P(x, z):
    return (PAD + (x - X0) * S, PAD + 70 + (z - Z0) * S)


img = Image.new("RGB", (W, H), (246, 245, 240))
dr = ImageDraw.Draw(img, "RGBA")

# --- Halo City round it: the standing roads of the delivered road data (thin), the beltway wider
nodes = {m.group(1): (float(m.group(2)), float(m.group(4))) for m in re.finditer(r'node\("([^"]+)", ([-\d.]+), ([-\d.]+), ([-\d.]+)\)', RN)}
mine = {c["name"] for c in D["chains"]}
for m in re.finditer(r'^\s*chain\("([^"]+)", \{ ([^}]*) \}, \{([^}]*)\}', RN, re.M):
    name, ns, opts = m.group(1), re.findall(r'"([^"]+)"', m.group(2)), m.group(3)
    if name in mine:
        continue
    pts = [nodes[n] for n in ns if n in nodes]
    if not pts or all(not (X0 - 200 < p[0] < X1 + 200 and Z0 - 200 < p[1] < Z1 + 200) for p in pts):
        continue
    hw = 66 if "highway" in opts else (52 if "width = 52" in opts else 40)
    dr.line([P(*p) for p in pts], fill=(196, 196, 200), width=max(2, int(hw * S)))

# --- the district's edge
out = D["outline"]
poly = [P(out[i], out[i + 1]) for i in range(0, len(out), 2)]
dr.line(poly + [poly[0]], fill=(214, 70, 70, 200), width=3)


def hcol(y):
    # -9 blue .. 0 grey .. +15 orange
    if y <= 0:
        t = max(0.0, min(1.0, -y / 9))
        a, b = (138, 138, 146), (52, 104, 196)
    else:
        t = max(0.0, min(1.0, y / 15))
        a, b = (138, 138, 146), (232, 138, 46)
    return tuple(int(a[k] + (b[k] - a[k]) * t) for k in range(3))


def rot(fx, fz, hw, hd, cx, cz):
    ux, uz = -fz, fx
    return [P(cx + ux * hw * s + fx * hd * t, cz + uz * hw * s + fz * hd * t) for s, t in ((-1, -1), (1, -1), (1, 1), (-1, 1))]


# --- ground things first: pavings and lots, the plaza, sidewalks, walls
for pv in D["pavings"]:
    q = pv["q"]
    dr.polygon([P(q[i], q[i + 1]) for i in range(0, 8, 2)], fill=(214, 206, 188) if pv["kind"] != "lot" else (236, 236, 236), outline=(150, 140, 120))
for r in D["walkQ"]:
    dr.polygon([P(r[0], r[1]), P(r[2], r[3]), P(r[4], r[5]), P(r[6], r[7])], fill=(206, 202, 194))
for r in D["walkP"]:
    pts = [P(r[k], r[k + 1]) for k in range(1, len(r), 3)]
    if len(pts) >= 3:
        dr.polygon(pts, fill=(206, 202, 194))
pl = D["plaza"]
c = P(pl["x"], pl["z"])
dr.ellipse([c[0] - pl["r"] * S, c[1] - pl["r"] * S, c[0] + pl["r"] * S, c[1] + pl["r"] * S], fill=(222, 222, 226), outline=(160, 160, 170))
fo = D["fountain"]
c = P(fo["x"], fo["z"])
dr.ellipse([c[0] - fo["r"] * S, c[1] - fo["r"] * S, c[0] + fo["r"] * S, c[1] + fo["r"] * S], fill=(110, 180, 220), outline=(80, 120, 160))
for pa in D["paths"]:
    dr.line([P(pa[0], pa[1]), P(pa[2], pa[3])], fill=(222, 222, 226), width=max(2, int(pa[4] * S)))

# --- the decks, coloured by height
for ch in D["chains"]:
    pts = ch["pts"]
    w = float(ch["width"])
    for a, b in zip(pts, pts[1:]):
        dx, dz = b[0] - a[0], b[2] - a[2]
        L = math.hypot(dx, dz)
        if L < 0.01:
            continue
        nx, nz = -dz / L * w / 2, dx / L * w / 2
        y = (a[1] + b[1]) / 2
        dr.polygon([P(a[0] + nx, a[2] + nz), P(b[0] + nx, b[2] + nz), P(b[0] - nx, b[2] - nz), P(a[0] - nx, a[2] - nz)], fill=hcol(y))
for wl in D["walls"]:
    dr.line([P(wl[0], wl[1]), P(wl[2], wl[3])], fill=(122, 84, 56), width=3)
# (the four bridges: the upper deck drawn again over the lower and its walls)
uppers = {b["upper"] for b in D["bridges"]}
for ch in D["chains"]:
    if ch["name"] not in uppers:
        continue
    pts = ch["pts"]
    w = float(ch["width"])
    for a, b in zip(pts, pts[1:]):
        y = (a[1] + b[1]) / 2
        if y < 12:
            continue
        dx, dz = b[0] - a[0], b[2] - a[2]
        L = math.hypot(dx, dz)
        nx, nz = -dz / L * w / 2, dx / L * w / 2
        dr.polygon([P(a[0] + nx, a[2] + nz), P(b[0] + nx, b[2] + nz), P(b[0] - nx, b[2] - nz), P(a[0] - nx, a[2] - nz)], fill=hcol(y), outline=(90, 60, 30))
for p in D["parapets"]:
    dr.line([P(p[0], p[1]), P(p[2], p[3])], fill=(60, 60, 60), width=2)

# --- THE RING (its foot line across AeroEast), the buildings, the trees, the benches
rg = D["ring"]
rm = (rg["rOut"] + rg["rIn"]) / 2
dr.line([P(rg["x"], rg["z"] - rm), P(rg["x"], rg["z"] + rm)], fill=(40, 200, 235), width=6)
for b in D["buildings"]:
    poly_b = rot(b["fx"], b["fz"], b["w"] / 2, b["d"] / 2, b["x"], b["z"])
    fill = (74, 82, 98) if b["kind"] == "Pack" else (128, 92, 168)
    dr.polygon(poly_b, fill=fill, outline=(30, 30, 36))
    fx, fz = b["fx"], b["fz"]
    f0 = P(b["x"] + fx * b["d"] / 2, b["z"] + fz * b["d"] / 2)
    dr.ellipse([f0[0] - 2.5, f0[1] - 2.5, f0[0] + 2.5, f0[1] + 2.5], fill=(255, 214, 90))
for lt in D["lots"]:
    q = lt["q"]
    pts = [P(q[i], q[i + 1]) for i in range(0, 8, 2)]
    dr.polygon(pts, outline=(30, 30, 30))
    cx = sum(p[0] for p in pts) / 4
    cy = sum(p[1] for p in pts) / 4
    label = "bank lot" if lt["id"] == "bank" else "shop lot"
    tw = dr.textlength(label, font=F["s"])
    dr.text((cx - tw / 2, cy - 7), label, fill=(30, 30, 30), font=F["s"])
for t in D["trees"]:
    c = P(t[0], t[1])
    dr.ellipse([c[0] - 3.2, c[1] - 3.2, c[0] + 3.2, c[1] + 3.2], fill=(70, 140, 70))
for bn in D["benches"]:
    c = P(bn[0], bn[1])
    dr.rectangle([c[0] - 1.5, c[1] - 1.5, c[0] + 1.5, c[1] + 1.5], fill=(124, 92, 64))

# --- names
def label(x, z, text, fnt, col=(20, 20, 20), box=True):
    c = P(x, z)
    tw = dr.textlength(text, font=fnt)
    if box:
        dr.rectangle([c[0] - tw / 2 - 4, c[1] - 10, c[0] + tw / 2 + 4, c[1] + 10], fill=(255, 255, 255, 215))
    dr.text((c[0] - tw / 2, c[1] - 9), text, fill=col, font=fnt)


for br in D["bridges"]:
    label(br["x"] + 95, br["z"], "%s  %.0f clear" % (br["name"], br["clear"]), F["sb"])
for name, x, z in (("CYAN WAY", 12560, -5020), ("CYAN WAY", 12560, -4080), ("MAGENTA WAY", 11880, -5080), ("MAGENTA WAY", 11880, -4010)):
    label(x, z, name, F["l"], col=(30, 30, 30))
label(12288, -4640 - 40, "HALO GREEN", F["l"])
label(12288, -4470 + 30, "THE RING", F["sb"], col=(10, 120, 150))
label(11700, -4544 - 32, "Aero East", F["sb"])
label(12780, -4544 - 32, "Aero East", F["sb"])
for key, txt in (("FN", "north fork"), ("FS", "south fork")):
    j = D["junctions"][key]
    label(j["x"] - 10, j["z"] + (40 if key == "FN" else -40), txt, F["s"])
label(11478, -5670 - 30, "the gate (52)", F["s"])
label(11478, -3418 + 30, "the gate (52)", F["s"])

# --- the seven circles (1,024): their centres, an arc where it crosses the view, the numbers
for cr in B["circles"]:
    c = P(cr["x"], cr["z"])
    r = 1024 * S
    dr.ellipse([c[0] - r, c[1] - r, c[0] + r, c[1] + r], outline=(214, 70, 70, 70), width=1)
    dr.ellipse([c[0] - 6, c[1] - 6, c[0] + 6, c[1] + 6], outline=(214, 70, 70), width=3)

# --- the title and the panel
dr.rectangle([0, 0, W, 62], fill=(34, 36, 44))
dr.text((PAD, 14), "DOUBLE HELIX (Halo City's east side), as 72_district_H.lua will lay it", fill=(255, 255, 255), font=F["t"])
px = W - PANEL + 10
y = 90


def line_(text, fnt=F["b"], col=(25, 25, 25), dy=None):
    global y
    dr.text((px, y), text, fill=col, font=fnt)
    y += dy if dy else int(fnt.size * 1.45)


line_("Within 1,024 studs of each circle", F["h"])
line_("parts / lights: today  ->  after the build", F["s"], (90, 90, 90))
for cr in B["circles"]:
    a = cr["after"]
    line_("%-15s %5d / %3d  ->  %6d / %3d" % (cr["name"], cr["today"][0], cr["today"][1], a[0], a[1]), F["b"])
w0 = B["totals"]["worst"]
line_("the most: %s parts (cap 12,500), %s lights (cap 165)" % ("{:,}".format(w0[0]), w0[1]), F["sb"], (150, 40, 40))
line_("(today's numbers: the planning session's measure; the core's", F["s"], (90, 90, 90), 17)
line_("Spire circle is over the light cap today: not the district's)", F["s"], (90, 90, 90))
y += 8
tot = B["totals"]
line_("What it lays", F["h"])
kinds = tot["kinds"]
for k, lab in (("road deck", "road decks"), ("street lamp", "street lamps (the only lights)"), ("sidewalk", "sidewalks"), ("retaining wall", "retaining walls"),
               ("building Pack", "catalogue buildings (37)"), ("building Kit", "city-kit buildings, look halo (37)"), ("tree", "trees (96)"),
               ("bench", "benches (20)"), ("parapet", "bridge parapets"), ("THE RING", "THE RING"), ("plaza, paths, fountain", "plaza, paths, fountain")):
    if k in kinds:
        p_, l_ = kinds[k]
        line_("%-34s %5d parts%s" % (lab, p_, ("  %d lights" % l_) if l_ else ""), F["s"], dy=19)
line_("in all %s parts, %d lights" % ("{:,}".format(tot["parts"]), tot["lights"]), F["sb"])
y += 8
line_("The streets", F["h"])
studs = on_grade = either = 0.0
for ch in D["chains"]:
    pts = ch["pts"]

    def turn(k):
        if k <= 0 or k >= len(pts) - 1:
            return 0.0
        u = (pts[k][0] - pts[k - 1][0], pts[k][2] - pts[k - 1][2])
        v = (pts[k + 1][0] - pts[k][0], pts[k + 1][2] - pts[k][2])
        return abs(math.degrees(math.atan2(u[0] * v[1] - u[1] * v[0], u[0] * v[0] + u[1] * v[1])))
    for i in range(len(pts) - 1):
        a, b = pts[i], pts[i + 1]
        L = math.hypot(b[0] - a[0], b[2] - a[2])
        studs += L
        gr = abs(b[1] - a[1]) / L >= 0.01 if L > 0 else False
        on_grade += L if gr else 0
        either += L if (gr or max(turn(i), turn(i + 1)) >= 1.0) else 0
line_("%s studs of street: %.0f %% on a grade (1 %% or more)," % ("{:,.0f}".format(studs), 100 * on_grade / studs), F["b"])
line_("%.0f %% on a grade or a curve" % (100 * either / studs), F["b"])
line_("heights -9 .. +15; the steepest chord 5.85 %", F["b"])
for txt, col in (("deck at -9", hcol(-9)), ("deck at 0", hcol(0)), ("deck at +15", hcol(15))):
    dr.rectangle([px, y + 2, px + 34, y + 16], fill=col)
    dr.text((px + 44, y), txt, fill=(25, 25, 25), font=F["s"])
    y += 20
for txt, col in (("sidewalk", (206, 202, 194)), ("court / plaza paving", (214, 206, 188)), ("bank / shop lot (a plain square)", (236, 236, 236)),
                 ("retaining wall", (122, 84, 56)), ("catalogue building (door: yellow)", (74, 82, 98)), ("city-kit building", (128, 92, 168)),
                 ("tree", (70, 140, 70)), ("THE RING (its foot line)", (40, 200, 235)), ("Halo City that stays", (196, 196, 200)),
                 ("the district's edge", (214, 70, 70))):
    dr.rectangle([px, y + 2, px + 34, y + 16], fill=col)
    dr.text((px + 44, y), txt, fill=(25, 25, 25), font=F["s"])
    y += 20
y += 8
line_("AI traffic (the game's planner, 30 seeds)", F["h"])
rows = [r for r in ODDS.split("\n") if r.startswith("| ") and not r.startswith("| network") and not r.startswith("|---")]
for r in rows:
    cells = [c_.strip() for c_ in r.strip("|").split("|")]
    if len(cells) >= 5:
        line_("%s: every tour %s / %s, on attempt 1 %s" % (cells[0].replace("DOUBLE HELIX, ", ""), cells[2], cells[1], cells[3]), F["s"], dy=19)
line_("Delivered: set B (Cyan Way and Aero East carry cars;", F["s"], (90, 90, 90), 17)
line_("Magenta Way none). The rungs and lanes never do.", F["s"], (90, 90, 90))
img.save(os.path.join(MX, "reports", "Z5_built_plan.png"))
print("reports/Z5_built_plan.png %dx%d" % (W, H))
