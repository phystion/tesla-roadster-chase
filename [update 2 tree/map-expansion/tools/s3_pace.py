# s3_pace.py  (contract S3, 2026-11-24): THE GUARD'S CHARGE AGAINST HIS CHASE, with S1's own model (tools/s1_data/
# s1_sim.py: the floors, his round, his sight, the 1-stud grid) and S2's takes (tools/s2_pace.py: first hold 0.75 x 24 / N,
# later takes 0.21 s), only the guard's reaction to a carrier changed:
#   OLD  the chase (today's src): after the "!" he runs the shortest way to where the thief is, every step, at 21; a
#        clear line lost for 3 s = he gives up. (s2_pace.careless2, which reproduces S2's 35 of 72.)
#   NEW  the charge (fixes/stage_stores4): after the "!" ONE line toward where the thief is at that moment, run at 21,
#        never turned; caught = within 3.5 of the stretch run since the last 0.1 s step, tested 0.1 s late; the line's
#        end (a block of any height grown by 1.0, a wall less 1.0, the doorway's edge, 39 studs) = a miss: he stands
#        0.5 s, walks back (6 studs/s, the grid) to the nearest moment of his round and goes on from there; he SEES in
#        stop and back as on his round; no new "!" before the line's end + 1.0 s. The Luau of the staged
#        Shared/StoreGuard (chargeLine, chargeReach) and Services/StoreGuardService (the modes) line for line.
# The thieves are S1's: the CAREFUL one is never seen while he carries (s1/s2's searches), so neither guard ever reacts
# to him: his numbers are S2's as they stand. The CARELESS one walks to the nearest item, takes it, and from the first
# "!" runs for the door (0.3 s to react), whatever the guard does after.
#
#   python -I -B s3_pace.py            all nine floors: tools/s3_data/s3_results.json + the tables (stdout)
#   python -I -B s3_pace.py --quick    the three drawn floors only
import json
import math
import os
import sys

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "s1_data"))
sys.path.insert(0, HERE)
import s1_floors as F  # noqa: E402
import s1_sim as S  # noqa: E402
import s2_pace as P2  # noqa: E402

RULES = F.RULES
OUT_DIR = os.path.join(HERE, "s3_data")
# Shared/StoreGuard.Rules (STORES 4): the charge
BODY = RULES["body_radius"] + 0.1  # Rules.Body
CHARGE_MAX = 39.0
CHARGE_STOP = 0.5
CHARGE_REST = 1.0
CHARGE_LAG = 0.1
RUN = RULES["guard_run"]
WALK = RULES["guard_walk"]
REACH = RULES["catch_reach"]
DT = 0.1  # the server's step
CATCH_OVERHEAD = 10.0  # s a caught careless robbery costs beyond its time inside (lift 0.6, carried out, set down 0.5, walk back in): MINE
PAY = lambda N, k: math.floor(5000 * 1.5 * k / N + 0.5)  # noqa: E731  BankHeist.pay


def charge_line(fl, u, d, h):
    # StoreGuard.chargeLine, line for line
    a = math.radians(h)
    dx, dy = math.cos(a), math.sin(a)
    B = BODY
    t, why = CHARGE_MAX, "max"
    U, d0, D = fl["U"] - B, F.ROOM_D0 + B, fl["D"] - B
    if dx > 1e-9:
        w = (U - u) / dx
        if w < t:
            t, why = w, "wall"
    elif dx < -1e-9:
        w = (-U - u) / dx
        if w < t:
            t, why = w, "wall"
    if dy > 1e-9:
        w = (D - d) / dy
        if w < t:
            t, why = w, "wall"
    elif dy < -1e-9:
        w = (d0 - d) / dy
        if w < t:
            cu = u + dx * w
            t, why = w, ("door" if fl["door"][0] < cu < fl["door"][1] else "wall")

    def slab(u0, u1, b0, b1):
        if abs(dx) > 1e-9:
            tx0, tx1 = (u0 - u) / dx, (u1 - u) / dx
        elif u0 < u < u1:
            tx0, tx1 = -math.inf, math.inf
        else:
            tx0, tx1 = math.inf, math.inf
        if abs(dy) > 1e-9:
            ty0, ty1 = (b0 - d) / dy, (b1 - d) / dy
        elif b0 < d < b1:
            ty0, ty1 = -math.inf, math.inf
        else:
            ty0, ty1 = math.inf, math.inf
        return max(min(tx0, tx1), min(ty0, ty1)), min(max(tx0, tx1), max(ty0, ty1))

    for b in fl["blocks"]:
        tmin, tmax = slab(b["u0"] - B, b["u1"] + B, b["d0"] - B, b["d1"] + B)
        if tmax > tmin + 1e-9 and tmax > 1e-9:
            if tmin >= -1e-9:
                if tmin < t:
                    t, why = tmin, "block"
            else:
                smin, smax = slab(b["u0"], b["u1"], b["d0"], b["d1"])
                if smax > smin and smax > 0:
                    t, why = 0.0, "block"
    return max(t, 0.0), why


