# s2_pace.py  (contract S2, 2026-11-24): THE SHOPS' PACE, OLD AGAINST NEW, with S1's own model (tools/s1_data/s1_sim.py:
# the guard's round and sight, the scripted thieves on the 1-stud grid, the careless thief against the guard's rules)
# and only the take changed:
#   OLD  every take holds 24 / N s (s1_results.json, and re-run here on the three drawn floors to prove the copy)
#   NEW  the first take of a visit holds FirstShare x 24 / N (0.75); every later take is instant on the client and the
#        server takes it once its 0.2 s sampler has seen the body within reach: modelled as standing LATER_S (0.21 s =
#        3 ticks) in a take cell (and, carrying, unseen all through those ticks)
# Nothing else moves: the floors, the guard (walk 6, sight 26 / 64 degrees, notice 0.6 s ...), pay, getaway, wait.
#
#   python -I -B s2_pace.py            all nine floors (writes tools/s2_data/s2_results.json, prints the tables)
#   python -I -B s2_pace.py minimart   one floor
#   python -I -B s2_pace.py --prove    only the proof that this file's thief is S1's (OLD holds, three floors)
import json
import math
import os
import sys

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "s1_data"))
import s1_floors as F  # noqa: E402
import s1_sim as S  # noqa: E402

RULES = F.RULES
TAU = S.TAU
FIRST_SHARE = 0.75  # StoreShops.Take.FirstShare (the generator's FIRST_SHARE)
LATER_S = 0.21  # a later take: 3 ticks in a take cell (one server sample of 0.2 s)
OUT_DIR = os.path.join(HERE, "s2_data")
DRAWN = ("minimart", "chips", "jeweler")  # the three floors drawn in phase 1 (S1_design: 48 / 53 / 57 s)
GETAWAY, EXTRA, WAIT, FULL = 120.0, 5.0, 600.0, 7500.0  # S1.md section 8's model
BANKS = 250000


def ticks(s):
    return max(1, int(math.ceil(s / TAU - 1e-9)))


# ---------------------------------------------------------------------------------------------------------------
# S1's thief (s1_sim.thief) with TWO holds: H1 ticks for the first take (unseen as it ends), H2 for every later one
# (unseen all through it). H1 == H2 == ceil(hold / TAU) is S1's own search, tick for tick.
# ---------------------------------------------------------------------------------------------------------------
def thief2(grid, uns, start_tick, H1, H2, order=None, max_s=None):
    max_s = RULES["thief_max_s"] if max_s is None else max_s
    P = uns.shape[0]
    N = len(grid.take)
    Hm = max(H1, H2)
    n_ticks = int(max_s / TAU)
    free = grid.free
    Hh, W = free.shape
    ui = uns.astype(np.int32)
    reps = (Hm + 1) // P + 2
    ext = np.concatenate([ui] * reps, axis=0)
    cs = np.concatenate([np.zeros((1, Hh, W), np.int32), np.cumsum(ext, axis=0, dtype=np.int32)], axis=0)
    hs2 = (cs[np.arange(P) + H2 + 1] - cs[np.arange(P)]) == 0
    nuns = ~uns
    takes_flat = [np.flatnonzero(t) for t in grid.take]
    idx_wo, idx_w, first = [], [], {}
    if order is None:
        M = 1 << N
        full = M - 1
        for i in range(N):
            wo = np.array([m for m in range(1, M) if not (m >> i) & 1], dtype=np.intp)
            idx_wo.append(wo)
            idx_w.append(wo | (1 << i))
            first[i] = 1 << i
    else:
        M = N + 1
        full = N
        where = {it: k for k, it in enumerate(order)}
        for i in range(N):
            k = where[i]
            idx_wo.append(np.array([k] if k >= 1 else [], dtype=np.intp))
            idx_w.append(np.array([k + 1] if k >= 1 else [], dtype=np.intp))
        first[order[0]] = 1
    R = np.zeros((M, Hh, W), bool)
    R[0][grid.door] = True
    pend = np.zeros((Hm + 1, M, Hh * W), bool)
    door_flat = grid.door[0] * W + grid.door[1]
    for n in range(n_ticks):
        slot = n % (Hm + 1)
        R2 = R.reshape(M, -1)
        R2 |= pend[slot]
        pend[slot].fill(False)
        if R2[full, door_flat]:
            return n
        g = (start_tick + n) % P
        arr1 = pend[(n + H1) % (Hm + 1)]
        arr2 = pend[(n + H2) % (Hm + 1)]
        hsg = hs2[g].reshape(-1)
        fin = nuns[(g + H1) % P].reshape(-1)
        for i in range(N):
            cols = takes_flat[i]
            if idx_wo[i].size:
                ok = cols[hsg[cols]]
                if ok.size:
                    sub = R2[np.ix_(idx_wo[i], ok)]
                    if sub.any():
                        arr2[np.ix_(idx_w[i], ok)] |= sub
            if i in first:
                ok0 = cols[fin[cols] & R2[0, cols]]
                if ok0.size:
                    arr1[first[i], ok0] = True
        nxt = S.dilate(R, n % 2 == 0)
        nxt &= free
        nxt[1:] &= nuns[(g + 1) % P]
        R = nxt
    return None


