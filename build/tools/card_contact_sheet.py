"""Contact sheets for the garage / crate card art (ART agent, 2026-10-21).

    python -I build/tools/card_contact_sheet.py galaxy  [--out assets/icons/cardart/sheet_galaxy.png]
    python -I build/tools/card_contact_sheet.py full    [--out assets/icons/cardart/contact_sheet.png]

Mocks every card at its real size in the real card style (Garage:card / cardTag / cardBadge, the
crate roll tile in ShopCrates:reveal), from the layer PNGs in assets/icons/cardart and
assets/icons/paintbucket, tinted exactly like the UI does (ImageColor3 multiplies the white effect
layer; animated items show a few frames). Sizes are GUI units at UIScale 1 (the PC design is
1280x720, the phone design 844x390: a 100-unit PC card is 100 px at 720p and 150 px at 1080p; a
phone card is 86 units, ~95 pt on a big phone, ~68 pt on a small one, so "small phone" = x0.79).
Missing layers draw a labelled placeholder, so the sheet can be built before every image exists.
"""
import argparse
import colorsys
import math
import os

import numpy as np
from PIL import Image, ImageDraw, ImageFont

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
ICONS = os.path.join(ROOT, "assets", "icons")
ART = os.path.join(ICONS, "cardart")
PB = os.path.join(ICONS, "paintbucket")
SS = 4  # supersampling for every card

FONT_B = "C:/Windows/Fonts/segoeuib.ttf"
FONT_R = "C:/Windows/Fonts/segoeui.ttf"
CARD_BG = (22, 26, 33)
RAISED = (38, 43, 50)
CHARCOAL = (20, 23, 27)
HAIR = (58, 64, 73)
SILVER = (230, 233, 237)
MUTED = (140, 147, 156)
CYAN = (95, 227, 255)
PAGE = (12, 14, 18)
RARITY = {"Common": (170, 178, 190), "Rare": (70, 160, 255), "Epic": (175, 100, 255), "Legendary": (255, 190, 60)}

_cache: dict = {}


def font(size: int, bold: bool = True) -> ImageFont.FreeTypeFont:
    key = (size, bold)
    if key not in _cache:
        _cache[key] = ImageFont.truetype(FONT_B if bold else FONT_R, size)
    return _cache[key]


def load(path: str):
    if path not in _cache:
        _cache[path] = Image.open(path).convert("RGBA") if os.path.exists(path) else None
    return _cache[path]


def tinted(img: Image.Image, color) -> Image.Image:
    """ImageColor3: multiplies RGB, keeps alpha."""
    a = np.asarray(img, dtype=np.float32).copy()
    for i in range(3):
        a[..., i] *= color[i] / 255.0
    return Image.fromarray(np.clip(a, 0, 255).astype(np.uint8), "RGBA")


def gradient_tinted(img: Image.Image, shift: float, rotation: float) -> Image.Image:
    """A UIGradient rainbow over the image (CardArt.rainbowAt: 6 keys, hue span 0.83, S 0.72)."""
    w, h = img.size
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    r = np.radians(rotation)
    # UIGradient: position along the rotated axis through the box, 0..1
    proj = ((xx / w - 0.5) * np.cos(r) + (yy / h - 0.5) * np.sin(r))
    span = 0.5 * (abs(np.cos(r)) + abs(np.sin(r)))
    u = np.clip(proj / (2 * span) + 0.5, 0, 1)
    hue = (u * 1.6 + shift) % 1  # CardArt RAINBOW_SPAN
    rgb = np.zeros((h, w, 3), dtype=np.float32)
    # vectorised hsv->rgb (S 0.72, V 1)
    s, v = 0.72, 1.0
    i6 = np.floor(hue * 6).astype(int) % 6
    f = hue * 6 - np.floor(hue * 6)
    p, q, t = v * (1 - s), v * (1 - s * f), v * (1 - s * (1 - f))
    sel = [(v, t, p), (q, v, p), (p, v, t), (p, q, v), (t, p, v), (v, p, q)]
    for k, (cr, cg, cb) in enumerate(sel):
        m = i6 == k
        rgb[..., 0][m] = (cr if np.isscalar(cr) else cr[m])
        rgb[..., 1][m] = (cg if np.isscalar(cg) else cg[m])
        rgb[..., 2][m] = (cb if np.isscalar(cb) else cb[m])
    a = np.asarray(img, dtype=np.float32).copy()
    a[..., :3] *= rgb
    return Image.fromarray(np.clip(a, 0, 255).astype(np.uint8), "RGBA")


def hsv255(h: float, s: float, v: float):
    r, g, b = colorsys.hsv_to_rgb(h % 1, s, v)
    return (int(r * 255), int(g * 255), int(b * 255))


def lift(color, min_value: float):
    r, g, b = (c / 255 for c in color)
    h, s, v = colorsys.rgb_to_hsv(r, g, b)
    if v < min_value:
        v = min_value
    return tuple(int(c * 255) for c in colorsys.hsv_to_rgb(h, s, v))


# ------------------------------------------------------------------------------------------------
# Art painters: each returns an RGBA image of the art (any size) or None (placeholder)
# ------------------------------------------------------------------------------------------------
KINDS = {  # mirrors CardArt.lua KINDS
    "Underglow": dict(base="glow_base", fx="glow_fx", aspect=4 / 3, width=0.9, at=(0.5, 0.42)),
    "BoostColor": dict(base="jets_base", fx="jets_fx", aspect=4 / 3, width=0.9, at=(0.5, 0.42)),
    "Trail": dict(base="trail_base", fx="trail_fx", aspect=4 / 3, width=0.9, at=(0.5, 0.42)),
    "Tint": dict(base="tint_base", fx="tint_fx", aspect=4 / 3, width=0.9, at=(0.5, 0.42), boost=2.4),
    "Interior": dict(base="cabin_base", fx="cabin_fx", aspect=1, width=0.66, at=(0.5, 0.43), min_value=0.34),
    "Engine": dict(base="engine_tier_base", fx="engine_tier_fx", aspect=1, width=0.6, at=(0.5, 0.42)),
}


ART_SRC = os.path.join(ART, "planb")  # the in-game-render art (2026-10-21); engine_tier_* stays in ART


def art_path(name: str) -> str:
    p = os.path.join(ART_SRC, name + ".png")
    return p if os.path.exists(p) else os.path.join(ART, name + ".png")


