# j2_design.py (J2, 2026-11-24): the two fixes designed on the place's dump with the car's rules (tools/j2_flight.py).
#   GARDENDECK: the 21.8-deg ramp out; the deck (with its planters, trees and glow) set DOWN so a gentle approach fits in
#     the 46 studs between ShoreDrive4's bend and the deck; the planters slid out to the deck's sides (a clear lane);
#     the approach wedge 18 wide in that lane. Searched: the deck's height over the ground (h).
#   LABSLAUNCH: the 19-deg kicker out; a LAUNCH plate (RaceLaunch) on the kicker's own spot turned to the open field
#     north-north-east of it (heading searched), landing on the flat grass (no landing part: the part budget); searched:
#     heading, LaunchV, LaunchU, LaunchTime.
#   python -I tools/j2_design.py   -> the chosen numbers (copy them into 82_jump_fixes.lua JF.DESIGN.deck / .labs)
import os, sys, json, math
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import j2_data as J
import j2_flight as F
import f5_geom as g

MX = J.MX
ENTRY = list(range(30, 311, 20))


def lane_solids(sol, keep):
    return [s for s in sol if keep(s)]


def block(name, cx, cy, cz, X, Z, sx, sy, sz, kind="Block"):
    """an f5 Solid from a centre, the level X / Z axes and a size"""
    return g.Solid({"n": name, "k": kind, "cf": [cx, cy, cz, X[0], 0, Z[0], 0, 1, 0, X[2], 0, Z[2]], "s": [sx, sy, sz], "cc": True})


# ----------------------------------------------------------------------------------------------------------------------
# GARDENDECK
# ----------------------------------------------------------------------------------------------------------------------
def deck_world(h, foot_s=-31.0, lane=9.0, planter_t=13.5, ground_top=None):
    """the fixed GardenDeck as solids, in the old ramp's line frame (s along the travel, t to its right): the deck lowered
    so its top is h over the ground, the planters at t = +-planter_t, the trunks with them, the approach wedge from
    foot_s up to the deck's north face (s 15)"""
    head, parts, grid = J.load("GardenDeck")
    Gd = J.Grid(grid)
    own = {p["n"]: p for p in head["own"]}
    ramp = g.Solid(own["Ramp"])
    line = g.Line(ramp.c[0], ramp.c[2], ramp.Z[0], ramp.Z[2])
    deck = own["Deck"]
    old_top = deck["cf"][1] + deck["s"][1] / 2
    gtop = ground_top if ground_top is not None else old_top - 12.0
    drop = old_top - (gtop + h)
    sol = J.flight_solids(parts)
    # own parts moved down by `drop`; planters / trunks slid to +-planter_t
    X = (line.r[0], 0, line.r[1])
    Z = (line.d[0], 0, line.d[1])
    for p in head["own"]:
        if p["n"] in ("Ramp", "DeckGlow", "Foliage"):
            continue
        q = json.loads(json.dumps(p))
        q["cf"][1] -= drop
        if p["n"] in ("Planter", "Trunk"):
            s, t = line.st(p["cf"][0], p["cf"][2])
            nt = planter_t if t > 0 else -planter_t
            x, z = line.at(s, nt)
            q["cf"][0], q["cf"][2] = x, z
            if p["n"] == "Planter":
                q["cf"][3:12] = deck["cf"][3:12]  # (turned square with the deck: the dump's planters stand 14 deg off it)
        sol += J.flight_solids([q])
    # the approach wedge: rises along +d from foot_s (ground) to 15 (h), `2 * lane` wide, its foot 0.6 sunk
    L = 15.0 - foot_s
    sink = 0.6
    toe = foot_s - sink * L / h
    Lw = 15.0 - toe
    H = h + sink
    c = line.at((15.0 + toe) / 2)
    sol.append(block("Approach", c[0], gtop - sink + H / 2, c[1], X, Z, 2 * lane, H, Lw, "WedgePart"))
    return line, Gd, sol, gtop, drop


