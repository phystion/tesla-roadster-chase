"""s4_built_views.py (coordinator, 2026-11-25): flat views of the three BUILT Halo places, drawn from the parts dumped
out of the place (stage_readback/S4b_parts_<id>.lua: JSON rows of name, size, CFrame components, colour, transparency).
Studio's viewport drew black for the capture tool, so this stands in for stills: every part as its box in its own colour,
far parts first. Kit meshes show as their boxes. usage: python -I s4_built_views.py <stage_readback> <out.png>"""
import json
import sys
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

src, out = Path(sys.argv[1]), Path(sys.argv[2])


def load(pid):
    return json.loads((src / f"S4b_parts_{pid}.lua").read_text(encoding="utf-8"))


def corners(row):
    x, y, z, r00, r01, r02, r10, r11, r12, r20, r21, r22 = row["cf"]
    sx, sy, sz = (v / 2 for v in row["s"])
    pts = []
    for a in (-sx, sx):
        for b in (-sy, sy):
            for c in (-sz, sz):
                pts.append((x + r00 * a + r01 * b + r02 * c, y + r10 * a + r11 * b + r12 * c, z + r20 * a + r21 * b + r22 * c))
    return pts


def hull(points):
    pts = sorted(set((round(px, 3), round(py, 3)) for px, py in points))
    if len(pts) <= 2:
        return pts

    def cross(o, a, b):
        return (a[0] - o[0]) * (b[1] - o[1]) - (a[1] - o[1]) * (b[0] - o[0])

    lower, upper = [], []
    for p in pts:
        while len(lower) >= 2 and cross(lower[-2], lower[-1], p) <= 0:
            lower.pop()
        lower.append(p)
    for p in reversed(pts):
        while len(upper) >= 2 and cross(upper[-2], upper[-1], p) <= 0:
            upper.pop()
        upper.append(p)
    return lower[:-1] + upper[:-1]


def view(rows, proj, depth, keep, w, h, pad=18, bg=(206, 214, 226)):
    """proj: world point -> (sx, sy) in studs (sy up); depth: world point -> bigger = nearer the eye."""
    items = []
    for row in rows:
        cs = corners(row)
        if not keep(row, cs):
            continue
        items.append((max(depth(c) for c in cs), [proj(c) for c in cs], row))
    items.sort(key=lambda t: t[0])
    xs = [p[0] for _, ps, _ in items for p in ps]
    ys = [p[1] for _, ps, _ in items for p in ps]
    x0, x1, y0, y1 = min(xs), max(xs), min(ys), max(ys)
    s = min((w - 2 * pad) / (x1 - x0), (h - 2 * pad) / (y1 - y0))
    img = Image.new("RGBA", (w, h), bg + (255,))
    ox = (w - (x1 - x0) * s) / 2
    oy = (h - (y1 - y0) * s) / 2
    for _, ps, row in items:
        poly = hull([(ox + (px - x0) * s, h - oy - (py - y0) * s) for px, py in ps])
        if len(poly) < 3:
            continue
        a = int(255 * (1 - min(row["t"], 0.85)))
        col = tuple(row["col"])
        layer = Image.new("RGBA", (w, h), (0, 0, 0, 0))
        d = ImageDraw.Draw(layer)
        edge = tuple(int(c * 0.62) for c in col)
        d.polygon(poly, fill=col + (a,), outline=edge + (min(255, a + 40),))
        img = Image.alpha_composite(img, layer)
    return img.convert("RGB"), s


try:
    font = ImageFont.truetype("segoeuib.ttf", 22)
    small = ImageFont.truetype("segoeui.ttf", 15)
except OSError:
    font = small = ImageFont.load_default()

bank, robots, balloons = load("halo"), load("halo1"), load("halo2")
panels = []
# the bank: its front (it faces +Z: the eye stands south, east on the right)
img, _ = view(bank, lambda c: (c[0], c[1]), lambda c: c[2], lambda r, cs: True, 760, 620)
panels.append(("HALO CITY BANK: the front, from Aero East", f"{len(bank)} parts shown; the cyan ring stands on masts over the roof", img))
# the bank from its east side (eye east, looking west: north on the right)
img, _ = view(bank, lambda c: (-c[2], c[1]), lambda c: c[0], lambda r, cs: True, 980, 620)
panels.append(("HALO CITY BANK: the east side", "glass curtain and fins over the kit's ground storey", img))
# each shop from above with the roof and ceiling left out (fronts face -Z: north up)
for rows, title, note in ((robots, "ROBOT WORKS: THE CLEAN ROOM, from above (roof off)", "the room inside the room, the corridor round it"),
                          (balloons, "BALLOON OUTFITTER: THE BASKET FIELD, from above (roof off)", "six balloon baskets, racks on three walls")):
    floor = min(min(c[1] for c in corners(r)) for r in rows)
    img, _ = view(rows, lambda c: (-c[0], -c[2]), lambda c: c[1],
                  lambda r, cs, f=floor: min(c[1] for c in cs) < f + 11.0 and not (max(c[1] for c in cs) > f + 14.0 and (r["s"][0] > 30 or r["s"][2] > 30) and min(c[1] for c in cs) > f + 9.0), 870, 700)
    panels.append((title, note + f"; {len(rows)} parts shown", img))
W = 760 + 980 + 3 * 24
H = 620 + 700 + 4 * 24 + 2 * 60
sheet = Image.new("RGB", (W, H), (22, 24, 30))
d = ImageDraw.Draw(sheet)
pos = [(24, 24), (24 + 760 + 24, 24), (24, 24 + 620 + 60 + 24), (24 + 870 + 24, 24 + 620 + 60 + 24)]
for (title, note, img), (x, y) in zip(panels, pos):
    d.text((x, y), title, font=font, fill=(240, 242, 248))
    d.text((x, y + 30), note, font=small, fill=(160, 170, 190))
    sheet.paste(img, (x, y + 56))
sheet.save(out)
print(out, sheet.size)
