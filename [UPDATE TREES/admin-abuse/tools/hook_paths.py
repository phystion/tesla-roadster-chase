# The film's opening shot "hook", worked out from speed, printed as Lua key tables for CineShots. { t, x, z, yaw, y, pitch, roll }
# One take: low on the road, a long lens, the Roadster comes at the lens with two cruisers on its tail, weaving; past a street car; it whips by
# right beside the lens as BOOST lights, the camera whips round after it; the cruisers tear past either side.
# The camera backs away slower and slower, so the car gains on it all the way and really goes by (at the pass it does 80 studs/s against the lens).
import math

LEN = 3.2
PASS = 2.15
STEP = 0.005
EYE_X = 2.6

def sm(a, b, x):
    x = max(0.0, min(1.0, (x - a) / (b - a)))
    return x * x * (3 - 2 * x)

def lerp(a, b, k):
    return a + (b - a) * k

def fmt(rows):
    out = []
    for r in rows:
        out.append("{ " + ", ".join(("%.2f" % v).rstrip("0").rstrip(".") if abs(v) > 0.004 else "0" for v in r) + " }")
    return ", ".join(out)

def hero_speed(t):
    return 125 + 50 * sm(PASS - 0.1, PASS + 0.5, t)

def cam_speed(t):
    v = lerp(100, 45, sm(0.9, PASS, t))
    return lerp(v, 35, sm(PASS, PASS + 0.3, t))

# integrate both from the pass, so they meet there
HERO_AT_PASS = 431.0
def integrate(speed, t):
    z = HERO_AT_PASS
    s = PASS
    n = int(round(abs(t - PASS) / STEP))
    if t < PASS:
        for _ in range(n):
            z += speed(s) * STEP
            s -= STEP
    else:
        for _ in range(n):
            z -= speed(s) * STEP
            s += STEP
    return z

def hero_z(t):
    return integrate(hero_speed, t)

def cam_z(t):
    return integrate(cam_speed, t)

def weave(t):
    # two swerves that die out before it reaches the lens, so it passes at x 9
    k = 1 - sm(1.3, 1.95, t)
    return 2.8 * math.sin(2 * math.pi * (t - 0.05) / 1.6) * k

def hero_x(t):
    return 9 + weave(t)

def d(f, t, h=0.01):
    return (f(t + h) - f(t - h)) / (2 * h)

def hero_row(t):
    vx = d(hero_x, t)
    v = hero_speed(t)
    yaw = -math.degrees(math.atan2(vx, v)) * 1.6  # the nose leads the weave
    ax = d(lambda s: d(hero_x, s), t)
    roll = max(-3.5, min(3.5, ax * 0.06))
    pitch = 0.9 * sm(PASS - 0.12, PASS, t) * (1 - sm(PASS + 0.2, PASS + 0.7, t))  # squats as BOOST lights
    return [t, hero_x(t), hero_z(t), yaw, 0, pitch, roll]

COP_V = 125.0
def cop_z(t, gap):
    return hero_z(0) + gap - COP_V * t

def cop_row(t, x0, gap, phase):
    f = lambda s: x0 + 1.6 * math.sin(2 * math.pi * (s - phase) / 1.6)
    yaw = -math.degrees(math.atan2(d(f, t), COP_V)) * 2.5
    return [t, f(t), cop_z(t, gap), yaw]

FOV_BY_GAP = [(95, 13), (60, 15.5), (40, 20), (25, 28), (13, 42), (6, 60), (2.5, 78), (0, 82)]
def fov_at(t):
    g = hero_z(t) - cam_z(t)
    if g <= 0:
        return lerp(lerp(82, 62, sm(PASS, PASS + 0.45, t)), 50, sm(PASS + 0.45, LEN, t))
    rows = FOV_BY_GAP
    if g >= rows[0][0]:
        return rows[0][1]
    for i in range(len(rows) - 1):
        a, b = rows[i], rows[i + 1]
        if b[0] <= g <= a[0]:
            return lerp(b[1], a[1], (g - b[0]) / (a[0] - b[0]))
    return 82

def cam_row(t):
    ey = lerp(1.35, 1.6, sm(PASS, PASS + 0.6, t))
    return [t, EYE_X, ey, cam_z(t), hero_x(t), 2.0, hero_z(t), fov_at(t)]

times = [round(0.2 * i, 2) for i in range(0, 9)]  # to 1.6
times += [1.7, 1.8, 1.85, 1.9, 1.95, 2.0, 2.03, 2.06, 2.09, 2.12, 2.15, 2.18, 2.21, 2.24, 2.27, 2.3, 2.35, 2.4, 2.5, 2.6, 2.7, 2.8, 2.9, 3.0, 3.1, 3.2]
hero_times = [round(0.1 * i, 2) for i in range(0, 33)]
COP1 = (-4.0, 34, 0.3)
COP2 = (13.0, 62, 0.9)  # the real street is 36 wide (B Street): half of it 18
SEDAN_X, SEDAN_Z, SEDAN_V = -13, 488, 45  # oncoming, in its own lane: by the lens at 0.85 s
print("local HOOK_HERO = {", fmt([hero_row(t) for t in hero_times]), "}")
print("local HOOK_COP1 = {", fmt([cop_row(t, *COP1) for t in hero_times]), "}")
print("local HOOK_COP2 = {", fmt([cop_row(t, *COP2) for t in hero_times]), "}")
print("local HOOK_CAM = {", fmt([cam_row(t) for t in times]), "}")

def cross(label, zfun):
    t = 0.0
    last = None
    while t < LEN:
        dz = zfun(t) - cam_z(t)
        if last is not None and last > 0 >= dz:
            print("--", label, "passes the camera at", round(t, 2), "s")
        last = dz
        t = round(t + 0.02, 3)

cross("hero", hero_z)
cross("cop1", lambda t: cop_z(t, COP1[1]))
cross("cop2", lambda t: cop_z(t, COP2[1]))
print("-- street car by the lens: z", SEDAN_Z + SEDAN_V * 0.85, "camera z", round(cam_z(0.85), 1))
print("-- start: hero z", round(hero_z(0)), "camera z", round(cam_z(0)), "gap", round(hero_z(0) - cam_z(0)), "; end: hero z", round(hero_z(LEN)), "camera z", round(cam_z(LEN)))
print("-- gap at 1, 1.5, 1.8, 2:", [round(hero_z(t) - cam_z(t), 1) for t in (1, 1.5, 1.8, 2)])
