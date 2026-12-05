r"""tools/z1b_plan.py (contract Z1b, 2026-11-23): the plan pictures.
  reports/Z1b_plan.png      TODAY (with Z1) beside the district RE-LAID, one scale, top down: what stands in grey, what is
                            new in colour, the seam (where the turned district meets the standing grid) in red
  reports/Z1b_plan_big.png  the district alone at twice the scale: street widths, block kinds, building footprints

    python -I tools/z1b_plan.py <west_dump.json> <place.json> <out_dir> <reports_dir>
"""
import json
import math
import os
import sys

from PIL import Image, ImageDraw, ImageFont

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from z1b_geom import deck, sub, unit, length, add, mul, lerp  # noqa: E402

DUMP, PLACE, OUT, REP = sys.argv[1:5]
D = json.load(open(DUMP))
PL = json.load(open(PLACE))
Z = json.load(open(os.path.join(OUT, "z1b_district.json")))
B = json.load(open(os.path.join(OUT, "z1b_blocks.json")))


def font(size, bold=False):
    for f in (("arialbd.ttf" if bold else "arial.ttf"), ("segoeuib.ttf" if bold else "segoeui.ttf")):
        try:
            return ImageFont.truetype(os.path.join(r"C:\Windows\Fonts", f), size)
        except OSError:
            pass
    return ImageFont.load_default()


BG = (18, 21, 26)
GROUND = (34, 38, 44)
ROAD_GREY = (92, 96, 104)
WALK_GREY = (58, 62, 70)
BLD_GREY = (70, 75, 86)
TREE_GREY = (52, 74, 58)
SEAM = (255, 64, 64)
COL = {"Broadway": (255, 168, 48), 3: (64, 200, 255), 2: (120, 226, 120), 1: (250, 110, 200)}
KIND = {"court": (92, 70, 62), "carpark": (50, 56, 70), "garden": (44, 98, 60), "square": (176, 150, 104), "pocket": (52, 112, 66),
        "yard": (112, 86, 70)}
KIND_NAME = {"court": "court block: buildings round a paved court", "carpark": "car-park block", "garden": "garden block (small park)",
             "square": "the triangular square", "pocket": "pocket park", "yard": "yard block: a small paved court"}
KIND_TAG = {"court": "COURT", "carpark": "P", "garden": "GARDEN", "square": "SQUARE", "pocket": "park", "yard": "YARD"}
BLD = (236, 168, 112)
BLD_EDGE = (120, 70, 40)
WALK = (150, 150, 140)
TREE = (70, 170, 90)

gone = set(Z["removed"]) | set(Z["z1_removed"])
cut = Z["cut"]
seam = [tuple(p) for p in Z["seam"]]


def inside(poly, p):
    ins = False
    for i in range(len(poly)):
        a, b = poly[i], poly[(i + 1) % len(poly)]
        if (a[1] > p[1]) != (b[1] > p[1]):
            x = a[0] + (b[0] - a[0]) * (p[1] - a[1]) / (b[1] - a[1])
            if p[0] < x:
                ins = not ins
    return ins


def chain_quads(c, upto=None):
    pts = [(p[0], 0.0, p[2]) for p in c["pts"]]
    t1 = c.get("trim1")
    if upto:
        k = c["nodes"].index(upto)
        pts = pts[:k + 1]
        t1 = -18
    if len(pts) < 2:
        return []
    return deck(pts, c["width"], c.get("trim0"), t1, False, c.get("closed", False))[2]


def new_quads(ch):
    pts = [(p[0], 0.0, p[1]) for p in ch["pts"]]
    q = deck(pts, ch["width"], ch.get("trim0"), ch.get("trim1"), False)[2]
    if ch.get("widths"):
        # the flare: the last two quads at their own widths
        w = ch["widths"]
        out = q[:-2]
        for i in range(len(pts) - 3, len(pts) - 1):
            a, b = ch["pts"][i], ch["pts"][i + 1]
            d = unit(sub(b, a))
            r = (-d[1], d[0])
            out.append([add(a, mul(r, -w[i] / 2)), add(a, mul(r, w[i] / 2)), add(b, mul(r, w[i + 1] / 2)), add(b, mul(r, -w[i + 1] / 2))])
        q = out
    return q


# the place's fill buildings, sidewalks, palms (from the place dump, Z1's lots from the layout); what Z1 took away is left out
owners = PL["owners"]
fill = []
for m in PL["models"]:
    cx, cz, ux, uz, hw, hd = m["rect"]
    fill.append([(cx + ux * hw * a - uz * hd * b, cz + uz * hw * a + ux * hd * b) for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1))])
