"""Checks and proofs for the Cyclone cabin (run after model.py), and the centre screen's place.

blender --background --factory-startup --python checks.py [-- --fast]
Writes ..\\export\\checks.json and the screen into ..\\export\\row.json. Fails loudly (exit code 1) on a broken rule.
Rays are traced as Roblox draws (vis.trace: one-sided faces, back faces passed), the glass hidden in first person.
"""
import hashlib
import json
import math
import os
import sys

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import cyc  # noqa: E402
import geom as G  # noqa: E402
import vis  # noqa: E402
from mathutils import Vector  # noqa: E402

args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
FAST = "--fast" in args
EXP = os.path.abspath(os.environ.get("CYC_EXPORT_DIR", cyc.EXPORT))     # variant B: ...\export_B
IS_B = os.path.exists(os.path.join(EXP, "GlassRoof.obj"))
ROWP = os.path.join(EXP, "row.json")
row = json.load(open(ROWP))
EYE = np.array(row["eye"], float)
EYEP = np.array(row["eyePassenger"], float)
HUB = np.array(row["yoke"]["at"], float)
TILT = math.radians(row["yoke"]["tilt"])
AXIS = np.array((0.0, -math.sin(TILT), -math.cos(TILT)))        # from the hub into the dash
YUP = np.array((0.0, math.cos(TILT), -math.sin(TILT)))          # the yoke's own up
OUT = {}
FAILS = []


def plain(o):
    if isinstance(o, (np.integer,)):
        return int(o)
    if isinstance(o, (np.floating,)):
        return float(o)
    if isinstance(o, (np.bool_,)):
        return bool(o)
    if isinstance(o, np.ndarray):
        return o.tolist()
    return str(o)


def check(name, ok, value):
    value = json.loads(json.dumps(value, default=plain))
    OUT[name] = {"ok": bool(ok), "value": value}
    if not ok:
        FAILS.append(name)
    print("[check] %-58s %s  %s" % (name, "ok  " if ok else "FAIL", json.dumps(value)[:420]), flush=True)


def sha(p):
    with open(p, "rb") as f:
        return hashlib.sha256(f.read()).hexdigest()


up = cyc.load_roles(cyc.UPLOAD)
ex = cyc.load_roles(EXP, roles=cyc.ALL_ROLES + ("Interior", "CabinTrim", "GlassRoof"))
GLASS = ("GlassOuter", "GlassRoof") if IS_B else ("GlassOuter",)

# ---------------------------------------------------------------- A. the exterior
unchanged = ("Trim", "HeadLamp", "TailLamp", "Rim", "Tyre") if IS_B else ("Paint", "Trim", "HeadLamp", "TailLamp", "Rim", "Tyre")
same = {r: sha(os.path.join(EXP, r + ".obj")) == sha(os.path.join(cyc.UPLOAD, r + ".obj")) for r in unchanged}
check("A1 unchanged meshes byte-identical to upload\\Cyclone", all(same.values()), same)
IS_C = row.get("variant") == "C"                                 # variant C: B with Interior faces moved to CabinTrim
if IS_B and not IS_C:
    sameA = {r: sha(os.path.join(EXP, r + ".obj")) == sha(os.path.join(cyc.EXPORT, r + ".obj")) for r in ("Glass", "Interior")}
    check("A1b variant B's Glass and Interior byte-identical to variant A's", all(sameA.values()), sameA)
if IS_C:
    EXPB = os.path.join(cyc.CAR, "export_B")
    sameB = {r: sha(os.path.join(EXP, r + ".obj")) == sha(os.path.join(EXPB, r + ".obj"))
             for r in ("Paint", "GlassRoof", "Glass", "Trim", "HeadLamp", "TailLamp", "Rim", "Tyre")}
    sameB["roof_split.json"] = sha(os.path.join(EXP, "roof_split.json")) == sha(os.path.join(EXPB, "roof_split.json"))

    def cabin_tris(folder):
        """Every Interior and CabinTrim triangle of a folder: (role, corners 3x3, normals 3x3)."""
        out = []
        for r in ("Interior", "CabinTrim"):
            V, N, F = cyc.read_obj(os.path.join(folder, r + ".obj"))[:3]
            for tri in F:
                out.append((r, V[tri], N[tri]))
        return out
    tb, tc = cabin_tris(EXPB), cabin_tris(EXP)
    cb = np.array([t[1].mean(0) for t in tb])
    used_b, pairs, unmatched, worst = set(), {}, 0, 0.0
    for r, P, Nn in tc:
        near = np.nonzero(np.linalg.norm(cb - P.mean(0), axis=1) < 1e-4)[0]
        hit = None
        for k in near:
            if k in used_b:
                continue
            dp = float(np.abs(tb[k][1] - P).max())
            dn = float(np.abs(tb[k][2] - Nn).max())
            if dp <= 1.1e-5 and dn <= 2e-4:
                hit = k
                worst = max(worst, dp)
                break
        if hit is None:
            unmatched += 1
            continue
        used_b.add(hit)
        key = tb[hit][0] + " -> " + r
        pairs[key] = pairs.get(key, 0) + 1
    other = unmatched + (len(tb) - len(used_b)) + sum(v for k, v in pairs.items() if k not in
                                                      ("Interior -> Interior", "CabinTrim -> CabinTrim", "Interior -> CabinTrim"))
    check("A1c variant C: every mesh but Interior / CabinTrim byte-identical to variant B's; those two hold B's triangles "
          "(corners within 1.1e-5, normals), only moved from Interior to CabinTrim",
          all(sameB.values()) and other == 0 and len(tb) == len(tc),
          {"same_as_B": sameB, "cabin_triangles_B": len(tb), "cabin_triangles_C": len(tc), "pairs": pairs,
           "worst_corner_shift": worst, "unmatched_or_other": other})
# the glass: every exported triangle is one of the uploaded triangles (same corners, same normals)
uV, uN, uF = up["Glass"][0], up["Glass"][1], up["Glass"][2]
eV, eN, eF = ex["Glass"][0], ex["Glass"][1], ex["Glass"][2]


