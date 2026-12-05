# s1_sim.py  (contract S1, phase 1, 2026-11-23): the store guard's patrol and sight on a floor's own block data, and
# a scripted thief that takes every item unseen. Pure numbers (numpy only), the same rules the design note states
# (s1_floors.RULES). Phase 2 writes the same functions in Luau (Shared/StoreGuard) and Lune holds the two together.
#
#   python -I s1_sim.py            runs every floor of s1_floors.FLOORS, prints the numbers, writes s1_results.json
#   python -I s1_sim.py minimart   one floor
#
# THE FRAME is every store's: u across the shop (to the right of someone facing the door from the street), d into
# it from the sidewalk's inner edge. Angles in degrees: 0 = +u, 90 = +d (toward the back wall).
import json
import math
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import s1_floors as F  # noqa: E402

RULES = F.RULES
TAU = 0.07  # s per tick of the thief search (a tick: at most (2,1) cells per two ticks = 15.97 studs/s)


def wrap(a):
    return (a + 180.0) % 360.0 - 180.0


# ---------------------------------------------------------------------------------------------------------------
# THE GUARD'S PATROL: a closed route of waypoints. A waypoint he passes is rounded (a fillet); a waypoint with
# `look` is a STOP: he turns on the spot to each heading in turn and holds it, then turns to the way on.
# pose(t) is a pure function of the clock (so every client and the server agree with no message at all).
# ---------------------------------------------------------------------------------------------------------------
class Patrol:
    def __init__(self, route, speed, turn_rate, fillet):
        self.prims = []  # (kind, duration, data)
        n = len(route)
        pts = [np.array([w["u"], w["d"]], float) for w in route]
        # the cut at each corner (0 at a stop)
        cut = []
        for i in range(n):
            p0, p1, p2 = pts[i - 1], pts[i], pts[(i + 1) % n]
            a, b = p1 - p0, p2 - p1
            la, lb = np.linalg.norm(a), np.linalg.norm(b)
            if route[i].get("look") is not None:
                cut.append((0.0, 0.0, 0.0))
                continue
            ha, hb = math.degrees(math.atan2(a[1], a[0])), math.degrees(math.atan2(b[1], b[0]))
            phi = math.radians(abs(wrap(hb - ha)))
            if phi < 1e-3:
                cut.append((0.0, 0.0, 0.0))
                continue
            r = fillet
            t = r * math.tan(phi / 2)
            lim = 0.45 * min(la, lb)
            if t > lim:
                t = lim
                r = t / math.tan(phi / 2)
            cut.append((t, r, wrap(hb - ha)))
        for i in range(n):
            p1, p2 = pts[i], pts[(i + 1) % n]
            w = route[i]
            seg = p2 - p1
            L = np.linalg.norm(seg)
            dirv = seg / L
            hd = math.degrees(math.atan2(dirv[1], dirv[0]))
            # (at p1) a stop: turn to each look, hold, then turn to the way on
            if w.get("look") is not None:
                pin = pts[i - 1]
                a = p1 - pin
                h = math.degrees(math.atan2(a[1], a[0]))
                for (look, hold) in w["look"]:
                    dh = wrap(look - h)
                    if abs(dh) > 1e-6:
                        self.prims.append(("turn", abs(dh) / turn_rate, (p1.copy(), h, dh)))
                    h = h + dh
                    if hold > 0:
                        self.prims.append(("hold", hold, (p1.copy(), h)))
                dh = wrap(hd - h)
                if abs(dh) > 1e-6:
                    self.prims.append(("turn", abs(dh) / turn_rate, (p1.copy(), h, dh)))
            t0 = cut[i][0]
            t1, r1, dphi = cut[(i + 1) % n]
            a0 = p1 + dirv * t0
            a1 = p2 - dirv * t1
            ll = np.linalg.norm(a1 - a0)
            if ll > 1e-9:
                self.prims.append(("line", ll / speed, (a0, dirv, speed, hd)))
            if t1 > 0:
                # the fillet at p2: an arc from heading hd to hd + dphi
                sgn = 1.0 if dphi > 0 else -1.0
                nrm = np.array([-dirv[1], dirv[0]]) * sgn
                c = a1 + nrm * r1
                self.prims.append(("arc", r1 * math.radians(abs(dphi)) / speed, (c, r1, hd, dphi, sgn)))
        self.ends = np.cumsum([p[1] for p in self.prims])
        self.period = float(self.ends[-1])
        self.length = sum(p[1] * speed for p in self.prims if p[0] in ("line", "arc"))

    def pose(self, t):
        x, y, h, walking = self.pose0(t)
        amp = RULES.get("sweep_amp", 0.0)
        if amp and walking:
            h = h + amp * math.sin(2 * math.pi * (t % self.period) / RULES["sweep_period"])
        return x, y, h, walking

    def pose0(self, t):
        t = t % self.period
        k = int(np.searchsorted(self.ends, t, side="right"))
        k = min(k, len(self.prims) - 1)
        kind, dur, data = self.prims[k]
        lt = t - (self.ends[k - 1] if k > 0 else 0.0)
        if kind == "line":
            a0, dirv, speed, hd = data
            p = a0 + dirv * speed * lt
            return p[0], p[1], hd, True
        if kind == "arc":
            c, r, hd, dphi, sgn = data
            f = lt / dur if dur > 0 else 1.0
            h = hd + dphi * f
            # the point on the circle whose tangent is heading h: c - normal(h) * r * sgn
            hr = math.radians(h)
            nrm = np.array([-math.sin(hr), math.cos(hr)]) * sgn
            p = c - nrm * r
            return p[0], p[1], h, True
        if kind == "turn":
            p, h, dh = data
            f = lt / dur if dur > 0 else 1.0
            return p[0], p[1], h + dh * f, False
        p, h = data
        return p[0], p[1], h, False


