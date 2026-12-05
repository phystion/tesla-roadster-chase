"""Admin Gold, the MONEY RUN's exclusive moving paint (2026-11-13; for the top individual reward the user chose "A new exclusive paint ...
a new moving paint made for this event"; the event: flee the police, collect golden money bags).

    python -I "[UPDATE TREES/admin-abuse/tools/admin_gold_tile.py" [--sheet <png>] [--no-bucket]

Writes, the way every moving paint's art is made (admin_blue_tiles.py's own helpers; build/tools/galaxy_bucket.py's own bake):
  assets/paint/galaxy_admingold_tile.png                1024 px RGBA, seamless: the tile Visuals GALAXY "AdminGold" drifts over the paint
                                                        row's base colour (Config Paint "AdminGold": 196, 142, 22), 9 studs a tile
  assets/icons/paintbucket/bucket_galaxy_admingold.png  512 px RGBA: the shop bucket's paint layer with that tile baked in
                                                        (MenuKit.BucketGalaxy.AdminGold, drawn untinted over the can)
The look: money in fine gold line over a deeper gold weave. Rows of coins (a beaded rim, an inner ring, a cut gem in the middle) and
rows of gold bars (a bevel line, a gem stamp), staggered, a small four-point glint between them; under them a soft basket weave in a
darker gold; over it all a slow broad sheen, so the gold seems to catch the light as the tile drifts. Shapes only, every one the same
mirrored and upside down (Visuals projects the tile onto all six faces of the body panels: letters or a dollar sign would read
backwards on some); nothing fine enough to turn to noise at car size.
Seamless by construction: every shape is drawn again one tile over wherever it crosses an edge, the weave and the sheen are periodic
on the tile, every glow is a blur done in the frequency domain (it wraps).
Nothing is uploaded here. The ids go into src/Shared/EventCosmetics.lua (Images) after the uploads.
"""
import argparse
import importlib.util
import math
import os

import numpy as np
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.normpath(os.path.join(HERE, "..", "..", ".."))  # Roadster Escape
PAINT = os.path.join(ROOT, "assets", "paint")
KEY = "admingold"
BASE = (196, 142, 22)  # Config Paint "AdminGold": the base under the tile

# the golds
DEEP = (104, 64, 2)  # the weave's shade
GOLD = (232, 176, 46)
LIGHT = (255, 216, 104)
PALE = (255, 240, 186)
WHITE = (255, 252, 236)


def load(name: str, path: str):
    spec = importlib.util.spec_from_file_location(name, path)
    mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)
    return mod


T = load("admin_blue_tiles", os.path.join(HERE, "admin_blue_tiles.py"))  # blur, wrapped drawing, Comp (its own copy for this script)
T.BASE = BASE  # (Comp fills fully clear pixels with the base colour)
N, SS, S = T.N, T.SS, T.S

COLS, ROWS = 5, 6  # motif sites a tile: rows staggered by half a column (ROWS even, so the stagger wraps)
PX, PY = S / COLS, S / ROWS
WEAVE = 28  # threads across the tile along each diagonal


def weave() -> np.ndarray:
    """A basket weave on the two diagonals, 0..1 (1 = the middle of a thread on top). Periodic on the tile."""
    yy, xx = np.mgrid[0:S, 0:S].astype(np.float32)
    L = S / WEAVE
    p, q = (xx + yy) / L, (xx - yy) / L
    a, b = np.floor(p), np.floor(q)
    fp, fq = p - a, q - b
    over = ((a + b) % 2) == 0
    sp, sq = np.sin(math.pi * fp), np.sin(math.pi * fq)
    return np.where(over, sp * (0.72 + 0.28 * sq), sq * (0.72 + 0.28 * sp)).astype(np.float32)


def sheen() -> np.ndarray:
    """Broad soft bands of light across the tile, 0..1. Periodic on the tile."""
    ys, xs = np.mgrid[0:S, 0:S].astype(np.float32) / S
    s = (0.5 + 0.5 * np.sin(2 * math.pi * (xs + ys) + 0.7)) * 0.62 + (0.5 + 0.5 * np.sin(2 * math.pi * (2 * xs - ys) + 2.1)) * 0.38
    return (s ** 2).astype(np.float32)


def ring(draw, cx, cy, r, width, steps=96):
    pts = [(cx + math.cos(2 * math.pi * k / steps) * r, cy + math.sin(2 * math.pi * k / steps) * r) for k in range(steps + 1)]
    T.wline(draw, pts, width)