ut = cyc.bvh_of([(uV, uF)])
worst_pos, worst_n, unmatched = 0.0, 0.0, 0
ucen = uV[uF].mean(1)
for tri in eF:
    c = eV[tri].mean(0)
    k = int(np.argmin(np.linalg.norm(ucen - c, axis=1)))
    dpos = max(min(np.linalg.norm(uV[uF[k]] - eV[i], axis=1)) for i in tri)
    dn = max(min(np.linalg.norm(uN[uF[k]] - eN[i], axis=1)) for i in tri)
    worst_pos, worst_n = max(worst_pos, dpos), max(worst_n, dn)
    unmatched += dpos > 5e-5 or dn > 2e-4
check("A2 every new glass triangle is an uploaded one (same corners within 5e-5, same normals)", unmatched == 0,
      {"exported": len(eF), "uploaded": len(uF), "unmatched": unmatched, "worst_corner": round(worst_pos, 7), "worst_normal": round(worst_n, 6)})

if IS_B:
    # A5 .. A7: variant B's Paint and GlassRoof are today's Paint surface, cut: no corner moved off its parent triangle
    split_ = json.load(open(os.path.join(EXP, "roof_split.json")))
    pV, pN, pF = up["Paint"][0], up["Paint"][1], up["Paint"][2]

    def on_parent(P, Nn, parent):
        """Worst distance of corners P from the parent triangle (plane distance + outside its edges) and worst normal error
        against the parent's barycentric normal."""
        A, B, C = pV[pF[parent]]
        nA, nB, nC = pN[pF[parent]]
        e1, e2 = B - A, C - A
        nrm = np.cross(e1, e2)
        area2 = np.linalg.norm(nrm)
        nrm = nrm / area2
        worst_d, worst_n = 0.0, 0.0
        for p, q in zip(P, Nn):
            dpl = abs(float((p - A) @ nrm))
            # barycentric
            v0, v1, v2 = e1, e2, p - A
            d00, d01, d11, d20, d21 = v0 @ v0, v0 @ v1, v1 @ v1, v2 @ v0, v2 @ v1
            den = d00 * d11 - d01 * d01
            v = (d11 * d20 - d01 * d21) / den
            w = (d00 * d21 - d01 * d20) / den
            u = 1 - v - w
            outside = max(0.0, -min(u, v, w)) * math.sqrt(area2)
            worst_d = max(worst_d, dpl + outside)
            ni = u * nA + v * nB + w * nC
            ni = ni / max(np.linalg.norm(ni), 1e-12)
            worst_n = max(worst_n, float(np.linalg.norm(ni - q / max(np.linalg.norm(q), 1e-12))))
        return worst_d, worst_n

    bV, bN, bF = ex["Paint"][0], ex["Paint"][1], ex["Paint"][2]
    whole = set(split_["whole"])
    wd = wn = 0.0
    n_whole = n_piece = 0
    for t, par in enumerate(split_["paint_parent"]):
        d_, n_ = on_parent(bV[bF[t]], bN[bF[t]], par)
        wd, wn = max(wd, d_), max(wn, n_)
        if par in whole:
            n_whole += 1
    n_piece = len(split_["paint_parent"]) - n_whole
    check("A5 variant B's Paint: every triangle an uploaded one or a piece of one (corners on it, its normals)",
          wd < 2e-4 and wn < 3e-3 and len(split_["paint_parent"]) == len(bF),
          {"triangles": int(len(bF)), "whole_uploaded": n_whole, "pieces": n_piece, "worst_corner_off_parent": round(wd, 6),
           "worst_normal_error": round(wn, 5)})
    rV, rN, rF = ex["GlassRoof"][0], ex["GlassRoof"][1], ex["GlassRoof"][2]
    pn_up, _ = G.tri_normals(pV, pF)
    import roof as RF
    blk_today = cyc.bvh_of([(up[r][0], up[r][2]) for r in cyc.BODY_ROLES])

    def gets_out(p, n, d):
        return all(blk_today.ray_cast(Vector(p + n * off), Vector(d), 60.0)[0] is None for off in (0.001, 0.003))

    def seen_from_outside(P, n):
        """A piece (3 corners) is part of today's outside surface when a ray from a point on it, within 55 degrees of its
        normal and not looking down more than 0.45, gets 60 studs out past today's whole body (from two starts 0.001 and
        0.003 off the face: model.py's test)."""
        for p in RF.sample_points(P):
            for d in RF.hemisphere_dirs(n):
                if gets_out(p, n, d):
                    return True
        return False

    wd = wn = 0.0
    seen_par = {}
    wit = split_.get("glass_witness", {})
    for t, par in enumerate(split_["glass_parent"]):
        d_, n_ = on_parent(rV[rF[t]], rN[rF[t]], par)
        wd, wn = max(wd, d_), max(wn, n_)
        if par in seen_par:
            continue
        # the model's witness ray for this face: its point on the face, its direction in the face's own half of the sky
        # (within the test's cone), and it gets 60 studs out past today's whole body
        ok = False
        if str(par) in wit:
            p, dv = np.array(wit[str(par)][0]), np.array(wit[str(par)][1])
            nn = pn_up[par]
            on_face, _ = on_parent(p[None, :], nn[None, :], par)
            ok = on_face < 1e-4 and dv @ nn >= math.cos(math.radians(55.0)) - 1e-6 and dv[1] > -0.45 and gets_out(p, nn, dv)
        seen_par[par] = ok or seen_from_outside(rV[rF[t]], pn_up[par])
    unseen = [p for p, s in seen_par.items() if not s]
    check("A6 variant B's GlassRoof: every triangle a piece of today's outside roof surface (corners on it, its normals; its "
          "face seen from outside)", wd < 2e-4 and wn < 3e-3 and not unseen and len(split_["glass_parent"]) == len(rF),
          {"triangles": int(len(rF)), "faces": len(seen_par), "faces_not_seen_from_outside": unseen[:8],
           "faces_looking_up": int(sum(pn_up[p][1] > 0.2 for p in seen_par)), "worst_corner_off_parent": round(wd, 6),
           "worst_normal_error": round(wn, 5)})

    # A7: per cut parent, the pieces' areas add up to the parent's; for the roof's skin the paint and glass pieces alone
    def tri_area(P):
        return float(np.linalg.norm(np.cross(P[1] - P[0], P[2] - P[0])) / 2)
    acc = {}
    for t, par in enumerate(split_["paint_parent"]):
        if par not in whole:
            acc.setdefault(par, [0.0, 0.0, 0.0])[0] += tri_area(bV[bF[t]])
    for t, par in enumerate(split_["glass_parent"]):
        acc.setdefault(par, [0.0, 0.0, 0.0])[1] += tri_area(rV[rF[t]])
    for P, par in split_["dropped"]:
        acc.setdefault(par, [0.0, 0.0, 0.0])[2] += tri_area(np.array(P))
    worst_rel, worst_skin = 0.0, 0.0
    for par, (a_p, a_g, a_d) in acc.items():
        A0 = tri_area(pV[pF[par]])
        worst_rel = max(worst_rel, abs(a_p + a_g + a_d - A0) / A0)
        if a_g > 0 and a_d == 0:                    # a skin face: its paint and glass pieces alone make it whole
            worst_skin = max(worst_skin, abs(a_p + a_g - A0) / A0)
    dropped_seen = [par for P, par in split_["dropped"] if seen_from_outside(np.array(P), pn_up[par])]
    DROPPED = set(int(par) for P, par in split_["dropped"])
    DROPPED_PIECES = {}
    for P, par in split_["dropped"]:
        DROPPED_PIECES.setdefault(int(par), []).append(np.array(P))

    def in_dropped(par, p, tol=2e-4):
        """Is point p (on face par) inside one of that face's dropped pieces?"""
        for A, B, C in DROPPED_PIECES.get(par, []):
            v0, v1, v2 = B - A, C - A, p - A
            d00, d01, d11, d20, d21 = v0 @ v0, v0 @ v1, v1 @ v1, v2 @ v0, v2 @ v1
            den = d00 * d11 - d01 * d01
            if abs(den) < 1e-18:
                continue
            v = (d11 * d20 - d01 * d21) / den
            w = (d00 * d21 - d01 * d20) / den
            sc = math.sqrt(max(d00, d11))
            if min(1 - v - w, v, w) * sc >= -tol:
                return True
        return False
    check("A7 variant B: the cut faces' pieces add up to them (no hole in the skin); no dropped piece is seen from outside "
          "(only the inner skin and the walls between the panels)",
          worst_rel < 1e-3 and worst_skin < 1e-3 and not dropped_seen,
          {"parents_cut": len(acc), "worst_area_error": round(worst_rel, 6), "worst_skin_area_error": round(worst_skin, 6),
           "dropped_pieces": len(split_["dropped"]), "dropped_pieces_seen_from_outside": len(dropped_seen),
           "dropped_faces_looking_up": int(sum(pn_up[p][1] > 0.2 for p in DROPPED))})

