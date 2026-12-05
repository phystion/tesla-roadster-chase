# s4_shops.py  (contract S4, phase 1, 2026-11-24): HALO CITY'S TWO SHOPS as floors in S1's own data form (s1_floors.Shop:
# props of the vetted StoreIntake list, blocks, N items, the guard's round), fitted (s1_fit's rules) and proven with the
# standing models under TODAY'S rules: S2's takes (tools/s2_pace.py: first hold 0.75 x 24 / N, later takes 0.21 s; the
# careful and the quickest thief) and S3's charge (tools/s3_pace.py: the careless thief against the straight charge; the
# charge lines from every spot he can see a carrier at). S1's, S2's and S3's files are imported, never changed.
#   python -I -B s4_shops.py            both floors: the numbers (stdout) + s4_shops.json (what s4_plan.py draws)
# THE FRAME is every store's: u across the shop (to the right of someone facing the door from the street), d into it from
# the sidewalk's inner edge, heights over the floor; angles 0 = +u, 90 = +d. Both Halo lots face NORTH onto Aero East:
# +u = west (-X), +d = south (+Z) in the world (BankHeist / build_stores' frameOf with front (0, 0, -1)).
import json
import math
import os
import sys

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
TOOLS = os.path.normpath(os.path.join(HERE, ".."))
sys.path.insert(0, os.path.join(TOOLS, "s1_data"))
sys.path.insert(0, TOOLS)
import s1_floors as F  # noqa: E402
import s1_sim as S  # noqa: E402
import s2_pace as P2  # noqa: E402
import s3_pace as P3  # noqa: E402

R = F.RULES
wp, LOOK, Shop = F.wp, F.LOOK, F.Shop
STANDING = list(F.FLOORS.keys())  # the nine, before ours are added
LOT = {"u0": -25.0, "u1": 25.0, "d0": 0.0, "d1": 50.0}  # the Z5 lots: 50 x 50, the front on the sidewalk's inner edge

# ---- A. ROBOT WORKS (halo1, Shop 1's lot): THE CLEAN ROOM. A room inside the room: four shelf walls facing in, a doorway
# at two opposite corners; a corridor runs all round it between it and the wall shelves. He walks the ring and looks in
# through each doorway once a round; the clean room is a safe pocket between his looks, the ring is where you dodge him.
s = Shop("robots", "halo1", "ROBOT WORKS", "Halo City", "robots and their parts", 20.5, 42.0, "M", "robots", "phone")
cS = s.row("CleanS", "Shelf", -8.97, 16.0, 3, "u", "N")           # the clean room's front wall, goods facing in (+d)
cN = s.row("CleanN", "Shelf", -8.97, 30.62, 3, "u", "S")          # its back wall, goods facing in (-d)
cW = s.row("CleanW", "Shelf", -12.35, 19.38, 1, "d", "E")         # its west wall: one module, the doorway north of it
cE = s.row("CleanE", "Shelf", 8.97, 24.64, 1, "d", "W")           # its east wall: one module, the doorway south of it
wl = s.row("WallShelfL", "Shelf", -20.5, 20.68, 3, "d", "E")      # the shop's side walls, goods facing the corridor; they
wr = s.row("WallShelfR", "Shelf", 17.12, 24.06, 3, "d", "W")       # end on the back shelves' line or the back wall: no pocket
bk = s.row("BackShelves", "Shelf", -20.5, 38.62, 6, "u", "S")     # the back wall (six modules from the west corner: no pocket)
desk = s.one("Counter", "Desk02", 10.5, 5.6, "N", "counter")      # the counter and till, right of the door
bench = s.one("Bench", "Desk02", -18.5, 6.0, "N", "low")           # a low workbench in the front-left corner (the workbench wish: section 2)
s.on("robot", cN, 1)          # inside the clean room
s.on("robot", cS, 0)
s.on("robot", cE, 0)
s.on("robot", wl, 1)          # the corridor
s.on("robot", wr, 1)
s.on("robot", bk, 1)
s.on("robot", bk, 3)
s.on("till", desk, top=True)  # on the counter
s.route(wp(-14.74, 12.4), wp(-14.74, 27.99, look=LOOK(0, 0.8)), wp(-14.74, 36.31), wp(14.74, 36.31), wp(14.74, 22.0, look=LOOK(180, 0.8)),
        wp(14.74, 12.4))
