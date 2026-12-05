# Contract G2: the design tool's building blocks (offline): a place being built (Place: its parts, zones, kit buildings,
# lamps, rings, beams, footprints, gameplay data) and the pieces every kind uses (paving, lanes, ramps, rails, hoops, signs,
# crashable props). All in a place's Frame (g2_frame.py): a along the road, b away from it, h up from the deck's top.
import math
from g2_geom import (v, add, sub, mul, dot, cross, norm, unit, lerp, Y, box, wedge, cyl, ball, tri, quad, part,
                     box_between, ring_parts, frame_look, rot_about)

GRAV = 90.0  # the car's gravity (AChassis Tune.GravComp)
RIDE = 1.85  # the chassis' centre over the road (Tune.Rig.ChassisY)
CAR_HW, CAR_HL, CAR_H = 3.7, 7.7, 4.6  # the car's box for clearances (tools/world_reach.lua)
BRAKE = 65.0  # studs/s^2 on a deck (world_reach's measured stop)

# looks per land: deck, trim, accent (neon), dark, body; materials
LOOKS = {
    "main": {"deck": (78, 80, 86), "trim": (232, 232, 236), "accent": (255, 150, 40), "dark": (46, 48, 54), "body": (120, 116, 108), "dirt": (124, 92, 64)},
    "west": {"deck": (70, 74, 82), "trim": (240, 200, 60), "accent": (60, 200, 255), "dark": (40, 44, 52), "body": (96, 100, 110), "dirt": (110, 98, 84)},
    "east": {"deck": (196, 206, 220), "trim": (90, 130, 200), "accent": (120, 220, 255), "dark": (58, 70, 90), "body": (150, 160, 176), "dirt": (214, 224, 236)},
    "south": {"deck": (226, 206, 160), "trim": (255, 120, 110), "accent": (60, 230, 200), "dark": (120, 96, 70), "body": (220, 196, 150), "dirt": (232, 210, 160)},
    "sky": {"deck": (210, 196, 160), "trim": (214, 170, 70), "accent": (255, 214, 120), "dark": (110, 96, 70), "body": (200, 186, 150), "dirt": (210, 196, 160)},
    "labs": {"deck": (196, 202, 210), "trim": (240, 244, 248), "accent": (60, 230, 255), "dark": (34, 38, 46), "body": (170, 176, 186), "dirt": (150, 156, 166)},
}


class Place:
    def __init__(self, pid, kind, name, land, F, look=None):
        self.id, self.kind, self.name, self.land, self.F = pid, kind, name, land, F
        self.L = LOOKS[look or land]
        self.parts = []
        self.kits = []  # kit buildings: dict
        self.lamps = []  # C.lamp calls: dict
        self.rings = []  # StuntRing models: dict (parts inside)
        self.beams = []  # arc beams: dict
        self.fans = []  # spinning fan models: dict (parts inside)
        self.signs = []  # sign texts / boards: dict
        self.digs = []  # terrain pits: dict (cylinders of air, kept for undo)
        self.prints = []  # footprints on the ground: (name, [(x, z), ...]) world
        self.row = {"id": pid, "kind": kind, "name": name, "land": land}
        self.notes = []
        self.lights = 0

    def add(self, recs, group=None, **flags):
        if isinstance(recs, dict):
            recs = [recs]
        for r in recs:
            if group:
                r["g"] = group
            for k, val in flags.items():
                r[k] = val
            self.parts.append(r)
        return recs

    # footprint: a rectangle in the frame
    def print_rect(self, name, a0, a1, b0, b1):
        F = self.F
        self.prints.append((name, [F.xz(a0, b0), F.xz(a1, b0), F.xz(a1, b1), F.xz(a0, b1)]))

    def print_poly(self, name, pts_ab):
        F = self.F
        self.prints.append((name, [F.xz(a, b) for a, b in pts_ab]))

    def print_world(self, name, pts_xz):
        self.prints.append((name, list(pts_xz)))


