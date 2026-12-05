# Contract G2: every launch proven (offline), with the game's own reach rules (tools/world_reach.lua in [UPDATE TREES\heist:
# the car a box 7.4 x 15.4 and 4.6 tall over its wheels, gravity Tune.GravComp 90, braking 65 studs/s^2 on a deck, a landing
# counts with the wheels 2+ inside the target's edge and room to stop). The push: RaceFeatureController's LAUNCH (staged):
# from the moment the chassis crosses the plate's middle going along its arrow, for T s the car's velocity is driven to
# (V along the arrow, U up) at the rate that gets there at T (gravity included), never over MaxAccel; then it flies.
# Entry speeds 25, 60, 100 and 150 studs/s (a crawl, a normal approach, flat out, BOOST) are each flown.
import math
from g2_geom import add, sub, mul, dot, cross, norm, unit, Y, part_corners

G = 90.0
RIDE = 1.85
HW, HL, HT = 3.7, 7.7, 4.6
BRAKE = 65.0
MAXACC = 420.0
ENTRY = (35.0, 60.0, 100.0, 150.0)  # (the launch fires from MinSpeed 30 along the arrow: slower = no launch)


def obb(rec):
    p = rec["p"]
    r = rec["x"]
    u = rec["y"]
    b = cross(r, u)
    return p, (r, u, b), (rec["s"][0] / 2, rec["s"][1] / 2, rec["s"][2] / 2)


def overlap_obb(c1, ax1, h1, c2, ax2, h2):
    # separating axis test, two oriented boxes
    axes = list(ax1) + list(ax2)
    for a in ax1:
        for b in ax2:
            c = cross(a, b)
            if norm(c) > 1e-6:
                axes.append(unit(c))
    d = sub(c2, c1)
    for L in axes:
        r1 = sum(h * abs(dot(a, L)) for a, h in zip(ax1, h1))
        r2 = sum(h * abs(dot(a, L)) for a, h in zip(ax2, h2))
        if abs(dot(d, L)) > r1 + r2:
            return False
    return True


def fly(world, arrow, plate_c, V, U, T, v_in, solids, land_ok, dt=1 / 240):
    # returns dict: path, touchdown, outcome
    fwd = unit((arrow[0], 0.0, arrow[2]))
    pos = (plate_c[0], plate_c[1] + RIDE, plate_c[2])
    vel = mul(fwd, v_in)
    t = 0.0
    tl = 0.0
    out = {"path": [], "hit": None}
    target = add(mul(fwd, V), (0.0, U, 0.0))
    launched = True
    while t < 8.0:
        if tl < T:
            left = max(T - tl, dt)
            need = sub(target, vel)
            acc = add(mul(need, 1.0 / left), (0.0, G, 0.0))
            if norm(acc) > MAXACC:
                acc = mul(unit(acc), MAXACC)
            acc = add(acc, (0.0, -G, 0.0))
            tl += dt
        else:
            acc = (0.0, -G, 0.0)
        vel = add(vel, mul(acc, dt))
        pos = add(pos, mul(vel, dt))
        t += dt
        out["path"].append(pos)
        bottom = pos[1] - RIDE
        # the car's box this step (its heading along fwd; level)
        c = (pos[0], bottom + HT / 2, pos[2])
        axes = (cross(fwd, Y), Y, fwd)
        half = (HW, HT / 2, HL)
        # touchdown on a landing surface: the wheels at it, falling
        if vel[1] < 0:
            hit_land = land_ok(pos, bottom)
            if hit_land is not None:
                out["touch"] = (pos, vel, t, hit_land)
                return out
        if tl >= T and t > 0.15:
            gy = world.ground(pos[0], pos[2])
            if bottom < gy + 0.3 and t > T + 0.1:
                out["touch"] = (pos, vel, t, None)
                out["why"] = "came down on the ground (%.1f) short of / past the landing" % gy
                return out
            for (sc, sax, sh, nm) in solids:
                if overlap_obb(c, axes, half, sc, sax, sh):
                    out["hit"] = nm
                    out["why"] = "hits %s on the way" % nm
                    return out
    out["why"] = "timeout"
    return out
