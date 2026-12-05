# Contract G2: car golf, car bowling, the futuristic range (ROADSTER LABS) and the sky climb (offline generators).
import math
from g2_geom import (add, sub, mul, dot, cross, norm, unit, lerp, Y, box, wedge, cyl, ball, quad, tri, box_between,
                     ring_parts, frame_look, rot_about)
from g2_kit import (apron, ground_box, ramp_wedge, hoop_model, lamp, lamp_world, tyre_stack, cone, fence_run, sign_board,
                    ribbon, skirt, flight, axes_frame, RIDE, GRAV, BRAKE, start_pad, start_pad_at)
from g2_kinds import cfr, zone, make_pad
from g2_track import centreline, keyed, smooth


# ---------------------------------------------------------------------------------------------------------------------
# a green: a raised square frame round a 14 x 14 cup (the ball drops 1.5 into it), ramps on all four sides, a flag
def green(P, a, b, base_h, name, flag_col):
    F, L = P.F, P.L
    H = base_h + 1.5
    O, C = 25.0, 7.0  # outer half, cup half
    for (a0, a1, b0, b1) in ((a - O, a + O, b - O, b - C), (a - O, a + O, b + C, b + O), (a - O, a - C, b - C, b + C), (a + C, a + O, b - C, b + C)):
        ground_box(P, "Green", a0, a1, b0, b1, H, (70, 150, 70), "Grass", "Golf")
    for (bl, bh, da) in ((b - O - 12, b - O, 0), (b + O + 12, b + O, 0)):
        ramp_wedge(P, "GreenRamp", a, 2 * O, bl, bh, base_h, H, (70, 150, 70), "Grass", "Golf")
    # side ramps along a (frame-aligned wedges rising toward the green): built as two quads
    for s in (-1, 1):
        o = F.at(a + s * (O + 12), b - O, base_h - 0.02)
        i0 = F.at(a + s * O, b - O, H - 0.02)
        i1 = F.at(a + s * O, b + O, H - 0.02)
        o1 = F.at(a + s * (O + 12), b + O, base_h - 0.02)
        P.add(quad("GreenSide", o, i0, i1, o1, 1.2, (70, 150, 70), "Grass"), "Golf")
    cup = F.at(a, b, base_h)
    # the flag: a pole in the cup's corner, a pennant
    pole = F.at(a + C - 1.0, b + C - 1.0, base_h)
    P.add(cyl("FlagPole", (pole[0], base_h + F.y0 + 9.0 - 1.0, pole[2]), Y, 20.0, 0.6, (240, 240, 240), "Metal", sh=0), "Golf")
    pen = add((pole[0], base_h + F.y0 + 16.0, pole[2]), mul(F.u, 3.0))
    P.add(box("Pennant", pen, axes_frame(F), (6.0, 3.6, 0.3), flag_col, "Fabric", sh=0), "Golf")
    P.print_rect(name, a - O - 12, a + O + 12, b - O - 12, b + O + 12)
    return {"c": [round(cup[0], 2), round(F.y0 + base_h, 2), round(cup[2], 2)], "half": C, "top": round(F.y0 + H, 2)}


