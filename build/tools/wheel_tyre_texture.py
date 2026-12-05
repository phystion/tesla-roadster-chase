# build/tools/wheel_tyre_texture.py: the Roadster tyre's lettering and tread grooves (no real tyre
# brand: "ROADSTER / RS" stands where the reference reads "TROFEO / RS"). python -I build\tools\wheel_tyre_texture.py
# -> assets/wheels/tyre_lettering.png + tyre_lettering.rgba.txt (the same pixels as text, for Studio).
#
# An overlay: transparent except the marks, so the tyre's own colour shows everywhere else and a
# failed image load only loses the marks. U runs HALF way round the tyre and repeats (the lettering
# shows twice, on opposite sides); v down:
#   rows 2..61    the flat sidewall band: row 2 = its outer edge (radius 1.235), row 61 = the bead (1.098)
#   rows 66..125  the tread, row 66 = the inner edge, row 125 = the outer edge
# (the image wraps: rows 0, 1, 126, 127 stay clear; the shoulder and the lid sample row 1)
# 1024 px cover half the sidewall band's circumference (about 3.65 studs), 60 rows cover 0.137 studs,
# so pixels are 1.57 times as tall as wide on the tyre: letters are drawn wide and squeezed.
import os
from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
OUT = os.path.join(ROOT, "assets", "wheels")
W, H = 1024, 128
SQUEEZE = 280 / 438  # horizontal px per vertical px, for the same length on the tyre
FONT = r"C:\Windows\Fonts\arialbi.ttf"


def text_mask(text, cap_rows, tracking=0.0):
    """A white-on-clear mask of `text`, cap height `cap_rows` rows, squeezed for the tyre."""
    size = 400
    font = ImageFont.truetype(FONT, size)
    x0, y0, x1, y1 = font.getbbox("H")
    cap = y1 - y0
    x = 0
    glyphs = []
    for ch in text:
        glyphs.append((ch, x))
        x += font.getlength(ch) + tracking * size
    big = Image.new("L", (int(x + size), int(size * 1.6)), 0)
    d = ImageDraw.Draw(big)
    for ch, gx in glyphs:
        d.text((gx, 0), ch, font=font, fill=255)
    big = big.crop(big.getbbox())
    k = cap_rows / cap
    return big.resize((max(1, round(big.width * k * SQUEEZE)), max(1, round(big.height * k))), Image.LANCZOS)


def stamp(img, mask, x, y, fill, hi=None, lo=None):
    """Raised lettering: a light edge on top, a dark one under, then the fill."""
    if lo:
        layer = Image.new("RGBA", mask.size, lo + (255,))
        img.alpha_composite(Image.composite(layer, Image.new("RGBA", mask.size, (0, 0, 0, 0)), mask), (x, y + 2))
    if hi:
        layer = Image.new("RGBA", mask.size, hi + (255,))
        img.alpha_composite(Image.composite(layer, Image.new("RGBA", mask.size, (0, 0, 0, 0)), mask), (x, y - 2))
    layer = Image.new("RGBA", mask.size, fill + (255,))
    img.alpha_composite(Image.composite(layer, Image.new("RGBA", mask.size, (0, 0, 0, 0)), mask), (x, y))


def build():
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    # sidewall: the fine ring lines at the band's edges
    d.rectangle((0, 6, W, 7), fill=(70, 71, 75, 150))
    d.rectangle((0, 56, W, 57), fill=(70, 71, 75, 120))
    # the name, a slash and RS, as the reference has them
    cap = 34
    top = 2 + (60 - cap) // 2
    fill, hi, lo = (98, 100, 104), (156, 158, 162), (6, 6, 7)
    x = 92
    name = text_mask("ROADSTER", cap, 0.06)
    stamp(img, name, x, top, fill, hi, lo)
    x += name.width + 16
    d.polygon([(x + 12, top - 5), (x + 16, top - 5), (x + 4, top + cap + 5), (x, top + cap + 5)], fill=fill + (255,))
    x += 28
    rs = text_mask("RS", cap, 0.06)
    stamp(img, rs, x, top, fill, hi, lo)
    # the small print further round, thin and faint, only readable close up
    small = text_mask("325/30 ZR21 108Y", 12, 0.08)
    stamp(img, small, 640, 26, (84, 85, 89))
    # tread: three grooves round the tyre and fine sipes between them (they repeat every 1024 / 18 px,
    # so they meet at U = 0 / 1)
    for y in (81, 96, 111):
        d.rectangle((0, y - 2, W, y + 2), fill=(4, 4, 5, 255))
    period = W / 18
    for i in range(18):
        for k in range(3):
            xx = i * period + k * period / 3
            d.line((xx, 67, xx + 6, 78), fill=(8, 8, 9, 200), width=2)
            d.line((xx + 3, 84, xx + 8, 93), fill=(8, 8, 9, 170), width=2)
            d.line((xx, 99, xx + 5, 108), fill=(8, 8, 9, 170), width=2)
            d.line((xx + 3, 114, xx + 9, 124), fill=(8, 8, 9, 200), width=2)
    return img


def main():
    os.makedirs(OUT, exist_ok=True)
    img = build()
    png = os.path.join(OUT, "tyre_lettering.png")
    img.save(png)
    # the same pixels for Studio's EditableImage: "W H\n" then lower-case hex RGBA, row by row
    raw = img.tobytes()
    with open(os.path.join(OUT, "tyre_lettering.rgba.txt"), "w", encoding="ascii", newline="\n") as fh:
        fh.write("%d %d\n" % (W, H))
        fh.write(raw.hex())
    print("wrote", png, img.size, "opaque px", sum(1 for a in raw[3::4] if a > 0))


if __name__ == "__main__":
    main()
