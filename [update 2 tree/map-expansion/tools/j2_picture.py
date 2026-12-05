# j2_picture.py (J2, 2026-11-24): reports/J2_jumps.png: Halo City's two pieces before and after, each in plan (from the
# dump: stage_readback/J2_*) and in section along the car's line with flight arcs (reports/J2_before.json: as they stand;
# reports/J2_flights.json: over what 82 lays, from reports/J2_built_specs.json).
#   python -I tools/j2_picture.py   (after j2_before.py, j2_built.luau, j2_flights.py)
import os, sys, json, math
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from PIL import Image, ImageDraw, ImageFont
import j2_data as J
import f5_geom as g

MX = J.MX
FD = r"C:\Windows\Fonts\\"
f_title = ImageFont.truetype(FD + "arialbd.ttf", 38)
f_head = ImageFont.truetype(FD + "arialbd.ttf", 27)
f_sub = ImageFont.truetype(FD + "arialbd.ttf", 20)
f_txt = ImageFont.truetype(FD + "arial.ttf", 18)
f_small = ImageFont.truetype(FD + "arial.ttf", 15)
BEFORE = json.load(open(os.path.join(MX, "reports", "J2_before.json"), encoding="utf-8"))
AFTER = json.load(open(os.path.join(MX, "reports", "J2_flights.json"), encoding="utf-8"))
BUILT = json.load(open(os.path.join(MX, "reports", "J2_built_specs.json"), encoding="utf-8"))

INK = (30, 32, 36)
GREY = (110, 112, 118)
RED = (214, 52, 44)
GREEN = (26, 150, 70)
ORANGE = (240, 140, 30)
BLUE = (40, 110, 220)
MATC = {"Grass": (168, 196, 140), "Pavement": (190, 190, 190), "Ground": (180, 160, 120), "Water": (130, 170, 220), "Concrete": (205, 205, 205),
        "Sand": (230, 214, 160), "Asphalt": (110, 110, 110), "Rock": (150, 140, 130), "Mud": (140, 120, 90)}

W, H = 1900, 2280
img = Image.new("RGB", (W, H), (250, 250, 248))
d = ImageDraw.Draw(img)


def text(xy, s, f=f_txt, fill=INK, anchor="la"):
    d.text(xy, s, font=f, fill=fill, anchor=anchor)


def plan(box, piece, own, extra, line, flights, title, centre, R, landing_ticks=None):
    """a plan of a square of half side R round `centre` into the pixel box (x0, y0, size)"""
    global d
    X0, Y0, size = box
    x0, y0 = 0, 0
    sub = Image.new("RGB", (size + 1, size + 1), (250, 250, 248))
    main_d = d
    d = ImageDraw.Draw(sub)
    S = size / (2 * R)
    head, parts, grid = J.load(piece)
    G = J.Grid(grid)
    cx, cz = centre

    def P(x, z):
        return (x0 + (x - (cx - R)) * S, y0 + (z - (cz - R)) * S)
    for (i, j), t in G.T.items():
        x = G.x0 + i * G.G
        z = G.z0 + j * G.G
        if abs(x - cx) > R + 6 or abs(z - cz) > R + 6:
            continue
        top, nm, mat = G.H[(i, j)]
        col = MATC.get(mat, (200, 200, 200))
        k = max(0.6, min(1.25, 1 + t / 60))
        col = tuple(int(min(255, c * k)) for c in col)
        a = P(x - 5, z - 5)
        b = P(x + 5, z + 5)
        q0, q1 = (max(a[0], x0), max(a[1], y0)), (min(b[0], x0 + size), min(b[1], y0 + size))
        if q1[0] >= q0[0] and q1[1] >= q0[1]:
            d.rectangle([q0[0], q0[1], q1[0], q1[1]], fill=col)
    layers = []
    for p in parts:
        if p["tr"] >= 0.99:
            continue
        fp, ylo, yhi = J.footprint(p)
        if len(fp) < 3:
            continue
        path = p["path"]
        if ".Roads." in path and p["n"] == "Deck":
            layers.append((0, fp, (70, 70, 76), None))
        elif "Sidewalk" in path or "Paving" in path:
            layers.append((1, fp, (222, 212, 180), (160, 150, 120)))
        elif "Buildings" in path:
            layers.append((2, fp, None, (150, 60, 60)))
        elif J.is_tree_trunk(p):
            c = (p["cf"][0], p["cf"][2])
            layers.append((3, [(c[0] - 3, c[1] - 3), (c[0] + 3, c[1] - 3), (c[0] + 3, c[1] + 3), (c[0] - 3, c[1] + 3)], (60, 120, 60), None))
        elif ".Roads." in path:
            continue
        elif p["cc"]:
            layers.append((3, fp, None, (90, 90, 160)))
    layers.sort(key=lambda q: q[0])
    d.rectangle([x0, y0, x0 + size, y0 + size], outline=GREY)
    clip = Image.new("RGB", (W, H))
    for _, fp, fill, outl in layers:
        pts = [P(*q) for q in fp]
        if all(px < x0 or px > x0 + size or py < y0 or py > y0 + size for (px, py) in pts):
            continue
        d.polygon(pts, fill=fill, outline=outl)
    for p in own:
        fp, ylo, yhi = J.footprint(p)
        col = ORANGE if p.get("new") else (RED if p.get("old") else (235, 120, 60))
        if p["n"] in ("Foliage",):
            continue
        d.polygon([P(*q) for q in fp], outline=INK, fill=col)
    # the flight line and the touchdowns
    a = line.at(-80)
    b = line.at(R * 1.1)
    d.line([P(*a), P(*b)], fill=BLUE, width=2)
    if landing_ticks:
        for (s, col) in landing_ticks:
            q = line.at(s)
            pp = P(*q)
            d.ellipse([pp[0] - 4, pp[1] - 4, pp[0] + 4, pp[1] + 4], fill=col, outline=INK)
    d.rectangle([x0, y0, x0 + size, y0 + size], outline=GREY)
    # north arrow and scale
    d.line([x0 + size - 30, y0 + 50, x0 + size - 30, y0 + 15], fill=INK, width=3)
    d.polygon([(x0 + size - 36, y0 + 24), (x0 + size - 24, y0 + 24), (x0 + size - 30, y0 + 12)], fill=INK)
    text((x0 + size - 30, y0 + 54), "N", f_small, anchor="ma")
    sb = 100 * S
    d.line([x0 + 12, y0 + size - 16, x0 + 12 + sb, y0 + size - 16], fill=INK, width=4)
    text((x0 + 12, y0 + size - 40), "100 studs", f_small)
    d = main_d
    img.paste(sub, (X0, Y0))
    text((X0, Y0 - 28), title, f_sub)
    return lambda x, z: (P(x, z)[0] + X0, P(x, z)[1] + Y0)


def section(box, smin, smax, hmin, hmax, ground, solids, arcs, title, notes=()):
    """a side view along the line: s across, height up (true scale x vertical exaggeration `ve`)"""
    x0, y0, w, h = box
    sx = w / (smax - smin)
    sy = h / (hmax - hmin)

    def P(s, y):
        return (x0 + (s - smin) * sx, y0 + h - (y - hmin) * sy)
    d.rectangle([x0, y0, x0 + w, y0 + h], fill=(240, 244, 250), outline=GREY)
    # ground
    pts = [P(smin, hmin)]
    s = smin
    while s <= smax:
        gy = ground(s)
        pts.append(P(s, gy if gy is not None else hmin))
        s += 2
    pts.append(P(smax, hmin))
    d.polygon(pts, fill=(170, 196, 140))
    # solids on the line (intervals)
    for (s0, s1, y0s, y1s, col, name) in solids:
        a = P(max(s0, smin), min(y1s, hmax))
        b = P(min(s1, smax), max(y0s, hmin))
        if b[0] > a[0] and b[1] > a[1]:
            d.rectangle([a[0], a[1], b[0], b[1]], fill=col, outline=INK)
    for (path, col, label, dash) in arcs:
        q = [P(a, b) for (a, b) in path if smin <= a <= smax]
        if len(q) >= 2:
            if dash:
                for i in range(0, len(q) - 1, 2):
                    d.line([q[i], q[i + 1]], fill=col, width=3)
            else:
                d.line(q, fill=col, width=3)
            end = q[-1]
            d.ellipse([end[0] - 5, end[1] - 5, end[0] + 5, end[1] + 5], fill=col, outline=INK)
    # axes
    for s in range(int(math.ceil(smin / 50.0) * 50), int(smax) + 1, 50):
        p = P(s, hmin)
        d.line([p[0], p[1], p[0], p[1] + 6], fill=INK)
        text((p[0], p[1] + 8), str(s), f_small, anchor="ma")
    for yv in range(int(math.ceil(hmin / 10.0) * 10), int(hmax) + 1, 10):
        p = P(smin, yv)
        d.line([p[0] - 6, p[1], p[0], p[1]], fill=INK)
        text((p[0] - 8, p[1]), str(yv), f_small, anchor="rm")
    text((x0, y0 - 26), title, f_sub)
    yy = y0 + 8
    for n in notes:
        text((x0 + 10, yy), n[0], f_small, fill=n[1])
        yy += 19


def solids_on_line(sol_rows, line, smin, smax, lats=(0.0,), step=1.0):
    """merged runs of each named solid across the line (for the section)"""
    sols = [(g.Solid(dict(p, k=("Block" if p["k"] not in ("Block", "WedgePart", "Cylinder") else p["k"]))), p) for p in sol_rows]
    out = {}
    s = smin
    while s <= smax:
        for t in lats:
            x, z = line.at(s, t)
            for so, p in sols:
                if math.hypot(so.c[0] - x, so.c[2] - z) > so.rad + 1:
                    continue
                for (a, b) in so.column(x, z):
                    key = id(so)
                    if key not in out:
                        out[key] = [s, s, a, b, p]
                    else:
                        r = out[key]
                        r[1] = s
                        r[2], r[3] = min(r[2], a), max(r[3], b)
        s += step
    return out


def wedge_profile(so_rows, line, smin, smax, step=0.5):
    """the top of each own solid along the line (polygons), for wedges and blocks"""
    polys = []
    for p in so_rows:
        so = g.Solid(dict(p, k=("Block" if p["k"] not in ("Block", "WedgePart", "Cylinder") else p["k"])))
        top = []
        s = smin
        while s <= smax:
            x, z = line.at(s)
            iv = so.column(x, z)
            if iv:
                top.append((s, iv[0][0], iv[0][1]))
            s += step
        if top:
            polys.append((p, top))
    return polys


def draw_own(box, smin, smax, hmin, hmax, polys, col):
    x0, y0, w, h = box
    sx = w / (smax - smin)
    sy = h / (hmax - hmin)

    def P(s, y):
        return (x0 + (s - smin) * sx, y0 + h - (min(max(y, hmin), hmax) - hmin) * sy)
    for p, top in polys:
        if p["n"] in ("Foliage", "DeckGlow", "KickerGlow"):
            continue
        upper = [P(s, b) for (s, a, b) in top]
        lower = [P(s, a) for (s, a, b) in reversed(top)]
        c = col(p)
        d.polygon(upper + lower, fill=c, outline=INK)


# ======================================================================================================================
text((40, 28), "Halo City's two leftover jump pieces: GardenDeck and LabsLaunch, before and after (J2)", f_title)
text((40, 76), "From the place's dump (stage_readback/J2_*) and 82_jump_fixes.lua's own plan. The car's rules: gravity 90, LAUNCH push, BOOST held in the air "
     "(path pulled toward the nose); over 60 into the surface wrecks.", f_txt, GREY)

# ---------------------------------------------------------------------------------------------------- GARDENDECK
Y0 = 130
text((40, Y0), "1. GARDENDECK  (Halo City, 11121, -3849: at the outer corner of ShoreDrive4's bend)", f_head)
text((40, Y0 + 36), "Before: a 21.8-deg ramp 12 up onto a 12-high planted deck: from ~90 studs/s it throws you over the deck into the field (wreck from 110); with BOOST "
     "held it climbs on and hits the building 335 south.", f_txt)
text((40, Y0 + 60), "After: the ramp out; the deck, planters, trees and glow down 8 (top 4 over the grass), the planters to the deck's sides; one 18-wide approach "
     "at 4.97 deg in the 46 studs the road leaves. Every speed lands, at most 38 into it.", f_txt)
hd, parts, grid = J.load("GardenDeck")
Gd = J.Grid(grid)
own0 = [dict(p, old=(p["n"] == "Ramp")) for p in hd["own"]]
bd = BUILT["GardenDeck"]
fr = bd["frame"]
line = g.Line(fr["o"][0], fr["o"][2], fr["d"][0], fr["d"][2])
ramp = [p for p in hd["own"] if p["n"] == "Ramp"][0]
centre = line.at(80)
bticks = []
for r in BEFORE["GardenDeck"]["rows"]:
    if r["how"] in ("top", "face") and r["v"] in (90, 130, 170, 210) and not r["boost"]:
        bticks.append((r["s"] + 15, RED))
plan((40, Y0 + 120, 560), "GardenDeck", own0, None, line, None, "before: red = the ramp; dots = 90 / 130 / 170 / 210", centre, 200, bticks)
own1 = [dict(p) for p in bd["own_after"]] + [dict(n=sp["name"], k=sp["class"], cf=sp["cf"], s=sp["size"], cc=True, tr=0, path="new", new=True) for sp in bd["specs"]]
aticks = []
for r in AFTER["GardenDeck"]["rows"]:
    if r["tc"] == 0.0 and r["s"] is not None and r["v"] in (90, 150, 230, 310) and not r["boost"]:
        aticks.append((r["s"], GREEN))
    if r["tc"] == 0.0 and r["s"] is not None and r["v"] == 310 and r["boost"]:
        aticks.append((r["s"], ORANGE))
plan((640, Y0 + 120, 560), "GardenDeck", own1, None, line, None, "after: orange = the approach; dots = 90 / 150 / 230 / 310 (+BOOST)", centre, 200, aticks)
# sections (s from the old ramp's middle)
ground = lambda s: Gd.terrain(*line.at(s))
near = [p for p in parts if p["cc"] and ("Buildings" in p["path"] or ".Roads." in p["path"])]
runs = solids_on_line(near, line, -110, 400)
sol = []
for k, (s0, s1, a, b, p) in runs.items():
    col = (90, 90, 96) if ".Roads." in p["path"] else (200, 150, 150)
    sol.append((s0, s1, a, b, col, p["n"]))
arcs0 = []
for v, col in ((70, (240, 160, 40)), (110, RED), (150, (170, 30, 30)), (210, (120, 0, 0))):
    r = [q for q in BEFORE["GardenDeck"]["rows"] if q["v"] == v and not q["boost"]][0]
    arcs0.append(([(a + 15, b) for (a, b) in r["path"]], col, str(v), False))
r = [q for q in BEFORE["GardenDeck"]["rows"] if q["v"] == 170 and q["boost"]][0]
arcs0.append(([(a + 15, b) for (a, b) in r["path"]], (150, 60, 200), "170 BOOST", True))
SB = (1240, Y0 + 150, 620, 230)
section(SB, -60, 400, -4, 60, ground, sol, arcs0, "before (section): 70 / 110 / 150 / 210, 170 BOOST dashed",
        [("70: lands on the deck (16 into it)", (200, 120, 20)), ("110: 59 into the grass  -  150: 70: WRECK", RED), ("210: into the building's wall 322 on", (120, 0, 0)),
         ("170 + BOOST: flies on into the building (the nose holds 21.8 deg)", (150, 60, 200))])
polys = wedge_profile([p for p in hd["own"]], line, -60, 400)
draw_own(SB, -60, 400, -4, 60, polys, lambda p: RED if p["n"] == "Ramp" else (235, 120, 60))
SA = (1240, Y0 + 450, 620, 230)
arcs1 = []
for v, col in ((90, (60, 170, 90)), (190, GREEN), (310, (0, 100, 40))):
    r = [q for q in AFTER["GardenDeck"]["rows"] if q["v"] == v and not q["boost"] and q["tc"] == 0.0][0]
    arcs1.append((r["path"], col, str(v), False))
r = [q for q in AFTER["GardenDeck"]["rows"] if q["v"] == 310 and q["boost"] and q["tc"] == 0.0][0]
arcs1.append((r["path"], (150, 60, 200), "310 BOOST", True))
section(SA, -60, 400, -4, 60, ground, sol, arcs1, "after: 90 / 190 / 310, and 310 with BOOST (dashed)",
        [("90: onto the deck, off its far edge: 27 into the grass", (40, 140, 70)), ("190: over the deck: 31 into the grass", GREEN),
         ("310: 38 into the grass, 236 on  -  310 + BOOST: 29, 320 on", (0, 100, 40)), ("(the building 335 on: a car that fast must turn, deck or not)", GREY)])
polys = wedge_profile([p for p in bd["own_after"]] + [dict(n=sp["name"], k=sp["class"], cf=sp["cf"], s=sp["size"], cc=True) for sp in bd["specs"]], line, -60, 400)
draw_own(SA, -60, 400, -4, 60, polys, lambda p: ORANGE if p["n"] == "Approach" else (235, 120, 60))

# ---------------------------------------------------------------------------------------------------- LABSLAUNCH
Y1 = 860
text((40, Y1), "2. LABSLAUNCH  (Halo City, 11629, -4739: in the open field west of the Double Helix)", f_head)
text((40, Y1 + 36), "Before: a 19-deg kicker 16 up, aimed west-south-west at ShoreDrive2 and a 240-high tower 75 past its lip: 55 into the road at 70, "
     "every speed from 90 into the tower's wall.", f_txt)
text((40, Y1 + 60), "After: kicker and its two glows out; a LAUNCH plate (V 120, U 28, T 0.3) on the kicker's own middle, turned to heading 20 (the open field: "
     "nothing solid within 19 of the line for 440). 3 parts out, 3 in.", f_txt)
hd2, parts2, grid2 = J.load("LabsLaunch")
G2 = J.Grid(grid2)
bl = BUILT["LabsLaunch"]
fr2 = bl["frame"]
lineA = g.Line(fr2["o"][0], fr2["o"][2], fr2["d"][0], fr2["d"][2])
kick = [p for p in hd2["own"] if p["n"] == "Kicker"][0]
ks = g.Solid(kick)
lineB = g.Line(ks.c[0], ks.c[2], ks.Z[0], ks.Z[2])
centre2 = (kick["cf"][0] + 20, kick["cf"][2] - 90)
own0 = [dict(p, old=True) for p in hd2["own"]]
bt = [(r["s"] + 23, RED) for r in BEFORE["LabsLaunch"]["rows"] if r["how"] in ("top", "face", "under") and r["v"] in (70, 90, 150, 250) and not r["boost"]]
plan((40, Y1 + 120, 560), "LabsLaunch", own0, None, lineB, None, "before: red = the kicker; dots = 70 / 90 / 150 / 250", centre2, 260, bt)
own1 = [dict(n=sp["name"], k=sp["class"], cf=sp["cf"], s=sp["size"], cc=False, tr=0, path="new", new=True) for sp in bl["specs"]]
at = [(r["s"], GREEN) for r in AFTER["LabsLaunch"]["rows"] if r["tc"] == 0.0 and r["v"] in (30, 150, 310) and not r["boost"]]
at += [(r["s"], ORANGE) for r in AFTER["LabsLaunch"]["rows"] if r["tc"] == 0.0 and r["v"] == 310 and r["boost"]]
P2 = plan((640, Y1 + 120, 560), "LabsLaunch", own1, None, lineA, None, "after: orange = the plate; blue = corridor; dots = 30 / 150 / 310", centre2, 260, at)
# the corridor checked clear (+-19)
for side in (-19, 19):
    a = lineA.at(15, side)
    b = lineA.at(330, side)
    d.line([P2(*a), P2(*b)], fill=(60, 60, 200), width=1)
groundB = lambda s: G2.terrain(*lineB.at(s))
groundA = lambda s: G2.terrain(*lineA.at(s))
nearB = [p for p in parts2 if p["cc"] and ("Buildings" in p["path"] or ".Roads." in p["path"])]
runs = solids_on_line(nearB, lineB, -60, 320)
solB = [(s0, s1, a, b, (90, 90, 96) if ".Roads." in p["path"] else (200, 150, 150), p["n"]) for k, (s0, s1, a, b, p) in runs.items()]
arcsB = []
for v, col in ((70, (240, 160, 40)), (90, RED), (150, (170, 30, 30)), (250, (120, 0, 0))):
    r = [q for q in BEFORE["LabsLaunch"]["rows"] if q["v"] == v and not q["boost"]][0]
    arcsB.append(([(a + 23, b) for (a, b) in r["path"]], col, str(v), False))
SB2 = (1240, Y1 + 150, 620, 230)
section(SB2, -60, 320, -4, 80, groundB, solB, arcsB, "before (section): 70 / 90 / 150 / 250",
        [("70: onto ShoreDrive2's deck, 55 into it", (200, 120, 20)), ("90: 59 into the grass by the road", RED), ("150, 250: into the tower's wall 98 on: WRECK", (120, 0, 0))])
polys = wedge_profile(hd2["own"], lineB, -60, 320)
draw_own(SB2, -60, 320, -4, 80, polys, lambda p: RED)
nearA = [p for p in parts2 if p["cc"] and not J.is_tree_trunk(p)]  # (trees: posts, all 19+ off the line: in the plan)
runs = solids_on_line(nearA, lineA, -60, 440, lats=(-19, 0, 19), step=2.0)
solA = [(s0, s1, a, b, (200, 150, 150), p["n"]) for k, (s0, s1, a, b, p) in runs.items()]
arcsA = []
for v, col in ((30, (60, 170, 90)), (150, GREEN), (310, (0, 100, 40))):
    r = [q for q in AFTER["LabsLaunch"]["rows"] if q["v"] == v and not q["boost"] and q["tc"] == 0.0][0]
    arcsA.append(([(a, b + bl["gtop"]) for (a, b) in r["path"]], col, str(v), False))
r = [q for q in AFTER["LabsLaunch"]["rows"] if q["v"] == 310 and q["boost"] and q["tc"] == 0.0][0]
arcsA.append(([(a, b + bl["gtop"]) for (a, b) in r["path"]], (150, 60, 200), "310 BOOST", True))
SA2 = (1240, Y1 + 450, 620, 230)
section(SA2, -60, 440, -4, 80, groundA, solA, arcsA, "after (section, heading 20): 30 / 150 / 310, 310 BOOST dashed",
        [("30: 113 on, 40 into the grass  -  150: 130 on, 40", GREEN), ("310: 186 on, 36  -  310 + BOOST: 181 on, 27", (0, 100, 40)),
         ("nothing solid within 19 of the line to 440 (the dump's edge)", GREY)])
# the plate's place in the section
x0s, y0s, ws, hs = SA2
px = x0s + (0 - (-60)) * ws / 500
d.rectangle([px - 12 * ws / 500, y0s + hs - (bl["gtop"] + 4) * hs / 84 - 4, px + 12 * ws / 500, y0s + hs - (bl["gtop"] + 4) * hs / 84], fill=ORANGE)

# ---------------------------------------------------------------------------------------------------- table
Y2 = 1580
text((40, Y2), "3. Flights over what 82 lays (worst of the lines across each piece; 'into it' = studs/s across the surface at touchdown)", f_head)
cols = [40, 980]
for ci, (name, key) in enumerate((("GardenDeck: lands (along) / into it", "GardenDeck"), ("LabsLaunch: lands (along) / into it", "LabsLaunch"))):
    x = cols[ci]
    text((x, Y2 + 40), name, f_sub)
    text((x, Y2 + 66), "entry      no BOOST                       BOOST held", f_small, GREY)
    yy = Y2 + 88
    rows = AFTER[key]["rows"]
    for v in range(30, 311, 20):
        cells = []
        for boost in (False, True):
            rs = [r for r in rows if r["v"] == v and r["boost"] == boost]
            w = max(rs, key=lambda q: q["vn"])
            ss = [r["s"] for r in rs if r["s"] is not None]
            cells.append(("drives up onto the deck" if not ss else f"{max(ss):5.0f} on, {w['vn']:4.1f} into it"))
        text((x, yy), f"{v:3d}", f_small)
        text((x + 60, yy), cells[0], f_small, GREEN)
        text((x + 330, yy), cells[1], f_small, GREEN)
        yy += 20
text((40, H - 50), "None over 55 (the contract's line); none over 45. Not driven in Studio: the numbers are the car's rules over the dump, as F5's.", f_txt, GREY)
img.save(os.path.join(MX, "reports", "J2_jumps.png"))
print("wrote reports/J2_jumps.png", img.size)
