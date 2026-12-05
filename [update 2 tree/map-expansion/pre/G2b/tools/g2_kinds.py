# Contract G2: the places' generators by kind (offline): each fills a Place (g2_kit.py) with its parts, zones, rings,
# kit buildings, lamps, signs, footprints and its gameplay row (Shared/Activities). Numbers here are the design's; the
# game's own are read where they exist (GRAV, RIDE, the car's box: g2_kit.py).
import math
from g2_geom import (add, sub, mul, dot, cross, norm, unit, lerp, Y, box, wedge, cyl, ball, tri, quad, part,
                     box_between, ring_parts, frame_look, rot_about)
from g2_kit import (Place, LOOKS, GRAV, RIDE, CAR_HW, CAR_HL, CAR_H, BRAKE, apron, ground_box, ramp_wedge, hoop_model,
                    lamp, lamp_world, cone, tyre_stack, fence_run, sign_board, ribbon, skirt, flight, axes_frame, slab,
                    sim_launch, launch_u, launch_time, LAUNCH_T, PUSH_END)

WATER = -3.0  # the sea's surface (city2/20_terrain.lua: water up to W.SEA)


def cfr(pos, look, up=Y):
    # a CFrame as the rows carry it: position + look + up (ActivityRules.cf rebuilds it with CFrame.lookAt)
    return {"p": [round(pos[0], 3), round(pos[1], 3), round(pos[2], 3)], "l": [round(c, 5) for c in unit(look)], "u": [round(c, 5) for c in unit(up)]}


def zone(P, name, centre, look, size, tags, attrs, group="Zones"):
    r, u, b = frame_look(look)
    rec = box(name, centre, (r, u, b), size, (255, 255, 255), "SmoothPlastic", t=1, cc=0, q=0, sh=0, tags=tags, at=attrs)
    P.add(rec, group)
    return rec


# ---------------------------------------------------------------------------------------------------------------------
# JUMP PAD: a lane off the road to a round launch plate that throws the car UP and forward (the new LAUNCH feature on the
# game's boost-pad code: RaceFeatureController sets the car's velocity to V along the plate's arrow and U up over T s),
# a marked arc (a beam on the predicted path) and a landing that exists: a deck, a target, the far side of the road.
def make_pad(P, spec):
    F, L = P.F, P.L
    H = spec.get("H", 0.0)  # the landing surface over the deck top y0 (at the touchdown)
    V = spec["V"]
    # the push's length (long enough for the up speed under the push's acceleration cap), the up speed: the spec's, never
    # more than lands at 54 studs/s down (a one-frame stop under Crash.WreckSpeed 60)
    T = spec.get("T", launch_time(spec["U"]))
    U = launch_u(V, H, T=T, u_spec=spec["U"])
    bpad = spec["bpad"]  # the plate's centre, from the road's edge
    sgn = spec.get("dir", 1)  # +1: launched away from the road; -1: back over it (the road jump)
    variant = spec["variant"]
    # the run-up: an apron, a lane to the plate (the road jump: an access lane out, a turning pad, the run-up back)
    if sgn > 0:
        apron(P, -16, 16, 24, L["deck"])
        ground_box(P, "Lane", -12, 12, 24, bpad + 14, -0.04, L["deck"], "Asphalt", "Paving")
        P.print_rect("lane", -12, 12, 24, bpad + 14)
    else:
        acc_a = spec.get("access_a", 60)
        far = spec.get("turn_b", bpad + 150)
        apron(P, acc_a - 16, acc_a + 16, 24, L["deck"])
        ground_box(P, "Lane", acc_a - 12, acc_a + 12, 24, far, -0.04, L["deck"], "Asphalt", "Paving")
        # the turning pad: a square slab joining the two lanes at the far end (a car turns round on it)
        ground_box(P, "TurnPad", -14, acc_a + 14, far, far + 34, -0.04, L["deck"], "Asphalt", "Paving")
        ground_box(P, "RunUp", -12, 12, bpad - 14, far, -0.04, L["deck"], "Asphalt", "Paving")
        P.print_rect("lanes", -14, acc_a + 16, 24, far + 34)
    # the plate: a round launch disc 0.04 over the lane, a rim of 16 flat tiles, an up-arrow on it
    pc = F.at(0, bpad, 0.0)
    P.add(cyl("LaunchPlate", (pc[0], F.y0 - 0.25 + 0.0, pc[2]), Y, 0.5, 24, L["dark"], "Metal", sh=0), "Pad")
    arrow = F.dirw(0, sgn)
    for s in (-1, 1):
        a0 = F.at(s * 4.5, bpad - sgn * 2.0, 0.06)
        a1 = F.at(0, bpad + sgn * 6.0, 0.06)
        P.add(box_between("Arrow", a0, a1, 1.6, 0.1, Y, L["accent"], "Neon", over=0.6, sh=0), "Pad")
    for k in range(16):
        ang = 2 * math.pi * (k + 0.5) / 16
        rr = 13.2
        c = F.at(rr * math.cos(ang), bpad + rr * math.sin(ang), -0.02)
        radial = F.dirw(math.cos(ang), math.sin(ang))
        tang = F.dirw(-math.sin(ang), math.cos(ang))
        col = L["accent"] if k % 2 == 0 else L["trim"]
        P.add(box("Rim", (c[0], F.y0 - 0.02 - 0.2, c[2]), (radial, Y, cross(radial, Y)), (2.4, 0.4, 5.4), col, "SmoothPlastic", sh=0), "Pad")
    zc = F.at(0, bpad, 3.5)
    zone(P, "LaunchZone", zc, arrow, (24, 8, 24), ["RaceLaunch"], {"LaunchV": V, "LaunchU": U, "LaunchTime": T, "MaxAngle": 50, "MinSpeed": 30, "Activity": P.id})
    lamp(P, 18, bpad, (-1, 0))
    # the flight from the plate's middle (the push, then the arc), entering at 60 studs/s
    fl = sim_launch(V, U, H, 60.0, T)
    assert fl, P.id + ": the landing is out of reach"
    t, D, vy, vx, apex = fl
    b_launch = bpad
    b_td = b_launch + sgn * D
    P.notes.append("V %d U %.1f: flight %.2f s, %.0f studs, apex %.1f, lands at %.1f studs/s down" % (V, U, t, D, apex, -vy))
    land = {}
    if variant == "road":
        # the far side of the road: paving from 1 under the far deck edge (the road is 28 wide) outward, 0.04 under the
        # deck's top at that edge (it follows the road's own level), long enough to stop on; the touchdown 25+ past the edge
        out = V * V / (2 * BRAKE) + 30
        far0 = -27.0
        far1 = b_td - out
        assert b_td < -28 - 25, P.id + ": the road jump lands too near the far edge (%.0f)" % b_td
        W = spec.get("deckW", 50)
        e0, e1 = F.edge_at(-W / 2), F.edge_at(W / 2)
        i0 = F.at(-W / 2, far0)
        i1 = F.at(W / 2, far0)
        i0 = (i0[0], e0[1] - 0.04, i0[2])
        i1 = (i1[0], e1[1] - 0.04, i1[2])
        o1 = F.at(W / 2, far1, -0.04)
        o0 = F.at(-W / 2, far1, -0.04)
        P.add(quad("FarPaving", i0, i1, o1, o0, 1.2, L["deck"], "Asphalt"), "Landing")
        for k in range(3):
            bb = b_td - (k * 8 - 4)
            for s in (-1, 1):
                q0, q1 = F.at(s * 6, bb + 3, 0.02), F.at(0, bb - 3, 0.02)
                P.add(box_between("Mark", q0, q1, 1.4, 0.08, Y, L["trim"], "SmoothPlastic", over=0.5, sh=0), "Landing")
        P.print_rect("landing", -W / 2, W / 2, far1, far0 - 8)
        P.print_rect("apron", -W / 2, W / 2, far0 - 8, far0)
        lc = F.at(0, (far0 + far1) / 2, 5)
        land = {"box": cfr(lc, F.dirw(0, sgn)), "size": [W, 14, abs(far1 - far0)]}
    elif variant in ("deck", "ring"):
        out = V * V / (2 * BRAKE) + 18
        b0, b1 = b_td - sgn * 46, b_td + sgn * out
        lo, hi = min(b0, b1), max(b0, b1)
        W = spec.get("deckW", 46)
        body = ground_box(P, "LandDeck", -W / 2, W / 2, lo, hi, H, L["body"] if H > 1 else L["deck"], spec.get("mat", "Concrete"), "Landing")
        # a rim kerb along both sides, a lit edge at the near end
        for s in (-1, 1):
            p0, p1 = F.at(s * (W / 2 - 0.6), lo + 1, H + 0.3), F.at(s * (W / 2 - 0.6), hi - 1, H + 0.3)
            P.add(box_between("Kerb", p0, p1, 1.2, 0.9, Y, L["trim"], "SmoothPlastic", sh=0), "Landing")
        p0, p1 = F.at(-W / 2 + 2, b0 + sgn * 0.8, H + 0.05), F.at(W / 2 - 2, b0 + sgn * 0.8, H + 0.05)
        P.add(box_between("Lip", p0, p1, 1.2, 0.12, Y, L["accent"], "Neon", sh=0), "Landing")
        # the touchdown mark: three chevrons pointing on
        for k in range(3):
            bb = b_td + sgn * (k * 8 - 4)
            for s in (-1, 1):
                q0, q1 = F.at(s * 6, bb - sgn * 3, H + 0.06), F.at(0, bb + sgn * 3, H + 0.06)
                P.add(box_between("Mark", q0, q1, 1.4, 0.08, Y, L["trim"], "SmoothPlastic", over=0.5, sh=0), "Landing")
        if H > 1.0:
            # the way down: a solid ramp at 14 % off the deck's far end, back onto the ground
            run = H / 0.14
            ramp_wedge(P, "RampDown", 0, W - 6, hi + run if sgn > 0 else lo - run, hi if sgn > 0 else lo, 0.0 - 0.6, H, L["body"], spec.get("mat", "Concrete"), "Landing")
            P.print_rect("landing", -W / 2, W / 2, min(lo, lo - run) if sgn < 0 else lo, hi + run if sgn > 0 else hi)
        else:
            P.print_rect("landing", -W / 2, W / 2, lo, hi)
        lc = F.at(0, (lo + hi) / 2, H + 5)
        land = {"box": cfr(lc, F.dirw(0, sgn)), "size": [W, 14, hi - lo]}
    elif variant in ("darts", "sea"):
        # the target: concentric discs stepping up 0.04 each (bull highest), on a base slab / a raft on pontoons
        # the bull where a car braking hard from the touchdown stops (BRAKE): the near rings take the rest
        stop = vx * vx / (2 * BRAKE)
        bc = b_td + sgn * stop * 0.9
        radii = spec.get("rings", [42, 32, 22, 12, 5])
        points = spec.get("points", [10, 25, 50, 75, 100])
        base_top = F.y0 + H
        cc = F.at(0, bc, H)
        if variant == "sea":
            # a raft on four pontoons standing in the water
            P.add(cyl("Raft", (cc[0], base_top - 0.6, cc[2]), Y, 1.2, 2 * radii[0] + 6, L["body"], "WoodPlanks"), "Landing")
            for k in range(6):
                ang = 2 * math.pi * k / 6
                pp = add(cc, add(mul(F.u, (radii[0] - 6) * math.cos(ang)), mul(F.n, (radii[0] - 6) * math.sin(ang))))
                P.add(cyl("Pontoon", (pp[0], (base_top - 1.2 + WATER - 2.0) / 2, pp[2]), Y, base_top - 1.2 - (WATER - 2.0), 6, L["dark"], "Metal", sh=0), "Landing")
        else:
            gy = P.F.ground(0, bc)
            th = base_top - (gy - 1.0)
            P.add(cyl("TargetBase", (cc[0], base_top - th / 2, cc[2]), Y, th, 2 * radii[0] + 6, L["deck"], "Concrete"), "Landing")
        cols = [L["trim"], L["dark"], L["accent"], L["trim"], (230, 40, 50)]
        for k, r in enumerate(radii):
            top = base_top + 0.04 * (k + 1)
            P.add(cyl("Target", (cc[0], top - 0.2, cc[2]), Y, 0.4, 2 * r, cols[k % len(cols)], "SmoothPlastic", sh=0), "Landing")
        land = {"box": cfr(F.at(0, bc, H + 5), F.dirw(0, sgn)), "size": [2 * radii[0] + 6, 14, 2 * radii[0] + 6]}
        P.row["target"] = {"c": [round(cc[0], 2), round(base_top, 2), round(cc[2], 2)], "r": radii, "pts": points, "R": radii[0] + 3}
        P.print_world("target", [F.xz(radii[0] * math.cos(2 * math.pi * k / 12), bc + radii[0] * math.sin(2 * math.pi * k / 12)) for k in range(12)])
        P.notes.append("target centre %.0f past the touchdown (a stop from %d studs/s takes %.0f)" % (abs(bc - b_td), V, stop))
    if variant == "ring":
        # a hoop round the arc's top (the apex of a 60 studs/s entry; faster or slower entries pass it a few studs off)
        apex = F.at(0, b_launch + sgn * PUSH_END["apex_x"], RIDE + fl[4])
        hoop_model(P, "TossRing", apex, F.dirw(0, sgn), 13, 1.4, L["accent"], 16, "Neon", stunt=False, group="Rings")
        P.row["hoop"] = {"c": [round(c, 2) for c in apex], "l": [round(c, 4) for c in F.dirw(0, sgn)], "r": 13}
    # the marked arc: a beam from the launch to the touchdown (the parabola as one cubic Bezier: its control points at a
    # third of the flight along each end's velocity)
    # (from the end of the push: the arc from there is a true parabola)
    px, py, pvx, pvy, pt = PUSH_END["last"]
    tf = t - pt
    p0 = F.at(0, b_launch + sgn * px, RIDE + py)
    p3 = F.at(0, b_td, H + RIDE)
    v0 = add(mul(F.dirw(0, sgn), pvx), (0.0, pvy, 0.0))
    v1 = add(mul(F.dirw(0, sgn), pvx), (0.0, vy, 0.0))
    P.beams.append({"p0": list(p0), "p3": list(p3), "d0": list(unit(v0)), "d1": list(unit(v1)), "c0": norm(v0) * tf / 3,
                    "c1": norm(v1) * tf / 3, "color": list(L["accent"]), "group": "Arc"})
    P.row.update({
        "launch": {"box": cfr(zc, arrow), "size": [24, 8, 24]}, "V": V, "U": U, "T": T, "land": land, "flight": round(t, 3),
        "sub": variant, "start": cfr(F.at(0, bpad, 0), arrow),
    })
    sign_board(P, "Board", F.at(-24, 30, 0), F.dirw(0, -1), 16, 8, P.name, L["dark"], board=True)


# ---------------------------------------------------------------------------------------------------------------------
# UPDRAFT: a turbine fan in a pit under a grille (the rotor turns: tag MXSpin), a column of rising air (RaceFloat, strong
# Lift: the car rises at FeatureConfig.Float.MaxRise), a ring at the marked height, a corridor of gentle air (RaceFloat,
# Lift a little under the car's remaining weight: it sinks slowly, the glide) with rings along it, and a landing deck.
def make_updraft(P, spec):
    F, L = P.F, P.L
    Hc = spec.get("H", 110)  # the column's top over the grille
    bf = spec.get("bfan", 80)  # the fan's centre from the road's edge
    R = 26  # the grille's radius
    gdir = spec.get("glide", (0.0, 1.0))  # the glide's way in the frame (a, b)
    glen = spec.get("len", 520)
    apron(P, -18, 18, 24, L["deck"])
    ground_box(P, "Lane", -15, 15, 24, bf - R + 2, -0.04, L["deck"], "Asphalt", "Paving")
    # the deck round the pit: four slabs leaving a square hole of the grille's width (the grille covers the pit)
    S = R + 10
    ground_box(P, "FanDeck", -S, S, bf - S, bf - R, -0.04, L["deck"], "Concrete", "Fan")
    ground_box(P, "FanDeck", -S, S, bf + R, bf + S, -0.04, L["deck"], "Concrete", "Fan")
    ground_box(P, "FanDeck", -S, -R, bf - R, bf + R, -0.04, L["deck"], "Concrete", "Fan")
    ground_box(P, "FanDeck", R, S, bf - R, bf + R, -0.04, L["deck"], "Concrete", "Fan")
    P.print_rect("fan", -S, S, 24, bf + S)
    fc = F.at(0, bf, 0)
    # the pit: dug 10 deep (terrain kept for undo), lined with 4 walls and a floor; the grille over it, see-through
    P.digs.append({"c": [fc[0], F.y0 - 6.0, fc[2]], "size": [2 * R + 2, 12, 2 * R + 2], "axes": [list(F.u), list(F.n)]})
    for (da, db, w, d) in ((0, -R, 2 * R, 1.0), (0, R, 2 * R, 1.0), (-R, 0, 1.0, 2 * R), (R, 0, 1.0, 2 * R)):
        c = F.at(da, bf + db, -5.0)
        P.add(box("PitWall", (c[0], F.y0 - 5.6, c[2]), axes_frame(F), (w, 10.4, d), L["dark"], "Concrete"), "Fan")
    c = F.at(0, bf, 0)
    P.add(box("PitFloor", (c[0], F.y0 - 10.6, c[2]), axes_frame(F), (2 * R, 1.0, 2 * R), L["dark"], "Concrete"), "Fan")
    P.add(box("Grille", (c[0], F.y0 - 0.04 - 0.3, c[2]), axes_frame(F), (2 * R - 0.2, 0.6, 2 * R - 0.2), (40, 44, 50), "DiamondPlate", t=0.45, sh=0), "Fan")
    # hazard stripes round the grille's edge (on the deck, flush, not over the grille)
    for k in range(12):
        s = -S + (2 * S) * (k + 0.5) / 12
        col = (240, 200, 40) if k % 2 == 0 else (30, 30, 32)
        for (da, db, w, d) in ((s, -R - 1.5, 2 * S / 12, 3), (s, R + 1.5, 2 * S / 12, 3)):
            q = F.at(da, bf + db, 0)
            P.add(box("Hazard", (q[0], F.y0 - 0.04 + 0.03, q[2]), axes_frame(F), (w - 0.05, 0.06, d), col, "SmoothPlastic", sh=0), "Fan")
    # the rotor: six blades on a hub, turned by every client (SpinController, tag MXSpin), under the grille
    rotor = []
    hub = (c[0], F.y0 - 6.5, c[2])
    rotor.append(cyl("Hub", hub, Y, 3.0, 7.0, (200, 204, 210), "Metal", sh=0))
    for k in range(6):
        ang = 2 * math.pi * k / 6
        d = F.dirw(math.cos(ang), math.sin(ang))
        tang = cross(Y, d)
        mid = add(hub, mul(d, 12.5))
        pitch = math.radians(22)
        upv = add(mul(Y, math.cos(pitch)), mul(tang, math.sin(pitch)))
        rotor.append(box("Blade", mid, (d, upv, cross(d, upv)), (19, 0.6, 5.5), (210, 214, 220), "Metal", sh=0))
    P.fans.append({"pivot": list(hub), "parts": rotor, "speed": 5.0})
    # the air: particles rising from the grille (made by the builder), the zones
    P.row["fanFx"] = {"p": [round(c[0], 2), round(F.y0 + 0.2, 2), round(c[2], 2)], "h": Hc}
    col_c = F.at(0, bf, Hc / 2)
    zone(P, "UpdraftColumn", col_c, F.dirw(0, 1), (2 * R + 6, Hc + 2, 2 * R + 6), ["RaceFloat"], {"Lift": spec.get("lift", 60), "Activity": P.id})
    # the top ring: level, at the marked height (the car rises through it)
    top_c = F.at(0, bf, Hc - 6)
    hoop_model(P, "TopRing", top_c, Y, 20, 1.6, L["accent"], 20, "Neon", stunt=True)
    rings = [{"c": [round(v, 2) for v in top_c], "l": [0, 1, 0], "r": 20}]
    # the glide: a corridor of gentle air from the column's top along gdir, sinking to the landing; rings on the path of a
    # car that BOOSTs out level from the top (Arcade BOOST: 70 studs/s^2 to 1.35 x top speed) in the corridor's air
    g = gdir
    gl = math.hypot(g[0], g[1])
    g = (g[0] / gl, g[1] / gl)
    lift_g = spec.get("glideLift", 20)
    net = GRAV - (GRAV * (1 - 0.3) + lift_g)  # the sink's acceleration inside the corridor
    # the path: x along the glide, y over the grille (simulated at 60 Hz)
    path = []
    x, y, vx, vy = 0.0, Hc - 2.0, 0.0, 0.0
    boost_left = 3.0
    topv = 120 * 1.35
    for i in range(2400):
        dt = 1 / 60
        if boost_left > 0 and vx < topv:
            vx = min(topv, vx + 70 * dt)
            boost_left -= dt
        vy -= net * dt
        x += vx * dt
        y += vy * dt
        path.append((x, y, vx, vy))
        if y <= spec.get("landH", 0.0) + RIDE:
            break
    land_x = path[-1][0]
    P.notes.append("glide: lands %.0f out after %.1f s, %.0f studs/s down" % (land_x, len(path) / 60, -path[-1][3]))
    nr = spec.get("rings", 4)
    for k in range(nr):
        xk = land_x * (0.18 + 0.62 * k / max(1, nr - 1))
        yk = None
        for (px, py, _, _) in path:
            if px >= xk:
                yk = py
                break
        if yk is None:
            continue
        pos = F.at(g[0] * xk, bf + g[1] * xk, yk)
        look = F.dirw(g[0], g[1])
        hoop_model(P, "GlideRing%d" % (k + 1), pos, look, 16, 1.4, L["trim"], 16, "Neon", stunt=True)
        rings.append({"c": [round(v, 2) for v in pos], "l": [round(v, 4) for v in look], "r": 16})
    # the corridor of gentle air: boxes along the path from the column's top down to 8 over the landing
    segs = 4
    for k in range(segs):
        x0 = land_x * k / segs - 20
        x1 = land_x * (k + 1) / segs + 20
        ytop = Hc + 25
        ybot = 8.0
        mid = F.at(g[0] * (x0 + x1) / 2, bf + g[1] * (x0 + x1) / 2, (ytop + ybot) / 2)
        zone(P, "GlideAir", mid, F.dirw(g[0], g[1]), (90, ytop - ybot, x1 - x0), ["RaceFloat"], {"Lift": lift_g, "Activity": P.id})
    # the skirt of gentle air round the column (a car drifting out of it sinks slowly instead of falling 100 studs)
    zone(P, "ColumnSkirt", F.at(0, bf, (Hc + 8) / 2 + 6), F.dirw(0, 1), (150, Hc + 8, 150), ["RaceFloat"], {"Lift": lift_g, "Activity": P.id})
    # the landing: a big deck on the ground at the path's end, target rings on it
    lc_x = land_x + 30
    lc = F.at(g[0] * lc_x, bf + g[1] * lc_x, 0)
    Wd, Ld = 90, 150
    # (a deck square to the glide: in its own little frame)
    gw = F.dirw(g[0], g[1])
    right = cross(Y, mul(gw, -1.0))
    gy = min(P.F.world.ground(lc[0] + gw[0] * s * Ld / 2 + right[0] * w * Wd / 2, lc[2] + gw[2] * s * Ld / 2 + right[2] * w * Wd / 2) for s in (-1, 0, 1) for w in (-1, 0, 1))
    top = F.y0 + spec.get("landH", 0.0) - 0.04
    bottom = gy - 1.0
    P.add(box("LandDeck", (lc[0], (top + bottom) / 2, lc[2]), (right, Y, mul(gw, -1.0)), (Wd, top - bottom, Ld), L["deck"], "Concrete"), "Landing")
    for k, (r, col) in enumerate(((30, L["trim"]), (18, L["accent"]), (7, (230, 40, 50)))):
        P.add(cyl("Target", (lc[0], top + 0.04 * (k + 1) - 0.2, lc[2]), Y, 0.4, 2 * r, col, "SmoothPlastic", sh=0), "Landing")
    corners = []
    for (s, w) in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
        corners.append((lc[0] + gw[0] * s * Ld / 2 + right[0] * w * Wd / 2, lc[2] + gw[2] * s * Ld / 2 + right[2] * w * Wd / 2))
    P.print_world("landing", corners)
    # the way back: a lane from the landing deck to the road (along the glide line, back)
    lamp(P, 20, bf - R - 6, (-1, 0))
    lamp_world(P, (lc[0] + right[0] * (Wd / 2 + 4), F.y0 - 0.6, lc[2] + right[2] * (Wd / 2 + 4)), mul(right, -1.0))
    P.row.update({
        "fan": {"c": [round(fc[0], 2), round(F.y0, 2), round(fc[2], 2)], "r": R}, "top": round(F.y0 + Hc, 2),
        "rings": rings, "land": {"box": cfr((lc[0], top + 6, lc[2]), gw), "size": [Wd, 14, Ld]},
        "start": cfr(fc, F.dirw(0, 1)), "glide": [round(g[0], 4), round(g[1], 4)], "maxTime": 75,
    })
    sign_board(P, "Board", F.at(-28, 30, 0), F.dirw(0, -1), 16, 8, P.name, L["dark"], board=True)
