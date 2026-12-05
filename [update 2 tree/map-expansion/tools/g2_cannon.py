# Contract G2: the RAIL CANNON of ROADSTER LABS (offline): a magnetic rail with three of the game's boost pads, a launch
# plate (the LAUNCH feature) that fires the car up onto a target tower; darts scoring by where the car stops on its top; a
# chute off the far side into a cushion of gentle air (RaceFloat) to come down.
import math
from g2_geom import (add, sub, mul, dot, cross, norm, unit, lerp, Y, box, wedge, cyl, quad, box_between, ring_parts)
from g2_kit import (ground_box, lamp, sign_board, flight, axes_frame, RIDE, GRAV, BRAKE, sim_launch, launch_u, launch_time, LAUNCH_T, PUSH_END, start_pad)
from g2_kinds import cfr, zone


def make_cannon(P, spec):
    F, L = P.F, P.L
    a0 = spec["a"]
    b_rail0, b_pad = spec["rail0"], spec["bpad"]
    V, H = spec["V"], spec["H"]
    T = launch_time(spec["U"])
    U = launch_u(V, H, T=T, u_spec=spec["U"])
    fwd = F.dirw(0, 1)
    # the rail: a paved run 30 wide between two raised neon rails
    ground_box(P, "Rail", a0 - 15, a0 + 15, b_rail0, b_pad + 14, -0.04, L["deck"], "Concrete", "Cannon")
    for s in (-1, 1):
        p0, p1 = F.at(a0 + s * 15.8, b_rail0, 0.0), F.at(a0 + s * 15.8, b_pad + 14, 0.0)
        P.add(box_between("MagRail", (p0[0], F.y0 + 1.1, p0[2]), (p1[0], F.y0 + 1.1, p1[2]), 1.6, 2.2, Y, L["dark"], "Metal"), "Cannon")
        P.add(box_between("RailGlow", (p0[0], F.y0 + 1.16, p0[2]), (p1[0], F.y0 + 1.16, p1[2]), 0.6, 0.1, Y, L["accent"], "Neon", over=-0.5, sh=0), "Cannon")
    P.print_rect("rail", a0 - 18, a0 + 18, b_rail0, b_pad + 14)
    P.row.setdefault("boostPads", [])
    for k, bb in enumerate((b_rail0 + 40, b_rail0 + 100, b_rail0 + 160)):
        q = F.at(a0, bb, 0.0)
        P.row["boostPads"].append({"p": [round(q[0], 2), round(F.y0, 2), round(q[2], 2)], "l": [round(c, 4) for c in fwd]})
    # the launch plate (as a jump pad's), its zone
    pc = F.at(a0, b_pad, 0)
    P.add(cyl("LaunchPlate", (pc[0], F.y0 - 0.25, pc[2]), Y, 0.5, 24, L["dark"], "Metal", sh=0), "Cannon")
    for s in (-1, 1):
        q0, q1 = F.at(a0 + s * 4.5, b_pad - 2, 0.06), F.at(a0, b_pad + 6, 0.06)
        P.add(box_between("Arrow", q0, q1, 1.6, 0.1, Y, L["accent"], "Neon", over=0.6, sh=0), "Cannon")
    zc = F.at(a0, b_pad, 3.5)
    zone(P, "LaunchZone", zc, fwd, (24, 8, 24), ["RaceLaunch"], {"LaunchV": V, "LaunchU": U, "LaunchTime": T, "MaxAngle": 40, "MinSpeed": 30, "Activity": P.id})
    # the flight onto the tower's top (the push from the plate's middle, then the arc: g2_kit.sim_launch)
    b_launch = b_pad
    t, D, vy, vx, apex = sim_launch(V, U, H, 60.0, T)
    px, py, pvx, pvy, pt = PUSH_END["last"]
    b_td = b_launch + D
    bc = b_td + vx * vx / (2 * BRAKE) * 0.9
    R = 40.0
    tc = F.at(a0, bc, H)
    gy = min(F.world.ground(tc[0] + dx, tc[2] + dz) for dx in (-R, 0, R) for dz in (-R, 0, R))
    top = F.y0 + H
    P.add(cyl("Tower", (tc[0], (top + gy - 1.0) / 2, tc[2]), Y, top - gy + 1.0, 2 * R, L["body"], "Concrete"), "Cannon")
    # a band of light round the tower's top edge, the rim (a gap toward +b: the chute)
    P.add(cyl("TowerBand", (tc[0], top - 2.0, tc[2]), Y, 1.0, 2 * R + 0.6, L["accent"], "Neon", sh=0), "Cannon")
    for k in range(20):
        ang = 2 * math.pi * (k + 0.5) / 20
        if abs(math.atan2(math.sin(ang - math.pi / 2), math.cos(ang - math.pi / 2))) < 0.3:
            continue  # the chute's mouth (toward +b)
        c = F.at(a0 + (R - 1.0) * math.cos(ang), bc + (R - 1.0) * math.sin(ang), H + 0.75)
        rad = F.dirw(math.cos(ang), math.sin(ang))
        P.add(box("Rim", (c[0], top + 0.75, c[2]), (rad, Y, cross(rad, Y)), (2.0, 1.5, 2 * math.pi * R / 20 * 0.98), L["trim"], "SmoothPlastic", sh=0), "Cannon")
    radii = [36, 27, 18, 9, 4]
    pts = [10, 25, 50, 75, 100]
    cols = [L["trim"], L["dark"], L["accent"], L["trim"], (230, 40, 50)]
    for k, r in enumerate(radii):
        P.add(cyl("Target", (tc[0], top + 0.04 * (k + 1) - 0.2, tc[2]), Y, 0.4, 2 * r, cols[k], "SmoothPlastic", sh=0), "Cannon")
    # the chute: a short deck off the rim's gap, then the cushion of gentle air down to the ground
    ch0 = F.at(a0, bc + R - 2, H)
    ground_box(P, "Chute", a0 - 7, a0 + 7, bc + R - 3, bc + R + 22, H - 0.04, L["deck"], "Metal", "Cannon")
    zone(P, "Cushion", F.at(a0, bc + R + 40, (H + 4) / 2 + 1), fwd, (70, H + 6, 70), ["RaceFloat"], {"Lift": 15, "Activity": P.id})
    P.print_world("tower", [F.xz(a0 + (R + 2) * math.cos(2 * math.pi * k / 16), bc + (R + 2) * math.sin(2 * math.pi * k / 16)) for k in range(16)])
    P.print_rect("chute", a0 - 9, a0 + 9, bc + R - 3, bc + R + 75)
    # the marked arc (from the end of the push: a true parabola from there)
    tf = t - pt
    p0 = F.at(a0, b_launch + px, RIDE + py)
    p3 = F.at(a0, b_td, H + RIDE)
    v0 = add(mul(fwd, pvx), (0.0, pvy, 0.0))
    v1 = add(mul(fwd, pvx), (0.0, vy, 0.0))
    P.beams.append({"p0": list(p0), "p3": list(p3), "d0": list(unit(v0)), "d1": list(unit(v1)), "c0": norm(v0) * tf / 3,
                    "c1": norm(v1) * tf / 3, "color": list(L["accent"]), "group": "Arc"})
    P.row.update({
        "sub": "darts", "launch": {"box": cfr(zc, fwd), "size": [24, 8, 24]}, "V": V, "U": U, "T": T, "flight": round(t, 3),
        "land": {"box": cfr(F.at(a0, bc, H + 5), fwd), "size": [2 * R, 14, 2 * R]},
        "target": {"c": [round(tc[0], 2), round(top, 2), round(tc[2], 2)], "r": radii, "pts": pts, "R": R},
        "start": cfr(F.at(a0, b_pad, 0), fwd),
    })
    lamp(P, a0 + 24, b_pad, (-1, 0))
    # ACTIVITIES 2 2026-11-23 (contract G2b): the START pad (stop on it = armed for this place): against the plaza's
    # far side, left of the rail's mouth (between the HQ and the cannon's board)
    start_pad(P, a0 - 51, 150 + 11)
    sign_board(P, "Board", F.at(a0 - 30, b_rail0 + 10, 0), F.dirw(0, -1), 16, 8, P.name, L["dark"], board=True)
    P.notes.append("cannon: V %d U %.1f T %.2f: flight %.2f s, %.0f studs, apex %.0f, onto a tower %.0f up (%.0f over the ground there)" % (V, U, T, t, D, apex, H, top - gy))
