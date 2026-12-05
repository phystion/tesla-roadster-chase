# s4b_budget.py  (contract S4b, 2026-11-25): THE PART COUNT AFTER EVERYTHING, offline, at every point of BOTH grids the
# coordinator measured (the 128 grid of reports/S4_measured_in_studio.txt, the 32 grid of stage_readback/S4b_measure.lua):
# today's measured parts + what the three places add (their builders' counts) - what their lots give up - the diet (each
# kit building's parts today -> at the kit's own cap, from check/s4b_diet_check.luau's real kit run). Two rules for what
# counts at a point (the measure counts each PART at its own place; this counts a thing by its middle):
#   "middle"        a thing counts where its middle is within 1,024 (the design's rule)
#   "pessimistic"   an ADDED thing counts if its middle is within 1,024 + 30 (its parts reach 30 out), a TAKEN one only if
#                   its middle is within 1,024 - 30 (all of it inside): the worst a spread of parts can do
# If any point is over TARGET by the pessimistic rule, the next kit buildings of the diet's fixed order are taken (they
# are named) until none is. Lights: no server light is added (every room lamp is client-made); none is taken.
#   python -I -B check/s4b_budget.py      (after check/s4b_diet_check.luau: its s4b_diet_check.json)
import json
import math
import os
import re
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
MX = os.path.normpath(os.path.join(HERE, "..", "..", ".."))
sys.path.insert(0, os.path.join(MX, "tools", "s4_data"))
import s4_common as C  # noqa: E402  (the 128 grid, the district's things)

CAP, TARGET, SPREAD = 12500, 12400, 30.0
# WHAT THE THREE ADD (parts), each at its lot's middle:
#   the bank (halo shell): the standing bank's 324 = 235 kit parts (measured: 231 + the open side's 4) + 89 others; the shell
#     keeps the 89 less the portico's 19, adds its 36 and the plinth (1): 107; the kit's ground storey only: 49 by
#     78_citykit.lua's piece counts, which came 12 short of the measured kit (223 against 235): counted here as 49 + 12 = 61
#     (all the shortfall in the ground storey: the most it can be). 168 at most (156 if the piece counts are right).
#   the shops: phase 1's sum (the shell by the front's kind among the nine + props + a box a block + a spine a tall block),
#     the top of its range (ROBOT WORKS M front 70 .. 72, BALLOON OUTFITTER R front 66 .. 68: gen/s4_sims.py)
ADDS = [("the bank (halo shell)", 12192.0, -4624.0, 107 + 61), ("ROBOT WORKS", 12384.0, -4479.0, 72), ("BALLOON OUTFITTER", 12230.0, -4479.0, 68)]
LOT_BOXES = {"bank": (12167, 12217, -4664, -4584), "shop1": (12359, 12409, -4504, -4454), "green": (12205, 12255, -4504, -4454)}


def grid32():
    t = open(os.path.join(MX, "stage_readback", "S4b_measure.lua"), encoding="utf-8").read()
    pts = []
    for m in re.finditer(r"^\s+(\d{5}): ((?:\d+/\d+\s*){9})$", t, re.M):
        x = float(m.group(1))
        for k, (p, l) in enumerate(re.findall(r"(\d+)/(\d+)", m.group(2))):
            pts.append((x, -4792.0 + 32 * k, int(p), int(l)))
    assert len(pts) == 81, len(pts)
    return pts


def lot_things():
    out = []
    for r in C.THINGS:
        if not r["f"].startswith("MXLand.DistrictH.") or r["f"].endswith("Sidewalks"):
            continue
        for k, (x0, x1, z0, z1) in LOT_BOXES.items():
            if x0 - 12 <= r["x"] <= x1 + 12 and z0 - 12 <= r["z"] <= z1 + 12:
                out.append({"what": "%s %s (%s)" % (r["f"].split(".")[-1], r["n"], k), "x": r["x"], "z": r["z"], "n": r["parts"]})
    return out