# ---------------------------------------------------------------------------------------------------------------------
# paving and lanes (frame-aligned): the top at `top` (world y), solid down to `bottom`
def slab(P, name, a0, a1, b0, b1, top, bottom, color, mat="Concrete", group=None, **flags):
    F = P.F
    c = F.at((a0 + a1) / 2, (b0 + b1) / 2, 0)
    th = max(top - bottom, 0.4)
    centre = (c[0], top - th / 2, c[2])
    return P.add(box(name, centre, (F.u, Y, mul(F.n, -1.0) if False else cross(F.u, Y)), (abs(a1 - a0), th, abs(b1 - b0)), color, mat), group, **flags)


def axes_frame(F):
    # (right, up, back) of a part lying square in the frame: X along u, Z along n
    return (F.u, Y, cross(F.u, Y))


def apron(P, a0, a1, b1, color, mat="Asphalt", bottom_drop=1.2, group="Paving"):
    # paving from under the road deck's edge (b -1) to b1, its top 0.04 under the deck at the road's edge, following the
    # road's own level along it (two triangles when the road climbs), level away from the road
    F = P.F
    e0, e1 = F.edge_at(a0), F.edge_at(a1)
    i0 = sub(add(F.at(a0, -1.0), (0.0, 0.0, 0.0)), (0.0, F.y0 - (e0[1] - 0.04), 0.0))
    i1 = sub(F.at(a1, -1.0), (0.0, F.y0 - (e1[1] - 0.04), 0.0))
    o1 = F.at(a1, b1, -0.04)
    o0 = F.at(a0, b1, -0.04)
    th = bottom_drop
    recs = quad("Apron", i0, i1, o1, o0, th, color, mat)
    P.add(recs, group)
    P.print_rect("apron", a0, a1, -1, b1)
    return recs


def ground_box(P, name, a0, a1, b0, b1, top_h, color, mat="Concrete", group=None, sink=1.0, **flags):
    # a solid body square in the frame from the lowest ground under it (less `sink`) up to top_h (over the deck top y0)
    F = P.F
    lo = min(F.ground(a, b) for a in (a0, (a0 + a1) / 2, a1) for b in (b0, (b0 + b1) / 2, b1))
    top = F.y0 + top_h
    bottom = min(lo - sink, top - 0.6)
    c = F.at((a0 + a1) / 2, (b0 + b1) / 2, 0)
    th = top - bottom
    rec = box(name, (c[0], top - th / 2, c[2]), axes_frame(F), (abs(a1 - a0), th, abs(b1 - b0)), color, mat, **flags)
    P.add(rec, group)
    return rec


def ramp_wedge(P, name, a_mid, width, b_low, b_high, h_low, h_high, color, mat="Concrete", group=None, **flags):
    # a solid wedge rising along +b (or -b when b_high < b_low) from h_low to h_high, its foot carried SINK under h_low
    F = P.F
    SINK = 0.6
    d = 1.0 if b_high > b_low else -1.0
    run = abs(b_high - b_low)
    rise = h_high - h_low
    k = (rise + SINK) / rise if rise > 1e-6 else 1.0
    run2 = run * k
    bmid = b_high - d * run2 / 2
    c = F.at(a_mid, bmid, h_low - SINK + (rise + SINK) / 2)
    back = mul(F.n, d)  # the wedge's high end (+Z) toward b_high
    right = cross(Y, back)
    rec = wedge(name, c, (right, Y, back), (width, rise + SINK, run2), color, mat, **flags)
    P.add(rec, group)
    return rec


def hoop_model(P, name, centre, look_dir, radius, tube, color, segs=16, mat="SmoothPlastic", stunt=True, group="Rings", glow=None):
    # a ring model (the game's StuntRing convention: attribute Radius, pivot = centre, LookVector through it)
    recs = ring_parts("Ring", centre, look_dir, radius, tube, segs, color, mat, sh=0)
    P.rings.append({"name": name, "centre": list(centre), "look": list(unit(look_dir)), "radius": radius, "parts": recs,
                    "stunt": stunt, "group": group, "glow": glow})
    return recs