# The tour thief's way with the two holds (s1_sim.least_walk's rules, "fewest studs" among the ways that finish first):
# the path the Lune service check walks a stand-in player along
def least_walk2(grid, uns, start_tick, order, done, H1, H2):
    P = uns.shape[0]
    N = len(order)
    M = N + 1
    Hm = max(H1, H2)
    free = grid.free
    Hh, W = free.shape
    ui = uns.astype(np.int32)
    reps = (Hm + 1) // P + 2
    ext = np.concatenate([ui] * reps, axis=0)
    cs = np.concatenate([np.zeros((1, Hh, W), np.int32), np.cumsum(ext, axis=0, dtype=np.int32)], axis=0)
    hs2 = (cs[np.arange(P) + H2 + 1] - cs[np.arange(P)]) == 0
    nuns = ~uns
    INF = np.float32(1e9)
    cost = np.full((M, Hh, W), INF, np.float32)
    cost[0][grid.door] = 0
    pend = np.full((Hm + 1, M, Hh, W), INF, np.float32)
    layers = []
    steps = [(-1, 0, 1.0), (1, 0, 1.0), (0, -1, 1.0), (0, 1, 1.0), (-1, -1, 1.4142), (-1, 1, 1.4142), (1, -1, 1.4142), (1, 1, 1.4142)]

    def shifted(a, dj, di):
        out = np.full_like(a, INF)
        src_j = slice(max(0, -dj), Hh - max(0, dj))
        dst_j = slice(max(0, dj), Hh - max(0, -dj))
        src_i = slice(max(0, -di), W - max(0, di))
        dst_i = slice(max(0, di), W - max(0, -di))
        out[:, dst_j, dst_i] = a[:, src_j, src_i]
        return out

    for n in range(done + 1):
        slot = n % (Hm + 1)
        np.minimum(cost, pend[slot], out=cost)
        pend[slot].fill(INF)
        layers.append(cost.copy())
        if n == done:
            break
        g = (start_tick + n) % P
        for k in range(N):
            t = grid.take[order[k]]
            if k == 0:
                arr, ok = pend[(n + H1) % (Hm + 1)], t & nuns[(g + H1) % P]
            else:
                arr, ok = pend[(n + H2) % (Hm + 1)], t & hs2[g]
            np.minimum(arr[k + 1], np.where(ok, cost[k], INF), out=arr[k + 1])
        nxt = cost.copy()
        for (dj, di, w) in (steps if n % 2 == 0 else steps[:4]):
            np.minimum(nxt, shifted(cost, dj, di) + np.float32(w), out=nxt)
        nxt[:, ~free] = INF
        nxt[1:][:, uns[(g + 1) % P]] = INF
        cost = nxt
    assert layers[done][N][grid.door] < 1e8, "the least-walk pass did not reach the door"
    n, m, c = done, N, grid.door
    path = [(n, c, m, None)]
    takes = []
    EPS = 1e-2
    guard = 0
    while n > 0:
        guard += 1
        assert guard < 200000
        v = layers[n][m][c]
        if abs(layers[n - 1][m][c] - v) < EPS:
            n -= 1
            path.append((n, c, m, None))
            continue
        moved = False
        for (dj, di, w) in (steps if (n - 1) % 2 == 0 else steps[:4]):
            c2 = (c[0] - dj, c[1] - di)
            if 0 <= c2[0] < Hh and 0 <= c2[1] < W and abs(layers[n - 1][m][c2] + w - v) < EPS:
                n, c = n - 1, c2
                path.append((n, c, m, None))
                moved = True
                break
        if moved:
            continue
        if m >= 1:
            H = H1 if m == 1 else H2
            if n - H >= 0:
                i = order[m - 1]
                g0 = (start_tick + n - H) % P
                ok = grid.take[i][c] and (bool(nuns[(g0 + H1) % P][c]) if m == 1 else bool(hs2[g0][c]))
                if ok and abs(layers[n - H][m - 1][c] - v) < EPS:
                    takes.append((n, i, c))
                    for k in range(1, H + 1):
                        path.append((n - k, c, m - 1, i))
                    n, m = n - H, m - 1
                    continue
        raise AssertionError("the least-walk way back broke at tick %d" % n)
    path.reverse()
    takes.reverse()
    return {"ticks": done, "seconds": done * TAU, "path": path, "takes": takes, "walked": float(layers[done][N][grid.door])}


