"""Do the hole rays meet today's full glass (247 faces)? And where do they leave the car (the gap's place)?

blender --background --factory-startup --python diag_holes2.py
"""
import json
import math
import os
import sys

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import cyc  # noqa: E402
from mathutils import Vector  # noqa: E402

row = json.load(open(os.path.join(cyc.EXPORT, "row.json")))
EYE = np.array(row["eye"])
up = cyc.load_roles(cyc.UPLOAD, roles=("Paint", "Trim", "Glass"))
ex = cyc.load_roles(cyc.EXPORT, roles=("Glass",))
full = cyc.bvh_of([(up["Glass"][0], up["Glass"][2])])
outer = cyc.bvh_of([(ex["Glass"][0], ex["Glass"][2])])
op = {r: cyc.bvh_of([(up[r][0], up[r][2])]) for r in ("Paint", "Trim")}
for eye, lab, yaws in ((EYE, "driver", (-138, -135, -132)), (EYE * np.array((-1, 1, 1)), "passenger", (-105, -103.5))):
    for yaw in yaws:
        for pitch in (-6, -3, 0, 3, 6):
            y, p = math.radians(yaw), math.radians(pitch)
            d = Vector((math.sin(y) * math.cos(p), math.sin(p), -math.cos(y) * math.cos(p)))
            o = Vector(eye)
            hf = full.ray_cast(o, d, 30.0)
            ho = outer.ray_cast(o, d, 30.0)
            hp = [op[r].ray_cast(o, d, 30.0) for r in op]
            # where the ray is when it passes the body's side (|x| 2.0 .. 2.6)
            pts = [np.array(eye) + np.array(d) * t for t in np.linspace(0.5, 3.0, 26)]
            near = [np.round(q, 2).tolist() for q in pts if 2.1 <= abs(q[0]) <= 2.7][:3]
            print("[ray] %s yaw %6.1f pitch %4.1f: full glass %s, outer sheet %s, paint/trim %s, passes %s" % (
                lab, yaw, pitch, None if hf[0] is None else [round(v, 2) for v in hf[0]],
                None if ho[0] is None else [round(v, 2) for v in ho[0]],
                [None if h[0] is None else [round(v, 2) for v in h[0]] for h in hp], near))