def charge_at(u, d, h, s):
    a = math.radians(h)
    return u + math.cos(a) * s, d + math.sin(a) * s


def charge_reach(u, d, h, s0, s1, pu, pd, reach):
    a = math.radians(h)
    dx, dy = math.cos(a), math.sin(a)
    vx, vy = pu - u, pd - d
    along = vx * dx + vy * dy
    side2 = vx * vx + vy * vy - along * along
    if side2 > reach * reach:
        return None
    half = math.sqrt(max(0.0, reach * reach - side2))
    enter, leave = along - half, along + half
    if leave < s0 or enter > s1:
        return None
    return max(enter, s0)


def round_h(h):
    return math.floor(h * 10 + 0.5) / 10


def nearest_on_round(patrol, u, d):
    # StoreGuard.nearestOnRound: the walking moment of his round nearest (u, d), sampled every 0.1 s
    best, bt = math.inf, 0.0
    t = 0.0
    while t < patrol.period:
        gu, gd, _, walking = patrol.pose0(t)
        if walking:
            dist = (gu - u) ** 2 + (gd - d) ** 2
            if dist < best:
                best, bt = dist, t
        t += 0.1
    return bt


def free_cell_near(grid, u, d):
    c = grid.cell(u, d)
    if grid.free[c]:
        return c
    js, iis = np.nonzero(grid.free)
    pu = grid.u0 + iis + 0.5
    pd = grid.d0 + js + 0.5
    k = int(np.argmin((pu - u) ** 2 + (pd - d) ** 2))
    return (int(js[k]), int(iis[k]))


