"""New moving paints (2026-11-06, user: "for the admin blue make it a different moving decal like if you can make it admin related. for the Career
yellow make it shiny like have sparkles like gold. Name it career Gold").

    python -I "[UPDATE TREES]/admin-abuse/tools/admin_paints.py" [--preview-dir <dir>]

Makes, like the game's own moving paints (Visuals GALAXY drifts a seamless tile over the row's base colour; MenuKit.BucketGalaxy is the shop
bucket's paint layer with that tile baked in, build/tools/galaxy_bucket.py's own bake):
  Admin Blue, three admin-themed options (a staggered pattern of glowing emblems over the old tile's blue curtains, a little dimmer):
    assets/paint/galaxy_adminshield_tile.png   shield badges with a lightning bolt
    assets/paint/galaxy_admincrown_tile.png    admin crowns with jewels
    assets/paint/galaxy_adminmix_tile.png      shields and crowns, row by row
  Career Gold:
    assets/paint/galaxy_careergold_tile.png    gold glitter: fine flakes, a soft metallic sheen and star glints, over the row's gold
                                               (the shop bucket's source; the car wore it 11-06 .. 11-07, NC_TRL_Galaxy_CareerGold)
    assets/paint/galaxy_careergoldflakes_tile.png   the same without the star glints (2026-11-07, user: "make the stars like a vfx on top
                                               not in the decal itself"): the car's tile since, NC_TRL_Galaxy_CareerGold_B; the stars are
                                               Shared/PaintStars on the body. --only careergoldflakes makes just this one.
  and each one's bucket layer: assets/icons/paintbucket/bucket_galaxy_<key>.png (Career Gold's keeps its stars)
Every tile is 1024 px and seamless (everything near an edge is drawn again one tile over). Shapes only, no lettering: Visuals projects the tile
onto every face of the body panels, where words could read mirrored.
"""
import argparse
import importlib.util
import math
import os

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.normpath(os.path.join(HERE, "..", "..", ".."))  # Roadster Escape
PAINT = os.path.join(ROOT, "assets", "paint")
N = 1024
SS = 2  # drawn at twice the size, then scaled down: smooth edges
BLUE_BASE = (8, 24, 78)  # the Admin Blue row's base under the tile (blue_paint.py's BASE)
GOLD_BASE = (232, 174, 36)  # Career Gold's row colour (was Career Yellow's 255, 200, 20)


def load(name: str, path: str):
    spec = importlib.util.spec_from_file_location(name, path)
    mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)
    return mod


def wrap_positions(x: float, y: float, reach: float, size: float):
    """(x, y) and its copies one tile over wherever the shape (reach px from its centre) crosses an edge."""
    for dx in (-size, 0, size):
        for dy in (-size, 0, size):
            px, py = x + dx, y + dy
            if -reach <= px <= size + reach and -reach <= py <= size + reach:
                yield px, py


def shield_shape(cx: float, cy: float, s: float):
    """A badge shield, s = half its height: a gently domed top, straight sides, a curve down to the point."""
    pts = []
    for i in range(0, 21):  # the top: a shallow arch
        t = i / 20
        x = -0.78 + 1.56 * t
        y = -0.80 - 0.10 * math.sin(math.pi * t)
        pts.append((x, y))
    pts.append((0.80, -0.62))
    for i in range(0, 25):  # the right side down to the point
        t = i / 24
        x = 0.80 * (1 - t) ** 1.25
        y = -0.15 + 1.12 * (t ** 0.85)
        pts.append((x, y))
    for i in range(24, -1, -1):  # and back up the left
        t = i / 24
        x = -0.80 * (1 - t) ** 1.25
        y = -0.15 + 1.12 * (t ** 0.85)
        pts.append((x, y))
    pts.append((-0.80, -0.62))
    return [(cx + x * s, cy + y * s) for x, y in pts]


def bolt_shape(cx: float, cy: float, s: float):
    pts = [(0.14, -0.62), (-0.30, 0.07), (-0.04, 0.07), (-0.15, 0.64), (0.31, -0.09), (0.05, -0.09)]
    return [(cx + x * s, cy + y * s) for x, y in pts]


def crown_shape(cx: float, cy: float, s: float):
    pts = [(-0.80, 0.42), (-0.90, -0.42), (-0.42, -0.02), (0.0, -0.70), (0.42, -0.02), (0.90, -0.42), (0.80, 0.42)]
    return [(cx + x * s, cy + y * s) for x, y in pts]


