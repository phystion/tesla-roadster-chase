"""Lambro Solo: the SECOND split of the one-seat Interior (upload\\Solo2\\Interior.obj) into the canopy frame and the cockpit.
The first split (split_frame.py -> upload\\Solo3) moved only the old Interior's piece k1 (92 triangles): a thin outer skin; the faces a
driver sees from inside are the canopy LINING, which the old mesh holds in its tub piece k0 (hidebars1\\REPORT.md: the bars stayed).
The old tub's triangles fall in two groups with nothing between: highest corner <= 3.17 (dash, ledge, bulkhead: 71) or >= 3.8 (the
lining: 91). The frame = k1 + the lining = 183 triangles; the cockpit = the other 606.
Writes upload\\Solo4\\Frame.obj and upload\\Solo4\\Interior.obj, proves that together they are Solo2/Interior triangle for triangle, and
draws the driver's view before / after (every other mesh of the car from upload\\Solo, glass left out as the game does in first person;
the game's yoke and centre screen are NOT drawn): improve\\Solo\\renders\\hidebars_before_after.png."""
import collections, itertools, math, os, sys
import numpy as np
from PIL import Image, ImageDraw, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import meshedit as M
from split_frame_lib import pieces, tri_key

ROOT = os.path.abspath(os.path.join(HERE, "..", "..", ".."))
UP = os.path.join(ROOT, "upload")
OUT = os.path.join(UP, "Solo4")
LINING_OVER = 3.5
EYE = np.array((0.0, 3.759, -0.9))

old = M.Mesh.read(os.path.join(UP, "Solo", "Interior.obj"))
new = M.Mesh.read(os.path.join(UP, "Solo2", "Interior.obj"))
ps = pieces(old.V, old.F)
src = {}
for name, idx in (("k0", ps[0]), ("k1", ps[1])):
    for f in old.F[idx]:
        src.setdefault(tri_key(old.V, f), []).append(name)
kind = []
for f in new.F:
    lst = src.get(tri_key(new.V, f))
    kind.append(lst.pop() if lst else "new")
kind = np.array(kind)
T = new.V[new.F]
ymax = T[:, :, 1].max(1)
k0 = kind == "k0"
gap = ymax[k0]
assert not ((gap > 3.2) & (gap < 3.8)).any(), "the old tub's triangles no longer fall in two groups"
is_frame = (kind == "k1") | (k0 & (ymax > LINING_OVER))
print("frame: %d triangles (k1 %d + lining %d); cockpit: %d" % (is_frame.sum(), (kind == "k1").sum(), (k0 & (ymax > LINING_OVER)).sum(), (~is_frame).sum()))
fv = {tuple(np.round(new.V[i], 3) + 0.0) for f in new.F[is_frame] for i in f}
rv = {tuple(np.round(new.V[i], 3) + 0.0) for f in new.F[~is_frame] for i in f}
shared = fv & rv
print("corner positions shared by the frame and the cockpit: %d%s" % (len(shared), "" if not shared else " (y %.2f .. %.2f)" % (min(p[1] for p in shared), max(p[1] for p in shared))))

os.makedirs(OUT, exist_ok=True)
for name, mask, title in (("Frame", is_frame, "Solo canopy frame with its lining (second split; improve\\Solo\\tools\\resplit_frame.py)"),
                          ("Interior", ~is_frame, "Solo cockpit without the canopy frame (second split; improve\\Solo\\tools\\resplit_frame.py)")):
    m = M.Mesh(new.V, new.N, new.C, new.F[mask], name)
    m.compact()
    print(name, m.write(os.path.join(OUT, name + ".obj"), title))

TOL = 1e-4


def tris(path):
    m = M.Mesh.read(path)
    return [(m.V[f], np.round(m.C[f] * 255)) for f in m.F]


def match(whole, parts):
    grid = collections.defaultdict(list)
    for j, (P, _) in enumerate(parts):
        grid[tuple(np.floor(P.mean(0) / 0.05).astype(int))].append(j)
    used, worst, missing = set(), 0.0, 0
    for P, C in whole:
        g = np.floor(P.mean(0) / 0.05).astype(int)
        hit = None
        for d in itertools.product((-1, 0, 1), repeat=3):
            for j in grid.get(tuple(g + d), ()):
                if j in used:
                    continue
                Q, D = parts[j]
                for perm in itertools.permutations(range(3)):
                    e = float(np.abs(P - Q[list(perm)]).max())
                    if e < TOL and (C == D[list(perm)]).all():
                        hit = (j, e)
                        break
                if hit:
                    break
            if hit:
                break
        if hit:
            used.add(hit[0])
            worst = max(worst, hit[1])
        else:
            missing += 1
    return missing, len(parts) - len(used), worst


