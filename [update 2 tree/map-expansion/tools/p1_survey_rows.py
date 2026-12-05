# P1 ROUND 4 (contract P1b, 2026-11-24, PEDS EVERYWHERE 2026-11-24): each bad row of the Studio survey
# (stage_readback/P1_survey.lua) against the plan now: is any walk piece any city ped could take (tools/p1_data/segments.json,
# every crossing included, at the offsets -Lateral / 0 / +Lateral) still within REACH studs of the bad sample, at its level?
# And for a crossing row: the crossing ("node>other") closed (PedWalks noCross), moved (xShift) or as it was.
#   python -I p1_survey_rows.py
import json
import math
import os
import re
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
MX = os.path.normpath(os.path.join(HERE, ".."))
REACH = 2.6  # a ped's own offset lies between two of the dumped lines, at most Lateral (2.5 x band share) from one


def main():
    segs = json.load(open(os.path.join(HERE, "p1_data", "segments.json"), encoding="utf-8"))
    walks = open(os.path.join(MX, "fixes", "stage_peds", "src", "Shared", "PedWalks.lua"), encoding="utf-8").read()
    routes = json.load(open(os.path.join(HERE, "p1_data", "routes.json"), encoding="utf-8"))
    rows = []
    # (ROUND 5: both surveys' rows, P1_survey_round3.lua and P1_survey_round4.lua)
    for fn in ("P1_survey_round3.lua", "P1_survey_round4.lua"):
        with open(os.path.join(MX, "stage_readback", fn), encoding="utf-8") as f:
            for ln in f:
                c = ln.rstrip("\n").rstrip("\r").split("\t")
                if len(c) < 19 or c[0] == "group":
                    continue
                rows.append(c)
    near_n = 0
    for c in rows:
        x, y, z = float(c[11]), float(c[12]), float(c[13])
        best = (math.inf, None)
        for s in segs:
            kind, x0, y0, z0, x1, y1, z1, tag, gid = s
            dx, dz = x1 - x0, z1 - z0
            L2 = dx * dx + dz * dz
            t = 0.0 if L2 < 1e-9 else max(0.0, min(1.0, ((x - x0) * dx + (z - z0) * dz) / L2))
            d = math.hypot(x0 + dx * t - x, z0 + dz * t - z)
            if d < best[0] and abs(y0 + (y1 - y0) * t - y) < 3:
                best = (d, (kind, tag))
        extra = ""
        if c[3] == "cross":
            # the crossing this row belongs to: the routes' crossing whose line holds the step
            p0 = (float(c[4]), float(c[6]))
            p1 = (float(c[7]), float(c[9]))
            for xr in routes["crossings"]:
                q0, q1 = xr["q0"], xr["q1"]
                for a, b in ((q0, q1), (q1, q0)):
                    if math.hypot(a[0] - p0[0], a[2] - p0[1]) < 12 and math.hypot(b[0] - p1[0], b[2] - p1[1]) < 12:
                        extra = " crossing %s>%s open %s" % (xr["node"], xr["other"], xr["open"])
            m = re.search(r'"([^"]+)>([^"]+)"', extra)
            key = extra.split("crossing ")[-1].split(" open")[0] if extra else None
            if key is None:
                # not built at all now: find which noCross it is by the node names in the row's region
                extra = " crossing not built now (closed: noCross / its leg off)"
            else:
                sh = re.search(r'\["%s"\] = (-?[0-9.]+)' % re.escape(key), walks)
                extra += (" xShift %s" % sh.group(1)) if sh else " no xShift"
        near = best[0] <= REACH
        near_n += near
        print("%-12s ped %-5s step %-3s %-5s (%.1f, %.1f, %.1f) %-28s nearest piece %.2f %s%s%s" % (
            c[0], c[1], c[2], c[3], x, y, z, c[17].split(".")[-1], best[0], best[1], "  <-- STILL WITHIN REACH" if near else "", extra))
    print("%d rows, %d with a walk piece within %.1f studs at their level" % (len(rows), near_n, REACH))


if __name__ == "__main__":
    main()
