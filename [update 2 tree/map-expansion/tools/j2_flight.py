# j2_flight.py (J2, 2026-11-24): the car's flight over a line, with the game's own rules, F5's model (tools/f5_geom.py)
# plus two things F5 left out: the TERRAIN under the line (from the J2 dump's 10-stud grid) and BOOST HELD IN THE AIR.
#
# The rules (read in src\, 2026-11-24):
#   gravity the car feels 90 (Tune.GravComp); no air drag; a touchdown over 60 into the surface wrecks (DriveConfig
#   .Crash.WreckSpeed; F5's bands: under 45 clean, 45-60 hard). LAUNCH plates: RaceFeatureController's rule, mirrored
#   as in f5_geom.fly (velocity driven to (V along, U up) over T, weight held, at most 420 studs/s^2, up to 0.25 s more).
#   BOOST held in the air (AChassis/Arcade.lua 962-1063, 1188-1199; DriveConfig.AChassis.AirControl): the jets burn, so
#   air control is on at once; with no W/S the nose keeps the pitch it left the ground with (it does NOT follow the arc);
#   while falling (vel.Y < 0) lower than AutoLevelHeight 9 over what is under it, the nose eases level at 3.5 / s, and
#   (rising slower than 8) it is clamped to 0.35 rad .. 65 deg by that height; the velocity is pulled toward the nose at
#   Follow = 1.6 / s (force (|v| nose - v) x 1.6): the path flattens toward the nose's line. No thrust in the air.
#   Without BOOST (hands off) the nose follows the arc and the path is a plain parabola.
# The car is its wheel point (y = the bottom of the wheels; the chassis centre is 1.85 over it), the body 7 wide
# (Tune.Rig Collider 7.0: lats -3.5, 0, 3.5), its roof 4.2 over the wheel point.
import math, os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import f5_geom as g

G = g.G
FOLLOW = 1.6
AUTO_LEVEL_H = 9.0
AUTO_LEVEL_RATE = 3.5
AUTO_LEVEL_CLIMB = 8.0
LAND_TILT = 0.35
MAX_PITCH = math.radians(65)
CHASSIS_Y = g.CHASSIS_Y
LATS = (-3.5, 0.0, 3.5)
WRECK = 60.0
LIMIT = 55.0  # the contract's: none over 55
MARGIN = 45.0  # F5's clean band


class Ground:
    """the terrain along a line: a function s -> y (min over the car's lats), with its slope"""

    def __init__(self, grid, line, lats=LATS):
        self.grid, self.line, self.lats = grid, line, lats

    def y(self, s):
        best = None
        for t in self.lats:
            x, z = self.line.at(s, t)
            v = self.grid.terrain(x, z)
            if v is None:
                return None
            best = v if best is None else max(best, v)
        return best


def surface(prof, ground, s, y):
    """the highest solid top at s at or under y + 0.01 (a part or the terrain): (top, what)"""
    top, part = prof.top_below(s, y) if prof else (None, None)
    gy = ground.y(s) if ground else None
    if gy is not None and gy <= y + 0.01 and (top is None or gy > top):
        return gy, "Terrain"
    return top, (part.name if part else None)


def fly(prof, ground, s, y, vs, vy, boost=False, pitch0=0.0, launch=None, dt=1 / 240.0, tmax=8.0):
    """from (s, y) at (vs, vy); returns a dict with the touchdown: s, y, vs, vy, on (name), how ('top' | 'face' | 'under' |
    'none'), vn (speed into the surface), ang (the surface's slope, deg), path"""
    path = [(s, y)]
    t = 0.0
    lz = launch
    alpha = pitch0
    while t < tmax:
        # the launch's end
        if lz:
            vsT, vyT, T = lz
            if t >= T + 0.25 or (t >= T and math.hypot(vsT - vs, vyT - vy) <= 4):
                lz = None
        acc_s, acc_y = 0.0, -G
        if lz:
            vsT, vyT, T = lz
            left = max(T - t, dt, 1 / 240.0)
            ws, wy = (vsT - vs) / left, (vyT - vy) / left + G
            m = math.hypot(ws, wy)
            if m > g.LAUNCH_MAXACC:
                ws, wy = ws / m * g.LAUNCH_MAXACC, wy / m * g.LAUNCH_MAXACC
            acc_s += ws
            acc_y += wy
        if boost:
            sy, _ = surface(prof, ground, s, y + 0.5)
            height = y - sy if sy is not None else 400.0
            if vy < 0 and height < AUTO_LEVEL_H:
                alpha *= math.exp(-AUTO_LEVEL_RATE * dt)
            if vy < AUTO_LEVEL_CLIMB and height < AUTO_LEVEL_H:
                half = AUTO_LEVEL_H * 0.5
                lim = LAND_TILT + (MAX_PITCH - LAND_TILT) * min(1.0, max(0.0, (height - half) / half))
                alpha = max(-lim, min(lim, alpha))
            if t > 0.02:
                sp = math.hypot(vs, vy)
                acc_s += FOLLOW * (sp * math.cos(alpha) - vs)
                acc_y += FOLLOW * (sp * math.sin(alpha) - vy)
        vs += acc_s * dt
        vy += acc_y * dt
        ns, ny = s + vs * dt, y + vy * dt
        t += dt
        if t > 0.02:
            # the roof meeting an underside
            if prof and prof.solid_at(ns, ny + g.ROOF) is not None and prof.solid_at(ns, ny) is None:
                return done(prof, ground, path, ns, ny, vs, vy, "under", prof.solid_at(ns, ny + g.ROOF).name, t)
            hit = prof.solid_at(ns, ny) if prof else None
            gy = ground.y(ns) if ground else None
            if hit is not None:
                above = prof.solid_at(ns, y)
                if above is not None:
                    # a ramp's surface met low: the car runs up it
                    top, part = prof.top_below(ns, ny + 1.5)
                    k = slope_at(prof, ground, ns, top) if top is not None else 0
                    if top is not None and top >= ny - 0.01 and 0.0 < k < math.tan(math.radians(35)):
                        return done(prof, ground, path, ns, top, vs, vy, "top", hit.name, t)
                    return done(prof, ground, path, ns, ny, vs, vy, "face", hit.name, t)
                if vy > 0:
                    return done(prof, ground, path, ns, ny, vs, vy, "under", hit.name, t)
                top, part = prof.top_below(ns, ny + 3)
                return done(prof, ground, path, ns, top if top is not None else ny, vs, vy, "top", hit.name, t)
            if gy is not None and ny <= gy:
                return done(prof, ground, path, ns, gy, vs, vy, "top", "Terrain", t)
        s, y = ns, ny
        path.append((s, y))
        if prof and prof.idx(s) is None:
            return done(prof, ground, path, s, y, vs, vy, "none", None, t)
    return done(prof, ground, path, s, y, vs, vy, "none", None, t)


def slope_at(prof, ground, s, y):
    a, _ = surface(prof, ground, s - 0.5, y + 2)
    b, _ = surface(prof, ground, s + 0.5, y + 2)
    if a is None or b is None:
        return 0.0
    return b - a


def done(prof, ground, path, s, y, vs, vy, how, on, t):
    r = {"s": s, "y": y, "vs": vs, "vy": vy, "how": how, "on": on, "t": t, "path": path + [(s, y)]}
    if how == "top":
        k = slope_at(prof, ground, s, y)
        ang = math.atan(k)
        r["vn"] = -(vs * -math.sin(ang) + vy * math.cos(ang))
        r["ang"] = math.degrees(ang)
    elif how == "face":
        r["vn"] = abs(vs)
        r["ang"] = 90.0
    elif how == "under":
        r["vn"] = abs(vy)
        r["ang"] = 0.0
    else:
        r["vn"] = 0.0
        r["ang"] = 0.0
    return r


def ramp_exit(v_foot, rise):
    """F5's assumption: no engine push up a ramp; the speed at its top. None: it does not get there on momentum (it
    drives up under power at a crawl)"""
    v2 = v_foot * v_foot - 2 * G * rise
    return math.sqrt(v2) if v2 > 0 else None


def verdict(r):
    if r["how"] == "top":
        if r["vn"] <= MARGIN:
            return "clean"
        if r["vn"] <= LIMIT:
            return "hard"
        if r["vn"] <= WRECK:
            return "OVER 55"
        return "WRECK"
    if r["how"] == "face":
        return "WALL" if r["vn"] > 22 else "bump"
    if r["how"] == "under":
        return "UNDERSIDE"
    return "flies on"