def make_golf(P, spec):
    F, L = P.F, P.L
    apron(P, -20, 20, 30, L["deck"])
    # the tee line: a paved strip along the road from which every hole starts
    ground_box(P, "TeeLine", -200, 200, 30, 56, -0.04, L["deck"], "Concrete", "Paving")
    P.print_rect("teeline", -200, 200, 30, 56)
    holes = []
    # 1 THE DROP (par 2): up a ramp onto a high tee; the ball rolls down a long ramp onto the fairway; green at b 250
    a1 = -150
    ramp_wedge(P, "TeeRamp", a1, 26, 56, 96, -0.6, 8, (120, 120, 126), "Concrete", "Golf")
    ground_box(P, "Tee", a1 - 16, a1 + 16, 96, 126, 8, (215, 215, 215), "Concrete", "Golf")
    ramp_wedge(P, "DropRamp", a1, 30, 196, 126, -0.6, 8, (90, 160, 80), "Grass", "Golf")
    P.print_rect("hole1", a1 - 18, a1 + 18, 56, 196)
    g1 = green(P, a1, 262, 0.0, "green1", (230, 60, 60))
    holes.append({"tee": [round(c, 2) for c in F.at(a1, 112, 8 + 4.2)], "cup": g1, "par": 2,
                  "area": [list(F.xz(a1 - 60, 40)), list(F.xz(a1 + 60, 40)), list(F.xz(a1 + 60, 320)), list(F.xz(a1 - 60, 320))]})
    # 2 THE STEP (par 3): a terrace 7 high across the fairway with one kicker up it; the green on the terrace
    a2 = 0
    ground_box(P, "Tee", a2 - 16, a2 + 16, 56, 86, 0.4, (215, 215, 215), "Concrete", "Golf")
    ground_box(P, "Terrace", a2 - 70, a2 + 70, 190, 318, 7.0, (88, 150, 78), "Grass", "Golf")
    ramp_wedge(P, "Kicker", a2, 34, 150, 190, -0.6, 7.0, (150, 140, 120), "Concrete", "Golf")
    P.print_rect("hole2", a2 - 70, a2 + 70, 56, 318)
    g2 = green(P, a2, 262, 7.0, "green2", (60, 120, 230))
    holes.append({"tee": [round(c, 2) for c in F.at(a2, 74, 0.4 + 4.2)], "cup": g2, "par": 3,
                  "area": [list(F.xz(a2 - 70, 40)), list(F.xz(a2 + 70, 40)), list(F.xz(a2 + 70, 320)), list(F.xz(a2 - 70, 320))]})
    # 3 THE HUMP (par 3): a crest 9 high halfway (two long ramps), the green just past it, a wall of tyres behind
    a3 = 150
    ground_box(P, "Tee", a3 - 16, a3 + 16, 56, 86, 0.4, (215, 215, 215), "Concrete", "Golf")
    ramp_wedge(P, "Hump", a3, 40, 120, 170, -0.6, 9.0, (88, 150, 78), "Grass", "Golf")
    ground_box(P, "HumpTop", a3 - 20, a3 + 20, 170, 182, 9.0, (88, 150, 78), "Grass", "Golf")
    ramp_wedge(P, "Hump", a3, 40, 232, 182, -0.6, 9.0, (88, 150, 78), "Grass", "Golf")
    P.print_rect("hole3", a3 - 20, a3 + 20, 56, 232)
    g3 = green(P, a3, 272, 0.0, "green3", (240, 200, 40))
    for k in range(9):
        tyre_stack(P, a3 - 32 + 8 * k, 310)
    holes.append({"tee": [round(c, 2) for c in F.at(a3, 74, 0.4 + 4.2)], "cup": g3, "par": 3,
                  "area": [list(F.xz(a3 - 60, 40)), list(F.xz(a3 + 60, 40)), list(F.xz(a3 + 60, 330)), list(F.xz(a3 - 60, 330))]})
    # fences round the course's back and sides (crashable panels)
    fence_run(P, F.at(-215, 130), F.at(-215, 335), 4.0)
    fence_run(P, F.at(-215, 335), F.at(225, 335), 4.0)
    fence_run(P, F.at(225, 335), F.at(225, 60), 4.0)
    P.kits.append({"name": "Clubhouse", "at": list(F.at(-236, 96, -0.04)), "front": list(F.dirw(1, 0)), "w": 30, "d": 22.5,
                   "storeys": 2, "style": "C", "look": spec.get("look", "town"), "roof": "gable", "doors": 1, "garage": False, "seed": 31})
    P.print_rect("clubhouse", -250, -222, 78, 114)
    ground_box(P, "ClubPad", -252, -200, 60, 120, -0.04, L["deck"], "Concrete", "Paving")
    # (J3 2026-11-28: spec "board" False = no score board; "startpad" False = no START pad, no maxStrokes: golf is no run,
    # just the server's balls and the holes)
    if spec.get("board", True):
        sign_board(P, "Board", F.at(60, 44, 0), F.dirw(0, -1), 22, 10, P.name, L["dark"], board=True)
    lamp(P, -30, 46, (1, 0))
    lamp(P, 120, 46, (-1, 0))
    P.row.update({"holes": holes, "ball": 8.0, "start": cfr(F.at(0, 40, 0), F.dirw(0, 1))})
    if spec.get("startpad", True):
        P.row["maxStrokes"] = 8
        # ACTIVITIES 2 2026-11-23 (contract G2b): the START pad (stop on it = armed for this place): beside the entry
        # apron, against the tee line's road side
        start_pad(P, 20 + 4 + 11, 30 - 11)


