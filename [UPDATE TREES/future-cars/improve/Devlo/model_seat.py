"""Devlo X on its own seats (per-car seats, SEATS 2026-11-24; files + pictures, nothing in any place, nothing uploaded).

blender --background --python model_seat.py -- [--out export_seat]

The game seats each occupant on the row's `seat` (BodyKits.seat): the hips at `hip`, the seat of the pants on hip.y - 0.52, the
body scaled so the head's box tops out at `headTop`. The Devlo's own seat shells (two pieces of its Trim mesh, 63 + 62
triangles) stood 0.5 over that seat of the pants: they are moved down DY (their front edge FRONT_DROP more), inboard X_IN so
each sits under its occupant, along z DZ, and cut at the cabin floor (y 0.66). The Roadster's yoke gets a column at x -1.0 on
the row's yoke axis into the dash (dark, in Trim). The uploaded Interior (the model's own lumpy wheel, 28 triangles) goes:
the template's Interior part is removed. Only Trim changes: one upload.
"""
import json, math, os, shutil, sys
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "tools"))
import carlib as C
import meshedit as M
import r15
from shells import shell_faces

ARGS = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []


def opt(name, default=None):
    return ARGS[ARGS.index(name) + 1] if name in ARGS else default


ROOT = os.path.abspath(os.path.join(HERE, "..", ".."))
UP = os.path.join(ROOT, "upload", "Devlo")
OUT = os.path.join(HERE, opt("--out", "export_seat"))
WORK = os.path.join(HERE, "work")
ROLES = ("Paint", "Trim", "Accent", "HeadLamp", "TailLamp", "Glass", "Rim", "Tyre")
DARK = (0.106, 0.106, 0.106)          # the seat shells' and most of Trim's own tone
FLOOR = 0.66

P = json.load(open(os.path.join(HERE, opt("--params", "seat_params.json")))) if os.path.exists(os.path.join(HERE, opt("--params", "seat_params.json"))) else {}
DY = P.get("dy", 0.50)
DZ = P.get("dz", 0.0)
X_IN = P.get("x_in", 0.08)
FRONT_DROP = P.get("front_drop", 0.0)
SEAT = {"hip": tuple(P.get("hip", (-1.0, 1.35, -1.5))), "headTop": P.get("headTop", 3.55), "elbow": tuple(P.get("elbow", (0, -1, 0)))}
if P.get("passenger") is not None:
    SEAT["passenger"] = tuple(P["passenger"])
YOKE = {"at": np.array(P.get("yoke", (-1.0, 2.6, -2.6)), float), "tilt": float(P.get("tilt", 20.0))}
SCREEN = P.get("screen", {"at": [0.4, 2.465, -3.553], "yaw": 0.0, "tilt": 21.8, "width": 1.2, "stalk": [0.4, 2.22, -3.86]})
OLD_SCREEN = {"at": [0.4, 2.465, -3.553], "yaw": 0.0, "tilt": 21.8, "width": 1.2, "stalk": [0.4, 2.22, -3.86]}
OLD_EYE = [-0.02, 3.45, -1.44]
WHEELS = [((-2.7867, 1.2625, -5.1743), 1.2625), ((2.7986, 1.2625, -5.1743), 1.2625), ((-2.9196, 1.2625, 5.0582), 1.2625),
          ((2.9094, 1.2625, 5.0582), 1.2625)]
ARCH = 1.35


def eyes():
    d = r15.seated(SEAT, False, YOKE)
    p = r15.seated(SEAT, True, YOKE)
    face = np.array((0.0, 0.15, -0.35))
    e, ep = (d["head_centre"] + face).round(3), (p["head_centre"] + face).round(3)
    if P.get("eye") is not None:      # the row's eye chosen for the view (inside the drawn head), not at the face
        e = np.array(P["eye"], float)
        ep = e * np.array((-1.0, 1.0, 1.0))
    return d, p, e, ep


