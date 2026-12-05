"""CABIN card art: our sport seat, procedural, in three layers (ART agent, 2026-10-21).

    python -I build/tools/cabin_seat.py [--out assets/icons/cardart] [--size 512]

The game's Interior item colours the seat leather (Visuals st.interior: SeatBack / SeatHeadrest /
SeatBolster / SeatCushion); the inserts stay dark alcantara. So the card shows a front-on sport seat:
  cabin_base.png  dark graphite shell, charcoal alcantara inserts, harness slots, a thin brushed-silver
                  piping round the leather (keeps the seat readable when the leather is Carbon Black)
  cabin_fx.png    the leather, greyscale with bevel shading (white = the item colour; tinted per item)
  cabin_top.png   the leather's soft specular sheen, untinted white (shows on black leather too)
Same canvas, square; shading from chrome_icons.py (4x, normals from blurred height fields, light from
the upper left) and the icon set's #101318 outline (0.035) round the whole seat.
"""
import argparse
import os
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import chrome_icons as ci  # noqa: E402  (gblur, normals, chrome, matte, L, over)

ROOT = os.path.dirname(os.path.dirname(HERE))
N = ci.N


def mask(fn):
    m = Image.new("L", (N, N), 0)
    fn(ImageDraw.Draw(m))
    return np.asarray(m, dtype=np.float32) / 255


def rounded(poly, r):
    """A polygon with rounded corners: blur the hard mask and threshold at 0.5 (keeps the size)."""
    m = mask(lambda d: d.polygon(poly, fill=255))
    return np.clip((ci.gblur(m, r) - 0.5) * 6 + 0.5, 0, 1)


def mirror(pts):
    return [(N - x, y) for x, y in pts]