# ---------------------------------------------------------------------------------------------------------------
# THE FLOOR AS A GRID (1-stud cells) and the sight
# ---------------------------------------------------------------------------------------------------------------
class Grid:
    def __init__(self, fl):
        self.fl = fl
        U, d0, D = fl["U"], F.ROOM_D0, fl["D"]
        self.u0, self.d0 = -U, d0
        self.W, self.H = int(round(2 * U)), int(round(D - d0))
        us = self.u0 + np.arange(self.W) + 0.5
        ds = self.d0 + np.arange(self.H) + 0.5
        self.cu, self.cd = np.meshgrid(us, ds)  # (H, W)
        body = RULES["body_radius"] + 0.1
        free = (self.cu >= -U + body - 1e-6) & (self.cu <= U - body + 1e-6) & (self.cd >= d0 + body - 1e-6) & (self.cd <= D - body + 1e-6)
        for b in fl["blocks"]:
            inside = (self.cu > b["u0"] - body + 1e-6) & (self.cu < b["u1"] + body - 1e-6) & (self.cd > b["d0"] - body + 1e-6) & (self.cd < b["d1"] + body - 1e-6)
            free &= ~inside
        self.free = free
        self.tall = [b for b in fl["blocks"] if b["h"] >= RULES["tall"]]
        self.tb = np.array([[b["u0"], b["u1"], b["d0"], b["d1"]] for b in self.tall], float).reshape(-1, 4)
        # the doorway's cell (the first a body stands in inside the door: 1.5 in from the front wall's face)
        du = (fl["door"][0] + fl["door"][1]) / 2
        self.door = self.cell(du, d0 + 1.5)
        assert self.free[self.door], "the door's cell is not free"
        # where each item can be taken from
        self.take = []
        for it in fl["items"]:
            su, sd = it["u"], it["d"]
            nu, nd = it["n"]
            dist = np.hypot(self.cu - su, self.cd - sd)
            # (n = (0, 0): an item on a low shelf's top, taken from any side)
            side = (((self.cu - su) * nu + (self.cd - sd) * nd) > 0.3) if (nu or nd) else np.ones_like(free)
            eye = np.array([su + 0.3 * nu, sd + 0.3 * nd])
            los = self.los(eye, self.cu, self.cd)
            t = free & (dist <= RULES["take_reach"]) & side & los
            assert t.any(), "item %s cannot be taken from anywhere" % it.get("name")
            self.take.append(t)

    def cell(self, u, d):
        i = int(math.floor(u - self.u0))
        j = int(math.floor(d - self.d0))
        return (min(max(j, 0), self.H - 1), min(max(i, 0), self.W - 1))

    def pos(self, c):
        return (self.u0 + c[1] + 0.5, self.d0 + c[0] + 0.5)

    # a clear line from `eye` (u, d) to each (pu, pd): no tall block crossed
    def los(self, eye, pu, pd):
        ok = np.ones(np.shape(pu), bool)
        ex, ey = eye
        dx, dy = pu - ex, pd - ey
        with np.errstate(divide="ignore", invalid="ignore"):
            for (u0, u1, d0, d1) in self.tb:
                tx0 = np.where(dx != 0, (u0 - ex) / dx, np.where((ex > u0) & (ex < u1), -np.inf, np.inf))
                tx1 = np.where(dx != 0, (u1 - ex) / dx, np.where((ex > u0) & (ex < u1), np.inf, np.inf))
                ty0 = np.where(dy != 0, (d0 - ey) / dy, np.where((ey > d0) & (ey < d1), -np.inf, np.inf))
                ty1 = np.where(dy != 0, (d1 - ey) / dy, np.where((ey > d0) & (ey < d1), np.inf, np.inf))
                tmin = np.maximum(np.minimum(tx0, tx1), np.minimum(ty0, ty1))
                tmax = np.minimum(np.maximum(tx0, tx1), np.maximum(ty0, ty1))
                hit = (tmax > tmin + 1e-9) & (tmax > 1e-9) & (tmin < 1 - 1e-9)
                ok &= ~hit
        return ok

    # what the guard at (gu, gd) facing `heading` sees: the cone (range, half angle) and the circle round him, with
    # a clear line (RULES). pu, pd: points.
    def seen(self, gu, gd, heading, pu, pd, R=None, A=None):
        R = RULES["sight_range"] if R is None else R
        A = RULES["sight_half_angle"] if A is None else A
        dx, dy = pu - gu, pd - gd
        dist = np.hypot(dx, dy)
        ang = np.degrees(np.arctan2(dy, dx))
        off = np.abs((ang - heading + 180.0) % 360.0 - 180.0)
        inside = ((dist <= R) & (off <= A)) | (dist <= RULES["near_radius"])
        return inside & self.los((gu, gd), pu, pd)

    # the lit patch as a polygon (the floor fan the client draws): `n` rays across the cone, each cut at the first
    # tall block or wall
    def fan(self, gu, gd, heading, n=48, R=None, A=None):
        R = RULES["sight_range"] if R is None else R
        A = RULES["sight_half_angle"] if A is None else A
        U, d0, D = self.fl["U"], F.ROOM_D0, self.fl["D"]
        pts = [(gu, gd)]
        for k in range(n + 1):
            a = math.radians(heading - A + 2 * A * k / n)
            dx, dy = math.cos(a), math.sin(a)
            t = R
            # the room's walls
            for (lo, hi, o, dd) in ((-U, U, gu, dx), (d0, D, gd, dy)):
                if dd > 1e-9:
                    t = min(t, (hi - o) / dd)
                elif dd < -1e-9:
                    t = min(t, (lo - o) / dd)
            for (u0, u1, b0, b1) in self.tb:
                tx0, tx1 = ((u0 - gu) / dx, (u1 - gu) / dx) if abs(dx) > 1e-9 else ((-math.inf, math.inf) if u0 < gu < u1 else (math.inf, math.inf))
                ty0, ty1 = ((b0 - gd) / dy, (b1 - gd) / dy) if abs(dy) > 1e-9 else ((-math.inf, math.inf) if b0 < gd < b1 else (math.inf, math.inf))
                tmin = max(min(tx0, tx1), min(ty0, ty1))
                tmax = min(max(tx0, tx1), max(ty0, ty1))
                if tmax > tmin and tmax > 0 and tmin < t:
                    t = max(tmin, 0.0)
            pts.append((gu + dx * t, gd + dy * t))
        return pts


