# s4_sims.py  (contract S4b, phase 2, 2026-11-25): THE TWO HALO FLOORS (gen/s4_floors.py, re-fitted to the props that passed the
# scan) through S1's fit and sims and S2's / S3's rules again, with S1's, S2's and S3's own code (imported, never changed):
#   * s1_fit's rules (tools/s4_data/s4_shops.py `fit`, the same lines): blocks in the room, none overlapping, props inside
#     their blocks, the round 1.75+ off everything, the lamps' cones; the building's parts by phase 1's sum
#   * S1's model (s1_sim.run_floor: the old holds): what tools/s1_data/s1_results.json holds for the nine
#   * S2's (s2_pace.run_new: first hold 0.75 x 24 / N, later takes 0.21 s): careful, quickest, careless
#   * S3's (s3_pace: the straight charge): careless thieves, the charge lines from every spot, the walk back
#   * S1's fingerprint of each floor (s1_emit.fingerprint's lines: what s1_guard_check holds Shared/StoreGuard to)
# and compares with the design's 2.2 table (phase 1, the Desk02 stand-ins). Writes:
#   gen/s4_sims.json             the numbers (the report's table)
#   gen/data/s1_results.json     S1's file + the two Halo floors (the nine's rows copied from tools/s1_data, unchanged)
#   gen/data/s2_results.json     S2's + the two           gen/data/s3_results.json   S3's + the two
#   gen/data/s1_fingerprint.json S1's + the two          (check/s4b_store_checks.py runs the S1 / S2 / S3 checks on these)
#   python -I -B gen/s4_sims.py
import json
import math
import os
import sys

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
STAGE = os.path.normpath(os.path.join(HERE, ".."))
MX = os.path.normpath(os.path.join(STAGE, "..", ".."))
TOOLS = os.path.join(MX, "tools")
sys.path.insert(0, HERE)
sys.path.insert(0, os.path.join(TOOLS, "s1_data"))
sys.path.insert(0, TOOLS)
import s1_floors as F  # noqa: E402
import s4_floors as S4  # noqa: E402  (the two floors added to F.FLOORS)
import s1_sim as S  # noqa: E402
import s2_pace as P2  # noqa: E402
import s3_pace as P3  # noqa: E402

R = F.RULES
DATA = os.path.join(HERE, "data")
# CHANGES 1 (the coordinator, 2026-11-25, the user's ask: every LATER take is a short bar fill, Take.LaterHold 0.4, not
# instant): S2's model takes a later take in LATER_S (0.21: one server sample); here every model runs with 0.4 s. The nine's
# careful / quickest are run again under it (their ranges are what the two are held to); S2's own files are not touched.
LATER = 0.4
P2.LATER_S = LATER
# the design's 2.2 table (reports/S4_design.md, phase 1 with the Desk02 stand-ins), for the comparison
DESIGN = {
    "robots": {"careful": 27.7, "careful_min": 18.4, "careful_max": 37.0, "quickest": 12.6, "charge_caught": 3, "land": 0.87, "dodge0": 0.56, "dodge25": 0.35, "back": 6.5, "parts": 71},
    "balloons": {"careful": 34.2, "careful_min": 25.0, "careful_max": 43.5, "quickest": 11.9, "charge_caught": 2, "land": 0.67, "dodge0": 0.44, "dodge25": 0.27, "back": 3.5, "parts": 67},
}
# the nine today (S2 / S3, the design's table): the range a new shop's numbers are held to (or the design's own within 10 %)
NINE = {"careful": (15.7, 26.8), "quickest": (9.0, 16.6), "charge_caught": (0, 4), "land": (0.75, 0.94), "back": (2.1, 11.3)}


