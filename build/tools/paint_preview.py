"""Paint previews before an upload: the Roadster wearing a moving paint's tile, rendered in Blender (2026-11-07, the paint agent, for the
Admin Blue candidates; any galaxy tile works).

    python -I build/tools/paint_preview.py --export build/uploads/roadster_export.json --base 8,24,78 \
        --tile assets/paint/galaxy_adminstorm_tile.png [--tile ...] [--out-dir assets/paint] [--sheet <png>]

1. The car's shape comes from Studio, read-only: build/tools/car_shape_export.lua (the real modules from src on stand-ins, a car built under
   ServerStorage and destroyed) POSTs it to build/relay.py (port 8794) as build/uploads/roadster_export.json.
2. For each tile: build/tools/paint_preview_blender.py renders <tile name>_car_front.png and _car_rear.png next to the tile (or in
   --out-dir): the body's galaxy panels in the base colour with the tile over it, 9 studs a tile, projected from the six sides.
3. --sheet: every tile (2 x 2 over the base colour) beside its two stills, one row each.
"""
import argparse
import os
import subprocess

from PIL import Image, ImageDraw, ImageFont

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
BLENDER = r"D:\Program Files\Steam\steamapps\common\Blender\blender.exe"
SCRIPT = os.path.join(ROOT, "build", "tools", "paint_preview_blender.py")


def render(export, tile, out, view, base):
    cmd = [BLENDER, "--background", "--factory-startup", "--python", SCRIPT, "--", export, tile, out, view, base]
    res = subprocess.run(cmd, capture_output=True, text=True, timeout=600)
    line = [ln for ln in res.stdout.splitlines() if ln.startswith("RESULT")]
    if res.returncode != 0 or not line or not os.path.exists(out):
        raise SystemExit("blender failed for %s %s:\n%s\n%s" % (tile, view, res.stdout[-3000:], res.stderr[-3000:]))
    # the sky is transparent in the render: a dark backdrop behind the car (a soft vertical gradient)
    im = Image.open(out).convert("RGBA")
    bg = Image.new("RGBA", im.size)
    px = bg.load()
    for y in range(im.height):
        t = y / max(1, im.height - 1)
        c = tuple(int(a + (b - a) * t) for a, b in zip((34, 39, 50), (14, 16, 21)))
        for x in range(im.width):
            px[x, y] = c + (255,)
    bg.alpha_composite(im)
    bg.convert("RGB").save(out)
    return line[0]


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--export", default=os.path.join(ROOT, "build", "uploads", "roadster_export.json"))
    ap.add_argument("--tile", action="append", required=True)
    ap.add_argument("--base", default="8,24,78")
    ap.add_argument("--out-dir", default=None)
    ap.add_argument("--sheet", default=None)
    ap.add_argument("--label", action="append", default=[])
    a = ap.parse_args()
    base = tuple(int(c) for c in a.base.split(","))
    rows = []
    for k, tile in enumerate(a.tile):
        tile = os.path.abspath(tile)
        stem = os.path.splitext(os.path.basename(tile))[0].replace("_tile", "")
        out_dir = os.path.abspath(a.out_dir) if a.out_dir else os.path.dirname(tile)  # (absolute: Blender runs from another folder)
        outs = []
        for view in ("front", "rear"):
            out = os.path.join(out_dir, f"{stem}_car_{view}.png")
            print(render(os.path.abspath(a.export), tile, out, view, a.base))
            outs.append(out)
        rows.append((tile, outs, a.label[k] if k < len(a.label) else stem))
    if a.sheet:
        th, rw, rh, pad = 400, 711, 400, 16
        sheet = Image.new("RGB", (pad + th + pad + 2 * (rw + pad), pad + len(rows) * (rh + 40 + pad)), (22, 26, 33))
        d = ImageDraw.Draw(sheet)
        try:
            font = ImageFont.truetype("arialbd.ttf", 26)
        except OSError:
            font = ImageFont.load_default()
        for r, (tile, outs, label) in enumerate(rows):
            y = pad + r * (rh + 40 + pad)
            d.text((pad, y), label, fill=(225, 235, 245), font=font)
            y += 36
            t = Image.open(tile).convert("RGBA")
            big = Image.new("RGBA", (t.width * 2, t.height * 2), base + (255,))
            for ox in (0, t.width):
                for oy in (0, t.height):
                    big.alpha_composite(t, (ox, oy))
            sheet.paste(big.convert("RGB").resize((th, th), Image.LANCZOS), (pad, y))
            for i, o in enumerate(outs):
                im = Image.open(o).convert("RGB").resize((rw, rh), Image.LANCZOS)
                sheet.paste(im, (pad + th + pad + i * (rw + pad), y))
        sheet.save(a.sheet)
        print("sheet", a.sheet)


if __name__ == "__main__":
    main()