def layered(kind: str, item: dict, frame: float = 0.0):
    k = KINDS[kind]
    base = load(art_path(k["base"]))
    fx = load(art_path(k["fx"]))
    top = load(art_path(k["base"].replace("_base", "_top")))
    if base is None or fx is None:
        return None
    out = layered_inner(k, base, fx, item, frame)
    if top is not None:
        out.alpha_composite(top)
    return out


def layered_inner(k, base, fx, item, frame):
    out = base.copy()
    anim = item.get("anim")
    if anim == "cycle":
        col = hsv255(frame * 0.15 + 0.85, 0.75, 1)
        out.alpha_composite(tinted(fx, col))
    elif anim == "rainbow":
        out.alpha_composite(gradient_tinted(fx, frame * 0.08, 32))
    else:
        col = item["color"]
        if k.get("min_value"):
            col = lift(col, k["min_value"])
        if k.get("boost"):
            col = tuple(min(255, int(c * k["boost"])) for c in col)
        out.alpha_composite(tinted(fx, col))
    return out


def bucket(item: dict):
    body = load(os.path.join(PB, "bucket_body.png"))
    if item.get("galaxy"):
        paint = load(os.path.join(PB, f"bucket_galaxy_{item['galaxy'].lower()}.png"))
        if body is None or paint is None:
            return None
        out = body.copy()
        out.alpha_composite(paint)
        return out
    paint = load(os.path.join(PB, "bucket_paint.png"))
    out = body.copy()
    out.alpha_composite(tinted(paint, item["color"]))
    return out


def single(name: str):
    if name.startswith("doors_") and not name.endswith("_base"):
        name = name + "_base"
    return load(art_path(name))


# ------------------------------------------------------------------------------------------------
# Card chrome
# ------------------------------------------------------------------------------------------------
def paste_art(card: Image.Image, art, n: int, width: float, aspect: float, at, label: str):
    w = int(n * width)
    h = int(w / aspect)
    x, y = int(n * at[0] - w / 2), int(n * at[1] - h / 2)
    if art is None:
        d = ImageDraw.Draw(card)
        d.rounded_rectangle([x, y, x + w, y + h], radius=6 * SS, outline=(90, 96, 106, 255), width=SS)
        f = font(max(8, int(n * 0.1)))
        tw = d.textlength(label, font=f)
        d.text((x + w / 2 - tw / 2, y + h / 2 - n * 0.06), label, font=f, fill=MUTED + (255,))
        return
    a = art.resize((w, h), Image.LANCZOS) if abs(art.width / art.height - aspect) < 0.02 else fit(art, w, h)
    card.alpha_composite(a, (x, y))


