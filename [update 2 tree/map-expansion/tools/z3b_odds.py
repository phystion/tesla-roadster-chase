r"""tools/z3b_odds.py (contract Zb / Z3b, 2026-11-23): the traffic planner's odds, from tools/z3b_traffic.luau's result files
(tools/z3b_data/traffic_<variant>_<first seed>.txt): per variant, the seeds run, how many scheduled every tour (0 dropped),
how many did so within 3 attempts, forced turns, cars, tours, CPU; and the district's streets' cars per 1,000 studs.

    python -I tools/z3b_odds.py [tools/z3b_data]
"""
import glob
import os
import re
import sys

D = sys.argv[1] if len(sys.argv) > 1 else os.path.join(os.path.dirname(os.path.abspath(__file__)), "z3b_data")
ROW = re.compile(r"^(\w+) seed (\d+): (\d+) cars, (\d+) tours \((\d+) empty\), (\d+) dropped, (\d+) forced, attempt (\d+), ([\d.]+) s")
DEN = re.compile(r"([A-Za-z' ]+?) ([\d.]+) cars / (\d+) studs = ([\d.]+) per 1,000")
NAMES = {"src": "today's network (src)", "file": "?"}
runs = {}
for f in sorted(glob.glob(os.path.join(D, "traffic_*_*.txt"))):
    var = os.path.basename(f)[len("traffic_"):].rsplit("_", 1)[0]
    rows = runs.setdefault(var, {})
    last = None
    for line in open(f, encoding="utf-8"):
        m = ROW.match(line.strip())
        if m:
            seed = int(m.group(2))
            last = seed
            rows[seed] = {"cars": int(m.group(3)), "tours": int(m.group(4)), "empty": int(m.group(5)), "dropped": int(m.group(6)),
                          "forced": int(m.group(7)), "attempt": int(m.group(8)), "cpu": float(m.group(9)), "den": {}}
        elif "density:" in line and last is not None:
            for g in DEN.finditer(line.split("density:", 1)[1]):
                rows[last]["den"][g.group(1).strip().lstrip("; ").strip()] = (float(g.group(2)), int(g.group(3)))
ORDER = ["src", "A", "B", "C"]
for var in sorted(runs, key=lambda v: ORDER.index(v) if v in ORDER else 9):
    rows = runs[var]
    n = len(rows)
    if not n:
        continue
    ok = sum(1 for r in rows.values() if r["dropped"] == 0)
    ok3 = sum(1 for r in rows.values() if r["dropped"] == 0 and r["attempt"] <= 3)
    forced = sum(r["forced"] for r in rows.values())
    cars = [r["cars"] for r in rows.values()]
    tours = [r["tours"] for r in rows.values()]
    cpu = [r["cpu"] for r in rows.values()]
    drops = [s for s, r in sorted(rows.items()) if r["dropped"]]
    print("%-4s seeds %d (%d..%d): every tour scheduled %d of %d (%.0f %%), within 3 attempts %d (%.0f %%); forced turns %d; cars %d .. %d (mean %.0f);"
          " tours mean %.1f; CPU mean %.0f s; seeds with drops: %s" % (
              var, n, min(rows), max(rows), ok, n, 100.0 * ok / n, ok3, 100.0 * ok3 / n, forced, min(cars), max(cars), sum(cars) / n, sum(tours) / n,
              sum(cpu) / n, ", ".join("%d (%d)" % (s, rows[s]["dropped"]) for s in drops) or "none"))
    keys = {}
    for r in rows.values():
        for k, (c, L) in r["den"].items():
            keys.setdefault(k, []).append((c, L))
    for k, v in keys.items():
        c = sum(x[0] for x in v) / len(v)
        print("       %s: %.1f cars on %d studs = %.2f per 1,000" % (k, c, v[0][1], 1000.0 * c / v[0][1]))