def build(size: int, out_dir: str):
    cx = N / 2
    # leather pieces (front view), all rounded
    head = rounded([(cx - 230, 250), (cx + 230, 250), (cx + 250, 560), (cx - 250, 560)], 70)
    wing_l = [(cx - 520, 640), (cx - 330, 560), (cx - 300, 1330), (cx - 470, 1340)]
    back_l = rounded(wing_l, 60)
    back_r = rounded(mirror(wing_l), 60)
    centre = rounded([(cx - 310, 560), (cx + 310, 560), (cx + 290, 1320), (cx - 290, 1320)], 50)
    thigh_l = [(cx - 560, 1360), (cx - 330, 1330), (cx - 300, 1760), (cx - 560, 1800)]
    cush_l = rounded(thigh_l, 60)
    cush_r = rounded(mirror(thigh_l), 60)
    cush_c = rounded([(cx - 320, 1340), (cx + 320, 1340), (cx + 300, 1740), (cx - 300, 1740)], 50)
    front_roll = rounded([(cx - 560, 1740), (cx + 560, 1740), (cx + 520, 1860), (cx - 520, 1860)], 60)
    # the leather (tinted): headrest, back wings, the back's centre surround, thigh bolsters, front roll
    leather = np.clip(head + back_l + back_r + centre + cush_l + cush_r + cush_c + front_roll, 0, 1)
    # alcantara inserts (base, dark): inset panels in the centre of the back and the cushion
    ins_back = rounded([(cx - 200, 640), (cx + 200, 640), (cx + 185, 1260), (cx - 185, 1260)], 50)
    ins_cush = rounded([(cx - 215, 1400), (cx + 215, 1400), (cx + 200, 1700), (cx - 200, 1700)], 45)
    ins_head = rounded([(cx - 130, 330), (cx + 130, 330), (cx + 140, 470), (cx - 140, 470)], 40)
    inserts = np.clip(ins_back + ins_cush + ins_head, 0, 1)
    # harness slots: two dark rounded holes just under the headrest
    slots = np.clip(rounded([(cx - 250, 600), (cx - 150, 600), (cx - 150, 660), (cx - 250, 660)], 28)
                    + rounded([(cx + 150, 600), (cx + 250, 600), (cx + 250, 660), (cx + 150, 660)], 28), 0, 1)
    leather_only = np.clip(leather - inserts - slots, 0, 1)
    # the shell: the whole seat grown a little, dark graphite
    whole = np.clip(leather + inserts, 0, 1)
    shell = np.clip((ci.gblur(whole, 26) - 0.12) * 8, 0, 1)

    yy, xx = np.mgrid[0:N, 0:N].astype(np.float32)
    rgb = np.zeros((N, N, 3), dtype=np.float32)
    a = np.zeros((N, N), dtype=np.float32)
    # base: shell (graphite), inserts (alcantara with a fine perforation), slots (near black)
    rgb, a = ci.over(rgb, a, ci.matte(shell, 30, (44, 47, 54), shine=0.5, strength=1.1), shell)
    perf = ((np.sin(xx * 0.22) * np.sin(yy * 0.22)) > 0.92).astype(np.float32) * 0.25
    ins_rgb = ci.matte(inserts, 18, (58, 61, 68), shine=0.2) * (1 - perf[..., None])
    rgb, a = ci.over(rgb, a, ins_rgb, inserts)
    rgb, a = ci.over(rgb, a, np.full((N, N, 3), 12, dtype=np.float32), slots)
    # brushed-silver piping round each leather piece (base, under the leather)
    pip = np.clip((ci.gblur(leather_only, 10) - 0.02) * 20, 0, 1) * (1 - leather_only) * (1 - slots)
    pip_rgb = ci.chrome(np.clip(pip * 1.0, 0, 1), 6, yy, 200, 1900, dark=0.95)
    rgb, a = ci.over(rgb, a, pip_rgb, pip * 0.95)

    # fx: the leather shading (greyscale), white main tone ~0.92
    nx, ny, nz = ci.normals(leather_only, 32, 1.1)
    lit = np.clip(nx * ci.L[0] + ny * ci.L[1] + nz * ci.L[2], 0, 1)
    v = np.clip(0.58 + 0.44 * lit, 0, 1)
    # soft creases where the pieces meet (darker)
    seam = np.clip(ci.gblur(leather_only, 6) * leather_only, 0, 1)
    v = v * (0.75 + 0.25 * np.clip((seam - 0.5) * 3, 0, 1))
    fx_rgb = np.repeat((v * 255)[..., None], 3, axis=2)
    fx_a = leather_only
    # top: specular sheen on the leather (white)
    rx, ry, rz = 2 * nz * nx, 2 * nz * ny, 2 * nz * nz - 1
    spec = np.clip(rx * ci.L[0] + ry * ci.L[1] + rz * ci.L[2], 0, 1) ** 16
    top_a = np.clip(spec * 0.75, 0, 1) * leather_only

    # outline round the whole seat (shell + leather)
    solid = np.clip(shell + leather, 0, 1)
    sm = (solid > 0.5).astype(np.float32)
    ys, xs = np.nonzero(sm)
    l, r, t, b = xs.min(), xs.max(), ys.min(), ys.max()
    side = max(r - l, b - t)
    canvas = side / 0.9
    stroke = 0.035 * canvas
    ring = np.clip((ci.gblur(sm, stroke * 0.5) - 0.02) / 0.06, 0, 1)
    out_rgb = np.zeros_like(rgb)
    out_rgb[...] = np.array(ci.OUTLINE, dtype=np.float32)
    base_rgb, base_a = ci.over(out_rgb, ring, rgb, a)

    cxp, cyp = (l + r) / 2, (t + b) / 2
    x0, y0 = int(round(cxp - canvas / 2)), int(round(cyp - canvas / 2))
    C = int(round(canvas))

    def crop(rgbx, ax):
        img = np.zeros((C, C, 4), dtype=np.float32)
        sx0, sy0 = max(0, x0), max(0, y0)
        sx1, sy1 = min(N, x0 + C), min(N, y0 + C)
        img[sy0 - y0 : sy1 - y0, sx0 - x0 : sx1 - x0, :3] = rgbx[sy0:sy1, sx0:sx1]
        img[sy0 - y0 : sy1 - y0, sx0 - x0 : sx1 - x0, 3] = ax[sy0:sy1, sx0:sx1] * 255
        pil = Image.fromarray(np.clip(img, 0, 255).astype(np.uint8), "RGBA")
        return pil.convert("RGBa").resize((size, size), Image.LANCZOS).convert("RGBA")

    os.makedirs(out_dir, exist_ok=True)
    white = np.full((N, N, 3), 255, dtype=np.float32)
    for img, name in ((crop(base_rgb, base_a), "cabin_base"), (crop(fx_rgb, fx_a), "cabin_fx"), (crop(white, top_a), "cabin_top")):
        p = os.path.join(out_dir, name + ".png")
        img.save(p)
        print("saved", p)


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--out", default=os.path.join(ROOT, "assets", "icons", "cardart"))
    ap.add_argument("--size", type=int, default=512)
    a = ap.parse_args()
    build(a.size, a.out)


if __name__ == "__main__":
    main()