# ---------------------------------------------------------------------------------------------------------------------
# car bowling: two lanes; up an approach ramp onto the start deck, the start line, down the lane (ice) into ten giant
# pins (client physics: each player's own), a padded backstop
def make_bowl(P, spec):
    F, L = P.F, P.L
    apron(P, -20, 20, 30, L["deck"])
    ground_box(P, "Plaza", -110, 110, 30, 60, -0.04, L["deck"], "Concrete", "Paving")
    P.print_rect("plaza", -110, 110, 30, 60)
    lanes = []
    H = 12.0
    for k, ac in enumerate((-52, 52)):
        ramp_wedge(P, "Approach", ac, 40, 60, 150, -0.6, H, L["body"], "Concrete", "Lane")
        ground_box(P, "StartDeck", ac - 20, ac + 20, 150, 182, H, L["body"], "Concrete", "Lane")
        ramp_wedge(P, "LaneDrop", ac, 40, 278, 182, -0.6, H, (180, 214, 240), "Ice", "Lane")
        ground_box(P, "LaneFlat", ac - 20, ac + 20, 278, 352, 0.0, (190, 222, 246), "Ice", "Lane")
        # gutters: low solid walls each side of the lane, the backstop: a padded wall
        for s in (-1, 1):
            g0 = F.at(ac + s * 21.0, 182, H + 1.4)
            g1 = F.at(ac + s * 21.0, 278, 1.4)
            P.add(box_between("Gutter", g0, g1, 2.0, 1.4 + H * 0.0 + 1.4, Y, L["trim"], "SmoothPlastic", top=True), "Lane")
            ground_box(P, "GutterFlat", ac + s * 21.0 - 1.0, ac + s * 21.0 + 1.0, 278, 360, 1.4, L["trim"], "SmoothPlastic", "Lane")
        ground_box(P, "Backstop", ac - 22, ac + 22, 360, 366, 7.0, (60, 70, 96), "Fabric", "Lane")
        # the start line: a lit strip across the start deck
        p0, p1 = F.at(ac - 18, 166, H + 0.06), F.at(ac + 18, 166, H + 0.06)
        P.add(box_between("StartLine", p0, p1, 1.4, 0.1, Y, L["accent"], "Neon", sh=0), "Lane")
        # the pins: a triangle of ten (rows 1..4), 9 apart, the head pin nearest the car
        pins = []
        for row in range(4):
            for j in range(row + 1):
                pa = ac + (j - row / 2) * 9.0
                pb = 318 + row * 8.0
                q = F.at(pa, pb, 0.0)
                pins.append([round(q[0], 2), round(F.y0, 2), round(q[2], 2)])
                # a pin spot on the lane (flush paint, so the spots show where the pins stand again)
                P.add(cyl("PinSpot", (q[0], F.y0 + 0.03 - 0.02, q[2]), Y, 0.04, 4.6, (220, 60, 60), "SmoothPlastic", sh=0), "Lane")
        sb = F.at(ac, 166, H)
        lanes.append({"start": {"box": cfr(add(sb, (0.0, 4.0, 0.0)), F.dirw(0, 1)), "size": [40, 14, 6]},
                      "deck": {"box": cfr(F.at(ac, 330, 6), F.dirw(0, 1)), "size": [44, 16, 60]}, "pins": pins})
        P.print_rect("lane%d" % (k + 1), ac - 23, ac + 23, 60, 368)
    P.kits.append({"name": "LaneHall", "at": list(F.at(150, 40, -0.04)), "front": list(F.dirw(-1, 0)), "w": 30, "d": 22.5,
                   "storeys": 1, "style": "A", "look": spec.get("look", "alpine"), "roof": "gable", "doors": 1, "garage": False, "seed": 47})
    P.print_rect("hall", 134, 166, 20, 60)
    sign_board(P, "Board", F.at(-80, 46, 0), F.dirw(0, -1), 18, 10, P.name, L["dark"], board=True)
    lamp(P, 0, 50, (0, 1))
    lamp(P, 0, 300, (1, 0))
    P.row.update({"lanes": lanes, "pin": {"d": 4.4, "h": 13.0}, "rolls": 3, "start": lanes[0]["start"]["box"]})
    # ACTIVITIES 2 2026-11-23 (contract G2b): the START pad (stop on it = armed for this place): beside the entry
    # apron, against the plaza's road side
    start_pad(P, 20 + 4 + 11, 30 - 11)


