# f5_geom.py (F5, 2026-11-24): the dump's parts as solids, vertical columns along a line, and the flight of a car's
# wheel point over them. Read-only on stage_readback\F5_stunts*.lua.
#
# A part row: cf = 12 numbers (x, y, z, then the rotation matrix ROW by row), s = size, k = shape (Block / WedgePart /
# Cylinder / ...), cc = CanCollide. Only CanCollide parts are solid. Wedge (Roblox): solid where y/sy <= z/sz in its own
# frame (the high edge at +Z, the slope faces -Z and up). Cylinder: its axis is local X.
import json, math, os, sys

ROOT = r"C:\Users\physt\Desktop\Roblox Games\Fast Games\Roadster Escape\[update 2 tree\map-expansion\stage_readback"

# THE GAME'S NUMBERS (read in src\, 2026-11-24)
G = 90.0            # AChassis Tune.GravComp: the car feels 90 studs/s^2 (Build.lua #GRAVCOMP; workspace.Gravity 196.2 is compensated)
WRECK = 60.0        # DriveConfig.Crash.WreckSpeed: a one-frame velocity change over this = a wreck (Arcade.step impacts)
IMPACT = 22.0       # DriveConfig.AChassis.Crash.ImpactMin: crash sound
FLOAT_KEEP = 0.3    # Race/FeatureConfig.Float.Gravity: share of gravity left in a RaceFloat zone (Lift 0)
FLOAT_EASE = 0.2    # FeatureConfig.Float.Ease (s)
LAUNCH_MAXACC = 420.0  # RaceFeatureController LAUNCH_MAXACC
CHASSIS_Y = 1.85    # Tune.Rig.ChassisY: chassis centre over the road


def load_units():
    units = []
    for fn in ("F5_stunts.lua", "F5_stunts_2.lua"):
        with open(os.path.join(ROOT, fn), encoding="utf-8") as f:
            for line in f:
                line = line.strip()
                if line:
                    units.append(json.loads(line))
    return {u["name"]: u for u in units}


class Solid:
    __slots__ = ("name", "kind", "c", "X", "Y", "Z", "s", "tags", "attrs", "parent", "rad")

    def __init__(self, p):
        cf = p["cf"]
        self.name = p["n"]
        self.kind = p["k"]
        self.c = (cf[0], cf[1], cf[2])
        r = cf[3:12]
        self.X = (r[0], r[3], r[6])
        self.Y = (r[1], r[4], r[7])
        self.Z = (r[2], r[5], r[8])
        self.s = tuple(p["s"])
        self.tags = p.get("t") or []
        self.attrs = p.get("a") or {}
        if isinstance(self.attrs, list):
            self.attrs = {}
        self.parent = p.get("p")
        self.rad = 0.5 * math.sqrt(self.s[0] ** 2 + self.s[1] ** 2 + self.s[2] ** 2)

    def local(self, P):
        d = (P[0] - self.c[0], P[1] - self.c[1], P[2] - self.c[2])
        return (dot(d, self.X), dot(d, self.Y), dot(d, self.Z))

    def look(self):
        return (-self.Z[0], -self.Z[1], -self.Z[2])

    def column(self, x, z):
        """y-intervals of this solid on the vertical line (x, z): list of (y0, y1)."""
        # d(y) = (x - cx, y - cy, z - cz); a local coordinate = A + B * y
        def lin(ax):
            A = (x - self.c[0]) * ax[0] + (-self.c[1]) * ax[1] + (z - self.c[2]) * ax[2]
            return A, ax[1]
        lo, hi = -1e9, 1e9

        def clamp(A, B, bound_lo, bound_hi):
            # bound_lo <= A + B y <= bound_hi
            nonlocal lo, hi
            if abs(B) < 1e-9:
                if A < bound_lo - 1e-9 or A > bound_hi + 1e-9:
                    lo, hi = 1, 0
                return
            y1, y2 = (bound_lo - A) / B, (bound_hi - A) / B
            if y1 > y2:
                y1, y2 = y2, y1
            lo, hi = max(lo, y1), min(hi, y2)

        sx, sy, sz = self.s
        Ax, Bx = lin(self.X)
        Ay, By = lin(self.Y)
        Az, Bz = lin(self.Z)
        if self.kind == "Cylinder":
            clamp(Ax, Bx, -sx / 2, sx / 2)
            r = min(sy, sz) / 2
            # (Ay + By y)^2 + (Az + Bz y)^2 <= r^2
            a = By * By + Bz * Bz
            b = 2 * (Ay * By + Az * Bz)
            c = Ay * Ay + Az * Az - r * r
            if a < 1e-12:
                if c > 0:
                    return []
            else:
                disc = b * b - 4 * a * c
                if disc < 0:
                    return []
                q = math.sqrt(disc)
                y1, y2 = (-b - q) / (2 * a), (-b + q) / (2 * a)
                lo, hi = max(lo, y1), min(hi, y2)
            return [(lo, hi)] if lo < hi else []
        clamp(Ax, Bx, -sx / 2, sx / 2)
        clamp(Ay, By, -sy / 2, sy / 2)
        clamp(Az, Bz, -sz / 2, sz / 2)
        if self.kind == "WedgePart":
            # ly/sy - lz/sz <= 0
            A = Ay / sy - Az / sz
            B = By / sy - Bz / sz
            clamp(A, B, -1e9, 0.0)
        return [(lo, hi)] if lo < hi else []


