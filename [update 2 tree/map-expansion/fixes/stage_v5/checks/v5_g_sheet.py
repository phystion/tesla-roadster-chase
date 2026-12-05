import json, sys
from PIL import Image, ImageDraw, ImageFont
src, dst = sys.argv[1], sys.argv[2]
d = json.load(open(src))
W, H = 480, 270
cols, rows = 4, 4
pad = 10
top = 46
planW = 560
sheet = Image.new("RGB", (cols * (W + pad) + pad + planW + pad, top + rows * (H + pad + 18) + pad), (18, 20, 26))
dr = ImageDraw.Draw(sheet)
try:
    font = ImageFont.truetype("arial.ttf", 15)
    big = ImageFont.truetype("arialbd.ttf", 20)
except Exception:
    font = ImageFont.load_default()
    big = font
dr.text((pad, 10), "SHOT G \"GET IN\", round 3: what G's lens sees (lines from the staged film's own numbers; the body at the seat's fit x0.864; red = right limbs, blue = left)", fill=(230, 232, 240), font=big)
names = ["start: the vest take's last pose", "walking round the nose", "the corner", "the door starts up (1.2 s)", "the door is up", "passing the door's corner", "turning in, ducking under it", "its back to the seat", "the closing step", "the knees bend", "hand to the top edge, leaning back in", "the head under the rail, right leg in", "across, the left leg in", "into the seat", "the door comes down (the swap at 5.0)", "seated copy; the door shut at 5.35"]
for i, f in enumerate(d["frames"]):
    cx = pad + (i % cols) * (W + pad)
    cy = top + (i // cols) * (H + pad + 18)
    im = Image.new("RGB", (W, H), (44, 50, 62))
    g = ImageDraw.Draw(im)
    g.rectangle([0, int(H * 0.62), W, H], fill=(58, 60, 64))
    def P(p):
        return (W / 2 + p[0] * W / 2, H / 2 - p[1] * H / 2)
    for line in f["car"]:
        g.line([P(p) for p in line], fill=(150, 158, 172), width=1)
    g.line([P(p) for p in f["door"]], fill=(255, 196, 64), width=2)
    for a, b, w in f["body"]:
        col = (235, 235, 240)
        wd = 3
        if w == 9:
            col, wd = (250, 214, 170), 9
        elif w == 5:
            col = (255, 110, 110)
        elif w == 4:
            col = (110, 170, 255)
        g.line([P(a), P(b)], fill=col, width=wd)
    sheet.paste(im, (cx, cy))
    dr.text((cx + 2, cy + H + 1), "%.2f s  %s" % (f["u"], names[i] if i < len(names) else ""), fill=(205, 210, 220), font=font)
# the plan view
px0 = pad + cols * (W + pad)
py0 = top
ph = rows * (H + pad + 18) - 18
dr.rectangle([px0, py0, px0 + planW, py0 + ph], fill=(30, 34, 42))
pl = d["plan"]
sc = 28.0
def Q(x, z):
    # the car's nose up: -Z up the page, -X to the left
    return (px0 + planW * 0.86 + x * sc, py0 + 520 + z * sc)
out = pl["outline"]
right = [[-x, z] for x, z in out[::-1]]
dr.polygon([Q(x, z) for x, z in out] + [Q(x, z) for x, z in right if abs(x) > 0.01], outline=(150, 158, 172), fill=(52, 58, 70))
dr.line([Q(x, z) for x, z in pl["door"]], fill=(255, 196, 64), width=2)
dr.line([Q(x, z) for x, z in pl["path"]], fill=(120, 230, 150), width=3)
import math
for x, z, yaw, side, t in pl["plants"]:
    c = (255, 110, 110) if side == "Right" else (110, 170, 255)
    fx, fz = -math.sin(yaw) * 0.42, -math.cos(yaw) * 0.42
    dr.line([Q(x - fx, z - fz), Q(x + fx, z + fz)], fill=c, width=7)
sx, sz = pl["seat"]
dr.ellipse([Q(sx, sz)[0] - 6, Q(sx, sz)[1] - 6, Q(sx, sz)[0] + 6, Q(sx, sz)[1] + 6], outline=(255, 255, 255), width=2)
dr.text((Q(sx, sz)[0] + 9, Q(sx, sz)[1] - 8), "seat", fill=(230, 232, 240), font=font)
for k, (ex, ez) in enumerate(pl["eye"]):
    p = Q(ex, ez)
    dr.ellipse([p[0] - 6, p[1] - 6, p[0] + 6, p[1] + 6], fill=(255, 255, 255))
    dr.text((p[0] - 30, p[1] + 9), "lens %s" % ("start" if k == 0 else "end"), fill=(230, 232, 240), font=font)
dr.line([Q(*pl["eye"][0]), Q(*pl["eye"][1])], fill=(200, 200, 200), width=1)
dr.text((px0 + 10, py0 + 8), "From above (the nose up). Green: the root's way.", fill=(230, 232, 240), font=font)
dr.text((px0 + 10, py0 + 28), "Bars: every foot plant (red right, blue left).", fill=(230, 232, 240), font=font)
dr.text((px0 + 10, py0 + 48), "Yellow: the Butterfly door, up.", fill=(230, 232, 240), font=font)
sheet.save(dst, quality=90)
print("saved", dst, sheet.size)