# ---------------------------------------------------------------------------------------------------------------
# THE CARELESS THIEF AGAINST THE CHARGE (s2_pace.careless2's thief, the guard of the staged service)
# ---------------------------------------------------------------------------------------------------------------
def careless3(grid, patrol, t_start, holds, max_s=120.0, log=False):
    fl = grid.fl
    N = len(grid.take)
    door = grid.door
    dist_door = S.bfs(grid.free, door)
    pos = grid.pos(door)
    taken, left = [], list(range(N))
    t = 0.0
    clk = t_start  # his round's clock = clk + t
    state, meter = "patrol", 0.0
    gpos, gh = None, 0.0
    first_alert = None
    alert_at = None
    run = None  # (u, d, h, len, why, at, s)
    rest_until = -math.inf
    stop_at = None
    back = None
    hold, target, tdist = 0.0, None, None
    events, thief_log, guard_log = [], [], []
    charges = []
    result = None
    while t < max_s:
        carrying = len(taken)
        # THE GUARD (one server step, with the thief where he stands now)
        if state == "patrol":
            gu, gd, h, _ = patrol.pose(clk + t)
            gpos, gh = (gu, gd), h
        sight_here = state in ("patrol", "stop") or (state == "back" and back["leg"] != "in")
        if state == "back" and back["leg"] == "in":
            # (a line that ended in the doorway: in through the door first, blind, as the service's back "in" leg)
            du, dd = (fl["door"][0] + fl["door"][1]) / 2, F.ROOM_D0 + 1.5
            dx, dy = du - gpos[0], dd - gpos[1]
            L = math.hypot(dx, dy)
            if L <= WALK * DT or L < 1e-6:
                gpos = (du, dd)
                back["leg"] = "join"
            else:
                gpos = (gpos[0] + dx / L * WALK * DT, gpos[1] + dy / L * WALK * DT)
                gh = math.degrees(math.atan2(dy, dx))
        if sight_here:
            see = bool(grid.seen(gpos[0], gpos[1], gh, np.array(pos[0]), np.array(pos[1])))
            if carrying > 0 and see:
                meter = min(1.0, meter + DT / RULES["notice"])
            else:
                meter = max(0.0, meter - DT / RULES["notice_drain"])
            if meter >= 1.0 and t >= rest_until - 1e-9:
                state, alert_at, meter = "alert", t, 0.0
                gh = math.degrees(math.atan2(pos[1] - gpos[1], pos[0] - gpos[0]))
                if first_alert is None:
                    first_alert = t
                events.append(("seen", round(t, 2), carrying, pos, gpos))
            elif state == "stop" and t - stop_at >= CHARGE_STOP - 1e-9:
                # back to the nearest moment of his round (StoreGuard.walk on the grid, then straight to it)
                du, dd = (fl["door"][0] + fl["door"][1]) / 2, F.ROOM_D0 + 1.5
                outside = gpos[1] < dd - 0.01
                fu, fd = (du, dd) if outside else gpos
                jt = nearest_on_round(patrol, fu, fd)
                ju, jd, _, _ = patrol.pose0(jt)
                fc = free_cell_near(grid, ju, jd)
                back = {"jt": jt, "ju": ju, "jd": jd, "field": S.bfs(grid.free, fc), "leg": "in" if outside else "join"}
                state = "back"
            elif state == "back":
                if back["leg"] == "join":
                    np_ = S.step_along(grid, back["field"], gpos, WALK, DT)
                    moved = abs(np_[0] - gpos[0]) >= 1e-4 or abs(np_[1] - gpos[1]) >= 1e-4
                    if moved:
                        gh = math.degrees(math.atan2(np_[1] - gpos[1], np_[0] - gpos[0]))
                    else:
                        back["leg"] = "spot"
                    gpos = np_
                else:
                    dx, dy = back["ju"] - gpos[0], back["jd"] - gpos[1]
                    L = math.hypot(dx, dy)
                    if L <= WALK * DT or L < 1e-6:
                        gpos = (back["ju"], back["jd"])
                        if L > 1e-3:
                            gh = math.degrees(math.atan2(dy, dx))
                        clk = back["jt"] - t
                        state = "patrol"
                        events.append(("rejoined", round(t, 2), carrying, pos, gpos))
                    else:
                        gpos = (gpos[0] + dx / L * WALK * DT, gpos[1] + dy / L * WALK * DT)
                        gh = math.degrees(math.atan2(dy, dx))
        elif state == "alert":
            gh = math.degrees(math.atan2(pos[1] - gpos[1], pos[0] - gpos[0])) if (pos[0] - gpos[0]) ** 2 + (pos[1] - gpos[1]) ** 2 >= 1e-6 else gh
            if t - alert_at >= RULES["alert"] - 1e-9:
                h = round_h(gh)
                L, why = charge_line(fl, gpos[0], gpos[1], h)
                run = {"u": gpos[0], "d": gpos[1], "h": h, "len": L, "why": why, "at": t, "s": 0.0, "thief": pos}
                charges.append(run)
                gh = h
                state = "charge"
                events.append(("charge", round(t, 2), carrying, pos, gpos))
        elif state == "charge":
            tt = t - run["at"]
            s1 = min(max(RUN * (tt - CHARGE_LAG), 0.0), run["len"])
            s0 = min(run["s"], s1)
            hs = charge_reach(run["u"], run["d"], run["h"], s0, s1, pos[0], pos[1], REACH) if carrying > 0 else None
            run["s"] = s1
            # (the closest the line came to him so far: the margin either way)
            a = math.radians(run["h"])
            along = (pos[0] - run["u"]) * math.cos(a) + (pos[1] - run["d"]) * math.sin(a)
            sa = min(max(along, s0), s1)
            cx, cy = charge_at(run["u"], run["d"], run["h"], sa)
            run["closest"] = min(run.get("closest", math.inf), math.hypot(pos[0] - cx, pos[1] - cy))
            if hs is not None:
                gpos = charge_at(run["u"], run["d"], run["h"], hs)
                events.append(("caught", round(t, 2), carrying, pos, gpos))
                result = "caught"
                run["hit"] = True
                break
            gpos = charge_at(run["u"], run["d"], run["h"], min(run["len"], RUN * tt))
            if s1 >= run["len"] - 1e-9:
                gpos = charge_at(run["u"], run["d"], run["h"], run["len"])
                rest_until = t + CHARGE_REST
                meter = 0.0
                stop_at = t
                state = "stop"
                run["hit"] = False
                events.append(("miss", round(t, 2), carrying, pos, gpos))
        # THE THIEF
        if first_alert is None:
            if target is None and left:
                c = grid.cell(pos[0], pos[1])
                dnow = S.bfs(grid.free, c)
                best = None
                for i in left:
                    cells = np.argwhere(grid.take[i])
                    k = min(cells, key=lambda cc: dnow[tuple(cc)])
                    if best is None or dnow[tuple(k)] < best[0]:
                        best = (dnow[tuple(k)], i, tuple(k))
                target = (best[1], best[2])
                tdist = S.bfs(grid.free, best[2])
            if target is None and not left:
                pos = S.step_along(grid, dist_door, pos, RULES["player_speed"], DT)
                if grid.cell(pos[0], pos[1]) == door and math.hypot(pos[0] - grid.pos(door)[0], pos[1] - grid.pos(door)[1]) < 0.3:
                    events.append(("out", round(t, 2), carrying, pos, gpos))
                    result = "out with %d" % carrying
                    break
            elif target is not None:
                if grid.cell(pos[0], pos[1]) == target[1]:
                    hold += DT
                    if hold >= holds(len(taken)) - 1e-9:
                        taken.append(target[0])
                        left.remove(target[0])
                        events.append(("take", round(t, 2), len(taken), pos, gpos))
                        target, hold = None, 0.0
                else:
                    pos = S.step_along(grid, tdist, pos, RULES["player_speed"], DT)
        else:
            if t - first_alert >= 0.3:
                pos = S.step_along(grid, dist_door, pos, RULES["player_speed"], DT)
                if grid.cell(pos[0], pos[1]) == door and math.hypot(pos[0] - grid.pos(door)[0], pos[1] - grid.pos(door)[1]) < 0.3:
                    events.append(("out", round(t, 2), carrying, pos, gpos))
                    result = "out with %d" % carrying
                    break
        if log:
            thief_log.append((round(t, 2), round(pos[0], 4), round(pos[1], 4)))
            guard_log.append((round(t, 2), round(gpos[0], 3), round(gpos[1], 3), state))
        t += DT
    out = {"result": result or "time up", "seconds": round(t, 2), "events": [(e[0], e[1], e[2]) for e in events], "taken": len(taken),
           "charges": [{k: (round(v, 4) if isinstance(v, float) else v) for k, v in r.items() if k != "thief"} for r in charges]}
    if log:
        out["thief"], out["guard"] = thief_log, guard_log
    return out


