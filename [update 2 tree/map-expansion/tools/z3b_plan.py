r"""tools/z3b_plan.py (contract Zb / Z3b, 2026-11-23; the relief revision of the same day): the plan pictures, drawn from
the design's own data.
  reports/Z3b_plan.png      TODAY (Coral Key's west as built) beside the district RE-LAID ("Sea Fan"), one scale, top down,
                            north up: what stands in grey, what is new in colour, the district's outline in red
  reports/Z3b_plan_big.png  the district alone at twice the scale: every street's name and width, the block kinds, every
                            building's footprint turned to its street, the lagoon and its three bridges, the furnished square,
                            every junction's height
  reports/Z3b_relief.png    (contract G1) the plan coloured by height with contour lines; four street profiles (length
                            against height, the under / over crossing drawn); one section through the district along Lagoon
                            Way, and the underpass at true scale with a car

    python -I tools/z3b_plan.py <out_dir> <south_dump.json> <z3b_dump.json> <place.json> <reports_dir>
"""
import json
import math
import os
import sys

from PIL import Image, ImageDraw, ImageFont

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from z3b_geom import deck, sub, unit, length, add, mul, lerp, polar, rect  # noqa: E402

OUT, DUMP0, DUMP1, PLACE, REP = sys.argv[1:6]
Z = json.load(open(os.path.join(OUT, "z3b_district.json")))
B = json.load(open(os.path.join(OUT, "z3b_blocks.json")))
GJ = json.load(open(os.path.join(OUT, "z3b_ground.json")))
D0 = json.load(open(DUMP0))
D1 = json.load(open(DUMP1))
PL = json.load(open(PLACE))
F = tuple(Z["F"])
LAG = Z["lagoon"]
SEAM = [(D1["z3b"]["seam"][i], D1["z3b"]["seam"][i + 1]) for i in range(0, len(D1["z3b"]["seam"]), 2)]
NEW = {c["name"] for c in Z["chains"]}
GONE = set(Z["gone"])


def font(size, bold=False):
    for f in (("arialbd.ttf" if bold else "arial.ttf"), ("segoeuib.ttf" if bold else "segoeui.ttf")):
        try:
            return ImageFont.truetype(os.path.join(r"C:\Windows\Fonts", f), size)
        except OSError:
            pass
    return ImageFont.load_default()


BG = (18, 21, 26)
GROUND = (34, 39, 44)
ROAD_GREY = (96, 100, 108)
WALK_GREY = (62, 66, 74)
BLD_GREY = (74, 80, 92)
TREE_GREY = (54, 76, 60)
SEAMC = (255, 64, 64)
MARK = (255, 90, 255)
COL = {5: (255, 168, 48), 4: (64, 200, 255), 3: (176, 150, 255), 2: (120, 226, 120), 1: (250, 110, 200)}
KIND = {"court": (112, 84, 70), "deco": (66, 104, 70), "terrace": (96, 86, 64), "yard": (118, 96, 78), "carpark": (54, 58, 70),
        "garden": (48, 106, 62), "lagoonhead": (52, 112, 76), "square": (70, 112, 74), "waterfront": (108, 100, 90), "lido": (150, 136, 96),
        "hotelrow": (60, 104, 92), "resort": (58, 96, 104), "verge": (44, 78, 52)}
KIND_TAG = {"court": "COURT", "deco": "GARDEN COURT", "terrace": "TERRACE", "yard": "YARD", "carpark": "CAR PARK", "garden": "GARDEN",
            "lagoonhead": "LAGOON PARK", "square": "", "waterfront": "WATERFRONT", "lido": "LIDO", "hotelrow": "HOTEL ROW",
            "resort": "RESORT", "verge": "verge"}
KIND_NAME = {"court": "court: a U of buildings round a paved court", "deco": "garden court: a U round a garden", "terrace": "terrace: a row to each street",
             "yard": "yard: a pair round a small court", "carpark": "car park: buildings and bays", "garden": "garden: lawns, palms, a few buildings",
             "lagoonhead": "lagoon park: the lagoon's end, built round", "square": "the square: fountain + the Sea Fan, bandshell, benches, lamps", "waterfront": "waterfront: backs on the lagoon",
             "lido": "lido: sand, umbrellas, palms", "hotelrow": "hotel row: pairs round pool decks", "resort": "resort: an L round a pool court, a car park",
             "verge": "verge to the ring road: palms"}
BLD = (240, 172, 118)
BLD_EDGE = (124, 74, 44)
WALK = (158, 154, 144)
BRIDGE_WALK = (236, 236, 228)
TREE = (72, 178, 94)
SAND = (214, 196, 142)
WATER = (44, 118, 180)
PAVE = {"court": (190, 160, 132), "yard": (176, 150, 126), "carpark": (70, 72, 80), "hotelrow": (214, 206, 188), "resort": (214, 206, 188)}


def inside(poly, p):
    ins = False
    for i in range(len(poly)):
        a, b = poly[i], poly[(i + 1) % len(poly)]
        if (a[1] > p[1]) != (b[1] > p[1]):
            x = a[0] + (b[0] - a[0]) * (p[1] - a[1]) / (b[1] - a[1])
            if p[0] < x:
                ins = not ins
    return ins


def chain_quads(c):
    """a dump's chain (points x, y, z) as 40_roads lays its deck"""
    pts = [(p[0], 0.0, p[2]) for p in c["pts"]]
    if len(pts) < 2:
        return []
    return deck(pts, c["width"], c.get("trim0"), c.get("trim1"), False, c.get("closed", False))[2]


def new_quads(ch):
    """a new chain (points x, z): its deck, each chord at its own two widths where they change (the spine's flares)"""
    pts = [(p[0], 0.0, p[1]) for p in ch["pts"]]
    if not ch.get("widths"):
        return deck(pts, ch["width"], ch.get("trim0"), ch.get("trim1"), False)[2]
    q = deck(pts, max(ch["widths"]), ch.get("trim0"), ch.get("trim1"), False)[2]
    w = ch["widths"]
    out = []
    for i, quad in enumerate(q):
        if i < len(w) - 1 and (w[i] < max(w) or w[i + 1] < max(w)):
            a, b = ch["pts"][i], ch["pts"][i + 1]
            if i == 0 and ch.get("trim0"):
                a = add(a, mul(unit(sub(b, a)), ch["trim0"]))
            if i == len(w) - 2 and ch.get("trim1"):
                b = add(b, mul(unit(sub(a, b)), ch["trim1"]))
            d = unit(sub(b, a))
            r = (-d[1], d[0])
            out.append([add(a, mul(r, -w[i] / 2)), add(a, mul(r, w[i] / 2)), add(b, mul(r, w[i + 1] / 2)), add(b, mul(r, -w[i + 1] / 2))])
        else:
            out.append(quad)
    return out


def part_poly(p):
    x, z = p[3], p[5]
    R = p[6:15]
    sx, sz = p[15], p[17]
    return [(x + R[0] * a * sx / 2 + R[2] * b * sz / 2, z + R[6] * a * sx / 2 + R[8] * b * sz / 2) for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1))]