# S1's careless thief (s1_sim.careless) with the take's hold per take: `holds(k)` = the hold of the k-th take (0-based)
def careless2(grid, patrol, t_start, holds, max_s=120.0):
    dt = 0.1
    N = len(grid.take)
    door = grid.door
    dist_door = S.bfs(grid.free, door)
    pos = grid.pos(door)
    taken, left = [], list(range(N))
    t, meter, state, alert_at, gpos = 0.0, 0.0, "patrol", None, None
    events = []
    hold, target, tdist, lost = 0.0, None, None, 0.0
    result = None
    while t < max_s:
        gu, gd, gh, _ = patrol.pose(t_start + t)
        if state == "patrol":
            gpos = (gu, gd)
        carrying = len(taken)
        if state in ("patrol", "alert"):
            hx = gh
            if state == "alert":
                hx = math.degrees(math.atan2(pos[1] - gpos[1], pos[0] - gpos[0]))
            see = bool(grid.seen(gpos[0], gpos[1], hx, np.array(pos[0]), np.array(pos[1])))
        else:
            dd = math.hypot(pos[0] - gpos[0], pos[1] - gpos[1])
            see = dd <= RULES["chase_sight"] and bool(grid.los(gpos, np.array(pos[0]), np.array(pos[1])))
        if state == "patrol":
            if carrying > 0 and see:
                meter = min(1.0, meter + dt / RULES["notice"])
            else:
                meter = max(0.0, meter - dt / RULES["notice_drain"])
            if meter >= 1.0:
                state, alert_at = "alert", t
                events.append(("seen", round(t, 2), carrying))
        elif state == "alert":
            if t - alert_at >= RULES["alert"]:
                state = "chase"
                events.append(("chase", round(t, 2), carrying))
        elif state == "chase":
            gd_field = S.bfs(grid.free, grid.cell(pos[0], pos[1]))
            gpos = S.step_along(grid, gd_field, gpos, RULES["guard_run"], dt)
            lost = 0.0 if see else lost + dt
            if math.hypot(pos[0] - gpos[0], pos[1] - gpos[1]) <= RULES["catch_reach"]:
                events.append(("caught", round(t, 2), carrying))
                result = "caught"
                break
            if lost >= RULES["lost"]:
                events.append(("lost", round(t, 2), carrying))
                result = "lost him"
                break
        if state == "patrol":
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
                pos = S.step_along(grid, dist_door, pos, RULES["player_speed"], dt)
                if grid.cell(pos[0], pos[1]) == door and math.hypot(pos[0] - grid.pos(door)[0], pos[1] - grid.pos(door)[1]) < 0.3:
                    events.append(("out", round(t, 2), carrying))
                    result = "out with %d" % carrying
                    break
            elif target is not None:
                if grid.cell(pos[0], pos[1]) == target[1]:
                    hold += dt
                    if hold >= holds(len(taken)) - 1e-9:
                        taken.append(target[0])
                        left.remove(target[0])
                        events.append(("take", round(t, 2), len(taken)))
                        target, hold = None, 0.0
                else:
                    pos = S.step_along(grid, tdist, pos, RULES["player_speed"], dt)
        else:
            if t - alert_at >= 0.3:
                pos = S.step_along(grid, dist_door, pos, RULES["player_speed"], dt)
                if grid.cell(pos[0], pos[1]) == door and math.hypot(pos[0] - grid.pos(door)[0], pos[1] - grid.pos(door)[1]) < 0.3:
                    events.append(("out", round(t, 2), carrying))
                    result = "out with %d" % carrying
                    break
        t += dt
    return {"result": result or "time up", "seconds": round(t, 2), "events": events, "taken": len(taken)}