# ---------------------------------------------------------------------------------------------------------------
# HOW A CHARGE IS DODGED, on open floor: he stands D studs ahead of the guard when the line is fixed (aimed at him);
# `react` s after the charge begins he runs straight across the line at 16 studs/s. Caught? (the server's 0.1 s steps,
# the 0.1 s lag). The least D he escapes from, for each reaction time.
# ---------------------------------------------------------------------------------------------------------------
def dodge_caught(D, react, speed=RULES["player_speed"], across=90.0):
    L = CHARGE_MAX
    s_prev = 0.0
    t = 0.0
    while t < 6.0:
        t = round(t + DT, 10)
        m = max(0.0, t - react) * speed
        a = math.radians(across)
        pu, pd = D + math.cos(a) * m, math.sin(a) * m
        s1 = min(max(RUN * (t - CHARGE_LAG), 0.0), L)
        if charge_reach(0.0, 0.0, 0.0, min(s_prev, s1), s1, pu, pd, REACH) is not None:
            return True
        s_prev = s1
        if s1 >= L:
            return False
    return False


def least_dodge(react, **kw):
    D = 0.0
    while D <= CHARGE_MAX:
        if not dodge_caught(D, react, **kw):
            # (and every D beyond it too, up to the line's end)
            if all(not dodge_caught(D + k * 0.25, react, **kw) for k in range(1, 40) if D + k * 0.25 <= CHARGE_MAX - REACH):
                return round(D, 2)
        D += 0.05
    return None


