# P1 (walking people in every city), 2026-11-24. PEDS EVERYWHERE 2026-11-24.
# The plan picture reports/P1_plan.png, drawn from the tool's own data (p1_data: net.json, status.json, routes.json,
# walked.json, build_last.txt, sim_2400.txt): the whole map with every city's sidewalk sides (walked / sidewalk but not
# walked / no sidewalk), Downtown + Uptown as they are, people per city; one district close up (Bowline, Neon Harbor:
# graded streets, a bridge, every reason a leg is left out) with the crossings (lights / stop signs / closed).
#   python -I p1_plan.py
import json
import math
import os
import re
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from PIL import Image, ImageDraw, ImageFont

import p1_geom

HERE = os.path.dirname(os.path.abspath(__file__))
MX = os.path.normpath(os.path.join(HERE, ".."))
OUT = os.path.join(MX, "reports", "P1_plan.png")
FONT = "C:/Windows/Fonts/arial.ttf"
FONTB = "C:/Windows/Fonts/arialbd.ttf"

BG = (247, 246, 242)
INK = (34, 36, 40)
SUB = (110, 112, 118)
ROAD = (196, 196, 192)
HWY = (150, 150, 148)
WALK = (22, 150, 92)
CORE = (40, 98, 200)
NONE = (214, 212, 206)
WHY = {
    "no corner at an end (a highway junction's slip lanes, or a corner the proof took out)": (226, 140, 30),
    "walking line leaves the sidewalk parts": (200, 60, 60),
    "sidewalk covers < 90 % of the edge": (160, 90, 190),
    "sidewalk top off the street's grade by > 1.5": (230, 70, 150),
    "walking line meets a carriageway": (120, 60, 20),
    "not at kerb level (a walk over / under the street) or the chain's sidewalk too broken": (90, 150, 190),
    "steeper than 12 %": (0, 0, 0),
}
SHORT = {
    "no corner at an end (a highway junction's slip lanes, or a corner the proof took out)": "no corner at an end (highway junction / slip lanes, or a corner the proof took out)",
    "walking line leaves the sidewalk parts": "walking line leaves the sidewalk parts (> 1 stud)",
    "sidewalk covers < 90 % of the edge": "sidewalk parts cover < 90 % of the edge",
    "sidewalk top off the street's grade by > 1.5": "sidewalk top off the street's grade by > 1.5",
    "walking line meets a carriageway": "walking line comes onto a carriageway",
    "not at kerb level (a walk over / under the street) or the chain's sidewalk too broken": "not at kerb level (a walk over / under the street)",
    "steeper than 12 %": "steeper than 12 %",
}


def font(sz, bold=False):
    return ImageFont.truetype(FONTB if bold else FONT, sz)


