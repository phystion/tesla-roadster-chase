"""Draw surveyed terrain heights (tools/recv/heights*.csv) with a road network on top (PIL; matplotlib is not installed).
python draw_terrain.py <heights.csv> <network.json> <out.png> [x0 x1 z0 z1] [scale px per stud]"""
import json
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFont


def read_heights(path):
    with open(path) as f:
        lines = f.read().split("\n")
    _, x0, x1, z0, z1, step = lines[0].split()
    x0, x1, z0, z1, step = int(x0), int(x1), int(z0), int(z1), int(step)
    rows, water = [], []
    for ln in lines[1:]:
        if not ln:
            continue
        r, w = [], []
        for c in ln.split(","):
            if c == "n":
                r.append(np.nan)
                w.append(False)
            elif c.endswith("w"):
                r.append(float(c[:-1]))
                w.append(True)
            else:
                r.append(float(c))
                w.append(False)
        rows.append(r)
        water.append(w)
    return np.array(rows), np.array(water), (x0, x1, z0, z1, step)


# height -> colour ramp (flat ground olive, hills tan, rock grey, snow white; below 0 dark)
RAMP = [(-60, (40, 60, 50)), (-4, (86, 96, 60)), (0, (128, 132, 78)), (30, (150, 146, 88)), (80, (156, 132, 92)),
        (150, (130, 118, 104)), (230, (170, 166, 162)), (330, (245, 245, 248))]


def colour(h):
    out = np.zeros(h.shape + (3,), dtype=np.float32)
    for i in range(len(RAMP) - 1):
        h0, c0 = RAMP[i]
        h1, c1 = RAMP[i + 1]
        m = (h >= h0) & (h < h1)
        t = np.clip((h - h0) / (h1 - h0), 0, 1)
        for k in range(3):
            out[..., k] = np.where(m, c0[k] + (c1[k] - c0[k]) * t, out[..., k])
    out[h >= RAMP[-1][0]] = RAMP[-1][1]
    out[h < RAMP[0][0]] = RAMP[0][1]
    return out


def terrain_image(H, W, grid, view, scale):
    x0, x1, z0, z1, step = grid
    vx0, vx1, vz0, vz1 = view
    img = colour(np.nan_to_num(H, nan=-999))
    img[np.isnan(H)] = (20, 20, 24)
    img[W] = (58, 104, 140)
    # hillshade
    Hf = np.nan_to_num(H, nan=0)
    gz, gx = np.gradient(Hf, step)
    shade = np.clip(1 + (gx - gz) * 0.6, 0.55, 1.35)
    img = np.clip(img * shade[..., None], 0, 255).astype(np.uint8)
    im = Image.fromarray(img, "RGB")
    # crop to view in grid pixels, then scale
    px0, px1 = (vx0 - (x0 - step / 2)) / step, (vx1 - (x0 - step / 2)) / step
    pz0, pz1 = (vz0 - (z0 - step / 2)) / step, (vz1 - (z0 - step / 2)) / step
    W_, H_ = int(round((vx1 - vx0) * scale)), int(round((vz1 - vz0) * scale))
    im = im.transform((W_, H_), Image.EXTENT, (px0, pz0, px1, pz1), Image.BILINEAR, fillcolor=(20, 20, 24))
    return im


class Canvas:
    def __init__(self, im, view, scale):
        self.im, self.view, self.scale = im, view, scale
        self.d = ImageDraw.Draw(im, "RGBA")
        try:
            self.font = ImageFont.truetype("arial.ttf", 15)
            self.small = ImageFont.truetype("arial.ttf", 12)
            self.big = ImageFont.truetype("arialbd.ttf", 20)
        except OSError:
            self.font = self.small = self.big = ImageFont.load_default()

    def pt(self, x, z):
        return ((x - self.view[0]) * self.scale, (z - self.view[2]) * self.scale)

    def line(self, pts, fill, width=2):
        self.d.line([self.pt(x, z) for x, z in pts], fill=fill, width=width, joint="curve")

    def rect(self, x0, z0, x1, z1, outline, fill=None, width=2):
        a, b = self.pt(x0, z0), self.pt(x1, z1)
        self.d.rectangle([min(a[0], b[0]), min(a[1], b[1]), max(a[0], b[0]), max(a[1], b[1])], outline=outline, fill=fill, width=width)

    def dot(self, x, z, r, fill, outline=None):
        p = self.pt(x, z)
        self.d.ellipse([p[0] - r, p[1] - r, p[0] + r, p[1] + r], fill=fill, outline=outline)

    def text(self, x, z, s, fill=(255, 255, 255), font=None, anchor="la", bg=(0, 0, 0, 150)):
        font = font or self.font
        p = self.pt(x, z)
        if bg:
            bb = self.d.textbbox(p, s, font=font, anchor=anchor)
            self.d.rectangle([bb[0] - 2, bb[1] - 1, bb[2] + 2, bb[3] + 1], fill=bg)
        self.d.text(p, s, fill=fill, font=font, anchor=anchor)

    def grid(self, step=500):
        vx0, vx1, vz0, vz1 = self.view
        x = (int(vx0) // step) * step
        while x <= vx1:
            self.line([(x, vz0), (x, vz1)], (255, 255, 255, 40), 1)
            self.text(x, vz0 + 4 / self.scale, str(x), font=self.small, bg=None, fill=(255, 255, 255, 200))
            x += step
        z = (int(vz0) // step) * step
        while z <= vz1:
            self.line([(vx0, z), (vx1, z)], (255, 255, 255, 40), 1)
            self.text(vx0 + 4 / self.scale, z, str(z), font=self.small, bg=None, fill=(255, 255, 255, 200))
            z += step


def main():
    hpath, npath, out = sys.argv[1:4]
    H, W, grid = read_heights(hpath)
    view = (grid[0], grid[1], grid[2], grid[3])
    if len(sys.argv) >= 8:
        view = tuple(float(v) for v in sys.argv[4:8])
    scale = float(sys.argv[8]) if len(sys.argv) >= 9 else 0.2
    im = terrain_image(H, W, grid, view, scale)
    c = Canvas(im, view, scale)
    c.grid(500)
    net = json.load(open(npath))
    col = {"highway": (210, 40, 40, 255), "road": (20, 20, 20, 255), "dirt": (150, 96, 50, 255)}
    for e in net["edges"]:
        a, b = net["nodes"][e["a"]], net["nodes"][e["b"]]
        c.line([(a[0], a[2]), (b[0], b[2])], col.get(e["kind"], (0, 0, 0, 255)), 3 if e["kind"] == "highway" else 2)
    b = net["bounds"]
    c.rect(b[0], b[2], b[3], b[5], (255, 0, 255, 255), None, 2)
    im.save(out)
    print("saved", out, im.size)


if __name__ == "__main__":
    main()