# ---------------------------------------------------------------------------------------------------------------
# PER SHOP: from every spot he can see a carrier at (his round every 0.5 s, every free cell in his sight), the charge at
# a player standing there: does it LAND (the line reaches within reach of him) and can it be DODGED (reacting 0.25 s
# after it begins, running across the line, either side, at 16, stopping at a wall or a block)?
# ---------------------------------------------------------------------------------------------------------------
def floor_shares(grid, patrol, reacts=(0.0, 0.25)):
    fl = grid.fl
    n_land = n_all = 0
    n_dodge = {r: 0 for r in reacts}
    why_count = {"block": 0, "wall": 0, "door": 0, "max": 0}
    lens = []

    def escapes(gu, gd, hh, L, pu, pd, react):
        # across the line, either side, at 16 from `react` s after the line is fixed, stopping where the grid is not free
        for side in (90.0, -90.0):
            a = math.radians(hh + side)
            s_prev, tt, ok = 0.0, 0.0, True
            x, y = pu, pd
            while tt < 6.0:
                tt = round(tt + DT, 10)
                if tt > react:
                    step = RULES["player_speed"] * min(DT, tt - react)
                    nx, ny = x + math.cos(a) * step, y + math.sin(a) * step
                    if grid.free[grid.cell(nx, ny)] and -fl["U"] < nx < fl["U"] and F.ROOM_D0 < ny < fl["D"]:
                        x, y = nx, ny
                s1 = min(max(RUN * (tt - CHARGE_LAG), 0.0), L)
                if charge_reach(gu, gd, hh, min(s_prev, s1), s1, x, y, REACH) is not None:
                    ok = False
                    break
                s_prev = s1
                if s1 >= L:
                    break
            if ok:
                return True
        return False

    t = 0.0
    while t < patrol.period:
        gu, gd, h, _ = patrol.pose(t)
        vis = grid.seen(gu, gd, h, grid.cu, grid.cd) & grid.free
        js, iis = np.nonzero(vis)
        for j, i in zip(js, iis):
            pu, pd = grid.u0 + i + 0.5, grid.d0 + j + 0.5
            if math.hypot(pu - gu, pd - gd) < 1e-6:
                continue
            hh = round_h(math.degrees(math.atan2(pd - gd, pu - gu)))
            L, why = charge_line(fl, gu, gd, hh)
            n_all += 1
            why_count[why] += 1
            lens.append(L)
            if charge_reach(gu, gd, hh, 0.0, L, pu, pd, REACH) is None:
                continue
            n_land += 1
            for r in reacts:
                if escapes(gu, gd, hh, L, pu, pd, r):
                    n_dodge[r] += 1
        t += 0.5
    out = {"spots": n_all, "land": n_land, "land_share": round(n_land / max(1, n_all), 3), "ends": why_count,
           "len_mean": round(float(np.mean(lens)), 1) if lens else None}
    for r in reacts:
        out["dodge_%g" % r] = round(n_dodge[r] / max(1, n_land), 3)
    out["dodge_share"] = out["dodge_0.25"]
    return out


