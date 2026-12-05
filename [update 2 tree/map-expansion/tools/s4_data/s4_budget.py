# s4_budget.py  (contract S4, phase 1, 2026-11-24): THE PART DIET AND THE LIGHTS. What the bank and two shops add and what
# the district gives up, at every point of the coordinator's 128-stud grid (reports/S4_measured_in_studio.txt): parts and
# lights within 1,024 studs (flat) against the caps 12,500 / 165. Files only.
#   python -I -B s4_budget.py            the tables (stdout) + s4_budget.json (what s4_plan.py draws)
# A thing counts at its own position (a building at its middle, as the measure's rows are), a new building at its lot's
# middle. Today's counts are the measure's; everything else is added to or taken from them.
# THE LIGHT RULE (the contract): no point over 165 today may rise; a point at or under 165 may rise to 165. A light drawn by
# a CLIENT only within R studs of its place (as the banks' beams, items and alarm lamp are today) counts only at points
# within R of that place.
import json
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import s4_common as C  # noqa: E402

TARGET = 12400  # mine: 100 under the cap on the 128 grid (a peak between grid points; the builder measures finer)
GREEN_LOT = (12230.0, -4479.0)  # mine: shop 2 moved into HALO GREEN's south half (section 4.3 of the design)
# mine: the bank's = BankHeist.Near (its rooms show nowhere outside: the kit's ground-floor glass is opaque); a shop's 300,
# so its lit windows come on well before you reach it (a shop's panes are see-through)
CLIENT_R = {"bank": 170.0, "shop1": 300.0, "shop2": 300.0}


def lean_bank_parts():
    # THE HALO CITY BANK'S SHELL (s4_design section 1.4): the standing bank's 324, less what the halo shell does not lay,
    # plus what it lays instead. Kit part counts from 78_citykit.lua's PIECES table (family D; E's plain panels as D's).
    kit_ground = 2 + 3 * 5 + 4 * 2 + 2 * 2 + 4 * 5             # y 0: Bot_7, 3 x Bot_15_Window, E walls (4 + 2), 4 corners
    kit_upper = 2 * (7 * 4 + 4 * 4 + (4 + 3 * 4) + 4 + 4 * 4)    # y 15 and y 30: W 7, S 4, E 30 + 3 x 7.5, N 30, 4 corners
    kit_cap = 4 + 1 + 4 + 1 + 4                                 # y 45: W 4, S 1, E 4 (open side), N 1, 4 corners
    classical = 4 * 3 + 1 + 2 + 1 + 2 + 1                       # columns (base, shaft, cap) x 4, beam, 2 returns, cornice, 2 pediment, medallion
    halo_upper = 4 + 16 + 4 + 4                                 # 4 glass curtain panes, 16 fins, 4 storey bands, 4 parapet caps
    halo_crown = 1 + 4                                          # THE HALO: one ring (a union, the builder's ring()) on 4 masts
    halo_front = 2 + 1                                          # a canopy over the porch on two slim piers
    lean = 324 - kit_upper - kit_cap - classical + halo_upper + halo_crown + halo_front
    return {"standard": 324, "kit_ground": kit_ground, "kit_upper": kit_upper, "kit_cap": kit_cap, "classical": classical,
            "halo_upper": halo_upper, "halo_crown": halo_crown, "halo_front": halo_front, "lean": lean,
            "kit_total_est": kit_ground + kit_upper + kit_cap, "kit_total_measured": 231 + 4}


def count_at(p, items, key="n"):
    n = 0
    for it in items:
        r = it.get("r", C.REACH)
        if C.dist(p, (it["x"], it["z"])) <= r:
            n += it[key]
    return n


def evaluate(name, adds, takes, light_adds, light_takes):
    rows = []
    for (x, z, p, l) in C.GRID:
        ap, tp = count_at((x, z), adds), count_at((x, z), takes)
        al, tl = count_at((x, z), light_adds), count_at((x, z), light_takes)
        rows.append({"x": x, "z": z, "today": [p, l], "add": [ap, al], "take": [tp, tl], "after": [p + ap - tp, l + al - tl]})
    return rows


def lights_ok(rows):
    bad = []
    for r in rows:
        t = r["today"][1]
        allow = 0 if t >= C.CAP_LIGHTS else C.CAP_LIGHTS - t
        if r["add"][1] - r["take"][1] > allow:
            bad.append(r)
    return bad


def lot_clearing(shop2_at):
    # what stands on each lot today and goes to the record with the build (the measure's rows: a Lot paving, benches, trees)
    out = []
    boxes = {"bank": (12167, 12217, -4664, -4584), "shop1": (12359, 12409, -4504, -4454),
             "shop2": (shop2_at[0] - 25, shop2_at[0] + 25, shop2_at[1] - 25, shop2_at[1] + 25)}
    for r in C.THINGS:
        if not r["f"].startswith("MXLand.DistrictH."):
            continue
        if r["f"].endswith("Sidewalks"):
            continue
        for k, (x0, x1, z0, z1) in boxes.items():
            if x0 - 0.5 <= r["x"] <= x1 + 0.5 and z0 - 0.5 <= r["z"] <= z1 + 0.5:
                if r["n"] == "Lot" and k == "shop2" and abs(r["x"] - 11800) > 1:
                    continue
                if r["n"] == "Lot" and k == "shop2" and shop2_at != (11800.0, -4479.0):
                    continue  # (the Z5 shop-2 lot stays a paved square when the shop moves)
                out.append({"x": r["x"], "z": r["z"], "n": r["parts"], "what": "%s %s" % (r["f"].split(".")[-1], r["n"]), "lot": k})
    return out


def plan(name, bank, shop1, shop2, shop2_at, client_lamps, lamp_order, kits_pool, lamps):
    L = C.LOTS
    at = {"bank": L["bank"]["c"], "shop1": L["shop1"]["c"], "shop2": shop2_at}
    adds = [{"x": at["bank"][0], "z": at["bank"][1], "n": bank[0]}, {"x": at["shop1"][0], "z": at["shop1"][1], "n": shop1[0]},
            {"x": at["shop2"][0], "z": at["shop2"][1], "n": shop2[0]}]
    light_adds = []
    for k, (p, l) in (("bank", bank), ("shop1", shop1), ("shop2", shop2)):
        if client_lamps.get(k):
            light_adds.append({"x": at[k][0], "z": at[k][1], "n": l, "r": CLIENT_R[k]})
        else:
            light_adds.append({"x": at[k][0], "z": at[k][1], "n": l})
    takes = lot_clearing(shop2_at)
    # street lamps out, one for every light the three add where the rule binds (the order given: "west" = farthest from the
    # green first, so the green and the lots keep theirs)
    taken_l, lamp_parts = [], []
    rows = evaluate(name, adds, takes, light_adds, taken_l)
    pool = list(lamps)
    if lamp_order == "west":
        pool.sort(key=lambda l: -C.dist((l["x"], l["z"]), (12288, -4544)))
    while lights_ok(rows) and pool:
        bad = lights_ok(rows)
        best = None
        for l in pool:
            if all(C.dist((r["x"], r["z"]), (l["x"], l["z"])) <= C.REACH for r in bad):
                best = l
                break
        if best is None:
            best = max(pool, key=lambda l: sum(1 for r in bad if C.dist((r["x"], r["z"]), (l["x"], l["z"])) <= C.REACH))
        pool.remove(best)
        taken_l.append({"x": best["x"], "z": best["z"], "n": 1, "chain": best["chain"]})
        lamp_parts.append({"x": best["x"], "z": best["z"], "n": 3})
        rows = evaluate(name, adds, takes + lamp_parts, light_adds, taken_l)
    # the kit buildings' detail: the fewest, chosen by what they free where a point is over TARGET, to the kit's own cap
    chosen, remaining = [], list(kits_pool)
    while [r for r in rows if r["after"][0] > TARGET] and remaining:
        over = [r for r in rows if r["after"][0] > TARGET]
        best, gain = None, -1
        for k in remaining:
            g = sum(min(k["n"], r["after"][0] - TARGET) for r in over if C.dist((r["x"], r["z"]), (k["x"], k["z"])) <= C.REACH)
            if g > gain:
                best, gain = k, g
        if gain <= 0:
            break
        chosen.append(best)
        remaining.remove(best)
        rows = evaluate(name, adds, takes + lamp_parts + chosen, light_adds, taken_l)
    return {"name": name, "rows": rows, "adds": adds, "light_adds": light_adds, "lot_clearing": takes, "lamps_out": taken_l,
            "kits": [{"id": k["id"], "x": k["x"], "z": k["z"], "frees": k["n"], "parts": k["parts"], "own": k["own"]} for k in chosen],
            "shop2_at": shop2_at, "client_lamps": client_lamps}


def summary(P):
    rows = P["rows"]
    mp = max(rows, key=lambda r: r["after"][0])
    bad = lights_ok(rows)
    return {"most_parts": mp["after"][0], "most_at": (mp["x"], mp["z"]), "over_target": sum(1 for r in rows if r["after"][0] > TARGET),
            "over_cap": sum(1 for r in rows if r["after"][0] > C.CAP_PARTS), "light_rule_broken": len(bad),
            "lamps_out": len(P["lamps_out"]), "kits": len(P["kits"]), "kit_parts": sum(k["frees"] for k in P["kits"]),
            "lot_parts": sum(t["n"] for t in P["lot_clearing"]), "most_lights_rise": max(r["add"][1] - r["take"][1] for r in rows)}


def main():
    LB = lean_bank_parts()
    lamps = C.lamps()
    kits = [{"x": k["x"], "z": k["z"], "n": k["parts"] - k["own"], "id": k["id"], "parts": k["parts"], "own": k["own"]} for k in C.kit_rows()]
    shops = json.load(open(os.path.join(C.HERE, "s4_shops.json")))
    p1 = shops["sim"]["robots"]["fit"]["parts"]
    p2 = shops["sim"]["balloons"]["fit"]["parts"]
    bank_lean = (LB["lean"], 8)
    z5_shop2 = (11800.0, -4479.0)
    plans = [
        plan("0: the standing kinds on the Z5 lots, nothing taken", (324, 8), (98, 4), (98, 4), z5_shop2, {}, None, [], []),
        plan("A (RECOMMENDED): lean bank, the two shops, room lamps drawn by the client, shop 2 in HALO GREEN", bank_lean, (p1, 3), (p2, 3), GREEN_LOT,
             {"bank": True, "shop1": True, "shop2": True}, "west", kits, lamps),
        plan("B: as A, shop 2 on its Z5 lot with its own 3 lamps (3 street lamps out)", bank_lean, (p1, 3), (p2, 3), z5_shop2,
             {"bank": True, "shop1": True}, "west", kits, lamps),
        plan("C: no client lamps: every room lamp a server light, the Z5 lots (street lamps out, west first)", bank_lean, (p1, 3), (p2, 3), z5_shop2,
             {}, "west", kits, lamps),
        plan("D: as A with the standing bank (324 parts)", (324, 8), (p1, 3), (p2, 3), GREEN_LOT,
             {"bank": True, "shop1": True, "shop2": True}, "west", kits, lamps),
    ]
    out = {"lean_bank": LB, "lamps": lamps, "plans": [], "target": TARGET, "green_lot": GREEN_LOT, "client_r": CLIENT_R,
           "shop_parts": {"robots": p1, "balloons": p2}}
    for P in plans:
        s = summary(P)
        P["summary"] = s
        out["plans"].append(P)
        print("\n%s\n  most parts after %d at (%d, %d); grid points over %d: %d, over 12,500: %d; light rule broken at %d points; "
              "street lamps out %d; kit buildings to the kit's own cap %d (frees %d); lot clearing frees %d" % (
                  P["name"], s["most_parts"], s["most_at"][0], s["most_at"][1], TARGET, s["over_target"], s["over_cap"], s["light_rule_broken"],
                  s["lamps_out"], s["kits"], s["kit_parts"], s["lot_parts"]))
        for r in sorted(P["rows"], key=lambda r: -r["today"][0])[:8]:
            print("   (%5d, %5d) today %5d / %3d  +%4d / +%2d  -%4d / -%2d  -> %5d / %3d" % (
                r["x"], r["z"], r["today"][0], r["today"][1], r["add"][0], r["add"][1], r["take"][0], r["take"][1], r["after"][0], r["after"][1]))
        if P["kits"]:
            print("   kit buildings:", [(k["id"], k["parts"], k["own"]) for k in P["kits"]])
        if P["lamps_out"]:
            print("   street lamps out:", [(l["chain"], round(l["x"]), round(l["z"])) for l in P["lamps_out"]])
        print("   lot clearing:", [(t["lot"], t["what"], t["n"]) for t in P["lot_clearing"]])
    print("\nTHE HALO CITY BANK'S SHELL:", LB)
    # the levers within 1,024 of the dense points (for the report)
    lev = {}
    for (x, z, p, l) in C.GRID:
        if p >= 12000:
            lev["%d,%d" % (x, z)] = {
                "kit_buildings_to_own_cap_all": count_at((x, z), kits),
                "trees_all": count_at((x, z), [{"x": t[0], "z": t[1], "n": 3 if t[3] == "Tree3" else 2} for t in C.LAYOUT["trees"]]),
                "street_lamps_all": count_at((x, z), [{"x": q["x"], "z": q["z"], "n": 3} for q in lamps]),
                "sidewalk_parts": count_at((x, z), [{"x": r["x"], "z": r["z"], "n": 1} for r in C.THINGS if r["f"].endswith("Sidewalks")]),
            }
    out["levers"] = lev
    print("levers within 1,024 of the dense points:", lev)
    with open(os.path.join(C.HERE, "s4_budget.json"), "w") as f:
        json.dump(out, f)
    print("written s4_budget.json")


if __name__ == "__main__":
    main()