# ---------------------------------------------------------------------------------------------------------------------
# ROADSTER LABS: four machines on one campus off the road (each its own row, group "LABS")
def make_magroll(P, spec):
    # a ribbon that climbs, twists through one full barrel roll about the car's own line (the heartline: 3 over the deck)
    # held by the game's loop guide (panels named LoopSegment, tag Stick, StickGuide = true, GuideAxis = the line), and
    # comes down; magnet rings round the roll stand on legs on the ground
    F, L = P.F, P.L
    a0, b0 = spec["a"], spec["b0"]
    W = 26.0
    lead, climb, roll, down, tail = 40.0, 110.0, 230.0, 110.0, 40.0
    Hd = 16.0  # the deck's top over y0 at the top of the climb
    heart = 3.0
    total = lead + climb + roll + down + tail
    fwd = F.dirw(0, 1)
    right0 = cross(fwd, Y)
    stations = []
    s = 0.0
    step_flat = 10.0
    def hdeck(x):
        if x <= lead:
            return 0.0
        if x <= lead + climb:
            return Hd * smooth((x - lead) / climb)
        if x <= lead + climb + roll:
            return Hd
        if x <= lead + climb + roll + down:
            return Hd * (1 - smooth((x - lead - climb - roll) / down))
        return 0.0
    def phi(x):
        u = (x - lead - climb) / roll
        return 2 * math.pi * smooth(u) if 0 < u < 1 else (0.0 if u <= 0 else 2 * math.pi)
    xs = []
    x = 0.0
    while x < total:
        xs.append(x)
        in_roll = lead + climb - 4 < x < lead + climb + roll + 4
        x += 2.0 if in_roll else step_flat
    xs.append(total)
    panels = []
    for i in range(len(xs) - 1):
        xa, xb = xs[i], xs[i + 1]
        xm = (xa + xb) / 2
        ph = phi(xm)
        up = rot_about(Y, fwd, ph)
        rt = rot_about(right0, fwd, ph)
        hm = hdeck(xm)
        # the deck's centre: on the heartline axis less `heart` along the deck's own up (the axis stays at hm + heart)
        axis_pt = F.at(a0, b0 + xm, hm + heart)
        cen = sub(axis_pt, mul(up, heart + 0.6))
        # the panel's own slope on the climb / descent (no roll there): its look along the deck's grade
        ha, hb = hdeck(xa), hdeck(xb)
        look = unit(add(mul(fwd, xb - xa), mul(Y, hb - ha)))
        rt2 = unit(cross(look, up))
        up2 = unit(cross(rt2, look))
        Lp = math.hypot(xb - xa, hb - ha) + (0.35 if 0 < ph < 2 * math.pi else 0.02)
        roll_on = 0.0 < ph < 2 * math.pi - 1e-6
        rec = box("LoopSegment" if roll_on else "Ramp", cen, (rt2, up2, mul(look, -1.0)), (W, 1.2, Lp),
                  L["accent"] if (roll_on and i % 6 == 0) else L["trim"], "SmoothPlastic",
                  tags=["Stick"] if roll_on else None, at={"StickGuide": True, "GuideAxis": [round(c, 5) for c in fwd]} if roll_on else None, sh=0 if roll_on else 1)
        if rec.get("tags") is None:
            rec.pop("tags")
        if rec.get("at") is None:
            rec.pop("at")
        panels.append(rec)
    P.add(panels, "MagRoll")
    # under the climb and the descent: solid bodies (no roll there) from the deck to the ground
    for (xa, xb) in ((lead, lead + climb), (lead + climb + roll, lead + climb + roll + down)):
        n = 8
        for k in range(n):
            x0 = xa + (xb - xa) * k / n
            x1 = xa + (xb - xa) * (k + 1) / n
            h = min(hdeck(x0), hdeck(x1))
            if h < 1.2:
                continue
            ground_box(P, "RampBody", a0 - W / 2 + 0.5, a0 + W / 2 - 0.5, b0 + x0, b0 + x1, h - 1.25, L["body"], "Concrete", "MagRoll")
    # the roll's ends rest on two piers (a block under each end of the level stretch)
    for xm in (lead + climb, lead + climb + roll):
        ground_box(P, "Pier", a0 - 8, a0 + 8, b0 + xm - 4, b0 + xm + 4, Hd - 1.3, L["dark"], "Metal", "MagRoll")
    # magnet rings round the roll: radius 20 about the axis, on two legs each
    for k in range(6):
        xm = lead + climb + roll * (k + 0.5) / 6
        c = F.at(a0, b0 + xm, Hd + heart)
        P.add(ring_parts("MagRing", c, fwd, 20.5, 1.6, 14, L["accent"] if k % 2 == 0 else L["trim"], "Neon" if k % 2 == 0 else "Metal", sh=0), "MagRoll")
        for s_ in (-1, 1):
            foot = F.at(a0 + s_ * 20.5, b0 + xm, 0)
            top = F.at(a0 + s_ * 20.5, b0 + xm, Hd + heart)
            gy = F.world.ground(foot[0], foot[2])
            P.add(box("RingLeg", ((foot[0]), (gy - 1.0 + top[1]) / 2, foot[2]), axes_frame(F), (1.6, top[1] - gy + 1.0, 1.6), L["dark"], "Metal", sh=0), "MagRoll")
    # boost pads on the lead-in (the game's own pad, cloned by the builder: a plate + six chevrons), the gates
    P.row.setdefault("boostPads", [])
    for bb in (b0 - 40, b0 + 6):
        q = F.at(a0, bb, 0.0)
        P.row["boostPads"].append({"p": [round(q[0], 2), round(F.y0, 2), round(q[2], 2)], "l": [round(c, 4) for c in fwd]})
    ground_box(P, "LeadIn", a0 - 15, a0 + 15, b0 - 80, b0 + lead, -0.04, L["deck"], "Concrete", "Paving")
    P.print_rect("magroll", a0 - 24, a0 + 24, b0 - 80, b0 + total)
    def gate(x, name, h=None):
        c = F.at(a0, b0 + x, (hdeck(x) if h is None else h))
        return {"box": cfr(c, fwd), "size": [W + 10, 40, 10], "name": name}
    cps = [gate(lead + climb - 6, "RollIn"), gate(lead + climb + roll + 6, "RollOut"), gate(total - 4, "Finish")]
    P.row.update({"cps": cps, "startGate": gate(lead - 10, "Start"), "laps": 1, "closed": False, "length": round(total, 1),
                  "route": [[round(c, 1) for c in F.at(a0, b0 + x, hdeck(x) + (heart if lead + climb < x < lead + climb + roll else 0))] for x in range(0, int(total) + 1, 10)],
                  "routeHalf": 40, "roll": {"from": 1, "to": 2}, "start": gate(lead - 10, "Start")["box"], "maxTime": 40})
    lamp(P, a0 + 26, b0 - 20, (-1, 0))
    P.notes.append("mag roll: %d panels, roll %.0f studs (%.1f degrees a panel)" % (len(panels), roll, 360 * 2 / roll))
    # ACTIVITIES 2 2026-11-23 (contract G2b): the START pad (stop on it = armed for this place): at the lead-in's
    # foot, in the corner it makes with the connector
    start_pad(P, a0 + 15 + 11, b0 - 80 + 9)