def dilate(a, square):
    # a: [..., H, W] bool, grown by one cell (the 4 neighbours; the 8 with `square`)
    out = a.copy()
    out[..., 1:, :] |= a[..., :-1, :]
    out[..., :-1, :] |= a[..., 1:, :]
    out[..., :, 1:] |= a[..., :, :-1]
    out[..., :, :-1] |= a[..., :, 1:]
    if square:
        out[..., 1:, 1:] |= a[..., :-1, :-1]
        out[..., 1:, :-1] |= a[..., :-1, 1:]
        out[..., :-1, 1:] |= a[..., 1:, :-1]
        out[..., :-1, :-1] |= a[..., 1:, 1:]
    return out


# ---------------------------------------------------------------------------------------------------------------
# WHAT THE ROUND LIGHTS, tick by tick over one whole round (it repeats), and what a thief keeping a margin avoids
# ---------------------------------------------------------------------------------------------------------------
class Light:
    def __init__(self, grid, patrol):
        self.P = int(round(patrol.period / TAU))
        self.dt = patrol.period / self.P  # the round in P equal ticks (within 0.1 % of TAU)
        vis = np.zeros((self.P, grid.H, grid.W), bool)
        self.pose = []
        for n in range(self.P):
            gu, gd, h, _ = patrol.pose(n * self.dt)
            self.pose.append((gu, gd, h))
            vis[n] = grid.seen(gu, gd, h, grid.cu, grid.cd)
        self.vis = vis

    # unsafe[n]: lit at some tick within margin_t s of n, grown by margin_cells studs
    def unsafe(self, margin_t, margin_cells):
        pad = int(round(margin_t / TAU))
        P = self.P
        v = self.vis.astype(np.int32)
        reps = 1 + (2 * pad) // P + 1
        ext = np.concatenate([v] * (reps + 1), axis=0)
        cs = np.concatenate([np.zeros((1,) + v.shape[1:], np.int32), np.cumsum(ext, axis=0, dtype=np.int32)], axis=0)
        # window [n - pad, n + pad] of the periodic sequence = ext[n - pad + P .. n + pad + P]
        lo = np.arange(P) - pad + P
        hi = np.arange(P) + pad + P + 1
        while lo.min() < 0:
            lo += P
            hi += P
        u = (cs[hi] - cs[lo]) > 0
        for k in range(margin_cells):
            u = dilate(u, k % 2 == 0)
        return u


