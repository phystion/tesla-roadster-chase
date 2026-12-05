"""Admin Blue, the next moving paint: three candidate tiles (2026-11-07, user: "admin blue use a different decal not the overlay for aurora and
definitely not that image", then "New moving pattern": still moving, a brand-new image, no shields, nothing like Aurora's soft curtains;
on 11-06 they asked for "admin related" and "a cool blue color").

    python -I "[UPDATE TREES]/admin-abuse/tools/admin_blue_tiles.py" [--only storm|circuit|hex] [--sheet <png>]

Writes assets/paint/galaxy_admin<key>_tile.png (1024 px RGBA, the galaxy tile format Visuals GALAXY drifts over the paint row's base
colour, Admin Blue's 8, 24, 78; 9 studs a tile):
  storm    crackling lightning: four jagged strikes across the tile with forks, white-hot cores in cyan glow, sparks where they end, faint
           crackle between them
  circuit  a glowing circuit board: traces on 45 / 90 degree runs, buses of 3-4 side by side, vias and pads, three chips; some traces lit
           cyan with bright data packets, the rest dim blue
  hex      a hex energy field: a honeycomb of blue lines, charged cells glowing from inside with a lit rim, comets of light running round
           cells' edges
Seamless by construction: every shape is drawn again one tile over wherever it crosses an edge, and every glow is a blur done in the
frequency domain (a circular convolution: it wraps). Shapes only, no lettering (the tile shows on every face of the body, mirrored too).
Nothing is uploaded here.
"""
import argparse
import math
import os

import numpy as np
from PIL import Image, ImageDraw

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.normpath(os.path.join(HERE, "..", "..", ".."))  # Roadster Escape
PAINT = os.path.join(ROOT, "assets", "paint")
N = 1024
SS = 2  # drawn at twice the size, then scaled down
S = N * SS
BASE = (8, 24, 78)  # Config Paint "Blaze" (Admin Blue): the base under the tile

# the colours (cool blue, like the paint's accent 70, 225, 255)
DEEP = np.array([10, 40, 130], dtype=np.float32)
BLUE = np.array([30, 110, 255], dtype=np.float32)
CYAN = np.array([70, 215, 255], dtype=np.float32)
ICE = np.array([175, 240, 255], dtype=np.float32)
WHITE = np.array([240, 252, 255], dtype=np.float32)


# --------------------------------------------------------------------------------------------------------------------------------------
def blur(mask: np.ndarray, sigma: float) -> np.ndarray:
    """Gaussian blur of a (S, S) float mask by FFT: a circular convolution, so it wraps across the tile's edges exactly."""
    if sigma <= 0:
        return mask
    fy = np.fft.fftfreq(mask.shape[0])[:, None]
    fx = np.fft.rfftfreq(mask.shape[1])[None, :]
    h = np.exp(-2.0 * (math.pi * sigma) ** 2 * (fx * fx + fy * fy))
    return np.fft.irfft2(np.fft.rfft2(mask) * h, s=mask.shape).astype(np.float32)


def canvas():
    img = Image.new("L", (S, S), 0)
    return img, ImageDraw.Draw(img)


def as_mask(img: Image.Image) -> np.ndarray:
    return np.asarray(img, dtype=np.float32) / 255.0


def offsets(points, pad):
    """The tile offsets at which a shape spanning `points` (+ pad) touches the tile."""
    xs = [p[0] for p in points]
    ys = [p[1] for p in points]
    out = []
    for dx in (-S, 0, S, 2 * S, -2 * S):
        for dy in (-S, 0, S, 2 * S, -2 * S):
            if max(xs) + dx >= -pad and min(xs) + dx <= S + pad and max(ys) + dy >= -pad and min(ys) + dy <= S + pad:
                out.append((dx, dy))
    return out


def wline(draw, pts, width, fill=255):
    """A polyline drawn wrapped (every copy that touches the tile)."""
    for dx, dy in offsets(pts, width * 2):
        draw.line([(x + dx, y + dy) for x, y in pts], fill=fill, width=max(1, int(round(width))), joint="curve")


def wdot(draw, x, y, r, fill=255):
    for dx, dy in offsets([(x, y)], r + 2):
        draw.ellipse([x + dx - r, y + dy - r, x + dx + r, y + dy + r], fill=fill)