def worst_back(grid, patrol):
    # From EVERY spot a missed charge can end at (every free cell), the time until he is on his round again: ChargeStop,
    # then (a line that ended in the doorway: straight in to the door's cell first) the shortest way over the grid to
    # the cell of the nearest walking moment of his round (StoreGuard.nearestOnRound), then straight to it, at Walk.
    fl = grid.fl
    samples = []
    t = 0.0
    while t < patrol.period:
        u, d, _, walking = patrol.pose0(t)
        if walking:
            samples.append((u, d, t))
        t += 0.1
    S_ = np.array(samples)
    js, iis = np.nonzero(grid.free)
    cu = grid.u0 + iis + 0.5
    cd = grid.d0 + js + 0.5
    du, dd = (fl["door"][0] + fl["door"][1]) / 2, F.ROOM_D0 + 1.5
    inleg = np.where(cd < dd - 0.01, np.hypot(cu - du, cd - dd), 0.0)
    fu = np.where(cd < dd - 0.01, du, cu)
    fdd = np.where(cd < dd - 0.01, dd, cd)
    k = np.argmin((fu[:, None] - S_[None, :, 0]) ** 2 + (fdd[:, None] - S_[None, :, 1]) ** 2, axis=1)
    fields = {}
    worst, where = 0.0, None
    for n in range(len(cu)):
        kk = int(k[n])
        if kk not in fields:
            fields[kk] = S.bfs(grid.free, free_cell_near(grid, S_[kk, 0], S_[kk, 1]))
        start = grid.cell(fu[n], fdd[n]) if inleg[n] > 0 else (int(js[n]), int(iis[n]))
        walk = fields[kk][start] + 1.0  # (+1: the last cell's centre to his round's own place)
        tt = CHARGE_STOP + (inleg[n] + walk) / WALK
        if tt > worst:
            worst, where = tt, (round(float(cu[n]), 1), round(float(cd[n]), 1))
    return round(worst, 2), where


def per_hour_mixed(rows):
    # rows: {key: (mean pay a robbery, mean cycle s)}; S1.md section 8's rotation: the fewest shops (best rate first)
    # whose cycles add up to the 10-minute wait
    rate = {k: r[0] * 3600 / r[1] for k, r in rows.items()}
    order = sorted(rows, key=lambda k: -rate[k])
    s, pay, k = 0.0, 0.0, 0
    while s < P2.WAIT and k < len(order):
        p, c = rows[order[k]][0], rows[order[k]][1]
        s += c
        pay += p
        k += 1
    return rate, k, pay * 3600 / s


def careless_rows(key, runs, N):
    # THE CARELESS FARMER (mine): he robs a shop the careless way; caught = $0 and CATCH_OVERHEAD s beyond his time
    # inside, then he tries the same shop again at once (no wait after a catch) until he gets out; out with k = pay(k)
    # and the 2:00 getaway + 5 s, then the shop's 10-minute wait. -> (pay of a robbery that gets out, the mean time it
    # costs counting the caught tries before it). The old chase's "lost him" (he gave up) = out with what was held.
    outs, out_t, caught_t = [], [], []
    for r in runs:
        if r["result"] == "caught":
            caught_t.append(r["seconds"] + CATCH_OVERHEAD)
        else:
            k = r["events"][-1][2] if r["events"] else 0
            if r["result"].startswith("out with"):
                k = int(r["result"].split()[-1])
            outs.append(PAY(N, k))
            out_t.append(r["seconds"] + P2.GETAWAY + P2.EXTRA)
    if not outs:
        return 0.0, math.inf, 1.0
    p = len(caught_t) / len(runs)
    extra = (p / (1 - p)) * float(np.mean(caught_t)) if caught_t else 0.0
    return float(np.mean(outs)), float(np.mean(out_t)) + extra, p