def crown_band(cx: float, cy: float, s: float):
    return [(cx - 0.82 * s, cy + 0.40 * s), (cx + 0.82 * s, cy + 0.40 * s), (cx + 0.78 * s, cy + 0.66 * s), (cx - 0.78 * s, cy + 0.66 * s)]


def draw_emblem(kind: str, layers: dict, cx: float, cy: float, s: float, size: float):
    """kind 'shield' | 'crown' on the four layers: fill (soft), line (the outline), core (the bright bolt / jewels), glow source."""
    fill, line, core = layers["fill"], layers["line"], layers["core"]
    w = max(2, int(s * 0.085))
    for px, py in wrap_positions(cx, cy, s * 1.3, size):
        if kind == "shield":
            sh = shield_shape(px, py, s)
            fill.polygon(sh, fill=(40, 120, 255, 150))
            line.line(sh + [sh[0]], fill=(110, 228, 255, 255), width=w, joint="curve")
            inner = shield_shape(px, py, s * 0.80)
            line.line(inner + [inner[0]], fill=(70, 170, 255, 170), width=max(1, w // 3), joint="curve")
            core.polygon(bolt_shape(px, py, s), fill=(232, 250, 255, 255))
        else:
            cr = crown_shape(px, py, s)
            band = crown_band(px, py, s)
            fill.polygon(cr, fill=(40, 120, 255, 150))
            fill.polygon(band, fill=(30, 95, 235, 170))
            line.line(cr + [cr[0]], fill=(110, 228, 255, 255), width=w, joint="curve")
            line.line(band + [band[0]], fill=(110, 228, 255, 255), width=w, joint="curve")
            r = s * 0.11
            for jx, jy in ((-0.90, -0.42), (0.0, -0.70), (0.90, -0.42)):
                core.ellipse([px + jx * s - r, py + jy * s - r, px + jx * s + r, py + jy * s + r], fill=(232, 250, 255, 255))
            g = s * 0.13
            core.polygon([(px, py + 0.53 * s - g), (px + g, py + 0.53 * s), (px, py + 0.53 * s + g), (px - g, py + 0.53 * s)], fill=(232, 250, 255, 255))


def emblem_tile(pattern: str, backdrop: Image.Image) -> Image.Image:
    size = N * SS
    layers_img = {k: Image.new("RGBA", (size, size), (0, 0, 0, 0)) for k in ("fill", "line", "core")}
    layers = {k: ImageDraw.Draw(v) for k, v in layers_img.items()}
    cols, rows = 4, 4
    cw, rh = size / cols, size / rows
    s = rh * 0.30
    for j in range(rows):
        for i in range(cols):
            cx = (i + 0.5 + 0.5 * (j % 2)) * cw
            cy = (j + 0.5) * rh
            if pattern == "shield":
                kind = "shield"
            elif pattern == "crown":
                kind = "crown"
            else:
                kind = "shield" if j % 2 == 0 else "crown"
            draw_emblem(kind, layers, cx % size, cy, s * (1.0 if kind == "shield" else 1.02), size)
    def glow(img, radius):
        # a wrapped blur: the tile is padded with itself so the glow crosses the edges seamlessly
        a = np.asarray(img, dtype=np.float32)
        big = np.tile(a, (3, 3, 1))
        b = Image.fromarray(np.clip(big, 0, 255).astype(np.uint8), "RGBA").filter(ImageFilter.GaussianBlur(radius))
        return np.asarray(b, dtype=np.float32)[size:2 * size, size:2 * size]
    line_a = np.asarray(layers_img["line"], dtype=np.float32)
    core_a = np.asarray(layers_img["core"], dtype=np.float32)
    fill_a = np.asarray(layers_img["fill"], dtype=np.float32)
    halo = glow(layers_img["line"], 22 * SS) * 0.9 + glow(layers_img["core"], 14 * SS) * 0.8
    # the backdrop: the current Admin Blue tile (its blue curtains), dimmer, under the emblems
    bd = np.asarray(backdrop.resize((size, size), Image.LANCZOS), dtype=np.float32)
    rgb = bd[..., :3] * 0.62
    alpha = bd[..., 3:4] / 255 * 0.85
    def over(rgb, alpha, layer, strength=1.0):
        la = layer[..., 3:4] / 255 * strength
        rgb = rgb * (1 - la) + layer[..., :3] * la
        alpha = alpha + (1 - alpha) * la
        return rgb, alpha
    # glow: added light
    ha = np.clip(halo[..., 3:4] / 255, 0, 1)
    rgb = rgb + halo[..., :3] * ha * 0.55
    alpha = np.clip(alpha + ha * 0.4, 0, 1)
    rgb, alpha = over(rgb, alpha, fill_a, 0.9)
    rgb, alpha = over(rgb, alpha, line_a)
    rgb, alpha = over(rgb, alpha, core_a)
    out = np.dstack([np.clip(rgb, 0, 255), np.clip(alpha * 255, 0, 255)]).astype(np.uint8)
    return Image.fromarray(out, "RGBA").resize((N, N), Image.LANCZOS)


def gold_tile(seed: int = 7, stars: bool = True) -> Image.Image:
    """Gold glitter: fine flakes catching the light, a slow metallic sheen, a few four-point star glints.
    stars=False (2026-11-07, user: "make the stars like a vfx on top not in the decal itself"): flakes and sheen only, every pixel the
    stars and their halo didn't touch exactly as with them (the flakes take their random numbers first); the stars are drawn on the car
    as an effect since (Shared/PaintStars)."""
    rng = np.random.default_rng(seed)
    size = N * SS
    xs = (np.arange(size) + 0.5) / size
    X, Y = np.meshgrid(xs, xs)
    # the sheen: broad diagonal bands of lighter and deeper gold (periodic, so seamless)
    sheen = (0.5 + 0.5 * np.sin(2 * math.pi * (X + Y) + 0.7)) * 0.6 + (0.5 + 0.5 * np.sin(2 * math.pi * (2 * X - Y) + 2.1)) * 0.4
    light_gold = np.array([255, 226, 120], dtype=np.float32)
    deep_gold = np.array([176, 118, 18], dtype=np.float32)
    rgb = deep_gold[None, None, :] * (1 - sheen[..., None]) + light_gold[None, None, :] * sheen[..., None]
    alpha = 0.18 + 0.22 * sheen
    rgb = rgb[..., :]
    alpha = alpha[..., None]
    # fine flakes: thousands of tiny bright specks, some white-hot
    flakes = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    fd = ImageDraw.Draw(flakes)
    for _ in range(9000):
        x, y = rng.uniform(0, size), rng.uniform(0, size)
        r = rng.uniform(0.8, 2.2) * SS
        hot = rng.uniform(0, 1)
        col = (255, int(215 + 40 * hot), int(120 + 135 * hot ** 2), int(120 + 135 * rng.uniform(0.3, 1)))
        for px, py in wrap_positions(x, y, r, size):
            fd.ellipse([px - r, py - r, px + r, py + r], fill=col)
    # star glints: a cross of tapered rays and a hot centre, some with a smaller diagonal cross
    stars_img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    sd = ImageDraw.Draw(stars_img)
    for _ in range(46 if stars else 0):
        x, y = rng.uniform(0, size), rng.uniform(0, size)
        L = rng.uniform(14, 44) * SS
        wdt = L * 0.13
        for px, py in wrap_positions(x, y, L, size):
            for ang in (0, math.pi / 2):
                dx, dy = math.cos(ang), math.sin(ang)
                nx, ny = -dy, dx
                sd.polygon([(px - dx * L, py - dy * L), (px + nx * wdt, py + ny * wdt), (px + dx * L, py + dy * L), (px - nx * wdt, py - ny * wdt)],
                           fill=(255, 250, 225, 255))
            if rng.uniform(0, 1) < 0.5:
                l2 = L * 0.45
                for ang in (math.pi / 4, 3 * math.pi / 4):
                    dx, dy = math.cos(ang), math.sin(ang)
                    nx, ny = -dy, dx
                    w2 = l2 * 0.12
                    sd.polygon([(px - dx * l2, py - dy * l2), (px + nx * w2, py + ny * w2), (px + dx * l2, py + dy * l2), (px - nx * w2, py - ny * w2)],
                               fill=(255, 244, 200, 230))
            c = wdt * 1.3
            sd.ellipse([px - c, py - c, px + c, py + c], fill=(255, 255, 245, 255))
    def wrapped_blur(img, radius):
        a = np.asarray(img, dtype=np.float32)
        big = np.tile(a, (3, 3, 1))
        b = Image.fromarray(np.clip(big, 0, 255).astype(np.uint8), "RGBA").filter(ImageFilter.GaussianBlur(radius))
        return np.asarray(b, dtype=np.float32)[size:2 * size, size:2 * size]
    fl = np.asarray(flakes, dtype=np.float32)
    fha = wrapped_blur(flakes, 2 * SS)
    layers = [(fha, 0.5), (fl, 1.0)]
    if stars:
        layers += [(wrapped_blur(stars_img, 10 * SS), 0.7), (np.asarray(stars_img, dtype=np.float32), 1.0)]
    for layer, k in layers:
        la = np.clip(layer[..., 3:4] / 255 * k, 0, 1)
        rgb = rgb * (1 - la) + layer[..., :3] * la
        alpha = alpha + (1 - alpha) * la
    out = np.dstack([np.clip(rgb, 0, 255), np.clip(alpha * 255, 0, 255)]).astype(np.uint8)
    return Image.fromarray(out, "RGBA").resize((N, N), Image.LANCZOS)


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--preview-dir", default=None)
    # --only careergoldflakes: just Career Gold's car tile without the star glints (no bucket; nothing else rewritten)
    ap.add_argument("--only", default=None)
    a = ap.parse_args()
    if a.only == "careergoldflakes":
        g = gold_tile(stars=False)
        p = os.path.join(PAINT, "galaxy_careergoldflakes_tile.png")
        g.save(p)
        al = np.asarray(g)[..., 3] / 255
        print("careergoldflakes", p, "tile alpha min/mean", round(float(al.min()), 3), round(float(al.mean()), 3))
        return
    backdrop = Image.open(os.path.join(PAINT, "galaxy_adminblue_tile.png")).convert("RGBA")
    made = {}
    for key, pattern in (("adminshield", "shield"), ("admincrown", "crown"), ("adminmix", "mix")):
        img = emblem_tile(pattern, backdrop)
        img.save(os.path.join(PAINT, f"galaxy_{key}_tile.png"))
        made[key] = (img, BLUE_BASE)
    # Career Gold: the tile WITH its star glints stays the source of the shop bucket (bucket_galaxy_careergold.png, the stars read there);
    # the car wears the flakes-only tile since 2026-11-07 (galaxy_careergoldflakes_tile.png), its stars an effect on the body
    g = gold_tile()
    g.save(os.path.join(PAINT, "galaxy_careergold_tile.png"))
    made["careergold"] = (g, GOLD_BASE)
    gold_tile(stars=False).save(os.path.join(PAINT, "galaxy_careergoldflakes_tile.png"))
    gb = load("galaxy_bucket", os.path.join(ROOT, "build", "tools", "galaxy_bucket.py"))
    paint = np.asarray(Image.open(os.path.join(gb.PB, "bucket_paint.png")).convert("RGBA"), dtype=np.float32)
    body = Image.open(os.path.join(gb.PB, "bucket_body.png")).convert("RGBA")
    buckets = {}
    for key, (img, base) in made.items():
        gb.BASES[key] = base
        bk = gb.bake(key, paint)
        bk.save(os.path.join(gb.PB, f"bucket_galaxy_{key}.png"))
        can = body.copy()
        can.alpha_composite(bk)
        buckets[key] = can
        al = np.asarray(img)[..., 3] / 255
        print(key, "tile alpha min/mean", round(float(al.min()), 3), round(float(al.mean()), 3))
    if a.preview_dir:
        os.makedirs(a.preview_dir, exist_ok=True)
        # one sheet: each tile 2 x 2 over its base colour (how it repeats on the car), its bucket beside it
        cell = 512
        keys = ["adminshield", "admincrown", "adminmix", "careergold"]
        sheet = Image.new("RGB", (len(keys) * (cell + 24) + 24, cell + 300), (22, 26, 33))
        for k, key in enumerate(keys):
            img, base = made[key]
            big = Image.new("RGBA", (N * 2, N * 2), base + (255,))
            for ox in (0, N):
                for oy in (0, N):
                    big.alpha_composite(img, (ox, oy))
            x0 = 24 + k * (cell + 24)
            sheet.paste(big.convert("RGB").resize((cell, cell), Image.LANCZOS), (x0, 24))
            bucket = buckets[key].resize((240, 240), Image.LANCZOS)
            sheet.paste(Image.new("RGB", (240, 240), (22, 26, 33)), (x0 + (cell - 240) // 2, cell + 40))
            sheet.paste(bucket.convert("RGB"), (x0 + (cell - 240) // 2, cell + 40), bucket)
        p = os.path.join(a.preview_dir, "new_paints_options.png")
        sheet.save(p)
        print("preview", p)


if __name__ == "__main__":
    main()
