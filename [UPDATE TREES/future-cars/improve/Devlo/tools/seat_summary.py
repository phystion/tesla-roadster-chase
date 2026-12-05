"""The per-car-seat summary sheet (PIL): first person today | on its own seat; the cabin from above with the seated bodies
(cut away over 3.0, glass hidden) | the bodies through the glass from the side; outside, today's car over the new set (three
cameras). Also measures how much of each outside picture changed (pixels differing by more than 8 levels).

python tools/seat_summary.py --dir RENDERS_SEAT --out PNG --car "Devlo X" --note "..." [--note2 "..."] [--diff JSON]
"""
import json, os, sys
import numpy as np
from PIL import Image, ImageDraw, ImageFont

A = sys.argv[1:]


def opt(n, d=None):
    return A[A.index(n) + 1] if n in A else d


def font(size, bold=True):
    try:
        return ImageFont.truetype("arialbd.ttf" if bold else "arial.ttf", size)
    except OSError:
        return ImageFont.load_default()


def tile(path, w, h, text, size=17):
    im = Image.open(path).convert("RGB")
    sc = min(w / im.width, h / im.height)
    im = im.resize((int(im.width * sc), int(im.height * sc)), Image.LANCZOS)
    out = Image.new("RGB", (w, h), (255, 255, 255))
    out.paste(im, ((w - im.width) // 2, (h - im.height) // 2))
    d = ImageDraw.Draw(out)
    d.rectangle([0, 0, w, size + 10], fill=(20, 20, 24))
    d.text((8, 4), text, fill=(240, 240, 240), font=font(size))
    return out


def main():
    d = opt("--dir")
    W = 960
    H = 540
    cams = [c for c in ("front3q", "side", "rear3q", "top") if os.path.exists(os.path.join(d, "outside_%s_old.png" % c))][:3]
    oW = (2 * W) // len(cams)
    oH = int(oW * 640 / 960)
    top = 56
    rows_h = [H, int(W * 800 / 1280), oH, oH]
    sheet = Image.new("RGB", (2 * W, top + sum(rows_h) + 120), (255, 255, 255))
    y = top
    sheet.paste(tile(os.path.join(d, "fp_before.png"), W, H, "TODAY: first person from today's row eye"), (0, y))
    sheet.paste(tile(os.path.join(d, "fp_after.png"), W, H, "OWN SEAT: first person from the new row eye (yoke + screen as the game draws them)"), (W, y))
    y += H
    h2 = rows_h[1]
    sheet.paste(tile(os.path.join(d, "cabin_dummies_top.png"), W, h2, opt("--top-label", "the seated default R15, x0.745 (cut away over 3.0, glass hidden)")), (0, y))
    side = "side_dummies.png" if os.path.exists(os.path.join(d, "side_dummies.png")) else "cabin_dummies.png"
    sheet.paste(tile(os.path.join(d, side), W, h2, "the seated bodies from outside (glass drawn at 0.35)"), (W, y))
    y += h2
    diffs = {}
    for t, label in (("old", "TODAY"), ("new", "OWN SEAT")):
        for i, c in enumerate(cams):
            p = os.path.join(d, "outside_%s_%s.png" % (c, t))
            sheet.paste(tile(p, oW, oH, "%s outside: %s" % (label, c), 15), (i * oW, y))
        y += oH
    for c in cams:
        a = np.asarray(Image.open(os.path.join(d, "outside_%s_old.png" % c)).convert("RGB")).astype(int)
        b = np.asarray(Image.open(os.path.join(d, "outside_%s_new.png" % c)).convert("RGB")).astype(int)
        m = (np.abs(a - b).max(2) > 8)
        diffs[c] = {"pixels_changed": int(m.sum()), "of": int(m.size), "share": round(float(m.mean()), 5)}
    f = font(18, False)
    lines = []
    for text in (opt("--note", ""), opt("--note2", ""), "Outside, pixels changed by more than 8 levels: " + ", ".join(
            "%s %d (%.2f %%)" % (c, v["pixels_changed"], v["share"] * 100) for c, v in diffs.items())):
        cur = ""
        for w in text.split(" "):
            t = (cur + " " + w).strip()
            if f.getlength(t) > 2 * W - 30 and cur:
                lines.append(cur)
                cur = w
            else:
                cur = t
        if cur:
            lines.append(cur)
    big = Image.new("RGB", (sheet.width, y + 20 + 26 * len(lines)), (255, 255, 255))
    big.paste(sheet.crop((0, 0, sheet.width, y)), (0, 0))
    dr = ImageDraw.Draw(big)
    dr.text((12, 12), "%s on its own seat (per-car seats): files and pictures only, nothing uploaded" % opt("--car"), fill=(0, 0, 0), font=font(26))
    for k, line in enumerate(lines):
        dr.text((12, y + 10 + 26 * k), line, fill=(0, 0, 0), font=f)
    sheet = big
    sheet.save(opt("--out"))
    if opt("--diff"):
        json.dump(diffs, open(opt("--diff"), "w"), indent=1)
    print("wrote", opt("--out"), sheet.size, diffs)


main()