def fit(img: Image.Image, w: int, h: int) -> Image.Image:
    k = min(w / img.width, h / img.height)
    r = img.resize((max(1, int(img.width * k)), max(1, int(img.height * k))), Image.LANCZOS)
    c = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    c.alpha_composite(r, ((w - r.width) // 2, (h - r.height) // 2))
    return c


def cross(card: Image.Image, n: int, size_k: float = 0.3, thick: int = 2):
    d = ImageDraw.Draw(card)
    c = n / 2
    s = n * size_k / 2
    d.line([(c - s, c - s), (c + s, c + s)], fill=(84, 90, 99, 255), width=thick * SS)
    d.line([(c - s, c + s), (c + s, c - s)], fill=(84, 90, 99, 255), width=thick * SS)


def check(d: ImageDraw.ImageDraw, cx: float, cy: float, s: float, color, width: int):
    d.line([(cx - s * 0.45, cy), (cx - s * 0.1, cy + s * 0.35), (cx + s * 0.5, cy - s * 0.35)], fill=color, width=width, joint="curve")


def padlock(d: ImageDraw.ImageDraw, x: float, y: float, s: float, color):
    d.rounded_rectangle([x + s * 0.15, y + s * 0.45, x + s * 0.85, y + s], radius=s * 0.12, fill=color)
    d.arc([x + s * 0.27, y + s * 0.05, x + s * 0.73, y + s * 0.75], 180, 360, fill=color, width=max(1, int(s * 0.14)))


def tag(card: Image.Image, n: int, phone: bool, cost=None, crate=False, robux=False):
    if cost is None and not crate and not robux:
        return
    d = ImageDraw.Draw(card)
    h = (18 if phone else 24) * SS
    pad = 7 * SS
    gap = 4 * SS
    ic = (13 if phone else 17) * SS
    f = font((10 if phone else 13) * SS)
    parts = []
    if cost is not None:
        text = f"{cost:,}"
        tw = d.textlength(text, font=f)
        width = pad * 2 + ic + gap + tw
    else:
        width = pad * 2 + ic + gap + int(ic * 0.85)
    x0 = n / 2 - width / 2
    y1 = n - 5 * SS
    y0 = y1 - h
    d.rounded_rectangle([x0, y0, x0 + width, y1], radius=h / 2, fill=(8, 10, 14, 224))
    if cost is not None:
        cash = load(os.path.join(ICONS, "cash.png"))
        cash = cash.resize((int(ic * 1.15), int(ic * 1.15)), Image.LANCZOS)
        card.alpha_composite(cash, (int(x0 + pad - ic * 0.075), int((y0 + y1) / 2 - cash.height / 2)))
        d.text((x0 + pad + ic + gap, (y0 + y1) / 2), text, font=f, fill=(250, 251, 253, 255), anchor="lm")
    else:
        crate_ic = load(os.path.join(ICONS, "crate_street.png")).resize((int(ic * 1.15), int(ic * 1.15)), Image.LANCZOS)
        card.alpha_composite(crate_ic, (int(x0 + pad - ic * 0.075), int((y0 + y1) / 2 - crate_ic.height / 2)))
        padlock(d, x0 + pad + ic + gap, (y0 + y1) / 2 - ic * 0.42, ic * 0.85, (176, 183, 194, 255))


def badge(card: Image.Image, n: int, phone: bool, equipped: bool):
    d = ImageDraw.Draw(card)
    ds = (18 if phone else 24) * SS
    x1 = n - 5 * SS
    y0 = 9 * SS
    box = [x1 - ds, y0, x1, y0 + ds]
    d.ellipse(box, fill=(10, 40, 52, 255) if equipped else (8, 10, 14, 191),
              outline=(95, 227, 255, 255) if equipped else (176, 183, 194, 128), width=(2 if equipped else 1) * SS)
    check(d, x1 - ds / 2, y0 + ds / 2, ds * 0.5, (176, 183, 194, 255), max(1, int(ds * 0.09)))


def garage_card(ch: int, art_fn, rarity: str, phone: bool, cost=None, crate=False, equipped=None, selected=False, robux_mark=False):
    n = ch * SS
    card = Image.new("RGBA", (n, n), (0, 0, 0, 0))
    d = ImageDraw.Draw(card)
    d.rounded_rectangle([0, 0, n - 1, n - 1], radius=10 * SS, fill=CARD_BG + (255,),
                        outline=(SILVER if selected else HAIR) + (255,), width=(3 if selected else 1) * SS)
    art_fn(card, n)
    bh = (3 if phone else 4) * SS
    d.rounded_rectangle([9 * SS, 4 * SS, n - 9 * SS, 4 * SS + bh], radius=bh / 2, fill=RARITY[rarity] + (255,))
    if equipped is not None:
        badge(card, n, phone, equipped)
    else:
        tag(card, n, phone, cost=cost, crate=crate)
    return card.resize((ch, ch), Image.LANCZOS)


SLOT_ICON = {"Paint": "paint", "Tint": "tint", "Underglow": "underglow", "BoostColor": "flame", "Trail": "trail",
             "Rims": "rims", "Interior": "cabin", "Engine": "engine", "Doors": "doors"}


def crate_tile(tile: int, art_fn, slot: str, rarity: str):
    n = tile * SS
    card = Image.new("RGBA", (n, n), (0, 0, 0, 0))
    d = ImageDraw.Draw(card)
    d.rounded_rectangle([0, 0, n - 1, n - 1], radius=8 * SS, fill=RAISED + (255,))
    art_fn(card, n)
    ic_name = SLOT_ICON.get(slot)
    if ic_name:
        bs = int(n * 0.34)
        d.ellipse([4 * SS, 4 * SS, 4 * SS + bs, 4 * SS + bs], fill=CHARCOAL + (204,))
        ic = load(os.path.join(ICONS, ic_name + ".png"))
        if ic is not None:
            s = int(n * 0.26 * 1.15)
            card.alpha_composite(ic.resize((s, s), Image.LANCZOS), (int(4 * SS + bs / 2 - s / 2), int(4 * SS + bs / 2 - s / 2)))
    d.rounded_rectangle([5 * SS, n - 3 * SS - 4 * SS, n - 5 * SS, n - 3 * SS], radius=2 * SS, fill=RARITY[rarity] + (255,))
    return card.resize((tile, tile), Image.LANCZOS)


# ------------------------------------------------------------------------------------------------
# Item -> art painter
# ------------------------------------------------------------------------------------------------
def painter(slot: str, item: dict, frame: float = 0.0, crate: bool = False):
    def paint(card: Image.Image, n: int):
        if item.get("none"):
            cross(card, n)
            return
        at_shift = 0.08 if crate else 0.0
        if slot == "Paint":
            art = bucket(item)
            s = int(n * 0.68)
            if art is not None:
                a = art.resize((s, s), Image.LANCZOS)
                card.alpha_composite(a, (int(n / 2 - s / 2), int(n * 0.45 - s / 2)))  # MenuKit.bucket's spot
            return
        if slot == "Doors":
            art = single("doors_" + item["id"].lower())
            paste_art(card, art, n, 0.86, 4 / 3, (0.5, 0.42 + at_shift), "Codex")
            return
        if slot in KINDS:
            k = KINDS[slot]
            art = layered(slot, item, frame)
            paste_art(card, art, n, k["width"], k["aspect"], (k["at"][0], k["at"][1] + at_shift), "Codex")
            return
        if slot == "Upgrade":
            art = single(item["icon"]) if item.get("icon") else None
            s = int(n * 0.42 * 1.15)
            if art is not None:
                card.alpha_composite(art.resize((s, s), Image.LANCZOS), (int(n / 2 - s / 2), int(n * 0.38 - s / 2)))
            else:
                paste_art(card, None, n, 0.48, 1, (0.5, 0.38), "Codex")
            # level pips
            d = ImageDraw.Draw(card)
            lv, mx = item.get("level", 2), 5
            pw = (n - 20 * SS - 3 * SS * (mx - 1)) / mx
            for i in range(mx):
                x = 10 * SS + i * (pw + 3 * SS)
                col = (96, 166, 255, 255) if i < lv else (176, 183, 194, 77)
                d.rounded_rectangle([x, n - 10 * SS - 6 * SS, x + pw, n - 10 * SS], radius=2 * SS, fill=col)
            return
    return paint


def text(sheet: Image.Image, xy, s: str, size: int = 16, color=SILVER, bold=True):
    ImageDraw.Draw(sheet).text(xy, s, font=font(size, bold), fill=color + (255,))


# ------------------------------------------------------------------------------------------------
# Sheets
# ------------------------------------------------------------------------------------------------
PAINTS = [
    dict(id="Silver", color=(185, 191, 202), rarity="Common", equipped=True),
    dict(id="Orange", color=(236, 108, 38), rarity="Rare", cost=2400),
    dict(id="Purple", galaxy="Violet", color=(16, 10, 34), rarity="Epic", crate=True),
    dict(id="Pink", galaxy="Rose", color=(30, 10, 26), rarity="Epic", crate=True),
]


def row(sheet, x, y, slot, items, ch, phone, gap=None, frame=0.0, select=None):
    gap = gap or (8 if phone else 10)
    for i, it in enumerate(items):
        c = garage_card(ch, painter(slot, it, frame), it["rarity"], phone, cost=it.get("cost"), crate=it.get("crate", False),
                        equipped=(True if it.get("equipped") else (False if it.get("owned") else None)), selected=(select == i))
        sheet.alpha_composite(c, (x + i * (ch + gap), y))
    return x + len(items) * (ch + gap)


def sheet_galaxy(out: str):
    W, H = 1180, 560
    sheet = Image.new("RGBA", (W, H), PAGE + (255,))
    text(sheet, (20, 14), "GALAXY PAINT BUCKETS  -  the nebula baked into the bucket's paint layer, on the same can, untinted", 18)
    text(sheet, (20, 40), "Paint cards at real size (GUI units). Silver / Orange are today's tinted buckets for comparison.", 13, MUTED, False)
    y = 72
    for label, ch, phone in (("PC 100", 100, False), ("PHONE 86", 86, True), ("SMALL PHONE 68", 68, True)):
        text(sheet, (20, y + ch / 2 - 8), label, 13, MUTED)
        row(sheet, 170, y, "Paint", PAINTS, ch, phone, select=2)
        y += ch + 18
    text(sheet, (20, y + 6), "CRATE ROLL TILES (PC 104 / phone 72, slot badge top-left)", 13, MUTED)
    y += 30
    x = 170
    for tile in (104, 72):
        for it in PAINTS[2:]:
            t = crate_tile(tile, painter("Paint", it, crate=True), "Paint", it["rarity"])
            sheet.alpha_composite(t, (x, y))
            x += tile + 12
        x += 30
    # big view
    for i, it in enumerate(PAINTS[2:]):
        b = bucket(it)
        sheet.alpha_composite(b.resize((150, 150), Image.LANCZOS), (840 + i * 160, 300))
    text(sheet, (840, 460), "2x detail", 12, MUTED, False)
    sheet.convert("RGB").save(out)
    print("saved", out)


def drawn_icon(card: Image.Image, n: int, kind: str, color=(250, 251, 253, 255)):
    """Today's frame-drawn ShopIcons (DRAW.speed / DRAW.wrench) at Garage's 0.42 x card, centre y 0.38."""
    d = ImageDraw.Draw(card)
    s = n * 0.42
    cx, cy = n / 2, n * 0.38
    t = max(2, int(s / SS * 0.1 + 0.5)) * SS
    if kind == "speed":
        r = s * 0.82 / 2
        oy = s * 0.06
        box = [cx - r, cy + oy - r, cx + r, cy + oy + r]
        # top 60% of the ring visible: from angle where y = top + 0.6 * 2r
        yc = -r + 1.2 * r
        ang = math.degrees(math.asin(max(-1, min(1, yc / r))))
        d.arc(box, 180 - ang, 360 + ang, fill=color, width=t)
        L = s * 0.36
        ax, ay = cx + s * 0.1, cy - s * 0.04
        dx, dy = math.cos(math.radians(-40)) * L / 2, math.sin(math.radians(-40)) * L / 2
        d.line([(ax - dx, ay - dy), (ax + dx, ay + dy)], fill=color, width=t)
    elif kind == "wrench":
        t2 = t + SS
        L = s * 0.66
        ax, ay = cx + s * 0.04, cy + s * 0.06
        dx, dy = math.cos(math.radians(45 + 90)) * L / 2, math.sin(math.radians(45 + 90)) * L / 2
        d.line([(ax - dx, ay - dy), (ax + dx, ay + dy)], fill=color, width=t2)
        r = s * 0.38 / 2
        rx, ry = cx - s * 0.16, cy - s * 0.18
        d.ellipse([rx - r, ry - r, rx + r, ry + r], outline=color, width=t2)


def upgrade_card(ch: int, phone: bool, icon=None, drawn=None, level=2, selected=False):
    n = ch * SS
    card = Image.new("RGBA", (n, n), (0, 0, 0, 0))
    d = ImageDraw.Draw(card)
    d.rounded_rectangle([0, 0, n - 1, n - 1], radius=10 * SS, fill=CARD_BG + (255,),
                        outline=(SILVER if selected else HAIR) + (255,), width=(3 if selected else 1) * SS)
    if icon is not None:
        s = int(n * 0.42 * 1.15)  # Garage drawIcon: an image fills 1.15 x its 0.42-card holder
        card.alpha_composite(icon.resize((s, s), Image.LANCZOS), (int(n / 2 - s / 2), int(n * 0.38 - s / 2)))
    elif drawn:
        drawn_icon(card, n, drawn)
    mx = 5
    ph = (5 if phone else 6) * SS
    pw = (n - 20 * SS - 3 * SS * (mx - 1)) / mx
    for i in range(mx):
        x = 10 * SS + i * (pw + 3 * SS)
        col = (96, 166, 255, 255) if i < level else (176, 183, 194, 77)
        d.rounded_rectangle([x, n - 10 * SS - ph, x + pw, n - 10 * SS], radius=2 * SS, fill=col)
    return card.resize((ch, ch), Image.LANCZOS)


def detail_visual(w: int, h: int, icon: Image.Image, glow=(96, 166, 255)):
    """Garage:itemVisual for an icon: the dark stage, a lit floor, a soft glow and the icon at 0.74 h."""
    n = SS
    W, H = w * n, h * n
    im = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    stage = Image.new("RGBA", (W, H), (14, 18, 26, 191))
    floor = np.zeros((H, W, 4), dtype=np.float32)
    ramp = np.clip((np.arange(H)[:, None] - H / 2) / (H / 2), 0, 1)
    floor[..., 0], floor[..., 1], floor[..., 2] = 70, 82, 104
    floor[..., 3] = (ramp * 0.45 * 255).repeat(W, axis=1)
    stage.alpha_composite(Image.fromarray(floor.astype(np.uint8), "RGBA"))
    g = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    gd = ImageDraw.Draw(g)
    gw, gh = h * 1.5 * n, h * 0.9 * n
    gd.ellipse([W / 2 - gw / 2, H * 0.52 - gh / 2, W / 2 + gw / 2, H * 0.52 + gh / 2], fill=glow + (56,))
    stage.alpha_composite(g)
    s = int(h * 0.74 * 1.15 * n)
    stage.alpha_composite(icon.resize((s, s), Image.LANCZOS), (int(W / 2 - s / 2), int(H / 2 - s / 2)))
    mask = Image.new("L", (W, H), 0)
    ImageDraw.Draw(mask).rounded_rectangle([0, 0, W - 1, H - 1], radius=8 * n, fill=255)
    im.paste(stage, (0, 0), mask)
    ImageDraw.Draw(im).rounded_rectangle([0, 0, W - 1, H - 1], radius=8 * n, outline=(176, 183, 194, 51), width=n)
    return im.resize((w, h), Image.LANCZOS)


def sheet_upgrades(out: str):
    flame = load(os.path.join(ICONS, "flame.png"))
    speed = load(os.path.join(ART, "speed.png"))
    handling = load(os.path.join(ART, "handling.png"))
    W, H = 1240, 640
    sheet = Image.new("RGBA", (W, H), PAGE + (255,))
    text(sheet, (20, 14), "UPGRADES  -  new SPEED and HANDLING icons (procedural chrome, same set as the JETS thruster)", 18)
    text(sheet, (20, 40), "The real Upgrade card row (JETS / SPEED / HANDLING, level pips under the icon) at real size. JETS is unchanged.", 13, MUTED, False)
    y = 76
    for label, ch, phone in (("PC 100", 100, False), ("PHONE 86", 86, True), ("SMALL PHONE 68", 68, True)):
        text(sheet, (20, y + ch / 2 - 18), label, 13, MUTED)
        x = 190
        text(sheet, (x, y - 18), "BEFORE (today)" if label == "PC 100" else "", 12, MUTED)
        for i, (ic, dr) in enumerate(((flame, None), (None, "speed"), (None, "wrench"))):
            sheet.alpha_composite(upgrade_card(ch, phone, icon=ic, drawn=dr, level=(1, 3, 2)[i], selected=(i == 2)), (x, y))
            x += ch + (8 if phone else 10)
        x += 60
        text(sheet, (x, y - 18), "AFTER" if label == "PC 100" else "", 12, (96, 166, 255))
        for i, ic in enumerate((flame, speed, handling)):
            sheet.alpha_composite(upgrade_card(ch, phone, icon=ic, level=(1, 3, 2)[i], selected=(i == 2)), (x, y))
            x += ch + (8 if phone else 10)
        y += ch + 34
    # the detail card's big view (PC: up to 240 tall; phones 52-96)
    text(sheet, (20, y + 4), "DETAIL CARD (the big view above the stats)", 13, MUTED)
    y += 28
    x = 190
    for ic in (speed, handling):
        sheet.alpha_composite(detail_visual(304, 180, ic), (x, y))
        x += 320
    for ic in (speed, handling):
        sheet.alpha_composite(detail_visual(226, 80, ic), (x, y))
        x += 236
    sheet.convert("RGB").save(out)
    print("saved", out)


# ------------------------------------------------------------------------------------------------
# Today's looks (Garage.drawCard as of 2026-10-21), for the BEFORE rows
# ------------------------------------------------------------------------------------------------
RAINBOW_KEYS = [(0, (255, 70, 70)), (0.25, (255, 210, 60)), (0.5, (80, 255, 140)), (0.75, (80, 160, 255)), (1, (220, 90, 255))]


def rainbow_at(u: float):
    for (a, ca), (b, cb) in zip(RAINBOW_KEYS, RAINBOW_KEYS[1:]):
        if u <= b:
            t = (u - a) / (b - a)
            return tuple(int(ca[i] + (cb[i] - ca[i]) * t) for i in range(3))
    return RAINBOW_KEYS[-1][1]


def frame_layer(n: int, box, color, radius, alpha_fn=None, rainbow=False):
    """A rounded frame (box = x0, y0, x1, y1 in px), optionally with a horizontal transparency ramp."""
    x0, y0, x1, y1 = [int(v) for v in box]
    w, h = max(1, x1 - x0), max(1, y1 - y0)
    m = Image.new("L", (w, h), 0)
    ImageDraw.Draw(m).rounded_rectangle([0, 0, w - 1, h - 1], radius=min(radius, h / 2, w / 2), fill=255)
    a = np.asarray(m, dtype=np.float32) / 255
    rgb = np.zeros((h, w, 3), dtype=np.float32)
    u = np.linspace(0, 1, w)
    if rainbow:
        cols = np.array([rainbow_at(x) for x in u], dtype=np.float32)
        rgb[...] = cols[None, :, :]
    else:
        rgb[...] = np.array(color, dtype=np.float32)
    if alpha_fn is not None:
        a = a * alpha_fn(u)[None, :]
    layer = Image.fromarray(np.dstack([rgb, a * 255]).astype(np.uint8), "RGBA")
    full = Image.new("RGBA", (n, n), (0, 0, 0, 0))
    full.alpha_composite(layer, (x0, y0))
    return full


def before_painter(slot: str, item: dict, phone: bool):
    def paint(card: Image.Image, n: int):
        col = item["color"]
        animated = item.get("anim") in ("cycle", "rainbow")
        if item.get("none"):
            cross(card, n)
            return
        if slot == "Paint":
            painter("Paint", item)(card, n)
            return
        if slot in ("BoostColor", "Interior", "Tint"):
            # the whole card in the colour, a white -> 0.68 grey vertical ramp
            m = Image.new("L", (n, n), 0)
            ImageDraw.Draw(m).rounded_rectangle([0, 0, n - 1, n - 1], radius=10 * SS, fill=255)
            ramp = np.linspace(1.0, 0.68, n)[:, None]
            rgb = np.zeros((n, n, 3), dtype=np.float32)
            for i in range(3):
                rgb[..., i] = col[i] * ramp * (1 if i < 2 else 0.72 / 0.68 if False else 1)
            sw = Image.fromarray(np.dstack([rgb, np.asarray(m, dtype=np.float32)]).astype(np.uint8), "RGBA")
            card.alpha_composite(sw)
            if slot == "Tint":
                sheen = Image.new("RGBA", (int(n * 0.18), int(n * 1.6)), (255, 255, 255, 46))
                sheen = sheen.rotate(-24, expand=True, resample=Image.BICUBIC)
                tmp = Image.new("RGBA", (n, n), (0, 0, 0, 0))
                tmp.alpha_composite(sheen, (int(n * 0.62 - sheen.width / 2), int(n * 0.5 - sheen.height / 2)))
                tmp.putalpha(Image.fromarray(np.minimum(np.asarray(tmp.getchannel("A")), np.asarray(m)).astype(np.uint8)))
                card.alpha_composite(tmp)
            return
        if slot == "Underglow":
            w, h = n * 0.86, n * 0.42
            box = (n / 2 - w / 2, n * 0.86 - h, n / 2 + w / 2, n * 0.86)
            ramp = lambda u: np.interp(u, [0, 0.5, 1], [0, 0.95, 0])
            card.alpha_composite(frame_layer(n, box, col, h / 2, ramp, rainbow=animated))
            bw, bh = n * 0.62, n * 0.18
            card.alpha_composite(frame_layer(n, (n / 2 - bw / 2, n * 0.6 - bh, n / 2 + bw / 2, n * 0.6), (16, 17, 19), 4 * SS))
            return
        if slot == "Trail":
            th = (5 if phone else 7) * SS
            for i, yk in enumerate((0.3, 0.52)):
                end = 1.0 if i == 0 else 0.8
                ramp = lambda u, e=end: np.interp(u, [0, 1], [0, e])
                box = (n * 0.08, n * yk - th / 2, n * 0.08 + n * 0.78, n * yk + th / 2)
                card.alpha_composite(frame_layer(n, box, col, th / 2, ramp, rainbow=animated))
            return
        if slot == "Doors":
            dark = tuple(int(c * 0.35) for c in col)
            m = Image.new("L", (n, n), 0)
            ImageDraw.Draw(m).rounded_rectangle([0, 0, n - 1, n - 1], radius=10 * SS, fill=255)
            bg = Image.new("RGBA", (n, n), dark + (255,))
            bg.putalpha(m)
            card.alpha_composite(bg)
            ic = load(os.path.join(ICONS, "doors.png"))
            s = int(n * 0.62 * 1.15)
            card.alpha_composite(ic.resize((s, s), Image.LANCZOS), (int(n / 2 - s / 2), int(n / 2 - s / 2)))
            return
        if slot == "Rims":
            rims_flat(card, n, col)
            return
    return paint


def rims_flat(card: Image.Image, n: int, col):
    d = ImageDraw.Draw(card)
    D = n * 0.66
    c = n / 2
    d.ellipse([c - D / 2, c - D / 2, c + D / 2, c + D / 2], fill=(16, 17, 19, 255))
    r = D * 0.74 / 2
    d.ellipse([c - r, c - r, c + r, c + r], fill=tuple(col) + (255,))
    for k in range(6):
        a = math.radians(k * 60 + 15)
        x, y = c + math.sin(a) * D * 0.17, c - math.cos(a) * D * 0.17
        L = D * 0.34 / 2
        dx, dy = math.sin(a) * L, -math.cos(a) * L
        d.line([(x - dx, y - dy), (x + dx, y + dy)], fill=(40, 43, 48, 255), width=2 * SS)
    h = D * 0.18 / 2
    d.ellipse([c - h, c - h, c + h, c + h], fill=(40, 43, 48, 255))


# ------------------------------------------------------------------------------------------------
# The full sheet
# ------------------------------------------------------------------------------------------------
def it(id_, color, rarity, **kw):
    d = dict(id=id_, color=color, rarity=rarity)
    d.update(kw)
    return d


GLOW = [it("None", (60, 64, 72), "Common", none=True, equipped=True), it("White", (235, 240, 255), "Common", cost=1500),
        it("Cyan", (95, 227, 255), "Rare", cost=2500), it("Red", (255, 50, 60), "Rare", cost=2500),
        it("Violet", (160, 90, 255), "Epic", cost=4000), it("Green", (90, 255, 120), "Epic", cost=4000),
        it("Gold", (255, 190, 60), "Legendary", crate=True), it("Pulse", (255, 90, 200), "Legendary", crate=True, anim="cycle")]
JETS = [it("Ice", (112, 223, 255), "Common", equipped=True), it("Orange", (255, 144, 49), "Common", cost=250),
        it("Green", (136, 255, 105), "Common", cost=400), it("Violet", (166, 119, 255), "Common", cost=500),
        it("White", (245, 250, 255), "Common", cost=750), it("Red", (255, 60, 50), "Rare", cost=2000),
        it("Pink", (255, 92, 200), "Rare", crate=True), it("Gold", (255, 200, 80), "Epic", crate=True)]
TRAIL = [it("None", (60, 64, 72), "Common", none=True, equipped=True), it("White", (235, 240, 255), "Common", cost=2000),
         it("Cyan", (95, 227, 255), "Rare", cost=3500), it("Red", (255, 50, 60), "Rare", cost=3500),
         it("Violet", (160, 90, 255), "Epic", crate=True), it("Rainbow", (255, 120, 80), "Legendary", crate=True, anim="rainbow")]
CABIN = [it("Ivory", (225, 220, 206), "Common", equipped=True), it("Black", (34, 38, 45), "Common", cost=200),
         it("Tan", (155, 103, 62), "Common", cost=350), it("Red", (145, 34, 43), "Common", cost=500)]
TINT = [it("Factory", (40, 28, 22), "Common", equipped=True), it("Smoke", (12, 12, 14), "Common", cost=400),
        it("Blue", (22, 38, 70), "Common", cost=800), it("Emerald", (18, 52, 40), "Rare", cost=1200),
        it("Violet", (48, 24, 74), "Epic", crate=True), it("Gold", (120, 92, 34), "Legendary", crate=True)]
DOORS = [it("Butterfly", (150, 156, 166), "Common", equipped=True), it("GullWing", (95, 227, 255), "Epic", cost=12000)]
ENGINES = [it("Stock", (150, 156, 166), "Common", equipped=True), it("Sport", (95, 227, 255), "Rare", cost=25000),
           it("Race", (175, 100, 255), "Epic", cost=100000), it("Hyper", (255, 190, 60), "Legendary", cost=400000)]
CRATE_MIX = [("Paint", it("Blue", (35, 107, 237), "Common")), ("Underglow", GLOW[2]), ("Interior", CABIN[2]),
             ("Trail", TRAIL[5]), ("BoostColor", JETS[1]), ("Rims", it("Bronze", (150, 104, 62), "Rare")),
             ("Doors", DOORS[1]), ("Tint", TINT[1]), ("Paint", it("Purple", (16, 10, 34), "Epic", galaxy="Violet")),
             ("Underglow", GLOW[7]), ("BoostColor", JETS[5]), ("Interior", CABIN[1])]


# the items in the two live rolls captured 2026-10-21 (assets/menu/screens/before_art_crate_roll_*.png)
PC_SEQ = [("Trail", TRAIL[2]), ("Interior", CABIN[1]), ("Rims", it("Chrome", (225, 230, 238), "Rare")),
          ("Paint", it("Purple", (16, 10, 34), "Epic", galaxy="Violet")), ("Trail", TRAIL[2]), ("BoostColor", JETS[5]),
          ("Interior", CABIN[2]), ("Rims", it("Gunmetal", (74, 79, 88), "Common"))]
PHONE_SEQ = [("BoostColor", JETS[5]), ("BoostColor", JETS[6]), ("Doors", DOORS[1]),
             ("Paint", it("Pink", (30, 10, 26), "Epic", galaxy="Rose")), ("Underglow", GLOW[5]),
             ("Paint", it("Orange", (236, 108, 38), "Rare")), ("Paint", it("Gold", (205, 168, 95), "Rare")), ("BoostColor", JETS[5])]


def after_painter(slot: str, item: dict, frame: float = 0.0, crate: bool = False):
    if slot == "Rims":
        return lambda card, n: rims_flat(card, n, item["color"])
    return painter(slot, item, frame, crate)


def strip(sheet, x, y, tile, items, after: bool, window: int, gap=None):
    gap = gap if gap is not None else (8 if tile < 90 else 12)
    n_fit = window // (tile + gap)
    win = Image.new("RGBA", (window, tile + 20), (28, 32, 38, 217))
    m = Image.new("L", win.size, 0)
    ImageDraw.Draw(m).rounded_rectangle([0, 0, win.width - 1, win.height - 1], radius=12, fill=255)
    win.putalpha(Image.fromarray(np.minimum(np.asarray(win.getchannel("A")), np.asarray(m)).astype(np.uint8)))
    for i, (slot, item) in enumerate(items[:n_fit]):
        fn = after_painter(slot, item, 0.0, True) if after else before_painter(slot, item, tile < 90)
        t = crate_tile(tile, fn, slot, item["rarity"])
        win.alpha_composite(t, (gap // 2 + i * (tile + gap), 10))
    ImageDraw.Draw(win).line([(window / 2, 0), (window / 2, win.height)], fill=SILVER + (255,), width=2)
    sheet.alpha_composite(win, (x, y))
    return y + win.height


def garage_row(sheet, x, y, slot, items, ch, phone, after: bool, select=None, frame=0.0):
    gap = 8 if phone else 10
    for i, item in enumerate(items):
        fn = after_painter(slot, item, frame) if after else before_painter(slot, item, phone)
        eq = True if item.get("equipped") else None
        c = garage_card(ch, fn, item["rarity"], phone, cost=item.get("cost"), crate=item.get("crate", False),
                        equipped=eq, selected=(select == i))
        sheet.alpha_composite(c, (x + i * (ch + gap), y))
    return x + len(items) * (ch + gap)


def odds_row(sheet, x, y, slot, item, rowsH, after: bool, name: str, pct: str):
    sw = rowsH - 6
    n = sw * SS
    im = Image.new("RGBA", (n, n), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    if after and slot not in ("Paint", "Rims"):
        d.rounded_rectangle([0, 0, n - 1, n - 1], radius=4 * SS, fill=(16, 19, 25, 255), outline=RARITY[item["rarity"]] + (255,), width=2 * SS)
        # the art a little bigger than the swatch, like the bucket in the odds rows (rowsH + 2)
        big = (rowsH + 2) * SS
        tmp = Image.new("RGBA", (big, big), (0, 0, 0, 0))
        k = KINDS.get(slot)
        if slot == "Doors":
            paste_art(tmp, single("doors_" + item["id"].lower()), big, 1.0, 4 / 3, (0.5, 0.5), "")
        elif k:
            paste_art(tmp, layered(slot, item), big, min(1.0, k["width"] / 0.86), k["aspect"], (0.5, 0.5), "")
        im.alpha_composite(tmp.crop(((big - n) // 2, (big - n) // 2, (big - n) // 2 + n, (big - n) // 2 + n)))
    else:
        d.rounded_rectangle([0, 0, n - 1, n - 1], radius=4 * SS, fill=tuple(item["color"]) + (255,), outline=RARITY[item["rarity"]] + (255,), width=2 * SS)
    sheet.alpha_composite(im.resize((sw, sw), Image.LANCZOS), (x + 8, y + 3))
    text(sheet, (x + rowsH + 10, y + rowsH / 2 - 8), name, 12 if rowsH > 22 else 10, SILVER)
    text(sheet, (x + 300, y + rowsH / 2 - 8), pct, 12 if rowsH > 22 else 10, RARITY[item["rarity"]])


def sheet_full(out: str):
    W = 1900
    H = 3000
    sheet = Image.new("RGBA", (W, H), PAGE + (255,))
    text(sheet, (24, 16), "GARAGE + CRATE CARD ART  -  contact sheet (nothing uploaded yet except the galaxy buckets)", 22)
    text(sheet, (24, 48), "Real sizes in GUI units: PC card 100, phone card 86 (small phones show it at ~68); crate roll tiles 104 / 72. "
         "Each kind is a neutral base + a white effect layer tinted per item, one upload pair per kind.", 14, MUTED, False)
    y = 86
    # 1. crate roll: the REAL roll captured in game today vs the same items with the new art
    text(sheet, (24, y), "1  CRATE ROLL  -  before = a live roll captured in game today;  after = the same items with the new art", 17, CYAN)
    y += 30
    screens = os.path.join(ROOT, "assets", "menu", "screens")
    for label, shot, box, tile, gap, seq in (
        ("PC", "before_art_crate_roll_pc.png", (516, 292, 1397, 414), 102, 11, PC_SEQ),
        ("PHONE", "before_art_crate_roll_iphone16pm.png", (248, 260, 1188, 397), 105, 12, PHONE_SEQ),
    ):
        real = load(os.path.join(screens, shot))
        text(sheet, (24, y + 46), label + " before", 13, MUTED)
        if real is not None:
            sheet.alpha_composite(real.crop(box), (160, y))
        y += box[3] - box[1] + 8
        text(sheet, (24, y + 46), label + " after", 13, (96, 166, 255))
        y = strip(sheet, 160, y, tile, seq, True, box[2] - box[0], gap) + 22
    # reveal cards
    text(sheet, (24, y), "Reveal card (168)", 13, MUTED)
    x = 160
    for slot, item in (("Underglow", GLOW[6]), ("Interior", CABIN[3]), ("BoostColor", JETS[5]), ("Trail", TRAIL[5])):
        n = 168 * SS
        card = Image.new("RGBA", (n, n), (0, 0, 0, 0))
        d = ImageDraw.Draw(card)
        d.rounded_rectangle([0, 0, n - 1, n - 1], radius=14 * SS, fill=RAISED + (255,), outline=RARITY[item["rarity"]] + (255,), width=3 * SS)
        after_painter(slot, item)(card, n)
        sheet.alpha_composite(card.resize((168, 168), Image.LANCZOS), (x, y))
        x += 190
    y += 190
    # 2. garage rows
    text(sheet, (24, y), "2  GARAGE CARDS  (before / after, PC 100 and phone 86)", 17, CYAN)
    y += 34
    for title, slot, items, sel in (("GLOW", "Underglow", GLOW, 2), ("JETS", "BoostColor", JETS, 2), ("TRAIL", "Trail", TRAIL, 2),
                                    ("CABIN", "Interior", CABIN, 1), ("TINT (option)", "Tint", TINT, 2), ("DOORS (flat)", "Doors", DOORS, 1)):
        text(sheet, (24, y + 4), title, 15)
        text(sheet, (24, y + 26), "before", 12, MUTED)
        garage_row(sheet, 160, y, slot, items, 100, False, False, select=sel)
        y += 108
        text(sheet, (24, y + 26), "after", 12, (96, 166, 255))
        xe = garage_row(sheet, 160, y, slot, items, 100, False, True, select=sel)
        garage_row(sheet, max(xe + 30, 1060), y + 14, slot, items, 86 if len(items) <= 6 else 68, True, True, select=sel)
        y += 118
    # 3. odds rows
    text(sheet, (24, y), "3  CRATE ODDS ROWS  (26 px rows; names are shared across kinds, e.g. CYAN glow vs CYAN trail)", 17, CYAN)
    y += 30
    rows = [("Underglow", GLOW[2], "CYAN", "2.80%"), ("Trail", TRAIL[2], "CYAN", "2.80%"), ("BoostColor", JETS[5], "INFERNO", "2.80%"),
            ("Interior", CABIN[2], "SADDLE TAN", "4.43%"), ("Tint", TINT[1], "SMOKE", "4.43%")]
    for i, (slot, item, name, pct) in enumerate(rows):
        odds_row(sheet, 160, y + i * 28, slot, item, 26, False, name, pct)
        odds_row(sheet, 620, y + i * 28, slot, item, 26, True, name, pct)
    text(sheet, (160, y - 2 + 5 * 28), "before", 12, MUTED)
    text(sheet, (620, y - 2 + 5 * 28), "after", 12, (96, 166, 255))
    y += 5 * 28 + 34
    # 4. animated items
    text(sheet, (24, y), "4  ANIMATED ITEMS  (per-frame, gentle: Pulse hue turns every ~6.7 s, Rainbow flows along the ribbons; frames 1.5 s apart)", 17, CYAN)
    y += 30
    x = 160
    for f in range(5):
        sheet.alpha_composite(garage_card(100, after_painter("Underglow", GLOW[7], f * 1.5), "Legendary", False, crate=True), (x, y))
        x += 110
    x += 40
    for f in range(5):
        sheet.alpha_composite(garage_card(100, after_painter("Trail", TRAIL[5], f * 1.5), "Legendary", False, crate=True), (x, y))
        x += 110
    y += 130
    # 5. engine option
    text(sheet, (24, y), "5  ENGINE (optional)  -  today: one picture for all tiers;  option: the accent lights in the tier colour", 17, CYAN)
    y += 30
    text(sheet, (24, y + 40), "today", 12, MUTED)
    for i, item in enumerate(ENGINES):
        icon = load(os.path.join(ICONS, "engine.png"))
        def p(card, n, ic=icon):
            s = int(n * 0.5 * 1.15)
            card.alpha_composite(ic.resize((s, s), Image.LANCZOS), (int(n / 2 - s / 2), int(n * 0.42 - s / 2)))
        sheet.alpha_composite(garage_card(100, p, item["rarity"], False, cost=item.get("cost"), equipped=True if item.get("equipped") else None), (160 + i * 110, y))
    text(sheet, (620, y + 40), "option", 12, (96, 166, 255))
    for i, item in enumerate(ENGINES):
        sheet.alpha_composite(garage_card(100, after_painter("Engine", item), item["rarity"], False, cost=item.get("cost"),
                                          equipped=True if item.get("equipped") else None), (700 + i * 110, y))
    y += 130
    sheet = sheet.crop((0, 0, W, min(H, y + 20)))
    sheet.convert("RGB").save(out)
    print("saved", out, sheet.size)


def anim_gif(out: str, seconds: float = 6.7, fps: int = 20, scale: int = 2):
    """The animated items as they move in game (CardArt: Pulse hue 0.15 turns/s, Rainbow flow 0.08/s)."""
    frames = []
    ch = 100
    for i in range(int(seconds * fps)):
        t = i / fps
        im = Image.new("RGBA", (2 * ch + 30, ch + 20), PAGE + (255,))
        im.alpha_composite(garage_card(ch, after_painter("Underglow", GLOW[7], t), "Legendary", False, crate=True), (10, 10))
        im.alpha_composite(garage_card(ch, after_painter("Trail", TRAIL[5], t), "Legendary", False, crate=True), (20 + ch, 10))
        im = im.resize((im.width * scale, im.height * scale), Image.LANCZOS)
        frames.append(im.convert("RGB").quantize(colors=255, method=Image.Quantize.MEDIANCUT, dither=Image.Dither.NONE))
    frames[0].save(out, save_all=True, append_images=frames[1:], duration=int(1000 / fps), loop=0, optimize=False)
    print("saved", out, len(frames), "frames")


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("which", choices=["galaxy", "upgrades", "full", "anim"])
    ap.add_argument("--out", default=None)
    a = ap.parse_args()
    if a.which == "galaxy":
        sheet_galaxy(a.out or os.path.join(ART, "sheet_galaxy.png"))
    elif a.which == "upgrades":
        sheet_upgrades(a.out or os.path.join(ART, "sheet_upgrades.png"))
    elif a.which == "anim":
        anim_gif(a.out or os.path.join(ART, "anim_pulse_rainbow.gif"))
    else:
        sheet_full(a.out or os.path.join(ART, "contact_sheet.png"))


if __name__ == "__main__":
    main()