def make_zerog(P, spec):
    # a caged dome; inside, a box of air with the car's weight almost cancelled (RaceFloat, Lift 25: it sinks at 2 studs/s^2)
    # and eight orbs to collect against the clock; the cage keeps a floating car in
    F, L = P.F, P.L
    ac, bc = spec["a"], spec["b"]
    R = 75.0
    Hc = 48.0
    P.add(cyl("DomeFloor", add(F.at(ac, bc, 0), (0.0, -0.04 - 0.6, 0.0)), Y, 1.2, 2 * R + 4, L["deck"], "Concrete"), "ZeroG")
    P.print_world("dome", [F.xz(ac + (R + 6) * math.cos(2 * math.pi * k / 16), bc + (R + 6) * math.sin(2 * math.pi * k / 16)) for k in range(16)])
    ncol = 16
    entry = math.atan2(-1.0, 0.0)  # the entrance faces the plaza (toward -b)
    for k in range(ncol):
        ang = 2 * math.pi * k / ncol
        c = F.at(ac + R * math.cos(ang), bc + R * math.sin(ang), Hc / 2)
        gy = F.world.ground(c[0], c[2])
        P.add(box("Column", (c[0], (gy - 1.0 + F.y0 + Hc) / 2, c[2]), axes_frame(F), (2.4, F.y0 + Hc - gy + 1.0, 2.4), L["trim"], "Metal"), "ZeroG")
    for lvl in (16.0, 32.0, Hc):
        for k in range(ncol):
            a0_ = 2 * math.pi * k / ncol
            a1_ = 2 * math.pi * (k + 1) / ncol
            mid = (a0_ + a1_) / 2
            # the entrance: no low bar across the gap that faces the plaza
            if lvl == 16.0 and abs(math.atan2(math.sin(mid - entry), math.cos(mid - entry))) < math.pi / ncol + 0.01:
                continue
            p0 = F.at(ac + R * math.cos(a0_), bc + R * math.sin(a0_), lvl)
            p1 = F.at(ac + R * math.cos(a1_), bc + R * math.sin(a1_), lvl)
            P.add(box_between("Bar", p0, p1, 1.4, 1.4, Y, L["accent"] if lvl == Hc else L["trim"], "Neon" if lvl == Hc else "Metal", over=0.5, top=False, sh=0), "ZeroG")
    # the roof: 8 ribs arching from the top ring to a crown
    for k in range(8):
        ang = 2 * math.pi * k / 8
        prev = None
        for j in range(5):
            t = j / 4
            rr = R * math.cos(t * math.pi / 2)
            hh = Hc + 30 * math.sin(t * math.pi / 2)
            pnt = F.at(ac + rr * math.cos(ang), bc + rr * math.sin(ang), hh)
            if prev:
                P.add(box_between("Rib", prev, pnt, 1.6, 1.6, Y, L["trim"], "Metal", over=0.6, top=False, sh=0), "ZeroG")
            prev = pnt
    zone(P, "ZeroGAir", F.at(ac, bc, 1.0 + (Hc + 24) / 2), F.dirw(0, 1), (2 * R - 2, Hc + 24, 2 * R - 2), ["RaceFloat"], {"Lift": 25, "Activity": P.id})
    orbs = []
    rng = [(-40, -20, 8), (35, -35, 18), (50, 20, 30), (0, 45, 42), (-50, 30, 24), (-25, -50, 36), (20, 5, 54), (-5, -5, 14)]
    for (da, db, h) in rng:
        q = F.at(ac + da, bc + db, h)
        orbs.append([round(q[0], 2), round(q[1], 2), round(q[2], 2)])
    P.row.update({"orbs": orbs, "orbR": 10, "gate": {"box": cfr(F.at(ac, bc - R, 6), F.dirw(0, 1)), "size": [30, 20, 8]},
                  "zone": {"box": cfr(F.at(ac, bc, (Hc + 24) / 2), F.dirw(0, 1)), "size": [2 * R + 10, Hc + 40, 2 * R + 10]},
                  "maxTime": 90, "start": cfr(F.at(ac, bc - R, 0), F.dirw(0, 1))})
    # the path from the plaza to the entrance
    ground_box(P, "DomePath", ac - 14, ac + 14, spec["path_b0"], bc - R, -0.04, L["deck"], "Concrete", "Paving")
    P.print_rect("domepath", ac - 14, ac + 14, spec["path_b0"], bc - R)
    lamp(P, ac + 22, bc - R - 6, (-1, 0))
    # ACTIVITIES 2 2026-11-23 (contract G2b): the START pad (stop on it = armed for this place): beside the dome
    # path's first stretch (the side away from the campus lamp)
    start_pad(P, ac - 14 - 11, spec["path_b0"] + 11)