# ---------------------------------------------------------------------------------------------------------------
# THE SCRIPTED THIEF: the quickest way to take every item and walk out, never inside the guard's sight while he
# carries anything (with `margin` to spare: lit within margin_t s, grown margin_cells studs, counts as lit), found on
# the grid by a search over (where, when, which items are taken): every set of items at once. He knows the round (it
# repeats). Before the first take he may be seen (the guard reacts only to someone carrying).
# A take: stand in the item's take cells for the hold, unseen all through it (the first: unseen as it ends).
# ---------------------------------------------------------------------------------------------------------------
def thief(grid, uns, start_tick, max_s=None, history=True, order=None):
    # order = None: any order (every set of items is a state); a list = that tour, item by item (the states are how
    # many of it are taken)
    max_s = RULES["thief_max_s"] if max_s is None else max_s
    P = uns.shape[0]
    N = len(grid.take)
    Hk = int(math.ceil(RULES["take_hold"] / TAU))
    n_ticks = int(max_s / TAU)
    free = grid.free
    Hh, W = free.shape
    ui = uns.astype(np.int32)
    reps = (Hk + 1) // P + 2
    ext = np.concatenate([ui] * reps, axis=0)
    cs = np.concatenate([np.zeros((1, Hh, W), np.int32), np.cumsum(ext, axis=0, dtype=np.int32)], axis=0)
    hs = (cs[np.arange(P) + Hk + 1] - cs[np.arange(P)]) == 0  # safe through the whole hold that starts at tick g
    nuns = ~uns
    takes_flat = [np.flatnonzero(t) for t in grid.take]
    # the states and the takes between them: per item, the states it can be taken in (carrying) and where each leads;
    # `first`: item -> the state after it when it is the first take
    idx_wo, idx_w, first = [], [], {}
    if order is None:
        M = 1 << N
        full = M - 1
        for i in range(N):
            wo = np.array([m for m in range(1, M) if not (m >> i) & 1], dtype=np.intp)
            idx_wo.append(wo)
            idx_w.append(wo | (1 << i))
            first[i] = 1 << i
        def before(m, i):  # the state a take of item i led to m from; None if it cannot have
            return (m & ~(1 << i)) if (m >> i) & 1 else None
    else:
        assert sorted(order) == list(range(N))
        M = N + 1
        full = N
        where = {it: k for k, it in enumerate(order)}
        for i in range(N):
            k = where[i]
            idx_wo.append(np.array([k] if k >= 1 else [], dtype=np.intp))
            idx_w.append(np.array([k + 1] if k >= 1 else [], dtype=np.intp))
        first[order[0]] = 1
        def before(m, i):
            return (m - 1) if (m >= 1 and order[m - 1] == i) else None
    R = np.zeros((M, Hh, W), bool)
    R[0][grid.door] = True
    pend = np.zeros((Hk + 1, M, Hh * W), bool)
    hist = []
    done = None
    door_flat = grid.door[0] * W + grid.door[1]
    for n in range(n_ticks):
        slot = n % (Hk + 1)
        R2 = R.reshape(M, -1)
        R2 |= pend[slot]
        pend[slot].fill(False)
        if history:
            hist.append(np.packbits(R2, axis=1))
        if R2[full, door_flat]:
            done = n
            break
        g = (start_tick + n) % P
        arr = pend[(n + Hk) % (Hk + 1)]
        hsg = hs[g].reshape(-1)
        fin = nuns[(g + Hk) % P].reshape(-1)
        for i in range(N):
            cols = takes_flat[i]
            if idx_wo[i].size:
                ok = cols[hsg[cols]]
                if ok.size:
                    sub = R2[np.ix_(idx_wo[i], ok)]
                    if sub.any():
                        arr[np.ix_(idx_w[i], ok)] |= sub
            if i in first:
                ok0 = cols[fin[cols] & R2[0, cols]]
                if ok0.size:
                    arr[first[i], ok0] = True
        nxt = dilate(R, n % 2 == 0)
        nxt &= free
        nxt[1:] &= nuns[(g + 1) % P]
        R = nxt
    if done is None:
        return None
    if not history:
        return {"ticks": done, "seconds": done * TAU}
    if order is not None:
        return least_walk(grid, uns, start_tick, order, done, hs, nuns, Hk)

    def has(n, m, c):
        f = c[0] * W + c[1]
        return bool((hist[n][m, f >> 3] >> (7 - (f & 7))) & 1)

    def unsafe_at(n, c):
        return bool(uns[(start_tick + n) % P][c])

    # the way back through the layers: a wait where he could wait, else a take, else a step
    path = [(done, grid.door, full, None)]
    n, m, c = done, full, grid.door
    takes = []
    guard = 0
    while n > 0:
        guard += 1
        assert guard < 200000
        if has(n - 1, m, c):
            n -= 1
            path.append((n, c, m, None))
            continue
        got = False
        if n - Hk >= 0:
            for i in range(N):
                pm = before(m, i)
                if pm is None:
                    continue
                if not grid.take[i][c] or not has(n - Hk, pm, c):
                    continue
                if pm != 0 and any(unsafe_at(k, c) for k in range(n - Hk, n + 1)):
                    continue
                if pm == 0 and unsafe_at(n, c):
                    continue
                takes.append((n, i, c))
                for k in range(1, Hk + 1):
                    path.append((n - k, c, pm, i))
                n, m = n - Hk, pm
                got = True
                break
        if got:
            continue
        square = (n - 1) % 2 == 0
        moved = False
        for dj in (-1, 0, 1):
            for di in (-1, 0, 1):
                if (dj, di) == (0, 0) or (not square and dj != 0 and di != 0):
                    continue
                c2 = (c[0] + dj, c[1] + di)
                if 0 <= c2[0] < Hh and 0 <= c2[1] < W and has(n - 1, m, c2):
                    n, c = n - 1, c2
                    path.append((n, c, m, None))
                    moved = True
                    break
            if moved:
                break
        assert moved, "the way back broke at tick %d" % n
    path.reverse()
    takes.reverse()
    return {"ticks": done, "seconds": done * TAU, "path": path, "takes": takes}


