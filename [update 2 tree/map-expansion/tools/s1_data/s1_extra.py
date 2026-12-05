# s1_extra.py  (contract S1, phase 1): the checks behind three lines of the design note.
#   1. the guard's round keeps clear of every wall and block (he is a body 1.2 across the shoulders)
#   2. the careless thief from 24 moments of the round in each shop: caught or out, and how far from the door he was
#      (by foot) when the "!" came up
#   3. sight spot checks: seen in the open, unseen behind a tall shelf, the low counter hides nobody
#   python -I s1_extra.py
import math
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import s1_floors as F  # noqa: E402
import s1_sim as S  # noqa: E402

R = F.RULES
for key, fl in F.FLOORS.items():
    R["take_hold"] = R["take_all"] / len(fl["items"])
    grid = S.Grid(fl)
    patrol = S.Patrol(fl["route"], R["guard_walk"], R["turn_rate"], R["fillet"])
    # 1. clearance
    worst = 1e9
    U, D0, D = fl["U"], F.ROOM_D0, fl["D"]
    for i in range(2000):
        gu, gd, h, _ = patrol.pose0(patrol.period * i / 2000)
        c = min(gu + U, U - gu, gd - D0, D - gd)
        for b in fl["blocks"]:
            dx = max(b["u0"] - gu, 0, gu - b["u1"])
            dy = max(b["d0"] - gd, 0, gd - b["d1"])
            c = min(c, math.hypot(dx, dy))
        worst = min(worst, c)
    print("%-9s round %.1f s, %.0f studs; never nearer than %.2f to a wall or a block" % (key, patrol.period, patrol.length, worst))
    # 2. careless thieves
    dist_door = S.bfs(grid.free, grid.door)
    rows = []
    for k in range(24):
        lg = S.careless(grid, patrol, patrol.period * k / 24)
        seen = [e for e in lg["events"] if e[0] == "seen"]
        dd = None
        gg = None
        if seen:
            pos, gpos = seen[0][3], seen[0][4]
            dd = float(dist_door[grid.cell(pos[0], pos[1])])
            gg = math.hypot(pos[0] - gpos[0], pos[1] - gpos[1])
        rows.append((lg["result"], dd, gg, seen[0][2] if seen else None, lg["seconds"]))
    caught = [r for r in rows if r[0] == "caught"]
    out = [r for r in rows if r[0].startswith("out") and r[1] is not None]
    clean = [r for r in rows if r[0].startswith("out") and r[1] is None]
    print("   careless x 24: caught %d, out after being seen %d, never seen %d" % (len(caught), len(out), len(clean)))
    if caught:
        print("     caught: door %.0f .. %.0f studs away by foot at the \"!\" (mean %.0f), the guard %.0f .. %.0f away, holding %.1f items on average, after %.0f s on average" % (
            min(r[1] for r in caught), max(r[1] for r in caught), np.mean([r[1] for r in caught]), min(r[2] for r in caught), max(r[2] for r in caught),
            np.mean([r[3] for r in caught]), np.mean([r[4] for r in caught])))
    if out:
        print("     out:    door %.0f .. %.0f studs away by foot at the \"!\" (mean %.0f), the guard %.0f .. %.0f away, holding %.1f items on average" % (
            min(r[1] for r in out), max(r[1] for r in out), np.mean([r[1] for r in out]), min(r[2] for r in out), max(r[2] for r in out), np.mean([r[3] for r in out])))
    # 3. sight spot checks on this floor: a point 10 ahead of him in the open; a point behind the nearest tall block
    tall = [b for b in fl["blocks"] if b["h"] >= R["tall"] and b["kind"] not in ("wallshelf", "fridge")]
    low = [b for b in fl["blocks"] if b["h"] < R["tall"]]
    ok = 0
    tests = 0
    for b in tall[:3]:
        # he stands 6 off the block's west face looking east at it; a body 2 beyond its east face
        gu, gd = b["u0"] - 6, (b["d0"] + b["d1"]) / 2
        pu, pd = b["u1"] + 2, (b["d0"] + b["d1"]) / 2
        if abs(gu) < U and abs(pu) < U:
            tests += 1
            ok += int(not bool(grid.seen(gu, gd, 0.0, np.array(pu), np.array(pd))))
    for b in low[:2]:
        # across its narrow side: he 5 before it, a body 2 beyond it
        if b["u1"] - b["u0"] <= b["d1"] - b["d0"]:
            gu, gd, pu, pd, hd = b["u0"] - 5, (b["d0"] + b["d1"]) / 2, b["u1"] + 2, (b["d0"] + b["d1"]) / 2, 0.0
        else:
            gu, gd, pu, pd, hd = (b["u0"] + b["u1"]) / 2, b["d0"] - 5, (b["u0"] + b["u1"]) / 2, b["d1"] + 2, 90.0
        # (only where a body can stand beyond it: not when a tall block is right behind the low one)
        if abs(gu) < U and abs(pu) < U and gd > F.ROOM_D0 and pd < fl["D"] and grid.free[grid.cell(pu, pd)]:
            tests += 1
            ok += int(bool(grid.seen(gu, gd, hd, np.array(pu), np.array(pd))))
    # nobody is seen without an item: the rule is the server's (it looks only at carriers); here: the careless thief's
    # meter never moves before his first take (s1_sim.careless: `carrying > 0 and see`)
    print("   sight spot checks: %d of %d as the rule says (unseen behind a tall block, seen over a low one)" % (ok, tests))