def setup(key):
    fl = F.FLOORS[key]
    hold = RULES["take_all"] / len(fl["items"])
    RULES["take_hold"] = hold
    grid = S.Grid(fl)
    patrol = S.Patrol(fl["route"], RULES["guard_walk"], RULES["turn_rate"], RULES["fillet"])
    light = S.Light(grid, patrol)
    return fl, hold, grid, patrol, light


def prove(keys):
    # this file's thief with OLD holds against s1_results.json (careful: every start; perfect: the first start)
    res = json.load(open(os.path.join(HERE, "s1_data", "s1_results.json")))
    bad = 0
    for key in keys:
        fl, hold, grid, patrol, light = setup(key)
        Hk = int(math.ceil(hold / TAU))
        tour = S.tour_of(grid)
        mt, mc = RULES["thieves"]["careful"]
        uns = light.unsafe(mt, mc)
        ph = RULES["phases"]
        for k in range(ph):
            st = int(round(light.P * k / ph))
            n = thief2(grid, uns, st, Hk, Hk, order=tour)
            want = res[key]["careful"]["runs"][k]
            got = None if n is None else round(n * TAU, 2)
            same = got == want
            bad += 0 if same else 1
            print("  prove %-10s careful start %d: %s against S1's %s %s" % (key, k, got, want, "" if same else "  DIFFERENT"))
        mt, mc = RULES["thieves"]["perfect"]
        uns = light.unsafe(mt, mc)
        n = thief2(grid, uns, 0, Hk, Hk, order=None)
        got = None if n is None else round(n * TAU, 2)
        want = res[key]["perfect"]["runs"][0]
        bad += 0 if got == want else 1
        print("  prove %-10s perfect start 0: %s against S1's %s %s" % (key, got, want, "" if got == want else "  DIFFERENT"))
    return bad


def run_new(key):
    fl, hold, grid, patrol, light = setup(key)
    N = len(fl["items"])
    H1 = ticks(FIRST_SHARE * hold)
    H2 = ticks(LATER_S)
    tour = S.tour_of(grid)
    out = {"key": key, "id": fl["id"], "N": N, "hold": hold, "first_hold": FIRST_SHARE * hold, "H1": H1, "H2": H2, "dt": light.dt, "P": light.P, "tour": tour}
    ph = RULES["phases"]
    for name, (mt, mc) in RULES["thieves"].items():
        uns = light.unsafe(mt, mc)
        nph = ph if (name != "perfect" or N <= 8) else 4
        runs, shown = [], None
        for k in range(nph):
            st = int(round(light.P * k / nph))
            n = thief2(grid, uns, st, H1, H2, order=(None if name == "perfect" else tour))
            runs.append(None if n is None else round(n * TAU, 2))
        good = [x for x in runs if x is not None]
        o = {"runs": runs, "margin_t": mt, "margin_cells": mc, "noway": len(runs) - len(good)}
        if good:
            o["mean"], o["min"], o["max"] = round(float(np.mean(good)), 1), round(float(np.min(good)), 1), round(float(np.max(good)), 1)
        if name == "careful" and good:
            # the start nearest the mean, drawn with the fewest studs (what the Lune service check walks)
            k = min((k for k in range(nph) if runs[k] is not None), key=lambda k: abs(runs[k] - o["mean"]))
            st = int(round(light.P * k / nph))
            done = int(round(runs[k] / TAU))
            r = least_walk2(grid, uns, st, tour, done, H1, H2)
            o["shown"] = {
                "start_tick": st, "t0": round(st * light.dt, 3), "seconds": round(r["seconds"], 2), "dt": light.dt,
                "path": [(n, grid.pos(c)[0], grid.pos(c)[1], m, (-1 if tk is None else tk)) for (n, c, m, tk) in r["path"]],
                "takes": [(n, i, grid.pos(c)[0], grid.pos(c)[1]) for (n, i, c) in r["takes"]],
            }
            # the remote's rate: NetDefs StoreTake rate 4 (Net's bucket: 8 at most, +4 a second); each take is one call,
            # and (worst) its one retry 0.35 s on
            o["rate"] = bucket([n * light.dt for (n, _, _) in r["takes"]])
        out[name] = o
    first = lambda k: FIRST_SHARE * hold if k == 0 else LATER_S  # noqa: E731
    cl = []
    for k in range(ph):
        t0 = patrol.period * k / ph
        lg = careless2(grid, patrol, t0, first)
        cl.append(lg)
    out["careless"] = cl
    out["careless_caught"] = sum(1 for c in cl if c["result"] == "caught")
    return out


