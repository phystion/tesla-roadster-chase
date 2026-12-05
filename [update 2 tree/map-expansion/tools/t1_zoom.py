# Contract T1 (plan only): a working close look at one area from the dump: every chain (width to scale, its name, its
# heights), the districts' blocks / walls / buildings where the layout has them, the obstacles' boxes, quest spots, banks,
# stores and activities; a 100-stud grid. Not the deliverable. Read only.
#   python -I tools/t1_zoom.py <out.png> x0 z0 x1 z1 [px_width] [extra.json]
import json, os, sys, math, csv
from PIL import Image, ImageDraw, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
MX = os.path.dirname(HERE)
W = json.load(open(os.path.join(HERE, "t1_data", "world.json")))
out = sys.argv[1]
bx0, bz0, bx1, bz1 = [float(v) for v in sys.argv[2:6]]
PXW = int(sys.argv[6]) if len(sys.argv) > 6 else 2000
EXTRA = json.load(open(sys.argv[7])) if len(sys.argv) > 7 else None
S = (bx1 - bx0) / PXW
PXH = int((bz1 - bz0) / S)


def P(x, z):
    return ((x - bx0) / S, (z - bz0) / S)


def font(n, bold=False):
    for f in (("arialbd.ttf" if bold else "arial.ttf"), "DejaVuSans.ttf"):
        try:
            return ImageFont.truetype(f, n)
        except Exception:
            pass
    return ImageFont.load_default()


img = Image.new("RGB", (PXW, PXH), (232, 232, 222))
d = ImageDraw.Draw(img)
f = font(11)
fs = font(9)
step = 100 if (bx1 - bx0) <= 4000 else 500
for gx in range(int(math.ceil(bx0 / step)) * step, int(bx1) + 1, step):
    q = P(gx, bz0)
    d.line([q, (q[0], PXH)], fill=(214, 214, 230) if gx % (step * 5) else (180, 180, 210), width=1)
    if gx % (step * 5) == 0:
        d.text((q[0] + 2, 2), str(gx), fill=(90, 90, 140), font=f)
for gz in range(int(math.ceil(bz0 / step)) * step, int(bz1) + 1, step):
    q = P(bx0, gz)
    d.line([q, (PXW, q[1])], fill=(214, 214, 230) if gz % (step * 5) else (180, 180, 210), width=1)
    if gz % (step * 5) == 0:
        d.text((2, q[1] + 2), str(gz), fill=(90, 90, 140), font=f)
# district blocks / walls / buildings
for r, R in W["regions"].items():
    for key in ("Z1b", "Z2b", "Z3b", "Z4b"):
        Z = R.get(key)
        if not isinstance(Z, dict):
            continue
        for b in Z.get("blocks", []):
            if not isinstance(b, dict):
                continue
            lot = b.get("lot") or []
            if lot and isinstance(lot[0], (int, float)):
                pts = [P(lot[i], lot[i + 1]) for i in range(0, len(lot) - 1, 2)]
                if len(pts) >= 3:
                    lv = b.get("level") or 0
                    c = (200, 220, 200) if lv == 0 else ((230, 210, 170) if lv > 0 else (180, 200, 230))
                    d.polygon(pts, fill=c, outline=(160, 160, 160))
                    cx = sum(p[0] for p in pts) / len(pts)
                    cy = sum(p[1] for p in pts) / len(pts)
                    d.text((cx - 10, cy - 5), "%s %s" % (b.get("id"), lv), fill=(80, 80, 80), font=fs)
        for w in Z.get("walls", []):
            if isinstance(w, list) and len(w) >= 5 and isinstance(w[1], (int, float)) and isinstance(w[3], (int, float)):
                if key == "Z3b":
                    d.line([P(w[0], w[2]), P(w[3], w[5])], fill=(120, 90, 60), width=2)
                else:
                    d.line([P(w[1], w[2]), P(w[3], w[4])], fill=(120, 90, 60), width=2)
        for bd in Z.get("buildings", []):
            if isinstance(bd, dict) and "cx" in bd:
                x, z, wd, dp = bd["cx"], bd["cz"], bd.get("w", 20), bd.get("d", 20)
                q0, q1 = P(x - wd / 2, z - dp / 2), P(x + wd / 2, z + dp / 2)
                d.rectangle([min(q0[0], q1[0]), min(q0[1], q1[1]), max(q0[0], q1[0]), max(q0[1], q1[1])], outline=(110, 110, 160))
                continue
            if isinstance(bd, list) and len(bd) >= 9 and isinstance(bd[3], (int, float)):
                x, z, dx, dz, wd, dp = bd[3], bd[4], bd[5], bd[6], bd[7], bd[8]
                # front direction (dx, dz); w across, d along
                rx, rz = -dz, dx
                cs = []
                for sa, sb in ((1, 1), (1, -1), (-1, -1), (-1, 1)):
                    cs.append(P(x + rx * wd / 2 * sa + dx * dp / 2 * sb, z + rz * wd / 2 * sa + dz * dp / 2 * sb))
                d.polygon(cs, outline=(110, 110, 160))
# chains
for r, R in W["regions"].items():
    for ch in R["chains"]:
        pts = ch["pts"]
        xs = [p[0] for p in pts]
        zs = [p[2] for p in pts]
        if max(xs) < bx0 - 200 or min(xs) > bx1 + 200 or max(zs) < bz0 - 200 or min(zs) > bz1 + 200:
            continue
        col = (150, 150, 150) if not ch.get("raised") else (210, 100, 100)
        if ch["kind"] == "highway":
            col = (110, 110, 110) if not ch.get("raised") else (190, 70, 70)
        d.line([P(p[0], p[2]) for p in pts], fill=col, width=max(1, int(ch["width"] / S)))
        d.line([P(p[0], p[2]) for p in pts], fill=(250, 250, 250), width=1)
        mid = pts[len(pts) // 2]
        ys = [p[1] for p in pts]
        q = P(mid[0], mid[2])
        lab = ch["name"] + (" y%.0f..%.0f" % (min(ys), max(ys)) if max(ys) - min(ys) > 0.5 or abs(ys[0]) > 0.5 else "")
        d.text((q[0] + 3, q[1] + 3), lab, fill=(40, 40, 40), font=fs)
# obstacles
with open(os.path.join(MX, "reports", "X_obstacles_from_studio.csv"), newline="") as fh:
    for row in csv.DictReader(fh):
        x, z = float(row["centre_x"]), float(row["centre_z"])
        sx, sz = float(row["box_size_x"]), float(row["box_size_z"])
        a = math.radians(float(row["yaw_deg"]))
        ca, sa = math.cos(a), math.sin(a)
        cs = []
        for ux, uz in ((1, 1), (1, -1), (-1, -1), (-1, 1)):
            lx, lz = ux * sx / 2, uz * sz / 2
            cs.append(P(x + lx * ca + lz * sa, z - lx * sa + lz * ca))
        col = {"Bank": (200, 30, 30), "Store": (200, 30, 150)}.get(row["kind"], (120, 60, 160))
        d.polygon(cs, outline=col)
        q = P(x, z)
        d.text((q[0] + 3, q[1] + 2), row["kind"] + ":" + row["name"], fill=col, font=f)
# quest spots and course points
M = W["places"]["missions"]
for name, s in (M.get("Spots") or {}).items():
    cf = s.get("cf") if isinstance(s, dict) else None
    if isinstance(cf, dict) and "cf" in cf:
        q = P(cf["cf"][0], cf["cf"][2])
        d.ellipse([q[0] - 5, q[1] - 5, q[0] + 5, q[1] + 5], fill=(230, 120, 0))
        d.ellipse([q[0] - 60 / S, q[1] - 60 / S, q[0] + 60 / S, q[1] + 60 / S], outline=(230, 120, 0))
        d.text((q[0] + 6, q[1] - 6), name, fill=(160, 80, 0), font=f)
for name, c in (M.get("Courses") or {}).items():
    for p in c.get("points") or []:
        if isinstance(p, list):
            q = P(p[0], p[2])
            d.ellipse([q[0] - 3, q[1] - 3, q[0] + 3, q[1] + 3], outline=(220, 160, 0))
for a in W["places"].get("activities") or []:
    rt = a.get("route") or []
    if rt:
        d.line([P(p[0], p[2]) for p in rt], fill=(0, 160, 160), width=2)
    st = a.get("start")
    if isinstance(st, dict) and "p" in st:
        q = P(st["p"][0], st["p"][2])
        d.rectangle([q[0] - 4, q[1] - 4, q[0] + 4, q[1] + 4], fill=(0, 150, 150))
        d.text((q[0] + 5, q[1] + 2), a.get("id", ""), fill=(0, 110, 110), font=f)
for p in W["regions"]["rural"].get("places", []):
    q = P(p["front"][0], p["front"][2])
    d.rectangle([q[0] - 3, q[1] - 3, q[0] + 3, q[1] + 3], fill=(110, 100, 60))
    d.text((q[0] + 4, q[1] - 10), p["id"], fill=(110, 100, 60), font=f)
# extra: candidate lines { "lines": [ { "pts": [[x,y,z],...], "w": n, "col": [r,g,b], "name": s } ] }
if EXTRA:
    for ln in EXTRA.get("lines", []):
        pts = [P(p[0], p[2]) for p in ln["pts"]]
        d.line(pts, fill=tuple(ln.get("col", [220, 0, 0])), width=max(2, int(ln.get("w", 30) / S)))
        if ln.get("name"):
            d.text((pts[0][0] + 4, pts[0][1] - 14), ln["name"], fill=tuple(ln.get("col", [220, 0, 0])), font=font(13, True))
img.save(out)
print("written", out, PXW, PXH, "studs/px", round(S, 3))
