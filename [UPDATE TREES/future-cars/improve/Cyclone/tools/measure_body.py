"""Measure the uploaded Cyclone body against the game's seats: why the cabin view failed.

blender --background --python measure_body.py
Writes ..\\measure\\body.json and prints a summary. Everything in the game frame.
"""
import json
import math
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import cyc  # noqa: E402

OUT = os.path.join(cyc.CAR, "measure")
os.makedirs(OUT, exist_ok=True)

roles = cyc.load_roles()
bv = cyc.role_bvhs({r: m for r, m in roles.items() if r in cyc.BODY_ROLES})
shell = {r: bv[r] for r in ("Paint", "Trim", "Glass")}
res = {}

# ---------------------------------------------------------------- 1. the glass islands
V, N, F, C, centre, size = roles["Glass"]
tn, ta = cyc.tri_normals(V, F)
gl = []
for k, tris in enumerate(cyc.islands(V, F)):
    pts = V[F[tris]].reshape(-1, 3)
    area = float(ta[tris].sum())
    n = (tn[tris] * ta[tris, None]).sum(0)
    n /= max(np.linalg.norm(n), 1e-9)
    gl.append({"tris": int(len(tris)), "area": round(area, 3), "normal": np.round(n, 3).tolist(),
               "lo": np.round(pts.min(0), 3).tolist(), "hi": np.round(pts.max(0), 3).tolist()})
gl.sort(key=lambda g: -g["area"])
res["glass_islands"] = gl

# every role's box
res["boxes"] = {r: {"lo": np.round(m[0].min(0), 3).tolist(), "hi": np.round(m[0].max(0), 3).tolist(), "tris": int(len(m[2]))}
                for r, m in roles.items()}

# ---------------------------------------------------------------- 2. profiles along z: the top skin from above, the skin from inside
prof = {}
for x in (-1.85, -1.30, -0.75, 0.0, 0.75, 1.30, 1.85):
    rows = []
    for z in np.arange(-6.0, 6.01, 0.1):
        top = cyc.first_hit(shell, (x, 12.0, z), (0, -1, 0))
        up = cyc.first_hit(shell, (x, 2.0, z), (0, 1, 0))
        rows.append({"z": round(float(z), 2),
                     "top_y": round(float(top[2][1]), 3) if top else None, "top_role": top[1] if top else None,
                     "from_inside_up_y": round(float(up[2][1]), 3) if up else None, "up_role": up[1] if up else None})
    prof["%.2f" % x] = rows
res["profiles"] = prof

# ---------------------------------------------------------------- 3. cross-sections: outer and inner half widths per height
secs = {}
for z in (-2.0, -1.5, -1.0, -0.5, -0.36, 0.0, 0.3, 0.6, 1.05, 1.3, 1.6, 2.0, 2.5):
    rows = []
    for y in np.arange(0.4, 4.01, 0.05):
        row = {"y": round(float(y), 2)}
        for side, sx in (("L", -1), ("R", 1)):
            o = cyc.first_hit(shell, (sx * 12.0, y, z), (-sx, 0, 0))
            i = cyc.first_hit(shell, (0.0, y, z), (sx, 0, 0))
            row["out" + side] = (round(float(o[2][0]), 3), o[1]) if o else None
            row["in" + side] = (round(float(i[2][0]), 3), i[1]) if i else None
        rows.append(row)
    secs["%.2f" % z] = rows
res["sections"] = secs

# ---------------------------------------------------------------- 4. the seated driver's head and shoulders against the shell
def under_roof(x, z):
    h = cyc.first_hit(shell, (x, 2.2, z), (0, 1, 0))
    return (float(h[2][1]), h[1]) if h else (None, None)


fit = {}
for sx, name in ((-1, "driver"), (1, "passenger")):
    B = cyc.dummy_boxes(sx)
    c, A, h = B["head"]
    # the roof over the head's top (a grid over the head box's top face)
    grid = []
    for dx in np.linspace(-h[0], h[0], 12):
        for dz in np.linspace(-h[2], h[2], 12):
            x, z = c[0] + dx, c[2] + dz
            ry, rr = under_roof(x, z)
            grid.append((x, z, ry, rr))
    roofs = [g[2] for g in grid if g[2] is not None]
    no_roof = [g for g in grid if g[2] is None]
    least = min(roofs) if roofs else None
    # the side: at the head's height, how far out does the skin stand at the head's outer edge (x = sx*(1.30+0.55))
    side = []
    for y in np.linspace(c[1] - h[1], c[1] + h[1], 12):
        for z in np.linspace(c[2] - h[2], c[2] + h[2], 8):
            o = cyc.first_hit(shell, (sx * 1.30, y, z), (sx, 0, 0))
            side.append((y, z, float(o[2][0]) if o else None, o[1] if o else None))
    sides = [abs(s[2]) for s in side if s[2] is not None]
    # head points outside the shell: a point is inside when the shell is met straight up AND straight out to its side
    pts = cyc.box_points(c, A, h, 0.08)
    outside_up = outside_side = 0
    worst_up = 0.0
    for p in pts:
        u = cyc.first_hit(shell, p, (0, 1, 0))
        s = cyc.first_hit(shell, p, (sx, 0, 0))
        if u is None:
            outside_up += 1
            # how far over the skin: the skin's top straight under this point
            d = cyc.first_hit(shell, (p[0], 12.0, p[2]), (0, -1, 0))
            if d is not None:
                worst_up = max(worst_up, float(p[1] - d[2][1]))
        if s is None:
            outside_side += 1
    # shoulders: the torso box's top 0.8 (as Solara's seat_fit)
    tc, tA, th = B["torso"]
    sh_c = np.asarray(tc) + cyc.TORSO_U * 0.55
    spts = cyc.box_points(sh_c, tA, (th[0], 0.40, th[2]), 0.08)
    sh_out = 0
    for p in spts:
        s = cyc.first_hit(shell, p, (sx, 0, 0))
        u = cyc.first_hit(shell, p, (0, 1, 0))
        if s is None or u is None:
            sh_out += 1
    fit[name] = {
        "head_box": {"x": [round(c[0] - h[0], 2), round(c[0] + h[0], 2)], "y": [round(c[1] - h[1], 2), round(c[1] + h[1], 2)],
                     "z": [round(c[2] - h[2], 2), round(c[2] + h[2], 2)]},
        "roof_from_inside_over_head_least_y": round(least, 3) if least is not None else None,
        "roof_over_head_top_grid_points_without_roof": len(no_roof),
        "roof_over_head_top_grid_points": len(grid),
        "roof_over_head_by_point": [(round(g[0], 2), round(g[1], 2), None if g[2] is None else round(g[2], 3), g[3]) for g in grid],
        "side_skin_at_head_least_abs_x": round(min(sides), 3) if sides else None,
        "side_skin_at_head": [(round(s[0], 2), round(s[1], 2), None if s[2] is None else round(s[2], 3), s[3]) for s in side],
        "head_points": int(len(pts)), "head_points_with_no_shell_above": int(outside_up),
        "head_points_with_no_shell_to_the_side": int(outside_side),
        "head_pokes_over_the_skin_by": round(worst_up, 3),
        "shoulder_points": int(len(spts)), "shoulder_points_outside": int(sh_out),
    }
res["seat_fit"] = fit

# ---------------------------------------------------------------- 5. the old cabin eye and today's eye
eyes = {}
for name, e in (("first_cabin_eye_11_21", cyc.ROW_EYE_FIRST), ("row_eye_now_bonnet", cyc.ROW_EYE_NOW)):
    up = cyc.first_hit(shell, e, (0, 1, 0))
    near = min(t.find_nearest(__import__("mathutils").Vector(e))[3] for t in shell.values())
    eyes[name] = {"eye": e.tolist(), "skin_straight_up_y": round(float(up[2][1]), 3) if up else None,
                  "gap_up": round(float(up[2][1] - e[1]), 3) if up else None, "nearest_surface": round(float(near), 3)}
res["eyes"] = eyes

with open(os.path.join(OUT, "body.json"), "w") as f:
    json.dump(res, f, indent=1)

# ---------------------------------------------------------------- summary
print("== boxes")
for r, b in res["boxes"].items():
    print("  %-9s tris %5d lo %s hi %s" % (r, b["tris"], b["lo"], b["hi"]))
print("== glass islands (largest first)")
for g in gl:
    print("  tris %3d area %6.3f n %s lo %s hi %s" % (g["tris"], g["area"], g["normal"], g["lo"], g["hi"]))
print("== profile x=-1.30 (driver's head line) and x=0")
for x in ("-1.30", "0.00", "-1.85", "-0.75"):
    print(" x", x)
    for r in prof[x]:
        if -3.0 <= r["z"] <= 3.6 and abs((r["z"] * 10) % 5) < 1e-6:
            print("   z %5.2f top %s (%s) inside-up %s (%s)" % (r["z"], r["top_y"], r["top_role"], r["from_inside_up_y"], r["up_role"]))
print("== seat fit")
for k, v in fit.items():
    print(" ", k, {kk: vv for kk, vv in v.items() if not isinstance(vv, list)})
print("== eyes", json.dumps(eyes))
for z in ("0.60", "1.05", "-0.36", "-1.00"):
    print("== section z", z, "(y: outL inL | inR outR)")
    for r in secs[z]:
        if abs((r["y"] * 100) % 20) < 1e-6 or r["y"] > 2.6:
            print("   y %.2f  %s %s | %s %s" % (r["y"], r["outL"], r["inL"], r["inR"], r["outR"]))