# layers: the after car with the glass shown (outside) and hidden (first person)
body = {r: (cyc.bvh_of([(ex[r][0], ex[r][2])]), ex[r][0], ex[r][2]) for r in ("Paint", "Trim", "HeadLamp", "TailLamp")}
cab = {r: (cyc.bvh_of([(ex[r][0], ex[r][2])]), ex[r][0], ex[r][2]) for r in ("Interior", "CabinTrim")}
glass = {"GlassOuter": (cyc.bvh_of([(eV, eF)]), eV, eF)}
if IS_B:
    glass["GlassRoof"] = (cyc.bvh_of([(ex["GlassRoof"][0], ex["GlassRoof"][2])]), ex["GlassRoof"][0], ex["GlassRoof"][2])
L_all = dict(body, **cab, **glass)
L_fp = dict(body, **cab, **glass)            # the glass passed (hidden) via pass_roles in first person

# A3: nothing of the cabin seen from outside but through the glass. Cameras on spheres round the car (8 .. 30 studs, from
# straight above to 10 degrees under the car's middle height), each aiming rays at the car's box.
rng = np.random.default_rng(7)
lo = np.min([ex[r][0].min(0) for r in ("Paint", "Trim")], axis=0)
hi = np.max([ex[r][0].max(0) for r in ("Paint", "Trim")], axis=0)
mid = (lo + hi) / 2
n_view = 60 if FAST else 220
n_ray = 400 if FAST else 900
bad, closing, seen_through_glass, total = [], [], 0, 0
cabin_n = {r: G.tri_normals(ex[r][0], ex[r][2])[0] for r in ("Interior", "CabinTrim")}


def axis_pt(c):
    return np.array((0.0, 2.5, min(max(c[2], -3.5), 1.6)))


if IS_B:
    # A3b: the same rays on today's body: a face met first there must not be one B dropped (inside the panel)
    today = {r: (cyc.bvh_of([(up[r][0], up[r][2])]), up[r][0], up[r][2]) for r in ("Paint", "Trim", "HeadLamp", "TailLamp")}
    today["GlassOuter"] = (cyc.bvh_of([(uV, uF)]), uV, uF)
    dropped_met, glass_met, today_paint_in_panel = [], 0, 0
for k in range(n_view):
    r = rng.uniform(8.0, 30.0)
    az = rng.uniform(0, 2 * math.pi)
    el = math.radians(rng.uniform(-6.0, 88.0))
    cam = mid + r * np.array((math.cos(el) * math.cos(az), math.sin(el), math.cos(el) * math.sin(az)))
    cam[1] = max(cam[1], 0.4)
    for j in range(n_ray):
        tgt = lo + rng.random(3) * (hi - lo)
        h, cross = vis.trace(L_all, cam, tgt - cam, 80.0, pass_roles=(), record=GLASS)
        total += 1
        if h is not None and h[0] in ("Interior", "CabinTrim"):
            # the glass is not passed here, so a cabin face met first came through no glass: through a gap in the body.
            # A face turned to the cabin = the interior seen through the body (must not happen); a face turned away from
            # it = the outer side of a closing slab (floor, firewall, kick panel) seen through the body's own gaps
            n = cabin_n[h[0]][h[2]]
            inside_face = n @ (axis_pt(h[1]) - h[1]) > 0
            (bad if inside_face else closing).append((np.round(cam, 2).tolist(), np.round(h[1], 3).tolist(), h[0]))
        if h is not None and h[0] in GLASS:
            h2, c2 = vis.trace(L_all, cam, tgt - cam, 80.0, pass_roles=GLASS, record=GLASS)
            if h2 is not None and h2[0] in ("Interior", "CabinTrim"):
                seen_through_glass += 1
        if IS_B:
            h0, _ = vis.trace(today, cam, tgt - cam, 80.0, pass_roles=(), record=())
            if h0 is not None and h0[0] == "Paint":
                p = h0[1]
                if abs(p[0]) <= RF.X_CUT and p[2] <= RF.Z_CUT and p[1] >= RF.Y_MIN:
                    today_paint_in_panel += 1
                    if int(h0[2]) in DROPPED and in_dropped(int(h0[2]), p):
                        dropped_met.append((np.round(cam, 2).tolist(), np.round(p, 3).tolist(), int(h0[2])))
                    glass_met += h is not None and h[0] == "GlassRoof"