def rhombus(cx, cy, hw, hh):
    return [(cx, cy - hh), (cx + hw, cy), (cx, cy + hh), (cx - hw, cy)]


def round_rect(cx, cy, hw, hh, r, steps=8):
    pts = []
    for qx, qy, a0 in ((1, -1, -90), (1, 1, 0), (-1, 1, 90), (-1, -1, 180)):
        ox, oy = cx + qx * (hw - r), cy + qy * (hh - r)
        for k in range(steps + 1):
            a = math.radians(a0 + 90 * k / steps)
            pts.append((ox + math.cos(a) * r, oy + math.sin(a) * r))
    return pts


def glint(draw, cx, cy, length, fill=255):
    """A four-point star: two slim rhombi."""
    T.wpoly(draw, rhombus(cx, cy, length, length * 0.16), fill=fill)
    T.wpoly(draw, rhombus(cx, cy, length * 0.16, length), fill=fill)


def gold_tile() -> Image.Image:
    comp = T.Comp()
    # the weave: a darker gold between and under the threads, a little light along each thread's middle
    w = weave()
    comp.over(DEEP, 0.62 - 0.30 * w)
    comp.over(LIGHT, w ** 4, 0.10)
    # the sheen
    comp.over(LIGHT, sheen(), 0.22)

    layers = {k: T.canvas() for k in ("fill", "line", "fine", "hot")}
    draw = {k: v[1] for k, v in layers.items()}
    u = SS  # one final pixel
    for j in range(ROWS):
        for i in range(COLS):
            cx = (i + 0.25 + 0.5 * (j % 2)) * PX
            cy = (j + 0.5) * PY
            cx %= S
            if j % 2 == 0:
                # a coin: a beaded rim, an inner ring, a cut gem in the middle
                R = 58 * u
                T.wdot(draw["fill"], cx, cy, R)
                ring(draw["line"], cx, cy, R - 3 * u, 6 * u)
                ring(draw["fine"], cx, cy, R * 0.66, 2.6 * u)
                for k in range(24):
                    a = 2 * math.pi * (k + 0.5) / 24
                    T.wdot(draw["fine"], cx + math.cos(a) * R * 0.8, cy + math.sin(a) * R * 0.8, 2.3 * u)
                gem = rhombus(cx, cy, R * 0.25, R * 0.4)
                T.wline(draw["line"], gem + [gem[0]], 4.5 * u)
                T.wline(draw["fine"], [(cx - R * 0.25, cy), (cx + R * 0.25, cy)], 2.2 * u)
                T.wline(draw["fine"], [(cx, cy - R * 0.4), (cx, cy + R * 0.4)], 2.2 * u)
            else:
                # a gold bar seen from above: its edge, the bevel line inside, a gem stamp
                hw, hh = 70 * u, 36 * u
                body = round_rect(cx, cy, hw, hh, 9 * u)
                T.wpoly(draw["fill"], body)
                T.wline(draw["line"], body + [body[0]], 6 * u)
                bevel = round_rect(cx, cy, hw - 12 * u, hh - 11 * u, 5 * u)
                T.wline(draw["fine"], bevel + [bevel[0]], 2.6 * u)
                gem = rhombus(cx, cy, 15 * u, 9 * u)
                T.wline(draw["line"], gem + [gem[0]], 4 * u)
            # between two motifs of a row: a small four-point glint
            glint(draw["hot"], (cx + PX / 2) % S, cy, 15 * u)
    m = {k: T.as_mask(v[0]) for k, v in layers.items()}
    # coins and bars: a lighter gold body the weave shows through a little, a soft glow round the lines, the lines themselves
    comp.over(GOLD, T.blur(m["fill"], 1.5 * SS), 0.46)
    comp.over(LIGHT, T.blur(m["fill"], 22 * SS) * T.blur(m["fill"], 1.5 * SS), 0.2)  # a lift toward each body's middle
    comp.over(DEEP, T.blur(m["line"], 5 * SS), 0.55)  # a shade hugging the lines: they read as raised
    comp.over(LIGHT, T.blur(m["line"], 0.9 * SS), 1.0)
    comp.over(PALE, T.blur(m["fine"], 0.7 * SS), 0.9)
    comp.over(LIGHT, T.blur(m["hot"], 7 * SS), 1.3)
    comp.over(WHITE, T.blur(m["hot"], 0.9 * SS), 1.0)
    return comp.image()