def dot(a, b):
    return a[0] * b[0] + a[1] * b[1] + a[2] * b[2]


def solids_of(units, names, only_collide=True, skip_names=()):
    out = []
    for n in names:
        for p in units[n]["parts"]:
            if only_collide and not p.get("cc"):
                continue
            if p["n"] in skip_names:
                continue
            if p["k"] not in ("Block", "WedgePart", "Cylinder"):
                continue
            out.append(Solid(p))
    return out


class Line:
    """A travel line: origin (x, z), unit direction (dx, dz); s along it, t to its right (right = dir x up)."""

    def __init__(self, ox, oz, dx, dz):
        m = math.hypot(dx, dz)
        self.o = (ox, oz)
        self.d = (dx / m, dz / m)
        # Roblox right vector for look (dx, 0, dz): look x up = (-dz, 0, dx)
        self.r = (-self.d[1], self.d[0])

    def at(self, s, t=0.0):
        return (self.o[0] + self.d[0] * s + self.r[0] * t, self.o[1] + self.d[1] * s + self.r[1] * t)

    def st(self, x, z):
        rx, rz = x - self.o[0], z - self.o[1]
        return (rx * self.d[0] + rz * self.d[1], rx * self.r[0] + rz * self.r[1])


class Profile:
    """Solid columns sampled along a line every `step` studs at lateral offsets `lats` (union)."""

    def __init__(self, solids, line, s0, s1, step=0.5, lats=(-2.5, 0.0, 2.5)):
        self.line, self.s0, self.step = line, s0, step
        self.n = int((s1 - s0) / step) + 1
        # pre-filter by 2D distance to the segment
        a = line.at(s0)
        b = line.at(s1)
        near = []
        for so in solids:
            if seg_dist(a, b, (so.c[0], so.c[2])) <= so.rad + max(abs(t) for t in lats) + 1:
                near.append(so)
        self.cols = []
        for i in range(self.n):
            s = s0 + i * step
            iv = []
            for t in lats:
                x, z = line.at(s, t)
                for so in near:
                    for (y0, y1) in so.column(x, z):
                        iv.append((y0, y1, so))
            self.cols.append(iv)

    def idx(self, s):
        i = int(round((s - self.s0) / self.step))
        return i if 0 <= i < self.n else None

    def solid_at(self, s, y):
        i = self.idx(s)
        if i is None:
            return None
        for (y0, y1, so) in self.cols[i]:
            if y0 <= y <= y1:
                return so
        return None

    def top_below(self, s, y):
        """the highest solid top at s that is <= y (+0.01): (top, part)"""
        i = self.idx(s)
        if i is None:
            return (None, None)
        best, bp = None, None
        for (y0, y1, so) in self.cols[i]:
            if y1 <= y + 0.01 and (best is None or y1 > best):
                best, bp = y1, so
        return (best, bp)

    def surface(self, s):
        """the top of the highest solid at s (None: nothing)"""
        i = self.idx(s)
        if i is None or not self.cols[i]:
            return None
        return max(y1 for (y0, y1, so) in self.cols[i])


def seg_dist(a, b, p):
    ax, az = a
    bx, bz = b
    px, pz = p
    vx, vz = bx - ax, bz - az
    L2 = vx * vx + vz * vz
    t = 0.0 if L2 < 1e-9 else max(0.0, min(1.0, ((px - ax) * vx + (pz - az) * vz) / L2))
    qx, qz = ax + vx * t, az + vz * t
    return math.hypot(px - qx, pz - qz)


ROOF = 4.2  # the Roadster's roof over its wheels' bottom (Tune.Rig: chassis 1.85 + cabin offset 1.55 + half its 1.2)