check("A3 no cabin face turned to the cabin seen from outside except through the glass (rays from %d cameras)" % n_view, not bad,
      {"rays": total, "cabin_seen_through_glass": seen_through_glass, "interior_seen_through_the_body": len(bad), "first": bad[:6]})
if IS_B:
    check("A3b variant B: where the same rays met today's paint inside the panel, B's glass roof is met; none met a face B "
          "dropped", not dropped_met and glass_met == today_paint_in_panel,
          {"rays_on_todays_paint_in_the_panel": today_paint_in_panel, "met_the_glass_roof_in_B": glass_met,
           "met_a_dropped_face": len(dropped_met), "first": dropped_met[:6]})
OUT["A4 the closing slabs' outer sides seen through the body's own gaps (rays)"] = {"rays": len(closing), "first": closing[:8]}
print("[check] A4 closing slabs seen through the body's gaps:", len(closing), closing[:4])

# ---------------------------------------------------------------- B. from the seats: nothing seen through the body
def holes_from(eye, step):
    dirs = vis.sphere_dirs((-150, 150), (-45, 35), step)
    holes, painted, n = [], [], 0
    for d in dirs:
        h, cross = vis.trace(L_fp, eye, d, 120.0, pass_roles=GLASS, record=GLASS)
        n += 1
        if h is None or (h is not None and np.linalg.norm(h[1] - eye) > 9.0 and not cross):
            # left the car: fine through a window (a glass crossing), else a hole in the body
            if not cross:
                yaw = math.degrees(math.atan2(d[0], -d[2]))
                pitch = math.degrees(math.asin(d[1]))
                holes.append((round(yaw, 1), round(pitch, 1)))
        elif h[0] == "Paint" and not cross:
            painted.append(np.round(h[1], 2).tolist())
    return n, holes, painted


for label, e in (("driver", EYE), ("passenger", EYEP)):
    n, holes, painted = holes_from(e, 3.0 if FAST else 1.5)
    check("B1 %s: every ray leaves the car only through a window (free look yaw +-150, pitch -45..35)" % label, not holes,
          {"rays": n, "holes": len(holes), "first": holes[:8]})
    clusters = {}
    for p in painted:
        k = (round(p[0] * 2) / 2, round(p[1] * 2) / 2, round(p[2] * 2) / 2)
        clusters[str(k)] = clusters.get(str(k), 0) + 1
    # a measure, not a rule: slivers of the body's own paint at the window frames / pillar feet (painted frames, as on many
    # real cars) are reported; more than 1 % of the free-look rays would fail
    check("B2 %s: the body's paint seen inside the cabin (share of free-look rays; fails over 1 %%)" % label,
          len(painted) <= n // 100, {"rays": n, "paint_inside": len(painted), "share": round(len(painted) / n, 4),
                                     "by_place_0.5": clusters})

# ---------------------------------------------------------------- C. the seated bodies
shell_fp = {r: body[r][0] for r in ("Paint", "Trim")}
shell_fp["GlassOuter"] = glass["GlassOuter"][0]
if IS_B:
    shell_fp["GlassRoof"] = glass["GlassRoof"][0]
liner = {"CabinTrim": cab["CabinTrim"][0]}
over_set = {"CabinTrim": cab["CabinTrim"][0], "Paint": body["Paint"][0]}       # what is first over a seated head
outer_set = {"Paint": body["Paint"][0]}                                         # the outer surface from above
if IS_B:
    over_set["GlassRoof"] = glass["GlassRoof"][0]
    outer_set["GlassRoof"] = glass["GlassRoof"][0]


def nearest(bvhs, pts):
    return np.array([min(t.find_nearest(Vector(p))[3] for t in bvhs.values()) for p in pts])


fit = {}
for sx, name in ((-1, "driver"), (1, "passenger")):
    B = cyc.dummy_boxes(sx, HUB)
    c, A, h = B["head"]
    x = sx * cyc.SEAT_X
    over = []
    for dx in np.linspace(-0.5, 0.5, 6):
        for dz in np.linspace(-0.5, 0.5, 6):
            hh = cyc.first_hit(over_set, (x + dx, 2.2, c[2] + dz), (0, 1, 0))
            over.append(float(hh[2][1]) if hh else 9.0)
    roof_out = []
    for dx in np.linspace(-0.5, 0.5, 6):
        for dz in np.linspace(-0.5, 0.5, 6):
            hh = cyc.first_hit(outer_set, (x + dx, 12.0, c[2] + dz), (0, -1, 0))
            roof_out.append(float(hh[2][1]) if hh else 9.0)
    tc, tA, th = B["torso"]
    sh_c = np.asarray(tc) + cyc.TORSO_U * 0.55
    sh = nearest(shell_fp, cyc.box_points(sh_c, tA, (th[0], 0.40, th[2]), 0.1))
    fit[name] = {"head_top": cyc.HEAD_TOP, "liner_over_head_least_y": round(min(over), 3),
                 "roof_outer_skin_over_head_least_y": round(min(roof_out), 3),
                 "head_over_liner_by": round(cyc.HEAD_TOP - min(over), 3),
                 "head_over_outer_skin_by": round(cyc.HEAD_TOP - min(roof_out), 3),
                 "shoulders_least_distance_to_shell": round(float(sh.min()), 3)}