def moved_shells(trim):
    """the two shells moved and cut at the floor -> list of (V, N, F) and the faces of trim they replace"""
    sh = shell_faces(trim)
    out, gone = [], []
    for side, idx in sh.items():
        sgn = -1.0 if side == "left" else 1.0
        F = trim.F[idx]
        used = np.unique(F)
        remap = -np.ones(len(trim.V), np.int64)
        remap[used] = np.arange(len(used))
        V = trim.V[used].copy()
        t = np.clip((V[:, 2] - (-2.2)) / (-2.6 - (-2.2)), 0, 1)
        V[:, 1] -= DY + FRONT_DROP * t * t * (3 - 2 * t)
        V[:, 2] += DZ
        V[:, 0] -= sgn * X_IN
        m = M.Mesh(V, trim.N[used], np.tile(DARK, (len(V), 1)), remap[F], "shell")
        m, cnt = M.cut_region(m, [((0, 1, 0), FLOOR)], keep_inside=False)
        out.append((side, m, cnt))
        gone.append(idx)
    return out, np.concatenate(gone)


def column(tree):
    """the yoke's column (dark): from 0.12 behind the hub along the yoke's axis into the dash's face (a ray along the axis), a
    shroud where it meets the dash. Flat facets along the length, smooth round."""
    hub = YOKE["at"]
    t = math.radians(YOKE["tilt"])
    axis = np.array((0.0, -math.sin(t), -math.cos(t)))
    h = tree.ray_cast(C.Vector(hub + axis * 0.15), C.Vector(axis), 4.0)
    assert h[0] is not None, "the column's axis meets no dash"
    d_face = 0.15 + (np.array(h[0]) - (hub + axis * 0.15)) @ axis
    parts = []
    for d0, d1, r0, r1, n in ((0.12, d_face + 0.06, 0.065, 0.065, 12), (d_face - 0.30, d_face + 0.06, 0.12, 0.17, 14)):
        p = C.lathe([(0.0, d0), (r0, d0), (r1, d1), (0.0, d1)], n, [0, 0, 0], sharp_rows=(1, 2))
        R = np.array(C.Vector((0, 0, 1)).rotation_difference(C.Vector(axis)).to_matrix())
        parts.append(C.Part(p.co @ R.T + hub, p.tv, p.mi, p.sharp))
    part = C.join_parts(parts)
    ob = C.finish(part, "Column", smooth_angle=50.0)
    me = ob.data
    me.calc_loop_triangles()
    co = np.empty(len(me.vertices) * 3); me.vertices.foreach_get("co", co); co = C.b2g(co.reshape(-1, 3))
    cn = np.empty(len(me.loops) * 3); me.corner_normals.foreach_get("vector", cn); cn = C.b2g(cn.reshape(-1, 3))
    lv = np.empty(len(me.loops), "i4"); me.loops.foreach_get("vertex_index", lv)
    lt = np.empty(len(me.loop_triangles) * 3, "i4"); me.loop_triangles.foreach_get("loops", lt); lt = lt.reshape(-1, 3)
    verts, index, tris = [], {}, []
    for tri in lt:
        ids = []
        for li in tri:
            n = cn[li] / max(np.linalg.norm(cn[li]), 1e-12)
            key = (tuple(np.round(co[lv[li]], 5)), tuple(np.round(n, 4)))
            if key not in index:
                index[key] = len(verts); verts.append(key)
            ids.append(index[key])
        tris.append(ids)
    C.drop(ob)
    V = np.array([v[0] for v in verts]); N = np.array([v[1] for v in verts])
    return M.Mesh(V, N, np.tile(DARK, (len(V), 1)), np.array(tris), "column"), {
        "dash_face_along_axis": round(float(d_face), 3), "dash_hit": np.round(np.array(h[0]), 3).tolist(), "tris": len(tris)}


