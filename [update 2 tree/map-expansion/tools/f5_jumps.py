# f5_jumps.py (F5, 2026-11-24): every jump piece of the new land judged by numbers from the place's dump
# (stage_readback\F5_stunts*.lua) and the game's own rules (f5_geom: gravity 90, wreck 60, FLOAT, LAUNCH).
# python -I f5_jumps.py            -> the table on stdout + reports\F5_jumps_data.json (profiles and flight paths)
import sys, os, json, math
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import f5_geom as g

MX = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
U = g.load_units()

# speeds a car can have AT THE FOOT of a kicker (studs/s), the range shown
SPEEDS = list(range(60, 361, 10))


def ground_part(y_top, cx, cz, size=4000):
    """a synthetic flat slab (top y_top) for ground the dump does not hold (the park's plaza, the land past an apron)"""
    return g.Solid({"n": "Ground", "k": "Block", "cf": [cx, y_top - 1, cz, 1, 0, 0, 0, 1, 0, 0, 0, 1], "s": [size, 2, size], "cc": True})


def kicker_lip(prof, s_lo, s_hi, name_set):
    """walk the kicker's top: the lip = the last s where a kicker part is the top; angle from the last 3 studs"""
    def ktop(s):
        i = prof.idx(s)
        best = None
        if i is not None:
            for (y0, y1, so) in prof.cols[i]:
                if so.name in name_set and (best is None or y1 > best):
                    best = y1
        return best
    # the lip = the highest point of the kicker's top (its far edge); the angle = its slope over the 4.5 studs before
    lip_s, lip_y = None, None
    s = s_lo
    while s <= s_hi:
        t = ktop(s)
        if t is not None and (lip_y is None or t >= lip_y - 1e-6):
            lip_s, lip_y = s, t
        s += prof.step
    a, b = ktop(lip_s - 6.0), ktop(lip_s - 1.5)
    ang = math.atan2(b - a, 4.5)
    # the far edge itself: the top plane carried to the last 1.5 studs
    lip_y = b + math.tan(ang) * 1.5
    return lip_s, lip_y, ang


def verdict_of(r, vn, ang, land_names):
    if r["how"] == "face":
        return "HITS A FACE"
    if r["how"] == "under":
        return "HITS AN UNDERSIDE"
    if r["how"] == "none":
        return "OFF THE PROFILE"
    on = r["part"].name if r["part"] else "?"
    good = on in land_names
    if vn > 65:
        w = "WRECK"
    elif vn > g.WRECK:
        w = "wreck likely"
    elif vn > 45:
        w = "hard"
    else:
        w = "clean"
    return ("LANDS " if good else "MISSES -> ") + on + " " + w


def judge_kicker(label, units, line, s_rng, kicker_names, land_names, foot_y, extra=(), float_box=None, lats=(-2.5, 0, 2.5),
                 speeds=SPEEDS, skip=()):
    sol = g.solids_of(U, units, skip_names=skip) + list(extra)
    prof = g.Profile(sol, line, s_rng[0], s_rng[1], 0.5, lats)
    # find the kicker's span
    lip_s, lip_y, ang = kicker_lip(prof, s_rng[0], s_rng[1], kicker_names)
    def one(v):
        h = lip_y - foot_y
        v2 = v * v - 2 * g.G * h
        if v2 <= 100:
            return {"v": v, "vlip": 0, "verdict": "STALLS ON THE RAMP", "s": 0, "vn": 0, "ok": False, "path": []}
        vl = math.sqrt(v2)
        r = g.fly(prof, lip_s + 0.05, lip_y + 0.05, vl * math.cos(ang), vl * math.sin(ang), float_box=float_box)
        vn, sang = g.impact(prof, r)
        verdict = verdict_of(r, vn, sang, land_names)
        trap = None
        if r["how"] == "top":
            # landed with something over it (under a ramp): where does the roof meet its underside, driving on?
            s = r["s"]
            while s < r["s"] + 160:
                i = prof.idx(s)
                if i is None:
                    break
                over = [y0 for (y0, y1, so) in prof.cols[i] if y0 > r["y"] + 0.3]
                if over and min(over) - r["y"] < g.ROOF:
                    trap = round(s - lip_s, 1)
                    break
                s += prof.step
            if trap is not None:
                verdict += f"; THEN ITS ROOF MEETS AN UNDERSIDE {trap} past the lip"
        return {"v": v, "vlip": round(vl, 1), "s": round(r["s"] - lip_s, 1), "y": round(r["y"], 1), "vn": round(vn, 1),
                "how": r["how"], "on": r["part"].name if r["part"] else None, "surf": round(sang, 1), "verdict": verdict,
                "ok": verdict.startswith("LANDS") and vn <= g.WRECK and trap is None,
                "path": [(round(a - lip_s, 2), round(b, 2)) for (a, b) in r["path"][::6]]}
    rows = [one(v) for v in speeds]
    # the speed window (1 stud/s steps) at the foot in which it lands on its landing under the wreck line
    win = [v for v in range(40, 381) if one(v)["ok"]]
    spans = []
    for v in win:
        if spans and v == spans[-1][1] + 1:
            spans[-1][1] = v
        else:
            spans.append([v, v])
    # the profile (tops) for drawing, relative to the lip
    tops = []
    for i in range(prof.n):
        s = prof.s0 + i * prof.step
        iv = [(round(y0, 2), round(y1, 2), so.name) for (y0, y1, so) in prof.cols[i]]
        tops.append((round(s - lip_s, 2), iv))
    return {"label": label, "lip_s": lip_s, "lip_y": round(lip_y, 2), "angle": round(math.degrees(ang), 1), "rows": rows, "profile": tops[::2],
            "foot_y": foot_y, "window": spans}


def judge_launch(label, unit, land_names, s_rng=(-60, 400), speeds=(35, 60, 100, 150, 200, 250), lats=(-2.5, 0, 2.5)):
    u = U[unit]
    zone = None
    plate = None
    for p in u["parts"]:
        if "RaceLaunch" in (p.get("t") or []):
            zone = g.Solid(p)
        if p["n"] == "LaunchPlate":
            plate = g.Solid(p)
    lk = zone.look()
    line = g.Line(zone.c[0], zone.c[2], lk[0], lk[2])
    a = zone.attrs
    V, Uu, T = float(a["LaunchV"]), float(a["LaunchU"]), float(a["LaunchTime"])
    sol = g.solids_of(U, [unit], skip_names=("Rim", "Mark", "Arrow", "Kerb", "Post", "Board", "Pole", "Head", "Glow", "Lip"))
    prof = g.Profile(sol, line, s_rng[0], s_rng[1], 0.5, lats)
    y0 = plate.c[1] + plate.s[0] / 2  # the plate's top
    rows = []
    for v in speeds:
        r = g.fly(prof, 0.0, y0 + 0.05, float(v), 0.0, launch=(V, Uu, T))
        vn, sang = g.impact(prof, r)
        rows.append({"v": v, "s": round(r["s"], 1), "y": round(r["y"], 1), "vn": round(vn, 1), "how": r["how"],
                     "on": r["part"].name if r["part"] else None, "surf": round(sang, 1), "verdict": verdict_of(r, vn, sang, land_names),
                     "path": [(round(p[0], 2), round(p[1], 2)) for p in r["path"][::6]]})
    tops = []
    for i in range(prof.n):
        s = prof.s0 + i * prof.step
        tops.append((round(s, 2), [(round(q0, 2), round(q1, 2), so.name) for (q0, q1, so) in prof.cols[i]]))
    return {"label": label, "V": V, "U": Uu, "T": T, "plate_y": round(y0, 2), "rows": rows, "profile": tops[::2],
            "zone": [round(zone.c[0], 1), round(zone.c[2], 1)], "arrow": [round(lk[0], 3), round(lk[2], 3)]}


def line_of(part_name, unit, use_look=True, travel=None):
    for p in U[unit]["parts"]:
        if p["n"] == part_name:
            so = g.Solid(p)
            if travel:
                return g.Line(so.c[0], so.c[2], travel[0], travel[1]), so
            lk = so.look()
            return g.Line(so.c[0], so.c[2], lk[0], lk[2]), so
    raise KeyError(part_name)


out = {}

# 1. THE STUNT BAYS' JUMPS (61_stuntbays.lua: the park's 40-wide kicker at 150, the park's MegaLanding at 300)
for bay in ("StuntBaysmain/jump_07", "StuntBaysmain/jump_08"):
    ln, k = line_of("Kicker", bay)
    # past the apron the car is on the taper / the highway's deck: about the same top (0.37); a flat stand-in for it
    gp = ground_part(0.37, k.c[0], k.c[2])
    out[bay] = judge_kicker(bay, [bay], ln, (-60, 460), {"Kicker"}, {"MegaLanding"}, 0.37, extra=[gp])

# 2. THE ORIGINALS IN THE STUNT PARK (reference: how the old map's pieces behave), the plaza's top 0.2
ln, k = line_of("MegaRamp", "StuntPark/Ramps")
out["StuntPark/MegaRamp"] = judge_kicker("StuntPark MegaRamp -> MegaLanding", ["StuntPark/Ramps"], ln, (-60, 330), {"MegaRamp"}, {"MegaLanding"}, 0.2,
                                         extra=[ground_part(0.2, k.c[0], k.c[2])])
# the 40-wide kicker (the one the bays copy) in the park: off the loop's exit runway onto the plaza
best = None
for p in U["StuntPark/Ramps"]["parts"]:
    if p["n"] == "Kicker" and (best is None or p["s"][0] > best["s"][0]):
        best = p
so = g.Solid(best)
lk = so.look()
ln = g.Line(so.c[0], so.c[2], lk[0], lk[2])
out["StuntPark/Kicker40"] = judge_kicker("StuntPark 40-wide kicker (the bays' kicker) onto the plaza", ["StuntPark/Ramps"], ln, (-40, 330), {"Kicker"},
                                         {"Ground"}, 0.2, extra=[ground_part(0.2, so.c[0], so.c[2])])

# 3. THE ROAD STUNTS' GAP JUMPS AND GLIDES (62_roadstunts.lua)
for unit in ("RoadStuntsmain/gapjump_1", "RoadStuntsmain/gapjump_2", "RoadStuntsmain/glide_1", "RoadStuntsmain/glide_2"):
    a = U[unit]["attrs"]
    tr = [float(x) for x in a["Travel"].split(",")]
    wedge = None
    for p in U[unit]["parts"]:
        if p["n"] == "Kicker" and p["k"] == "WedgePart":
            wedge = g.Solid(p)
    ln = g.Line(wedge.c[0], wedge.c[2], tr[0], tr[2])
    fb = None
    for p in U[unit]["parts"]:
        if p["n"] == "FloatZone":
            z = g.Solid(p)
            s_c, _ = ln.st(z.c[0], z.c[2])
            fb = (s_c - z.s[2] / 2, s_c + z.s[2] / 2, z.c[1] - z.s[1] / 2, z.c[1] + z.s[1] / 2)
    gp = ground_part(0.37, wedge.c[0], wedge.c[2])
    land = {"Table"} if "gapjump" in unit else {"Apron", "Ground"}
    out[unit] = judge_kicker(unit, [unit], ln, (-80, 760), {"Kicker"}, land, 0.37, extra=[gp], float_box=fb)
    out[unit]["float_box"] = fb

# 4. THE THINGS TO DO'S LAUNCH PLATES (77_activities.lua, G2): the car's velocity is SET to (LaunchV, LaunchU)
LANDS = {
    "Activities/PAD_ROADJUMP": {"FarPaving", "Apron"},
    "Activities/PAD_MESA": {"LandDeck", "RampDown"},
    "Activities/PAD_FARMDARTS": {"Target", "TargetBase"},
    "Activities/PAD_SEADARTS": {"Raft", "Target", "Pontoon"},
    "Activities/PAD_RINGTOSS": {"LandDeck", "RampDown"},
    "Activities/PAD_SALTHOP": {"LandDeck", "RampDown"},
    "Activities/PAD_FROSTDARTS": {"Target", "TargetBase"},
    "Activities/PAD_RIDGEHOP": {"LandDeck", "RampDown"},
    "Activities/PAD_DUNEHOP": {"LandDeck", "RampDown"},
    "Activities/PAD_LAGOON": {"Raft", "Target", "Pontoon"},
    "Activities/LABS_CANNON": {"Tower", "Target", "TowerBand"},
}
for unit, land in LANDS.items():
    try:
        out[unit] = judge_launch(unit, unit, land)
    except Exception as e:  # noqa
        out[unit] = {"label": unit, "error": repr(e)}

# PRINT
for k, r in out.items():
    print("=" * 100)
    if "error" in r:
        print(k, "ERROR", r["error"])
        continue
    if "angle" in r:
        print(f"{r['label']}: lip y {r['lip_y']}, angle {r['angle']} deg" + (f", float box {r.get('float_box')}" if r.get("float_box") else "")
              + f"; WORKS (lands, under {g.WRECK:.0f} into it) at the foot: {r['window']}")
        for row in r["rows"]:
            print(f"  foot {row['v']:4d}  lip {row.get('vlip', 0):6.1f}  -> {row.get('s', 0):7.1f} past the lip, into the surface {row.get('vn', 0):6.1f}  {row['verdict']}")
    else:
        print(f"{r['label']}: LaunchV {r['V']}, LaunchU {r['U']}, LaunchTime {r['T']}, plate {r['plate_y']}, zone {r['zone']} arrow {r['arrow']}")
        for row in r["rows"]:
            print(f"  in at {row['v']:4d}  -> {row['s']:7.1f} past the plate at y {row['y']:6.1f}, into the surface {row['vn']:6.1f}  {row['verdict']}")

with open(os.path.join(MX, "reports", "F5_jumps_data.json"), "w", encoding="utf-8") as f:
    json.dump(out, f)
