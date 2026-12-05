"""Devlo X: the first-person cabin (phase 1: files + pictures; nothing in any place, nothing uploaded).

blender --background --python model.py -- [--out export]

The uploaded meshes (upload\\Devlo\\<Role>.obj) are kept byte for byte but the Interior: the model's own reduced steering wheel
(the "lumpy blocks" on the dash, the whole of the uploaded Interior: 28 triangles) goes, and the Roadster's yoke gets a column
from the dash (the game draws the yoke itself at the row's `yoke`). Frame: the game's car frame (studs, wheels on y 0, -Z the
nose, +X the car's right).

THE PROBLEM (measured: tools\\seatfit.py -> work\\seatfit_devlo.json; tools\\analyse.py): the game seats every driver with the
hips at x -1.30, z +0.60, the head's top at 3.83. The Devlo's cabin (its own two seats at x -+1.1, the cushions z -2.1 .. -0.9)
ends at its rear wall, z -0.2: the game's seat lies behind it, under the engine deck, and the seated heads stand 0.6 .. 1.3
through the deck (today too). Its own cabin's roof holds a rounded head no taller than 3.40 (x -1.1) .. 3.50 (x -0.9). No file
change keeps this exterior and holds a 3.83 head anywhere: DESIGN.md says what would (a per-row seat and head limit in the
game's code: no exterior change; or a taller, longer roof: a different car).
THE CABIN VIEW: the eye on the driver's side of the Devlo's own cabin, under its roof; the dash cleared; the Roadster's yoke
on a column; the centre screen re-placed for that eye.
"""
import json, math, os, shutil, sys
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "tools"))
import carlib as C
import meshedit as M

ARGS = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []


def opt(name, default=None):
    return ARGS[ARGS.index(name) + 1] if name in ARGS else default


ROOT = os.path.abspath(os.path.join(HERE, "..", ".."))      # ...\future-cars
UP = os.path.join(ROOT, "upload", "Devlo")
OUT = os.path.join(HERE, opt("--out", "export"))
WORK = os.path.join(HERE, "work")
ROLES = ("Paint", "Trim", "Accent", "HeadLamp", "TailLamp", "Glass", "Interior", "Rim", "Tyre")
INTERIOR_COLOUR = (0.1059, 0.1059, 0.1059)    # the uploaded Interior's own tone (today's template draws Interior WHITE x this)

WHEELS = [((-2.7867, 1.2625, -5.1743), 1.2625), ((2.7986, 1.2625, -5.1743), 1.2625), ((-2.9196, 1.2625, 5.0582), 1.2625),
          ((2.9094, 1.2625, 5.0582), 1.2625)]
ARCH = 1.35
OLD_EYE = np.array((-0.02, 3.45, -1.44))
OLD_SCREEN = {"at": [0.4, 2.465, -3.553], "yaw": 0.0, "tilt": 21.8, "width": 1.2, "stalk": [0.4, 2.22, -3.86]}
EYE = np.array((-1.10, 3.50, -0.60))
EYE_P = EYE * (-1, 1, 1)
YOKE = {"at": np.array((-1.10, 2.62, -1.95)), "tilt": 20.0}
SCREEN = {"at": [0.35, 2.40, -2.80], "yaw": 22.0, "tilt": 24.0, "width": 1.2, "stalk": [0.15, 1.80, -3.05]}


def main():
    os.makedirs(OUT, exist_ok=True); os.makedirs(WORK, exist_ok=True)
    old = {r: M.Mesh.read(os.path.join(UP, r + ".obj"), r) for r in ROLES}
    body = C.join_parts([C.Part(old[r].V, old[r].F, k) for k, r in enumerate(("Paint", "Trim", "Accent", "HeadLamp", "TailLamp"))])
    tree = C.bvh(body)
    rep = {}
    interior, info = column(tree)
    rep["column"] = info
    meshes = {"Interior": interior}
    rep["set"] = write_set(meshes, OUT)
    with open(os.path.join(WORK, "build_report.json"), "w") as f:
        json.dump(rep, f, indent=1, default=float)
    with open(os.path.join(OUT, "proposal.json"), "w") as f:
        json.dump(proposal(), f, indent=1)
    npd = os.path.join(WORK, os.path.basename(OUT.rstrip("\\/")) + "_newparts")
    os.makedirs(npd, exist_ok=True)
    interior.write(os.path.join(npd, "Interior.obj"), "Devlo new pieces only: Interior")
    C.log("built", {r: v.get("tris") for r, v in rep["set"].items()})