whole = tris(os.path.join(UP, "Solo2", "Interior.obj"))
parts = tris(os.path.join(OUT, "Frame.obj")) + tris(os.path.join(OUT, "Interior.obj"))
missing, extra, worst = match(whole, parts)
print("proof: Solo2/Interior %d triangles; Frame + Interior %d; unmatched %d, left over %d, the largest corner difference %.6f"
      % (len(whole), len(parts), missing, extra, worst))
assert missing == 0 and extra == 0

# ---- the driver's view, before and after (a plain ray picture; not the game's renderer)
LOOK = {"Paint": (185, 191, 202), "Trim": (34, 36, 42), "Accent": (60, 235, 245), "HeadLamp": (240, 240, 240), "TailLamp": (230, 40, 40)}
scene = []          # (triangles, colour or None = the mesh's own vertex colour, tag)
for role, col in LOOK.items():
    m = M.Mesh.read(os.path.join(UP, "Solo", role + ".obj"))
    scene.append((m.V[m.F], np.tile(np.array(col, float), (len(m.F), 1)), np.full(len(m.F), 0)))
fm, im = M.Mesh.read(os.path.join(OUT, "Frame.obj")), M.Mesh.read(os.path.join(OUT, "Interior.obj"))
scene.append((im.V[im.F], im.C[im.F].mean(1) * 255, np.full(len(im.F), 0)))
scene.append((fm.V[fm.F], fm.C[fm.F].mean(1) * 255, np.full(len(fm.F), 1)))
TR = np.concatenate([s[0] for s in scene])
COL = np.concatenate([s[1] for s in scene])
TAG = np.concatenate([s[2] for s in scene])
NRM = np.cross(TR[:, 1] - TR[:, 0], TR[:, 2] - TR[:, 0])
NRM /= np.maximum(np.linalg.norm(NRM, axis=1), 1e-12)[:, None]
SUN = np.array((0.35, 0.8, -0.45))
SUN /= np.linalg.norm(SUN)


def picture(hide_frame, W=384, H=216, pitch=-5.0):
    keep = (TAG == 0) if hide_frame else np.ones(len(TR), bool)
    A, B, C = TR[keep][:, 0], TR[keep][:, 1], TR[keep][:, 2]
    col, nrm = COL[keep], NRM[keep]
    e1, e2 = B - A, C - A
    tv = EYE - A
    qv = np.cross(tv, e1)
    tx = math.tan(math.radians(100.0) / 2)
    ty = tx * 9 / 16
    p = math.radians(pitch)
    fwd = np.array((0.0, math.sin(p), -math.cos(p)))
    right = np.array((1.0, 0.0, 0.0))
    up = np.cross(right, fwd)
    img = np.zeros((H, W, 3), np.uint8)
    for j in range(H):
        for i in range(W):
            d = fwd + right * ((i + 0.5) / W * 2 - 1) * tx + up * (1 - (j + 0.5) / H * 2) * ty
            d /= np.linalg.norm(d)
            pv = np.cross(d, e2)
            det = (e1 * pv).sum(1)
            ok = np.abs(det) > 1e-12
            inv = np.where(ok, 1.0 / np.where(ok, det, 1.0), 0.0)
            u = (tv * pv).sum(1) * inv
            v = (qv * d).sum(1) * inv
            t = (e2 * qv).sum(1) * inv
            good = ok & (u >= 0) & (v >= 0) & (u + v <= 1) & (t > 1e-4)
            if good.any():
                k = np.argmin(np.where(good, t, np.inf))
                shade = 0.45 + 0.55 * abs(float(nrm[k] @ SUN))
                img[j, i] = np.clip(col[k] * shade, 0, 255)
            elif d[1] > 0:
                img[j, i] = (150, 200, 240)
            else:
                # the ground plane y = 0: a grey road with a centre line
                tg = -EYE[1] / d[1]
                gx = EYE[0] + d[0] * tg
                img[j, i] = (235, 225, 150) if abs(gx) < 0.25 and int((EYE[2] + d[2] * tg) / 6) % 2 == 0 else ((84, 86, 92) if abs(gx) < 12 else (120, 104, 70))
    return Image.fromarray(img).resize((W * 3, H * 3), Image.LANCZOS)


before, after = picture(False), picture(True)
try:
    font = ImageFont.truetype("arialbd.ttf", 24)
except Exception:
    font = ImageFont.load_default()
BAR = 40
sheet = Image.new("RGB", (before.width * 2 + 10, before.height + BAR), (18, 19, 24))
dr = ImageDraw.Draw(sheet)
dr.text((8, 6), "NOW: canopy frame shown", fill=(255, 255, 255), font=font)
dr.text((before.width + 18, 6), "SECOND SPLIT: canopy frame hidden in first person", fill=(255, 255, 255), font=font)
sheet.paste(before, (0, BAR))
sheet.paste(after, (before.width + 10, BAR))
dst = os.path.join(HERE, "..", "renders", "hidebars_before_after.png")
sheet.save(dst)
print("picture", os.path.abspath(dst), sheet.size)