# The tour thief's way, drawn: of all the ways that finish at the same tick, the one that walks the fewest studs
# (the same rules as the search above, with "fewest studs so far" in place of "can be here").
def least_walk(grid, uns, start_tick, order, done, hs, nuns, Hk):
    P = uns.shape[0]
    N = len(order)
    M = N + 1
    free = grid.free
    Hh, W = free.shape
    INF = np.float32(1e9)
    cost = np.full((M, Hh, W), INF, np.float32)
    cost[0][grid.door] = 0
    pend = np.full((Hk + 1, M, Hh, W), INF, np.float32)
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
        slot = n % (Hk + 1)
        np.minimum(cost, pend[slot], out=cost)
        pend[slot].fill(INF)
        layers.append(cost.copy())
        if n == done:
            break
        g = (start_tick + n) % P
        arr = pend[(n + Hk) % (Hk + 1)]
        for k in range(N):
            t = grid.take[order[k]]
            ok = t & (nuns[(g + Hk) % P] if k == 0 else hs[g])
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
        # a take that ended here at this tick
        if m >= 1 and n - Hk >= 0:
            i = order[m - 1]
            g0 = (start_tick + n - Hk) % P
            ok = grid.take[i][c] and (bool(nuns[(g0 + Hk) % P][c]) if m == 1 else bool(hs[g0][c]))
            if ok and abs(layers[n - Hk][m - 1][c] - v) < EPS:
                takes.append((n, i, c))
                for k in range(1, Hk + 1):
                    path.append((n - k, c, m - 1, i))
                n, m = n - Hk, m - 1
                continue
        raise AssertionError("the least-walk way back broke at tick %d" % n)
    path.reverse()
    takes.reverse()
    walked = float(layers[done][N][grid.door])
    return {"ticks": done, "seconds": done * TAU, "path": path, "takes": takes, "walked": walked}


