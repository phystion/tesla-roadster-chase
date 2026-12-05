# m1_points_picture.py (contract M1, "just map points"): reports\M1_points.png. Everything in it comes from the code's own
# numbers:
#   * the points and the badges beside them: the frames the REAL staged UI/MinimapPOI.point and today's UI/MapIcons.badge
#     made on stand-ins (m1_points_dump.luau), drawn by m1_render.py;
#   * the marks on the maps: the rows the REAL staged UI/MinimapPOI made from Shared/BankHeist and Shared/Activities, the
#     district names where the real staged UI/WorldMap put them, the ground from UI/MapData, the roads from
#     Shared/RoadNetwork (m1_map_dump.luau).
# Three parts: the two points (a store's lit and grey, a thing to do's) large and at each map's true pixels beside a bank
# badge for scale; four minimap windows at their true scale (x2.2); the big map at its whole-world zoom with all 31
# points and the 7 standing badges to scale.
# Run: python -I m1_points_picture.py <points.json> <map.json> <out.png>
import json
import math
import os
import sys

from PIL import Image, ImageDraw, ImageFont

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import m1_render as R  # noqa: E402

points_path, map_path, out_path = sys.argv[1], sys.argv[2], sys.argv[3]
DUMP = json.load(open(points_path, encoding="utf-8"))
ITEMS = DUMP["items"]
SZ = DUMP["sizes"]
MAP = json.load(open(map_path, encoding="utf-8"))

# the map's own colours (UI/MapLayers.C)
C = {
    "land": (34, 47, 39), "forest": (27, 39, 32), "park": (45, 68, 49), "sand": (98, 89, 66), "water": (24, 55, 78),
    "urban": (46, 50, 57), "casing": (13, 15, 19), "road": (150, 156, 166), "highway": (206, 210, 217), "dirt": (138, 118, 88),
    "under": (170, 118, 178),
}
PAGE = (18, 20, 24)
PANEL = (28, 32, 38)
TEXT = (230, 233, 237)
MUTED = (150, 157, 166)
NAME_COLOR = (196, 201, 209)


def rgb255(c):
    return tuple(int(v * 255 + 0.5) for v in c)


def font(size, bold=False):
    for name in (["segoeuib.ttf", "arialbd.ttf"] if bold else ["segoeui.ttf", "arial.ttf"]):
        try:
            return ImageFont.truetype(os.path.join("C:/Windows/Fonts", name), size)
        except OSError:
            pass
    return ImageFont.load_default()


def find(kind, name, size, lit):
    for it in ITEMS:
        if it["kind"] == kind and it["name"] == name and it["size"] == size and it.get("lit") == lit:
            return it
    raise KeyError((kind, name, size, lit))


_cache = {}


def art(kind, name, size, lit, zoom, pad=3):
    key = (kind, name, size, lit, zoom, pad)
    if key not in _cache:
        it = find(kind, name, size, lit)
        _cache[key] = Image.fromarray(R.to_rgba8(R.render(it["nodes"], it["centre"], it["size"], zoom, pad=pad)), "RGBA")
    return _cache[key]


def mark_art(p, d_badge_lit, d_badge_quiet, d_point, zoom):
    """a place of the map as the code draws it: a point (stores, things to do) or its badge"""
    if p.get("point"):
        return art("point", p["kind"], d_point, p["lit"], zoom), d_point
    size = d_badge_lit if p["lit"] else d_badge_quiet
    return art("badge", p["icon"], size, p["lit"], zoom), size


def paste_centre(dst, im, cx, cy):
    dst.alpha_composite(im, (int(round(cx - im.width / 2)), int(round(cy - im.height / 2))))


PLACES = MAP["places"]
n_store = sum(1 for p in PLACES if p["kind"] == "store")
n_act = sum(1 for p in PLACES if p["kind"] == "activity")
n_badge = sum(1 for p in PLACES if not p.get("point"))

ROWS = [
    ("bank", "badge", "bank", True, "BANK BADGE  standing (5)", "as today, shown for scale: its icon on a disc, 18 across on the PC minimap, 22 on the big map"),
    ("store", "point", "store", True, "STORE POINT (%d)  new" % n_store, "a shop to rob whose job is ready: the banks' green turned to lime, a rim a darker shade of it"),
    ("store", "point", "store", False, "STORE POINT, waiting", "the same point grey during that store's 10-minute wait or its getaway (the bank badge's rule), same size"),
    ("activity", "point", "activity", True, "THING-TO-DO POINT (%d)  new" % n_act, "racetracks, golf, bowling, jump pads, updrafts, ROADSTER LABS (one point): one magenta, always lit"),
]