def fit(key):
    # tools/s4_data/s4_shops.py fit(), line for line
    fl = F.FLOORS[key]
    msgs = []
    U, D0, D = fl["U"], F.ROOM_D0, fl["D"]
    B = fl["blocks"]
    for b in B:
        if b["u0"] < -U - 1e-6 or b["u1"] > U + 1e-6 or b["d0"] < D0 - 1e-6 or b["d1"] > D + 1e-6:
            msgs.append("block %s is outside the room" % b["name"])
    for i in range(len(B)):
        for j in range(i + 1, len(B)):
            a, b = B[i], B[j]
            if a["u0"] < b["u1"] - 1e-6 and b["u0"] < a["u1"] - 1e-6 and a["d0"] < b["d1"] - 1e-6 and b["d0"] < a["d1"] - 1e-6:
                msgs.append("blocks %s and %s overlap" % (a["name"], b["name"]))
    byname = {b["name"]: b for b in B}
    parts = 0
    for p in fl["props"]:
        w, h, dep = F.psize(p["prop"])
        parts += F.PROPS[p["prop"]]["parts"]
        along_u = p["face"] in ("N", "S")
        hu, hd = (w / 2, dep / 2) if along_u else (dep / 2, w / 2)
        nm = p["of"]
        blk = byname.get(nm) or byname.get(nm.rsplit("_", 1)[0])
        if blk is None:
            msgs.append("prop %s of %s has no block" % (p["prop"], nm))
            continue
        if p["u"] - hu < blk["u0"] - 0.01 or p["u"] + hu > blk["u1"] + 0.01 or p["d"] - hd < blk["d0"] - 0.01 or p["d"] + hd > blk["d1"] + 0.01:
            msgs.append("prop %s of %s reaches out of its block" % (p["prop"], nm))
    R["take_hold"] = R["take_all"] / len(fl["items"])
    grid = S.Grid(fl)
    patrol = S.Patrol(fl["route"], R["guard_walk"], R["turn_rate"], R["fillet"])
    worst = 1e9
    for i in range(3000):
        gu, gd, h, _ = patrol.pose0(patrol.period * i / 3000)
        c = min(gu + U, U - gu, gd - D0, D - gd)
        for b in B:
            dx = max(b["u0"] - gu, 0, gu - b["u1"])
            dy = max(b["d0"] - gd, 0, gd - b["d1"])
            c = min(c, math.hypot(dx, dy))
        worst = min(worst, c)
    if worst < 1.75:
        msgs.append("his round comes within %.2f of a wall or a block (1.75 at least)" % worst)
    lamp_h = R["ceiling"] - 0.2 + 1.1
    lamps = []
    for (lu, ld) in fl["lamps"]:
        near = min(fl["outer"]["u"] - abs(lu), ld - 2.0, fl["outer"]["d1"] - ld)
        lamps.append(int(math.floor(2 * math.degrees(math.atan(0.9 * near / lamp_h)))))
    tall = sum(1 for b in B if b["h"] >= R["tall"] and not b.get("shell"))
    boxes = sum(1 for b in B if not b.get("shell"))
    # the building's parts, phase 1's sum (s4_shops.store_parts): the shell (M fronts 32 .. 34, R fronts 36 .. 38 among the
    # nine; 33 / 37 their middles) + the props' parts + one box a block + one spine a tall block
    shell = (32, 33, 34) if fl["kit"] == "M" else (36, 37, 38)
    return {"msgs": msgs, "prop_parts": parts, "blocks": boxes, "tall": tall, "clear": round(worst, 2), "cells": int(grid.free.sum()),
            "lamps": lamps, "period": round(patrol.period, 2), "length": round(patrol.length, 1),
            "parts": shell[1] + parts + boxes + tall, "parts_range": [shell[0] + parts + boxes + tall, shell[2] + parts + boxes + tall]}