# ---------------------------------------------------------------------------------------------------------------
# THE CARELESS THIEF: walks the shortest tour (nearest item first) with no look at the guard. The guard's rules
# as the server will run them at 10 Hz: seen while carrying fills the noticing meter; full = "!" for Alert s; then he
# runs the shortest way to where the thief is; within reach = caught. The thief runs for the door from the "!".
# ---------------------------------------------------------------------------------------------------------------
def bfs(free, start, goals=None):
    H, W = free.shape
    dist = np.full(free.shape, np.inf)
    dist[start] = 0.0
    import heapq
    pq = [(0.0, start)]
    while pq:
        d, c = heapq.heappop(pq)
        if d > dist[c]:
            continue
        for dj in (-1, 0, 1):
            for di in (-1, 0, 1):
                if dj == 0 and di == 0:
                    continue
                c2 = (c[0] + dj, c[1] + di)
                if not (0 <= c2[0] < H and 0 <= c2[1] < W) or not free[c2]:
                    continue
                if dj != 0 and di != 0 and (not free[c[0] + dj, c[1]] or not free[c[0], c[1] + di]):
                    continue
                nd = d + (1.4142 if dj != 0 and di != 0 else 1.0)
                if nd < dist[c2]:
                    dist[c2] = nd
                    heapq.heappush(pq, (nd, c2))
    return dist


def step_along(grid, dist_to_goal, pos, speed, dt):
    # move `speed * dt` studs downhill on a distance field (cell to cell, straight between centres)
    left = speed * dt
    pu, pd = pos
    guard = 0
    while left > 1e-6:
        guard += 1
        if guard > 50:
            break
        c = grid.cell(pu, pd)
        best, bc = dist_to_goal[c], None
        for dj in (-1, 0, 1):
            for di in (-1, 0, 1):
                c2 = (c[0] + dj, c[1] + di)
                if (dj or di) and 0 <= c2[0] < grid.H and 0 <= c2[1] < grid.W and grid.free[c2] and dist_to_goal[c2] < best - 1e-9:
                    if dj != 0 and di != 0 and (not grid.free[c[0] + dj, c[1]] or not grid.free[c[0], c[1] + di]):
                        continue
                    best, bc = dist_to_goal[c2], c2
        if bc is None:
            # at the goal's cell: walk to its centre
            tu, td = grid.pos(c)
        else:
            tu, td = grid.pos(bc)
        dx, dy = tu - pu, td - pd
        L = math.hypot(dx, dy)
        if L < 1e-6:
            break
        s = min(left, L)
        pu, pd = pu + dx / L * s, pd + dy / L * s
        left -= s
        if bc is None:
            break
    return (pu, pd)