def main():
    os.makedirs(OUT, exist_ok=True); os.makedirs(WORK, exist_ok=True)
    trim = M.Mesh.read(os.path.join(UP, "Trim.obj"), "Trim")
    shells, gone = moved_shells(trim)
    keep = np.ones(len(trim.F), bool)
    keep[gone] = False
    new = M.Mesh(trim.V, trim.N, trim.C, trim.F[keep], "Trim")
    new.center0 = trim.center0
    rep = {"shells": {}}
    for side, m, cnt in shells:
        new.add(m.V, m.N, m.F, DARK)
        rep["shells"][side] = dict(cnt, tris=int(len(m.F)), box=[m.V.min(0).round(3).tolist(), m.V.max(0).round(3).tolist()])
    # the column, found against today's body (Paint, Trim without its shells, Accent)
    body = [C.Part(M.Mesh.read(os.path.join(UP, r + ".obj")).V, M.Mesh.read(os.path.join(UP, r + ".obj")).F, k)
            for k, r in enumerate(("Paint", "Accent"))]
    body.append(C.Part(trim.V, trim.F[keep], 2))
    tree = C.bvh(C.join_parts(body))
    col, info = column(tree)
    rep["column"] = info
    new.add(col.V, col.N, col.F, DARK)
    new.compact()
    setrep = {}
    for r in ROLES:
        dst = os.path.join(OUT, r + ".obj")
        if r == "Trim":
            setrep[r] = dict(new.write(dst, "Devlo Trim (per-car seats: own seat shells lowered, yoke column; improve\\Devlo\\model_seat.py)"), changed=True)
        else:
            shutil.copyfile(os.path.join(UP, r + ".obj"), dst)
            setrep[r] = {"changed": False}
        setrep[r]["sha256"] = C.sha256(dst)
    if os.path.exists(os.path.join(OUT, "Interior.obj")):
        os.remove(os.path.join(OUT, "Interior.obj"))
    setrep["Interior"] = {"changed": True, "removed": True}
    rep["set"] = setrep
    d, p, eye, eye_p = eyes()
    rep["eyes"] = {"driver": eye.tolist(), "passenger": eye_p.tolist(), "scale": round(d["k"], 4)}
    with open(os.path.join(WORK, "seat_build_report.json"), "w") as f:
        json.dump(rep, f, indent=1, default=float)
    prop = {"eye": eye.tolist(), "eyePassenger": eye_p.tolist(), "old_eye": OLD_EYE,
            "yoke": {"at": YOKE["at"].round(3).tolist(), "tilt": YOKE["tilt"]},
            "screen": SCREEN, "old_screen": OLD_SCREEN,
            "seat": {"hip": list(SEAT["hip"]), "headTop": SEAT["headTop"], "elbow": list(SEAT["elbow"]),
                     **({"passenger": list(SEAT["passenger"])} if SEAT.get("passenger") else {})},
            "wheels": [[list(a), r] for a, r in WHEELS], "arch_rise": round(ARCH - WHEELS[0][1], 4),
            "seats_mask": [[(np.array(v["box"][0]) - 0.01).round(3).tolist(), (np.array(v["box"][1]) + 0.01).round(3).tolist()]
                           for v in rep["shells"].values()]}
    with open(os.path.join(OUT, "proposal.json"), "w") as f:
        json.dump(prop, f, indent=1)
    npd = os.path.join(WORK, os.path.basename(OUT.rstrip("\\/")) + "_newparts")
    os.makedirs(npd, exist_ok=True)
    allnew = M.Mesh(np.zeros((0, 3)), np.zeros((0, 3)), np.zeros((0, 3)), np.zeros((0, 3), np.int64))
    for side, m, cnt in shells:
        allnew.add(m.V, m.N, m.F, DARK)
    allnew.add(col.V, col.N, col.F, DARK)
    allnew.write(os.path.join(npd, "Trim.obj"), "Devlo new pieces only (moved shells + column)")
    C.log("built", {r: v.get("tris") for r, v in setrep.items()}, rep["shells"], info)


main()