def deck_flights(h, entries=ENTRY, tcs=(-5.0, 0.0, 5.0), foot_s=-31.0, **kw):
    line0, Gd, sol, gtop, drop = deck_world(h, foot_s, **kw)
    rows = []
    theta = math.atan2(h, 15.0 - foot_s)
    for tc in tcs:
        line = g.Line(line0.o[0] + line0.r[0] * tc, line0.o[1] + line0.r[1] * tc, line0.d[0], line0.d[1])
        prof = g.Profile(sol, line, -60, 700, 0.5, F.LATS)
        ground = F.Ground(Gd, line)
        for v in entries:
            for boost in (False, True):
                vc = F.ramp_exit(v, h)
                if vc is None or vc < 20:
                    rows.append({"v": v, "boost": boost, "tc": tc, "how": "crawl", "vn": 0.0, "verdict": "drives up",
                                 "note": "climbs onto the deck under power"})
                    continue
                r = F.fly(prof, ground, 15.0 + 0.05, gtop + h + 0.05, vc * math.cos(theta), vc * math.sin(theta), boost=boost, pitch0=theta)
                worst = r
                second = None
                if r["how"] == "top" and r["on"] == "Deck":
                    # it runs on along the deck at its speed along and drops off the far edge (s 45)
                    r2 = F.fly(prof, ground, 45.05, gtop + h + 0.02, max(r["vs"], 5.0), 0.0, boost=boost, pitch0=0.0)
                    second = r2
                    if r2["vn"] > worst["vn"] or r2["how"] != "top":
                        worst = r2
                rows.append({"v": v, "boost": boost, "tc": tc, "how": worst["how"], "on": worst["on"], "s": round(r["s"], 1),
                             "s2": round(second["s"], 1) if second else None, "vn": round(worst["vn"], 1), "vn1": round(r["vn"], 1),
                             "verdict": F.verdict(worst), "path": [(round(a, 1), round(b, 2)) for (a, b) in r["path"][::6]] + [(round(r["s"], 1), round(r["y"], 2))]
                             + ([(round(a, 1), round(b, 2)) for (a, b) in second["path"][::6]] if second else [])})
    return {"h": h, "theta": math.degrees(theta), "drop": drop, "gtop": gtop, "foot_s": foot_s, "rows": rows,
            "worst": max(r["vn"] for r in rows), "bad": [r for r in rows if r["how"] not in ("top", "crawl")]}


# ----------------------------------------------------------------------------------------------------------------------
# LABSLAUNCH
# ----------------------------------------------------------------------------------------------------------------------
def labs_world():
    head, parts, grid = J.load("LabsLaunch")
    Gd = J.Grid(grid)
    own = {p["n"]: p for p in head["own"]}
    k = own["Kicker"]
    return head, parts, Gd, k, J.flight_solids(parts)


def labs_line(k, heading_deg, tc=0.0):
    a = math.radians(heading_deg)
    dx, dz = math.sin(a), -math.cos(a)
    line = g.Line(k["cf"][0], k["cf"][2], dx, dz)
    return g.Line(line.o[0] + line.r[0] * tc, line.o[1] + line.r[1] * tc, dx, dz)


def labs_flights(heading, V, U, T, entries=ENTRY, tcs=(-12.0, 0.0, 12.0), cache={}):
    key = "w"
    if key not in cache:
        cache[key] = labs_world()
    head, parts, Gd, k, sol = cache[key]
    rows = []
    for tc in tcs:
        line = labs_line(k, heading, tc)
        pk = (heading, tc)
        if pk not in cache:
            cache[pk] = g.Profile(sol, line, -30, 520, 0.5, F.LATS)
        prof = cache[pk]
        ground = F.Ground(Gd, line)
        y0 = ground.y(0.0)
        for v in entries:
            for boost in (False, True):
                r = F.fly(prof, ground, 0.0, y0 + 0.05, float(v), 0.0, boost=boost, pitch0=0.0, launch=(V, U, T))
                # what is ahead of the landing along the line (the run-out): the first solid at the ground + 1 .. 5
                run = None
                if r["how"] == "top":
                    ss = r["s"]
                    while ss < 519:
                        gy = ground.y(ss)
                        if gy is None:
                            break
                        if prof.solid_at(ss, gy + 1.5) is not None or prof.solid_at(ss, gy + 0.6) is not None:
                            run = ss - r["s"]
                            break
                        ss += 1.0
                rows.append({"v": v, "boost": boost, "tc": tc, "how": r["how"], "on": r["on"], "s": round(r["s"], 1), "vn": round(r["vn"], 1),
                             "vs": round(r["vs"], 1), "run": None if run is None else round(run, 1), "verdict": F.verdict(r),
                             "apex": round(max(b for (a, b) in r["path"]) - y0, 1),
                             "path": [(round(a, 1), round(b - y0, 2)) for (a, b) in r["path"][::6]] + [(round(r["s"], 1), round(r["y"] - y0, 2))]})
    return rows