s.done(22.5, dict(LOT), 0.0, (14.25, 7.5), [(-10.25, 11.0), (10.25, 11.0), (0.0, 36.0)])

# ---- B. BALLOON OUTFITTER (halo2, Shop 2's lot): THE BASKET FIELD. The middle of the shop is a field of low balloon
# baskets (he sees over them: no hiding in the field) with two tall gas-cylinder stands; the gear racks line the walls.
# Every basket ENDS his charge (a block of any height stops the line: Shared/StoreGuard.chargeLine): the shop where you are
# easily seen and hard to catch, the other way round from the clean room.
s = Shop("balloons", "halo2", "BALLOON OUTFITTER", "Halo City", "hot-air balloon gear", 20.5, 42.0, "R", "balloons", "compass")
bL = s.row("RackL", "Shelf", -20.5, 13.5, 3, "d", "E")
bR = s.row("RackR", "Shelf", 17.12, 13.5, 3, "d", "W")
bB = s.row("RackBack", "Shelf", -11.96, 38.62, 4, "u", "S")
baskets = []
for nm, u0, d0 in (("Basket1", -12.5, 14.0), ("Basket2", -1.92, 14.0), ("Basket3", 8.66, 14.0),
                   ("Basket4", -12.5, 26.0), ("Basket5", -1.92, 26.0), ("Basket6", 8.66, 26.0)):
    baskets.append(s.one(nm, "Desk02", u0, d0, "E", "basket", turned=True))  # a basket stand-in: 3.84 x 7.5, 3.72 tall (low)
desk = s.one("Counter", "Desk02", -18.5, 5.5, "N", "counter")
s.on("balloon", bL, 1)
s.on("balloon", bR, 1)
s.on("balloon", bB, 0)
s.on("balloon", bB, 3)
s.on("balloon", baskets[0], top=True)
s.on("balloon", baskets[4], top=True)
s.on("balloon", baskets[2], top=True)
s.on("till", desk, top=True)
s.route(wp(14.81, 11.2), wp(-14.81, 11.2, look=LOOK(90, 0.8)), wp(-14.81, 36.06), wp(14.81, 36.06), wp(14.81, 23.75, look=LOOK(180, 0.8)))
s.done(22.5, dict(LOT), 0.0, (-14.75, 7.4), [(-10.25, 12.0), (10.25, 12.0), (0.0, 34.0)])

OURS = ["robots", "balloons"]


def fit(key):
    # s1_fit.py's checks, line for line, on one floor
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
    return {"msgs": msgs, "prop_parts": parts, "blocks": boxes, "tall": tall, "clear": round(worst, 2), "cells": int(grid.free.sum()),
            "lamps": lamps, "period": round(patrol.period, 2), "length": round(patrol.length, 1)}


def store_parts(key, f):
    # the building's parts as S1's builder lays them: the props' parts + one invisible box per block + one spine per tall
    # block + the shell (front kit pieces, walls, roof, the see-through panes, sign band, door, frame part). The shell, read
    # back from S1.md's counts of the standing shops by the same sum: M fronts (W D W) 32 .. 34 (Mini Mart 32, Surf 32, Fish
    # 34, Jeweler 34), R fronts (W P D P) 36 .. 38 (Aviator 36, Electronics 36, Ski 37, Pawn 38): the middles taken.
    fl = F.FLOORS[key]
    shell = 33 if fl["kit"] == "M" else 37
    return shell + f["prop_parts"] + f["blocks"] + f["tall"]


def per_hour(times):
    return P2.per_hour(times)