def fingerprint(key, rr):
    # s1_emit.fingerprint's lines for one floor (its s1_results row `rr` given instead of read from S1's file)
    fl = F.FLOORS[key]
    R["take_hold"] = R["take_all"] / len(fl["items"])
    grid = S.Grid(fl)
    patrol = S.Patrol(fl["route"], R["guard_walk"], R["turn_rate"], R["fillet"])
    poses, lit, spots = [], [], []
    for k in range(24):
        t = patrol.period * k / 24 + 0.37
        gu, gd, h, walking = patrol.pose(t)
        poses.append([round(t, 4), round(float(gu), 4), round(float(gd), 4), round(float(S.wrap(h)), 3), bool(walking)])
    for k in range(12):
        t = patrol.period * k / 12 + 0.11
        gu, gd, h, _ = patrol.pose(t)
        v = grid.seen(gu, gd, h, grid.cu, grid.cd) & grid.free
        lit.append([round(t, 4), int(v.sum())])
    rng = np.random.default_rng(20261123)
    free_idx = np.argwhere(grid.free)
    for k in range(60):
        t = float(rng.uniform(0, patrol.period))
        c = tuple(free_idx[rng.integers(len(free_idx))])
        gu, gd, h, _ = patrol.pose(t)
        pu, pd = grid.pos(c)
        see = bool(grid.seen(gu, gd, h, np.array(pu), np.array(pd)))
        los = bool(grid.los((gu, gd), np.array(pu), np.array(pd)))
        spots.append([round(t, 4), pu, pd, see, los])
    share, ever, gap = S.coverage(grid, patrol)
    takes = []
    for i, t in enumerate(grid.take):
        takes.append([int(t.sum()), int((t & ~ever).sum())])
    return {
        "id": fl["id"], "N": fl["N"], "free": int(grid.free.sum()), "W": grid.W, "H": grid.H,
        "period": round(patrol.period, 4), "length": round(patrol.length, 3),
        "poses": poses, "lit": lit, "spots": spots,
        "ever_share": round(share, 4), "never_cells": int((grid.free & ~ever).sum()), "takes": takes,
        "door": [grid.pos(grid.door)[0], grid.pos(grid.door)[1]],
        "tour": rr["tour"], "hold": rr["take_hold"],
        "careful": {"mean": rr["careful"]["mean"], "min": rr["careful"]["min"], "max": rr["careful"]["max"], "runs": rr["careful"]["runs"]},
        "perfect": {"mean": rr["perfect"]["mean"], "min": rr["perfect"]["min"], "max": rr["perfect"]["max"]},
    }


def clean(x):
    if isinstance(x, dict):
        return {str(k): clean(v) for k, v in x.items()}
    if isinstance(x, (list, tuple)):
        return [clean(v) for v in x]
    if isinstance(x, np.bool_):
        return bool(x)
    if isinstance(x, np.integer):
        return int(x)
    if isinstance(x, np.floating):
        return float(x)
    if isinstance(x, np.ndarray):
        return x.tolist()
    return x