def lamp(P, a, b, inward_ab, height=22, arm=8):
    F = P.F
    g = F.at(a, b, 0)
    gy = F.ground(a, b)
    d = F.dirw(inward_ab[0], inward_ab[1])
    P.lamps.append({"at": [g[0], min(gy, F.y0) - 0.05, g[2]], "inward": list(d), "height": height, "arm": arm})
    P.lights += 1


def lamp_world(P, at, inward, height=22, arm=8):
    P.lamps.append({"at": list(at), "inward": list(inward), "height": height, "arm": arm})
    P.lights += 1


def cone(P, a, b, color=(255, 120, 30), top_h=0.0, kind="Cone"):
    # a crashable cone / bollard / marker: one part, Kind Cone (escapes.lua's style; the breakables pass adds the rest)
    F = P.F
    c = F.at(a, b, top_h + 1.5)
    return P.add(cyl("Cone", c, Y, 3.0, 1.6, color, "SmoothPlastic", prop=kind, sh=0), "Props")


def tyre_stack(P, a, b, top_h=0.0, color=(30, 30, 32)):
    F = P.F
    c = F.at(a, b, top_h + 2.0)
    return P.add(cyl("TyreStack", c, Y, 4.0, 3.6, color, "Fabric", prop="Crate", sh=0), "Props")


def fence_run(P, p0, p1, h, color=(150, 108, 74), panel=12.0, base_y=None, mat="Wood"):
    # crashable fence panels (Kind Fence) along p0 -> p1 (world points), each `panel` long, standing on the ground there
    d = sub(p1, p0)
    L = math.hypot(d[0], d[2])
    if L < 1:
        return []
    n = max(1, int(math.ceil(L / panel)))
    out = []
    u = unit((d[0], 0.0, d[2]))
    for i in range(n):
        a = lerp(p0, p1, i / n)
        b = lerp(p0, p1, (i + 1) / n)
        m = mul(add(a, b), 0.5)
        gy = P.F.world.ground(m[0], m[2]) if base_y is None else base_y
        c = (m[0], gy - 0.3 + h / 2, m[2])
        out += P.add(box("Fence", c, (cross(Y, u), Y, mul(u, -1.0) if False else cross(cross(Y, u), Y)), (0.8, h, L / n - 0.2), color, mat, prop="Fence", sh=0), "Props")
    return out


def sign_board(P, name, at, face_dir, w, h, text, color, text_color=(255, 255, 255), post=True, board=False, group="Signs"):
    # a board on two posts (or a wall panel): the text on its front face (a SurfaceGui made by the builder); board = True:
    # the client fills it with the place's best times / scores (ActivityController)
    fd = unit((face_dir[0], 0.0, face_dir[2]))
    right = cross(Y, mul(fd, -1.0))
    gy = P.F.world.ground(at[0], at[2])
    base = min(gy, at[1])
    lift = 4.0 if post else 0.0
    cen = (at[0], base + lift + h / 2, at[2])
    rec = box(name, cen, (right, Y, mul(fd, -1.0)), (w, h, 0.8), color, "SmoothPlastic", sh=0)
    P.add(rec, group)
    if post:
        for s in (-1, 1):
            pc = add((at[0], base + (lift + 1.0) / 2 - 0.5, at[2]), mul(right, s * (w / 2 - 1.2)))
            P.add(box("Post", pc, (right, Y, mul(fd, -1.0)), (0.8, lift + 1.0, 0.8), (60, 62, 68), "Metal", sh=0), group)
    P.signs.append({"part": rec["n"], "at": rec["p"], "text": text, "color": list(text_color), "board": board, "name": name})
    return rec


# ---------------------------------------------------------------------------------------------------------------------
# a deck along stations: each station = (centre point, right vector (in the deck's plane, unit), half width); the deck's
# top face is the strip between them, `thick` thick below it (the side away from `toward`: up by default)
def ribbon(P, name, stations, thick, color, mat="Asphalt", group=None, toward_fn=None, **flags):
    recs = []
    for i in range(len(stations) - 1):
        c0, r0, w0 = stations[i]
        c1, r1, w1 = stations[i + 1]
        L0, R0 = sub(c0, mul(r0, w0)), add(c0, mul(r0, w0))
        L1, R1 = sub(c1, mul(r1, w1)), add(c1, mul(r1, w1))
        tw = toward_fn(i) if toward_fn else Y
        recs += quad(name, L0, R0, R1, L1, thick, color, mat, toward=tw, **flags)
    P.add(recs, group)
    return recs


