# The film's new paths, integrated from speed and heading, printed as Lua key tables (CineShots: { t, x, z, yaw, y, pitch, roll }).
# Yaw: 0 faces -Z, -90 faces +X. Direction of travel for heading th: (-sin th, -cos th) in (x, z).
import math

def sm(a, b, x):
    x = max(0.0, min(1.0, (x - a) / (b - a)))
    return x * x * (3 - 2 * x)

def lerp(a, b, k):
    return a + (b - a) * k

def bell(a, m, b, x):
    return sm(a, m, x) * (1 - sm(m, b, x))

def fmt(rows):
    out = []
    for r in rows:
        out.append("{ " + ", ".join(("%.2f" % v).rstrip("0").rstrip(".") if v != 0 else "0" for v in r) + " }")
    return ", ".join(out)

# ---------------------------------------------------------------- The Roadster's sharp right turn at the crossing
L, T1, T2 = 2.5, 1.1, 1.92
def turn_heading(t):
    return -90 * sm(T1, T2, t)
def turn_speed(t):
    v = 170
    v = lerp(v, 104, sm(T1 - 0.12, (T1 + T2) / 2, t))
    v = lerp(v, 196, sm((T1 + T2) / 2, L, t))
    return v
def turn_slip(t):
    flick = 7 * bell(T1 - 0.28, T1 - 0.06, T1 + 0.12, t)
    slide = -40 * sm(T1, T1 + 0.42, t) * (1 - sm(T2 - 0.2, T2 + 0.28, t))
    back = 5 * bell(T2 + 0.05, T2 + 0.3, L, t)
    return flick + slide + back
def turn_roll(t):
    return 5.5 * bell(T1 - 0.05, T1 + 0.35, T2 + 0.2, t) - 1.5 * bell(T2 + 0.1, T2 + 0.3, L, t)
def turn_pitch(t):
    return -2.2 * bell(T1 - 0.3, T1 + 0.05, T1 + 0.35, t) + 2.0 * bell(T2 - 0.25, T2 + 0.1, L, t)

def integrate(x0, z0):
    dt = 1 / 240
    t, x, z = 0.0, x0, z0
    rows = []
    nxt = 0.0
    while t <= L + 1e-6:
        if t >= nxt - 1e-9:
            rows.append((round(nxt, 2), x, z, turn_heading(t) + turn_slip(t), 0, turn_pitch(t), turn_roll(t)))
            nxt += 0.1
        th = math.radians(turn_heading(t))
        v = turn_speed(t)
        x += -math.sin(th) * v * dt
        z += -math.cos(th) * v * dt
        t += dt
    return rows, x, z

r0, xe, ze = integrate(-9, 0)
z0 = 10 - ze  # the lane on the cross street
rows, xe, ze = integrate(-9, z0)
print("-- turn: z0", round(z0, 1), "end", round(xe, 1), round(ze, 1))
for t in (0, 0.5, 1.0, 1.1, 1.3, 1.5, 1.7, 1.9, 2.1, 2.5):
    for r in rows:
        if abs(r[0] - t) < 0.001:
            print("--  t", t, "x", round(r[1], 1), "z", round(r[2], 1), "yaw", round(r[3], 1))
print("Shots.TurnKeys = {", fmt(rows), "}")

# ---------------------------------------------------------------- The first cruiser: comes in too fast, slides, trips on the kerb, rolls into the corner
WALL_Z = -48
KERB_Z = -28
HIT = 1.12  # s: it trips on the kerb here
C = 2.75   # the car's centre over its ground point
def cop_heading(t):
    return -42 * sm(0.34, 1.05, t)
def cop_speed(t):
    return lerp(158, 118, sm(0.3, HIT, t))
def cop_slip(t):
    return -58 * sm(0.42, 1.02, t)

def cop_path(x0, z0):
    dt = 1 / 240
    t, x, z = 0.0, x0, z0
    pts = []
    while t < HIT:
        pts.append((t, x, z))
        th = math.radians(cop_heading(t))
        v = cop_speed(t)
        x += -math.sin(th) * v * dt
        z += -math.cos(th) * v * dt
        t += dt
    return pts, x, z

# find z0 so that the centre reaches the kerb at HIT
pts, xh, zh = cop_path(8, 0)
z0c = KERB_Z - zh
pts, xh, zh = cop_path(8, z0c)
print("-- cop: z0", round(z0c, 1), "trip at", round(xh, 1), round(zh, 1), "yaw", round(cop_heading(HIT) + cop_slip(HIT), 1))

