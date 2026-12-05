# m4_picture.py (contract M4, MAP NAMES 2026-11-24): reports/M4_names.png. Every panel is what the REAL UI/WorldMap put
# on the map at that view (m4_view_dump.luau: the real MapRoadNames, MinimapPOI, MapData, WorldMap on M2's stand-ins),
# today's files beside the staged ones, drawn here: the ground from UI/MapData's rects and the roads from
# Shared/RoadNetwork in UI/MapLayers' colours and widths, the badges with UI/MapIcons' own frames (M2's dump), the
# words and street names at the spot, turn and size the code chose. Panels are at true size: 1 HUD unit = 1 px (a PC
# window of 1,184 x 574, a phone's of 820 x 336). Not a screenshot: no Studio was used.
# Run: python -I m4_picture.py <views_today.json> <views_new.json> <badges_quiet.json> <names.json> <out.png>
import json
import math
import os
import sys

from PIL import Image, ImageDraw, ImageFont

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import m2_render as R  # noqa: E402

T = json.load(open(sys.argv[1], encoding="utf-8"))
N = json.load(open(sys.argv[2], encoding="utf-8"))
BADGES = json.load(open(sys.argv[3], encoding="utf-8"))["items"]
NAMES = json.load(open(sys.argv[4], encoding="utf-8"))
OUT = sys.argv[5]
SS = 2  # supersampling

C = {"land": (34, 47, 39), "forest": (27, 39, 32), "park": (45, 68, 49), "sand": (98, 89, 66), "water": (24, 55, 78), "urban": (46, 50, 57),
     "structures": (74, 64, 104), "buildings": (72, 79, 90), "casing": (13, 15, 19), "road": (150, 156, 166), "highway": (206, 210, 217),
     "dirt": (138, 118, 88), "under": (170, 118, 178)}
ROAD_COL = {"highway": (250, 240, 216), "road": (226, 230, 236), "dirt": (214, 200, 174)}  # UI/MapRoadNames.COLOR
NAME_COL = (196, 201, 209)  # UI/MinimapPOI.NAME_COLOR
HALO = (12, 14, 18)
PAGE, PANEL, TEXT, MUTED, NEWC = (18, 20, 24), (28, 32, 38), (232, 235, 239), (150, 157, 166), (120, 214, 160)
ACT = (224, 68, 210)


def font(size, bold=False):
    for name in (["segoeuib.ttf", "arialbd.ttf"] if bold else ["segoeui.ttf", "arial.ttf"]):
        try:
            return ImageFont.truetype(os.path.join("C:/Windows/Fonts", name), max(1, int(round(size))))
        except OSError:
            pass
    return ImageFont.load_default()


def view(D, dev, name):
    for v in D[dev]["views"]:
        if v["name"] == name:
            return v
    raise KeyError(name)


_art = {}


def art(kind, name, size, lit):
    key = (kind, name, size, lit)
    if key not in _art:
        it = None
        for x in BADGES:
            if x["kind"] == kind and x["name"] == name and x["size"] == size and x.get("lit") == lit:
                it = x
        if it is None:
            _art[key] = None
        else:
            _art[key] = Image.fromarray(R.to_rgba8(R.render(it["nodes"], it["centre"], it["size"], SS, pad=3)), "RGBA")
    return _art[key]


def tint(im, col):
    a = im.split()[3]
    out = Image.new("RGBA", im.size, col + (0,))
    out.putalpha(a)
    return out