def make_holo(P, spec):
    # a road in the air that only shows round the cars on it (every client reveals the panels near any car: Holo tag);
    # solid for the server and every car all the time; a net of gentle air under it (a car that falls off floats down)
    F, L = P.F, P.L
    sp = spec["line"]
    pts, arcs = centreline(sp, step=9.0)
    Ltot = arcs[-1]
    st = []
    for i, (a, b, th) in enumerate(pts):
        s = arcs[i]
        h = keyed(sp["height"], s, Ltot, closed=False)
        bank = math.radians(keyed(sp.get("bank", []), s, Ltot, closed=False))
        fwd = F.dirw(math.cos(th), math.sin(th))
        r0 = cross(fwd, Y)
        r = unit(add(mul(r0, math.cos(bank)), mul(Y, math.sin(bank))))
        st.append((F.at(a, b, h), r, 13.0, h, s, fwd))
    recs = []
    for i in range(len(st) - 1):
        c0, r0, w0 = st[i][0], st[i][1], st[i][2]
        c1, r1, w1 = st[i + 1][0], st[i + 1][1], st[i + 1][2]
        q = quad("Holo", sub(c0, mul(r0, w0)), add(c0, mul(r0, w0)), add(c1, mul(r1, w1)), sub(c1, mul(r1, w1)), 1.0,
                 L["accent"], "Glass", tags=["HoloTrack"], t=1, sh=0, at={"HoloS": round(st[i][4], 1), "Activity": P.id})
        recs += q
        # its edges: two thin lit lines, revealed with it
        for s_ in (-1, 1):
            e0 = add(c0, mul(r0, s_ * (w0 - 0.4)))
            e1 = add(c1, mul(r1, s_ * (w1 - 0.4)))
            recs += [box_between("HoloEdge", add(e0, (0, 0.06, 0)), add(e1, (0, 0.06, 0)), 0.8, 0.12, Y, (255, 255, 255), "Neon",
                                 tags=["HoloTrack"], t=1, cc=0, q=0, sh=0, at={"HoloS": round(st[i][4], 1), "Activity": P.id})]
    P.add(recs, "Holo")
    # the start: a solid pad at the foot (visible), the end: the road comes down onto a visible pad
    for (idx, nm) in ((0, "HoloStart"), (len(st) - 1, "HoloEnd")):
        c = st[idx][0]
        a, b, _ = pts[idx]
        ground_box(P, nm, a - 16, a + 16, b - 16, b + 16, -0.04, L["deck"], "Concrete", "Paving")
    # the net of gentle air under the raised stretches
    for i in range(0, len(st) - 1, 10):
        j = min(i + 10, len(st) - 1)
        h = min(st[i][3], st[j][3])
        if h < 10:
            continue
        mid = mul(add(st[i][0], st[j][0]), 0.5)
        L2 = math.hypot(st[j][0][0] - st[i][0][0], st[j][0][2] - st[i][0][2]) + 30
        zone(P, "HoloNet", (mid[0], F.y0 + 3 + (h - 8) / 2, mid[2]), st[i][5], (60, h - 8, L2), ["RaceFloat"], {"Lift": 22, "Activity": P.id})
    for i in range(0, len(st) - 1, 2):
        c0, r0 = st[i][0], st[i][1]
        c1, r1 = st[min(i + 2, len(st) - 1)][0], st[min(i + 2, len(st) - 1)][1]
        P.print_world("holo", [(q[0], q[2]) for q in (sub(c0, mul(r0, 14)), add(c0, mul(r0, 14)), add(c1, mul(r1, 14)), sub(c1, mul(r1, 14)))])
    under = 0
    for i in range(len(st)):
        for j in range(len(st)):
            if abs(i - j) > 6 and math.hypot(st[i][0][0] - st[j][0][0], st[i][0][2] - st[j][0][2]) < 26 and st[i][3] - st[j][3] > 8:
                under += 1
    def gate(idx, name):
        c, r, w, h, s, fwd = st[idx]
        return {"box": cfr(c, fwd), "size": [34, 40, 10], "name": name}
    n = len(st)
    cps = [gate(int(n * 0.3), "CP1"), gate(int(n * 0.55), "CP2"), gate(int(n * 0.8), "CP3"), gate(n - 2, "Finish")]
    P.row.update({"cps": cps, "startGate": gate(1, "Start"), "laps": 1, "closed": False, "length": round(Ltot, 1), "holo": True,
                  "route": [[round(v, 1) for v in s[0]] for s in st[::2]], "routeHalf": 30, "start": gate(1, "Start")["box"],
                  "maxTime": round(Ltot / 30 + 20), "reveal": {"ahead": 110, "behind": 40}})
    P.notes.append("holo run: %.0f studs, %d panels, highest %.0f, %d crossing samples" % (Ltot, len(recs), max(s_[3] for s_ in st), under))
    P.track_stations = st  # (centre, right, half width, height, ...): the strands check reads 0, 2, 3
    lamp(P, pts[0][0] - 20, pts[0][1], (1, 0))
    # ACTIVITIES 2 2026-11-23 (contract G2b): the START pad (stop on it = armed for this place): against the
    # visible start slab's near edge (the campus side)
    start_pad(P, pts[0][0], pts[0][1] - 16 - 11)