def careless(grid, patrol, t_start, max_s=120.0):
    fl = grid.fl
    dt = 0.1
    N = len(grid.take)
    door = grid.door
    dist_door = bfs(grid.free, door)
    # nearest-item-first tour
    pos = grid.pos(door)
    taken = []
    left = list(range(N))
    t = 0.0
    meter = 0.0
    state = "patrol"
    alert_at = None
    gpos = None
    log = {"events": [], "thief": [], "guard": []}
    hold = 0.0
    target = None
    tdist = None
    seen_once = None
    lost = 0.0
    while t < max_s:
        gu, gd, gh, _ = patrol.pose(t_start + t)
        if state == "patrol":
            gpos = (gu, gd)
        carrying = len(taken)
        # the guard's eye
        if state in ("patrol", "alert"):
            hx = gh
            if state == "alert":
                hx = math.degrees(math.atan2(pos[1] - gpos[1], pos[0] - gpos[0]))
            see = bool(grid.seen(gpos[0], gpos[1], hx, np.array(pos[0]), np.array(pos[1])))
        else:
            # in a chase: a clear line within the chase range, any direction
            dd = math.hypot(pos[0] - gpos[0], pos[1] - gpos[1])
            see = dd <= RULES["chase_sight"] and bool(grid.los(gpos, np.array(pos[0]), np.array(pos[1])))
        if state == "patrol":
            if carrying > 0 and see:
                meter = min(1.0, meter + dt / RULES["notice"])
                if seen_once is None:
                    seen_once = t
            else:
                meter = max(0.0, meter - dt / RULES["notice_drain"])
            if meter >= 1.0:
                state = "alert"
                alert_at = t
                log["events"].append(("seen", round(t, 2), carrying, pos, gpos))
        elif state == "alert":
            if t - alert_at >= RULES["alert"]:
                state = "chase"
                log["events"].append(("chase", round(t, 2), carrying, pos, gpos))
        elif state == "chase":
            gd_field = bfs(grid.free, grid.cell(pos[0], pos[1]))
            gpos = step_along(grid, gd_field, gpos, RULES["guard_run"], dt)
            lost = 0.0 if see else lost + dt
            if math.hypot(pos[0] - gpos[0], pos[1] - gpos[1]) <= RULES["catch_reach"]:
                log["events"].append(("caught", round(t, 2), carrying, pos, gpos))
                log["result"] = "caught"
                break
            if lost >= RULES["lost"]:
                log["events"].append(("lost", round(t, 2), carrying, pos, gpos))
                log["result"] = "lost him"
                break
        # the thief
        if state == "patrol":
            if target is None and left:
                c = grid.cell(pos[0], pos[1])
                dnow = bfs(grid.free, c)
                best = None
                for i in left:
                    cells = np.argwhere(grid.take[i])
                    k = min(cells, key=lambda cc: dnow[tuple(cc)])
                    if best is None or dnow[tuple(k)] < best[0]:
                        best = (dnow[tuple(k)], i, tuple(k))
                target = (best[1], best[2])
                tdist = bfs(grid.free, best[2])
            if target is None and not left:
                # all taken: out
                pos = step_along(grid, dist_door, pos, RULES["player_speed"], dt)
                if grid.cell(pos[0], pos[1]) == door and math.hypot(pos[0] - grid.pos(door)[0], pos[1] - grid.pos(door)[1]) < 0.3:
                    log["events"].append(("out", round(t, 2), carrying, pos, gpos))
                    log["result"] = "out with %d" % carrying
                    break
            elif target is not None:
                if grid.cell(pos[0], pos[1]) == target[1]:
                    hold += dt
                    if hold >= RULES["take_hold"]:
                        taken.append(target[0])
                        left.remove(target[0])
                        log["events"].append(("take", round(t, 2), len(taken), pos, gpos))
                        target, hold = None, 0.0
                else:
                    pos = step_along(grid, tdist, pos, RULES["player_speed"], dt)
        else:
            # the "!" is up or he is coming: run for the door (0.3 s to react)
            if t - alert_at >= 0.3:
                pos = step_along(grid, dist_door, pos, RULES["player_speed"], dt)
                if grid.cell(pos[0], pos[1]) == door and math.hypot(pos[0] - grid.pos(door)[0], pos[1] - grid.pos(door)[1]) < 0.3:
                    log["events"].append(("out", round(t, 2), carrying, pos, gpos))
                    log["result"] = "out with %d" % carrying
                    break
        log["thief"].append((round(t, 2), round(pos[0], 2), round(pos[1], 2)))
        log["guard"].append((round(t, 2), round(gpos[0], 2), round(gpos[1], 2), state))
        t += dt
    log.setdefault("result", "time up")
    log["seconds"] = round(t, 2)
    log["first_seen"] = seen_once
    return log


# ---------------------------------------------------------------------------------------------------------------
def coverage(grid, patrol):
    # the share of the floor a body can stand on that the patrol lights at some moment of a round, and the longest
    # any standing spot goes unlit
    n = int(patrol.period / 0.1) + 1
    ever = np.zeros_like(grid.free)
    last = np.full(grid.free.shape, -1.0)
    gap = np.zeros(grid.free.shape)
    first = np.full(grid.free.shape, np.nan)
    for k in range(2 * n):
        t = k * 0.1
        gu, gd, h, _ = patrol.pose(t)
        v = grid.seen(gu, gd, h, grid.cu, grid.cd) & grid.free
        ever |= v
        if k >= n:
            gap = np.where(v, np.maximum(gap, np.where(last >= 0, t - last, 0)), gap)
        last = np.where(v, t, last)
    share = float(ever[grid.free].mean())
    return share, ever, gap


def tour_of(grid):
    # item to item, the nearest next by walking distance, from the door
    N = len(grid.take)
    cur = grid.door
    left = list(range(N))
    order = []
    while left:
        dist = bfs(grid.free, cur)
        best = None
        for i in left:
            cells = np.argwhere(grid.take[i])
            k = min(cells, key=lambda cc: dist[tuple(cc)])
            if best is None or dist[tuple(k)] < best[0]:
                best = (dist[tuple(k)], i, tuple(k))
        order.append(best[1])
        left.remove(best[1])
        cur = best[2]
    return order


