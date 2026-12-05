# Contract T1 (plan only): where each run of the design changes section (road / cut / tube / glass / shaft): the mouths, with
# the station, the point, the deck's node height and the layouts' ground there. Read only.
#   python -I tools/t1_mouths.py
import json, os

HERE = os.path.dirname(os.path.abspath(__file__))
D = json.load(open(os.path.join(HERE, "t1_data", "design.json")))
for P in D["pieces"]:
    print("==", P["name"])
    for r in P["runs"] + P["helices"]:
        prev = None
        for i, (p, s, sec, g) in enumerate(zip(r["pts"], r["s"], r["section"], r["ground"])):
            if sec != prev:
                print("  %-14s s %6.0f  (%8.1f, %7.1f)  node y %6.1f  ground %6.1f  -> %s" % (r["name"], s, p[0], p[2], p[1], g, sec))
                prev = sec
        p = r["pts"][-1]
        print("  %-14s s %6.0f  (%8.1f, %7.1f)  node y %6.1f  ground %6.1f  end" % (r["name"], r["s"][-1], p[0], p[2], p[1], r["ground"][-1]))