LABS_APEX_MIN = 2.5  # a launch that does not lift the car this much is no launch (a car too fast to be turned up in time)
LABS_RUN_MIN = 90.0  # studs of clear grass after every landing (the car rolls on at about LaunchV)


def labs_ok(rows):
    for r in rows:
        if r["how"] != "top" or r["on"] != "Terrain" or r["vn"] > F.MARGIN or r["apex"] < LABS_APEX_MIN:
            return False
        if r["run"] is not None and r["run"] < LABS_RUN_MIN:
            return False
    return True


def labs_search(headings=(10, 15, 20, 25, 30)):
    best = None
    quick = (30, 110, 190, 270, 310)
    for heading in headings:
        for V in range(90, 171, 10):
            for U in range(20, 45, 4):
                for T in (0.3, 0.4, 0.5):
                    rows = labs_flights(heading, float(V), float(U), T, entries=quick, tcs=(-12.0, 0.0, 12.0))
                    if not labs_ok(rows):
                        continue
                    worst = max(r["vn"] for r in rows)
                    far = max(r["s"] for r in rows)
                    near = min(r["s"] for r in rows)
                    runmin = min((r["run"] if r["run"] is not None else 999) for r in rows)
                    # the softest (in 3s), then the most room after the landing (in 20s), then the tightest spread
                    score = (round(worst / 3), -min(runmin, 240) // 20, far - near)
                    if best is None or score < best[0]:
                        best = (score, heading, V, U, T)
    return best


# THE CHOICES (copied into 82_jump_fixes.lua JF.DESIGN.deck / JF.DESIGN.labs)
DECK_H = 4.0  # the deck's top over the ground (was 12): the gentle approach that fits is 46 long (4.97 deg)
LABS = (20, 120.0, 28.0, 0.3)  # heading (deg from north, clockwise), LaunchV, LaunchU, LaunchTime

if __name__ == "__main__":
    out = {}
    print("== GardenDeck: the deck's height h over the ground (approach from s -31 to 15, planters at +-13.5, lane +-5)")
    for h in (3.5, 4.0, 4.5, 5.0, 6.0):
        d = deck_flights(h)
        far = max((r["s"] for r in d["rows"] if r["how"] == "top"), default=0)
        print(f"   h {h}: approach {d['theta']:.2f} deg, deck lowered {d['drop']:.2f}; worst into the surface {d['worst']}; not landing: {len(d['bad'])}; farthest touchdown {far}")
        out[f"deck_h{h}"] = {k: v for k, v in d.items() if k != "rows"}
    print("== LabsLaunch: the corridor (the plate on the kicker's middle; nothing solid 0.6 .. 6 over the ground within +-19 of the line):")
    print("   heading 20: clear to the dump's edge (440); 15: a tree at 234 on the middle line; 25: a tree at 297 (t +12)")
    print("== LabsLaunch: V, U, T at heading 20 (entries 30, 110, 190, 270, 310; middle line):")
    for V in (100, 120, 140):
        for U in (24, 28, 32):
            for T in (0.3, 0.4):
                rows = labs_flights(20, float(V), float(U), T, entries=(30, 110, 190, 270, 310), tcs=(0.0,))
                print(f"   V {V} U {U} T {T}: worst {max(r['vn'] for r in rows):5.1f}, lands {min(r['s'] for r in rows):6.1f} .. {max(r['s'] for r in rows):6.1f}, apex {min(r['apex'] for r in rows)} .. {max(r['apex'] for r in rows)}, all launch and land: {labs_ok(rows)}")
    hd, V, U, T = LABS
    out["labs"] = {"heading": hd, "V": V, "U": U, "T": T}
    out["deck"] = {"h": DECK_H}
    with open(os.path.join(MX, "reports", "J2_design_data.json"), "w", encoding="utf-8") as f:
        json.dump(out, f)
    print("chosen: GardenDeck h", DECK_H, "; LabsLaunch", LABS)