def run_floor(key, verbose=True):
    fl = F.FLOORS[key]
    RULES["take_hold"] = RULES["take_all"] / len(fl["items"])
    grid = Grid(fl)
    patrol = Patrol(fl["route"], RULES["guard_walk"], RULES["turn_rate"], RULES["fillet"])
    light = Light(grid, patrol)
    out = {"key": key, "period": round(patrol.period, 2), "route_length": round(patrol.length, 1), "N": len(fl["items"]),
           "free_cells": int(grid.free.sum())}
    share, ever, gap = coverage(grid, patrol)
    out["lit_share"] = round(share, 3)
    out["lit_now"] = round(float((light.vis & grid.free).sum(axis=(1, 2)).mean() / grid.free.sum()), 3)
    out["never_lit_cells"] = int((grid.free & ~ever).sum())
    phases = RULES["phases"]
    tour = tour_of(grid)
    out["tour"] = tour
    out["take_hold"] = RULES["take_hold"]
    out["dt"] = light.dt
    out["P"] = light.P
    for name, (mt, mc) in RULES["thieves"].items():
        uns = light.unsafe(mt, mc)
        runs, kept = [], []
        ph = phases if (name != "perfect" or out["N"] <= 8) else 4
        for k in range(ph):
            st = int(round(light.P * k / ph))
            # "perfect" takes them in any order; "careful" goes item to item, the nearest next (as a person would)
            r = thief(grid, uns, st, order=(None if name == "perfect" else tour))
            if r is None:
                runs.append(None)
                if verbose:
                    print("  %s  %-8s start %5.1f s into the round: NO WAY in %g s" % (key, name, st * TAU, RULES["thief_max_s"]))
                continue
            runs.append(round(r["seconds"], 2))
            r["st"] = st
            kept.append(r)
            if verbose:
                print("  %s  %-8s start %5.1f s into the round: all %d unseen in %5.1f s  order %s" % (
                    key, name, st * TAU, out["N"], r["seconds"], [i for (_, i, _) in r["takes"]]))
        good = [x for x in runs if x is not None]
        o = {"runs": runs, "margin_t": mt, "margin_cells": mc}
        if good:
            o["mean"], o["min"], o["max"] = round(float(np.mean(good)), 1), round(float(np.min(good)), 1), round(float(np.max(good)), 1)
            rr = min(kept, key=lambda r: abs(r["seconds"] - o["mean"]))
            o["shown"] = {
                "start_tick": rr["st"], "t0": round(rr["st"] * light.dt, 3), "seconds": round(rr["seconds"], 2), "dt": light.dt,
                "path": [(n, grid.pos(c)[0], grid.pos(c)[1], m, (-1 if tk is None else tk)) for (n, c, m, tk) in rr["path"]],
                "takes": [(n, i, grid.pos(c)[0], grid.pos(c)[1]) for (n, i, c) in rr["takes"]],
            }
        out[name] = o
        if verbose:
            print("%s  %-8s (%.2f s, %d studs to spare): %s" % (key, name, mt, mc,
                  ("mean %.1f s (%.1f .. %.1f) over %d starts%s" % (o["mean"], o["min"], o["max"], len(good), "" if len(good) == len(runs) else ", %d with NO WAY" % (len(runs) - len(good)))) if good else "NO WAY"))
    cl = []
    for k in range(phases):
        t0 = patrol.period * k / phases
        lg = careless(grid, patrol, t0)
        cl.append({"t0": round(t0, 2), "result": lg["result"], "seconds": lg["seconds"], "events": [(e[0], e[1], e[2]) for e in lg["events"]],
                   "thief": lg["thief"], "guard": lg["guard"]})
        if verbose:
            ev = ", ".join("%s@%.1f(%d)" % (e[0], e[1], e[2]) for e in lg["events"] if e[0] != "take")
            print("  %s  careless, start %5.1f: %-12s %5.1f s   %s" % (key, t0, lg["result"], lg["seconds"], ev))
    out["careless"] = cl
    if verbose:
        print("%s: round %.1f s over %.0f studs; lit at any moment %.0f %% of the standing floor, %.0f %% at some moment of a round (%d cells never)" % (
            key, patrol.period, patrol.length, 100 * out["lit_now"], 100 * share, out["never_lit_cells"]))
    return out, grid, patrol


if __name__ == "__main__":
    keys = sys.argv[1:] or list(F.FLOORS.keys())
    res = {}
    for k in keys:
        out, grid, patrol = run_floor(k)
        res[k] = out
    here = os.path.dirname(os.path.abspath(__file__))
    # keep the other floors' results when one floor is run alone
    path = os.path.join(here, "s1_results.json")
    old = {}
    if os.path.exists(path):
        try:
            old = json.load(open(path))
        except Exception:
            old = {}
    old.update(res)
    json.dump(old, open(path, "w"))
    print("written", path)