walks = []
for p in PL["parts"]:
    o = owners[p[0]]
    if o.endswith("SidewalksNH") or ".SidewalksNH" in o:
        x, z = p[3], p[5]
        r00, r02, r20, r22 = p[6], p[8], p[12], p[14]
        sx, sz = p[15], p[17]
        cs = []
        for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
            lx, lz = a * sx / 2, b * sz / 2
            cs.append((x + r00 * lx + r02 * lz, z + r20 * lx + r22 * lz))
        walks.append(cs)
palms = [(t["x"], t["z"]) for t in PL["trees"]]
z1 = D["z1"]
z1_lots = []
for lot in z1["lots"]:
    if all(k in lot for k in ("cx", "cz", "hw", "hd")):
        ux, uz = lot.get("ux", 1), lot.get("uz", 0)
        z1_lots.append([(lot["cx"] + ux * lot["hw"] * a - uz * lot["hd"] * b, lot["cz"] + uz * lot["hw"] * a + ux * lot["hd"] * b)
                        for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1))])
z1_decks = []
for c in D["chains"]:
    if c["name"] in z1["chains"]:
        z1_decks += chain_quads(c)


def overlaps_any(poly, quads):
    for q in quads:
        for p in poly:
            if inside(q, p):
                return True
        for p in q:
            if inside(poly, p):
                return True
    return False


fill_today = [f for f in fill if not overlaps_any(f, z1_decks) and not any(overlaps_any(f, [l]) for l in z1_lots)]


class Canvas:
    def __init__(self, img, x0, z0, s, ox, oy):
        self.d = ImageDraw.Draw(img)
        self.x0, self.z0, self.s, self.ox, self.oy = x0, z0, s, ox, oy

    def px(self, p):
        return (self.ox + (p[0] - self.x0) / self.s, self.oy + (p[1] - self.z0) / self.s)

    def poly(self, pts, fill, outline=None, width=1):
        self.d.polygon([self.px(p) for p in pts], fill=fill, outline=outline, width=width)

    def line(self, pts, fill, width):
        self.d.line([self.px(p) for p in pts], fill=fill, width=width, joint="curve")

    def dot(self, p, r, fill):
        q = self.px(p)
        self.d.ellipse([q[0] - r, q[1] - r, q[0] + r, q[1] + r], fill=fill)

    def text(self, p, s, fill, f, anchor="mm"):
        self.d.text(self.px(p), s, fill=fill, font=f, anchor=anchor)


def draw_standing(cv, after):
    """everything that stands outside the district (and, today, inside it too), in grey"""
    in_d = lambda p: inside(seam, p)
    for w in walks:
        c = (sum(p[0] for p in w) / 4, sum(p[1] for p in w) / 4)
        if after and in_d(c):
            continue
        cv.poly(w, WALK_GREY)
    for c in D["chains"]:
        if after and c["name"] in gone:
            continue
        up = cut[c["name"]][0] if (after and c["name"] in cut) else None
        for q in chain_quads(c, up):
            cv.poly(q, ROAD_GREY)
    for f in fill_today:
        c = (sum(p[0] for p in f) / 4, sum(p[1] for p in f) / 4)
        if after and in_d(c):
            continue
        cv.poly(f, BLD_GREY, outline=(50, 54, 62))
    for l in z1_lots:
        c = (sum(p[0] for p in l) / 4, sum(p[1] for p in l) / 4)
        cv.poly(l, BLD_GREY, outline=(50, 54, 62))
    for p in palms:
        if after and in_d(p):
            continue
        cv.dot(p, 1.2, TREE_GREY)