def make_skyclimb(P, world, spec):
    # the sky road's climb from its foot on the beach to Cloud Nine's north notch: a sprint on a road that stands (no AI
    # traffic on it); a start arch on the beach, a finish arch on the rock beside the notch, checkpoints between (counted,
    # marked on the client: nothing stands on the raised road)
    L = P.L
    sky = {ch["name"]: ch for ch in world.w["regions"]["sky"]["chains"]}
    line = []
    for nm in ("SkyRoadStub0", "SkyRoad", "SkyTurnLow", "SkyTurnHigh", "SkyRoadStub1"):
        for p in sky[nm]["pts"]:
            if not line or math.dist(line[-1], p) > 0.5:
                line.append(tuple(p))
    arcs = [0.0]
    for i in range(1, len(line)):
        arcs.append(arcs[-1] + math.dist(line[i], line[i - 1]))
    Ltot = arcs[-1]
    def at_s(s):
        for i in range(1, len(line)):
            if arcs[i] >= s:
                t = (s - arcs[i - 1]) / max(1e-6, arcs[i] - arcs[i - 1])
                p = lerp(line[i - 1], line[i], t)
                d = unit(sub(line[i], line[i - 1]))
                return p, d
        return line[-1], unit(sub(line[-1], line[-2]))
    def arch_at(s, name, finish=False):
        p, d = at_s(s)
        dl = unit((d[0], 0.0, d[2]))
        lv = cross(dl, Y)
        top = []
        for side in (-1, 1):
            foot = add(p, mul(lv, side * 38))
            gy = foot[1] - 0.6 if foot[1] > 100 else world.ground(foot[0], foot[2])
            hgt = (p[1] + 0.4 + 22) - (gy - 1.0)
            P.add(box("Pylon", (foot[0], gy - 1.0 + hgt / 2, foot[2]), (lv, Y, cross(lv, Y)), (3.0, hgt, 3.0), L["dark"], "Metal"), "Gates")
            top.append((foot[0], p[1] + 0.4 + 22, foot[2]))
        P.add(box_between("Beam", top[0], top[1], 2.6, 3.0, Y, L["trim"], "Metal", over=1.5), "Gates")
        P.add(box_between("GateLight", add(top[0], (0, -3.1, 0)), add(top[1], (0, -3.1, 0)), 1.0, 0.3, Y, L["accent"], "Neon", over=-1.5, sh=0), "Gates")
        return {"box": cfr((p[0], p[1] + 0.4, p[2]), d), "size": [76, 50, 12], "name": name}
    # ACTIVITIES 2 2026-11-23 (contract G2b): THE START PAD AT THE ROAD'S FOOT. The road up is a highway with a barrier on
    # both edges and no shoulder, so the pad stands in a LAY-BY on the west side (a car bound for the city is on that side):
    # a paved slab from the deck's edge out over the sand, the pad on it, and the one barrier piece along it taken out (the
    # builder keeps it for "undo"). Measured in the place (fixes/dump_junctions.json, 2026-11-23): the stub's first leg runs
    # from the Coast highway (C133) 115 studs to its bend; the exit lane from the Coast joins the road's west lanes over its
    # first 82 studs; the west barrier's piece from 83.2 to 115.2 along the leg (32 long, 2 thick, its middle 34.06 from the
    # road's line) is the one beside the lay-by. The arch contract G2 built stands 70 along: scenery now (before the pad);
    # the run's own start gate (a counting plane, nothing built) lies 140 along, past the lay-by.
    arch_s = spec.get("s0", 70.0)
    start = arch_at(arch_s, "Start")
    s0 = spec.get("gate_s", 140.0)
    lay0, lay1, lay_out = 85.0, 113.5, 26.0
    c0, d0 = at_s((lay0 + lay1) / 2)
    d0 = unit((d0[0], 0.0, d0[2]))
    out_w = cross(d0, Y)  # (to the right of a car going up: west)
    deck_top = c0[1] + 0.4
    half_road = 33.0
    mid = add(c0, mul(out_w, half_road + lay_out / 2))
    start_pad_at(P, (mid[0], deck_top - 0.04, mid[2]), d0, out_w, (lay1 - lay0) / 2, lay_out / 2, d0, world.ground, mat="Asphalt")
    P.parts[-4]["n"] = "LayBy"  # (the slab: StartBase by another name, so the picture and the report can tell it)
    gap_c = add(c0, mul(out_w, half_road + 1.06))
    P.cuts.append({"c": [round(gap_c[0], 2), round(deck_top + 2.6, 2), round(gap_c[2], 2)], "x": [round(c, 5) for c in out_w], "y": [0, 1, 0],
                   "s": [3.2, 4.4, 27.5], "what": "the road's west barrier beside the lay-by", "under": ["Roads"]})
    start = {"box": cfr(add(at_s(s0)[0], (0.0, 0.4, 0.0)), at_s(s0)[1]), "size": [76, 50, 12], "name": "Start"}
    cps = []
    for k, frac in enumerate((0.25, 0.45, 0.62, 0.78, 0.9)):
        p, d = at_s(s0 + (Ltot - s0) * frac)
        cps.append({"box": cfr((p[0], p[1] + 0.4, p[2]), d), "size": [76, 50, 12], "name": "CP%d" % (k + 1)})
    fin = arch_at(Ltot - 60, "Finish", True)
    cps.append(fin)
    P.row.update({"cps": cps, "startGate": start, "laps": 1, "closed": False, "length": round(Ltot - 60 - s0, 1),
                  "route": [[round(v, 1) for v in at_s(s)[0]] for s in range(int(s0), int(Ltot - 59), 40)], "routeHalf": 50,
                  "start": start["box"], "maxTime": 150})
    # the board on the rock beside the notch's road, facing the arriving car
    fp, fd = at_s(Ltot - 40)
    side = cross(unit((fd[0], 0.0, fd[2])), Y)
    bpos = add(fp, mul(side, 52))
    sign_board(P, "Board", (bpos[0], fp[1] + 0.4, bpos[2]), mul(fd, -1.0), 18, 10, P.name, L["dark"], board=True)
    P.notes.append("sky climb: %.0f studs from the start arch to the finish, %d checkpoints" % (Ltot - 60 - s0, len(cps) - 1))
    P.prints.append(("startArch", [(start["box"]["p"][0] - 40, start["box"]["p"][2] - 6), (start["box"]["p"][0] + 40, start["box"]["p"][2] - 6),
                                   (start["box"]["p"][0] + 40, start["box"]["p"][2] + 6), (start["box"]["p"][0] - 40, start["box"]["p"][2] + 6)]))
    return line