def lagoon_poly(halfw, step=0.5):
    """the lagoon's band (its middle line the arc at LAG.r, +-span, round caps) widened to halfw each side"""
    r, sp = LAG["r"], LAG["span"]
    out = []
    n = int(2 * sp / step)
    for k in range(n + 1):
        out.append(polar(F, r + halfw, -sp + 2 * sp * k / n))
    for sgn in (1, -1):
        e = polar(F, r, sgn * sp)
        u = unit(sub(e, F))
        t = unit(sub(polar(F, r, sgn * (sp + 1)), e))
        for k in range(1, 24):
            ph = math.pi * k / 24
            out.append(add(e, add(mul(u, halfw * math.cos(ph)), mul(t, halfw * math.sin(ph)))))
        if sgn == 1:
            for k in range(n + 1):
                out.append(polar(F, r - halfw, sp - 2 * sp * k / n))
    return out


owners = PL["owners"]
SIDEWALKS = [part_poly(p) for p in PL["parts"] if owners[p[0]].startswith("MXLand.SidewalksC")]
SLIPS = [part_poly(p) for p in PL["parts"] if owners[p[0]].startswith("Roads.SlipRoads") and p[2] == "SlipRoad"]
FILL = []
for m in PL["models"]:
    cx, cz, ux, uz, hw, hd = m["rect"]
    FILL.append(rect(cx, cz, ux, uz, hw, hd))
PALMS = [(t["x"], t["z"]) for t in PL["trees"]]
MARKS = [("bank", (7329, 6100)), ("store coral1", (7533, 5618)), ("REEF", (7426, 6208)), ("KAI", (7783, 6083)), ("FINN", (7474, 5330))]


class Canvas:
    def __init__(self, img, x0, z0, s, ox, oy, w, h):
        self.d = ImageDraw.Draw(img)
        self.img = img
        self.x0, self.z0, self.s, self.ox, self.oy, self.w, self.h = x0, z0, s, ox, oy, w, h

    def px(self, p):
        return (self.ox + (p[0] - self.x0) / self.s, self.oy + (p[1] - self.z0) / self.s)

    def visible(self, pts, pad=40):
        xs = [p[0] for p in pts]
        zs = [p[1] for p in pts]
        return max(xs) > self.x0 - pad and min(xs) < self.x0 + self.w * self.s + pad and max(zs) > self.z0 - pad and min(zs) < self.z0 + self.h * self.s + pad

    def poly(self, pts, fill, outline=None, width=1):
        if self.visible(pts):
            self.d.polygon([self.px(p) for p in pts], fill=fill, outline=outline, width=width)

    def line(self, pts, fill, width):
        self.d.line([self.px(p) for p in pts], fill=fill, width=max(1, int(round(width))), joint="curve")

    def dot(self, p, r, fill):
        if self.visible([p]):
            q = self.px(p)
            self.d.ellipse([q[0] - r, q[1] - r, q[0] + r, q[1] + r], fill=fill)

    def circle(self, p, r_studs, fill, outline=None):
        q = self.px(p)
        r = r_studs / self.s
        self.d.ellipse([q[0] - r, q[1] - r, q[0] + r, q[1] + r], fill=fill, outline=outline)

    def text(self, p, s, fill, f, anchor="mm"):
        self.d.text(self.px(p), s, fill=fill, font=f, anchor=anchor)


def draw_today(cv):
    for w in SIDEWALKS:
        cv.poly(w, WALK_GREY)
    for c in D0["chains"]:
        for q in chain_quads(c):
            cv.poly(q, ROAD_GREY)
    for q in SLIPS:
        cv.poly(q, ROAD_GREY)
    for f in FILL:
        cv.poly(f, BLD_GREY, outline=(52, 56, 64))
    for p in PALMS:
        cv.dot(p, 1.3, TREE_GREY)


def draw_standing_after(cv):
    """what stands after the re-lay: everything outside the district, the standing roads round and through its edge"""
    for w in SIDEWALKS:
        c = (sum(p[0] for p in w) / 4, sum(p[1] for p in w) / 4)
        if not inside(SEAM, c):
            cv.poly(w, WALK_GREY)
    for c in D1["chains"]:
        if c["name"] in NEW:
            continue
        for q in chain_quads(c):
            cv.poly(q, ROAD_GREY)
    for q in SLIPS:
        cv.poly(q, ROAD_GREY)
    for f in FILL:
        c = (sum(p[0] for p in f) / 4, sum(p[1] for p in f) / 4)
        if not inside(SEAM, c):
            cv.poly(f, BLD_GREY, outline=(52, 56, 64))
    for p in PALMS:
        if not inside(SEAM, p):
            cv.dot(p, 1.3, TREE_GREY)


