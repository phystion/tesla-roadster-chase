# Contract T1 (plan only): one chain's points (x, y, z) from the dump, optionally only those inside a box; and a key of a
# region's dumped tables. Read only.
#   python -I tools/t1_chain.py <region> <chain> [x0 z0 x1 z1]
#   python -I tools/t1_chain.py <region> --key <dotted.key> [maxchars]
import json, os, sys

HERE = os.path.dirname(os.path.abspath(__file__))
W = json.load(open(os.path.join(HERE, "t1_data", "world.json")))
R = W["regions"][sys.argv[1]]
if sys.argv[2] == "--key":
    v = R
    for k in sys.argv[3].split("."):
        v = v[int(k)] if isinstance(v, list) else v[k]
    s = json.dumps(v)
    print(s[: int(sys.argv[4]) if len(sys.argv) > 4 else 4000])
    sys.exit(0)
box = [float(v) for v in sys.argv[3:7]] if len(sys.argv) >= 7 else None
for ch in R["chains"]:
    if ch["name"] != sys.argv[2]:
        continue
    for i, p in enumerate(ch["pts"]):
        if box and not (box[0] <= p[0] <= box[2] and box[1] <= p[2] <= box[3]):
            continue
        nm = ch["nodes"][i] if ch.get("nodes") and i < len(ch["nodes"]) else ""
        print("%3d %-16s %9.1f %7.1f %9.1f" % (i, nm, p[0], p[1], p[2]))
