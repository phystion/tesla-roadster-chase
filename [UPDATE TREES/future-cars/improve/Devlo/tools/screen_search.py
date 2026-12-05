"""Search the centre screen's place on a built set: candidates around a start, each measured as systems3 section 8 does
(tools/checks.py screen_proof); keeps those with every display point seen, the rim at least `rise` under the car's line,
clear of the yoke's swept solid and the stand-in capsules; ranks them by the 16:9 corners' reach, then degrees off normal.

blender --background --python tools/screen_search.py -- --set DIR --proposal JSON [--rise -4.2] [--top 8]
"""
import itertools, json, math, os, sys
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import carlib as C
import checks as K

A = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []


def opt(n, d=None):
    return A[A.index(n) + 1] if n in A else d


def main():
    parts = K.load(opt("--set"))
    pr = json.load(open(opt("--proposal")))
    eye = np.array(pr["eye"])
    yk = {"at": np.array(pr["yoke"]["at"]), "tilt": pr["yoke"]["tilt"]}
    s0 = pr["screen"]
    rise_lim = float(opt("--rise", "-4.2"))
    g = opt("--grid", "{}")
    grid = json.load(open(g)) if os.path.exists(g) else json.loads(g)
    dx = grid.get("dx", [-0.12, -0.06, 0.0, 0.06])
    dy = grid.get("dy", [-0.06, 0.0, 0.04])
    dz = grid.get("dz", [-0.06, 0.0, 0.06])
    yaws = grid.get("yaw", [s0["yaw"] - 4, s0["yaw"], s0["yaw"] + 4])
    widths = grid.get("width", [s0["width"], s0["width"] - 0.1])
    tilts = grid.get("tilt", [s0["tilt"]])
    rows = []
    for a, b, c, yw, w, tl in itertools.product(dx, dy, dz, yaws, widths, tilts):
        at = np.array(s0["at"]) + (a, b, c)
        stalk = np.array(s0["stalk"]) + (a, 0.0, 0.0)
        sc = {"at": at, "yaw": yw, "tilt": tl, "width": w, "stalk": stalk}
        m = K.screen_proof(parts, eye, yk, sc)
        ok = (m["hidden_from_eye"] == 0 and m["rim_rise_deg"] <= rise_lim and m.get("yoke_swept_points_inside", 0) == 0
              and m["capsules_least_gap"] > 0 and m["deg_off_normal"] <= 45)
        rows.append((ok, m["view"]["16x9"]["corners_reach"], m["deg_off_normal"], at.round(3).tolist(), yw, w, tl, m["rim_rise_deg"],
                     m["capsules_least_gap"], m["hidden_from_eye"]))
    rows.sort(key=lambda r: (not r[0], r[1], r[2]))
    for r in rows[:int(opt("--top", "10"))]:
        print("SCREEN", json.dumps(r), flush=True)


main()