def bucket(times, retry=True):
    calls = []
    for t in times:
        calls.append(t)
        if retry:
            calls.append(t + 0.35)
    calls.sort()
    tokens, last, low, refused = 8.0, None, 8.0, 0
    for t in calls:
        if last is not None:
            tokens = min(8.0, tokens + (t - last) * 4)
        last = t
        if tokens < 1:
            refused += 1
        else:
            tokens -= 1
        low = min(low, tokens)
    gaps = [b - a for a, b in zip(times, times[1:])]
    return {"calls": len(calls), "refused": refused, "least_tokens": round(low, 2), "least_gap": round(min(gaps), 2) if gaps else None}


def per_hour(times):
    # S1.md section 8: one robbery = t + 2:00 getaway (the drive to the next shop inside it) + 5 s, all N = $7,500;
    # a shop's own 10-minute wait: the farmer rotates the k quickest shops, k the fewest whose cycles add up to 600 s
    cyc = sorted(t + GETAWAY + EXTRA for t in times.values())
    best = {k: FULL * 3600 / (t + GETAWAY + EXTRA) for k, t in times.items()}
    k, s = 0, 0.0
    while s < WAIT and k < len(cyc):
        s += cyc[k]
        k += 1
    rot = FULL * 3600 * k / s
    return best, k, rot


if __name__ == "__main__":
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    if "--prove" in sys.argv:
        bad = prove(args or list(DRAWN))
        print("prove: %d different" % bad)
        sys.exit(1 if bad else 0)
    keys = args or list(F.FLOORS.keys())
    res = json.load(open(os.path.join(HERE, "s1_data", "s1_results.json")))
    os.makedirs(OUT_DIR, exist_ok=True)
    path = os.path.join(OUT_DIR, "s2_results.json")
    old = {}
    if os.path.exists(path):
        try:
            old = json.load(open(path))
        except Exception:
            old = {}
    for key in keys:
        o = run_new(key)
        # the OLD careless thief through the same careless2 (S1's holds), so old and new come from one function
        fl, hold, grid, patrol, light = setup(key)
        oc = [careless2(grid, patrol, patrol.period * k / RULES["phases"], lambda _k: hold) for k in range(RULES["phases"])]
        o["old"] = {
            "careful": {k: res[key]["careful"][k] for k in ("mean", "min", "max", "runs")},
            "perfect": {k: res[key]["perfect"][k] for k in ("mean", "min", "max", "runs")},
            "careless_caught": sum(1 for c in oc if c["result"] == "caught"),
            "careless_caught_s1": sum(1 for c in res[key]["careless"] if c["result"] == "caught"),
        }
        old[key] = o
        print("%-11s N %2d  careful %5.1f (%5.1f .. %5.1f) was %5.1f   perfect %5.1f was %5.1f   no way %d/%d   careless caught %d/8 was %d/8   rate: %s" % (
            key, o["N"], o["careful"].get("mean", float("nan")), o["careful"].get("min", float("nan")), o["careful"].get("max", float("nan")),
            res[key]["careful"]["mean"], o["perfect"].get("mean", float("nan")), res[key]["perfect"]["mean"], o["careful"]["noway"],
            len(o["careful"]["runs"]), o["careless_caught"], o["old"]["careless_caught"], o["careful"].get("rate")))
        json.dump(old, open(path, "w"))
    if len(old) == 9:
        oldq = {k: v["old"]["perfect"]["mean"] for k, v in old.items()}
        newq = {k: v["perfect"]["mean"] for k, v in old.items()}
        oldc = {k: v["old"]["careful"]["mean"] for k, v in old.items()}
        newc = {k: v["careful"]["mean"] for k, v in old.items()}
        for label, a, b in (("quickest (perfect)", oldq, newq), ("careful", oldc, newc)):
            bo, ko, ro = per_hour(a)
            bn, kn, rn = per_hour(b)
            print("%s: per store $%d .. %d an hour, was $%d .. %d; rotating the %d quickest $%d, was (%d) $%d; banks $%d" % (
                label, min(bn.values()), max(bn.values()), min(bo.values()), max(bo.values()), kn, rn, ko, ro, BANKS))
    print("written", path)
