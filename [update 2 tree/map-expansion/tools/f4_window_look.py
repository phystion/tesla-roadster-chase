# F4: what lies in the picture's town window: the road network's chains through it and the folder's buildings near them
# (a check of tools/f4_plan.py's drawing). python -I tools/f4_window_look.py
import json, math, os, sys
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import f4_geom as G

P = json.load(open(os.path.join(HERE, "f4_data", "proof.json"), encoding="utf-8"))
NET = json.load(open(os.path.join(HERE, "f2_data", "net.json"), encoding="utf-8"))
rows = P["buildings"]


def window_for(folder, w, h):
    pts = [r for r in rows if r["f"] == folder]
    best, bs = None, -1
    for r in pts:
        x0, z0 = r["x"] - w / 2, r["z"] - h / 2
        s = 0
        for q in pts:
            if x0 <= q["x"] <= x0 + w and z0 <= q["z"] <= z0 + h:
                s += {"replaced": 3, "scaled": 2, "out": 3}.get(q["what"], 0.5)
        if s > bs:
            best, bs = (x0, z0), s
    return best


for folder, span in (("FillTW", 380), ("FillC", 520)):
    h = span * 700 / 1140
    x0, z0 = window_for(folder, span, h)
    print(folder, "window x %.0f .. %.0f, z %.0f .. %.0f" % (x0, x0 + span, z0, z0 + h))
    nodes = NET["nodes"]
    for ch in NET["chains"]:
        ns = ch["nodes"]
        for i in range(1, len(ns)):
            a, b = nodes.get(ns[i - 1]), nodes.get(ns[i])
            if not a or not b:
                continue
            if max(a[0], b[0]) < x0 - 40 or min(a[0], b[0]) > x0 + span + 40 or max(a[2], b[2]) < z0 - 40 or min(a[2], b[2]) > z0 + h + 40:
                continue
            print("   chain %-22s %-8s w %3s  (%.0f, %.0f) -> (%.0f, %.0f)" % (ch["name"], ch.get("kind"), ch.get("width"), a[0], a[2], b[0], b[2]))
