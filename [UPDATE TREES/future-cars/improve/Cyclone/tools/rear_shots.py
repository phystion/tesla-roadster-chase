"""Variant C pictures: the rear of B and of C from above and behind (white body, as the user's car), and an ID render of B's
rear deck (every surface in a flat colour by what it is).

blender --background --factory-startup --python rear_shots.py -- --job ab|id|fp
"""
import os
import sys

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import bpy  # noqa: E402
import cyc  # noqa: E402
import render as R  # noqa: E402

args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
JOB = args[args.index("--job") + 1] if "--job" in args else "ab"
OUT = os.path.join(cyc.RENDERS, "work")
CAMS = {"above_behind": ((0.0, 13.0, 9.0), (0.0, 2.6, 0.6), 40.0),
        "straight_above": ((0.0, 16.0, 1.0), None, 40.0),
        "rear_window": ((1.4, 6.4, 6.0), (0.0, 2.2, 1.2), 40.0)}


def place(cam, pos, tgt, fov):
    if tgt is None:
        R.aim(cam, pos, 0.0, -89.9, fov)
    else:
        R.look_at(cam, pos, tgt, fov)


if JOB == "ab":
    R.PAINT = (235, 233, 228)
    for label, folder in (("B", "export_B"), ("C", "export_C")):
        cam = R.setup()
        car = R.load_car(os.path.join(cyc.CAR, folder), glass_alpha=0.7, roof_alpha=0.8)
        wh = R.wheel_objects()
        for name, (pos, tgt, fov) in CAMS.items():
            place(cam, pos, tgt, fov)
            R.shoot(os.path.join(OUT, "rearC_%s_%s.png" % (label, name)))

if JOB == "id":
    cam = R.setup()
    car = R.load_car(os.path.join(cyc.CAR, "export_B"), glass_alpha=0.7, roof_alpha=0.8)

    def flat(name, rgb, alpha=1.0, vcol=False):
        m = bpy.data.materials.new(name)
        nt = m.node_tree
        for n in list(nt.nodes):
            if n.type != "OUTPUT_MATERIAL":
                nt.nodes.remove(n)
        em = nt.nodes.new("ShaderNodeEmission")
        if vcol:
            a = nt.nodes.new("ShaderNodeVertexColor")
            a.layer_name = "Col"
            nt.links.new(a.outputs["Color"], em.inputs["Color"])
        else:
            em.inputs["Color"].default_value = (*[float(v) for v in R.srgb2lin(np.array(rgb) / 255.0)], 1)
        out = nt.nodes["Material Output"]
        if alpha < 1:
            tr = nt.nodes.new("ShaderNodeBsdfTransparent")
            mix = nt.nodes.new("ShaderNodeMixShader")
            mix.inputs[0].default_value = alpha
            nt.links.new(tr.outputs[0], mix.inputs[1])
            nt.links.new(em.outputs[0], mix.inputs[2])
            nt.links.new(mix.outputs[0], out.inputs["Surface"])
            m.surface_render_method = "BLENDED"
        else:
            nt.links.new(em.outputs[0], out.inputs["Surface"])
        m.use_backface_culling = True
        return m

    ROLE = {"Paint": (235, 235, 235), "Interior": (255, 130, 0), "CabinTrim": (150, 40, 200), "HeadLamp": (255, 255, 0),
            "TailLamp": (255, 0, 0), "Glass": (0, 230, 255), "GlassRoof": (0, 230, 255)}
    TRIM = {(17, 17, 17): (20, 20, 20), (163, 162, 165): (0, 200, 0), (27, 42, 53): (0, 60, 255), (110, 153, 202): (255, 0, 255)}
    for r, ob in car.items():
        ob.data.materials.clear()
        if r == "Trim":
            col = ob.data.color_attributes["Col"]
            data = np.zeros(len(col.data) * 4, dtype="f4")
            col.data.foreach_get("color", data)
            data = data.reshape(-1, 4)
            srgb = np.where(data[:, :3] <= 0.0031308, data[:, :3] * 12.92, 1.055 * np.power(np.clip(data[:, :3], 0, 1), 1 / 2.4) - 0.055)
            key = np.round(srgb * 255).astype(int)
            newc = np.zeros_like(data)
            newc[:, 3] = 1
            for i, k in enumerate(map(tuple, key)):
                best = min(TRIM, key=lambda t: sum((a - b) ** 2 for a, b in zip(t, k)))
                fc = TRIM[best] if sum((a - b) ** 2 for a, b in zip(best, k)) < 60 else (128, 128, 128)
                newc[i, :3] = R.srgb2lin(np.array(fc) / 255.0)
            col.data.foreach_set("color", newc.ravel())
            ob.data.materials.append(flat("id_trim", None, vcol=True))
        else:
            ob.data.materials.append(flat("id_" + r, ROLE[r], alpha=0.45 if r in ("Glass", "GlassRoof") else 1.0))
    for name, (pos, tgt, fov) in {"rear3q_high": ((6.5, 10.5, 13.0), (0.0, 2.4, 1.8), 40.0),
                                  "above_behind": ((0.0, 13.0, 9.0), (0.0, 2.6, 0.6), 40.0)}.items():
        place(cam, pos, tgt, fov)
        R.shoot(os.path.join(OUT, "rearid_%s.png" % name))