W = 2500
TABLE_W = 1560
ROW_H = 150
HEAD = 150
TABLE_H = 56 + ROW_H * len(ROWS)
WIN = 180  # the PC minimap's window, px
WZ = 2.2
MAP_W = W - 80
b = MAP["bounds"]
SCALE = MAP_W / (b[2] - b[0])
MAP_H = int(round((b[3] - b[1]) * SCALE))
wsize = int(WIN * WZ)
TOP_H = max(TABLE_H, 96 + 2 * (wsize + 74))
H = HEAD + TOP_H + 90 + MAP_H + 150

page = Image.new("RGBA", (W, H), PAGE + (255,))
d = ImageDraw.Draw(page)
d.text((40, 26), "M1  map points for the stores and the things to do", font=font(40, True), fill=TEXT)
d.text((40, 80), "Drawn from the staged scripts' own numbers (UI/MinimapPOI's point and its rows made from Shared/BankHeist.Places and "
       "Shared/Activities.Places). Not a screenshot: no Studio was used.", font=font(20), fill=MUTED)
col = DUMP["colors"]
d.text((40, 108), "A point = a plain disc with a darker rim, half a lit badge across, no icon, no text.   Colours:  store %s    thing to do %s    waiting store %s    (bank %s, as today)"
       % (rgb255(col["store"]), rgb255(col["activity"]), rgb255(col["grey"]), rgb255(col["bank"])), font=font(20), fill=MUTED)

# ---------------------------------------------------------------------------------------------------------------------
# the table: a bank badge for scale, then the points
# ---------------------------------------------------------------------------------------------------------------------
tx, ty = 40, HEAD
d.rounded_rectangle([tx, ty, tx + TABLE_W, ty + TABLE_H], 14, fill=PANEL)
cols = [("large (x 6.7)", 420), ("minimap PC  x6", 640), ("true", 770), ("minimap phone  x6", 900), ("true", 1030), ("big map PC  x6", 1180), ("true", 1310), ("big map phone  x6", 1410), ("true", 1510)]
for label, x in cols:
    d.text((tx + x, ty + 16), label, font=font(17), fill=MUTED, anchor="ma")
for r, (name, kind, key, lit, title, what) in enumerate(ROWS):
    y0 = ty + 56 + r * ROW_H
    cy = y0 + ROW_H // 2
    if r > 0:
        d.line([tx + 16, y0, tx + TABLE_W - 16, y0], fill=(46, 51, 59), width=1)
    d.text((tx + 22, cy - 44), title, font=font(21, True), fill=TEXT)
    words, line, lines = what.split(" "), "", []
    for w in words:
        if d.textlength(line + " " + w, font=font(15)) > 300 and line:
            lines.append(line)
            line = w
        else:
            line = (line + " " + w).strip()
    lines.append(line)
    for i, ln in enumerate(lines[:4]):
        d.text((tx + 22, cy - 14 + i * 18), ln, font=font(15), fill=MUTED)
    is_badge = kind == "badge"

    def sizes_for(d_lit, d_quiet, d_point):
        if is_badge:
            return d_lit if lit else d_quiet
        return d_point

    # large: the badge 120, a point 60 (the same scale: a point is half a lit badge)
    big = 120 if is_badge else 60
    d.rounded_rectangle([tx + 420 - 68, cy - 68, tx + 420 + 68, cy + 68], 10, fill=C["land"])
    paste_centre(page, art(kind, key, big, lit, 1.0, 6), tx + 420, cy)

    def small(x, size, up):
        im = art(kind, key, size, lit, 1, 3)
        bigim = im.resize((im.width * up, im.height * up), Image.NEAREST)
        hw, hh = bigim.width // 2 + 2, min(bigim.height // 2 + 2, ROW_H // 2 - 4)
        d.rounded_rectangle([x - hw, cy - hh, x + hw, cy + hh], 6, fill=C["land"])
        paste_centre(page, bigim, x, cy)

    def true_size(x, size):
        d.rounded_rectangle([x - 18, cy - 18, x + 18, cy + 18], 5, fill=C["land"])
        paste_centre(page, art(kind, key, size, lit, 1, 3), x, cy)
        d.text((x, cy + 24), "%d px" % size, font=font(13), fill=(110, 117, 127), anchor="ma")

    for (x_up, x_true, s) in ((640, 770, sizes_for(18, 15, SZ["miniPC"])), (900, 1030, sizes_for(17, 14, SZ["miniPhone"])),
                              (1180, 1310, sizes_for(22, 18, SZ["worldPC"])), (1410, 1510, sizes_for(19, 16, SZ["worldPhone"]))):
        small(tx + x_up, s, 6 if x_up != 1410 else 4)
        true_size(tx + x_true, s)


