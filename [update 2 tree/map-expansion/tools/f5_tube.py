# f5_tube.py (F5, 2026-11-24): a car inside the wall-ride tunnel, on the tube unrolled (u = studs round from the floor,
# z = studs along), under the rules of src\Shared\AChassis\Arcade.lua + DriveConfig.AChassis.Stick:
#   * Stick: the car is held to the panel (pull >= MinGravity 0.3 x g into it) at any angle while |v| >= MinSpeed 16: it
#     never falls off inside the tube; a share SurfaceGravity 0.35 x g pulls it DOWNHILL along the surface (its speed
#     along its heading changes by that; the tyres hold the sideways share: a car rolling straight follows a geodesic =
#     a helix);
#   * the WALL GUIDE (TunnelPanel is in WALL_GUIDE): hands off (|steer| < 0.3) on the steep bands (|normal.Y| < 0.5 =
#     60..120 and 240..300 degrees round), the heading (and velocity) yaw toward the tube's axis aimed WallDescent 10
#     degrees downhill, at WallAssist 2.5 x the angle per second, when within WallAssistAngle 85 degrees of it;
#   * steering held (|steer| >= 0.3: guide off): the car turns; its yaw rate = min(v tan(steer angle) / wheelbase,
#     A_LAT / v): the steer angle decays with speed (Tune: lock 30.9 deg, SteerDecay 300, MinSteer 20 %), A_LAT (the
#     tyres' grip, studs/s^2) is an ASSUMPTION (150);
#   * the engine holds the speed along the heading at most at `top` (throttle held), at ACC studs/s^2 (an assumption).
# Proposed rule (attribute StickGuide = "tube" on the bay tunnels' panels): no wall guide; hands off with the heading
# 12 .. 85 degrees off the axis it eases to TubeHelix (55) on its own side; within the last EXIT studs before the far
# mouth the old wall guide applies again (it brings a car down before the end).
# python -I f5_tube.py   -> the tables (and reports\F5_tube_data.json for the picture)
import math, json, os

R = 34.0          # inner radius (build\map\stunts.lua)
LEN = 360.0       # the tube's length (TunnelPanel Size.Z)
CIRC = 2 * math.pi * R
g = 90.0
SG = 0.35         # Stick.SurfaceGravity
WALL_ASSIST, WALL_MAXANG, WALL_DESC = 2.5, math.radians(85), math.radians(10)
STEEP = 0.5
A_LAT = 150.0     # ASSUMED tyre grip, studs/s^2
ACC = 40.0        # ASSUMED engine accel at speed, studs/s^2
WB = 9.8          # wheelbase (Tune.Rig FrontZ -4.8 / RearZ 5.0)
EXIT_DESC = math.radians(40)  # proposed: in the last stretch the heading is aimed this far downhill (any panel)
TUBE_MIN = 80.0   # proposed: the corkscrew only from this speed (a slower car just drives through on the floor)
TUBE_SIDE = 1.0   # proposed: a car straight in goes round this way (+1 = up the wall on its right)
MX = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))


def steer_angle(v):
    lock = math.radians(2.4 * 180 / 14)
    decay = 1 - min(v / 300.0, 1 - 0.20)
    return lock * decay