OUT["C0 seat fit (numbers)"] = fit
print("[check] seat fit", json.dumps(fit))
head_cap = round(min(fit["driver"]["liner_over_head_least_y"], fit["passenger"]["liner_over_head_least_y"]) - 0.05, 2)
if IS_B:
    # B: in first person the glass roof is hidden, so a head under it is never clipped from a seat; what matters is the
    # outside (the menu chase): the cap keeps the head 0.05 under the outer surface (glass roof, rails) over its whole
    # footprint. A round head at that cap (radius 0.55 round a centre 0.55 under its top) must clear every piece over it,
    # the rear headliner and the rear seal at the footprint's back edge included.
    head_cap = round(min(fit["driver"]["roof_outer_skin_over_head_least_y"],
                         fit["passenger"]["roof_outer_skin_over_head_least_y"]) - 0.05, 2)

    def inside_head(top):
        """Pieces of the car inside a round seated head's upper half (radius 0.55 round a centre 0.55 under its top, at
        x +-1.30, z 1.12): rays from the centre to its surface; a hit before the surface = a piece inside the head.
        {role: deepest}."""
        deep = {}
        roles_ = {"CabinTrim": cab["CabinTrim"][0], "Paint": body["Paint"][0], "Trim": body["Trim"][0],
                  "GlassRoof": glass["GlassRoof"][0]}
        for sx in (-1, 1):
            cen = Vector((sx * cyc.SEAT_X, top - 0.55, 1.12))
            for el in np.radians(np.arange(0.0, 90.1, 3.0)):
                for az in np.radians(np.arange(0.0, 360.0, 4.0)):
                    d = Vector((math.cos(el) * math.cos(az), math.sin(el), math.cos(el) * math.sin(az)))
                    for r_, t_ in roles_.items():
                        hh = t_.ray_cast(cen, d, 0.55)
                        if hh[0] is not None:
                            deep[r_] = round(max(deep.get(r_, 0.0), 0.55 - hh[3]), 3)
        return deep
    OUT["C0b variant B: pieces inside a round seated head (radius 0.55), today's cap 3.83 / the proposed cap"] = {
        "3.83": inside_head(3.83), str(head_cap): inside_head(head_cap)}
    print("[check] C0b round head inside pieces:", OUT["C0b variant B: pieces inside a round seated head (radius 0.55), "
                                                       "today's cap 3.83 / the proposed cap"])
OUT["C0 proposed per-body head cap (maxHead, road frame)"] = head_cap


def inside_closed(t, p):
    """Point inside a closed mesh (BVH t): odd crossings straight up."""
    o, d, n = Vector(p), Vector((0.0, 1.0, 0.0)), 0
    for _ in range(40):
        hh = t.ray_cast(o, d, 20.0)
        if hh[0] is None:
            return n % 2 == 1
        n += 1
        o = hh[0] + d * 1e-5
    return n % 2 == 1


# the legs clear: the dummy's thighs, shins and feet against the dash, console, floor, firewall, door cards
solids = {}
closed = []          # BVHs of the closed pieces (dash, console, column, seats, armrest): the inside tests use only these
for role in ("CabinTrim", "Interior"):
    V, F = ex[role][0], ex[role][2]
    solids[role] = cyc.bvh_of([(V, F)])
    for tris in cyc.islands(V, F):
        Fi = F[tris]
        w = cyc.weld_ids(V)
        q = G.quality(V, w[Fi])
        if q["open_edges"] == 0 and len(Fi) >= 8:
            closed.append(cyc.bvh_of([(V, Fi)]))
OUT["C0 closed cabin pieces"] = len(closed)


def inside_any(p):
    return any(inside_closed(t, p) for t in closed)
legs = {}
for sx, name in ((-1, "driver"), (1, "passenger")):
    B = cyc.dummy_boxes(sx, HUB)
    least = 9.0
    for k in ("thighs", "shins", "feet"):
        pts = cyc.box_points(*B[k], 0.08)
        d = nearest({"c": solids["CabinTrim"]}, pts)
        least = min(least, float(d.min()))
    legs[name] = round(least, 3)
check("C1 seated legs clear of the dash / console / firewall (least distance, dummy boxes)", min(legs.values()) > 0.0, legs)

# ---------------------------------------------------------------- D. the yoke, the dash
def yoke_points():
    """The yoke's swept solid over a full turn: a disc r <= 0.58 (its grips' outer corners) at t -0.10 .. +0.10 round the
    hub plane, and the clear zone behind it (r <= 0.46, t to 0.55) less the column stub (r <= 0.20 from t 0.10)."""
    u1 = np.array((1.0, 0.0, 0.0))
    u2 = YUP
    pts = []
    for t in np.linspace(-0.275, 0.55, 18):
        rmax = 0.58 if abs(t) <= 0.10 else 0.46
        for r in np.linspace(0.0, rmax, 8):
            if t >= 0.10 and r <= 0.20:
                continue
            for ph in np.linspace(0, 2 * math.pi, 28, endpoint=False):
                pts.append(HUB + AXIS * t + r * (math.cos(ph) * u1 + math.sin(ph) * u2))
    return np.array(pts)


yp = yoke_points()
allb = dict(shell_fp, CabinTrim=solids["CabinTrim"], Interior=solids["Interior"])
dmin = nearest(allb, yp)
n_in = sum(inside_any(p) for p in yp[::3])
check("D1 the yoke's swept solid (full turn) and clear zone free of the car", dmin.min() > 0.02 and n_in == 0,
      {"points": len(yp), "least_distance": round(float(dmin.min()), 3), "inside_dash": int(n_in)})


def dash_top(x, z):
    hh = cyc.first_hit({"c": solids["CabinTrim"]}, (x, 3.3, z), (0, -1, 0))
    return float(hh[2][1]) if hh else -9.0


dt = max(dash_top(x, z) for x in np.linspace(-1.9, -0.7, 13) for z in np.linspace(-1.10, -0.95, 4))
check("D2 the dash top at z -1.0 in front of the driver no higher than 2.75", dt <= 2.75, round(dt, 3))

# the seats mirrored
iV, iF = ex["Interior"][0], ex["Interior"][2]
it = cyc.bvh_of([(iV, iF)])
miss = np.array([it.find_nearest(Vector((-p[0], p[1], p[2])))[3] for p in iV])
check("D3 the cabin-colour mesh is mirror-symmetric (seats, door cards)", miss.max() < 2e-3, round(float(miss.max()), 5))
lowest = min(float(ex[r][0][:, 1].min()) for r in ("Interior", "CabinTrim"))
check("D4 no cabin geometry under y 0.25", lowest >= 0.25, round(lowest, 3))