def fly(prof, s, y, vs, vy, float_box=None, dt=1 / 240.0, tmax=8.0, launch=None, roof=True):
    """The wheel point from (s, y) at (vs, vy) (studs/s along the line, up). float_box = (s0, s1, y0, y1): the RaceFloat
    zone for the CHASSIS (wheel point + CHASSIS_Y): gravity x FLOAT_KEEP inside, eased over FLOAT_EASE. launch = (vsT, vyT,
    T): velocity driven linearly to the target over T (the LAUNCH push, weight held), capped at LAUNCH_MAXACC.
    Returns a dict: path, the touchdown (s, y, vs, vy, part, how: 'top' | 'face' | 'none')."""
    path = [(s, y)]
    t = 0.0
    fk = 0.0
    lz = launch  # (vsT, vyT, T): RaceFeatureController's LAUNCH rule, mirrored
    while t < tmax:
        g = G
        if float_box:
            cy = y + CHASSIS_Y
            inside = float_box[0] <= s <= float_box[1] and float_box[2] <= cy <= float_box[3]
            fk = min(1.0, fk + dt / FLOAT_EASE) if inside else max(0.0, fk - dt / FLOAT_EASE)
            g = G * (1 - (1 - FLOAT_KEEP) * fk)
        if lz:
            vsT, vyT, T = lz
            if t >= T + 0.25 or (t >= T and math.hypot(vsT - vs, vyT - vy) <= 4):
                lz = None
        if lz:
            left = max(T - t, dt, 1 / 240.0)
            ws, wy = (vsT - vs) / left, (vyT - vy) / left + G
            m = math.hypot(ws, wy)
            if m > LAUNCH_MAXACC:
                ws, wy = ws / m * LAUNCH_MAXACC, wy / m * LAUNCH_MAXACC
            vs += ws * dt
            vy += (wy - G) * dt
        else:
            vy -= g * dt
        ns, ny = s + vs * dt, y + vy * dt
        t += dt
        if roof and t > 0.02:
            # the car's roof (ROOF over the wheel point) meeting something from below: an underside
            rh = prof.solid_at(ns, ny + ROOF)
            if rh is not None and prof.solid_at(ns, ny) is None:
                return {"path": path + [(ns, ny)], "s": ns, "y": ny, "vs": vs, "vy": vy, "part": rh, "how": "under", "t": t}
        hit = prof.solid_at(ns, ny)
        if hit is not None and t > 0.02:
            # from above (a top) or from the side (a face)?
            # (ns, y): the new s at the old height. Solid there = the horizontal move went in = a face; else the
            # vertical move did: a top (falling) or an underside (rising)
            above = prof.solid_at(ns, y)
            how = "face" if above is not None else ("top" if vy <= 0 else "under")
            if how == "face":
                # a ramp's surface met low (its top within 1.5 over the wheel point): the car runs up it, not into a wall
                top, part = prof.top_below(ns, ny + 1.5)
                k = slope_at(prof, ns, top) if top is not None else 0
                if top is not None and top >= ny - 0.01 and 0.02 < k < math.tan(math.radians(35)):
                    return {"path": path + [(ns, top)], "s": ns, "y": top, "vs": vs, "vy": vy, "part": hit, "how": "top", "t": t}
            if how == "under":
                return {"path": path + [(ns, ny)], "s": ns, "y": ny, "vs": vs, "vy": vy, "part": hit, "how": "under", "t": t}
            if how == "top":
                top, part = prof.top_below(ns, ny + 3)
                return {"path": path + [(ns, top if top is not None else ny)], "s": ns, "y": top if top is not None else ny,
                        "vs": vs, "vy": vy, "part": hit, "how": "top", "t": t}
            return {"path": path + [(ns, ny)], "s": ns, "y": ny, "vs": vs, "vy": vy, "part": hit, "how": "face", "t": t}
        s, y = ns, ny
        path.append((s, y))
        if prof.idx(s) is None:
            return {"path": path, "s": s, "y": y, "vs": vs, "vy": vy, "part": None, "how": "none", "t": t}
    return {"path": path, "s": s, "y": y, "vs": vs, "vy": vy, "part": None, "how": "none", "t": t}


def slope_at(prof, s, y):
    """the surface slope (dy/ds) at s just under y, from the tops at s -/+ 0.5"""
    a, _ = prof.top_below(s - 0.5, y + 2)
    b, _ = prof.top_below(s + 0.5, y + 2)
    if a is None or b is None:
        return 0.0
    return (b - a) / 1.0


def impact(prof, r):
    """speed into the surface at touchdown (studs/s) and the surface angle (deg, + = rising along travel)"""
    if r["how"] == "top":
        k = slope_at(prof, r["s"], r["y"])
        ang = math.atan(k)
        # surface normal (along, up) = (-sin a, cos a); speed into it = -(v . n)
        vn = -(r["vs"] * -math.sin(ang) + r["vy"] * math.cos(ang))
        return vn, math.degrees(ang)
    if r["how"] == "face":
        return abs(r["vs"]), 90.0
    return 0.0, 0.0
