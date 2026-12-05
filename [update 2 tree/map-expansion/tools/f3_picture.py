# tools/f3_picture.py (contract F3): reports/F3_lanes.png from the road data: a highway's cross-section before / after
# (deck, barriers, paint, lane middles, a traffic car in every lane) and one slip junction top-down before / after
# (decks, lane lines, the exit / merge ramps, the AI cars there at three moments), drawn from
# tools/f3_traffic.luau "dump" output (src = today, stage = the new numbers).
#   python -I tools/f3_picture.py <dump_src.json> <dump_stage.json> <out.png>
import json, math, sys
from PIL import Image, ImageDraw, ImageFont

src = json.load(open(sys.argv[1]))
new = json.load(open(sys.argv[2]))
out = sys.argv[3]

W, H = 2000, 1500
img = Image.new("RGB", (W, H), (24, 26, 30))
d = ImageDraw.Draw(img)
try:
    font = ImageFont.truetype("arial.ttf", 22)
    small = ImageFont.truetype("arial.ttf", 16)
    big = ImageFont.truetype("arialbd.ttf", 30)
except OSError:
    font = small = big = ImageFont.load_default()

ASPH = (78, 78, 82)
BARR = (181, 181, 185)
WHITE = (214, 220, 228)
YEL = (222, 172, 58)
CAR = (95, 227, 255)
CAR2 = (255, 140, 90)
GRASS = (46, 64, 44)
TEXT = (230, 232, 236)
DIM = (150, 154, 160)

d.text((40, 24), "F3: highway lanes, today (6 x 11) and staged (4 x 15, centre strip 2)", font=big, fill=TEXT)
d.text((40, 64), "Drawn from RoadNetwork (src/ and fixes/stage_lanes) and the planner's own cars (tools/f3_traffic.luau dump)", font=small, fill=DIM)


# ---------------- cross-sections ----------------
def section(x0, y0, w, title, lanes, lines, lanesLabel):
    # deck -33..33 plus barriers 33..35 each side; scale px per stud
    s = w / 76.0
    cx = x0 + w / 2
    d.text((x0, y0 - 40), title, font=font, fill=TEXT)
    top = y0 + 60
    def X(v):
        return cx + v * s
    d.rectangle([X(-38), top + 22, X(38), top + 60], fill=GRASS)
    d.rectangle([X(-33), top, X(33), top + 22], fill=ASPH)
    for side in (-1, 1):
        a, b = sorted([X(side * 33), X(side * 35)])
        d.rectangle([a, top - 40, b, top + 22], fill=BARR)
    # paint
    def stripe(v, wd, col, dash=False):
        a, b = X(v - wd / 2), X(v + wd / 2)
        d.rectangle([a, top - 4, max(b, a + 2), top + 2], fill=col)
    for v in (31.5, -31.5):
        stripe(v, 0.6, WHITE)
    for v in (0.7, -0.7):
        stripe(v, 0.45, YEL)
    for v in lines:
        stripe(v, 0.5, WHITE)
        stripe(-v, 0.5, WHITE)
    # cars (7.2 wide, 4.5 tall) on each lane middle
    for v in lanes:
        a, b = X(v - 3.6), X(v + 3.6)
        d.rounded_rectangle([a, top - 34, b, top - 6], radius=6, fill=CAR if v > 0 else CAR2)
    # lane widths annotated
    d.text((x0, top + 75), lanesLabel, font=small, fill=TEXT)
    # scale ticks every 11 studs from the centre
    for v in range(-33, 34, 11 if len(lanes) == 6 else 1):
        pass
    for v in sorted(set([0] + [round(l, 2) for l in lines] + [-round(l, 2) for l in lines] + [31.5, -31.5])):
        d.line([X(v), top + 22, X(v), top + 30], fill=DIM)
        lab = ("%g" % v)
        d.text((X(v) - 10, top + 32), lab, font=small, fill=DIM)
    # gaps between a car and the paint each side, for the outer and inner lane
    return s


def lanesOf(dump):
    return [l for l in dump["lanes"]]


ls, lsN = lanesOf(src), lanesOf(new)
section(60, 150, 880, "TODAY: 6 lanes x 11 (66 deck, edge to edge)", ls, src["lines"],
        "lanes 11 wide, a 7.2-wide car has 1.9 each side; the outer lane between paint 22.25 .. 31.2 = 8.95")
section(1060, 150, 880, "STAGED: 4 lanes x 15, centre strip 2 (the double yellow)", lsN, new["lines"],
        "lanes 15 wide, 3.9 each side; painted lanes 0.93 .. 15.75 = 14.8 and 16.25 .. 31.2 = 14.95")


# ---------------- junction top-down ----------------
def junction(X0, Y0, w, h, dump, title):
    global d
    main = d
    main.text((X0, Y0 - 34), title, font=font, fill=TEXT)
    sub = Image.new("RGB", (w, h), GRASS)
    d = ImageDraw.Draw(sub)
    x0, y0 = 0, 0
    cx, cz = dump["centre"]
    R = 230.0
    s = min(w, h) / (2 * R)
    def P(x, z):
        return (x0 + w / 2 + (x - cx) * s, y0 + h / 2 + (z - cz) * s)
    def inside(p):
        return x0 - 5 <= p[0] <= x0 + w + 5 and y0 - 5 <= p[1] <= y0 + h + 5
    def offs(a, b, o):
        ax, az = a
        bx, bz = b
        dx, dz = bx - ax, bz - az
        L = math.hypot(dx, dz) or 1
        rx, rz = -dz / L, dx / L  # right of a->b (Roblox: look x up = (-dz, dx)?)
        # Roblox right of travel: lookVector x up; look (dx,0,dz) x (0,1,0) = (-dz*1 ... ) -> (-(dz), 0, dx)?
        return (ax + rx * o, az + rz * o), (bx + rx * o, bz + rz * o)
    def poly(pts, col):
        q = [P(*p) for p in pts]
        d.polygon(q, fill=col)
    # decks
    for e in dump["edges"]:
        a, b = e["a"], e["b"]
        hw = e["width"] / 2
        p1, p2 = offs(a, b, -hw)
        p3, p4 = offs(a, b, hw)
        poly([p1, p2, p4, p3], ASPH)
    for sl in dump["slips"]:
        pts = sl["pts"]
        for i in range(len(pts) - 1):
            a, b = pts[i], pts[i + 1]
            p1, p2 = offs(a, b, -7)
            p3, p4 = offs(a, b, 7)
            poly([p1, p2, p4, p3], ASPH)
    # paint: highway edge lines, yellow, lane lines (dashed 12 / 40 along each edge); roads: edge lines and centre
    for e in dump["edges"]:
        a, b = e["a"], e["b"]
        hw = e["width"] / 2
        L = math.hypot(b[0] - a[0], b[1] - a[1])
        if e["kind"] == "highway":
            for o, col in ((hw - 1.5, WHITE), (-(hw - 1.5), WHITE), (0.7, YEL), (-0.7, YEL)):
                q1, q2 = offs(a, b, o)
                d.line([P(*q1), P(*q2)], fill=col, width=2)
            for o in (e.get("lines") or [11, 22]):
                for sgn in (1, -1):
                    q1, q2 = offs(a, b, sgn * o)
                    k = 0.0
                    while k < L:
                        u0, u1 = k / L, min(1, (k + 12) / L)
                        r1 = (q1[0] + (q2[0] - q1[0]) * u0, q1[1] + (q2[1] - q1[1]) * u0)
                        r2 = (q1[0] + (q2[0] - q1[0]) * u1, q1[1] + (q2[1] - q1[1]) * u1)
                        d.line([P(*r1), P(*r2)], fill=WHITE, width=2)
                        k += 40
        else:
            for o in (hw - 1.5, -(hw - 1.5)):
                q1, q2 = offs(a, b, o)
                d.line([P(*q1), P(*q2)], fill=WHITE, width=1)
    for sl in dump["slips"]:
        d.line([P(*p) for p in sl["pts"]], fill=(120, 200, 120), width=1)
    # cars (three moments 11 s apart: the later the brighter)
    ts = sorted(set(c["t"] for c in dump["cars"]))
    for c in dump["cars"]:
        k = ts.index(c["t"])
        col = tuple(int(v * (0.55 + 0.225 * k)) for v in CAR)
        lx, lz = c["lx"], c["lz"]
        n = math.hypot(lx, lz) or 1
        lx, lz = lx / n, lz / n
        rx, rz = -lz, lx
        hl, hw = c["l"] / 2, c["w"] / 2
        pts = []
        for sx, sz in ((hl, hw), (hl, -hw), (-hl, -hw), (-hl, hw)):
            pts.append(P(c["x"] + lx * sx + rx * sz, c["z"] + lz * sx + rz * sz))
        if all(inside(p) for p in pts):
            d.polygon(pts, fill=col)
    # scale bar 50 studs
    bx, by = x0 + 20, y0 + h - 30
    d.rectangle([bx, by, bx + 50 * s, by + 6], fill=TEXT)
    d.text((bx, by - 24), "50 studs", font=small, fill=TEXT)
    d.text((x0 + 20, y0 + 12), "node %s; cars at three moments 11 s apart" % dump["node"], font=small, fill=TEXT)
    img.paste(sub, (X0, Y0))
    d = main


junction(60, 560, 880, 880, src, "TODAY: a ring junction with its exit and merge ramps")
junction(1060, 560, 880, 880, new, "STAGED: the same junction (ramps as laid, pinned at 27.5)")
img.save(out)
print("written", out, img.size)