def skirt(P, name, p0, p1, thick, color, mat="Concrete", group=None, sink=1.0):
    # a vertical wall from the edge line p0 -> p1 (its top) down into the ground under it (solid: nothing floats)
    gy = min(P.F.world.ground(p0[0], p0[2]), P.F.world.ground(p1[0], p1[2]))
    top = min(p0[1], p1[1]) - 0.05
    bottom = gy - sink
    if top - bottom < 0.5:
        return []
    d = sub(p1, p0)
    L = math.hypot(d[0], d[2])
    if L < 0.2:
        return []
    u = unit((d[0], 0.0, d[2]))
    m = mul(add(p0, p1), 0.5)
    c = (m[0], (top + bottom) / 2, m[2])
    right = cross(Y, u)
    rec = box(name, c, (right, Y, cross(right, Y)), (thick, top - bottom, L), color, mat)
    P.add(rec, group)
    return [rec]


def flight(V, U, h_rel, g=GRAV):
    # a launch at (V along, U up): (time, distance, vy) when it comes down to h_rel over the launch point (None: never)
    disc = U * U - 2 * g * h_rel
    if disc < 0:
        return None
    t = (U + math.sqrt(disc)) / g
    return t, V * t, U - g * t


# THE LAUNCH as RaceFeatureController (staged) pushes it: from the plate's middle, for T s the velocity is driven to
# (V along, U up) at the rate that gets there at T (gravity included), never over MAXACC; then the car flies. Returns
# (time, distance from the plate's middle, vy, vx) when the chassis comes down to h_rel over its height at the plate.
LAUNCH_T, LAUNCH_MAXACC = 0.2, 420.0


PUSH_END = {}


def sim_launch(V, U, h_rel, v_in=60.0, T=LAUNCH_T, maxacc=LAUNCH_MAXACC, dt=1 / 240):
    x, y, vx, vy, t, tl = 0.0, 0.0, v_in, 0.0, 0.0, 0.0
    apex = 0.0
    pushed = None
    while t < 12.0:
        if tl < T:
            left = max(T - tl, dt)
            ax = (V - vx) / left
            ay = (U - vy) / left + GRAV
            m = math.hypot(ax, ay)
            if m > maxacc:
                ax, ay = ax * maxacc / m, ay * maxacc / m
            ay -= GRAV
            tl += dt
        else:
            ax, ay = 0.0, -GRAV
            if pushed is None:
                pushed = (x, y, vx, vy, t)
        vx += ax * dt
        vy += ay * dt
        x += vx * dt
        y += vy * dt
        t += dt
        if y > apex:
            apex = y
            PUSH_END["apex_x"] = x
        if vy < 0 and y <= h_rel:
            PUSH_END["last"] = pushed or (x, y, vx, vy, t)
            return t, x, vy, vx, apex
    return None


def launch_time(U):
    # the push long enough to reach U up under LAUNCH_MAXACC (about 300 studs/s^2 of it is left for the climb)
    return max(LAUNCH_T, round(U / 300.0 + 0.02, 2))


def launch_u(V, H, vy_max=54.0, v_in=60.0, T=LAUNCH_T, u_spec=140.0):
    # the most U (up to u_spec) whose arc tops the surface H by 6 and comes down on it no faster than vy_max
    def ok(U):
        r = sim_launch(V, U, H, v_in, T)
        return r is not None and r[4] >= H + 6 and -r[2] <= vy_max
    if ok(u_spec):
        return u_spec
    lo, hi = 20.0, u_spec
    for _ in range(40):
        mid = (lo + hi) / 2
        r = sim_launch(V, mid, H, v_in, T)
        if r and -r[2] <= vy_max:
            lo = mid
        else:
            hi = mid
    r = sim_launch(V, lo, H, v_in, T)
    assert r and r[4] >= H + 6, "no up speed reaches %.0f over the launch and lands softly (T %.2f)" % (H, T)
    return lo