def draw_new(cv, labels=True, widths=False, fsize=13):
    for b in B["blocks"]:
        cv.poly(b["kerb"], WALK)
        if b.get("lot"):
            cv.poly(b["lot"], KIND[b["kind"]])
    # lowest rank first: a road that gives way starts under the one it meets (as built: 0.05 lower, tucked)
    for ch in sorted(Z["chains"], key=lambda c: c["rank"]):
        col = COL["Broadway"] if ch["street"] == "Broadway" else COL[ch["rank"]]
        for q in new_quads(ch):
            cv.poly(q, col)
    for x in B["buildings"]:
        cv.poly(x["fp"], BLD, outline=BLD_EDGE)
    for t in B["trees"]:
        cv.dot(t["p"], max(1.5, 5 / cv.s), TREE)
    if labels:
        f = font(fsize, True)
        seen = set()
        for s in Z["streets"]:
            if s["label"] in seen and s["rank"] < 3:
                continue
            seen.add(s["label"])
            pts = s["pts"]
            m = pts[len(pts) // 2]
            txt = s["label"] + ("  %d" % s["width"] if widths else "")
            cv.text(m, txt, (255, 255, 255), f)


def seam_line(cv, width):
    cv.line(seam + [seam[0]], SEAM, width)


# ------------------------------------------------------------------------------------------------- picture 1
X0, X1, Z0, Z1 = -15420.0, -12560.0, -2560.0, 120.0
S = 2.6
PW_, PH_ = int((X1 - X0) / S), int((Z1 - Z0) / S)
M, HEAD, FOOT = 24, 92, 150
img = Image.new("RGB", (PW_ * 2 + 3 * M, PH_ + HEAD + FOOT), BG)
for k, after in enumerate((False, True)):
    ox = M + k * (PW_ + M)
    ImageDraw.Draw(img).rectangle([ox, HEAD, ox + PW_, HEAD + PH_], fill=GROUND)
    cv = Canvas(img, X0, Z0, S, ox, HEAD)
    draw_standing(cv, after)
    if after:
        draw_new(cv, labels=True, fsize=12)
    seam_line(cv, 3)
    hd = ImageDraw.Draw(img)
    hd.text((ox, HEAD - 46), "TODAY (Neon Harbor with contract Z1)" if not after else "RE-LAID: the district \"Bowline\"", fill=(255, 255, 255), font=font(26, True))
    hd.text((ox, HEAD - 16), "the grid as built: the district inside the red seam is 21 of its blocks" if not after else
            "a second grid turned 28.9 degrees to Broadway's own line: bowed streets, unequal blocks", fill=(190, 196, 206), font=font(15))
    # the bank and the stores, the quest people
    for nm, p in (("bank", (-13866, -1608)), ("neon1", (-13013, -2422)), ("neon2", (-12801, -1127.5)), ("OPAL", (-13345, -1950)), ("NIKO", (-11196, -1060))):
        if X0 < p[0] < X1 and Z0 < p[1] < Z1:
            cv.dot(p, 5, (255, 60, 255))
            cv.text((p[0] + 14, p[1]), nm, (255, 160, 255), font(13, True), anchor="lm")
# legend and numbers
hd = ImageDraw.Draw(img)
y = HEAD + PH_ + 18
items = [(ROAD_GREY, "standing roads (stay)"), (BLD_GREY, "standing buildings"), (SEAM, "the seam: where the two grids meet"),
         (COL["Broadway"], "Broadway, the spine: 52, painted median"), (COL[3], "long streets: 36, bowed"), (COL[2], "cross streets: 36"),
         (COL[1], "lanes: 24"), (BLD, "new buildings (catalogue, turned to their street)")]
for i, (c, t) in enumerate(items):
    x = M + (i % 4) * 520
    yy = y + (i // 4) * 30
    hd.rectangle([x, yy, x + 26, yy + 16], fill=c)
    hd.text((x + 36, yy - 1), t, fill=(220, 224, 230), font=font(16))
sm = Z["summary"]
nb = len(B["blocks"])
nums = ("%d streets, %s studs of new road in %d chains, %d junctions (one five-way); %d blocks (%s); %d buildings, %d trees; "
        "20 grid streets, 6 stretches of Broadway, Z1's V lane and 3 avenue ends taken out") % (
    len(Z["streets"]), format(sm["length"], ","), sm["chains"], sm["junctions"], nb,
    ", ".join("%d %s" % (v, k) for k, v in sorted(B["kinds"].items(), key=lambda t: -t[1])), len(B["buildings"]), len(B["trees"]))
hd.text((M, y + 72), nums, fill=(200, 204, 212), font=font(15))
# scale bar
sx = M
hd.line([sx, y + 112, sx + 500 / S, y + 112], fill=(230, 230, 230), width=3)
hd.text((sx + 500 / S + 10, y + 103), "500 studs   (north is up)", fill=(230, 230, 230), font=font(14))
os.makedirs(REP, exist_ok=True)
img.save(os.path.join(REP, "Z1b_plan.png"), optimize=True)

# ------------------------------------------------------------------------------------------------- picture 2: the district, twice the scale
S2 = S / 2
X0b, X1b, Z0b, Z1b = -15060.0, -12740.0, -2470.0, -230.0
W2, H2 = int((X1b - X0b) / S2), int((Z1b - Z0b) / S2)
HEAD2, FOOT2 = 96, 210
img2 = Image.new("RGB", (W2 + 2 * M, H2 + HEAD2 + FOOT2), BG)
ImageDraw.Draw(img2).rectangle([M, HEAD2, M + W2, HEAD2 + H2], fill=GROUND)
cv2 = Canvas(img2, X0b, Z0b, S2, M, HEAD2)
# the standing seam roads round it, grey
for c in D["chains"]:
    if c["name"] in gone:
        continue
    up = cut[c["name"]][0] if c["name"] in cut else None
    for q in chain_quads(c, up):
        cv2.poly(q, ROAD_GREY)
draw_new(cv2, labels=False)
seam_line(cv2, 3)
# street names with widths, along each street
f2 = font(17, True)
done = set()
for s in Z["streets"]:
    key = (s["label"], s["rank"])
    pts = s["pts"]
    i = len(pts) // 2
    a, b = pts[max(0, i - 2)], pts[min(len(pts) - 1, i + 2)]
    m = pts[i]
    txt = "%s  %d" % (s["label"], s["width"]) if key not in done else "%d" % s["width"]
    done.add(key)
    ang = math.degrees(math.atan2(-(b[1] - a[1]), b[0] - a[0]))
    if ang > 90:
        ang -= 180
    if ang < -90:
        ang += 180
    tw = int(f2.getlength(txt)) + 12
    t = Image.new("RGBA", (tw, 26), (0, 0, 0, 0))
    td = ImageDraw.Draw(t)
    td.rounded_rectangle([0, 0, tw - 1, 25], radius=8, fill=(10, 12, 16, 200))
    td.text((tw / 2, 13), txt, fill=(255, 255, 255), font=f2, anchor="mm")
    t = t.rotate(ang, expand=True, resample=Image.BICUBIC)
    q = cv2.px(m)
    img2.paste(t, (int(q[0] - t.width / 2), int(q[1] - t.height / 2)), t)
# block kinds: a letter in each
fk = font(15, True)
for blk in B["blocks"]:
    if not blk.get("lot"):
        continue
    c = blk["c"]
    cv2.text(c, KIND_TAG[blk["kind"]], (235, 235, 240), fk)
# the five-way and the junction marks
fv = (-13906, -1504)
cv2.dot(fv, 9, (255, 255, 255))
cv2.text((fv[0] + 30, fv[1] - 40), "FIVE-WAY", (255, 255, 255), font(18, True), anchor="lm")
for j in Z["junctions"]:
    cv2.dot(j["p"], 3, (255, 255, 255))
hd2 = ImageDraw.Draw(img2)
hd2.text((M, 18), "BOWLINE, Neon Harbor's re-laid south-west (twice the scale)", fill=(255, 255, 255), font=font(28, True))
hd2.text((M, 56), "street widths in studs; the seam in red; every block's kind; every building's footprint, turned to its street",
         fill=(190, 196, 206), font=font(16))
y2 = HEAD2 + H2 + 18
kinds_present = [k for k in ("court", "yard", "carpark", "garden", "square", "pocket") if k in B["kinds"]]
for i, k in enumerate(kinds_present):
    x = M + (i % 3) * 560
    yy = y2 + (i // 3) * 30
    hd2.rectangle([x, yy, x + 26, yy + 16], fill=KIND[k])
    hd2.text((x + 36, yy - 1), "%s (%d)" % (KIND_NAME[k], B["kinds"][k]), fill=(220, 224, 230), font=font(16))
yy = y2 + 70
for i, (c, t) in enumerate([(COL["Broadway"], "Broadway 52"), (COL[3], "long streets 36"), (COL[2], "cross streets 36"),
                            (COL[1], "lanes 24"), (WALK, "sidewalks 12 (14 on Broadway)"), (BLD, "buildings"), (TREE, "trees")]):
    x = M + (i % 4) * 420
    y3 = yy + (i // 4) * 30
    hd2.rectangle([x, y3, x + 26, y3 + 16], fill=c)
    hd2.text((x + 36, y3 - 1), t, fill=(220, 224, 230), font=font(16))
hd2.line([M, y2 + 150, M + 200 / S2, y2 + 150], fill=(230, 230, 230), width=3)
hd2.text((M + 200 / S2 + 10, y2 + 141), "200 studs   (north is up)", fill=(230, 230, 230), font=font(14))
img2.save(os.path.join(REP, "Z1b_plan_big.png"), optimize=True)
print("plan", img.size, "big", img2.size)
