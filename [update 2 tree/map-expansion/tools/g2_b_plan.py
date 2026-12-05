# Contract G2b: the picture reports/G2b.png, drawn from the design's own data (tools/g2_data/design.json and parts.json,
# written by g2_design.py --write), the place's measured road pieces at the sky road's foot (fixes/dump_junctions.json) and
# the column's rule (g2_kinds.updraft_fly: the same maths tools/g2_check.luau confirms on the real RaceFeatureController).
#   A  a START pad at a track (MUDLARK), plan          B  the START pad's lay-by at the sky road's foot, plan
#   C  the column: height against time, before / after D  the throw and the glide after, from the side (rings, deck)
#   python -I tools/g2_b_plan.py
import os, sys, json, math
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from PIL import Image, ImageDraw, ImageFont
import g2_design as GD
from g2_kinds import updraft_fly
from g2_geom import cross

HERE = os.path.dirname(os.path.abspath(__file__))
MX = os.path.dirname(HERE)
INK, GREY, LIGHT = (30, 32, 36), (150, 152, 156), (226, 228, 230)
NEW, NEW2, OLD = (226, 74, 51), (16, 150, 110), (120, 124, 132)
BG = (250, 250, 248)


def font(n, bold=False):
    for f in (("arialbd.ttf" if bold else "arial.ttf"), "segoeui.ttf", "DejaVuSans.ttf"):
        try:
            return ImageFont.truetype(f, n)
        except Exception:
            pass
    return ImageFont.load_default()


F12, F14, F16, F20, F26 = font(12), font(14), font(16), font(20, True), font(26, True)
img = Image.new("RGB", (2400, 1900), BG)
d = ImageDraw.Draw(img)
d.text((40, 24), "G2b: nothing starts by itself (the START pads)  /  the updraft throws you up fast, its rings boost", fill=INK, font=F26)
d.text((40, 60), "existing in grey, new in colour; drawn from tools/g2_data (the design) and fixes/dump_junctions.json (the road pieces measured in the place)", fill=GREY, font=F14)


def corners_xz(r):
    p, x, y = r["p"], r["x"], r["y"]
    z = cross(x, y)
    sx, sy, sz = r["s"]
    if r["k"] == "W":
        loc = [(i, -1, -1) for i in (-1, 1)] + [(i, -1, 1) for i in (-1, 1)] + [(i, 1, 1) for i in (-1, 1)]
    else:
        loc = [(i, j, k) for i in (-1, 1) for j in (-1, 1) for k in (-1, 1)]
    return [(p[0] + x[0] * i * sx / 2 + y[0] * j * sy / 2 + z[0] * k * sz / 2, p[2] + x[2] * i * sx / 2 + y[2] * j * sy / 2 + z[2] * k * sz / 2) for (i, j, k) in loc]


def hull(pts):
    pts = sorted(set((round(a, 3), round(b, 3)) for a, b in pts))
    if len(pts) < 3:
        return pts

    def turn(o, a, b):
        return (a[0] - o[0]) * (b[1] - o[1]) - (a[1] - o[1]) * (b[0] - o[0])
    lo, up = [], []
    for p in pts:
        while len(lo) >= 2 and turn(lo[-2], lo[-1], p) <= 0:
            lo.pop()
        lo.append(p)
    for p in reversed(pts):
        while len(up) >= 2 and turn(up[-2], up[-1], p) <= 0:
            up.pop()
        up.append(p)
    return lo[:-1] + up[:-1]


class View:
    # a plan panel: world (a, b) in a frame (origin O, axes u right, n up on the page) -> pixels
    def __init__(self, box, O, u, n, a0, a1, b0, b1):
        self.box, self.O, self.u, self.n = box, O, u, n
        self.a0, self.b0 = a0, b0
        self.k = min((box[2] - box[0]) / (a1 - a0), (box[3] - box[1]) / (b1 - b0))
        self.a1, self.b1 = a0 + (box[2] - box[0]) / self.k, b0 + (box[3] - box[1]) / self.k

    def ab(self, x, z):
        dx, dz = x - self.O[0], z - self.O[1]
        return dx * self.u[0] + dz * self.u[1], dx * self.n[0] + dz * self.n[1]

    def px(self, x, z):
        a, b = self.ab(x, z)
        return self.box[0] + (a - self.a0) * self.k, self.box[3] - (b - self.b0) * self.k

    def poly(self, pts, fill=None, outline=None, width=1):
        q = [self.px(x, z) for x, z in pts]
        if len(q) >= 3:
            d.polygon(q, fill=fill, outline=outline)
            if outline and width > 1:
                d.line(q + [q[0]], fill=outline, width=width)

    def circle(self, x, z, r, fill=None, outline=None, width=1):
        cx, cy = self.px(x, z)
        rr = r * self.k
        d.ellipse((cx - rr, cy - rr, cx + rr, cy + rr), fill=fill, outline=outline, width=width)

    def scale_bar(self, studs):
        x0, y0 = self.box[0] + 20, self.box[3] - 24
        d.line((x0, y0, x0 + studs * self.k, y0), fill=INK, width=3)
        d.text((x0, y0 - 20), "%d studs" % studs, fill=INK, font=F14)


def frame(box, title, sub):
    d.rectangle(box, outline=(200, 202, 206), width=2)
    d.text((box[0] + 4, box[1] - 52), title, fill=INK, font=F20)
    d.text((box[0] + 4, box[1] - 24), sub, fill=GREY, font=F14)


# a plan panel is drawn on its own image (so nothing spills over its edge) and pasted in
MAIN = d


def begin(box):
    global d
    sub = Image.new("RGB", (box[2] - box[0], box[3] - box[1]), BG)
    d = ImageDraw.Draw(sub)
    return sub, (0, 0, box[2] - box[0], box[3] - box[1])


def finish(sub, box):
    global d
    img.paste(sub, (box[0], box[1]))
    d = MAIN
    d.rectangle(box, outline=(200, 202, 206), width=2)


def label(x, y, text, col=INK, f=F14, anchor="la"):
    d.text((x, y), text, fill=col, font=f, anchor=anchor)


GROUP_COL = {"Deck": (176, 150, 124), "Paving": (198, 200, 204), "Body": (206, 204, 198), "Gates": (90, 92, 98), "Props": (120, 120, 124), "Signs": (90, 92, 98),
             "Lane": (198, 200, 204), "Pad": (150, 152, 158), "Landing": (198, 200, 204), "Fan": (170, 172, 178)}


def draw_place(V, pl, clip=None):
    for r in pl["parts"]:
        if r.get("t") == 1 or r.get("nw"):
            continue
        V.poly(hull(corners_xz(r)), fill=GROUP_COL.get(r.get("g"), (210, 210, 212)))
    for r in pl["parts"]:
        if not r.get("nw") or r.get("t") == 1:
            continue
        if r["n"] in ("StartBase", "LayBy"):
            V.poly(hull(corners_xz(r)), fill=(250, 214, 204), outline=NEW, width=2)
    for r in pl["parts"]:
        if r.get("nw") and r["n"] == "StartRing":
            V.circle(r["p"][0], r["p"][2], r["s"][1] / 2, fill=NEW)
        if r.get("nw") and r["n"] == "StartPad":
            V.circle(r["p"][0], r["p"][2], r["s"][1] / 2, fill=(244, 245, 247))


PARTS = {p["id"]: p for p in json.load(open(os.path.join(HERE, "g2_data", "parts.json")))["places"]}
places = {p.id: p for p in GD.build_all()}

# ---------------------------------------------------------------- A: MUDLARK
boxA = (40, 170, 1180, 900)
frame(boxA, "A  a START pad at a track: MUDLARK (plan)", "every one of the 25 places has one, beside its entry and off the way through; this one stands against the paddock")
P = places["TT_MUDLARK"]
F = P.F
subA, locA = begin(boxA)
VA = View(locA, (F.O[0], F.O[2]), (F.u[0], F.u[2]), (F.n[0], F.n[2]), -215, 150, -45, 150)
# the road (HeathRoad): its deck 28 wide along the frame's edge line
VA.poly([F.xz(-400, -28), F.xz(400, -28), F.xz(400, 0), F.xz(-400, 0)], fill=(168, 170, 174))
label(*VA.px(*F.xz(-250, -14)), "HeathRoad", (250, 250, 250), F14, "lm")
draw_place(VA, PARTS["TT_MUDLARK"])
pad = P.row["pad"]["p"]
gate = P.row["cps"][-1]["box"]["p"]
x, y = VA.px(pad[0], pad[2])
label(x + 36, y + 70, "START pad: stop on it (under 5 studs/s for 1 s):", NEW, F16, "ra")
label(x + 36, y + 92, "a ring fills round it = ARMED for MUDLARK,", NEW, F16, "ra")
label(x + 36, y + 114, "while you stand there and 20 s after you leave", NEW, F16, "ra")
gx, gy = VA.px(gate[0], gate[2])
d.line((x, y, gx, gy), fill=NEW2, width=3)
d.ellipse((gx - 9, gy - 9, gx + 9, gy + 9), outline=NEW2, width=4)
label(gx + 16, gy - 34, "the start / finish arch: an ARMED car's", NEW2, F16)
label(gx + 16, gy - 12, "pass starts the lap; any other car: nothing", NEW2, F16)
VA.scale_bar(50)
finish(subA, boxA)

# ---------------------------------------------------------------- B: the sky road's foot
boxB = (1220, 170, 2360, 900)
frame(boxB, "B  SKY CLIMB's START pad: a lay-by at the sky road's foot (plan, north up)", "the road up is a highway with a barrier on both edges and no shoulder: one barrier piece goes, a slab stands outside it")
subB, locB = begin(boxB)
VB = View(locB, (2025.0, 2330.0), (1.0, 0.0), (0.0, -1.0), -165, 165, -112, 112)
dump = json.load(open(os.path.join(MX, "fixes", "dump_junctions.json")))
# the Coast highway (a band along z = 2225, 66 wide) and the sea
VB.poly([(1800, 2192), (2250, 2192), (2250, 2258), (1800, 2258)], fill=(168, 170, 174))
VB.poly([(1800, 2420), (2250, 2420), (2250, 2600), (1800, 2600)], fill=(206, 226, 240))
label(*VB.px(1885, 2225), "the Coast highway", (250, 250, 250), F14, "lm")
label(*VB.px(1885, 2432), "the sea (the road goes on over it on piers)", (90, 120, 150), F14, "lm")
for e in dump:
    p = e.get("p")
    if not p or abs(p[0] - 2025) > 150 or not (2200 < p[2] < 2460):
        continue
    r = e["r"]
    rec = {"p": p, "x": [r[0], r[3], r[6]], "y": [r[1], r[4], r[7]], "s": e["s"], "k": "W" if e["c"] == "WedgePart" else "B"}
    k = e.get("k")
    if k == "deck":
        VB.poly(hull(corners_xz(rec)), fill=(182, 184, 188))
for e in dump:
    p = e.get("p")
    if not p or abs(p[0] - 2025) > 150 or not (2200 < p[2] < 2460):
        continue
    r = e["r"]
    rec = {"p": p, "x": [r[0], r[3], r[6]], "y": [r[1], r[4], r[7]], "s": e["s"], "k": "B"}
    k = e.get("k")
    if k == "slip":
        VB.poly(hull(corners_xz(rec)), fill=(150, 152, 158))
    elif k == "barrier":
        cut = abs(p[0] - 1991.2) < 1 and abs(p[2] - 2323.7) < 2
        VB.poly(hull(corners_xz(rec)), fill=(255, 190, 180) if cut else (70, 72, 78), outline=NEW if cut else None, width=2)
S = places["TT_SKYCLIMB"]
draw_place(VB, PARTS["TT_SKYCLIMB"])
pad = S.row["pad"]["p"]
x, y = VB.px(pad[0], pad[2])
label(x - 16, y + 62, "the lay-by (26 x 28.5, flush with the deck)", NEW, F16, "ra")
label(x - 16, y + 84, "and the START pad on it", NEW, F16, "ra")
cx, cy = VB.px(1991.2, 2323.7)
label(cx - 60, cy - 120, "this barrier piece (32 long) is taken out", NEW, F16, "ra")
label(cx - 60, cy - 98, "and kept; \"unpatch\" / \"undo\" put it back", NEW, F16, "ra")
d.line((cx - 56, cy - 86, cx - 4, cy - 30), fill=NEW, width=2)
label(*VB.px(1960, 2262), "the exit lane off the Coast", GREY, F14, "ra")
label(*VB.px(2082, 2262), "the merge lane", GREY, F14, "la")
# the arch contract G2 built (70 along) and the run's start gate (140 along)
for nm, s_at, col, txt in (("arch", 70.0, OLD, "the arch as built (scenery now)"), ("gate", 140.0, NEW2, "the run's start gate (a counting plane,|nothing built): only an ARMED car|starts the sprint here")):
    t = s_at / 115.0
    px_, pz_ = 2020 + (2026.1 - 2020) * min(t, 1.0), 2224.65 + (2339.5 - 2224.65) * min(t, 1.0)
    if t > 1.0:
        px_, pz_ = 2026.1 + (2021.0 - 2026.1) * (s_at - 115) / 90.6, 2339.5 + (2430 - 2339.5) * (s_at - 115) / 90.6
    a, b = VB.px(px_ - 36, pz_), VB.px(px_ + 36, pz_)
    d.line((a[0], a[1], b[0], b[1]), fill=col, width=5)
    for li, line in enumerate(txt.split("|")):
        label(b[0] + 12, b[1] - 9 + 20 * li, line, col, F14)
VB.scale_bar(50)
finish(subB, boxB)

# ---------------------------------------------------------------- C: height against time
boxC = (110, 1040, 1100, 1800)
frame((40, 1010, 1180, 1860), "C  the updraft's column: height over the grille against time (from a stop on the grille)", "the same rule the real RaceFeatureController runs (tools/g2_check.luau: before 4.00 s, after 1.28 s to the top ring, DUST DEVIL)")
U = places["UP_DUSTDEVIL"].updraft
rec_new, rec_old = [], []
o_new = updraft_fly(U, 0.0, 0.0, record=rec_new)
o_old = updraft_fly(U, 0.0, 0.0, legacy=True, record=rec_old)
TMAX, HMAX = 6.0, 125.0


def cpx(t, h):
    return boxC[0] + t / TMAX * (boxC[2] - boxC[0]), boxC[3] - h / HMAX * (boxC[3] - boxC[1])


for t in range(0, 7):
    a, b = cpx(t, 0), cpx(t, HMAX)
    d.line((a[0], a[1], b[0], b[1]), fill=LIGHT, width=1)
    label(a[0], a[1] + 8, "%d s" % t, GREY, F14, "ma")
for h in range(0, 121, 20):
    a, b = cpx(0, h), cpx(TMAX, h)
    d.line((a[0], a[1], b[0], b[1]), fill=LIGHT, width=1)
    label(a[0] - 10, a[1], "%d" % h, GREY, F14, "rm")
ring_h = U["Hc"] - 6
a, b = cpx(0, ring_h), cpx(TMAX, ring_h)
d.line((a[0], a[1], b[0], b[1]), fill=(214, 170, 60), width=3)
label(b[0] - 6, b[1] - 22, "the gold ring, %d up" % ring_h, (170, 130, 30), F14, "ra")
a, b = cpx(0, U["Hc"] - 20 - 2), cpx(TMAX, U["Hc"] - 20 - 2)
d.line((a[0], a[1], b[0], b[1]), fill=(230, 200, 190), width=1)
label(b[0] - 6, b[1] + 4, "the lift eases off from here (the last 20 studs)", (200, 140, 120), F12, "ra")
for rec, col, w in ((rec_old, OLD, 4), (rec_new, NEW, 5)):
    pts = [cpx(t, min(y, HMAX)) for (t, x, y, vy) in rec if t <= TMAX and abs(x) < 29.5 and y <= HMAX - 3]
    d.line(pts, fill=col, width=w, joint="curve")
tn, to = o_new["top"][0], o_old["top"][0]
a = cpx(tn, ring_h)
d.ellipse((a[0] - 8, a[1] - 8, a[0] + 8, a[1] + 8), outline=NEW, width=4)
label(a[0] + 16, a[1] + 14, "AFTER: %.2f s to the ring (95 studs/s at most," % tn, NEW, F16)
label(a[0] + 16, a[1] + 36, "moving from the first frame, %.0f studs/s as it" % o_new["top"][1], NEW, F16)
label(a[0] + 16, a[1] + 58, "passes the ring, at rest 4 over it)", NEW, F16)
a = cpx(to, ring_h)
d.ellipse((a[0] - 8, a[1] - 8, a[0] + 8, a[1] + 8), outline=OLD, width=4)
label(a[0] + 14, a[1] + 14, "BEFORE: %.2f s" % to, OLD, F16)
label(a[0] + 14, a[1] + 36, "(30 studs/s at most; it then", OLD, F16)
label(a[0] + 14, a[1] + 58, "sailed on over the column's top)", OLD, F16)

# ---------------------------------------------------------------- D: the throw and the glide, from the side
boxD = (1290, 1040, 2330, 1800)
frame((1220, 1010, 2360, 1860), "D  after: the throw and the glide from the side (no BOOST held)", "the rings stand where they were built; each is a BOOST ring now: no cash, a push (the speed after each is written at it)")
XMAX = 860.0


def dpx(x, h):
    return boxD[0] + (x + 40) / (XMAX + 40) * (boxD[2] - boxD[0]), boxD[3] - 40 - h / HMAX * (boxD[3] - boxD[1] - 40)


a, b = dpx(-40, 0), dpx(XMAX, 0)
d.line((a[0], a[1], b[0], b[1]), fill=GREY, width=3)
a, b = dpx(U["deck"][0], 0), dpx(U["deck"][1], 0)
d.rectangle((a[0], a[1] - 6, b[0], b[1] + 6), fill=(198, 200, 204), outline=INK)
label((a[0] + b[0]) / 2, a[1] + 12, "the landing deck (the pay is the landing alone)", INK, F14, "ma")
a, b = dpx(-29, 0), dpx(29, U["Hc"] + 1)
d.rectangle((a[0], b[1], b[0], a[1]), outline=(120, 200, 230), width=2)
label(b[0] + 6, b[1] + 2, "the column", (60, 150, 190), F14)
a, b = dpx(-20, ring_h), dpx(20, ring_h)
d.line((a[0], a[1], b[0], b[1]), fill=(214, 170, 60), width=5)
pts = [dpx(x, y) for (t, x, y, vy) in rec_new]
d.line(pts, fill=NEW, width=4, joint="curve")
caps = U["col"]["Rings"]
label(*dpx(34, ring_h + 12), "top ring: out along the glide to %d studs/s" % caps[0][2], NEW, F14)
for i, (rx, ry) in enumerate(U["rings"]):
    a, b = dpx(rx, ry - 16), dpx(rx, ry + 16)
    d.line((a[0], a[1], b[0], b[1]), fill=(60, 150, 190), width=5)
    label(a[0] + 8, b[1] - 6, "to %d" % caps[i + 1][2], NEW, F14)
ld = o_new["land"]
a = dpx(ld[0], 0)
label(a[0], a[1] - 40, "down %.0f out, %.0f along / %.0f down" % (ld[0], ld[1], -ld[2]), NEW, F14, "ma")
for x in range(0, 801, 200):
    a = dpx(x, 0)
    label(a[0], a[1] + 30, "%d" % x, GREY, F12, "ma")
label(boxD[2] - 4, boxD[3] - 4, "studs along the glide", GREY, F12, "rd")

out = os.path.join(MX, "reports", "G2b.png")
img.save(out)
print("written", out, "before %.2f s, after %.2f s" % (to, tn))