# the game's tyres at rest, steered 30 degrees and raised to the arch limit (row arch 1.14) against the new meshes
def tyre_sdf(q, hw, R):
    d = np.c_[np.abs(q[:, 0]) - hw, np.hypot(q[:, 1], q[:, 2]) - R]
    return np.minimum(d.max(1), 0) + np.linalg.norm(np.maximum(d, 0), axis=1)


def surface_points(V, F, step):
    a, b, c = V[F[:, 0]], V[F[:, 1]], V[F[:, 2]]
    k = np.ceil(np.maximum(np.linalg.norm(b - a, axis=1), np.linalg.norm(c - a, axis=1)) / step).astype(int)
    out = []
    for n in np.unique(np.maximum(k, 1)):
        m = np.maximum(k, 1) == n
        i, j = (g.ravel() for g in np.meshgrid(np.arange(n + 1), np.arange(n + 1)))
        u, v = (i[i + j <= n] / n)[None, :, None], (j[i + j <= n] / n)[None, :, None]
        out.append((a[m][:, None] * (1 - u - v) + b[m][:, None] * u + c[m][:, None] * v).reshape(-1, 3))
    return np.vstack(out)


pts = np.vstack([surface_points(ex[r][0], ex[r][2], 0.05) for r in ("Interior", "CabinTrim")])
# the body itself against the same tyres (today's clearance, for comparison: the game's wheel is wider than the car's own)
bpts = np.vstack([surface_points(ex[r][0], ex[r][2], 0.05) for r in ("Paint", "Trim")])
wc, wb, worst_at = {}, {}, {}
for k, (x, y, z) in cyc.WHEELS.items():
    best, bb, at = 9.0, 9.0, None
    for rise in (0.0, 1.14 - cyc.WHEEL_R):
        for a in ((-30, -15, 0, 15, 30) if k[0] == "F" else (0,)):
            c = np.array((x, y + rise, z))
            ca, sa = math.cos(math.radians(a)), math.sin(math.radians(a))
            for P, which in ((pts, "new"), (bpts, "body")):
                sel = P[np.linalg.norm(P - c, axis=1) < 2.6]
                q = sel - c
                q = np.c_[q[:, 0] * ca + q[:, 2] * sa, q[:, 1], -q[:, 0] * sa + q[:, 2] * ca]
                if len(q):
                    s = tyre_sdf(q, 0.50, cyc.WHEEL_R)
                    if which == "new" and s.min() < best:
                        best, at = float(s.min()), (np.round(sel[int(np.argmin(s))], 3).tolist(), rise, a)
                    if which == "body":
                        bb = min(bb, float(s.min()))
    wc[k], wb[k], worst_at[k] = round(best, 3), round(bb, 3), at
check("D5 the new meshes clear of the game's tyres (rest, steered 30, raised to the arch 1.14)", min(wc.values()) > 0.05,
      {"new_meshes": wc, "worst_at": worst_at, "the_body_itself_today": wb})