def draw_new(cv, big=False):
    for b in B["blocks"]:
        cv.poly(b["kerb"], WALK)
        if b.get("lot"):
            cv.poly(b["lot"], KIND[b["kind"]])
    for g in B["grass"]:
        cv.poly(g["poly"], (58, 124, 70))
    for g in B["sand"]:
        cv.poly(g["poly"], SAND)
    for pv in B["pavings"]:
        cv.poly(pv["poly"], PAVE.get(pv["kind"], (170, 160, 146)))
    for pl in B["pools"]:
        ux, uz = -pl["f"][1], pl["f"][0]
        cv.poly(rect(pl["c"][0], pl["c"][1], ux, uz, pl["w"] / 2, pl["d"] / 2), (226, 220, 204))
        cv.poly(rect(pl["c"][0], pl["c"][1], ux, uz, pl["pool"][0] / 2, pl["pool"][1] / 2), (80, 190, 230))
    if big:
        for by in B["bays"]:
            cv.line([by["a"], by["b"]], (150, 150, 156), 1)
    # the lagoon: its sand banks, its water
    cv.poly(lagoon_poly(LAG["half"]), SAND)
    cv.poly(lagoon_poly(LAG["water"]), WATER)
    # the square: paths, plaza, fountain with the Sea Fan, the bandshell
    SQ = B["square"]
    for pth in SQ["paths"]:
        cv.line([pth["a"], pth["b"]], (228, 216, 192), pth["w"] / cv.s)
    cv.circle(SQ["c"], SQ["plaza"], (232, 222, 200))
    cv.circle(SQ["c"], SQ["fountain"], (70, 180, 222))
    for k in range(9):
        a = math.radians(-60 + 15 * k)
        cv.line([SQ["c"], add(SQ["c"], (-math.cos(a) * 16, math.sin(a) * 16))], (255, 140, 90), max(1, 2.2 / cv.s))
    bs = SQ["bandshell"]
    cv.poly(rect(bs["c"][0], bs["c"][1], -bs["f"][1], bs["f"][0], bs["w"] / 2, bs["d"] / 2), (246, 240, 226), outline=(150, 140, 120))
    # sidewalks (the bridges' walks lighter)
    for wq in B["walks"]:
        cv.poly(wq["q"], BRIDGE_WALK if wq["bridge"] else WALK)
    # the new decks, lowest rank first
    for ch in sorted(Z["chains"], key=lambda c: c["rank"]):
        for q in new_quads(ch):
            cv.poly(q, COL[ch["rank"]])
    for x in B["buildings"]:
        cv.poly(x["fp"], BLD, outline=BLD_EDGE)
    tr = max(1.4, 3.2 / cv.s)
    for t in B["trees"] + B["kerb"]:
        cv.dot(t["p"], tr, TREE)
    if big:
        for pp in B["props"]:
            col = {"lamp": (255, 236, 120), "bench": (196, 128, 70), "umbrella": (255, 96, 96)}[pp["kind"]]
            cv.dot(pp["p"], 2.0, col)
    for j in Z["junctions"]:
        if j["lit"]:
            cv.dot(j["p"], 6 if big else 4, (255, 60, 60))
    # the cutting's retaining walls (dark), the jump's run-out bars (white)
    for wl in GJ["walls"]:
        hw = wl["thick"] / 2
        a, b = (wl["a"][0], wl["a"][2]), (wl["b"][0], wl["b"][2])
        cv.poly([(a[0], a[1] - hw), (b[0], b[1] - hw), (b[0], b[1] + hw), (a[0], a[1] + hw)], (40, 36, 34))
    for mk in B["marks"]:
        cv.line([(mk["a"][0], mk["a"][2]), (mk["b"][0], mk["b"][2])], (255, 255, 255), max(1, 1.2 / cv.s))


def seam_line(cv, width):
    cv.line(SEAM + [SEAM[0]], SEAMC, width)


def marks(cv, f):
    for nm, p in MARKS:
        if cv.visible([p], 0):
            cv.dot(p, 5, MARK)
            cv.text((p[0] + 4 * cv.s + 6 * cv.s, p[1]), nm, (255, 170, 255), f, anchor="lm")


# ------------------------------------------------------------------------------------------------- picture 1: today beside re-laid
X0, X1, Z0, Z1 = 4560.0, 8000.0, 4600.0, 7460.0
S = 3.0
PW, PH = int((X1 - X0) / S), int((Z1 - Z0) / S)
M, HEAD, FOOT = 24, 100, 196
img = Image.new("RGB", (PW * 2 + 3 * M, PH + HEAD + FOOT), BG)
hd = ImageDraw.Draw(img)
for k, after in enumerate((False, True)):
    ox = M + k * (PW + M)
    hd.rectangle([ox, HEAD, ox + PW, HEAD + PH], fill=GROUND)
    cv = Canvas(img, X0, Z0, S, ox, HEAD, PW, PH)
    if after:
        draw_standing_after(cv)
        draw_new(cv)
    else:
        draw_today(cv)
    seam_line(cv, 3)
    marks(cv, font(13, True))
    if after:
        hd.text((ox, HEAD - 52), "RE-LAID: the district \"SEA FAN\" (with its relief: reports/Z3b_relief.png)", fill=(255, 255, 255), font=font(26, True))
        hd.text((ox, HEAD - 20), "a shore fan rising to a ridge round its raised square: crescents, short streets over the ridge, the lagoon with three humped bridges",
                fill=(196, 202, 212), font=font(15))
    else:
        hd.text((ox, HEAD - 52), "TODAY: Coral Key as built (its west third inside the red line)", fill=(255, 255, 255), font=font(26, True))
        hd.text((ox, HEAD - 20), "one rectangle grid: the 12 blocks between avenue 0 and avenue 3 go; everything east of avenue 3 stays",
                fill=(196, 202, 212), font=font(15))
y = HEAD + PH + 18
items = [(ROAD_GREY, "standing roads (stay)"), (BLD_GREY, "standing buildings"), (SEAMC, "the district's outline"), (MARK, "the bank, the store, quest people (untouched)"),
         (COL[5], "the spine, Sea Fan Crescent: 52"), (COL[4], "the crescent, Beach Drive: 36"), (COL[3], "Lagoon Way, the axis: 36"),
         (COL[2], "short streets: 36"), (COL[1], "Pearl Lane: 24"), (WATER, "the lagoon (terrain water)"), (BLD, "new buildings, turned to their streets"),
         ((255, 60, 60), "junctions with lights (new)")]
