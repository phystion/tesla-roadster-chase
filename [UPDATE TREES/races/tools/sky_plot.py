# tools/sky_plot.py (sky agent): top views of sky tracks from tools/sky_plan.lua's JSON.
#   python -I sky_plot.py <plan.json> <out.png> [world]
# world: every track in the file on the whole map (non-overlap check); otherwise one image per track.
import json, math, sys
from PIL import Image, ImageDraw, ImageFont

WORLD = (-2300, -1550, 3600, 2950)  # Map WorldMin / WorldMax (x, z)
DISTRICTS = [
    ("Downtown", -565, -650, 560, 477), ("Uptown", 395, -805, 1476, -147), ("Home", -149, 443, 294, 681),
    ("Industrial", -505, -1040, -300, -480), ("Suburbs", -949, 1459, -172, 1948), ("Coast", -2200, 2002, 3400, 2762),
    ("Stunt Park", 604, -60, 1506, 1020),
]
RINGS = [(-1250, -1150, 1550, 1050), (-2000, -110, 3300, 2229)]

try:
    FONT = ImageFont.truetype("arial.ttf", 13)
    BIG = ImageFont.truetype("arialbd.ttf", 18)
except Exception:
    FONT = BIG = ImageFont.load_default()


def heat(t):
    t = max(0.0, min(1.0, t))
    return (int(60 + 195 * t), int(110 + 60 * (1 - abs(t - 0.5) * 2)), int(255 - 195 * t))


def render(tracks, box, scale, title):
    x0, z0, x1, z1 = box
    W, H = int((x1 - x0) * scale), int((z1 - z0) * scale)
    im = Image.new("RGB", (W, H + 40), (22, 26, 32))
    d = ImageDraw.Draw(im, "RGBA")

    def P(x, z):
        return ((x - x0) * scale, (z - z0) * scale + 40)

    # map backdrop
    for name, a, b, c, e in DISTRICTS:
        d.rectangle([P(a, b), P(c, e)], outline=(70, 80, 95), fill=(40, 46, 56, 120))
        d.text(P(a + 8, b + 8), name, fill=(110, 120, 135), font=FONT)
    for a, b, c, e in RINGS:
        d.rectangle([P(a, b), P(c, e)], outline=(85, 85, 70), width=2)
    d.rectangle([P(*WORLD[:2]), P(*WORLD[2:])], outline=(150, 60, 60), width=2)
    lo = min(min(p[2] for p in t["pts"]) for t in tracks.values())
    hi = max(max(p[2] for p in t["pts"]) for t in tracks.values())
    for tid, t in tracks.items():
        for pd in t["pads"]:
            d.rectangle([P(pd[0], pd[1]), P(pd[2], pd[3])], fill=(120, 150, 180, 55), outline=(120, 150, 180, 110))
    for tid, t in tracks.items():
        pts = t["pts"]
        for i in range(len(pts) - 1):
            a, b = pts[i], pts[i + 1]
            col = heat((b[2] - lo) / max(hi - lo, 1))
            if b[4] == "road":
                ha, hb = a[3] / 2, b[3] / 2
                A = P(a[0] - a[5] * ha, a[1] - a[6] * ha)
                B = P(a[0] + a[5] * ha, a[1] + a[6] * ha)
                C = P(b[0] - b[5] * hb, b[1] - b[6] * hb)
                D = P(b[0] + b[5] * hb, b[1] + b[6] * hb)
                d.polygon([A, B, D, C], fill=col + (255,))
                if b[7]:
                    d.line([A, C], fill=(255, 255, 255), width=2)
                if b[8]:
                    d.line([B, D], fill=(255, 255, 255), width=2)
            elif b[4] == "loop":
                d.line([P(a[0], a[1]), P(b[0], b[1])], fill=(230, 90, 230), width=max(2, int(6 * scale * 5)))
            else:
                d.line([P(a[0], a[1]), P(b[0], b[1])], fill=(200, 200, 200), width=1)
        for k, c in enumerate(t["cps"]):
            lx, lz = c[3], c[4]
            rx, rz = -lz, lx
            hw = c[5] / 2
            d.line([P(c[0] - rx * hw, c[1] - rz * hw), P(c[0] + rx * hw, c[1] + rz * hw)], fill=(255, 60, 60), width=3)
            d.text(P(c[0] + rx * (hw + 6), c[1] + rz * (hw + 6)), str(k + 1), fill=(255, 120, 120), font=FONT)
        for g in t["grid"]:
            x, y = P(g[0], g[1])
            d.rectangle([x - 2, y - 2, x + 2, y + 2], fill=(255, 255, 255))
        for f in t["feats"]:
            kind, x, z = f[0], f[1], f[2]
            px, py = P(x, z)
            r = max(3, 14 * scale)
            if kind == "Hoop":
                d.ellipse([px - r, py - r, px + r, py + r], outline=(90, 230, 255), width=2)
            elif kind == "Boost":
                d.polygon([(px, py - r), (px - r, py + r), (px + r, py + r)], fill=(90, 230, 255))
            elif kind == "Float":
                d.rectangle([px - r * 1.5, py - r * 1.5, px + r * 1.5, py + r * 1.5], outline=(150, 255, 200), width=2)
            elif kind == "Ramp":
                d.polygon([(px, py - r), (px - r, py + r), (px + r, py + r)], fill=(255, 150, 40))
            elif kind == "Loop":
                d.ellipse([px - r, py - r, px + r, py + r], fill=(230, 90, 230))
            elif kind == "Wall":
                lx, lz, ln = f[4], f[5], f[6]
                d.line([P(x, z), P(x + lx * ln, z + lz * ln)], fill=(255, 230, 60), width=4)
        p0 = t["pts"][0]
        d.text(P(p0[0] + 20, p0[1] - 30), tid, fill=(255, 255, 255), font=BIG)
    d.text((10, 10), title, fill=(230, 230, 230), font=BIG)
    return im


def main():
    data = json.load(open(sys.argv[1]))
    out = sys.argv[2]
    world = len(sys.argv) > 3 and sys.argv[3] == "world"
    good = {k: v for k, v in data.items() if "error" not in v}
    for k, v in data.items():
        if "error" in v:
            print(k, "ERROR", v["error"])
    if world:
        im = render(good, WORLD, 0.2, "sky tracks (heights coloured %d..%d)" % (
            min(min(p[2] for p in t["pts"]) for t in good.values()), max(max(p[2] for p in t["pts"]) for t in good.values())))
        im.save(out)
        print("saved", out)
        return
    for tid, t in good.items():
        xs = [p[0] for p in t["pts"]] + [pd[0] for pd in t["pads"]] + [pd[2] for pd in t["pads"]]
        zs = [p[1] for p in t["pts"]] + [pd[1] for pd in t["pads"]] + [pd[3] for pd in t["pads"]]
        box = (min(xs) - 80, min(zs) - 80, max(xs) + 80, max(zs) + 80)
        scale = min(1400 / (box[2] - box[0]), 1000 / (box[3] - box[1]))
        area = sum((pd[2] - pd[0]) * (pd[3] - pd[1]) for pd in t["pads"])
        hs = [p[2] for p in t["pts"]]
        title = "%s  lap %.0f x%d  y %.0f..%.0f  pads %d (%.2fM sq)  cps %d  resolve %.1f ms  close %s" % (
            tid, t["length"], t["laps"], min(hs), max(hs), len(t["pads"]), area / 1e6, len(t["cps"]), t["ms"],
            ("%.3f" % t["closeError"]) if t.get("closeError") is not None else "-")
        im = render({tid: t}, box, scale, title)
        path = out.replace(".png", "_" + tid + ".png") if len(good) > 1 else out
        im.save(path)
        print("saved", path, title)
        if t.get("close"):
            print("  close", t["close"])


main()
