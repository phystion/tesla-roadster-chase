# s1_fit.py  (contract S1, phase 2): does every floor of s1_floors.FLOORS FIT? Run before the sim.
#   every block inside its room; no two blocks overlap; every prop's box inside the block it belongs to; his round keeps
#   1.75 off every wall and block; the door's cell is free; every item can be taken from somewhere; the part count of the
#   furniture; the lamps' cones end inside the walls.
#   python -I s1_fit.py
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import s1_floors as F  # noqa: E402
import s1_sim as S  # noqa: E402

R = F.RULES
bad = 0
for key, fl in F.FLOORS.items():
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
    # the props inside their blocks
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
    boxes = sum(1 for b in B if not b.get("shell"))
    shell = sum(1 for b in B if b.get("shell"))
    R["take_hold"] = R["take_all"] / len(fl["items"])
    try:
        grid = S.Grid(fl)
    except AssertionError as e:
        msgs.append(str(e))
        grid = None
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
    # the lamps: a down cone from 0.2 under the ceiling; its foot at the ground (1.1 under the floor) must end inside the
    # nearest outer wall face
    lamp_h = R["ceiling"] - 0.2 + 1.1
    lamps = []
    for (lu, ld) in fl["lamps"]:
        near = min(fl["outer"]["u"] - abs(lu), ld - 2.0, fl["outer"]["d1"] - ld)
        ang = int(math.floor(2 * math.degrees(math.atan(0.9 * near / lamp_h))))
        lamps.append(ang)
    n_free = int(grid.free.sum()) if grid else 0
    print("%-12s %-15s room %g x %g, N %d, %d blocks (%d boxes + %d shell), %d props = %d parts, round %.1f s / %.0f studs, clear %.2f, %d cells, lamps %s" % (
        key, fl["name"], 2 * U, D - D0, len(fl["items"]), len(B), boxes, shell, len(fl["props"]), parts, patrol.period, patrol.length, worst, n_free, lamps))
    for m in msgs:
        bad += 1
        print("    PROBLEM: " + m)
print("problems:", bad)