def evaluate(points, adds, takes, rule):
    rows = []
    for (x, z, p, l) in points:
        a = sum(n for (_, ax, az, n) in adds if math.hypot(ax - x, az - z) <= C.REACH + (SPREAD if rule == "pessimistic" else 0))
        t = sum(e["n"] for e in takes if math.hypot(e["x"] - x, e["z"] - z) <= C.REACH - (SPREAD if rule == "pessimistic" else 0))
        rows.append({"x": x, "z": z, "today": p, "lights": l, "add": a, "take": t, "after": p + a - t})
    return rows


def main():
    diet = json.load(open(os.path.join(HERE, "s4b_diet_check.json")))
    assert not diet["fails"], "the diet's offline check failed: run check/s4b_diet_check.luau first"
    order = diet["rows"]
    lots = lot_things()
    lot_parts = sum(e["n"] for e in lots)
    grids = {"128": C.GRID, "32": grid32()}
    result = {"adds": ADDS, "lots": lots, "lot_parts": lot_parts}
    take_n = 6
    while True:
        takes = lots + [{"what": r["id"], "x": r["x"], "z": r["z"], "n": r["freed"]} for r in order[:take_n]]
        worst = {}
        over_target = 0
        for rule in ("middle", "pessimistic"):
            for g, pts in grids.items():
                rows = evaluate(pts, ADDS, takes, rule)
                w = max(rows, key=lambda r: r["after"])
                worst[(rule, g)] = (w, rows)
                if rule == "pessimistic":
                    over_target += sum(1 for r in rows if r["after"] > TARGET)
        if over_target == 0 or take_n >= len(order):
            break
        take_n += 1
    result["diet_taken"] = [r["id"] for r in order[:take_n]]
    result["diet_freed"] = sum(r["freed"] for r in order[:take_n])
    print("THE PART COUNT AFTER (offline): the bank %d, ROBOT WORKS %d, BALLOON OUTFITTER %d parts added; the lots give up %d (%s);" % (
        ADDS[0][3], ADDS[1][3], ADDS[2][3], lot_parts, ", ".join("%s %d" % (e["what"], e["n"]) for e in lots)))
    print("  the diet: %d kit buildings to the kit's own cap (%s), %d parts freed" % (take_n, ", ".join("%s -%d" % (r["id"], r["freed"]) for r in order[:take_n]), result["diet_freed"]))
    if take_n > 6:
        print("  NOTE: the design's six were not enough by the pessimistic rule: the next %d of the order were taken" % (take_n - 6))
    fails = 0
    for (rule, g), (w, rows) in worst.items():
        over = [r for r in rows if r["after"] > CAP]
        fails += len(over)
        print("  %-11s rule, %3s grid: the worst point %d parts at (%d, %d) (today %d, +%d, -%d); points over %d: %d; over %d: %d" % (
            rule, g, w["after"], w["x"], w["z"], w["today"], w["add"], w["take"], CAP, len(over), TARGET, sum(1 for r in rows if r["after"] > TARGET)))
        result["%s_%s" % (rule, g)] = {"worst": w, "over_cap": len(over), "rows": rows}
    # the five highest of the 32 grid by the pessimistic rule
    top = sorted(worst[("pessimistic", "32")][1], key=lambda r: -r["after"])[:6]
    print("  the 32 grid's highest (pessimistic): " + ", ".join("(%d, %d) %d" % (r["x"], r["z"], r["after"]) for r in top))
    print("  lights: 0 server lights added (the bank's 8, the shops' 3 + 3 are made by each client near its place); none taken")
    print("RESULT: every grid point at or under %d by both rules: %s" % (CAP, "yes" if fails == 0 else "NO (%d)" % fails))
    json.dump(result, open(os.path.join(HERE, "s4b_budget.json"), "w"), default=str)
    sys.exit(1 if fails else 0)


if __name__ == "__main__":
    main()