def main():
    keys = list(P2.DRAWN) if "--quick" in sys.argv else list(F.FLOORS.keys())
    os.makedirs(OUT_DIR, exist_ok=True)
    s2 = json.load(open(os.path.join(HERE, "s2_data", "s2_results.json")))
    out = {}
    for key in keys:
        fl, hold, grid, patrol, light = P2.setup(key)
        N = len(fl["items"])
        holds = lambda k: P2.FIRST_SHARE * hold if k == 0 else P2.LATER_S  # noqa: E731
        ph = RULES["phases"]
        old = [P2.careless2(grid, patrol, patrol.period * k / ph, holds) for k in range(ph)]
        new = [careless3(grid, patrol, patrol.period * k / ph, holds, log=True) for k in range(ph)]
        sh = floor_shares(grid, patrol)
        sh["worst_back"], sh["worst_back_at"] = worst_back(grid, patrol)
        o = {"key": key, "id": fl["id"], "N": N, "period": patrol.period,
             "old": [{"result": r["result"], "seconds": r["seconds"], "events": r["events"]} for r in old],
             "new": [], "shares": sh}
        for k, r in enumerate(new):
            r["t0"] = round(patrol.period * k / ph, 4)
            o["new"].append(r)
        o["old_caught"] = sum(1 for r in old if r["result"] == "caught")
        o["new_caught"] = sum(1 for r in new if r["result"] == "caught")
        o["old_money"] = careless_rows(key, old, N)
        o["new_money"] = careless_rows(key, new, N)
        o["careful_s2"] = {k: s2[key]["careful"][k] for k in ("mean", "min", "max")} if key in s2 else None
        o["charges"] = sum(len(r["charges"]) for r in new)
        o["second_charges"] = sum(1 for r in new if len(r["charges"]) >= 2)
        out[key] = o
        print("%-11s N %2d  careless caught: chase %d/8, charge %d/8 (charges %d, runs with a 2nd charge %d)  pay/robbery $%d -> $%d  "
              "back on his round within %.1f s of a miss from anywhere; spots %d: charge lands %.0f %%, dodgeable %.0f %% / %.0f %% of those (moving at once / 0.25 s late); ends %s; mean line %.1f" % (
                  key, N, o["old_caught"], o["new_caught"], o["charges"], o["second_charges"], o["old_money"][0], o["new_money"][0],
                  sh["worst_back"], sh["spots"], 100 * sh["land_share"], 100 * sh["dodge_0"], 100 * sh["dodge_0.25"], sh["ends"], sh["len_mean"]))
        for r in new:
            print("     start %5.1f: %-10s %5.1f s  %s" % (r["t0"], r["result"], r["seconds"],
                  ", ".join("%s@%.1f" % (e[0], e[1]) for e in r["events"] if e[0] != "take")))
    dodge = {"react_0": least_dodge(0.0), "react_0.25": least_dodge(0.25), "react_0.5": least_dodge(0.5),
             "running_across": least_dodge(-1.0)}
    out["_dodge"] = dodge
    print("dodge on open floor (he stands D ahead when the line is fixed, then runs across at 16): least D escaping: %s" % dodge)
    if len([k for k in out if not k.startswith("_")]) == 9:
        oc = sum(out[k]["old_caught"] for k in F.FLOORS)
        nc = sum(out[k]["new_caught"] for k in F.FLOORS)
        rows_o = {k: out[k]["old_money"] for k in F.FLOORS}
        rows_n = {k: out[k]["new_money"] for k in F.FLOORS}
        ro, ko, rot_o = per_hour_mixed(rows_o)
        rn, kn, rot_n = per_hour_mixed(rows_n)
        def attempt(runs, N):
            # the mean pay of one careless attempt (caught = 0; out or lost = what was held) and the share of N carried out
            pays, share = [], []
            for r in runs:
                if r["result"] == "caught":
                    pays.append(0)
                    share.append(0)
                else:
                    k = int(r["result"].split()[-1]) if r["result"].startswith("out with") else (r["events"][-1][2] if r["events"] else 0)
                    pays.append(PAY(N, k))
                    share.append(k / N)
            return float(np.mean(pays)), float(np.mean(share))
        ao = [attempt(out[k]["old"], out[k]["N"]) for k in F.FLOORS]
        an = [attempt(out[k]["new"], out[k]["N"]) for k in F.FLOORS]
        out["_totals"] = {"old_caught": oc, "new_caught": nc, "old_rot": rot_o, "new_rot": rot_n, "old_k": ko, "new_k": kn,
                          "old_rate": ro, "new_rate": rn,
                          "old_attempt_pay": float(np.mean([a[0] for a in ao])), "new_attempt_pay": float(np.mean([a[0] for a in an])),
                          "old_share_out": float(np.mean([a[1] for a in ao])), "new_share_out": float(np.mean([a[1] for a in an]))}
        print("careless attempt: mean pay $%d -> $%d, share of N carried out %.2f -> %.2f" % (
            out["_totals"]["old_attempt_pay"], out["_totals"]["new_attempt_pay"], out["_totals"]["old_share_out"], out["_totals"]["new_share_out"]))
        print("careless: caught %d of 72 (chase) -> %d of 72 (charge); careless farmer $%d/h (%d shops) -> $%d/h (%d shops); per shop %s"
              % (oc, nc, rot_o, ko, rot_n, kn, {k: (int(ro[k]), int(rn[k])) for k in F.FLOORS}))
    path = os.path.join(OUT_DIR, "s3_results.json")
    json.dump(out, open(path, "w"))
    print("written", path)


if __name__ == "__main__":
    main()
