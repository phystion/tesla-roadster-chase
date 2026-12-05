"""One summary sheet per car (plain Python + PIL): first person today | proposed, then outside today | proposed (rear three
quarter, where a body change would show), labelled.

python tools/summary.py --dir RENDERS --car "Lambro Solo" --note "..."
"""
import os, sys
from PIL import Image, ImageDraw, ImageFont

A = sys.argv[1:]


def opt(n, d=None):
    return A[A.index(n) + 1] if n in A else d


def font(size, bold=True):
    try:
        return ImageFont.truetype("arialbd.ttf" if bold else "arial.ttf", size)
    except OSError:
        return ImageFont.load_default()


def tile(path, w, h, text):
    im = Image.open(path).convert("RGB").resize((w, h), Image.LANCZOS)
    d = ImageDraw.Draw(im)
    d.rectangle([0, 0, w, 30], fill=(20, 20, 24))
    d.text((10, 5), text, fill=(240, 240, 240), font=font(18))
    return im


def main():
    d = opt("--dir")
    W, H = 960, 540
    rows = [
        [("fp_before.png", "TODAY: first person from the row's eye"), ("fp_after.png", "PROPOSAL: first person (yoke + screen as the game draws them)")],
        [("outside_rear3q_old.png", "TODAY: outside"), ("outside_rear3q_new.png", "PROPOSAL: outside")],
    ]
    top = 50
    sheet = Image.new("RGB", (2 * W, top + 2 * H + 40), (255, 255, 255))
    for j, row in enumerate(rows):
        for i, (f, t) in enumerate(row):
            p = os.path.join(d, f)
            if os.path.exists(p):
                sheet.paste(tile(p, W, H, t), (i * W, top + j * H))
    dr = ImageDraw.Draw(sheet)
    dr.text((12, 12), "%s: first-person cabin proposal (phase 1, files only)" % opt("--car"), fill=(0, 0, 0), font=font(24))
    dr.text((12, top + 2 * H + 10), opt("--note", ""), fill=(0, 0, 0), font=font(17, False))
    out = os.path.join(d, "summary.png")
    sheet.save(out)
    print("wrote", out, sheet.size)


main()
