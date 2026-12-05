"""Road share and the car's own line for listed eyes on a set:
blender --background --python tools/eye_study.py -- --set DIR --eyes "x,y,z;x,y,z" --out JSON"""
import json, os, sys
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import carlib as C
import checks as K

A = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []


def opt(n, d=None):
    return A[A.index(n) + 1] if n in A else d


parts = K.load(opt("--set"))
rows = []
for e in opt("--eyes").split(";"):
    eye = np.array([float(v) for v in e.split(",")])
    r = {"eye": eye.tolist(), "road_pitch8": K.road_share(parts, eye)["road"], "road_pitch5": K.road_share(parts, eye, pitch=-5.0)["road"],
         "own_line": K.own_line(parts, eye)}
    print("EYE", json.dumps(r), flush=True)
    rows.append(r)
json.dump(rows, open(opt("--out"), "w"), indent=1)
