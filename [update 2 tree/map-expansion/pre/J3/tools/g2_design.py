# Contract G2: THE DESIGN of the things to do (offline). Every place: its road, the point it is near, its side, its kind's
# numbers. Run: python -I tools/g2_design.py [--write]
#   prints each place's checks (its footprint against everything standing: tools/g2_conflicts.py; parts, lights; notes)
#   --write: tools/g2_data/parts.json (the builder's parts), tools/g2_data/design.json (the plan picture's data) and the
#            DATA block of the staged Shared/Activities (fixes/stage_activities2/src/Shared/Activities.lua)
# ACTIVITIES 2 2026-11-23 (contract G2b): every place carries its START pad (row.pad; g2_kit.start_pad), the updrafts their
# column's numbers and BOOST rings (g2_kinds.UPDRAFT, updraft_fly), the sky climb its lay-by. What contract G2 built is
# laid exactly as before (every G2 part record unchanged: checked against pre/G2b/tools/g2_data/parts.json below); every new
# record carries nw = 1, which 77_activities.lua "patch" lays on the places that stand.
import sys, os, math, json
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from g2_conflicts import Conflicts
from g2_frame import Frame
from g2_kit import Place, apron, ground_box, sign_board, lamp, axes_frame, pad_overlaps, RIDE
from g2_kinds import make_pad, make_updraft, cfr, updraft_fly
from g2_track import make_track
from g2_more import make_golf, make_bowl, make_magroll, make_zerog, make_holo, make_skyclimb
from g2_cannon import make_cannon
from g2_geom import box, Y, mul, add, cross, unit, sub, dot

HERE = os.path.dirname(os.path.abspath(__file__))
MX = os.path.dirname(HERE)
K = Conflicts()
W = K.w

LABS_F = ("LighthouseRoad", (12200, -1900), 1)


def figure8(R, C, bc):
    phi = math.degrees(math.asin(R / C))
    straight = 2 * math.sqrt(C * C - R * R)
    return {"start": (-C, bc - R, 0), "segs": [("arc", R, phi), ("line", straight), ("arc", R, -(180 + 2 * phi)), ("line", straight), ("arc", R, 180 + 2 * phi - phi)]}


def mudlark_spec():
    R, C, bc = 85.0, 150.0, 175.0
    s = figure8(R, C, bc)
    a1 = math.radians(math.degrees(math.asin(R / C))) * R
    st = 2 * math.sqrt(C * C - R * R)
    l1s, l1e = a1, a1 + st
    a2 = math.radians(180 + 2 * math.degrees(math.asin(R / C))) * R
    l2s, l2e = l1e + a2, l1e + a2 + st
    mid = (l1s + l1e) / 2
    s.update({
        "width": 28, "dirt": True, "mat": "Ground",
        "height": [(l1s - 30, 0.0), (mid, 12.0), (l1e + 30, 0.0)],
        "bank": [(0, 6), (l1s - 20, 6), (l1s + 10, 0), (l1e - 10, 0), (l1e + 25, -6), (l2s - 25, -6), (l2s + 10, 0), (l2e - 10, 0), (l2e + 25, 6)],
        "checkpoints": [l1e + 20, (l1e + l2s) / 2, l2e + 20],
        "apron": (-22, 22, 40), "paddock": (-60, 60, 40, 66), "garage": (95, 22, 0, -1), "board": (-60, 50), "look": "town", "seed": 11,
        "startpad": (60 + 11, 53, 0, 1),
        "lamps": [(-110, 52, 1, 0), (110, 52, -1, 0), (0, 290, 0, -1)],
        "tyres": [(-C - R - 22, bc - 30), (-C - R - 22, bc), (-C - R - 22, bc + 30), (C + R + 22, bc - 30), (C + R + 22, bc), (C + R + 22, bc + 30),
                  (-C, bc + R + 22), (C, bc + R + 22), (-C - 40, bc + R + 14), (C + 40, bc + R + 14)],
    })
    return s


def dockside_spec():
    r = 55.0
    s = {"start": (-150, 70, 0), "segs": [("line", 300), ("arc", r, 90), ("line", 120), ("arc", r, 90), ("line", 300), ("arc", r, 90), ("line", 120), ("arc", r, 90)]}
    L1 = 300 + math.pi * r / 2 + 120 + math.pi * r / 2  # the far straight starts here
    s.update({
        "width": 30, "mat": "Asphalt",
        "height": [(L1 + 50, 0.0), (L1 + 95, 6.5), (L1 + 140, 6.5), (L1 + 185, 0.0), (300 + 60, 0.0), (300 + 86 + 60, 4.0), (300 + 86 + 110, 0.0)],
        "bank": [],
        "checkpoints": [300 + 86 + 60, L1 + 150, L1 + 300 + 86 + 60],
        "apron": (-22, 22, 40), "paddock": (-70, 50, 40, 52), "garage": (95, 22, 0, -1), "board": (-60, 46), "look": "harbor", "seed": 23,
        "startpad": (50 + 11, 41, 0, 1),
        "lamps": [(-200, 40, 1, 0), (200, 40, -1, 0), (0, 320, 0, -1)],
        "tyres": [(225, 95), (225, 245), (-225, 95), (-225, 245), (160, 318), (-160, 318)],
    })
    return s


def frostbite_spec():
    s = {"start": (-110, 250, 0), "segs": [("line", 100), ("arc", 55, 360), ("line", 160), ("arc", 70, -180), ("line", 260), ("arc", 70, -180)]}
    hel0, hel1 = 100.0, 100.0 + 2 * math.pi * 55
    top1 = hel1 + 160
    d1 = top1 + math.pi * 70
    s.update({
        "width": 28, "mat": "Snow", "dirt": True,
        "height": [(hel0, 0.0), (hel1, 22.0), (top1, 22.0), (d1, 6.0), (d1 + 90, 2.0), (d1 + 140, 5.5), (d1 + 200, 0.0)],
        "bank": [(hel0 + 20, 0), (hel0 + 50, 10), (hel1 - 30, 10), (hel1, 0), (top1 + 10, 0), (top1 + 40, -8), (d1 - 30, -8), (d1, 0), (d1 + 260, 0), (d1 + 290, -6)],
        "checkpoints": [hel1 + 40, d1 + 40, d1 + 260 + 60],
        "apron": (-22, 22, 40), "paddock": (-70, 70, 40, 70), "garage": (-150, 25, 0, -1), "board": (60, 50), "look": "alpine", "seed": 41,
        "startpad": (-70 - 11, 55, 0, 1),
        "lamps": [(-60, 60, 1, 0), (120, 60, -1, 0), (40, 360, 0, -1)],
        "tyres": [(260, 250 - 70 - 20), (260, 250 - 70 + 20), (-200, 180), (-200, 130), (200, 110)],
    })
    return s


def holo_line():
    return {"start": (180, 200, 0), "segs": [("line", 120), ("arc", 60, 270), ("line", 120), ("arc", 80, 180), ("line", 200), ("arc", 60, -180), ("line", 160), ("arc", 50, -90), ("line", 60)],
            "height": [(0, 0.0), (120, 14.0), (120 + 282.7, 34.0), (402.7 + 120, 30.0), (522.7 + 251.3, 22.0), (774 + 200, 30.0), (974 + 188.5, 24.0), (1162.5 + 160, 6.0), (1322.5 + 78.5, 0.0)],
            "bank": [(130, 0), (160, 8), (380, 8), (402, 0), (530, 0), (560, 8), (750, 8), (774, 0), (980, 0), (1000, -8), (1150, -8), (1162, 0)]}


def build_all():
    places = []

    def P(pid, kind, name, land, frame, look=None):
        F = Frame(W, frame[0], frame[1], frame[2], pid)
        pl = Place(pid, kind, name, land, F, look)
        places.append(pl)
        return pl

    # ---- ROADSTER LABS (main, south of Halo City): the campus and its four machines
    c = P("LABS", "campus", "ROADSTER LABS", "main", LABS_F, "labs")
    apron(c, -24, 24, 40, c.L["deck"])
    ground_box(c, "Plaza", -140, 140, 40, 150, -0.04, c.L["deck"], "Concrete", "Paving")
    c.print_rect("plaza", -140, 140, 40, 150)
    ground_box(c, "Connector", -335, -140, 70, 112, -0.04, c.L["deck"], "Concrete", "Paving")
    c.print_rect("connector", -335, -140, 70, 112)
    c.kits.append({"name": "LabsHQ", "at": list(c.F.at(0, 190, -0.04)), "front": list(c.F.dirw(0, -1)), "w": 45, "d": 30, "storeys": 3,
                   "style": "D", "look": "sky", "roof": "terrace", "doors": 2, "garage": False, "seed": 77})
    c.print_rect("hq", -24, 24, 173, 207)
    sign_board(c, "LabsSign", c.F.at(-50, 22, 0), c.F.dirw(0, -1), 40, 9, "ROADSTER LABS", c.L["dark"], text_color=(120, 240, 255))
    lamp(c, -120, 155, (1, 0))
    lamp(c, 120, 155, (-1, 0))
    c.row = None  # the campus is no activity of its own

    m = P("LABS_MAGROLL", "trial", "MAG ROLL", "main", LABS_F, "labs")
    make_magroll(m, {"a": -320, "b0": 130})
    z = P("LABS_ZEROG", "orbs", "ZERO-G", "main", LABS_F, "labs")
    make_zerog(z, {"a": -150, "b": 390, "path_b0": 150})
    k = P("LABS_CANNON", "pad", "RAIL CANNON", "main", LABS_F, "labs")
    make_cannon(k, {"a": 90, "rail0": 160, "bpad": 380, "V": 64, "U": 92, "H": 30})
    h = P("LABS_HOLO", "trial", "HOLO RUN", "main", LABS_F, "labs")
    make_holo(h, {"line": holo_line()})

    # ---- racetracks
    t = P("TT_MUDLARK", "trial", "MUDLARK", "main", ("HeathRoad", (-4752, -1843), 1))
    make_track(t, mudlark_spec())
    t = P("TT_DOCKSIDE", "trial", "DOCKSIDE", "west", ("HarbourLoop", (-12059, -4150), -1))
    make_track(t, dockside_spec())
    t = P("TT_FROSTBITE", "trial", "FROSTBITE", "east", ("PassRoad", (16729, 3533), 1))
    make_track(t, frostbite_spec())
    sky = Place("TT_SKYCLIMB", "trial", "SKY CLIMB", "sky", Frame(W, "PalmLoop", (1650, 6029), 1), "sky")
    places.append(sky)
    make_skyclimb(sky, W, {})

    # ---- car golf, car bowling
    g = P("GOLF_UPLAND", "golf", "CAR GOLF", "main", ("UplandRoad", (6389, -6129), 1))
    make_golf(g, {"look": "town"})
    b = P("BOWL_ICE", "bowl", "ICE LANES", "east", ("EastLink", (19900, -327), 1))
    make_bowl(b, {"look": "alpine"})

    # ---- jump pads
    pads = [
        ("PAD_ROADJUMP", "ROAD JUMP", "main", ("HeathRoad", (-3067, -3500), -1), {"variant": "road", "V": 100, "U": 55, "T": 0.3, "bpad": 70, "dir": -1, "access_a": 60, "turn_b": 210, "H": 0.0}),
        ("PAD_MESA", "MESA HOP", "main", ("OrchardRoad", (2880, -4036), 1), {"variant": "deck", "V": 90, "U": 82, "bpad": 70, "H": 22.0, "mat": "Sandstone"}),
        ("PAD_FARMDARTS", "FARM DARTS", "main", ("MillRoad", (5579, -1321), 1), {"variant": "darts", "V": 70, "U": 56, "bpad": 60, "H": 0.0}),
        ("PAD_SEADARTS", "SEA DARTS", "main", ("CapeRoad", (13303, -6690), 1), {"variant": "sea", "V": 70, "U": 55, "bpad": 110, "H": -1.8}),
        ("PAD_RINGTOSS", "RING TOSS", "west", ("HarbourLoop", (-16671, 217), -1), {"variant": "ring", "V": 90, "U": 74, "bpad": 70, "H": 12.0}),
        ("PAD_SALTHOP", "SALT HOP", "west", ("SaltPanLane", (-11174, 1497), -1), {"variant": "deck", "V": 85, "U": 76, "bpad": 70, "H": 14.0}),
        ("PAD_FROSTDARTS", "FROST DARTS", "east", ("PassRoad", (22377, 805), -1), {"variant": "darts", "V": 70, "U": 56, "bpad": 60, "H": 0.0}),
        ("PAD_RIDGEHOP", "RIDGE HOP", "east", ("PassRoad", (21884, -1963), -1), {"variant": "deck", "V": 90, "U": 81, "bpad": 70, "H": 20.0, "mat": "Slate"}),
        ("PAD_DUNEHOP", "DUNE HOP", "south", ("ReefLoop", (11473, 5232), 1), {"variant": "deck", "V": 85, "U": 74, "bpad": 70, "H": 12.0, "mat": "Sandstone"}),
        ("PAD_LAGOON", "LAGOON DARTS", "south", ("PalmLoop", (1650, 6029), -1), {"variant": "sea", "V": 70, "U": 55, "bpad": 175, "H": -1.8}),
    ]
    for pid, name, land, fr, spec in pads:
        p = P(pid, "pad", name, land, fr)
        make_pad(p, spec)

    # ---- updrafts
    ups = [
        ("UP_DUSTDEVIL", "DUST DEVIL", "main", ("SaltLoop", (-4634, 665), -1), {"H": 110, "bfan": 80, "glide": (0.0, 1.0)}),
        ("UP_WINDFALL", "WINDFALL", "main", ("OrchardRoad", (7041, -3335), 1), {"H": 110, "bfan": 80, "glide": (0.0, 1.0)}),
        ("UP_GULLLIFT", "GULL LIFT", "west", ("HarbourLoop", (-16263, -4457), -1), {"H": 100, "bfan": 80, "glide": (0.0, 1.0)}),
        ("UP_SNOWSPOUT", "SNOW SPOUT", "east", ("PassRoad", (19307, -2712), -1), {"H": 110, "bfan": 80, "glide": (1.0, 0.12)}),
        ("UP_WATERSPOUT", "WATERSPOUT", "south", ("ReefLoop", (12907, 5438), 1), {"H": 100, "bfan": 80, "glide": (0.0, 1.0)}),
    ]
    for pid, name, land, fr, spec in ups:
        p = P(pid, "updraft", name, land, fr)
        make_updraft(p, spec)
    return places


def check_place(pl, all_places):
    # the footprint's points against everything standing (the place's own road met only by its apron)
    whys = {}
    own = (pl.F.road,)
    for name, poly in pl.prints:
        # sample the polygon's edges and inside
        xs = [q[0] for q in poly]
        zs = [q[1] for q in poly]
        n = len(poly)
        samples = list(poly)
        for i in range(n):
            a, b = poly[i], poly[(i + 1) % n]
            L = math.hypot(b[0] - a[0], b[1] - a[1])
            for k in range(1, int(L // 8) + 1):
                t = k * 8 / L
                samples.append((a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t))
        cx, cz = sum(xs) / n, sum(zs) / n
        for q in list(samples):
            samples.append(((q[0] + cx) / 2, (q[1] + cz) / 2))
        samples.append((cx, cz))
        for (x, z) in samples:
            # the apron and the paving that meets the road are allowed on their own road; everything else keeps 10 off it
            if name in ("apron",):
                continue
            shore = 0 if (pl.kind == "pad" and pl.row and pl.row.get("sub") == "sea") or name in ("target",) else 15
            if pl.id == "TT_SKYCLIMB":
                continue
            why = K.point(x, z, deck_margin=10, own_roads=own, own_margin=4, shore=shore)
            if why and name == "target" and why == "shore":
                why = None
            if why:
                whys[(name, why)] = whys.get((name, why), 0) + 1
    # other places of this design: no two footprints within 30 (but the campus and its machines share one frame)
    near = []
    # (G2b) the START pad: every place with a row has one; its slab stands in nothing of the place (an edge shared with
    # the paving it adjoins is no overlap), in no air zone at a car's height, and off every deck (its own road's by 4)
    if pl.row:
        if "pad" not in pl.row:
            whys[("startpad", "none")] = 1
        else:
            for nm in pad_overlaps(pl):
                whys[("startpad", "stands in " + nm)] = whys.get(("startpad", "stands in " + nm), 0) + 1
            pc = pl.row["pad"]["p"]
            car = (pc[0], pc[1] + RIDE, pc[2])
            for r in pl.parts:
                if r.get("t") == 1 and r.get("tags") and not r.get("nw"):
                    ax = (r["x"], r["y"], cross(r["x"], r["y"]))
                    rel = sub(car, r["p"])
                    if all(abs(dot(rel, a)) <= h / 2 + 4 for a, h in zip(ax, r["s"])):
                        whys[("startpad", "in the zone " + r["n"])] = 1
    # (G2b) the gentle air past an updraft's landing deck: no road's deck under it (a car on a road must never drive
    # through floating air; the zone begins 8 over the place's own road level)
    ge = getattr(pl, "glide_end", None)
    if ge:
        mid, look, length = ge
        right = cross(look, Y)
        for i in range(-8, 9):
            for j in (-1, 0, 1):
                x = mid[0] + look[0] * length * i / 16 + right[0] * 45 * j
                z = mid[2] + look[2] * length * i / 16 + right[2] * 45 * j
                seg = K.near_deck(x, z, 6)
                if seg:
                    whys[("glideend", "over the deck " + seg[6])] = whys.get(("glideend", "over the deck " + seg[6]), 0) + 1
    return whys


SURFACES = ("LaunchPlate", "Lane", "RunUp", "TurnPad", "Apron", "Rim", "Arrow", "LandDeck", "FarPaving", "Mark", "Lip", "Kerb",
            "Target", "TargetBase", "Raft", "Pontoon", "Tower", "TowerBand", "Chute", "Rail", "MagRail", "RailGlow", "RampDown")


def reach(pl):
    # every entry speed flown from the plate (tools/g2_reach.py); the landing must hold the car (2+ inside its edge) with
    # room to stop, nothing of the place in the way, never down on the ground short of it
    import g2_reach as GR
    row = pl.row
    if not row or "launch" not in row:
        return []
    arrow = tuple(row["launch"]["box"]["l"])
    pc = tuple(row["start"]["p"])
    V, U, T = row["V"], row["U"], row["T"]
    solids = []
    for r in pl.parts:
        if r.get("cc") == 0 or r["n"] in SURFACES or r.get("g") in ("Zones", "Props"):
            continue
        c, ax, h = GR.obb(r)
        solids.append((tuple(c), ax, h, r["n"]))
    for ring in pl.rings:
        for r in ring["parts"]:
            if r.get("cc") == 0:
                continue  # (G2b: a boost ring's invisible zone)
            c, ax, h = GR.obb(r)
            solids.append((tuple(c), ax, h, "ring"))
    F = pl.F
    if row.get("sub") == "road":
        # a car on the road under the arc: the road's deck and a car's height over it
        c = F.at(0, -14, 2.3)
        solids.append((c, (F.u, Y, cross(F.u, Y)), (40, 2.3, 14), "a car on the road"))
    fwd = unit((arrow[0], 0.0, arrow[2]))
    if "target" in row:
        tc = tuple(row["target"]["c"])
        R0 = row["target"]["R"]

        def land_ok(pos, bottom):
            d = math.hypot(pos[0] - tc[0], pos[2] - tc[2])
            if d <= R0 - 2 and bottom <= tc[1] + 0.3:
                return "target"
            return None
        far = None
    else:
        lb = row["land"]["box"]
        lc = tuple(lb["p"])
        ls = row["land"]["size"]
        look = unit(tuple(lb["l"]))
        right = cross(look, Y)
        top = lc[1] - 5

        def land_ok(pos, bottom):
            rel = sub(pos, lc)
            if abs(dot(rel, right)) <= ls[0] / 2 - 2 and abs(dot(rel, look)) <= ls[2] / 2 - 2 and bottom <= top + 0.3:
                return "deck"
            return None
    res = []
    for v_in in GR.ENTRY:
        o = GR.fly(W, arrow, pc, V, U, T, v_in, solids, land_ok)
        if "touch" in o and o["touch"][3]:
            pos, vel, t, what = o["touch"]
            sp = math.hypot(vel[0], vel[2])
            stop = sp * sp / (2 * GR.BRAKE)
            if "target" in row:
                end = add(pos, mul(fwd, stop))
                d = math.hypot(end[0] - tc[0], end[2] - tc[2])
                score = 0
                for rr, pts_ in zip(row["target"]["r"], row["target"]["pts"]):
                    if d <= rr:
                        score = pts_
                res.append((v_in, True, "lands on the target %.0f from its middle at %.0f / %.0f down; braking at once stops %.0f from it (%d points)" % (
                    math.hypot(pos[0] - tc[0], pos[2] - tc[2]), sp, -vel[1], d, score)))
            else:
                rel = sub(pos, lc)
                room = ls[2] / 2 - dot(rel, look) - GR.HL - stop
                ok = room >= 0 or row.get("sub") in ("deck", "ring")  # a deck's far end is its ramp down
                res.append((v_in, ok, "lands %.0f into the landing at %.0f / %.0f down, %s" % (
                    dot(rel, look) + ls[2] / 2, sp, -vel[1], "room to stop %.0f" % room if room >= 0 else "rolls on down its ramp (%.0f past its top)" % -room)))
        else:
            res.append((v_in, False, o.get("why", "no landing")))
    return res


def strands(pl):
    # where one strand passes over another (tracks, the holo run): the least height between them in plan overlap
    st = getattr(pl, "track_stations", None)
    if not st:
        return None
    worst = None
    for i in range(len(st)):
        for j in range(len(st)):
            if abs(i - j) < 6:
                continue
            ci, cj = st[i][0], st[j][0]
            if math.hypot(ci[0] - cj[0], ci[2] - cj[2]) < st[i][2] + st[j][2] and ci[1] > cj[1]:
                gap = ci[1] - cj[1]
                if worst is None or gap < worst:
                    worst = gap
    return worst


def grades(pl):
    st = getattr(pl, "track_stations", None)
    if not st:
        return None
    g = 0.0
    for i in range(len(st) - 1):
        ds = math.hypot(st[i + 1][0][0] - st[i][0][0], st[i + 1][0][2] - st[i][0][2])
        if ds > 0.5:
            g = max(g, abs(st[i + 1][3] - st[i][3]) / ds)
    return g


def stats(places):
    total_parts, total_lights = 0, 0
    per = {}
    for pl in places:
        n = len(pl.parts) + sum(len(r["parts"]) for r in pl.rings) + sum(len(f["parts"]) for f in pl.fans) + 5 * len(pl.lamps)
        n += 60 * len(pl.kits)
        per[pl.id] = n
        total_parts += n
        total_lights += pl.lights
    return per, total_parts, total_lights


def densest(places):
    # the most parts and lights this design adds within 1,024 of any of its places' centres
    pts = []
    for pl in places:
        ws = []
        for r in pl.parts:
            ws.append((r["p"][0], r["p"][2]))
        for ring in pl.rings:
            for r in ring["parts"]:
                ws.append((r["p"][0], r["p"][2]))
        for f in pl.fans:
            for r in f["parts"]:
                ws.append((r["p"][0], r["p"][2]))
        for kt in pl.kits:
            ws += [(kt["at"][0], kt["at"][2])] * 60
        for lp in pl.lamps:
            ws += [(lp["at"][0], lp["at"][2])] * 5
        pts.append((pl, ws))
    best = (0, None, 0)
    for pl, ws in pts:
        if not ws:
            continue
        cx = sum(q[0] for q in ws) / len(ws)
        cz = sum(q[1] for q in ws) / len(ws)
        n, li = 0, 0
        for pl2, ws2 in pts:
            n += sum(1 for q in ws2 if math.hypot(q[0] - cx, q[1] - cz) <= 1024)
            li += sum(1 for lp in pl2.lamps if math.hypot(lp["at"][0] - cx, lp["at"][2] - cz) <= 1024)
        if n > best[0]:
            best = (n, (round(cx), round(cz)), li, pl.id)
    return best


JOINS = ("apron", "plaza", "connector", "domepath", "lane", "lanes", "paddock", "teeline")


def mutual(places):
    # no footprint of one place inside another's (paving that joins on purpose excepted): 6-stud samples of every
    # polygon tested against every other place's polygons
    from g2_geom import poly_area_contains
    out = []
    for i, a in enumerate(places):
        for b in places[i + 1:]:
            hits = 0
            for na, pa in a.prints:
                if na in JOINS:
                    continue
                xs = [q[0] for q in pa]
                zs = [q[1] for q in pa]
                for nb, pb in b.prints:
                    if nb in JOINS:
                        continue
                    if max(xs) < min(q[0] for q in pb) - 6 or min(xs) > max(q[0] for q in pb) + 6:
                        continue
                    if max(zs) < min(q[1] for q in pb) - 6 or min(zs) > max(q[1] for q in pb) + 6:
                        continue
                    for q in pa:
                        if poly_area_contains(pb, q[0], q[1]):
                            hits += 1
                    for q in pb:
                        if poly_area_contains(pa, q[0], q[1]):
                            hits += 1
            if hits:
                out.append((a.id, b.id, hits))
    return out


def updraft_sim(pl):
    # the rise in the column (FLOAT: 0.3 of the car's gravity, + Lift, never rising faster than MaxRise 30, eased in over
    # 0.2 s) from standing on the grille, and the sink in the glide's air: (seconds to the top ring, the sink's speed when
    # it comes down 100 studs in the gentle air)
    row = pl.row
    lift = 60.0
    t, y, vy, k = 0.0, 0.0, 0.0, 0.0
    dt = 1 / 120
    top = row["rings"][0]["c"][1] - row["fan"]["c"][1]
    while y < top and t < 30:
        k = min(1.0, k + dt / 0.2)
        up = 90 * 0.7 + lift
        if vy > 30:
            up = min(up, 90 * 0.7)
        vy += (up * k - 90) * dt
        y += vy * dt
        t += dt
    net = 90 - (90 * 0.7 + 20)
    return t, math.sqrt(2 * net * 100)


def same_as_built(places):
    # contract G2's parts as they stand (pre/G2b/tools/g2_data/parts.json): every record that is not new (nw) must be laid
    # exactly as before, in the same order (the patch never rebuilds); a ring's and a zone's ATTRIBUTES may differ (the
    # patch sets them), a ring's StuntRing tag goes
    path = os.path.join(MX, "pre", "G2b", "tools", "g2_data", "parts.json")
    if not os.path.exists(path):
        print("no pre/G2b/tools/g2_data/parts.json: the as-built comparison is skipped")
        return 0
    old = {p["id"]: p for p in json.load(open(path))["places"]}
    bad = 0
    n_same, n_attr, n_new = 0, 0, 0
    for pl in places:
        o = old.get(pl.id)
        if not o:
            print("NOT AS BUILT %s: a new place" % pl.id)
            bad += 1
            continue

        def strip(r):
            return {k: v for k, v in json.loads(json.dumps(r)).items() if k not in ("at", "nw")}
        mine = [r for r in pl.parts if not r.get("nw")]
        if len(mine) != len(o["parts"]):
            print("NOT AS BUILT %s: %d parts, %d stand" % (pl.id, len(mine), len(o["parts"])))
            bad += 1
        for a, b in zip(mine, o["parts"]):
            if strip(a) != strip(b):
                print("NOT AS BUILT %s: part %s differs" % (pl.id, a["n"]))
                bad += 1
                break
            n_same += 1
            if json.loads(json.dumps(a.get("at"))) != b.get("at"):
                n_attr += 1
        n_new += sum(1 for r in pl.parts if r.get("nw"))
        for ra, rb in zip(pl.rings, o["rings"]):
            pa = [strip(r) for r in ra["parts"] if not r.get("nw")]
            if ra["name"] != rb["name"] or ra["centre"] != rb["centre"] or pa != [strip(r) for r in rb["parts"]]:
                print("NOT AS BUILT %s: ring %s differs" % (pl.id, ra["name"]))
                bad += 1
            n_new += sum(1 for r in ra["parts"] if r.get("nw"))
        for key in ("fans", "lamps", "kits", "beams", "digs", "boostPads"):
            a = json.loads(json.dumps(getattr(pl, key) if key != "boostPads" else (pl.row or {}).get("boostPads", [])))
            if a != o[key]:
                print("NOT AS BUILT %s: %s differ" % (pl.id, key))
                bad += 1
        sa = [s for s in json.loads(json.dumps(pl.signs)) if not s.get("nw")]
        if sa != o["signs"]:
            print("NOT AS BUILT %s: signs differ" % pl.id)
            bad += 1
    print("as built: %d part records the same as contract G2 laid them (%d of them with changed attributes: the patch sets those), %d new records" % (n_same, n_attr, n_new))
    return bad


def outputs(places):
    data = os.path.join(HERE, "g2_data")
    os.makedirs(data, exist_ok=True)
    out = {"version": 1, "places": []}
    for pl in places:
        out["places"].append({
            "id": pl.id, "kind": pl.kind, "land": pl.land, "name": pl.name, "parts": pl.parts, "rings": pl.rings,
            "fans": pl.fans, "lamps": pl.lamps, "kits": pl.kits, "beams": pl.beams, "signs": pl.signs, "digs": pl.digs,
            "cuts": pl.cuts,
            "boostPads": (pl.row or {}).get("boostPads", []), "frame": {"o": list(pl.F.O), "u": list(pl.F.u), "n": list(pl.F.n), "road": pl.F.road},
            # the footprints (the builder clears groves' trees and rocks out of them, the check looks for anything else in them)
            # and an updraft's air effect (its fan's middle and the column's height)
            "prints": [{"name": nm, "pts": [[round(x, 2), round(z, 2)] for (x, z) in pts]} for (nm, pts) in pl.prints],
            "fx": (pl.row or {}).get("fanFx"),
        })
    with open(os.path.join(data, "parts.json"), "w") as f:
        json.dump(out, f, separators=(",", ":"))
    des = {"places": []}
    for pl in places:
        des["places"].append({"id": pl.id, "kind": pl.kind, "land": pl.land, "name": pl.name, "prints": pl.prints, "notes": pl.notes,
                              "o": list(pl.F.O), "u": list(pl.F.u), "n": list(pl.F.n), "road": pl.F.road, "row": pl.row,
                              "parts": [{"n": r["n"], "p": r["p"], "x": r["x"], "y": r["y"], "s": r["s"], "k": r["k"], "c": r["c"], "g": r.get("g")} for r in pl.parts],
                              "rings": [{"c": r["centre"], "l": r["look"], "r": r["radius"]} for r in pl.rings],
                              "kits": pl.kits, "lamps": pl.lamps})
    with open(os.path.join(data, "design.json"), "w") as f:
        json.dump(des, f, separators=(",", ":"))
    # the rows, as Lua, into the staged Shared/Activities between its DATA markers
    rows = [pl.row for pl in places if pl.row]
    lua = "Activities.Places = {\n" + "".join("\t" + lua_value(r, 1) + ",\n" for r in rows) + "}\n"
    path = os.path.join(MX, "fixes", "stage_activities2", "src", "Shared", "Activities.lua")
    with open(path, "r", newline="") as f:
        src = f.read()
    a = src.index("-- DATA BEGIN")
    a = src.index("\n", a) + 1
    b = src.index("-- DATA END")
    src = src[:a] + lua + src[b:]
    with open(path, "w", newline="\n") as f:
        f.write(src)
    return len(rows)


def lua_value(v, depth=0):
    if isinstance(v, bool):
        return "true" if v else "false"
    if isinstance(v, (int,)):
        return str(v)
    if isinstance(v, float):
        if v != v:
            return "0"
        r = round(v, 4)
        return str(int(r)) if r == int(r) else repr(r)
    if isinstance(v, str):
        return '"' + v.replace("\\", "\\\\").replace('"', '\\"') + '"'
    if isinstance(v, (list, tuple)):
        return "{ " + ", ".join(lua_value(x, depth + 1) for x in v) + " }"
    if isinstance(v, dict):
        items = []
        for k in sorted(v.keys(), key=lambda s: str(s)):
            val = v[k]
            if val is None:
                continue
            key = k if isinstance(k, str) and k.isidentifier() else "[" + lua_value(k) + "]"
            items.append("%s = %s" % (key, lua_value(val, depth + 1)))
        return "{ " + ", ".join(items) + " }"
    if v is None:
        return "nil"
    raise TypeError(type(v))


if __name__ == "__main__":
    places = build_all()
    bad = 0
    for pl in places:
        whys = check_place(pl, places)
        status = "CLEAR" if not whys else "BLOCKED " + ", ".join("%s:%s x%d" % (k[0], k[1], v) for k, v in sorted(whys.items(), key=lambda kv: -kv[1])[:6])
        if whys:
            bad += 1
        print("%-16s %-8s %-6s parts %4d lights %d  %s" % (pl.id, pl.kind, pl.land, len(pl.parts), pl.lights, status))
        for nt in pl.notes:
            print("      " + nt)
        for v_in, ok, txt in reach(pl):
            print("      reach from %3d studs/s: %s %s" % (v_in, "OK  " if ok else "FAIL", txt))
            if not ok:
                bad += 1
        sg = strands(pl)
        if sg is not None:
            print("      strands over each other: least height between them %.1f; steepest %.1f %%" % (sg, 100 * grades(pl)))
            if sg < 9.0:
                print("      FAIL: a strand passes under another with less than 9 between their tops")
                bad += 1
        if pl.kind == "updraft":
            t, vs = updraft_sim(pl)
            print("      before (contract G2's column, Lift 60 under the FLOAT's rise cap 30): the rise from the grille to the top ring %.1f s" % t)
            for v_in, bst in ((150.0, False), (200.0, False), (40.0, True)):
                o = updraft_fly(pl.updraft, v_in, -40.0, boost=bst)
                print("      driven in at %d%s: top ring %s, %d of 4 glide rings, down %s" % (v_in, " holding BOOST" if bst else "", "passed" if o["top"] else "missed",
                      sum(1 for r in o["rings"] if r[3]), ("%.0f out at %.0f along / %.0f down" % (o["land"][0], o["land"][1], -o["land"][2])) if o["land"] else "never"))
    mo = mutual(places)
    for a, b, n in mo:
        print("OVERLAP %s / %s: %d sample points" % (a, b, n))
        bad += 1
    bad += same_as_built(places)
    per, tp, tl = stats(places)
    print("parts (with rings, fans, lamps x5, kit buildings x60): %d, lights %d" % (tp, tl))
    print("densest 1,024 circle of this design:", densest(places))
    print("problems:", bad)
    if "--write" in sys.argv:
        n = outputs(places)
        print("written: tools/g2_data/parts.json, design.json, %d rows into the staged Shared/Activities" % n)