def main():
    out = {"floors": {}, "sim": {}}
    for key in OURS:
        f = fit(key)
        f["parts"] = store_parts(key, f)
        fl = F.FLOORS[key]
        out["floors"][key] = fl
        print("%-9s %-18s room %g x %g, N %d, %d blocks (%d tall), props %d parts -> the building about %d parts; round %.1f s / %.0f studs, clear %.2f, lamps %s %s" % (
            key, fl["name"], 2 * fl["U"], fl["D"] - F.ROOM_D0, len(fl["items"]), f["blocks"], f["tall"], f["prop_parts"], f["parts"], f["period"], f["length"],
            f["clear"], f["lamps"], ("PROBLEMS: " + "; ".join(f["msgs"])) if f["msgs"] else "fits"))
        out["sim"][key] = {"fit": f}
    for key in OURS:
        o = P2.run_new(key)
        fl, hold, grid, patrol, light = P2.setup(key)
        N = len(fl["items"])
        holds = lambda k: P2.FIRST_SHARE * hold if k == 0 else P2.LATER_S  # noqa: E731
        ph = R["phases"]
        new = [P3.careless3(grid, patrol, patrol.period * k / ph, holds, log=True) for k in range(ph)]
        sh = P3.floor_shares(grid, patrol)
        sh["worst_back"], sh["worst_back_at"] = P3.worst_back(grid, patrol)
        share, ever, gap = S.coverage(grid, patrol)
        o["charge"] = [{"result": r["result"], "seconds": r["seconds"], "events": r["events"], "charges": r.get("charges", [])} for r in new]
        o["charge_caught"] = sum(1 for r in new if r["result"] == "caught")
        o["shares"] = sh
        o["coverage"] = {"lit_share": round(share, 3), "never": int((grid.free & ~ever).sum())}
        o["money_careless"] = P3.careless_rows(key, new, N)
        out["sim"][key].update(o)
        c, p = o["careful"], o["perfect"]
        print("%-9s N %d  hold %.2f (first %.2f)  careful %s s (%s .. %s), no way %d/%d   quickest %s s   careless: chase %d/8, CHARGE %d/8 caught   lit %.0f %% of the floor at some moment (%d cells never)" % (
            key, N, hold, P2.FIRST_SHARE * hold, c.get("mean"), c.get("min"), c.get("max"), c["noway"], len(c["runs"]), p.get("mean"),
            o["careless_caught"], o["charge_caught"], 100 * share, o["coverage"]["never"]))
        print("          charge lines from %d spots: land %.0f %%, dodged %.0f %% moving at once / %.0f %% 0.25 s late; ends %s; back on his round within %.1f s" % (
            sh["spots"], 100 * sh["land_share"], 100 * sh["dodge_0"], 100 * sh["dodge_0.25"], sh["ends"], sh["worst_back"]))
        for r in new:
            print("            careless start: %-12s %5.1f s  %s" % (r["result"], r["seconds"], ", ".join("%s@%.1f" % (e[0], e[1]) for e in r["events"] if e[0] != "take")))
    # THE STORE FARMER with these two added (S2's per_hour: the quickest thief per shop; the fewest quickest shops whose cycles
    # cover the 10-minute wait)
    s2 = json.load(open(os.path.join(TOOLS, "s2_data", "s2_results.json")))
    quick = {k: s2[k]["perfect"]["mean"] for k in STANDING}
    care = {k: s2[k]["careful"]["mean"] for k in STANDING}
    b0, k0, r0 = per_hour(quick)
    c0 = per_hour(care)
    for key in OURS:
        quick[key] = out["sim"][key]["perfect"]["mean"]
        care[key] = out["sim"][key]["careful"]["mean"]
    b1, k1, r1 = per_hour(quick)
    c1 = per_hour(care)
    out["farmer"] = {"quickest_today": [k0, r0], "quickest_with": [k1, r1], "careful_today": [c0[1], c0[2]], "careful_with": [c1[1], c1[2]],
                     "per_shop_quickest": {k: round(v) for k, v in b1.items()}, "quick": quick, "care": care}
    print("THE STORE FARMER (S2's model): quickest rotating %d shops $%d -> with Halo's two %d shops $%d; careful rotating $%d -> $%d" % (k0, r0, k1, r1, c0[2], c1[2]))
    print("  per shop (quickest): %s" % {k: round(v) for k, v in b1.items()})
    path = os.path.join(HERE, "s4_shops.json")

    def clean(x):
        if isinstance(x, dict):
            return {str(k): clean(v) for k, v in x.items()}
        if isinstance(x, (list, tuple)):
            return [clean(v) for v in x]
        if isinstance(x, (np.integer,)):
            return int(x)
        if isinstance(x, (np.floating,)):
            return float(x)
        if isinstance(x, np.ndarray):
            return x.tolist()
        return x
    with open(path, "w") as fh:
        json.dump(clean(out), fh)
    print("written", path)


if __name__ == "__main__":
    main()