def column(tree):
    """The yoke's column (dark, the Interior's own tone): from 0.12 behind the hub along the yoke's axis into the dash's face,
    found by a ray along the axis; a shroud where it meets the dash. Flat facets along the length, smooth round."""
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
    parts += console(tree)
    part = C.join_parts(parts)
    ob = C.finish(part, "Interior", smooth_angle=50.0)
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
    m = M.Mesh(V, N, np.tile(INTERIOR_COLOUR, (len(V), 1)), np.array(tris), "Interior")
    return m, {"dash_face_along_axis": round(float(d_face), 3), "dash_hit": np.round(np.array(h[0]), 3).tolist(), "tris": len(tris)}


CONSOLE = {"x": 0.30, "z_rear": -0.95, "z_top_front": -2.55, "y_arm": 1.30, "y_front": 2.30}


def console(tree):
    """A centre console between the two seats (the Devlo has none): a low box from the seat backs forward (its top the
    armrest), rising forward in a waterfall to the dash; the screen's stalk comes out of its slope. The front ends where a ray
    forward along the floor meets the dash's foot (no gap under the dash). Closed pieces."""
    c = CONSOLE
    xs = c["x"]
    h = tree.ray_cast(C.Vector((0.0, 1.2, c["z_top_front"])), C.Vector((0, 0, -1)), 3.0)
    z_wall = (h[0][2] - 0.05) if h[0] is not None else c["z_top_front"] - 1.0
    low = C.prism(C.rrect(-xs, xs, z_wall, c["z_rear"], 0.06, 1), 0.74, c["y_arm"], "y")
    # the waterfall: a closed loft from the armrest's front up to the dash
    ring0 = [(x, y, c["z_top_front"] + 0.9) for x, y in ((-xs, 0.74), (xs, 0.74), (xs, c["y_arm"]), (-xs, c["y_arm"]))]
    ring1 = [(x, y, z_wall) for x, y in ((-xs, 0.74), (xs, 0.74), (xs, c["y_front"]), (-xs, c["y_front"]))]
    rise = C.loft_closed([ring0, ring1])
    return [low, rise]


def proposal():
    return {"eye": EYE.round(3).tolist(), "eyePassenger": EYE_P.round(3).tolist(), "old_eye": OLD_EYE.tolist(),
            "yoke": {"at": YOKE["at"].round(3).tolist(), "tilt": YOKE["tilt"]},
            "screen": {"at": list(SCREEN["at"]), "yaw": SCREEN["yaw"], "tilt": SCREEN["tilt"], "width": SCREEN["width"],
                       "stalk": list(SCREEN["stalk"]) if SCREEN.get("stalk") is not None else None},
            "old_screen": OLD_SCREEN, "game_seat_eye": [-1.30, 3.45, 1.05],
            "wheels": [[list(a), r] for a, r in WHEELS], "arch_rise": round(ARCH - WHEELS[0][1], 4)}


def write_set(meshes, folder):
    os.makedirs(folder, exist_ok=True)
    out = {}
    for r in ROLES:
        dst = os.path.join(folder, r + ".obj")
        if r in meshes:
            info = meshes[r].write(dst, "Devlo %s (first-person cabin proposal, improve\\Devlo\\model.py)" % r)
            out[r] = dict(info, changed=True)
        else:
            shutil.copyfile(os.path.join(UP, r + ".obj"), dst)
            out[r] = {"changed": False}
        out[r]["sha256"] = C.sha256(dst)
    return out


main()