def seam_report(img: Image.Image) -> str:
    """Opposite edges against neighbouring rows / columns inside the tile, over the base colour and in the alpha."""
    a = np.asarray(img).astype(np.float32)
    al = a[..., 3:4] / 255
    c = np.concatenate([a[..., :3] * al + np.asarray(BASE, dtype=np.float32) * (1 - al), a[..., 3:4]], axis=2)
    dx = np.abs(np.diff(c, axis=1)).mean(axis=(0, 2))  # every neighbouring column pair
    dy = np.abs(np.diff(c, axis=0)).mean(axis=(1, 2))
    wx = float(np.abs(c[:, 0] - c[:, -1]).mean())
    wy = float(np.abs(c[0, :] - c[-1, :]).mean())
    px = float((dx < wx).mean() * 100)  # share of inner pairs that differ LESS than the seam pair (its percentile)
    py = float((dy < wy).mean() * 100)
    return (f"seam: wrap x {wx:.3f} (inner pairs mean {dx.mean():.3f}, max {dx.max():.3f}, percentile {px:.0f}) | "
            f"wrap y {wy:.3f} (inner mean {dy.mean():.3f}, max {dy.max():.3f}, percentile {py:.0f}) | "
            f"alpha min {a[..., 3].min():.0f} mean {a[..., 3].mean():.0f} max {a[..., 3].max():.0f}")


def bake_bucket() -> str:
    gb = load("galaxy_bucket", os.path.join(ROOT, "build", "tools", "galaxy_bucket.py"))
    gb.BASES[KEY] = BASE
    paint = np.asarray(Image.open(os.path.join(gb.PB, "bucket_paint.png")).convert("RGBA"), dtype=np.float32)
    out = os.path.join(gb.PB, f"bucket_galaxy_{KEY}.png")
    gb.bake(KEY, paint).save(out)
    return out


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--sheet", default=None)
    ap.add_argument("--no-bucket", action="store_true")
    a = ap.parse_args()
    img = gold_tile()
    p = os.path.join(PAINT, f"galaxy_{KEY}_tile.png")
    img.save(p)
    print("tile", p, img.size, img.mode)
    print(seam_report(img))
    bucket = None
    if not a.no_bucket:
        bucket = bake_bucket()
        print("bucket", bucket, Image.open(bucket).size)
    if a.sheet:
        # the tile 2 x 2 over the base colour (how it repeats on the car), the plain base beside it, the bucket on its can at card sizes
        cell = 640
        sheet = Image.new("RGB", (cell + 24 * 3 + 420, cell + 48), (22, 26, 33))
        big = Image.new("RGBA", (N * 2, N * 2), BASE + (255,))
        for ox in (0, N):
            for oy in (0, N):
                big.alpha_composite(img, (ox, oy))
        sheet.paste(big.convert("RGB").resize((cell, cell), Image.LANCZOS), (24, 24))
        x0 = cell + 48
        sheet.paste(Image.new("RGB", (120, 120), BASE), (x0, 24))
        if bucket:
            pb = os.path.dirname(bucket)
            body = Image.open(os.path.join(pb, "bucket_body.png")).convert("RGBA")
            can = body.copy()
            can.alpha_composite(Image.open(bucket).convert("RGBA"))
            plain = body.copy()
            layer = np.asarray(Image.open(os.path.join(pb, "bucket_paint.png")).convert("RGBA"), dtype=np.float32)
            layer[..., :3] *= np.asarray(BASE, dtype=np.float32) / 255  # the fallback: the plain paint layer tinted the row's colour
            plain.alpha_composite(Image.fromarray(layer.astype(np.uint8), "RGBA"))
            sheet.paste(can.resize((300, 300), Image.LANCZOS).convert("RGB"), (x0, 160), can.resize((300, 300), Image.LANCZOS))
            for k, s in enumerate((96, 68, 46)):
                im = can.resize((s, s), Image.LANCZOS)
                sheet.paste(im.convert("RGB"), (x0 + k * 110, 480), im)
                im2 = plain.resize((s, s), Image.LANCZOS)
                sheet.paste(im2.convert("RGB"), (x0 + k * 110, 590), im2)
        os.makedirs(os.path.dirname(os.path.abspath(a.sheet)), exist_ok=True)
        sheet.save(a.sheet)
        print("sheet", a.sheet)


if __name__ == "__main__":
    main()