def main():
    net = p1_geom.load_net()
    nodes = net["nodes"]
    with open(os.path.join(HERE, "p1_data", "status.json"), encoding="utf-8") as f:
        status = json.load(f)
    with open(os.path.join(HERE, "p1_data", "routes.json"), encoding="utf-8") as f:
        routes = json.load(f)
    groups = routes["groups"]
    build = open(os.path.join(HERE, "p1_data", "build_last.txt"), encoding="utf-8").read()
    simp = os.path.join(HERE, "p1_data", "sim_2400.txt")
    sim = open(simp, encoding="utf-8").read() if os.path.exists(simp) else ""

    W, Hh = 2400, 2120
    img = Image.new("RGB", (W, Hh), BG)
    d = ImageDraw.Draw(img)

    # ---------------- title
    d.text((40, 26), "P1  Walking people in every city: the plan", font=font(40, True), fill=INK)
    d.text((40, 78), "\"add walking npcs in all cities like main one\" (2026-11-24). Every line below is drawn from the tool's own data: the measured sidewalk parts against the road data, and the staged Shared/Peds built offline.", font=font(20), fill=SUB)

    # ---------------- overview
    ox0, oy0, ow, oh = 40, 120, 2320, 980
    xmin, xmax, zmin, zmax = -17900, 22500, -9200, 7500
    s = min(ow / (xmax - xmin), oh / (zmax - zmin))
    ox = ox0 + (ow - (xmax - xmin) * s) / 2
    oy = oy0 + (oh - (zmax - zmin) * s) / 2

    def P(x, z):
        return (ox + (x - xmin) * s, oy + (z - zmin) * s)

    d.rectangle([ox0, oy0, ox0 + ow, oy0 + oh], outline=(220, 218, 212), width=1, fill=(252, 251, 248))
    for e in net["edges"]:
        A, B = nodes[e["a"]], nodes[e["b"]]
        if e["kind"] == "highway":
            d.line([P(A[0], A[2]), P(B[0], B[2])], fill=HWY, width=2)
        else:
            d.line([P(A[0], A[2]), P(B[0], B[2])], fill=ROAD, width=1)
    # core (Downtown grid + Uptown chains)
    upt = {c["name"] for c in net["chains"] if c.get("sidewalk")}
    for e in net["edges"]:
        if e["road"] == "City" or e["road"] in upt:
            A, B = nodes[e["a"]], nodes[e["b"]]
            d.line([P(A[0], A[2]), P(B[0], B[2])], fill=CORE, width=3)
    order = {"none": 0, "sidewalk": 1, "walked": 2}
    for r in sorted(status, key=lambda r: order[r["st"]]):
        A, B = r["a"], r["b"]
        col = WALK if r["st"] == "walked" else (WHY.get(r["why"], (0, 0, 0)) if r["st"] == "sidewalk" else NONE)
        d.line([P(A[0], A[2]), P(B[0], B[2])], fill=col, width=3 if r["st"] == "walked" else 2)
    # labels per city
    cityBox = {}
    for r in status:
        if r["city"]:
            b = cityBox.setdefault(r["city"], [1e9, -1e9, 1e9, -1e9])
            for p in (r["a"], r["b"]):
                b[0] = min(b[0], p[0]); b[1] = max(b[1], p[0]); b[2] = min(b[2], p[2]); b[3] = max(b[3], p[2])
    gby = {g["name"]: g for g in groups}
    LBL = {"Jackpot City": (0, -1), "Neon Harbor": (0, -1), "Coral Key": (1, 0), "Summit City": (0, -1), "Cloud Nine": (1, 0), "West Town": (0, 1), "North Town": (-1, 0), "East Town": (0, 1)}
    for city, b in cityBox.items():
        g = gby.get(city)
        if not g:
            continue
        n = g["last"] - g["first"] + 1
        cx, cz = (b[0] + b[1]) / 2, (b[2] + b[3]) / 2
        dx, dz = LBL.get(city, (0, -1))
        px, py = P(cx, cz)
        bw, bh = (b[1] - b[0]) * s, (b[3] - b[2]) * s
        tx = px + dx * (bw / 2 + 90)
        ty = py + dz * (bh / 2 + 46)
        t1 = city
        t2 = "%d people  ·  %s studs walked" % (n, f"{g['walked']:,.0f}")
        w1 = d.textlength(t1, font=font(22, True))
        w2 = d.textlength(t2, font=font(17))
        ww = max(w1, w2) + 16
        d.rectangle([tx - ww / 2, ty - 26, tx + ww / 2, ty + 24], fill=(255, 255, 255), outline=(200, 198, 192))
        d.text((tx - w1 / 2, ty - 24), t1, font=font(22, True), fill=INK)
        d.text((tx - w2 / 2, ty + 1), t2, font=font(17), fill=WALK)
    core = gby["core"]
    px, py = P(100, -200)
    t1 = "Downtown + Uptown (as today)"
    t2 = "90 people  ·  %s studs  ·  unchanged ped for ped" % f"{core['walked']:,.0f}"
    w = max(d.textlength(t1, font=font(20, True)), d.textlength(t2, font=font(16))) + 16
    tx, ty = px - 40, py + 150
    d.rectangle([tx - w / 2, ty - 24, tx + w / 2, ty + 24], fill=(255, 255, 255), outline=(200, 198, 192))
    d.text((tx - d.textlength(t1, font=font(20, True)) / 2, ty - 22), t1, font=font(20, True), fill=CORE)
    d.text((tx - d.textlength(t2, font=font(16)) / 2, ty + 2), t2, font=font(16), fill=INK)
    # Halo City (no sidewalks yet)
    px, py = P(10900, -7300)
    for i, t in enumerate(("Halo City: no sidewalk parts yet (contract Z5)", "-> no people now; p1_walks picks it up once its walks are built")):
        w = d.textlength(t, font=font(16))
        d.text((px - w / 2, py - 20 + i * 20), t, font=font(16), fill=SUB)
    # scale bar
    sb = 2000
    x0, y0 = ox0 + 30, oy0 + oh - 40
    d.line([(x0, y0), (x0 + sb * s, y0)], fill=INK, width=3)
    d.text((x0, y0 - 24), "2,000 studs", font=font(16), fill=INK)
    d.text((ox0 + 14, oy0 + 10), "THE WHOLE MAP  (north up)", font=font(18, True), fill=SUB)

    # ---------------- close-up: Bowline (Neon Harbor's south-west district)
    full, fd = img, d
    cx0, cy0, cw, ch = 0, 0, 1220, 950
    img = Image.new("RGB", (cw + 1, ch + 1), BG)
    d = ImageDraw.Draw(img)
    bx0, bx1, bz0, bz1 = -14980, -12830, -2400, -300
    cs = min(cw / (bx1 - bx0), ch / (bz1 - bz0))
    cox = cx0 + (cw - (bx1 - bx0) * cs) / 2
    coy = cy0 + (ch - (bz1 - bz0) * cs) / 2

    def Q(x, z):
        return (cox + (x - bx0) * cs, coy + (z - bz0) * cs)

    d.rectangle([cx0, cy0, cx0 + cw, cy0 + ch], outline=(220, 218, 212), fill=(252, 251, 248))
    # sidewalk parts
    foots = [f for f in p1_geom.load_foots() if f.city]
    for f in foots:
        if bx0 - 50 < f.cx < bx1 + 50 and bz0 - 50 < f.cz < bz1 + 50:
            pts = []
            for sa, sb_ in ((1, 1), (1, -1), (-1, -1), (-1, 1)):
                x = f.cx + f.ax * f.ha * sa + f.bx * f.hb * sb_
                z = f.cz + f.az * f.ha * sa + f.bz * f.hb * sb_
                pts.append(Q(x, z))
            d.polygon(pts, fill=(226, 224, 216))
    # carriageways
    for e in net["edges"]:
        A, B = nodes[e["a"]], nodes[e["b"]]
        if not (bx0 - 200 < A[0] < bx1 + 200 and bz0 - 200 < A[2] < bz1 + 200):
            continue
        L = math.hypot(B[0] - A[0], B[2] - A[2])
        if L < 1e-6:
            continue
        nx, nz = -(B[2] - A[2]) / L, (B[0] - A[0]) / L
        hw = e["width"] / 2
        col = (178, 178, 174) if e["kind"] == "highway" else (200, 200, 196)
        d.polygon([Q(A[0] + nx * hw, A[2] + nz * hw), Q(B[0] + nx * hw, B[2] + nz * hw), Q(B[0] - nx * hw, B[2] - nz * hw), Q(A[0] - nx * hw, A[2] - nz * hw)], fill=col)
    # sides: the walking line (hw + 6 out)
    for r in sorted(status, key=lambda r: order[r["st"]]):
        A, B = r["a"], r["b"]
        if not (bx0 - 100 < A[0] < bx1 + 100 and bz0 - 100 < A[2] < bz1 + 100):
            continue
        if r["st"] == "none":
            continue
        L = math.hypot(B[0] - A[0], B[2] - A[2])
        if L < 1e-6:
            continue
        sg = 1 if r["side"] == "L" else -1
        nx, nz = -(B[2] - A[2]) / L * sg, (B[0] - A[0]) / L * sg
        o = r["hw"] + 6
        col = WALK if r["st"] == "walked" else WHY.get(r["why"], (0, 0, 0))
        d.line([Q(A[0] + nx * o, A[2] + nz * o), Q(B[0] + nx * o, B[2] + nz * o)], fill=col, width=3)
    # crossings of the group
    first = 0
    xr = {}
    for g in groups:
        xr[g["name"]] = (first, first + g["crossings"])
        first += g["crossings"]
    nh0, nh1 = xr["Neon Harbor"]
    nL = nS = nC = 0
    for x in routes["crossings"][nh0:nh1]:
        q0, q1 = x["q0"], x["q1"]
        if not (bx0 < q0[0] < bx1 and bz0 < q0[2] < bz1):
            continue
        if not x["open"]:
            col = (200, 40, 40); nC += 1
        elif x["lights"]:
            col = (30, 110, 220); nL += 1
        else:
            col = (240, 190, 20); nS += 1
        d.line([Q(q0[0], q0[2]), Q(q1[0], q1[2])], fill=col, width=5)
    d.rectangle([cx0, cy0, cx0 + 760, cy0 + 56], fill=(255, 255, 255), outline=(200, 198, 192))
    d.text((cx0 + 14, cy0 + 10), "CLOSE UP: BOWLINE (Neon Harbor's south-west: grades, a bridge, an embankment)", font=font(18, True), fill=SUB)
    d.text((cx0 + 14, cy0 + 34), "crossings here: %d at lights, %d stop-sign, %d closed (traffic turning in on every walk phase)" % (nL, nS, nC), font=font(16), fill=INK)
    sb = 200
    x0, y0 = cx0 + 20, cy0 + ch - 30
    d.line([(x0, y0), (x0 + sb * cs, y0)], fill=INK, width=3)
    d.text((x0, y0 - 22), "200 studs", font=font(16), fill=INK)

    full.paste(img, (40, 1130))
    img, d = full, fd
    # ---------------- legend + numbers
    lx, ly = 1300, 1130
    d.text((lx, ly), "KEY", font=font(20, True), fill=INK)
    y = ly + 34
    items = [(WALK, "walked: a real sidewalk on that side, the whole leg (proof: every walking point on a part)"), (CORE, "Downtown + Uptown: today's 90 people, untouched")]
    for k, v in WHY.items():
        if k == "steeper than 12 %":
            continue
        items.append((v, "sidewalk, not walked: " + SHORT[k]))
    items.append((NONE, "city street with no sidewalk part on that side"))
    for col, t in items:
        d.line([(lx, y + 10), (lx + 40, y + 10)], fill=col, width=5)
        d.text((lx + 52, y), t, font=font(16), fill=INK)
        y += 26
    for col, t in (((30, 110, 220), "crossing at lights (same phase rule as Downtown)"), ((240, 190, 20), "crossing at a stop-sign junction (looks, then a gap in traffic)"), ((200, 40, 40), "crossing closed (no free walk window)")):
        d.line([(lx + 14, y + 2), (lx + 14, y + 20)], fill=col, width=5)
        d.text((lx + 52, y), t, font=font(16), fill=INK)
        y += 26
    y += 10
    d.text((lx, y), "NUMBERS (measured: the real modules offline in Lune)", font=font(20, True), fill=INK)
    y += 32
    tot = sum(g["last"] - g["first"] + 1 for g in groups)
    walked = sum(g["walked"] for g in groups if g["name"] != "core")
    m = re.search(r"Peds\.build: (\d+) peds, (\d+) corners, (\d+) crossings, ([\d.]+) s CPU \(Lune\); plan (\d+) KB", build)
    lines = [
        "People: %d in all = 90 Downtown/Uptown + %d in the new cities, at Downtown's density %.2f per 1,000 studs" % (tot, tot - 90, routes["density"]),
        "Walked sidewalk in the new cities: %s studs (each side once)" % f"{walked:,.0f}",
        "Build: Downtown + Uptown at start as today (%.2f s); each city on demand within 2,000 studs, 0.07-0.72 s (all: %s s, %s KB)" % (gby["core"]["cpu"], m.group(4) if m else "?", m.group(5) if m else "?"),
        "Per frame: Peds.at only for the drawn bodies (14 PC / 8 phone): the same as Downtown",
        "Pick (every 0.25 s): a city's people skipped by its bounds; 0.05-0.27 ms in a city vs 0.17 Downtown",
    ]
    if sim:
        ms = re.search(r"crossing moments (\d+), overlaps (\d+); sidewalk moments (\d+), overlaps (\d+); smallest gap to a car's centre while crossing ([\d.]+)", sim)
        ml = re.search(r"lights: (\d+) crossings at lights checked, (\d+) wrong; laps (\d+), overrun (\d+) \(([\d.]+) %\)", sim)
        if ms and ml:
            lines.append("Never hit (40 min, every ped, 0.1 s): %s crossing moments, %s overlaps; %s sidewalk moments, %s overlaps" % (f"{int(ms.group(1)):,}", ms.group(2), f"{int(ms.group(3)):,}", ms.group(4)))
            lines.append("Lights: %s crossings at lights, %s wrong; nearest car centre while crossing %s studs; laps overrun %s %%" % (f"{int(ml.group(1)):,}", ml.group(2), ms.group(5), ml.group(5)))
    for t in lines:
        d.text((lx, y), t, font=font(16), fill=INK)
        y += 24
    y += 8
    d.text((lx, y), "PER CITY", font=font(18, True), fill=INK)
    y += 28
    hdr = ["city", "people", "walked studs", "crossings (lights)", "build s"]
    xs = [lx, lx + 190, lx + 290, lx + 430, lx + 600]
    for i, h in enumerate(hdr):
        d.text((xs[i], y), h, font=font(15, True), fill=SUB)
    y += 22
    for g in groups:
        vals = ["Downtown+Uptown" if g["name"] == "core" else g["name"], str(g["last"] - g["first"] + 1), f"{g['walked']:,.0f}", "%d (%d)" % (g["open"], g["lights"]), "%.2f" % g["cpu"]]
        for i, v in enumerate(vals):
            d.text((xs[i], y), v, font=font(15), fill=INK)
        y += 21
    img.save(OUT)
    print("wrote", OUT, img.size)


if __name__ == "__main__":
    main()