# ---------------------------------------------------------------- E. the road share, fp_view's way (Solara model.py)
def road_share(eye, pitch=-8.0, nx=96, ny=54, cull=True):
    dirs = cyc.view_dirs(0.0, pitch, 70.0, 16 / 9, nx, ny)
    lower = dirs[ny // 2:].reshape(-1, 3)
    upper = dirs[:ny // 2].reshape(-1, 3)
    road = 0
    for d in lower:
        if cull:
            h, cross = vis.trace(L_fp, eye, d, 60.0, pass_roles=GLASS, record=GLASS)
        else:
            hh = cyc.first_hit({k: v[0] for k, v in L_fp.items() if k not in GLASS}, eye, d, 60.0)
            h = hh
        road += h is None
    clear = 0
    for d in upper:
        h, cross = vis.trace(L_fp, eye, d, 60.0, pass_roles=GLASS, record=GLASS)
        clear += h is None
    return round(road / len(lower), 3), round(clear / len(upper), 3)


rs = {"pitch_-8": road_share(EYE), "pitch_-5_rest": road_share(EYE, -5.0)}
OUT["E1 road share of the lower half / clear share of the upper half (Solara 0.098 lower)"] = rs
print("[check] road share", rs)


def window_band(eye, yaw=0.0):
    """At this heading, the elevations (degrees from level) between which rays leave through the windscreen (glass hidden)."""
    clear = []
    for el in np.arange(-25.0, 30.01, 0.1):
        y, p = math.radians(yaw), math.radians(el)
        d = np.array((math.sin(y) * math.cos(p), math.sin(p), -math.cos(y) * math.cos(p)))
        h, cross = vis.trace(L_fp, eye, d, 200.0, pass_roles=GLASS, record=GLASS)
        if h is None and cross:
            clear.append(el)
    return (round(min(clear), 1), round(max(clear), 1)) if clear else None


above = cyc.first_hit({"c": solids["CabinTrim"]}, EYE, (0, 1, 0))
above_any = cyc.first_hit(over_set, EYE, (0, 1, 0))
OUT["E2b first thing straight over the eye"] = None if above_any is None else {"role": above_any[1], "height_over_eye": round(float(above_any[2][1] - EYE[1]), 3)}
near = min(t.find_nearest(Vector(EYE))[3] for t in list(shell_fp.values()) + [solids["CabinTrim"], solids["Interior"]])
band = window_band(EYE)
OUT["E2 view geometry"] = {
    "headliner_above_the_eye": round(float(above[2][1] - EYE[1]), 3) if above else None,
    "nearest_surface_to_the_eye": round(float(near), 3),
    "windscreen_band_at_yaw_0_deg_from_level": band,
    "band_in_the_rest_picture_deg_from_its_centre": None if band is None else (round(band[0] + 5, 1), round(band[1] + 5, 1)),
    "band_share_of_the_picture_height": None if band is None else round((band[1] - band[0]) / 70.0, 3),
    "passenger_band_at_yaw_0": window_band(EYEP),
    "eye_to_yoke_hub": np.round(HUB - EYE, 3).tolist(),
}
print("[check] view geometry", json.dumps(OUT["E2 view geometry"], default=plain))


# ---------------------------------------------------------------- F. the centre screen: search and proof
def screen_frame(at, yaw, tilt, width):
    ry, rx = math.radians(-yaw), math.radians(-tilt)
    Ry = np.array(((math.cos(ry), 0, math.sin(ry)), (0, 1, 0), (-math.sin(ry), 0, math.cos(ry))))
    Rx = np.array(((1, 0, 0), (0, math.cos(rx), -math.sin(rx)), (0, math.sin(rx), math.cos(rx))))
    R = Ry @ Rx
    return np.asarray(at, float), R, width, width * 387 / 800


def yoke_standin():
    """The unturned yoke's parts as boxes (grips, corners, hub): for the 'seen past the yoke' test."""
    Rt = np.array(((1, 0, 0), (0, math.cos(-TILT), -math.sin(-TILT)), (0, math.sin(-TILT), math.cos(-TILT))))
    boxes = [((0, 0, 0), (0.17, 0.15, 0.05))]
    for s in (-1, 1):
        boxes += [((s * 0.43, -0.01, 0), (0.075, 0.22, 0.075)), ((s * 0.36, 0.22, 0), (0.09, 0.06, 0.06)),
                  ((s * 0.37, -0.235, 0), (0.09, 0.06, 0.06)), ((s * 0.21, 0.1, 0.01), (0.1, 0.02, 0.02)),
                  ((s * 0.21, -0.13, 0.01), (0.1, 0.02, 0.02))]
    Vs, Fs = [], []
    for c, h in boxes:
        V, F = G.box(-np.array(h), np.array(h))
        Vs.append((V + np.array(c)) @ Rt.T + HUB)
        Fs.append(F)
    return G.join(list(zip(Vs, Fs)))


yV, yF = yoke_standin()
L_fp_yoke = dict(L_fp, Yoke=(cyc.bvh_of([(yV, yF)]), yV, yF))
cam_dirs_ty = math.tan(math.radians(35.0))
cam_dirs_tx = cam_dirs_ty * 16 / 9
pitch0 = math.radians(-5.0)
FWD = np.array((0.0, math.sin(pitch0), -math.cos(pitch0)))
RIGHT = np.array((1.0, 0.0, 0.0))
UPV = np.cross(RIGHT, FWD)


def in_view(p, eye):
    d = p - eye
    f = d @ FWD
    if f <= 0:
        return 9.0, 9.0
    return (d @ RIGHT) / f / cam_dirs_tx, (d @ UPV) / f / cam_dirs_ty


# the seated bodies near the screen: the driver's right forearm / upper arm (capsules 0.45 round) and the passenger's legs
def capsule_d(p, a, b, r):
    ab = b - a
    t = np.clip(((p - a) @ ab) / (ab @ ab), 0, 1)
    return np.linalg.norm(p - (a + np.outer(t, ab) if p.ndim == 2 else a + t * ab), axis=-1) - r


ARM_SH = np.array((EYE[0] + 0.80, 2.72, 1.05))
ARM_EL = np.array((EYE[0] + 0.62, 2.05, 0.35))
ARM_HAND = HUB + np.array((0.40, -0.02, 0.0))


def screen_eval(at, yaw, tilt, width, stalk, eye=EYE, detail=False):
    c, R, w, h = screen_frame(at, yaw, tilt, width)
    ex_, ey_, ez_ = R[:, 0], R[:, 1], R[:, 2]          # the display's right, up, face (toward the cabin)
    res = {}
    # 50 display points on its face
    pts = [c + ex_ * u * w / 2 + ey_ * v * h / 2 + ez_ * 0.021 for u in np.linspace(-0.95, 0.95, 10) for v in np.linspace(-0.9, 0.9, 5)]
    hidden = 0
    for p in pts:
        d = p - eye
        hh, cross = vis.trace(L_fp_yoke, eye, d, float(np.linalg.norm(d)) - 0.01, pass_roles=GLASS, record=GLASS)
        hidden += hh is not None
    res["hidden_points"] = hidden
    # the corners in the 16:9 rest view and the phone's 19.5:9 one
    corners = [c + ex_ * su * w / 2 + ey_ * sv * h / 2 for su in (-1, 1) for sv in (-1, 1)]
    uv = [in_view(p, eye) for p in corners]
    res["corner_reach_16_9"] = round(max(max(abs(u), abs(v)) for u, v in uv), 3)
    res["corner_reach_19_5_9"] = round(max(max(abs(u) * 16 / 19.5, abs(v)) for u, v in uv), 3)
    # the rim (bezel outline, 0.04 out) continued from the eye must end on the car, never on the road / sky
    rim = []
    for u in np.linspace(-1, 1, 9):
        for sv in (-1, 1):
            rim.append(c + ex_ * u * (w / 2 + 0.04) + ey_ * sv * (h / 2 + 0.04))
    for v in np.linspace(-1, 1, 5):
        for su in (-1, 1):
            rim.append(c + ex_ * su * (w / 2 + 0.04) + ey_ * v * (h / 2 + 0.04))
    open_rim, worst = 0, -90.0
    for p in rim:
        d = p - eye
        start = p + d / np.linalg.norm(d) * 0.05
        hh, cross = vis.trace(L_fp, start, d, 80.0, pass_roles=GLASS, record=GLASS)
        if hh is None:
            open_rim += 1
        ang = math.degrees(math.asin(d[1] / np.linalg.norm(d)))
        worst = max(worst, ang)
    res["rim_points_into_the_road_view"] = open_rim
    # the car's own line ahead at that heading: the cowl / dash edge's elevation from the eye toward the screen's top
    res["rim_highest_elevation_deg"] = round(worst, 2)
    # facing: degrees off the display's normal from the eye
    d = eye - c
    res["off_normal_deg"] = round(math.degrees(math.acos(np.clip((d / np.linalg.norm(d)) @ ez_, -1, 1))), 1)
    res["distance"] = round(float(np.linalg.norm(eye - c)), 3)
    # clearances: the bezel box (w + 0.08, h + 0.08, 0.052 deep behind the face) against the car, the yoke's swept solid, the bodies
    bez = np.array([c + ex_ * u * (w / 2 + 0.04) + ey_ * v * (h / 2 + 0.04) + ez_ * t
                    for u in np.linspace(-1, 1, 11) for v in np.linspace(-1, 1, 6) for t in (0.02, -0.054)])
    car = dict(shell_fp, CabinTrim=solids["CabinTrim"], Interior=solids["Interior"])
    dcar = nearest(car, bez)
    inside = sum(inside_any(p) for p in bez[::2])
    res["bezel_least_gap_to_car"] = round(float(dcar.min()), 3)
    res["bezel_points_inside_dash"] = int(inside)
    dy = np.min(np.linalg.norm(bez[:, None, :] - yp[None, ::4, :], axis=2))
    res["clear_of_yoke_swept_solid"] = round(float(dy), 3)
    arm = min(float(capsule_d(bez, ARM_SH, ARM_EL, 0.225).min()), float(capsule_d(bez, ARM_EL, ARM_HAND, 0.18).min()))
    res["clear_of_driver_arm"] = round(arm, 3)
    Bp = cyc.dummy_boxes(1, None)
    pl = np.vstack([cyc.box_points(*Bp[k], 0.1) for k in ("thighs", "shins", "torso", "head")])
    res["clear_of_passenger_body"] = round(float(np.min(np.linalg.norm(bez[:, None, :] - pl[None, ::3, :], axis=2))), 3)
    if stalk is not None:
        res["stalk_end_inside_dash"] = bool(inside_any(stalk))
    return res


def screen_fails(r):
    out = []
    for k, bad in (("hidden_points", r["hidden_points"] > 0), ("rim_into_road", r["rim_points_into_the_road_view"] > 0),
                   ("off_normal", r["off_normal_deg"] > 45), ("bezel_inside_dash", r["bezel_points_inside_dash"] > 0),
                   ("bezel_gap", r["bezel_least_gap_to_car"] < 0.01), ("yoke", r["clear_of_yoke_swept_solid"] < 0.10),
                   ("arm", r["clear_of_driver_arm"] < 0.03), ("passenger", r["clear_of_passenger_body"] < 0.10),
                   ("stalk", not r.get("stalk_end_inside_dash", True))):
        if bad:
            out.append(k)
    return out


def screen_ok(r):
    return (r["hidden_points"] == 0 and r["rim_points_into_the_road_view"] == 0 and r["off_normal_deg"] <= 45
            and r["bezel_points_inside_dash"] == 0 and r["bezel_least_gap_to_car"] >= 0.01 and r["clear_of_yoke_swept_solid"] >= 0.10
            and r["clear_of_driver_arm"] >= 0.03 and r["clear_of_passenger_body"] >= 0.10 and r.get("stalk_end_inside_dash", True))


LIP_Z = row["dash"]["lip_z"]
best = None
cands = []
for width in (1.3, 1.25, 1.2, 1.1, 1.0):
    for x in np.arange(-0.10, 0.61, 0.10):
        for yaw in (14, 18, 22, 26):
            for tilt in (8, 12, 16):
                for y in (2.36, 2.42, 2.48):
                    h = width * 387 / 800
                    # floating 0.10 in front of the dash face (its bezel's back 0.054 behind the display's plane)
                    z = LIP_Z + 0.12 + abs(math.sin(math.radians(yaw))) * width / 2
                    at = np.array((x, y, z))
                    stalk = np.array((x - 0.05, y - 0.12, LIP_Z - 0.30))
                    c, R, w, hh = screen_frame(at, yaw, tilt, width)
                    uv = [in_view(c + R[:, 0] * su * w / 2 + R[:, 1] * sv * hh / 2, EYE) for su in (-1, 1) for sv in (-1, 1)]
                    reach = max(max(abs(u), abs(v)) for u, v in uv)
                    dvec = EYE - c
                    off = math.degrees(math.acos(np.clip((dvec / np.linalg.norm(dvec)) @ R[:, 2], -1, 1)))
                    cands.append((reach, width, off, x, y, z, yaw, tilt, stalk))
# inside the 16:9 rest view first (reach <= 1), then the widest display, then the most face-on
order = sorted(cands, key=lambda t: (t[0] > 1.0, -t[1], round(t[2] / 4), t[0]))
tested = 0
why_not = {}
for reach, width, off, x, y, z, yaw, tilt, stalk in order:
    if tested >= (60 if FAST else 260):
        break
    tested += 1
    r = screen_eval((x, y, z), yaw, tilt, width, stalk)
    for k in screen_fails(r):
        why_not[k] = why_not.get(k, 0) + 1
    if tested <= 3:
        print("[check] screen try", [round(float(v), 3) for v in (x, y, z)], yaw, tilt, width, screen_fails(r), json.dumps(r)[:400])
    if screen_ok(r):
        best = {"at": [round(float(x), 3), round(float(y), 3), round(float(z), 3)], "yaw": yaw, "tilt": tilt, "width": width,
                "stalk": np.round(stalk, 3).tolist(), "proof": r}
        break
OUT["F0 screen search: tests failed by the places tried"] = why_not
print("[check] screen search fails by test", why_not)
check("F1 a centre screen place passing every test (found among %d tried)" % tested, best is not None, best)
if best:
    row["screen"] = {k: best[k] for k in ("at", "yaw", "tilt", "width", "stalk")}
    rp = screen_eval(best["at"], best["yaw"], best["tilt"], best["width"], np.array(best["stalk"]), eye=EYEP)
    OUT["F2 the screen from the passenger's eye"] = {"hidden_points": rp["hidden_points"], "off_normal_deg": rp["off_normal_deg"]}
    print("[check] screen from the passenger:", OUT["F2 the screen from the passenger's eye"])

row["proof"] = json.loads(json.dumps({"seat_fit": fit, "head_cap": head_cap, "road_share": rs, "view": OUT["E2 view geometry"],
                                      "screen": best["proof"] if best else None}, default=plain))
with open(ROWP, "w") as f:
    json.dump(row, f, indent=1)
with open(os.path.join(EXP, "checks.json"), "w") as f:
    json.dump(OUT, f, indent=1, default=str)
print("[check] FAILED:", FAILS if FAILS else "none")
if FAILS:
    sys.exit(1)
