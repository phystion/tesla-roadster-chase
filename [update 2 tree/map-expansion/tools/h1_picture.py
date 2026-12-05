"""tools/h1_picture.py (contract H1): reports/H1_samples.png, the sample street drawn from the kit's own output.

Reads tools/h1_data/proof_build.json (tools/h1_proof.luau: every sample building BUILT by 78_citykit.lua's real code in
the fake world, every part's true box and turn, its colour and material) and fixes/kit_dump.json (the kit's Prefab M,
module by module). Per look one panel: the FRONT ELEVATION of its row as seen from its street (+X on the left), and the
PLAN under it (from above, the fronts at the bottom); at the row's start, as the sample mode lays it: today's Highstep
chalet (72_district_E.lua's chalet(), its numbers rebuilt here: 10 parts), the kit's Prefab M, a car (7 x 4 x 14.6) and a
player (2 x 5.4). Hidden surfaces by a depth buffer per part (a window's glass drawn over its own wall: the wall mesh
has the hole), the kit's trims and frames as outlines, each module's seams as thin lines.

    python -I tools/h1_picture.py [out.png]
"""
import json
import math
import os
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
MX = os.path.dirname(HERE)
OUT = sys.argv[1] if len(sys.argv) > 1 else os.path.join(MX, "reports", "H1_samples.png")
data = json.load(open(os.path.join(HERE, "h1_data", "proof_build.json")))
dump = json.load(open(os.path.join(MX, "fixes", "kit_dump.json")))

SC = 3.0  # px per stud
BG = (246, 246, 242)
SKY = (226, 236, 244)
GROUND = (196, 196, 190)
try:
    FONT = ImageFont.truetype("arial.ttf", 15)
    FONTB = ImageFont.truetype("arialbd.ttf", 22)
    FONTS = ImageFont.truetype("arial.ttf", 12)
    FONTT = ImageFont.truetype("arialbd.ttf", 28)
except Exception:
    FONT = FONTB = FONTS = FONTT = ImageFont.load_default()


# ---------------------------------------------------------------------------------------------------------------------
# geometry of a part: its vertices in world space (Part box, WedgePart, CornerWedgePart; a cylinder as its box)
# ---------------------------------------------------------------------------------------------------------------------
def rot(cf):
    return np.array([[cf[3], cf[4], cf[5]], [cf[6], cf[7], cf[8]], [cf[9], cf[10], cf[11]]])


def verts(p):
    sx, sy, sz = p["s"][0] / 2, p["s"][1] / 2, p["s"][2] / 2
    if p["cls"] == "WedgePart":
        loc = [(x, -sy, -sz) for x in (-sx, sx)] + [(x, -sy, sz) for x in (-sx, sx)] + [(x, sy, sz) for x in (-sx, sx)]
    elif p["cls"] == "CornerWedgePart":
        loc = [(x, -sy, z) for x in (-sx, sx) for z in (-sz, sz)] + [(sx, sy, -sz)]
    else:
        loc = [(x, y, z) for x in (-sx, sx) for y in (-sy, sy) for z in (-sz, sz)]
    R = rot(p["cf"])
    t = np.array(p["cf"][:3])
    return [t + R @ np.array(v) for v in loc]


def hull(pts):
    pts = sorted(set((round(a, 3), round(b, 3)) for a, b in pts))
    if len(pts) <= 2:
        return pts

    def cr(o, a, b):
        return (a[0] - o[0]) * (b[1] - o[1]) - (a[1] - o[1]) * (b[0] - o[0])
    lo, up = [], []
    for p in pts:
        while len(lo) >= 2 and cr(lo[-2], lo[-1], p) <= 0:
            lo.pop()
        lo.append(p)
    for p in reversed(pts):
        while len(up) >= 2 and cr(up[-2], up[-1], p) <= 0:
            up.pop()
        up.append(p)
    return lo[:-1] + up[:-1]


# ---------------------------------------------------------------------------------------------------------------------
# colours by role
# ---------------------------------------------------------------------------------------------------------------------
def shade(c, k):
    return tuple(max(0, min(255, int(v * k))) for v in c)


GLASS = (166, 204, 226)
TRIM = (69, 70, 61)
PANES = (40, 48, 56)


def style_of(p):
    r = p["role"]
    col = tuple(p["col"])
    if r == "wall":
        return "fill", col, 0.0
    if r == "glass":
        return "fill", GLASS, -1.15
    if r == "panes":
        return "skip", PANES, -1.2
    if r == "trim":
        return "outline", TRIM, -1.25
    if r == "toptrim":
        return "fill", shade(TRIM, 1.05), -0.3
    if r == "accent":
        return "outline", col, -0.9
    if r == "cap":
        return "fill", shade(TRIM, 0.95), -0.4
    if r == "door":
        return "fill", (78, 104, 86) if "Door_B" in p["n"] else (120, 170, 190), -1.3
    if r == "awning":
        return "fill", col if "fabric" in p["n"].lower() else (69, 70, 61), -2.0
    if r == "balcony":
        return "outline", col, -2.0
    if r in ("escape",):
        return "outline", (50, 70, 62), -3.0
    if r in ("planter",):
        return "fill", (70, 120, 60), -2.0
    if r == "unit":
        return "fill", (190, 186, 172), -1.0
    if r.startswith("piece:"):
        n = r[6:]
        if n == "Core":
            return "fill", shade(col, 0.55), 0.0
        if n in ("Shutter", "FlowerBox", "Balcony", "BalconyRail", "SignBoard", "NeonLine", "NeonEdge", "Marquee", "MarqueeNeon", "PorchPost",
                 "PorchRoof", "PorchDeck", "PorchStep", "DoorFrame", "Clock", "SignArm", "SignHang", "Fascia", "RidgeCap", "Chimney", "ChimneyCap",
                 "Planter", "Vent", "Skylight", "StairHut", "HutDoor", "TankStand", "WaterTank", "RoofSign", "RoofSignPosts", "Column"):
            return "fill", col, -0.5
        return "fill", col, 0.0
    return "fill", col, 0.0


# ---------------------------------------------------------------------------------------------------------------------
# the scale set: today's chalet (72_district_E.lua chalet(): a 26 x 30 chalet of one timber storey, its front -Z) and
# Prefab M (the dump's design M, turned so its door side faces the street)
# ---------------------------------------------------------------------------------------------------------------------
def box(name, cls, size, pos, R=None, col=(150, 150, 150), role=None):
    R = np.eye(3) if R is None else np.array(R)
    return {"n": name, "cls": cls, "s": list(size), "cf": list(pos) + list(R.reshape(-1)), "col": list(col), "role": role or ("piece:" + name),
            "mat": "", "tr": 0}


def yawR(deg):
    r = math.radians(deg)
    c, s = math.cos(r), math.sin(r)
    return np.array([[c, 0, s], [0, 1, 0], [-s, 0, c]])


def chalet_parts():
    """72_district_E.lua chalet() for b = { w = 26, d = 30, st = 1 }, front f = (0, 0, -1): the stone storey 12 tall from
    1 under the ground, timber 10 over it, two snow wedges (rise (w/2 + 2.5) x 0.62), the balcony and rail across the
    gable front, a door 5 x 8, two windows 4.5, a chimney: 10 parts"""
    w, d, st = 26, 30, 1
    g0 = -1.0
    stoneH, timberH = 12.0, 10.0 * st
    P = []
    P.append(box("WallStone", "Part", (w, stoneH, d), (0, g0 + stoneH / 2, 0), col=(150, 146, 140), role="wall"))
    P.append(box("WallTimber", "Part", (w, timberH, d), (0, g0 + stoneH + timberH / 2, 0), col=(120, 86, 60), role="wall"))
    roof0 = g0 + stoneH + timberH
    half = w / 2 + 2.5
    rise = half * 0.62
    for side in (1, -1):
        # the wedge: X along the ridge (z), Y up, Z toward the ridge (-x * side)
        toR = np.array([-side, 0, 0])
        Xb = np.cross(np.array([0, 1, 0]), toR)
        R = np.column_stack([Xb, [0, 1, 0], toR])
        P.append(box("Roof", "WedgePart", (d + 5, rise, half), (side * half / 2, roof0 + rise / 2, 0), R, col=(238, 242, 246), role="piece:RoofSolid"))
    front = -d / 2
    P.append(box("Balcony", "Part", (w - 2, 0.6, 3.6), (0, g0 + stoneH - 0.6 + 0.3, front - 1.8), col=(70, 50, 38)))
    P.append(box("Rail", "Part", (w - 2, 2.6, 0.4), (0, g0 + stoneH + 1.3, front - 3.4), col=(70, 50, 38), role="piece:BalconyRail"))
    P.append(box("Door", "Part", (5, 8, 0.4), (0, g0 + 1 + 4, front - 0.15), col=(70, 50, 38), role="piece:DoorFrame"))
    for s in (-1, 1):
        P.append(box("Window", "Part", (4.5, 4.5, 0.3), (s * w / 4, g0 + stoneH + 3 + 2.25, front - 0.15), col=(70, 86, 102), role="piece:Shutter"))
    P.append(box("Chimney", "Part", (2.6, rise * 0.5 + 5, 2.6), (w / 4, roof0 - 1 + (rise * 0.5 + 5) / 2, -d / 6 * -1), col=(150, 146, 140), role="piece:Chimney"))
    return P


def prefab_m_parts():
    cat = dump["catalogue"]
    M = next(x for x in dump["designs"] if x["name"] == "M")
    turn = yawR(90)  # its door side (+X) to the street (-Z)
    out = []

    def role_of(n):
        l = n.lower()
        if "glass" in l:
            return "glass"
        if "windowpanes" in l:
            return "panes"
        if "toptrim" in l:
            return "toptrim"
        if "_trim" in l or "rollup" in l:
            return "trim"
        if "_deco" in l:
            return "accent"
        if "bldg_cap" in l:
            return "cap"
        if l.startswith("bldg_door_"):
            return "door"
        return "wall"
    for fol, rows in M["folders"].items():
        for r in rows:
            e = cat.get(r["m"])
            if not e:
                continue
            mc = r["cf"]
            Rm = yawR(mc[4]) @ np.eye(3)
            for p in e["parts"]:
                pc = p["cf"]
                Rp = yawR(pc[4])
                pos = np.array(mc[:3]) + Rm @ np.array(pc[:3])
                R = turn @ Rm @ Rp
                out.append({"n": p["n"], "cls": "Part", "s": p["s"], "cf": list(turn @ pos) + list(R.reshape(-1)), "col": p["col"], "role": role_of(p["n"]), "mat": p["mat"], "tr": p.get("tr", 0)})
    for lp in M["loose"]:
        pc = lp["cf"]
        R = turn @ yawR(pc[4])
        n = lp["n"]
        role = "wall" if lp.get("folder") == "Bldg_Parts" and lp["mat"] != "Asphalt" else ("piece:Core" if lp["mat"] == "Asphalt" else "unit")
        if lp.get("folder") == "Decals":
            continue
        out.append({"n": n, "cls": "Part", "s": lp["s"], "cf": list(turn @ np.array(pc[:3])) + list(R.reshape(-1)), "col": lp["col"], "role": role, "mat": lp["mat"], "tr": 0})
    return out


# ---------------------------------------------------------------------------------------------------------------------
# the renderer: a depth buffer per panel
# ---------------------------------------------------------------------------------------------------------------------
class Canvas:
    def __init__(self, w, h, bg):
        self.img = Image.new("RGB", (w, h), bg)
        self.depth = np.full((h, w), np.inf, dtype=np.float32)
        self.w, self.h = w, h

    def poly(self, pts, depth, fill):
        xs = [p[0] for p in pts]
        ys = [p[1] for p in pts]
        x0, x1 = int(math.floor(min(xs))), int(math.ceil(max(xs)))
        y0, y1 = int(math.floor(min(ys))), int(math.ceil(max(ys)))
        x0, y0 = max(0, x0), max(0, y0)
        x1, y1 = min(self.w - 1, x1), min(self.h - 1, y1)
        if x1 < x0 or y1 < y0:
            return
        m = Image.new("L", (x1 - x0 + 1, y1 - y0 + 1), 0)
        ImageDraw.Draw(m).polygon([(p[0] - x0, p[1] - y0) for p in pts], fill=255)
        mask = np.array(m) > 0
        reg = self.depth[y0:y1 + 1, x0:x1 + 1]
        upd = mask & (depth < reg)
        if not upd.any():
            return
        reg[upd] = depth
        arr = np.array(self.img.crop((x0, y0, x1 + 1, y1 + 1)))
        arr[upd] = fill
        self.img.paste(Image.fromarray(arr), (x0, y0))

    def visible(self, x, y, depth, slack=1.6):
        xi, yi = int(x), int(y)
        if 0 <= xi < self.w and 0 <= yi < self.h:
            return depth <= self.depth[yi, xi] + slack
        return False


def local_box_world(p, lo, hi):
    """the world vertices of a sub-box of a part, given in the part's own frame (lo, hi: 3-vectors)"""
    R = rot(p["cf"])
    t = np.array(p["cf"][:3])
    return [t + R @ np.array((x, y, z)) for x in (lo[0], hi[0]) for y in (lo[1], hi[1]) for z in (lo[2], hi[2])]


def draw_building(cv, parts, ox, oz, view, X0, Y0):
    """view 'elev': screen x = X0 - x * SC (+X on the left, as seen from the street), y = Y0 - y * SC, depth = z;
    'plan': screen x as elev, y = Y0 - z * SC (z up the page: the fronts at the bottom), depth = -y (higher nearer)"""
    lines = []
    grids = []

    def proj(V):
        if view == "elev":
            return [(X0 - (v[0] + ox) * SC, Y0 - v[1] * SC) for v in V], min(v[2] + oz for v in V)
        return [(X0 - (v[0] + ox) * SC, Y0 - (v[2] + oz) * SC) for v in V], -max(v[1] for v in V)

    for p in parts:
        mode, col, bias = style_of(p)
        n = p["n"]
        if view == "plan" and n.startswith("Bldg_Cap_c90o"):
            # a corner cap is an L of moulding along its two outer faces (local +X and -Z), not its box
            sx, sy, sz = p["s"][0] / 2, p["s"][1] / 2, p["s"][2] / 2
            wd = sx * 2 - 6.5
            for lo, hi in (((sx - wd, -sy, -sz), (sx, sy, sz)), ((-sx, -sy, -sz), (sx, sy, -sz + wd))):
                pts, d = proj(local_box_world(p, lo, hi))
                cv.poly(hull(pts), d, shade(TRIM, 1.1))
            continue
        if mode == "skip" and view == "elev" and p["role"] == "panes":
            grids.append(p)
            continue
        if mode == "skip":
            continue
        V = verts(p)
        pts, d = proj(V)
        d = d + (bias if view == "elev" else bias * 0.05)
        h = hull(pts)
        if len(h) < 3:
            continue
        if mode == "fill":
            fill = col
            if view == "plan":
                top = max(v[1] for v in V)
                fill = shade(tuple(p["col"]) if p["role"] == "piece:Core" else col, 0.86 + min(0.22, top / 400))
            cv.poly(h, d, fill)
            if p["role"] in ("wall", "cap", "toptrim") or p["role"].startswith("piece:Roof"):
                lines.append((h, d, shade(fill, 0.78)))
            if view == "elev" and p["role"] == "glass" and p["s"][1] > 12:
                grids.append(p)
        else:
            lines.append((h, d, col))
    dr = ImageDraw.Draw(cv.img)
    # window divisions: the pane meshes (and the tall curtain glass) cut at every storey (15) and every bay (7.5)
    for p in grids:
        V = verts(p)
        xs = [v[0] for v in V]
        ys = [v[1] for v in V]
        zs = [v[2] for v in V]
        d = min(zs) + oz - 1.3
        x0, x1, y0, y1 = min(xs), max(xs), min(ys), max(ys)
        wide = max(x1 - x0, max(zs) - min(zs))
        col = PANES
        # storey lines
        k = math.floor(y0 / 15) + 1
        while k * 15 < y1 - 0.5:
            yy = k * 15
            a = (X0 - (x0 + ox) * SC, Y0 - yy * SC)
            b = (X0 - (x1 + ox) * SC, Y0 - yy * SC)
            if cv.visible((a[0] + b[0]) / 2, a[1], d):
                dr.line([a, b], fill=(236, 236, 232), width=3)
            k += 1
        if x1 - x0 > 8:
            k = math.floor(x0 / 7.5) + 1
            while k * 7.5 < x1 - 0.5:
                xx = k * 7.5
                a = (X0 - (xx + ox) * SC, Y0 - y0 * SC)
                b = (X0 - (xx + ox) * SC, Y0 - y1 * SC)
                if cv.visible(a[0], (a[1] + b[1]) / 2, d):
                    dr.line([a, b], fill=(236, 236, 232), width=2)
                k += 1
        # a mullion in each bay
        if x1 - x0 > 1.5:
            nb = max(1, round((x1 - x0) / 7.5))
            for j in range(nb):
                xx = x0 + (j + 0.5) * (x1 - x0) / nb
                a = (X0 - (xx + ox) * SC, Y0 - y0 * SC)
                b = (X0 - (xx + ox) * SC, Y0 - y1 * SC)
                if cv.visible(a[0], (a[1] + b[1]) / 2, d):
                    dr.line([a, b], fill=col, width=1)
    # outlines where they are not behind something nearer
    for h, d, col in lines:
        cx = sum(p[0] for p in h) / len(h)
        cy = sum(p[1] for p in h) / len(h)
        if cv.visible(cx, cy, d):
            dr.line(h + [h[0]], fill=col, width=1)


def main():
    rows = data["layout"]["rows"]
    blds = {b["spec"]["name"]: b for b in data["buildings"]}
    chalet = chalet_parts()
    prefabM = prefab_m_parts()
    # panel geometry
    xr = max(r["x1"] for r in rows) + 12
    xl = min(r["x0"] for r in rows) - 12
    width = int((xr - xl) * SC) + 40
    planD = 72  # studs of plan
    # each row's elevation as tall as its tallest building (and Prefab M, 77.5) + a margin
    elevs = []
    for row in rows:
        hmax = 80
        for it in row["items"]:
            if it["kind"] == "kit":
                b = blds[it["name"]]
                for p in b["built"]:
                    hmax = max(hmax, max(v[1] for v in verts(p)) + 6)
        elevs.append(hmax)
    panels = [int((e + planD) * SC) + 120 for e in elevs]
    head = 150
    H = head + sum(panels) + 40
    img = Image.new("RGB", (width, H), BG)
    dr = ImageDraw.Draw(img)
    dr.text((20, 16), "City kit samples (78_citykit.lua, contract H1): small buildings of the city's own modular kit", font=FONTT, fill=(30, 30, 34))
    dr.text((20, 56), "Each panel one look: the FRONT ELEVATION of its row as seen from its street, the PLAN under it (from above, fronts at the bottom). "
                      "At the left of every row, for scale: today's Highstep chalet (10 parts), the kit's own Prefab M, a car (7 x 14.6), a player (2 x 5.4).", font=FONT, fill=(50, 50, 54))
    dr.text((20, 80), "Drawn from the kit's real output (78_citykit.lua built offline from fixes/kit_dump.json): true module boxes; glass light blue, the kit's trims and "
                      "frames as outlines, module seams as thin lines. Under each: footprint (studs), storeys, plan, roof, style, parts.", font=FONT, fill=(50, 50, 54))
    dr.text((20, 104), "Grid: 7.5 studs (the kit's module).   One storey = 15 studs; a door = 7.5.", font=FONT, fill=(90, 90, 96))
    for ri, row in enumerate(rows):
        top = head + sum(panels[:ri])
        elevH = elevs[ri]
        look = row["look"]
        land = data["looks"].get(look, {}).get("land", "")
        if look == "highstep":
            land = ("alpine as HIGHSTEP gets it: six of the rebuild's own buildings (one lot, two, three, the town hall), exactly as planned: "
                    "within the district's part budget (2 storeys, lean steps 14 .. 17)")
        dr.text((20, top + 4), look.upper(), font=FONTB, fill=(20, 20, 24))
        dr.text((20 + 12 * len(look) + 40, top + 10), land, font=FONTS, fill=(70, 70, 76))
        # elevation canvas
        eh = int(elevH * SC)
        cv = Canvas(width - 20, eh, SKY)
        X0 = (xr - 0) * SC + 10 - (xr - (xr)) * SC
        # (screen x = X0' - x * SC with X0' so that x = xr is at 10)
        X0 = 10 + xr * SC
        Y0 = eh - 6
        zf = row["zFront"]
        for it in row["items"]:
            cx = it["cx"]
            if it["kind"] == "chalet":
                draw_building(cv, chalet, cx, 15, "elev", X0, Y0)
            elif it["kind"] == "prefabM":
                draw_building(cv, prefabM, cx, 16.5, "elev", X0, Y0)
            elif it["kind"] == "car":
                draw_building(cv, [box("Car", "Part", (7, 4, 14.6), (0, 2, 7.3), col=(200, 40, 40), role="piece:Car")], cx, 0, "elev", X0, Y0)
            elif it["kind"] == "player":
                draw_building(cv, [box("Player", "Part", (2, 5.4, 1), (0, 2.7, 0.5), col=(240, 200, 40), role="piece:Player")], cx, 0, "elev", X0, Y0)
            else:
                b = blds[it["name"]]
                draw_building(cv, b["built"], cx, b["spec"]["d"] * (b["spec"].get("scale") or 1) / 2, "elev", X0, Y0)
        # ground line and the 7.5 grid ticks
        d2 = ImageDraw.Draw(cv.img)
        d2.rectangle([0, Y0, cv.w, eh], fill=GROUND)
        for k in range(0, int((xr - xl) / 7.5) + 2):
            x = X0 - (xr - k * 7.5) * SC
            d2.line([(x, Y0), (x, Y0 + 3)], fill=(150, 150, 146))
        img.paste(cv.img, (10, top + 34))
        # labels under the elevation
        ly = top + 34 + eh + 2
        for it in row["items"]:
            sx = 10 + X0 - it["cx"] * SC
            if it["kind"] == "kit":
                b = blds[it["name"]]
                pl = b["plan"]
                s = b["spec"]
                t1 = "%gx%g  %d st" % (s["w"], s["d"], s["storeys"])
                t2 = "%s %s %s" % (pl["kind"], pl["roof"], pl["style"])
                t3 = "%d parts" % b["nParts"]
            elif it["kind"] == "chalet":
                t1, t2, t3 = "today's chalet", "26x30 1 st", "10 parts"
            elif it["kind"] == "prefabM":
                t1, t2, t3 = "Prefab M", "32x32 5 st", "kit design"
            elif it["kind"] == "car":
                t1, t2, t3 = "", "car", ""
            else:
                t1, t2, t3 = "player", "", ""
            for j, t in enumerate((t1, t2, t3)):
                if t:
                    tw = dr.textlength(t, font=FONTS)
                    dr.text((sx - tw / 2, ly + j * 13), t, font=FONTS, fill=(40, 40, 44))
        # the plan
        ph = int(planD * SC)
        cvp = Canvas(width - 20, ph, (214, 216, 210))
        Yp = ph - 8
        for it in row["items"]:
            cx = it["cx"]
            if it["kind"] == "chalet":
                draw_building(cvp, chalet, cx, 15, "plan", X0, Yp)
            elif it["kind"] == "prefabM":
                draw_building(cvp, prefabM, cx, 16.5, "plan", X0, Yp)
            elif it["kind"] == "car":
                draw_building(cvp, [box("Car", "Part", (7, 4, 14.6), (0, 2, -10), col=(200, 40, 40), role="piece:Car")], cx, 0, "plan", X0, Yp)
            elif it["kind"] == "player":
                draw_building(cvp, [box("Player", "Part", (2, 5.4, 1), (0, 2.7, -6), col=(240, 200, 40), role="piece:Player")], cx, 0, "plan", X0, Yp)
            else:
                b = blds[it["name"]]
                draw_building(cvp, b["built"], cx, b["spec"]["d"] * (b["spec"].get("scale") or 1) / 2, "plan", X0, Yp)
        d3 = ImageDraw.Draw(cvp.img)
        d3.line([(0, Yp), (cvp.w, Yp)], fill=(240, 240, 236), width=2)
        img.paste(cvp.img, (10, top + 34 + eh + 44))
    # a scale bar
    y = H - 30
    dr.line([(20, y), (20 + 30 * SC, y)], fill=(20, 20, 20), width=3)
    dr.text((24 + 30 * SC, y - 8), "30 studs", font=FONTS, fill=(20, 20, 20))
    img.save(OUT)
    print("wrote", OUT, img.size)


main()
