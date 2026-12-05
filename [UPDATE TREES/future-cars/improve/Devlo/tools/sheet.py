"""Compose the before / after sheets (plain Python + PIL).

python tools/sheet.py --dir RENDERS --car Solo
  outside_before_after.png: the four outside cameras in a row, today's car above, the proposal below, labelled
  seats_before_after.png:   the seated dummies, today's car on the left, the proposal on the right
"""
import os, sys
from PIL import Image, ImageDraw, ImageFont

A = sys.argv[1:]


def opt(n, d=None):
    return A[A.index(n) + 1] if n in A else d


def font(size):
    try:
        return ImageFont.truetype("arialbd.ttf", size)
    except OSError:
        return ImageFont.load_default()


def label(im, text, size=22):
    d = ImageDraw.Draw(im)
    f = font(size)
    d.rectangle([0, 0, im.width, size + 12], fill=(20, 20, 24))
    d.text((10, 5), text, fill=(240, 240, 240), font=f)
    return im


def main():
    d, car = opt("--dir"), opt("--car")
    cams = ["front3q", "rear3q", "side", "front"]
    tiles = {}
    for c in cams:
        for t in ("old", "new"):
            p = os.path.join(d, "outside_%s_%s.png" % (c, t))
            if os.path.exists(p):
                tiles[(c, t)] = Image.open(p).convert("RGB")
    if tiles:
        w, h = next(iter(tiles.values())).size
        sc = 0.5
        tw, th = int(w * sc), int(h * sc)
        sheet = Image.new("RGB", (tw * len(cams), th * 2 + 40), (255, 255, 255))
        for i, c in enumerate(cams):
            for j, t in enumerate(("old", "new")):
                if (c, t) in tiles:
                    im = tiles[(c, t)].resize((tw, th), Image.LANCZOS)
                    label(im, "%s  %s" % ("TODAY" if t == "old" else "PROPOSAL", c), 16)
                    sheet.paste(im, (i * tw, 40 + j * th))
        dr = ImageDraw.Draw(sheet)
        dr.text((10, 8), "%s from outside: today (top row) against the proposal (bottom row), the same four cameras" % car, fill=(0, 0, 0), font=font(20))
        sheet.save(os.path.join(d, "outside_before_after.png"))
        print("wrote outside_before_after.png", sheet.size)
    pairs = [("seats_rear_old.png", "seats_rear_new.png"), ("seats_front_old.png", "seats_front_new.png")]
    ims = [(Image.open(os.path.join(d, a)).convert("RGB"), Image.open(os.path.join(d, b)).convert("RGB")) for a, b in pairs
           if os.path.exists(os.path.join(d, a)) and os.path.exists(os.path.join(d, b))]
    if ims:
        w, h = ims[0][0].size
        sc = 0.6
        tw, th = int(w * sc), int(h * sc)
        sheet = Image.new("RGB", (tw * 2, th * len(ims) + 40), (255, 255, 255))
        for j, (a, b) in enumerate(ims):
            for i, (im, t) in enumerate(((a, "TODAY"), (b, "PROPOSAL"))):
                im = im.resize((tw, th), Image.LANCZOS)
                label(im, "%s: the seated dummy (orange) at the game's seats" % t, 15)
                sheet.paste(im, (i * tw, 40 + j * th))
        dr = ImageDraw.Draw(sheet)
        dr.text((10, 8), "%s: the game's seats (hips x -+1.30, z 0.60, head top 3.83)" % car, fill=(0, 0, 0), font=font(20))
        sheet.save(os.path.join(d, "seats_before_after.png"))
        print("wrote seats_before_after.png", sheet.size)


main()