# ---------------------------------------------------------------------------------------------------------------------
# the ground and the roads, drawn into any view
# ---------------------------------------------------------------------------------------------------------------------
def draw_ground(im, x0, z0, k, ss, road_px=None):
    """im: RGBA image; world (x0, z0) at its top-left; k px per stud (already x ss)"""
    dr = ImageDraw.Draw(im)
    w, h = im.size

    def poly(r, color):
        cx, cz, rw, rh, rot = r
        px, pz = (cx - x0) * k, (cz - z0) * k
        hw, hh = rw * k / 2, rh * k / 2
        rad = math.hypot(hw, hh)
        if px + rad < 0 or pz + rad < 0 or px - rad > w or pz - rad > h:
            return
        a = math.radians(rot)
        ca, sa = math.cos(a), math.sin(a)
        pts = [(px + sx * hw * ca - sy * hh * sa, pz + sx * hw * sa + sy * hh * ca) for sx, sy in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
        dr.polygon(pts, fill=color + (255,))

    for layer in ("forest", "park", "sand", "water", "urban"):
        for r in MAP[layer]:
            poly(r, C[layer])
    for casing in (True, False):
        for kind_pass in ("dirt", "road", "highway"):
            for (ax, az, bx, bz, kind, width, under) in MAP["roads"]:
                kk = "highway" if kind == "highway" else ("dirt" if kind == "dirt" else "road")
                if kk != kind_pass:
                    continue
                p0 = ((ax - x0) * k, (az - z0) * k)
                p1 = ((bx - x0) * k, (bz - z0) * k)
                if max(p0[0], p1[0]) < -50 or max(p0[1], p1[1]) < -50 or min(p0[0], p1[0]) > w + 50 or min(p0[1], p1[1]) > h + 50:
                    continue
                wd = width * 0.62 * k
                if road_px:
                    wd = max(wd, road_px[kk] * ss)
                if under:
                    if not casing:
                        dr.line([p0, p1], fill=C["under"] + (255,), width=max(1, int(round(wd * 0.7))))
                    continue
                if casing:
                    dr.line([p0, p1], fill=C["casing"] + (255,), width=max(1, int(round(wd + 9 * k))))
                else:
                    dr.line([p0, p1], fill=C[kk] + (255,), width=max(1, int(round(wd))))


def nav_arrow(im, cx, cy, a):
    dr = ImageDraw.Draw(im)
    tip, back, wing = -a * 0.46, a * 0.4, a * 0.38
    for colr, grow in (((12, 14, 18), 3), ((246, 248, 250), 0)):
        t = int(a * 0.3 + grow)
        dr.line([(cx, cy + tip), (cx - wing, cy + back)], fill=colr + (255,), width=t)
        dr.line([(cx, cy + tip), (cx + wing, cy + back)], fill=colr + (255,), width=t)


# ---------------------------------------------------------------------------------------------------------------------
# four minimap windows, true scale x 2.2 (PC: the window 180 px, 460 studs from its middle to its edge; quest people,
# police, players are not in this picture)
# ---------------------------------------------------------------------------------------------------------------------
def at_of(pid):
    for p in PLACES:
        if p["id"] == pid:
            return p
    raise KeyError(pid)


def mid(a, b_):
    return ((at_of(a)["x"] + at_of(b_)["x"]) / 2, (at_of(a)["z"] + at_of(b_)["z"]) / 2)


SPOTS = [
    ("Downtown, 110 studs from the MINI MART", (-240, 240)),
    ("Jackpot City, between its two stores", mid("Store_jackpot1", "Store_jackpot2")),
    ("ROADSTER LABS: one point for the campus", (at_of("Act_LABS")["x"] + 120, at_of("Act_LABS")["z"] - 90)),
    ("Coral Key, between the SURF SHOP and the bank", mid("Store_coral1", "BankCoral")),
]
wx0 = tx + TABLE_W + 40
d.text((wx0, HEAD + 4), "The minimap (PC window, x2.2): only what is inside its view", font=font(22, True), fill=TEXT)
d.text((wx0, HEAD + 34), "A point rides the map; it is never held on the rim. Quest people, police,", font=font(16), fill=MUTED)
d.text((wx0, HEAD + 54), "players and the street names are not drawn in this picture.", font=font(16), fill=MUTED)
kmini = (WIN / 2) / 460.0
for i, (title, (hx, hz)) in enumerate(SPOTS):
    gx = wx0 + (i % 2) * (wsize + 30)
    gy = HEAD + 96 + (i // 2) * (wsize + 74)
    ss = 2
    win = Image.new("RGBA", (wsize * ss, wsize * ss), C["land"] + (255,))
    k = kmini * WZ * ss
    x0, z0 = hx - (wsize * ss / 2) / k, hz - (wsize * ss / 2) / k
    draw_ground(win, x0, z0, k, ss)
    win = win.resize((wsize, wsize), Image.LANCZOS)
    shown = []
    # draw order as the code's ZIndex: grey points 9, grey badges 10, lit points 11, lit badges 12
    for z_pass in ((True, False), (False, False), (True, True), (False, True)):
        for p in PLACES:
            if (bool(p.get("point")), p["lit"]) != z_pass:
                continue
            px, pz = (p["x"] - hx) * kmini, (p["z"] - hz) * kmini
            if abs(px) > WIN / 2 + 12 or abs(pz) > WIN / 2 + 12:
                continue
            im, _ = mark_art(p, 18, 15, SZ["miniPC"], WZ)
            paste_centre(win, im, wsize / 2 + px * WZ, wsize / 2 + pz * WZ)
            if abs(px) <= WIN / 2 and abs(pz) <= WIN / 2:
                shown.append(p.get("name") or ("bank" if p["kind"] == "bank" else p["id"]))
    nav_arrow(win, wsize / 2, wsize / 2, 19 * WZ)
    d.rounded_rectangle([gx - 12, gy - 12, gx + wsize + 12, gy + wsize + 12], 28, fill=(30, 34, 41), outline=(15, 17, 21), width=3)
    page.alpha_composite(win, (gx, gy))
    d.text((gx, gy + wsize + 18), title, font=font(16, True), fill=TEXT)
    d.text((gx, gy + wsize + 40), "in view: " + ", ".join(shown), font=font(14), fill=MUTED)

# ---------------------------------------------------------------------------------------------------------------------
# the big map at its whole-world zoom, every mark to scale
# ---------------------------------------------------------------------------------------------------------------------
my = HEAD + TOP_H + 90
mx = 40
d.text((mx, my - 68), "The big map at its whole-world zoom: all %d points (%d stores + %d things to do) and the %d standing badges, to scale"
       % (n_store + n_act, n_store, n_act, n_badge), font=font(26, True), fill=TEXT)
d.text((mx, my - 34), "Sizes as on a PC screen at that zoom (a point %d units, a bank badge 22, of a %d-unit window). The coloured names beside the points are this picture's only: "
       "the game shows no text for them (a tap on one pings it)." % (MAP["world"]["dP"], MAP["world"]["winW"]), font=font(17), fill=MUTED)
ss = 2
world = Image.new("RGBA", (MAP_W * ss, MAP_H * ss), C["land"] + (255,))
draw_ground(world, b[0], b[1], SCALE * ss, ss, road_px={"highway": 1.6, "road": 0.8, "dirt": 0.8})
world = world.resize((MAP_W, MAP_H), Image.LANCZOS)
wd = ImageDraw.Draw(world)
# the whole-world zoom on a PC (the real UI/WorldMap's own least zoom, units a stud: m1_map_dump.luau)
k_world = MAP["world"]["k"]
zoom = SCALE / k_world
# the district names where the real UI/WorldMap.placeNames put them at that zoom (some rows off their anchor, some not
# shown at this zoom: exactly as before the points); under the marks, as in the game
names_shown = 0
name_boxes = []
for dn in MAP["districts"]:
    if not dn["shown"]:
        continue
    names_shown += 1
    px, pz = (dn["x"] - b[0]) * SCALE, (dn["z"] - b[1]) * SCALE + dn["dz"] * zoom
    nf = font(int(round(12 * zoom * 0.62)), True)
    wd.text((px, pz), dn["label"], font=nf, fill=NAME_COLOR + (255,), anchor="mm", stroke_width=2, stroke_fill=(12, 14, 18, 255))
    name_boxes.append(wd.textbbox((px, pz), dn["label"], font=nf, anchor="mm"))
taken = list(name_boxes)  # (this picture's own labels keep off the game's names)
placed = []
# draw order as the code's ZIndex: points 11, grey badges 12, lit badges 13
for z_pass in ("point", "quiet", "lit"):
    for p in PLACES:
        which = "point" if p.get("point") else ("lit" if p["lit"] else "quiet")
        if which != z_pass:
            continue
        px, pz = (p["x"] - b[0]) * SCALE, (p["z"] - b[1]) * SCALE
        im, size = mark_art(p, MAP["world"]["dM"], MAP["world"]["dQ"], MAP["world"]["dP"], zoom)
        paste_centre(world, im, px, pz)
        r = size * zoom / 2
        taken.append((px - r, pz - r, px + r, pz + r))
        placed.append((p, px, pz, r))
# picture-only names beside the points (not over a mark or another name)
f = font(15, True)
for p, px, pz, r in placed:
    if not p.get("point"):
        continue
    text = p.get("name") or p["id"]
    tw = wd.textlength(text, font=f)
    th = 18
    colr = rgb255(p["color"])
    for (ox, oy) in ((r + 6, -th / 2), (-r - 6 - tw, -th / 2), (-tw / 2, r + 4), (-tw / 2, -r - 4 - th), (r + 6, -r - th), (r + 6, r), (-r - 6 - tw, r), (-r - 6 - tw, -r - th)):
        box = (px + ox - 2, pz + oy - 1, px + ox + tw + 2, pz + oy + th + 1)
        if box[0] < 2 or box[1] < 2 or box[2] > MAP_W - 2 or box[3] > MAP_H - 2:
            continue
        if all(box[2] < t[0] or box[0] > t[2] or box[3] < t[1] or box[1] > t[3] for t in taken):
            wd.text((px + ox, pz + oy), text, font=f, fill=colr + (255,), stroke_width=2, stroke_fill=(12, 14, 18, 255))
            taken.append(box)
            break
    else:
        wd.text((px + r + 6, pz - th / 2), text, font=f, fill=colr + (255,), stroke_width=2, stroke_fill=(12, 14, 18, 255))
# a scale bar: 2,000 studs
sb = 2000 * SCALE
wd.line([(30, MAP_H - 30), (30 + sb, MAP_H - 30)], fill=TEXT + (255,), width=4)
wd.text((30 + sb / 2, MAP_H - 38), "2,000 studs", font=font(16, True), fill=TEXT + (255,), anchor="mb", stroke_width=2, stroke_fill=(12, 14, 18, 255))
d.rounded_rectangle([mx - 6, my - 6, mx + MAP_W + 6, my + MAP_H + 6], 10, fill=(13, 15, 19))
page.alpha_composite(world, (mx, my))
d.text((mx, my + MAP_H + 22), "Marks placed: %d store points, %d thing-to-do points (ROADSTER LABS one), and as today %d badges (5 banks, Home, the garage)." % (n_store, n_act, n_badge),
       font=font(18), fill=MUTED)
d.text((mx, my + MAP_H + 50), "The minimap never pins a point to its rim; the big map shows all of them at every zoom. District names (grey capitals) stand exactly where they "
       "stand today: %d of %d show at this zoom, before and after; a point may lie on a letter." % (names_shown, len(MAP["districts"])), font=font(18), fill=MUTED)

page.convert("RGB").save(out_path, optimize=True)
print("wrote", out_path, page.size, "mark zoom on the map %.2f" % zoom)
