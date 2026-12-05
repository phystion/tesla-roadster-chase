"""b3_pins_drawing.py: a DRAWING (not a screenshot) of ICE LANES with the real pins, from the place's own numbers:
the lane parts read on 2026-11-28 and the row's pin spots in src/Shared/Activities.lua (pin 4.4 across, 13 tall).
Studio's viewport drew black for the capture tool after the session's test run, so this stands in for a still.
  python -I b3_pins_drawing.py <out.png>
"""
import math
import re
import sys
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parents[3]
src = (ROOT / "src" / "Shared" / "Activities.lua").read_text(encoding="utf-8")
row = next(l for l in src.splitlines() if 'id = "BOWL_ICE"' in l)
lanes = []
for m in re.finditer(r"pins = \{ (.*?) \}, start", row):
    lanes.append([tuple(float(v) for v in p.split(",")) for p in re.findall(r"\{ ([-\d\., ]+) \}", m.group(1))])
assert len(lanes) == 2 and all(len(l) == 10 for l in lanes), [len(l) for l in lanes]
PIN_D, PIN_H = 4.4, 13.0

# lane parts (centre x, top y, z0, z1, half width) read from Map.MXLand.Activities.BOWL_ICE
LANES = [19848.9, 19952.9]
W, H = 1500, 820
img = Image.new("RGB", (W, H), (205, 222, 236))
d = ImageDraw.Draw(img)

# a simple oblique camera: looking down the lanes (+Z away), from above and a little to the side
CX, CZ = 19900.9, -60.0
def proj(x, y, z):
    dz = z - CZ
    s = 1500.0 / (dz + 260.0)  # perspective by depth
    return (W / 2 + (x - CX) * s * 0.92, H * 0.80 - y * s * 0.92 - dz * s * 0.36)

def quad(pts, fill, outline=None):
    d.polygon([proj(*p) for p in pts], fill=fill, outline=outline)

# snow ground
d.rectangle([0, int(H * 0.30), W, H], fill=(236, 240, 244))
for cx in LANES:
    x0, x1 = cx - 20, cx + 20
    # the drop (a wedge from the start deck at 12.4 down to the flat at 0.4), then the flat lane
    quad([(x0, 12.4, -131), (x1, 12.4, -131), (x1, 0.4, -35), (x0, 0.4, -35)], (196, 224, 240))
    quad([(x0, 0.4, -35), (x1, 0.4, -35), (x1, 0.4, 39), (x0, 0.4, 39)], (212, 234, 246))
    # gutters (blue rails)
    for gx in (x0 - 1, x1 + 1):
        quad([(gx - 1, 2.0, -35), (gx + 1, 2.0, -35), (gx + 1, 2.0, 47), (gx - 1, 2.0, 47)], (92, 150, 220))
        quad([(gx - 1, 13.8, -131), (gx + 1, 13.8, -131), (gx + 1, 2.0, -35), (gx - 1, 2.0, -35)], (92, 150, 220))
    # backstop
    quad([(cx - 22, 7.4, 47), (cx + 22, 7.4, 47), (cx + 22, -1.2, 47), (cx - 22, -1.2, 47)], (58, 60, 68))
    quad([(cx - 22, 7.4, 47), (cx + 22, 7.4, 47), (cx + 22, 7.4, 53), (cx - 22, 7.4, 53)], (74, 76, 86))

def pin(x, y, z):
    r = PIN_D / 2
    bx0, by0 = proj(x - r, y, z)
    bx1, _ = proj(x + r, y, z)
    _, ty = proj(x, y + PIN_H, z)
    w = bx1 - bx0
    e = w * 0.18  # the ellipse of a cylinder's end seen from above
    d.ellipse([bx0 - 2, by0 - e + 3, bx1 + 6, by0 + e + 5], fill=(170, 190, 206))  # contact shadow
    d.rectangle([bx0, ty, bx1, by0], fill=(246, 246, 244))
    d.ellipse([bx0, by0 - e, bx1, by0 + e], fill=(246, 246, 244))
    # the red band 72 % up, 1.2 tall
    _, b0 = proj(x, y + PIN_H * 0.72 - 0.6, z)
    _, b1 = proj(x, y + PIN_H * 0.72 + 0.6, z)
    d.rectangle([bx0 - 1, b1, bx1 + 1, b0], fill=(214, 40, 48))
    d.ellipse([bx0, ty - e, bx1, ty + e], fill=(255, 255, 255), outline=(206, 210, 214))
    d.line([bx0, ty, bx0, by0], fill=(200, 204, 208))
    d.line([bx1, ty, bx1, by0], fill=(200, 204, 208))

allpins = [p for lane in lanes for p in lane]
for x, y, z in sorted(allpins, key=lambda p: -p[2]):  # far pins first
    pin(x, y, z)

try:
    f1 = ImageFont.truetype("C:/Windows/Fonts/segoeuib.ttf", 26)
    f2 = ImageFont.truetype("C:/Windows/Fonts/segoeui.ttf", 19)
except Exception:
    f1 = f2 = ImageFont.load_default()
d.text((24, 18), "ICE LANES: 20 real pins (a drawing from the place's numbers, not a screenshot)", font=f1, fill=(30, 40, 52))
d.text((24, 54), "server-made, loose, solid: any car knocks them at any time; they stand up again 6 s after the deck is empty", font=f2, fill=(60, 72, 86))
out = sys.argv[1]
img.save(out)
print(img.size, len(allpins))
