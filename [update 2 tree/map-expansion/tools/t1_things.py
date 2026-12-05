# Contract T1 (plan only): every positioned thing a district / structure table holds inside a box (lots, landmarks,
# props, piers, bents, buildings, structs ...), found generically: any list or dict in it carrying an x / z pair. Read only.
#   python -I tools/t1_things.py <region> <Zkey> x0 z0 x1 z1
import json, os, sys

HERE = os.path.dirname(os.path.abspath(__file__))
W = json.load(open(os.path.join(HERE, "t1_data", "world.json")))
Z = W["regions"][sys.argv[1]][sys.argv[2]]
x0, z0, x1, z1 = [float(v) for v in sys.argv[3:7]]


def xz(v):
    if isinstance(v, dict):
        for kx, kz in (("x", "z"), ("cx", "cz")):
            if kx in v and kz in v and isinstance(v[kx], (int, float)):
                return v[kx], v[kz]
        for k in ("c", "at", "p", "pos", "centre", "center"):
            if k in v and isinstance(v[k], list) and len(v[k]) >= 2 and isinstance(v[k][0], (int, float)):
                return (v[k][0], v[k][-1]) if len(v[k]) == 3 else (v[k][0], v[k][1])
    if isinstance(v, list) and len(v) >= 3 and all(isinstance(c, (int, float)) for c in v[:3]):
        return v[0], v[2]
    return None


def walk(v, path, depth=0):
    if depth > 5:
        return
    p = xz(v)
    if p and x0 <= p[0] <= x1 and z0 <= p[1] <= z1:
        s = json.dumps(v)
        print("%-34s (%.0f, %.0f)  %s" % (path, p[0], p[1], s[:160]))
        return
    if isinstance(v, dict):
        for k, x in v.items():
            walk(x, path + "." + k, depth + 1)
    elif isinstance(v, list) and not (v and all(isinstance(c, (int, float)) for c in v)):
        for i, x in enumerate(v[:2000]):
            walk(x, path + "[%d]" % i, depth + 1)


walk(Z, sys.argv[2])