def run(v0, psi0, mode, top=None, steer_side=1, helix=math.radians(55), exit_run=180.0, z0=0.0, u0=0.0, dt=1 / 120.0, release_at=None):
    """mode: 'today' | 'tube' (the proposal). steer_side: +1 = steering held toward +u the whole time (today only when
    release_at is None and steer=True); psi = heading angle off the axis toward +u. Returns path and summary."""
    top = top or v0
    u, z, psi, v = u0, z0, psi0, v0
    path = []
    max_phi = 0.0
    turns = 0.0
    t = 0.0
    while 0 <= z <= LEN and t < 12:
        phi = (u / R) % (2 * math.pi)
        ny = math.cos(phi)  # the inward normal's Y
        # speed along the heading: surface gravity's share + the engine
        a_u = -SG * g * math.sin(phi)
        v += (a_u * math.sin(psi)) * dt
        if v < top:
            v = min(top, v + ACC * dt)
        yaw = 0.0
        steering = mode.startswith("steer") and (release_at is None or t < release_at)
        if steering:
            yaw = steer_side * min(v * math.tan(steer_angle(v)) / WB, A_LAT / max(v, 1))
        else:
            guide = None
            far = LEN - z if math.cos(psi) >= 0 else z
            if mode in ("today", "steer_then_release"):
                if abs(ny) < STEEP:
                    guide = "wall"
            elif mode == "tube" and far < exit_run:
                guide = "down"  # the last stretch: on ANY panel, aimed EXIT_DESC downhill, toward the floor
            elif mode == "tube":
                guide = "tube"
            if guide == "down":
                down = -1.0 if math.sin(phi) > 0 else 1.0
                axis_sign = 1.0 if math.cos(psi) >= 0 else -1.0
                if abs(math.sin(phi)) > 0.05 or abs(math.sin(psi)) > 0.05:
                    tgt = math.atan2(down * math.sin(EXIT_DESC), axis_sign * math.cos(EXIT_DESC))
                    if math.cos(phi) > 0.95:
                        tgt = 0.0 if axis_sign > 0 else math.pi  # on the floor: straight out
                    ang = (tgt - psi + math.pi) % (2 * math.pi) - math.pi
                    yaw = WALL_ASSIST * 1.6 * ang
            if guide == "wall":
                # the axis, the half nearer the heading, aimed 10 deg downhill (downhill = toward the floor along u)
                down = -1.0 if math.sin(phi) > 0 else 1.0
                axis_sign = 1.0 if math.cos(psi) >= 0 else -1.0
                # target heading angle (psi: 0 = +z, pi/2 = +u)
                tgt = math.atan2(down * math.sin(WALL_DESC), axis_sign * math.cos(WALL_DESC))
                ang = (tgt - psi + math.pi) % (2 * math.pi) - math.pi
                if abs(ang) < WALL_MAXANG:
                    yaw = WALL_ASSIST * ang
            elif guide == "tube":
                off = math.atan2(math.sin(psi), abs(math.cos(psi)))  # signed angle off the nearer axis direction
                # (the proposal: every car at TUBE_MIN+ is turned onto the helix, to the tube's own side when straight in)
                if v >= TUBE_MIN and abs(off) <= math.radians(85):
                    want = math.copysign(helix, off if abs(off) > math.radians(3) else TUBE_SIDE)
                    yaw = WALL_ASSIST * (want - off) * (1 if math.cos(psi) >= 0 else -1)
        psi += yaw * dt
        du, dz = v * math.sin(psi) * dt, v * math.cos(psi) * dt
        u += du
        z += dz
        turns += du / CIRC
        phi_d = math.degrees((u / R) % (2 * math.pi))
        rel = phi_d if phi_d <= 180 else 360 - phi_d
        max_phi = max(max_phi, abs(u) / R * 180 / math.pi if abs(u) < CIRC / 2 else 180)
        path.append((round(z, 1), round(u, 1)))
        t += dt
    end_phi = math.degrees((u / R) % (2 * math.pi))
    height_at_exit = R - R * math.cos(math.radians(end_phi))
    return {"v0": v0, "psi0": round(math.degrees(psi0)), "mode": mode, "max_round_deg": round(abs(u) / R * 180 / math.pi), "turns": round(turns, 2),
            "exit": "far mouth" if z > LEN else ("back out the near mouth" if z < 0 else "inside"), "exit_round_deg": round(end_phi),
            "exit_height": round(height_at_exit, 1), "time": round(t, 2), "path": path[::3]}


def table():
    out = {"today": [], "tube": [], "steer": []}
    print("TODAY'S RULES, hands off after turning onto the wall at psi0 (degrees off the axis) on the floor at the mouth:")
    for v in (100, 150, 200):
        for p in (0, 15, 30, 45, 60, 75):
            r = run(v, math.radians(p), "today")
            out["today"].append(r)
            print(f"  v {v} psi0 {p:2d}: round at most {r['max_round_deg']:4d} deg, turns {r['turns']:5.2f}, leaves by the {r['exit']} at {r['exit_round_deg']} deg round ({r['exit_height']} up)")
    print("TODAY'S RULES, steering held (keyboard: full) from the mouth, straight in:")
    for v in (100, 150, 200):
        r = run(v, 0.0, "steer")
        out["steer"].append(r)
        print(f"  v {v}: round at most {r['max_round_deg']:4d} deg, turns {r['turns']:5.2f}, leaves by the {r['exit']} after {r['time']} s, {r['exit_round_deg']} deg round ({r['exit_height']} up)")
    print("PROPOSED (StickGuide = 'tube': TubeHelix 55 from 80 studs/s, its own side when straight in; down again in the last 180 studs), hands off after psi0:")
    for v in (70, 100, 150, 200, 250):
        for p in (0, 10, 30, 60):
            r = run(v, math.radians(p), "tube")
            out["tube"].append(r)
            print(f"  v {v} psi0 {p:2d}: round at most {r['max_round_deg']:4d} deg, turns {r['turns']:5.2f}, leaves by the {r['exit']} at {r['exit_round_deg']} deg round ({r['exit_height']} up)")
    with open(os.path.join(MX, "reports", "F5_tube_data.json"), "w", encoding="utf-8") as f:
        json.dump(out, f)


if __name__ == "__main__":
    table()
