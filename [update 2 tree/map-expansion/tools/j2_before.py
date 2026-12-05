# j2_before.py (J2, 2026-11-24): Halo City's two leftover jump pieces AS THEY STAND, judged over the place's dump
# (stage_readback/J2_*): the car's rules (tools/j2_flight.py), entry 30 .. 310 in steps of 20 at the foot, with and
# without BOOST held, over the real ground and everything solid round it. Writes reports/J2_before.json.
#   python -I tools/j2_before.py
import os, sys, json, math
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import j2_data as J
import j2_flight as F
import f5_geom as g

MX = J.MX
ENTRY = list(range(30, 311, 20))


def judge(piece, ramp_name):
    head, parts, grid = J.load(piece)
    Gd = J.Grid(grid)
    own = [p for p in head["own"]]
    ramp = g.Solid([p for p in own if p["n"] == ramp_name][0])
    line = g.Line(ramp.c[0], ramp.c[2], ramp.Z[0], ramp.Z[2])  # a wedge rises toward its +Z
    sol = J.flight_solids(parts) + J.flight_solids(own)
    prof = g.Profile(sol, line, -60, 700, 0.5, F.LATS)
    ground = F.Ground(Gd, line)
    half = ramp.s[2] / 2
    rise = ramp.s[1]
    top_y = ramp.c[1] + ramp.s[1] / 2
    foot = top_y - rise
    ang = math.atan2(ramp.s[1], ramp.s[2])
    rows = []
    for v in ENTRY:
        for boost in (False, True):
            vl = F.ramp_exit(v, rise)
            if vl is None:
                rows.append({"v": v, "boost": boost, "how": "crawl", "note": "does not reach the lip on momentum (drives up under power)"})
                continue
            r = F.fly(prof, ground, half + 0.05, top_y + 0.05, vl * math.cos(ang), vl * math.sin(ang), boost=boost, pitch0=ang)
            rows.append({"v": v, "boost": boost, "how": r["how"], "on": r["on"], "s": round(r["s"] - half, 1), "vn": round(r["vn"], 1),
                         "verdict": F.verdict(r), "path": [(round(a, 1), round(b, 2)) for (a, b) in r["path"][::8]] + [(round(r["s"], 1), round(r["y"], 2))]})
    return {"piece": piece, "line": {"o": line.o, "d": line.d}, "ramp": {"len": ramp.s[2], "rise": rise, "deg": math.degrees(ang), "top": top_y, "foot": foot},
            "rows": rows}


out = {"GardenDeck": judge("GardenDeck", "Ramp"), "LabsLaunch": judge("LabsLaunch", "Kicker")}
for k, r in out.items():
    print(f"== {k}: {r['ramp']['rise']:.0f} high over {r['ramp']['len']:.0f} ({r['ramp']['deg']:.1f} deg)")
    for row in r["rows"]:
        if row["how"] == "crawl":
            print(f"   {row['v']:3d} {'BOOST' if row['boost'] else '     '}: {row['note']}")
        else:
            print(f"   {row['v']:3d} {'BOOST' if row['boost'] else '     '}: {row['how']:5s} on {str(row['on'])[:22]:22s} {row['s']:7.1f} past the lip, {row['vn']:6.1f} into it: {row['verdict']}")
with open(os.path.join(MX, "reports", "J2_before.json"), "w", encoding="utf-8") as f:
    json.dump(out, f)