cw = (PW * 2 + M) // 4
for i, (c, t) in enumerate(items):
    x = M + (i % 4) * cw
    yy = y + (i // 4) * 28
    hd.rectangle([x, yy, x + 26, yy + 16], fill=c)
    hd.text((x + 36, yy - 1), t, fill=(222, 226, 232), font=font(16))
sm = Z["summary"]
nb = sum(1 for b in B["blocks"] if b["kind"] != "verge")
nums = ("%d streets, %s studs of new road in %d chains, %d junctions (%d crossings, 2 lit) and one underpass; %d blocks + 4 verges (no two neighbours of one "
        "kind or one shape); %d buildings at their proper scale, %d L / U / pair groups; %d palms; 18 standing chains taken out (avenues 0, 1, 2, five streets' west pieces)") % (
    len(Z["streets"]), format(sm["length"], ","), sm["chains"], sm["junctions"], sum(1 for j in Z["junctions"] if j["kind"] == "cross"), nb, len(B["buildings"]),
    len(B["groups"]), len(B["trees"]) + len(B["kerb"]))
hd.text((M, y + 92), nums, fill=(204, 208, 216), font=font(15))
hd.line([M, y + 140, M + 500 / S, y + 140], fill=(232, 232, 232), width=3)
hd.line([M, y + 132, M, y + 148], fill=(232, 232, 232), width=2)
hd.line([M + 500 / S, y + 132, M + 500 / S, y + 148], fill=(232, 232, 232), width=2)
hd.text((M + 500 / S + 12, y + 131), "500 studs   (north is up; both panels one scale)", fill=(232, 232, 232), font=font(15))
os.makedirs(REP, exist_ok=True)
img.save(os.path.join(REP, "Z3b_plan.png"), optimize=True)
print("wrote", os.path.join(REP, "Z3b_plan.png"), img.size)

# ------------------------------------------------------------------------------------------------- picture 2: the district, twice the scale
S2 = S / 2
X0b, X1b, Z0b, Z1b = 4690.0, 6560.0, 4790.0, 7310.0
W2, H2 = int((X1b - X0b) / S2), int((Z1b - Z0b) / S2)
HEAD2, FOOT2 = 100, 236
img2 = Image.new("RGB", (W2 + 2 * M, H2 + HEAD2 + FOOT2), BG)
hd2 = ImageDraw.Draw(img2)
hd2.rectangle([M, HEAD2, M + W2, HEAD2 + H2], fill=GROUND)
cv2 = Canvas(img2, X0b, Z0b, S2, M, HEAD2, W2, H2)
draw_standing_after(cv2)
draw_new(cv2, big=True)
seam_line(cv2, 3)


def tag(img, cv, p, txt, ang_deg, f, fill=(255, 255, 255), bg=(10, 12, 16, 215)):
    tw = int(f.getlength(txt)) + 14
    t = Image.new("RGBA", (tw, 24), (0, 0, 0, 0))
    td = ImageDraw.Draw(t)
    td.rounded_rectangle([0, 0, tw - 1, 23], radius=8, fill=bg)
    td.text((tw / 2, 12), txt, fill=fill, font=f, anchor="mm")
    if ang_deg > 90:
        ang_deg -= 180
    if ang_deg < -90:
        ang_deg += 180
    t = t.rotate(ang_deg, expand=True, resample=Image.BICUBIC)
    q = cv.px(p)
    img.paste(t, (int(q[0] - t.width / 2), int(q[1] - t.height / 2)), t)


def along(pts, frac):
    L = sum(length(sub(pts[i + 1], pts[i])) for i in range(len(pts) - 1))
    run, target = 0.0, L * frac
    for i in range(len(pts) - 1):
        seg = length(sub(pts[i + 1], pts[i]))
        if run + seg >= target:
            d = unit(sub(pts[i + 1], pts[i]))
            return lerp(pts[i], pts[i + 1], (target - run) / max(seg, 1e-9)), math.degrees(math.atan2(-d[1], d[0]))
        run += seg
    d = unit(sub(pts[-1], pts[-2]))
    return pts[-1], math.degrees(math.atan2(-d[1], d[0]))


f2 = font(15, True)
# (where along each street its tags go: between junctions, never on a crossing)
WHERE = {"Spine": (0.18, 0.82), "Outer": (0.12, 0.42, 0.88), "Beach": (0.08, 0.40, 0.93), "Lane": (0.39, 0.9), "Axis": (0.3,), "Marlin": (0.82,),
         "Tarpon": (0.86,), "Sandpiper": (0.75,), "Plover": (0.75,), "Ibis": (0.82,), "Pelican": (0.82,), "Heron": (0.82,), "Egret": (0.82,)}
for s in Z["streets"]:
    for k, fr in enumerate(WHERE.get(s["name"], (0.5,))):
        p, ang = along(s["pts"], fr)
        tag(img2, cv2, p, ("%s  %d" % (s["label"], s["width"])) if k == 0 else ("%d" % s["width"]), ang, f2)
fk = font(14, True)
for blk in B["blocks"]:
    if not blk.get("lot") or not KIND_TAG.get(blk["kind"]):
        continue
    xs, zs = [p[0] for p in blk["lot"]], [p[1] for p in blk["lot"]]
    c = (sum(xs) / len(xs), sum(zs) / len(zs))
    if not inside(blk["lot"], c):
        c = blk["lot"][len(blk["lot"]) // 2]
    tag(img2, cv2, c, KIND_TAG[blk["kind"]], 0, fk, fill=(250, 250, 250), bg=(20, 24, 30, 170))
for br in B["bridges"]:
    m = lerp(br["a"], br["b"], 0.5)
    tag(img2, cv2, add(m, (0, -44)), "bridge", 0, font(13, True), fill=(20, 20, 20), bg=(236, 236, 228, 230))
SQ = B["square"]
tag(img2, cv2, add(SQ["c"], (-10, 108)), "SEA FAN SQUARE (raised: 12)", 0, font(14, True), fill=(20, 20, 20), bg=(232, 222, 200, 235))
# every junction's height (the node's), the underpass
fj = font(12, True)
for j in Z["junctions"]:
    tag(img2, cv2, add(tuple(j["p"]), (0, -26)), "%.0f" % j["y"], 0, fj, fill=(20, 20, 20), bg=(255, 230, 120, 235))
xc = (F[0] - Z["RL"], F[1])
tag(img2, cv2, add(xc, (-70, -46)), "UNDERPASS: Pearl Lane 25 over Lagoon Way 4", 0, font(13, True), fill=(255, 255, 255), bg=(120, 40, 40, 235))
mk0 = B["marks"][0] if B["marks"] else None
if mk0:
    tag(img2, cv2, add((mk0["a"][0], mk0["a"][2]), (60, -30)), "THE JUMP: Marlin Way's crest 7.4", 0, font(13, True), fill=(255, 255, 255), bg=(40, 60, 120, 235))
hd2.text((M, 20), "SEA FAN, Coral Key's re-laid west (twice the scale)", fill=(255, 255, 255), font=font(28, True))
hd2.text((M, 58), "street names and widths in studs; every junction's height (yellow); every block's kind; every building's footprint, turned to its street;"
         " the lagoon, its three bridges; the raised square; the cutting's walls (dark)", fill=(196, 202, 212), font=font(15))
y2 = HEAD2 + H2 + 18
kinds_present = [k for k in ("court", "deco", "terrace", "yard", "carpark", "garden", "lagoonhead", "waterfront", "lido", "hotelrow", "resort", "square", "verge")
                 if k in B["kinds"]]
cw2 = W2 // 3
for i, kd in enumerate(kinds_present):
    x = M + (i % 3) * cw2
    yy = y2 + (i // 3) * 25
    hd2.rectangle([x, yy, x + 24, yy + 15], fill=KIND[kd])
    hd2.text((x + 32, yy - 1), KIND_NAME[kd], fill=(222, 226, 232), font=font(14))
y3 = y2 + ((len(kinds_present) + 2) // 3) * 25 + 8
for i, (c, t) in enumerate([(WATER, "lagoon water (55 each side of its middle)"), (SAND, "sand banks, the lido"), (BRIDGE_WALK, "the bridges' walks"),
                            (WALK, "sidewalks 14 / 12 / 8"), ((255, 236, 120), "lamps"), ((196, 128, 70), "benches"), ((255, 96, 96), "umbrellas"),
                            (TREE, "palms")]):
    x = M + (i % 4) * (W2 // 4)
    yy = y3 + (i // 4) * 25
    hd2.rectangle([x, yy, x + 24, yy + 15], fill=c)
    hd2.text((x + 32, yy - 1), t, fill=(222, 226, 232), font=font(14))
yb = y3 + 62
hd2.line([M, yb, M + 200 / S2, yb], fill=(232, 232, 232), width=3)
hd2.line([M, yb - 8, M, yb + 8], fill=(232, 232, 232), width=2)
hd2.line([M + 200 / S2, yb - 8, M + 200 / S2, yb + 8], fill=(232, 232, 232), width=2)
hd2.text((M + 200 / S2 + 12, yb - 9), "200 studs   (north is up)", fill=(232, 232, 232), font=font(15))
img2.save(os.path.join(REP, "Z3b_plan_big.png"), optimize=True)
print("wrote", os.path.join(REP, "Z3b_plan_big.png"), img2.size)

# ------------------------------------------------------------------------------------------------- picture 3: THE RELIEF (contract G1)
import numpy as np  # noqa: E402

GX0, GX1, GZ0, GZ1 = GJ["box"]
GNX, GNZ = GJ["nx"], GJ["nz"]
GH = np.array(GJ["h"]).reshape(GNX, GNZ)
GIN = np.array([c == "1" for c in GJ["in"]]).reshape(GNX, GNZ)
PALETTE = [(-6, (24, 54, 110)), (-3, (48, 118, 176)), (-1.5, (196, 184, 132)), (0, (84, 150, 96)), (5, (128, 176, 92)), (10, (196, 196, 100)),
           (15, (226, 172, 84)), (20, (220, 124, 70)), (26, (176, 72, 64))]


def hcol(h):
    if h <= PALETTE[0][0]:
        return PALETTE[0][1]
    for (h0, c0), (h1, c1) in zip(PALETTE[:-1], PALETTE[1:]):
        if h <= h1:
            u = (h - h0) / (h1 - h0)
            return tuple(int(c0[k] + (c1[k] - c0[k]) * u) for k in range(3))
    return PALETTE[-1][1]


def gat(x, z):
    fx, fz = (x - GX0 - 2) / 4.0, (z - GZ0 - 2) / 4.0
    i0, k0 = max(0, min(GNX - 2, int(math.floor(fx)))), max(0, min(GNZ - 2, int(math.floor(fz))))
    u, v = min(1.0, max(0.0, fx - i0)), min(1.0, max(0.0, fz - k0))
    return float(GH[i0, k0] * (1 - u) * (1 - v) + GH[i0 + 1, k0] * u * (1 - v) + GH[i0, k0 + 1] * (1 - u) * v + GH[i0 + 1, k0 + 1] * u * v)


SP3 = 1.6  # studs a pixel in the plan
PW3, PH3 = int((GX1 - GX0) / SP3), int((GZ1 - GZ0) / SP3)
M3, HEAD3 = 24, 96
RW = 1300  # the right column's width (profiles, section)
ph, sec_h, uh = 300, 230, 340  # (a profile's height, the section's, the underpass's: pixels)
img3 = Image.new("RGB", (M3 + PW3 + M3 + RW + M3, max(HEAD3 + PH3 + 80, HEAD3 + 4 * (ph + 14) + sec_h + 14 + uh + 30)), BG)
d3 = ImageDraw.Draw(img3)
# the ground's colours (a cell a colour), stretched to the panel; outside the district dimmed
rgb = np.zeros((GNZ, GNX, 3), np.uint8)
for i in range(GNX):
    for k in range(GNZ):
        c = hcol(GH[i, k])
        rgb[k, i] = c if GIN[i, k] else tuple(int(v * 0.45) for v in c)
gimg = Image.fromarray(rgb, "RGB").resize((PW3, PH3), Image.BILINEAR)
img3.paste(gimg, (M3, HEAD3))
cv3 = Canvas(img3, GX0, GZ0, SP3, M3, HEAD3, PW3, PH3)
# contour lines: every 2 studs (thin), every 10 (heavier), over the district's ground
for L in range(-4, 26, 2):
    S_ = GH > L
    mixed = (S_[:-1, :-1] != S_[1:, :-1]) | (S_[:-1, :-1] != S_[:-1, 1:]) | (S_[:-1, :-1] != S_[1:, 1:])
    mixed &= GIN[:-1, :-1] & GIN[1:, 1:]
    width = 2 if L % 10 == 0 else 1
    colr = (20, 20, 20) if L % 10 == 0 else (40, 44, 40)
    for i, k in zip(*np.nonzero(mixed)):
        corners = [(i, k), (i + 1, k), (i + 1, k + 1), (i, k + 1)]
        pts = []
        for a in range(4):
            (ia, ka), (ib, kb) = corners[a], corners[(a + 1) % 4]
            ha, hb = GH[ia, ka], GH[ib, kb]
            if (ha > L) != (hb > L):
                t = (L - ha) / (hb - ha)
                xa, za = GX0 + 4 * ia + 2, GZ0 + 4 * ka + 2
                xb, zb = GX0 + 4 * ib + 2, GZ0 + 4 * kb + 2
                pts.append((xa + (xb - xa) * t, za + (zb - za) * t))
        for s0 in range(0, len(pts) - 1, 2):
            cv3.line([pts[s0], pts[s0 + 1]], colr, width)
# the decks, each piece in the colour of its own height, outlined; the buildings dark; the walls black
for ch in sorted(Z["chains"], key=lambda c: c["rank"]):
    qs = new_quads(ch)
    for i, q in enumerate(qs):
        y = (ch["ys"][i] + ch["ys"][i + 1]) / 2
        cv3.poly(q, hcol(y), outline=(30, 30, 30))
for x in B["buildings"]:
    cv3.poly(x["fp"], (58, 58, 64), outline=(20, 20, 24))
for wl in GJ["walls"]:
    hw = wl["thick"] / 2
    a, b = (wl["a"][0], wl["a"][2]), (wl["b"][0], wl["b"][2])
    cv3.poly([(a[0], a[1] - hw), (b[0], b[1] - hw), (b[0], b[1] + hw), (a[0], a[1] + hw)], (10, 10, 10))
cv3.circle(B["square"]["c"], B["square"]["plaza"], None, outline=(255, 255, 255))
cv3.line(SEAM + [SEAM[0]], SEAMC, 2)
fj3 = font(12, True)
for j in Z["junctions"]:
    tag(img3, cv3, add(tuple(j["p"]), (0, -22)), "%.0f" % j["y"], 0, fj3, fill=(20, 20, 20), bg=(255, 240, 160, 235))
tag(img3, cv3, add(xc, (-150, -60)), "Pearl Lane 25 OVER Lagoon Way 4 (no junction)", 0, font(13, True), fill=(255, 255, 255), bg=(120, 30, 30, 235))
tag(img3, cv3, add(B["square"]["c"], (0, 100)), "RAISED SQUARE 12", 0, font(13, True), fill=(20, 20, 20), bg=(240, 236, 220, 235))
if mk0:
    tag(img3, cv3, add((mk0["a"][0], mk0["a"][2]), (40, -40)), "JUMP CREST 7.4", 0, font(13, True), fill=(255, 255, 255), bg=(30, 50, 120, 235))
d3.text((M3, 18), "SEA FAN's RELIEF (contract G1): the ground and every deck coloured by height, contours every 2 studs (heavy every 10)", fill=(255, 255, 255), font=font(24, True))
d3.text((M3, 54), "the shore (0) rising to the dune ridge under Pearl Lane (13 .. 25); the raised square (12); Lagoon Way's cutting with its walls (black) under the lane's bridge;"
        " the lagoon's basin; yellow tags: junction heights", fill=(196, 202, 212), font=font(15))
# the colour bar
by0 = HEAD3 + PH3 + 18
for k in range(320):
    h = -6 + 32 * k / 319
    d3.line([M3 + k, by0, M3 + k, by0 + 16], fill=hcol(h))
for h in (-6, -3, 0, 5, 10, 15, 20, 25):
    xk = M3 + (h + 6) / 32 * 319
    d3.line([xk, by0 + 16, xk, by0 + 22], fill=(230, 230, 230))
    d3.text((xk, by0 + 24), "%d" % h, fill=(230, 230, 230), font=font(13), anchor="mt")
d3.line([M3 + 360, by0 + 8, M3 + 360 + 200 / SP3, by0 + 8], fill=(232, 232, 232), width=3)
d3.text((M3 + 370 + 200 / SP3, by0 + 1), "200 studs (north is up)", fill=(232, 232, 232), font=font(14))

# THE PROFILES: length along against height (the height drawn 6 times its scale), each street's junctions ticked
RX = M3 + PW3 + M3


def street(nm):
    return next(s for s in Z["streets"] if s["name"] == nm)


def arc_of(pts):
    S_ = [0.0]
    for i in range(1, len(pts)):
        S_.append(S_[-1] + length(sub(pts[i], pts[i - 1])))
    return S_


def profile_panel(y0, h_px, nm, title, extra=None, beside=None):
    st = street(nm)
    pts, ys = st["pts"], st["ys"]
    S_ = arc_of(pts)
    L = S_[-1]
    VX = 6.0
    xs_ = (RW - 90) / L
    ymin, ymax = -8, 28
    sy = (h_px - 40) / (ymax - ymin)

    def P(s, y):
        return (RX + 60 + s * xs_, y0 + 24 + (ymax - y) * sy)
    d3.rectangle([RX, y0, RX + RW, y0 + h_px], fill=(26, 30, 36))
    for yy in range(-5, 26, 5):
        d3.line([P(0, yy), P(L, yy)], fill=(44, 50, 58))
        d3.text((RX + 54, P(0, yy)[1]), "%d" % yy, fill=(150, 156, 166), font=font(12), anchor="rm")
    # the ground beside the street (40 off its middle line on the side away from F's centre... the left side)
    if beside is None:
        beside = st["width"] / 2 + WALK_OFF + 6
    gl = []
    for k in range(0, 401):
        s = L * k / 400
        for i in range(len(S_) - 1):
            if S_[i] <= s <= S_[i + 1]:
                u = (s - S_[i]) / max(1e-9, S_[i + 1] - S_[i])
                p = lerp(pts[i], pts[i + 1], u)
                dd = unit(sub(pts[i + 1], pts[i]))
                q = add(p, mul((-dd[1], dd[0]), beside))
                gl.append(P(s, gat(q[0], q[1])))
                break
    d3.line(gl, fill=(120, 168, 110), width=1)
    # the water where the street crosses the lagoon
    wet_ = [i for i, q in enumerate(pts) if abs(math.hypot(q[0] - F[0], q[1] - F[1]) - LAG["r"]) < LAG["water"]]
    if wet_ and nm in ("Axis", "Marlin", "Tarpon"):
        d3.rectangle([P(S_[wet_[0]], -3)[0], P(0, -3)[1], P(S_[wet_[-1]], -3)[0], P(0, ymin)[1]], fill=(48, 110, 170))
    if extra:
        extra(P, S_, pts)
    # the deck: its top line
    d3.line([P(S_[i], ys[i] + 0.4) for i in range(len(pts))], fill=(255, 210, 90), width=3)
    # its junctions
    for j in Z["junctions"]:
        if nm in j["on"]:
            s = S_[j["on"][nm]]
            d3.line([P(s, -8), P(s, j["y"] + 0.4)], fill=(255, 255, 255), width=1)
            d3.text(P(s, j["y"] + 3.5), "%s %.0f" % (j["name"].replace("MXC_", ""), j["y"]), fill=(255, 255, 255), font=font(11), anchor="mb")
    d3.text((RX + 10, y0 + 4), title, fill=(255, 255, 255), font=font(15, True))
    d3.text((RX + RW - 10, y0 + 22), "%.0f studs long; height drawn x%.1f" % (L, sy / xs_), fill=(170, 176, 186), font=font(12), anchor="ra")


WALK_OFF = 12
CUTW = B["cut"]
LANE_TOP = Z["relief"]["lane_bridge"]["y"] + 0.4


def lane_over_axis(P, S_, pts):
    # Pearl Lane's deck crossing over: a bar at its height where Lagoon Way passes under it
    s = None
    for i in range(len(pts) - 1):
        if (pts[i][0] - xc[0]) * (pts[i + 1][0] - xc[0]) <= 0:
            s = S_[i] + (xc[0] - pts[i][0]) / (pts[i + 1][0] - pts[i][0]) * (S_[i + 1] - S_[i])
    if s is None:
        return
    lw = street("Lane")["width"] / 2 + 8
    d3.rectangle([P(s - lw, 25.4)[0], P(s, 25.4)[1], P(s + lw, 23.4)[0], P(s, 23.4)[1]], fill=(176, 150, 255))
    d3.text((P(s + lw, 24.4)[0] + 8, P(s, 24.4)[1]), "Pearl Lane's bridge 25 over it (19 clear)", fill=(210, 196, 255), font=font(12, True), anchor="lm")
    # the cutting: where the land beside stands over the road (its walls there)
    xs_w = [x for wl in GJ["walls"] for x in (wl["a"][0], wl["b"][0])]
    if xs_w:
        def s_at_x(xw):
            for i in range(len(pts) - 1):
                if (pts[i][0] - xw) * (pts[i + 1][0] - xw) <= 0 and pts[i][0] != pts[i + 1][0]:
                    return S_[i] + (xw - pts[i][0]) / (pts[i + 1][0] - pts[i][0]) * (S_[i + 1] - S_[i])
            return None
        sa, sb = s_at_x(min(xs_w)), s_at_x(max(xs_w))
        if sa is not None and sb is not None:
            lo_, hi_ = min(sa, sb), max(sa, sb)
            d3.line([P(lo_, -6.5), P(hi_, -6.5)], fill=(220, 210, 190), width=3)
            d3.text(P((lo_ + hi_) / 2, -6.0), "the cutting between its walls", fill=(220, 210, 190), font=font(12, True), anchor="mb")


def axis_under_lane(P, S_, pts):
    s = None
    for i in range(len(pts) - 1):
        if (pts[i][1] - F[1]) * (pts[i + 1][1] - F[1]) <= 0 and pts[i][1] != pts[i + 1][1]:
            s = S_[i] + (F[1] - pts[i][1]) / (pts[i + 1][1] - pts[i][1]) * (S_[i + 1] - S_[i])
    if s is None:
        return
    hw = street("Axis")["width"] / 2 + 12
    d3.rectangle([P(s - hw, 4.4)[0], P(s, 4.4)[1], P(s + hw, 2.4)[0], P(s, 2.4)[1]], fill=(176, 150, 255))
    d3.text(P(s, 1.0), "Lagoon Way under it at 4", fill=(210, 196, 255), font=font(12, True), anchor="mt")


profile_panel(HEAD3, ph, "Spine", "SEA FAN CRESCENT (the spine): avenue 3 (0) up round the raised square to 12 at Lagoon Way, down to avenue 3")
profile_panel(HEAD3 + (ph + 14), ph, "Pelican", "PELICAN WAY, a hill street: up from the crescent (9) over the ridge (17 at Pearl Lane), down to the outer crescent (8)")
profile_panel(HEAD3 + 2 * (ph + 14), ph, "Axis", "LAGOON WAY: down from the crescent (12) into its cutting (4), UNDER Pearl Lane, over the lagoon's high bridge (10.5) to Beach Drive (0)",
              extra=lane_over_axis, beside=street("Axis")["width"] / 2 + 12 + 10)
profile_panel(HEAD3 + 3 * (ph + 14), ph, "Lane", "PEARL LANE, the ridge: 13 .. 17 at its junctions, OVER Lagoon Way on its level bridge at 25",
              extra=axis_under_lane)

# THE SECTION along Lagoon Way's line (z = F's), from the ring road's verge to avenue 3: the land beside the road (46 north of
# its middle line), the road, the lagoon; and below it the underpass at TRUE SCALE across the cutting, with a car
sy0 = HEAD3 + 4 * (ph + 14)
d3.rectangle([RX, sy0, RX + RW, sy0 + sec_h], fill=(26, 30, 36))
sx0, sx1 = 4800.0, 6478.0
SX = (RW - 80) / (sx1 - sx0)
SY = SX * 8  # (the height drawn 8 times)


def SP(x, y):
    return (RX + 60 + (x - sx0) * SX, sy0 + 40 + (26 - y) * SY)


land = [SP(x, gat(x, F[1] - 46)) for x in np.arange(sx0, sx1, 4.0)]
d3.polygon(land + [SP(sx1, -10), SP(sx0, -10)], fill=(92, 120, 84))
wx = [x for x in np.arange(sx0, sx1, 2.0) if abs(abs(F[0] - x) - LAG["r"]) < LAG["water"]]
if wx:
    d3.rectangle([SP(min(wx), -3)[0], SP(0, -3)[1], SP(max(wx), -3)[0], SP(0, -8)[1]], fill=(48, 110, 170))
ax = street("Axis")
d3.line([SP(p[0], y + 0.4) for p, y in zip(ax["pts"], ax["ys"])], fill=(255, 210, 90), width=3)
lx = xc[0]
d3.rectangle([SP(lx - 20, 25.4)[0], SP(0, 25.4)[1], SP(lx + 20, 23.4)[0], SP(0, 23.4)[1]], fill=(176, 150, 255))
sq = B["square"]
d3.rectangle([SP(sq["c"][0] - sq["plaza"], sq["y"] + 0.8)[0], SP(0, sq["y"] + 0.8)[1], SP(sq["c"][0] + sq["plaza"], sq["y"])[0], SP(0, sq["y"])[1]], fill=(236, 226, 204))
for txt, x, y in (("Beach Drive 0", 5000, 2), ("the lagoon's bridge 10.5", F[0] - LAG["r"], 13), ("Coral Crescent 4", F[0] - Z["R2"], 7),
                  ("Pearl Lane 25", lx, 28), ("the cutting 4", lx + 90, 1), ("Sea Fan Crescent 12", F[0] - Z["R1"], 15), ("the raised square 12", sq["c"][0], 16),
                  ("avenue 3", 6440, 3)):
    d3.text(SP(x, y), txt, fill=(255, 255, 255), font=font(12, True), anchor="mb")
d3.text((RX + 10, sy0 + 4), "A SECTION along Lagoon Way's line, west to east: the land 46 north of it (green), the road's deck (yellow), the lagoon; height x8",
        fill=(255, 255, 255), font=font(15, True))

# the underpass at true scale, across the cutting (north-south through the lane's crossing): Lagoon Way's deck and walks at the
# floor, the walls, Pearl Lane's deck and walks over it, the land beside; a car on each road (a Roadster: 7.3 long, 3.5
# wide, 4 tall)
uy0 = sy0 + sec_h + 14
d3.rectangle([RX, uy0, RX + RW, uy0 + uh], fill=(26, 30, 36))
U = 9.0  # pixels a stud, both ways


def UP(z, y):
    return (RX + RW / 2 + (z - F[1]) * U, uy0 + uh - 24 - (y - 0) * U)


AXY = Z["relief"]["axis_cut"]["y"]
# the land beside the cutting (just east of the lane: its ground), the cutting's floor between the walls
zl = [z for z in np.arange(F[1] - 70, F[1] + 70.1, 1.0)]
gnd = [UP(z, gat(lx + 26, z) if abs(z - F[1]) > CUTW["edge"] + CUTW["wall"] else AXY - 1.4) for z in zl]
d3.polygon(gnd + [UP(F[1] + 70, -2), UP(F[1] - 70, -2)], fill=(92, 120, 84))
d3.rectangle([UP(F[1] - 18, AXY + 0.4), UP(F[1] + 18, AXY - 1.6)], fill=(120, 124, 132))
for s_ in (-1, 1):
    za, zb2 = sorted((F[1] + s_ * 18, F[1] + s_ * CUTW["edge"]))
    d3.rectangle([UP(za, AXY + 0.8), UP(zb2, AXY - 1.2)], fill=(170, 166, 156))
    zf = F[1] + s_ * CUTW["edge"]
    zb_ = F[1] + s_ * (CUTW["edge"] + CUTW["wall"])
    top_w = LANE_TOP - 2 - 0.05
    za, zb2 = sorted((zf, zb_))
    d3.rectangle([UP(za, top_w), UP(zb2, AXY - 1.4)], fill=(206, 194, 170))
d3.rectangle([UP(F[1] - 70, LANE_TOP), UP(F[1] + 70, LANE_TOP - 2)], fill=(150, 130, 220))
d3.text(UP(F[1] - 68, LANE_TOP + 0.6), "Pearl Lane's deck at 25 (along it: the section runs north-south down the lane)", fill=(210, 196, 255), font=font(12, True), anchor="lb")
d3.text(UP(F[1] - 34, 12), "wall", fill=(60, 52, 40), font=font(12, True), anchor="mm")
d3.text(UP(F[1] + 34, 12), "wall", fill=(60, 52, 40), font=font(12, True), anchor="mm")
d3.text(UP(F[1], AXY - 0.6), "Lagoon Way's deck at 4 (across it), its sidewalks", fill=(235, 235, 235), font=font(11, True), anchor="mm")


def car_side(cx, base):
    """a Roadster from the side: 7.3 long, its body 2.6 high on 1.3-radius wheels, a cabin to 4"""
    d3.rectangle([UP(cx - 3.65, base + 2.9), UP(cx + 3.65, base + 1.1)], fill=(220, 40, 50))
    d3.polygon([UP(cx - 1.6, base + 2.9), UP(cx + 1.4, base + 2.9), UP(cx + 0.7, base + 4.0), UP(cx - 1.0, base + 4.0)], fill=(60, 70, 90))
    for wx_ in (cx - 2.4, cx + 2.4):
        q = UP(wx_, base + 1.3)
        d3.ellipse([q[0] - 1.3 * U, q[1] - 1.3 * U, q[0] + 1.3 * U, q[1] + 1.3 * U], fill=(20, 20, 20))


def car_back(cz, base):
    """a Roadster from behind: 3.5 wide, 4 tall"""
    d3.rectangle([UP(cz - 1.75, base + 2.9), UP(cz + 1.75, base + 0.6)], fill=(220, 40, 50))
    d3.rectangle([UP(cz - 1.2, base + 4.0), UP(cz + 1.2, base + 2.9)], fill=(60, 70, 90))
    for s_ in (-1, 1):
        d3.rectangle([UP(cz + s_ * 1.75 - 0.35, base + 1.6), UP(cz + s_ * 1.75 + 0.35, base)], fill=(20, 20, 20))


car_back(F[1] - 8.5, AXY + 0.4)
car_side(F[1] + 46, LANE_TOP)
d3.line([UP(F[1] + 8, AXY + 0.4), UP(F[1] + 8, LANE_TOP - 2)], fill=(255, 255, 255), width=1)
d3.text(UP(F[1] + 9, 14), "%.0f clear" % (LANE_TOP - 2 - (AXY + 0.4)), fill=(255, 255, 255), font=font(13, True), anchor="lm")
d3.text((RX + 10, uy0 + 4), "THE UNDERPASS at true scale (north-south through the crossing): Lagoon Way's deck and sidewalks between the cutting's walls,"
        " Pearl Lane's deck over them; a Roadster on each", fill=(255, 255, 255), font=font(15, True))
d3.line([RX + 20, uy0 + uh - 12, RX + 20 + 10 * U, uy0 + uh - 12], fill=(232, 232, 232), width=3)
d3.text((RX + 26 + 10 * U, uy0 + uh - 19), "10 studs", fill=(232, 232, 232), font=font(13))
img3 = img3.crop((0, 0, img3.width, max(HEAD3 + PH3 + 70, uy0 + uh + 16)))
img3.save(os.path.join(REP, "Z3b_relief.png"), optimize=True)
print("wrote", os.path.join(REP, "Z3b_relief.png"), img3.size)