def draw_panel(D, dev, name, highlight_new=False):
    v = view(D, dev, name)
    W, H = int(v["winW"]), int(v["winH"])
    k = v["k"]
    cx, cz = v["cx"], v["cz"]
    im = Image.new("RGBA", (W * SS, H * SS), C["land"] + (255,))
    dr = ImageDraw.Draw(im)
    g = D[dev]["ground"]

    def P(x, z):
        return ((x - cx) * k + W / 2) * SS, ((z - cz) * k + H / 2) * SS

    for layer in ("forest", "park", "sand", "water", "urban", "structures", "buildings"):
        for r in g.get(layer, []):
            x, z, rw, rh, rot = r
            px, pz = P(x, z)
            hw, hh = rw * k * SS / 2, rh * k * SS / 2
            if px + hw + hh < 0 or pz + hw + hh < 0 or px - hw - hh > W * SS or pz - hw - hh > H * SS:
                continue
            a = math.radians(rot)
            ca, sa = math.cos(a), math.sin(a)
            pts = [(px + sx * hw * ca - sy * hh * sa, pz + sx * hw * sa + sy * hh * ca) for sx, sy in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
            dr.polygon(pts, fill=C[layer] + (255,))
    least = {"highway": 2.0, "road": 1.0, "dirt": 1.0}
    for casing in (True, False):
        for kp in ("dirt", "road", "highway"):
            for (ax, az, bx, bz, kind, width, under, y) in D[dev]["edges"]:
                kk = kind if kind in ("highway", "dirt") else "road"
                if kk != kp:
                    continue
                p0, p1 = P(ax, az), P(bx, bz)
                if max(p0[0], p1[0]) < -40 or max(p0[1], p1[1]) < -40 or min(p0[0], p1[0]) > W * SS + 40 or min(p0[1], p1[1]) > H * SS + 40:
                    continue
                wd = max(width * 0.62 * k, least[kk]) * SS
                if under:
                    if not casing:
                        dr.line([p0, p1], fill=C["under"] + (255,), width=max(1, int(round(wd * 0.6))))
                    continue
                if casing:
                    dr.line([p0, p1], fill=C["casing"] + (255,), width=max(1, int(round(wd + max(9 * k, 1) * SS))))
                else:
                    dr.line([p0, p1], fill=C[kk] + (255,), width=max(1, int(round(wd))))
    # badges and quiet marks (UI/MapIcons' frames, at the sizes UI/WorldMap gives them)
    phone = dev == "phone"
    dM = 19 if phone else 22
    dQ = int(math.floor(dM * 0.82 + 0.5))
    for p in D[dev]["places"]:
        px, pz = P(p["x"], p["z"])
        if px < -40 or pz < -40 or px > W * SS + 40 or pz > H * SS + 40:
            continue
        if p["quiet"]:
            d = int(math.floor(dM * 0.85 + 0.5))
            r = d * SS / 2
            dr.ellipse([px - r, pz - r, px + r, pz + r], fill=(10, 12, 16, 150))
            ic = art("icon", p["icon"], 15 if not phone else 13, True)
            if ic is not None:
                t = tint(ic, ACT)
                im.alpha_composite(t, (int(px - t.width / 2), int(pz - t.height / 2)))
            continue
        lit = p["lit"]
        size = dM if lit else dQ
        b = art("badge", p["icon"], size, lit)
        if b is None:
            continue
        im.alpha_composite(b, (int(px - b.width / 2), int(pz - b.height / 2)))
    # street names (UI/MapRoadNames: Font body, colour by kind, dark halo)
    for lb in v["roads"]:
        px, pz = P(lb["x"], lb["z"])
        if px < -300 or pz < -300 or px > W * SS + 300 or pz > H * SS + 300:
            continue
        f = font(lb["size"] * SS * 1.02, bold=lb["kind"] == "highway")
        tw = int(dr.textlength(lb["t"], font=f)) + 8 * SS
        th = int(lb["size"] * SS * 1.8)
        lim = Image.new("RGBA", (tw, th), (0, 0, 0, 0))
        ld = ImageDraw.Draw(lim)
        ld.text((tw / 2, th / 2), lb["t"], font=f, fill=ROAD_COL.get(lb["kind"], ROAD_COL["road"]) + (255,), anchor="mm",
                stroke_width=max(1, int(1.2 * SS)), stroke_fill=HALO + (235,))
        box_w = lb["w"] * SS  # the box the layout reserved (TextService's width)
        if tw - 8 * SS > box_w * 1.04:
            lim = lim.resize((int(box_w + 8 * SS), th), Image.LANCZOS)
        rim = lim.rotate(-lb["rot"], resample=Image.BICUBIC, expand=True)
        im.alpha_composite(rim, (int(px - rim.width / 2), int(pz - rim.height / 2)))
    # the words (UI/MinimapPOI.nameLabel: Font display, NAME_COLOR, dark edge)
    for w in v["words"]:
        px, pz = P(w["x"], w["z"])
        pz += w["dz"] * SS
        if px < -300 or pz < -100 or px > W * SS + 300 or pz > H * SS + 100:
            continue
        f = font(w["size"] * SS * 1.0, bold=True)
        col = NEWC if (highlight_new and w["rank"] != "legacy") else NAME_COL
        dr.text((px, pz), w["t"], font=f, fill=col + (255,), anchor="mm", stroke_width=max(1, int(1.6 * SS)), stroke_fill=HALO + (255,))
    im = im.resize((W, H), Image.LANCZOS)
    inview = sum(1 for lb in v["roads"] if 0 <= (lb["x"] - cx) * k + W / 2 <= W and 0 <= (lb["z"] - cz) * k + H / 2 <= H)
    winwords = sum(1 for w in v["words"] if 0 <= (w["x"] - cx) * k + W / 2 <= W and 0 <= (w["z"] - cz) * k + H / 2 + w["dz"] <= H)
    return im, inview, winwords, k


# ---------------------------------------------------------------------------------------------------------------------
# the page
# ---------------------------------------------------------------------------------------------------------------------
G = 34
PCW, PCH = 1184, 574
PHW, PHH = 820, 336
WPAGE = max(2 * PCW + 3 * G, 3 * PHW + 4 * G)
CAP = 62
KMIN = view(N, "pc", "world")["k"]

rows = [
    [("WHOLE MAP  today", T, "pc", "world", False), ("WHOLE MAP  with the new names (looks the same: no new word this far out)", N, "pc", "world", True)],
    [("NEON HARBOR  today", T, "pc", "neon", False), ("NEON HARBOR  new", N, "pc", "neon", True)],
    [("HALO CITY  today (no street has a name)", T, "pc", "halo", False), ("HALO CITY  new", N, "pc", "halo", True)],
    [("JACKPOT CITY  new", N, "pc", "jackpot", True), ("CORAL KEY  new", N, "pc", "coral", True)],
    [("SUMMIT CITY  new", N, "pc", "summit", True), ("CLOUD NINE  new", N, "pc", "cloud", True)],
    [("COUNTRYSIDE: the Reef coast east of Coral Key  new (side roads, small places, things to do)", N, "pc", "rural", True),
     ("THE BUSIEST VIEW: Bowline at the zoom the map opens at  new", N, "pc", "dense", True)],
    [("PHONE  Neon Harbor today", T, "phone", "phone_neon", False), ("PHONE  Neon Harbor new", N, "phone", "phone_neon", True),
     ("PHONE  Bowline at the opening zoom  new", N, "phone", "phone_dense", True)],
]
FINAL = len(sys.argv) > 6 and sys.argv[6] == "final"
if FINAL:
    # (round 3: reports/M4_names_final.png: Halo City with its new district today and new, two other cities, a phone)
    rows = [
        [("HALO CITY  today (Double Helix built; no name of M4's)", T, "pc", "halo_final", False), ("HALO CITY  with the names", N, "pc", "halo_final", True)],
        [("NEON HARBOR  with the names", N, "pc", "neon", True), ("JACKPOT CITY  with the names", N, "pc", "jackpot", True)],
        [("PHONE  Halo City today", T, "phone", "phone_halo", False), ("PHONE  Halo City with the names", N, "phone", "phone_halo", True),
         ("PHONE  Neon Harbor with the names", N, "phone", "phone_neon", True)],
    ]
HEAD = 250
H = HEAD
for r in rows:
    h = PHH if r[0][2] == "phone" else PCH
    H += CAP + h + G
H += 40
page = Image.new("RGBA", (WPAGE, H), PAGE + (255,))
d = ImageDraw.Draw(page)
d.text((G, 24), "Names on the map: the final check" if FINAL else "Names on the map for every city and place", font=font(46, True), fill=TEXT)
if "regions" in NAMES:  # (the one table's JSON mirror, m4_data/names_table.json)
    nn = len(set(st["name"] for R in NAMES["regions"].values() for st in R["streets"]))
else:
    nn = len(set(r["name"] for r in NAMES["roads"]))
d.text((G, 86), "Every street of the new land and Halo City now has a name (%d new street names), plus the names of city parts, towns, landmarks, "
       "things to do and small places." % nn, font=font(24), fill=MUTED)
d.text((G, 120), "Each picture is what the real map code places, at true size. Green words are new; grey words were already there. "
       "Street names show when you zoom in, like Downtown's.", font=font(24), fill=MUTED)
# the rank table, plain
ranks = [("CITY", "always (as today)"), ("TOWN", "from x%.1f zoom" % (0.07 / KMIN)), ("CITY PART", "from x%.1f" % (0.09 / KMIN)),
         ("LANDMARK", "from x%.1f" % (0.16 / KMIN)), ("STREET", "from x%.1f (as today)" % (0.17 / KMIN)), ("THING TO DO", "from x%.1f" % (0.22 / KMIN)),
         ("SMALL PLACE", "from x%.1f" % (0.30 / KMIN))]
x = G
d.text((x, 168), "When each kind of name appears (x = zoom compared with the whole map; the map opens at x%.0f):" % (0.538 / KMIN), font=font(22, True), fill=TEXT)
x = G
for a, b in ranks:
    s = "%s  %s" % (a, b)
    d.rounded_rectangle([x, 204, x + d.textlength(s, font=font(21)) + 24, 238], 8, fill=PANEL)
    d.text((x + 12, 207), s, font=font(21), fill=TEXT)
    x += d.textlength(s, font=font(21)) + 36
y = HEAD
for r in rows:
    phone = r[0][2] == "phone"
    w, h = (PHW, PHH) if phone else (PCW, PCH)
    n = len(r)
    x0 = (WPAGE - (n * w + (n - 1) * G)) // 2
    for i, (title, D, dev, name, hl) in enumerate(r):
        im, inview, winwords, k = draw_panel(D, dev, name, hl)
        x = x0 + i * (w + G)
        d.text((x, y + 6), title, font=font(24, True), fill=TEXT)
        d.text((x, y + 36), "%d street names and %d place words in view   (zoom x%.1f)" % (inview, winwords, k / KMIN), font=font(19), fill=MUTED)
        page.alpha_composite(im, (x, y + CAP))
        d.rectangle([x - 1, y + CAP - 1, x + w, y + CAP + h], outline=(70, 76, 86), width=1)
    y += CAP + h + G
page.convert("RGB").save(OUT, optimize=True)
print("m4_picture: %d x %d -> %s" % (WPAGE, H, OUT))