def cop_pose(tau):
    # returns x, z, yaw, y, pitch, roll for the ground-point CFrame carPose builds
    if tau <= HIT:
        best = min(pts, key=lambda p: abs(p[0] - tau))
        yaw = cop_heading(tau) + cop_slip(tau)
        roll = 4.5 * sm(0.5, HIT, tau)  # leaning out of the slide
        pitch = -1.5 * sm(0.3, 0.7, tau)
        return best[1], best[2], yaw, 0, pitch, roll
    u = tau - HIT
    # after the kerb: over on its side, onto its roof, against the wall, settling
    yaw0 = cop_heading(HIT) + cop_slip(HIT)
    yaw = yaw0 - 16 * sm(0, 0.5, u)
    roll = 4.5 + (180 - 4.5) * sm(0, 0.40, u) + 9 * math.exp(-7 * max(0, u - 0.40)) * math.sin(14 * max(0, u - 0.40))
    # the centre: flung toward the wall and up, stopped by the wall, drops onto its roof
    cz = lerp(zh, WALL_Z + 3.7, 1 - math.exp(-9 * u))
    cx = xh + 24 * (1 - math.exp(-5 * u))
    cy = C + 4.2 * bell(0, 0.17, 0.42, u) + 0.25 * math.exp(-9 * max(0, u - 0.42)) * abs(math.sin(16 * max(0, u - 0.42)))
    r = math.radians(roll)
    th = math.radians(yaw)
    # centre = ground point + R * (0, C, 0); R about the car's long axis: up -> (-sin r, cos r) in (local x, y); local x -> (cos th, -sin th) in (x, z)
    gx = cx - C * (-math.sin(r)) * math.cos(th)
    gz = cz - C * (-math.sin(r)) * (-math.sin(th))
    gy = cy - C * math.cos(r)
    return gx, gz, yaw, gy, 2.5 * sm(0.3, 0.6, u), roll

def cop_rows(a, b, step, base):
    rows = []
    t = a
    while t <= b + 1e-6:
        x, z, yaw, y, pitch, roll = cop_pose(t)
        rows.append((round(t - base, 2), x, z, yaw, y, pitch, roll))
        t += step
    return rows

print("Shots.CopTurnKeys = {", fmt(cop_rows(0, 1.3, 0.1, 0)), "}")
print("Shots.CopRollKeys = {", fmt(cop_rows(1.05, 2.0, 0.05, 1.05)), "}")
x, z, yaw, y, pitch, roll = cop_pose(2.6)
print("Shots.CopWreck = {", fmt([(x, z, yaw, y, pitch, roll)]), "}")
for t in (0, 0.3, 0.6, 0.9, 1.12, 1.2, 1.3, 1.4, 1.5, 1.6, 2.0):
    p = cop_pose(t)
    print("--  tau", t, "x", round(p[0], 1), "z", round(p[1], 1), "yaw", round(p[2]), "y", round(p[3], 1), "roll", round(p[5]))

# ---------------------------------------------------------------- The fly-off: lifts off on its jets, past the camera, left to right
FL = 2.7
CAM = (41.0, 3.0, -1110.0)
def fly_v(t):
    return lerp(150, 138, sm(0, FL, t))
def fly_y(t):
    return 0.2 + 7.5 * sm(0.3, 1.0, t) + 46 * ((max(0, t - 0.6) / (FL - 0.6)) ** 1.6)
def fly_pitch(t):
    return 9 * sm(0.3, 0.7, t) * (1 - 0.45 * sm(1.4, FL, t))
def fly_roll(t):
    return -5 * bell(0.4, 1.1, FL, t)
def fly_x(t):
    return -6 + 1.3 * t
z = None
PASS = 0.85
# z such that it's level with the camera at PASS
def fly_z(t):
    # integrate speed numerically from PASS
    n = 200
    a, b = (PASS, t) if t >= PASS else (t, PASS)
    d = sum(fly_v(a + (b - a) * (i + 0.5) / n) for i in range(n)) * (b - a) / n
    return CAM[2] - d if t >= PASS else CAM[2] + d
rows = []
t = 0.0
while t <= FL + 1e-6:
    rows.append((round(t, 2), fly_x(t), fly_z(t), 0, fly_y(t), fly_pitch(t), fly_roll(t)))
    t += 0.15
print("Shots.FlyKeys = {", fmt(rows), "}")
# The aim: the car moves left to right through the frame. o = where it sits on the screen (-1 left edge, 1 right edge).
FOV = 34
half = (16 / 9) * math.tan(math.radians(FOV / 2))
def offset(t):
    return lerp(-0.62, 0.42, sm(0.05, FL - 0.1, t))
rows = []
t = 0.0
while t <= FL + 1e-6:
    cx, cy, cz = fly_x(t), fly_y(t) + 1.8, fly_z(t)
    dx, dz = cx - CAM[0], cz - CAM[2]
    ang = math.atan2(dx, dz)
    # the camera's turn away from the car: positive offset = car right of centre
    # right of a look (lx, lz) is (-lz, lx) in (x, z) for up = +y (look x up): (lx,0,lz) x (0,1,0) = (-lz, 0, lx)
    a = math.atan(offset(t) * half)
    # look = car direction turned by a toward the car's left on screen: rotate by +a or -a
    best = None
    for sgn in (1, -1):
        la = ang + sgn * a
        lx, lz = math.sin(la), math.cos(la)
        rx, rz = -lz, lx
        sx = dx * rx + dz * rz
        fw = dx * lx + dz * lz
        o = (sx / fw) / half
        if best is None or abs(o - offset(t)) < abs(best[0] - offset(t)):
            best = (o, lx, lz)
    d = math.hypot(dx, dz)
    ax, az = CAM[0] + best[1] * max(d, 30), CAM[2] + best[2] * max(d, 30)
    rows.append((round(t, 2), CAM[0], CAM[1], CAM[2], ax, CAM[1] + (cy - CAM[1]) * 0.9, az, FOV))
    t += 0.15
print("Shots.FlyCam = {", fmt(rows), "}")