def main():
    s1 = json.load(open(os.path.join(TOOLS, "s1_data", "s1_results.json")))
    s2 = json.load(open(os.path.join(TOOLS, "s2_data", "s2_results.json")))
    s3 = json.load(open(os.path.join(TOOLS, "s3_data", "s3_results.json")))
    fp = json.load(open(os.path.join(TOOLS, "s1_data", "s1_fingerprint.json")))
    out = {"floors": {}, "fit": {}, "s1": {}, "s2": {}, "s3": {}, "compare": {}, "later": LATER}
    fails = []
    # the nine under the later take of 0.4 s (CHANGES 1): careful, quickest (S2's model), careless caught (S3's charge)
    nine = {}
    for key in S4.STANDING:
        o = P2.run_new(key)
        fl, hold, grid, patrol, light = P2.setup(key)
        holds = lambda k, hold=hold: P2.FIRST_SHARE * hold if k == 0 else P2.LATER_S  # noqa: E731
        new = [P3.careless3(grid, patrol, patrol.period * k / R["phases"], holds) for k in range(R["phases"])]
        nine[key] = {"careful": o["careful"].get("mean"), "quickest": o["perfect"].get("mean"), "charge_caught": sum(1 for r in new if r["result"] == "caught"),
                     "careful_s2": s2[key]["careful"]["mean"], "quickest_s2": s2[key]["perfect"]["mean"], "charge_caught_s3": s3[key]["new_caught"]}
        print("  the nine at a later take of %.2f s: %-11s careful %5.1f (S2's 0.21: %5.1f), quickest %5.1f (%5.1f), careless caught by the charge %d/8 (S3: %d)" % (
            LATER, key, nine[key]["careful"], nine[key]["careful_s2"], nine[key]["quickest"], nine[key]["quickest_s2"], nine[key]["charge_caught"], nine[key]["charge_caught_s3"]))
    out["nine_later"] = nine
    NINE["careful"] = (min(v["careful"] for v in nine.values()), max(v["careful"] for v in nine.values()))
    NINE["quickest"] = (min(v["quickest"] for v in nine.values()), max(v["quickest"] for v in nine.values()))
    NINE["charge_caught"] = (min(v["charge_caught"] for v in nine.values()), max(v["charge_caught"] for v in nine.values()))
    print("  the nine's ranges at %.2f s: careful %.1f .. %.1f, quickest %.1f .. %.1f, careless caught %d .. %d of 8" % (LATER, NINE["careful"][0], NINE["careful"][1],
          NINE["quickest"][0], NINE["quickest"][1], NINE["charge_caught"][0], NINE["charge_caught"][1]))
    for key in S4.OURS:
        f = fit(key)
        out["fit"][key] = f
        if f["msgs"]:
            fails += ["%s: %s" % (key, m) for m in f["msgs"]]
        fl = F.FLOORS[key]
        print("%-9s %-18s room %g x %g, N %d, %d blocks (%d tall), props %d parts -> the building %d parts (%d .. %d); round %.1f s / %.0f studs, clear %.2f, lamps %s: %s" % (
            key, fl["name"], 2 * fl["U"], fl["D"] - F.ROOM_D0, len(fl["items"]), f["blocks"], f["tall"], f["prop_parts"], f["parts"], f["parts_range"][0],
            f["parts_range"][1], f["period"], f["length"], f["clear"], f["lamps"], ("PROBLEMS: " + "; ".join(f["msgs"])) if f["msgs"] else "fits"))
    for key in S4.OURS:
        # S1's model (old holds): S1's row form
        r1, grid, patrol = S.run_floor(key, verbose=False)
        out["s1"][key] = r1
        # S2's (s2_pace's __main__ lines for one key)
        o = P2.run_new(key)
        fl, hold, grid, patrol, light = P2.setup(key)
        oc = [P2.careless2(grid, patrol, patrol.period * k / R["phases"], lambda _k: hold) for k in range(R["phases"])]
        o["old"] = {
            "careful": {k: r1["careful"][k] for k in ("mean", "min", "max", "runs")},
            "perfect": {k: r1["perfect"][k] for k in ("mean", "min", "max", "runs")},
            "careless_caught": sum(1 for c in oc if c["result"] == "caught"),
            "careless_caught_s1": sum(1 for c in r1["careless"] if c["result"] == "caught"),
        }
        out["s2"][key] = o
        # S3's (s3_pace.main's lines for one key)
        N = len(fl["items"])
        holds = lambda k: P2.FIRST_SHARE * hold if k == 0 else P2.LATER_S  # noqa: E731
        ph = R["phases"]
        old = [P2.careless2(grid, patrol, patrol.period * k / ph, holds) for k in range(ph)]
        new = [P3.careless3(grid, patrol, patrol.period * k / ph, holds, log=True) for k in range(ph)]
        sh = P3.floor_shares(grid, patrol)
        sh["worst_back"], sh["worst_back_at"] = P3.worst_back(grid, patrol)
        o3 = {"key": key, "id": fl["id"], "N": N, "period": patrol.period,
              "old": [{"result": r["result"], "seconds": r["seconds"], "events": r["events"]} for r in old],
              "new": [], "shares": sh}
        for k, r in enumerate(new):
            r["t0"] = round(patrol.period * k / ph, 4)
            o3["new"].append(r)
        o3["old_caught"] = sum(1 for r in old if r["result"] == "caught")
        o3["new_caught"] = sum(1 for r in new if r["result"] == "caught")
        o3["old_money"] = P3.careless_rows(key, old, N)
        o3["new_money"] = P3.careless_rows(key, new, N)
        o3["careful_s2"] = {k: o["careful"][k] for k in ("mean", "min", "max")}
        o3["charges"] = sum(len(r["charges"]) for r in new)
        o3["second_charges"] = sum(1 for r in new if len(r["charges"]) >= 2)
        out["s3"][key] = o3
        c, p = o["careful"], o["perfect"]
        D = DESIGN[key]
        cmp = {
            "careful": [c.get("mean"), D["careful"]], "careful_range": [c.get("min"), c.get("max"), D["careful_min"], D["careful_max"]],
            "quickest": [p.get("mean"), D["quickest"]], "careless_charge_caught": [o3["new_caught"], D["charge_caught"]],
            "land": [round(sh["land_share"], 3), D["land"]], "dodge0": [round(sh["dodge_0"], 3), D["dodge0"]], "dodge25": [round(sh["dodge_0.25"], 3), D["dodge25"]],
            "back": [round(sh["worst_back"], 1), D["back"]], "parts": [out["fit"][key]["parts"], D["parts"]], "noway": c["noway"],
            "careless_chase_caught": o["careless_caught"],
        }
        out["compare"][key] = cmp
        # the contract's rule: careful and quickest inside the nine's ranges or the design's own within 10 %
        def held(v, lo_hi, design):
            return v is not None and ((lo_hi[0] <= v <= lo_hi[1]) or abs(v - design) <= 0.1 * design)
        cmp["careful_held"] = held(c.get("mean"), NINE["careful"], D["careful"])
        cmp["quickest_held"] = held(p.get("mean"), NINE["quickest"], D["quickest"])
        cmp["caught_held"] = NINE["charge_caught"][0] <= o3["new_caught"] <= NINE["charge_caught"][1] or o3["new_caught"] == D["charge_caught"]
        if not (cmp["careful_held"] and cmp["quickest_held"] and cmp["caught_held"]):
            fails.append("%s: a number left the nine's range and the design's 10 %%: %s" % (key, cmp))
        if c["noway"]:
            fails.append("%s: %d careful starts with no way" % (key, c["noway"]))
        print("%-9s careful %s s (%s .. %s; design %.1f), quickest %s (design %.1f), no way %d/%d; careless: S2's chase %d/8, S3's CHARGE %d/8 caught (design %d); "
              "charge lines from %d spots land %.0f %% (design %.0f %%), dodged %.0f %% / %.0f %% (design %.0f / %.0f); back on his round within %.1f s (design %.1f)" % (
                  key, c.get("mean"), c.get("min"), c.get("max"), D["careful"], p.get("mean"), D["quickest"], c["noway"], len(c["runs"]), o["careless_caught"],
                  o3["new_caught"], D["charge_caught"], sh["spots"], 100 * sh["land_share"], 100 * D["land"], 100 * sh["dodge_0"], 100 * sh["dodge_0.25"],
                  100 * D["dodge0"], 100 * D["dodge25"], sh["worst_back"], D["back"]))
        for r in new:
            print("            careless start %5.1f: %-12s %5.1f s  %s" % (r["t0"], r["result"], r["seconds"], ", ".join("%s@%.1f" % (e[0], e[1]) for e in r["events"] if e[0] != "take")))
    # the store farmer with the two (S2's per_hour: the quickest thief per shop)
    qs2 = {k: s2[k]["perfect"]["mean"] for k in S4.STANDING}
    bS, kS, rS = P2.per_hour(qs2)
    print("THE STORE FARMER (S2's model) with S2's later take of 0.21 s, the nine: rotating %d shops $%d" % (kS, rS))
    out["farmer_s2"] = [kS, rS]
    quick = {k: nine[k]["quickest"] for k in S4.STANDING}
    care = {k: nine[k]["careful"] for k in S4.STANDING}
    b0, k0, r0 = P2.per_hour(quick)
    c0 = P2.per_hour(care)
    for key in S4.OURS:
        quick[key] = out["s2"][key]["perfect"]["mean"]
        care[key] = out["s2"][key]["careful"]["mean"]
    b1, k1, r1_ = P2.per_hour(quick)
    c1 = P2.per_hour(care)
    out["farmer"] = {"quickest_today": [k0, r0], "quickest_with": [k1, r1_], "careful_today": [c0[1], c0[2]], "careful_with": [c1[1], c1[2]]}
    print("THE STORE FARMER (S2's model) at a later take of %.2f s: quickest rotating %d shops $%d -> with the two %d shops $%d; careful $%d -> $%d" % (LATER, k0, r0, k1, r1_, c0[2], c1[2]))
    # the run data: S1's / S2's / S3's files + the two (the nine's rows copied as they are)
    os.makedirs(DATA, exist_ok=True)
    for name, base, add in (("s1_results.json", s1, out["s1"]), ("s2_results.json", s2, out["s2"]), ("s3_results.json", s3, out["s3"])):
        merged = dict(base)
        for k, v in add.items():
            assert k not in merged
            merged[k] = v
        json.dump(clean(merged), open(os.path.join(DATA, name), "w"))
    fp2 = dict(fp)
    for key in S4.OURS:
        fp2[key] = fingerprint(key, out["s1"][key])
    json.dump(clean(fp2), open(os.path.join(DATA, "s1_fingerprint.json"), "w"))
    out["fails"] = fails
    json.dump(clean({k: v for k, v in out.items() if k not in ("s1", "s3")}), open(os.path.join(HERE, "s4_sims.json"), "w"))
    print("written gen/s4_sims.json and gen/data/ (s1_results, s2_results, s3_results, s1_fingerprint: the nine's rows + the two)")
    print("RESULT: %d problems" % len(fails))
    for f in fails:
        print("  FAIL " + f)
    sys.exit(1 if fails else 0)


if __name__ == "__main__":
    main()