def wpoly(draw, pts, fill=255, outline=None, width=1):
    for dx, dy in offsets(pts, width * 2 + 2):
        q = [(x + dx, y + dy) for x, y in pts]
        draw.polygon(q, fill=fill)
        if outline is not None:
            draw.line(q + [q[0]], fill=outline, width=width, joint="curve")


class Comp:
    """Back-to-front compositing of colour layers into one RGBA tile (it goes over the paint's base colour). The colour is kept
    premultiplied while layering and divided by the alpha at the end."""

    def __init__(self):
        self.c = np.zeros((S, S, 3), dtype=np.float32)  # premultiplied
        self.a = np.zeros((S, S, 1), dtype=np.float32)

    def over(self, color, mask, strength=1.0):
        la = np.clip(mask * strength, 0, 1)[..., None]
        col = np.asarray(color, dtype=np.float32)[None, None, :]
        self.c = self.c * (1 - la) + col * la
        self.a = self.a * (1 - la) + la

    def image(self) -> Image.Image:
        a = self.a
        straight = np.where(a > 1e-4, self.c / np.maximum(a, 1e-4), np.asarray(BASE, dtype=np.float32)[None, None, :])
        out = np.dstack([np.clip(straight, 0, 255), np.clip(a * 255, 0, 255)]).astype(np.uint8)
        # scaled down with the tile wrapped round itself (16 px of its far side on every edge), so the filter at the edges sees the
        # neighbouring tile's pixels and the seam stays exact
        pad = 16
        big = Image.fromarray(np.pad(out, ((pad, pad), (pad, pad), (0, 0)), mode="wrap"), "RGBA")
        small = big.resize(((S + 2 * pad) // SS, (S + 2 * pad) // SS), Image.LANCZOS)
        return small.crop((pad // SS, pad // SS, pad // SS + N, pad // SS + N))


def periodic_noise(rng, waves, kmin, kmax):
    """A smooth seamless field in -1..1: many random plane waves with whole-number frequencies, never along an axis (no stripes),
    in random directions and phases, so it reads as blotches, not bands."""
    yy, xx = np.mgrid[0:S, 0:S].astype(np.float32) / S
    f = np.zeros((S, S), dtype=np.float32)
    for _ in range(waves):
        while True:
            kx, ky = rng.integers(-kmax, kmax + 1, size=2)
            k = math.hypot(kx, ky)
            if kx != 0 and ky != 0 and kmin <= k <= kmax:
                break
        f += np.cos(2 * math.pi * (kx * xx + ky * yy) + rng.uniform(0, 2 * math.pi)).astype(np.float32) / k
    f /= np.abs(f).max() + 1e-6
    return f


# --------------------------------------------------------------------------------------------------------------------------------------
def bolt_points(rng, x0, y0, x1, y1, rough, depth):
    """Midpoint displacement: a jagged path from (x0, y0) to (x1, y1)."""
    pts = [(x0, y0), (x1, y1)]
    disp = math.hypot(x1 - x0, y1 - y0) * rough
    for _ in range(depth):
        out = [pts[0]]
        for (ax, ay), (bx, by) in zip(pts, pts[1:]):
            mx, my = (ax + bx) / 2, (ay + by) / 2
            nx, ny = -(by - ay), bx - ax
            ln = math.hypot(nx, ny) or 1
            off = rng.normal(0, 0.5) * disp
            out.append((mx + nx / ln * off, my + ny / ln * off))
            out.append((bx, by))
        pts = out
        disp *= 0.55
    return pts


def storm_tile(seed: int = 21) -> Image.Image:
    rng = np.random.default_rng(seed)
    comp = Comp()
    comp.over(DEEP, (periodic_noise(rng, 40, 2, 7) * 0.5 + 0.5) ** 2, 0.2)  # a faint charged haze
    core_img, core = canvas()
    mid_img, mid = canvas()
    spark_img, spark = canvas()
    # charged points spread evenly over the tile (a disc spacing on the wrapped square), each one arcing to its two nearest
    # neighbours (the wrapped distance): a web of crackling arcs with no direction to it, so it never reads as stripes
    nodes = []
    for _try in range(4000):
        if len(nodes) >= 9:
            break
        p = (rng.uniform(0, S), rng.uniform(0, S))
        if all(math.hypot(min(abs(p[0] - q[0]), S - abs(p[0] - q[0])), min(abs(p[1] - q[1]), S - abs(p[1] - q[1]))) > S * 0.26 for q in nodes):
            nodes.append(p)

    def toward(a, b):
        # b's copy nearest to a (the wrap)
        bx = b[0] + S * round((a[0] - b[0]) / S)
        by = b[1] + S * round((a[1] - b[1]) / S)
        return bx, by

    pairs = set()
    for i, a in enumerate(nodes):
        near = sorted(range(len(nodes)), key=lambda j: math.dist(a, toward(a, nodes[j])) if j != i else 1e18)[:2]
        for j in near:
            pairs.add((min(i, j), max(i, j)))
    for i, j in sorted(pairs):
        (x0, y0), (x1, y1) = nodes[i], toward(nodes[i], nodes[j])
        arc = bolt_points(rng, x0, y0, x1, y1, 0.17, 6)
        wline(mid, arc, 6 * SS)
        wline(core, arc, 2.2 * SS)
        # a fork or two off the arc, now and then a twig off a fork
        length = math.dist((x0, y0), (x1, y1))
        ang = math.atan2(y1 - y0, x1 - x0)
        for _ in range(int(rng.integers(1, 3))):
            k = int(rng.uniform(0.2, 0.8) * (len(arc) - 1))
            bx, by = arc[k]
            a2 = ang + rng.choice([-1, 1]) * math.radians(rng.uniform(25, 60))
            l2 = length * rng.uniform(0.15, 0.3)
            fork = bolt_points(rng, bx, by, bx + math.cos(a2) * l2, by + math.sin(a2) * l2, 0.22, 5)
            wline(mid, fork, 4 * SS)
            wline(core, fork, 1.3 * SS)
            wdot(spark, fork[-1][0], fork[-1][1], 2.5 * SS)
            if rng.uniform() < 0.4:
                m = int(rng.uniform(0.3, 0.8) * (len(fork) - 1))
                cx, cy = fork[m]
                a3 = a2 + rng.choice([-1, 1]) * math.radians(rng.uniform(25, 55))
                l3 = l2 * rng.uniform(0.3, 0.5)
                twig = bolt_points(rng, cx, cy, cx + math.cos(a3) * l3, cy + math.sin(a3) * l3, 0.24, 4)
                wline(mid, twig, 2.6 * SS)
                wline(core, twig, 0.9 * SS)
    for (x, y) in nodes:  # the charged points: a hot core
        wdot(spark, x, y, 7 * SS)
    core_m, mid_m, spark_m = as_mask(core_img), as_mask(mid_img), as_mask(spark_img)
    # the arcs: a wide blue glow, a cyan one, the ice-white body and the white-hot core; the charged points glow hardest
    comp.over(BLUE, blur(mid_m, 28 * SS), 1.3)
    comp.over(CYAN, blur(mid_m, 9 * SS), 1.4)
    comp.over(CYAN, blur(spark_m, 9 * SS), 1.6)
    comp.over(ICE, blur(mid_m, 1.5 * SS), 0.95)
    comp.over(WHITE, blur(core_m, 0.7 * SS), 1.0)
    comp.over(WHITE, blur(spark_m, 1.5 * SS), 1.0)
    return comp.image()


# --------------------------------------------------------------------------------------------------------------------------------------
DIRS = [(1, 0), (1, 1), (0, 1), (-1, 1), (-1, 0), (-1, -1), (0, -1), (1, -1)]


def circuit_tile(seed: int = 5) -> Image.Image:
    rng = np.random.default_rng(seed)
    comp = Comp()
    P = 64 * SS  # grid pitch (0.56 studs)
    G = S // P  # 16 nodes a side, wrapping
    grid_img, grid = canvas()
    for k in range(G):
        grid.line([(k * P + P // 2, 0), (k * P + P // 2, S)], fill=255, width=SS)
        grid.line([(0, k * P + P // 2), (S, k * P + P // 2)], fill=255, width=SS)
    comp.over(DEEP, (periodic_noise(rng, 40, 2, 6) * 0.5 + 0.5) ** 2, 0.22)
    comp.over(BLUE, as_mask(grid_img), 0.06)
    used = np.zeros((G, G), dtype=bool)
    layers = {k: canvas() for k in ("dim", "lit", "dimvia", "litvia", "hole", "hot", "chip", "chipedge")}
    draw = {k: v[1] for k, v in layers.items()}

    def node(i, j):
        return (i * P + P / 2, j * P + P / 2)

    def end(cls, x, y):
        if rng.uniform() < 0.7:
            wdot(draw[cls + "via"], x, y, 10 * SS)
            wdot(draw["hole"], x, y, 4.5 * SS)
        else:
            r = 9 * SS
            wpoly(draw[cls + "via"], [(x - r, y - r), (x + r, y - r), (x + r, y + r), (x - r, y + r)])

    def packet(pts):
        k = int(rng.integers(0, len(pts) - 1))
        (ax, ay), (bx, by) = pts[k], pts[k + 1]
        t0 = rng.uniform(0, 0.35)
        t1 = t0 + rng.uniform(0.4, 0.65)
        wline(draw["hot"], [(ax + (bx - ax) * t0, ay + (by - ay) * t0), (ax + (bx - ax) * t1, ay + (by - ay) * t1)], 6 * SS)

    # chips: dark bodies with a lit rim and pins (they reserve their cells and a ring round them)
    for w, h in ((3, 2), (2, 2), (2, 1)):
        for _try in range(60):
            ci, cj = rng.integers(0, G, size=2)
            cells = [((ci + a) % G, (cj + b) % G) for a in range(-1, w + 1) for b in range(-1, h + 1)]
            if not any(used[c] for c in cells):
                for c in cells:
                    used[c] = True
                x0, y0 = node(ci, cj)
                x0 -= P * 0.42
                y0 -= P * 0.42
                x1, y1 = x0 + (w - 1) * P + P * 0.84, y0 + (h - 1) * P + P * 0.84
                body = [(x0, y0), (x1, y0), (x1, y1), (x0, y1)]
                wpoly(draw["chip"], body)
                wpoly(draw["chipedge"], body, fill=0, outline=255, width=3 * SS)
                for a in range(w):
                    px = x0 + P * 0.42 + a * P
                    wline(draw["dim"], [(px, y0), (px, y0 - P * 0.5)], 6 * SS)
                    wline(draw["dim"], [(px, y1), (px, y1 + P * 0.5)], 6 * SS)
                break
    # buses: three or four straight traces side by side (lit or dim together), each end a via or a pad
    for _ in range(4):
        for _try in range(40):
            i, j = rng.integers(0, G, size=2)
            d = int(rng.choice([0, 2, 1, 3]))
            n = int(rng.integers(3, 5))
            ln = int(rng.integers(4, 8))
            px, py = -DIRS[d][1], DIRS[d][0]  # across the run
            cells = [((i + px * k + DIRS[d][0] * s) % G, (j + py * k + DIRS[d][1] * s) % G) for k in range(n) for s in range(ln + 1)]
            if len(set(cells)) == len(cells) and not any(used[c] for c in cells):
                for c in cells:
                    used[c] = True
                cls = "lit" if rng.uniform() < 0.6 else "dim"
                for k in range(n):
                    pts = [node(i + px * k + DIRS[d][0] * s, j + py * k + DIRS[d][1] * s) for s in range(ln + 1)]
                    wline(draw[cls], pts, 7 * SS)
                    end(cls, *pts[0])
                    end(cls, *pts[-1])
                    if cls == "lit" and rng.uniform() < 0.5:
                        packet(pts)
                break
    # single traces: walks on the 8 directions (mostly straight, a 45 degree turn now and then)
    for _ in range(70):
        for _try in range(30):
            i, j = rng.integers(0, G, size=2)
            if not used[i, j]:
                break
        else:
            continue
        d = int(rng.integers(0, 8))
        path = [(i, j)]
        used[i, j] = True
        for _s in range(int(rng.integers(3, 12))):
            if rng.uniform() < 0.3:
                d = (d + int(rng.choice([-1, 1]))) % 8
            ni, nj = path[-1][0] + DIRS[d][0], path[-1][1] + DIRS[d][1]
            if used[ni % G, nj % G]:
                break
            used[ni % G, nj % G] = True
            path.append((ni, nj))
        if len(path) < 3:
            continue
        cls = "lit" if rng.uniform() < 0.4 else "dim"
        pts = [node(a, b) for a, b in path]
        wline(draw[cls], pts, 7 * SS)
        end(cls, *pts[0])
        end(cls, *pts[-1])
        if cls == "lit" and rng.uniform() < 0.6:
            packet(pts)
    m = {k: as_mask(v[0]) for k, v in layers.items()}
    dim = np.maximum(m["dim"], m["dimvia"])
    lit = np.maximum(m["lit"], m["litvia"])
    comp.over(BLUE, blur(dim, 9 * SS), 0.75)
    comp.over((35, 115, 225), blur(dim, 0.8 * SS), 0.8)
    comp.over(BLUE, blur(lit, 16 * SS), 1.3)
    comp.over(CYAN, blur(lit, 4 * SS), 0.9)
    comp.over((95, 215, 255), blur(lit, 0.8 * SS), 0.95)
    comp.over((4, 12, 40), blur(m["chip"], 1 * SS), 0.92)  # chip bodies, near black
    comp.over(CYAN, blur(m["chipedge"], 6 * SS), 1.0)
    comp.over(ICE, blur(m["chipedge"], 1 * SS), 0.85)
    comp.over((3, 10, 34), blur(m["hole"], 0.8 * SS), 1.0)  # the vias' holes
    comp.over(CYAN, blur(m["hot"], 11 * SS), 1.8)
    comp.over(WHITE, blur(m["hot"], 1 * SS), 1.0)
    return comp.image()


# --------------------------------------------------------------------------------------------------------------------------------------
def hex_tile(seed: int = 9) -> Image.Image:
    rng = np.random.default_rng(seed)
    comp = Comp()
    A, B = 4, 7  # 2A columns, B rows a tile: flat-topped hexes, 1 % taller than regular so the lattice fits the square exactly
    R = S / (3 * A)
    H = S / B  # row height (a regular hex: sqrt(3) R)
    centres = []
    for i in range(2 * A):
        for j in range(B):
            centres.append((i * 1.5 * R, j * H + (H / 2 if i % 2 else 0)))

    def corners(cx, cy, k=1.0):
        return [(cx + math.cos(math.radians(60 * a)) * R * k, cy + math.sin(math.radians(60 * a)) * H / math.sqrt(3) * k) for a in range(6)]

    comp.over(DEEP, (periodic_noise(rng, 40, 2, 6) * 0.5 + 0.5) ** 2, 0.22)
    # the field's charge: a smooth seamless blotch pattern picks the cells that glow, and how much
    field = periodic_noise(rng, 30, 1, 3)
    layers = {k: canvas() for k in ("fill", "rim", "edge", "node", "pulse", "head")}
    draw = {k: v[1] for k, v in layers.items()}
    for cx, cy in centres:
        q = float(field[int(cy) % S, int(cx) % S])
        level = max(0.0, (q - 0.2) / 0.8)
        if level > 0:
            wpoly(draw["fill"], corners(cx, cy, 0.9), fill=int(255 * min(1.0, level ** 0.8)))
            rim = corners(cx, cy, 0.8)
            wline(draw["rim"], rim + [rim[0]], 2.5 * SS, fill=int(255 * min(1.0, level ** 0.6)))
        cs = corners(cx, cy, 1.0)
        wline(draw["edge"], cs + [cs[0]], 3 * SS)
        for (x, y) in cs:
            wdot(draw["node"], x, y, 3.5 * SS)
    # pulses: comets running round a cell's edges (2-4 of them), the tail brightening toward a white-hot head
    for _ in range(22):
        cx, cy = centres[int(rng.integers(0, len(centres)))]
        way = 1 if rng.uniform() < 0.5 else -1
        a0 = int(rng.integers(0, 6))
        n = int(rng.integers(2, 5))
        cs = corners(cx, cy, 1.0)
        path = [cs[(a0 + way * s) % 6] for s in range(n + 1)]
        pts = []
        for k in range(len(path) - 1):
            (ax, ay), (bx, by) = path[k], path[k + 1]
            for s in range(12):
                t = s / 12
                pts.append((ax + (bx - ax) * t, ay + (by - ay) * t))
        pts.append(path[-1])
        m = len(pts)
        for k in range(m - 1):
            wline(draw["pulse"], [pts[k], pts[k + 1]], 5 * SS, fill=int(255 * ((k + 1) / (m - 1)) ** 1.8))
        wdot(draw["head"], pts[-1][0], pts[-1][1], 6 * SS)
    m = {k: as_mask(v[0]) for k, v in layers.items()}
    # charged cells: a glow from inside, a lit rim just inside their edge
    comp.over(BLUE, blur(m["fill"], 20 * SS), 0.85)
    comp.over(CYAN, blur(m["rim"], 3 * SS), 0.75)
    # the honeycomb
    comp.over(BLUE, blur(m["edge"], 6 * SS), 1.15)
    comp.over((70, 180, 255), blur(m["edge"], 0.8 * SS), 0.9)
    comp.over(CYAN, blur(m["node"], 1 * SS), 0.9)
    # the pulses
    comp.over(CYAN, blur(m["pulse"], 9 * SS), 1.8)
    comp.over(ICE, blur(m["pulse"], 1.3 * SS), 1.0)
    comp.over(CYAN, blur(m["head"], 14 * SS), 1.6)
    comp.over(WHITE, blur(m["head"], 1.5 * SS), 1.0)
    return comp.image()


MAKERS = {"storm": storm_tile, "circuit": circuit_tile, "hex": hex_tile}


def seam_report(img: Image.Image) -> str:
    a = np.asarray(img).astype(np.float32)
    al = a[..., 3:4] / 255
    c = a[..., :3] * al + np.asarray(BASE, dtype=np.float32) * (1 - al)
    inner_x = np.abs(np.diff(c, axis=1)).mean()
    inner_y = np.abs(np.diff(c, axis=0)).mean()
    wrap_x = np.abs(c[:, 0] - c[:, -1]).mean()
    wrap_y = np.abs(c[0, :] - c[-1, :]).mean()
    return f"neighbours x {inner_x:.2f} y {inner_y:.2f} | wrap x {wrap_x:.2f} y {wrap_y:.2f} | alpha min {a[..., 3].min():.0f} mean {a[..., 3].mean():.0f}"


def bake_bucket(key: str) -> str:
    """The shop bucket's paint layer for galaxy_admin<key>_tile.png, the way every galaxy paint's is made (build/tools/galaxy_bucket.py's
    bake, over Admin Blue's base): assets/icons/paintbucket/bucket_galaxy_admin<key>.png (drawn untinted over the can by MenuKit.bucket)."""
    import importlib.util

    spec = importlib.util.spec_from_file_location("galaxy_bucket", os.path.join(ROOT, "build", "tools", "galaxy_bucket.py"))
    gb = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(gb)
    name = "admin" + key
    gb.BASES[name] = BASE
    paint = np.asarray(Image.open(os.path.join(gb.PB, "bucket_paint.png")).convert("RGBA"), dtype=np.float32)
    out = os.path.join(gb.PB, f"bucket_galaxy_{name}.png")
    gb.bake(name, paint).save(out)
    return out


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--only", default=None)
    ap.add_argument("--sheet", default=None)
    # --bucket hex: only the shop bucket's layer from the tile already made (2026-11-07: the user picked Hex)
    ap.add_argument("--bucket", default=None)
    a = ap.parse_args()
    if a.bucket:
        print("bucket", bake_bucket(a.bucket))
        return
    keys = [a.only] if a.only else list(MAKERS)
    made = {}
    for key in keys:
        img = MAKERS[key]()
        p = os.path.join(PAINT, f"galaxy_admin{key}_tile.png")
        img.save(p)
        made[key] = img
        print(key, p, seam_report(img))
    if a.sheet:
        # each tile 2 x 2 over the base (how it repeats on the car)
        cell = 640
        sheet = Image.new("RGB", (len(made) * (cell + 24) + 24, cell + 48), (22, 26, 33))
        for k, (key, img) in enumerate(made.items()):
            big = Image.new("RGBA", (N * 2, N * 2), BASE + (255,))
            for ox in (0, N):
                for oy in (0, N):
                    big.alpha_composite(img, (ox, oy))
            sheet.paste(big.convert("RGB").resize((cell, cell), Image.LANCZOS), (24 + k * (cell + 24), 24))
        sheet.save(a.sheet)
        print("sheet", a.sheet)


if __name__ == "__main__":
    main()
