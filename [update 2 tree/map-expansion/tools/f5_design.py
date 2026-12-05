# f5_design.py (F5, 2026-11-24): THE PROPOSED FIX, designed on the dump with the game's own rules (f5_geom): each kicker
# of a stunt bay / gap jump / glide becomes a LAUNCH plate (RaceFeatureController's RaceLaunch rule, as the things to do's
# pads), its (LaunchV, LaunchU, LaunchTime) searched so every entry speed from MinSpeed (30) to 310 (the fastest car with
# BOOST held on a highway) lands on the piece's landing under VN_MAX; the landing sized to fit where needed. Proposals
# only: nothing here is built.  python -I f5_design.py  -> the chosen numbers + reports\F5_design_data.json
import sys, os, json, math
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import f5_geom as g
import f5_design_lib as L

MX = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
U = L.U
ENTRY = (30, 45, 60, 80, 100, 130, 160, 200, 240, 280, 310)
QUICK = (30, 100, 200, 310)
VN_MAX = 48.0  # my design limit into the surface (the pads land at 54; the wreck rule is 60)


def evaluate(prof, s_plate, y_plate, V, Uu, T, land, lo, hi, rings=(), fb=None, entries=ENTRY):
    worst, res = 0.0, []
    for v in entries:
        r = g.fly(prof, s_plate, y_plate + 0.05, float(v), 0.0, launch=(V, Uu, T), float_box=fb)
        vn, ang = g.impact(prof, r)
        on = r["part"].name if r["part"] else None
        ok = r["how"] == "top" and on in land and lo <= r["s"] <= hi and vn <= VN_MAX
        miss = L.ring_misses(r["path"], rings) if rings else 0
        res.append({"v": v, "s": round(r["s"], 1), "vn": round(vn, 1), "on": on, "how": r["how"], "ok": ok, "rings_missed": miss,
                    "path": [(round(a, 2), round(b, 2)) for (a, b) in r["path"][::6]] + [(round(r["s"], 2), round(r["y"], 2))]})
        worst = max(worst, vn if ok else 999)
    return worst, res


def search(prof, s_plate, y_plate, land, lo, hi, rings=(), fb=None, Vr=range(60, 221, 5), Ur=range(16, 90, 2), Ts=(0.3, 0.4), aim=0.35, quick=QUICK,
           entries=ENTRY):
    best = None
    for T in Ts:
        for V in Vr:
            for Uu in Ur:
                worst, res = evaluate(prof, s_plate, y_plate, float(V), float(Uu), T, land, lo, hi, rings, fb, entries=quick)
                if worst > VN_MAX:
                    continue
                miss = sum(x["rings_missed"] for x in res)
                spread = max(x["s"] for x in res) - min(x["s"] for x in res)
                score = (miss, round(worst / 4), abs(res[0]["s"] - (lo + aim * (hi - lo))) + spread)
                if best is None or score < best[0]:
                    best = (score, V, Uu, T)
    if best is None:
        return None
    _, V, Uu, T = best
    worst, res = evaluate(prof, s_plate, y_plate, float(V), float(Uu), T, land, lo, hi, rings, fb, entries=entries)
    return {"V": V, "U": Uu, "T": T, "worst_vn": round(worst, 1), "rows": res, "all_ok": all(r["ok"] for r in res),
            "rings_missed": sum(r["rings_missed"] for r in res)}


def tops(prof):
    return [(round(prof.s0 + i * prof.step, 2), [(round(a, 2), round(b, 2), so.name) for (a, b, so) in prof.cols[i]]) for i in range(0, prof.n, 2)]


out = {}

# A. THE BAY JUMPS: the kicker out (to the builder's record); a launch plate 30 before where its middle stood; the landing
#    filled solid under it with a 12-degree back wedge to its high edge (no overhang a car can drive under)
#    The landing 80 long is too short for the spread of entry speeds (a fast car travels further during the push): it is
#    LENGTHENED to L.LONG_LANDING (same high edge 16.6, down to the apron: 6.6 degrees), solid. MinSpeed 60 (slower: no
#    throw; the car drives up the back wedge and down the landing).
for bay in ("StuntBaysmain/jump_07", "StuntBaysmain/jump_08"):
    prof, (s_hi, s_lo) = L.bay_profile(bay, long_landing=L.LONG_LANDING)
    s_plate = -40.0
    eb = (60, 80, 100, 130, 160, 200, 240, 280, 310)
    d = search(prof, s_plate, 0.62, {"MegaLanding"}, s_hi + 4, s_lo - 15, Vr=range(100, 151, 5), Ur=range(36, 62, 2), aim=0.15,
               quick=(60, 100, 200, 310), entries=eb)
    out[bay] = {"kind": "bay", "plate_s": s_plate, "landing": [s_hi, s_lo], "design": d, "profile": tops(prof), "min_speed": 60}

# B. THE GAP JUMPS: the curved kicker out; a launch plate at its foot; the arc through the three rings onto the table
for unit in ("RoadStuntsmain/gapjump_1", "RoadStuntsmain/gapjump_2"):
    a = U[unit]["attrs"]
    tr = [float(x) for x in a["Travel"].split(",")]
    wedge = [g.Solid(p) for p in U[unit]["parts"] if p["n"] == "Kicker" and p["k"] == "WedgePart"][0]
    line = g.Line(wedge.c[0], wedge.c[2], tr[0], tr[2])
    sol = g.solids_of(U, [unit], skip_names=("Kicker",)) + [L.ground(0.37, wedge.c[0], wedge.c[2])]
    prof = g.Profile(sol, line, -80, 760, 0.5, (-2.5, 0, 2.5))
    rings = L.rings_of(unit, line)
    tbl = [g.Solid(p) for p in U[unit]["parts"] if p["n"] == "Table" and p["k"] == "Block"][0]
    st, _ = line.st(tbl.c[0], tbl.c[2])
    s_plate = -16.0
    d = search(prof, s_plate, 0.62, {"Table"}, st - 40, st + 45 + 70, rings=rings, Vr=range(80, 181, 5), Ur=range(20, 70, 2), aim=0.3)
    out[unit] = {"kind": "gap", "plate_s": s_plate, "rings": rings, "table_s": st, "design": d, "profile": tops(prof)}

# C. THE GLIDES: the kicker out; a launch plate at its foot; the FLOAT zone lengthened over the descent (its rings kept)
for unit in ("RoadStuntsmain/glide_1", "RoadStuntsmain/glide_2"):
    a = U[unit]["attrs"]
    tr = [float(x) for x in a["Travel"].split(",")]
    wedge = [g.Solid(p) for p in U[unit]["parts"] if p["n"] == "Kicker" and p["k"] == "WedgePart"][0]
    line = g.Line(wedge.c[0], wedge.c[2], tr[0], tr[2])
    z = [g.Solid(p) for p in U[unit]["parts"] if p["n"] == "FloatZone"][0]
    s_c, _ = line.st(z.c[0], z.c[2])
    z0 = s_c - z.s[2] / 2
    sol = g.solids_of(U, [unit], skip_names=("Kicker", "BoostPad")) + [L.ground(0.37, wedge.c[0], wedge.c[2])]
    prof = g.Profile(sol, line, -80, 760, 0.5, (-2.5, 0, 2.5))
    rings = L.rings_of(unit, line)
    best = None
    for zlen in (380, 460):
        fb = (z0, z0 + zlen, z.c[1] - z.s[1] / 2, z.c[1] + z.s[1] / 2)
        d = search(prof, -16.0, 0.62, {"Apron"}, z0 + 40, 660, rings=rings, fb=fb, Vr=range(100, 181, 5), Ur=range(20, 60, 2), aim=0.6)
        if d and (best is None or (d["rings_missed"], d["worst_vn"]) < (best[1]["rings_missed"], best[1]["worst_vn"])):
            best = (zlen, d)
    out[unit] = {"kind": "glide", "plate_s": -16.0, "rings": rings, "zone": [z0, z0 + (best[0] if best else 220)], "zone_old": [z0, z0 + 220],
                 "zone_len": best[0] if best else None, "design": best[1] if best else None, "profile": tops(prof)}

for k, r in out.items():
    d = r["design"]
    print("=" * 90)
    if not d:
        print(k, "NO DESIGN FOUND")
        continue
    print(f"{k}: LaunchV {d['V']}, LaunchU {d['U']}, LaunchTime {d['T']}; worst touchdown into the surface {d['worst_vn']}, all land {d['all_ok']}, rings missed {d['rings_missed']}"
          + (f"; FloatZone length {r['zone_len']}" if r.get("zone_len") else ""))
    for row in d["rows"]:
        print(f"   in at {row['v']:3d}: lands {row['s']:6.1f} along on {row['on']} ({row['how']}), into it {row['vn']:5.1f}, rings missed {row['rings_missed']}, ok {row['ok']}")

with open(os.path.join(MX, "reports", "F5_design_data.json"), "w", encoding="utf-8") as f:
    json.dump(out, f)
