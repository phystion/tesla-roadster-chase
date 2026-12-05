# f5_halo.py (F5 phase 2): Halo City's two Ramp pieces from stage_readback\F5_stunts_3.lua (GardenDeck, LabsLaunch),
# judged as f5_jumps.py judges the others (gravity 90, no air drag; the ground around them is NOT in the dump: a flat
# stand-in at the pieces' own foot). Prints the table rows.
import os, sys, json, math
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import f5_geom as g

MX = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
U = {}
for line in open(os.path.join(MX, "stage_readback", "F5_stunts_3.lua"), encoding="utf-8"):
    line = line.strip()
    if line:
        u = json.loads(line)
        U[u["name"]] = u


def judge(name, ramp_name, foot):
    parts = [g.Solid(p) for p in U[name]["parts"] if p.get("cc") and p["k"] in ("Block", "WedgePart", "Cylinder")]
    ramp = [s for s in parts if s.name == ramp_name][0]
    # a Roblox wedge rises toward its +Z
    dx, dz = ramp.Z[0], ramp.Z[2]
    line = g.Line(ramp.c[0], ramp.c[2], dx, dz)
    ground = g.Solid({"n": "Ground", "k": "Block", "cf": [ramp.c[0], foot - 1, ramp.c[2], 1, 0, 0, 0, 1, 0, 0, 0, 1], "s": [4000, 2, 4000], "cc": True})
    prof = g.Profile(parts + [ground], line, -60, 400, 0.5, (-2.5, 0, 2.5))
    # the ramp's top: its high edge and slope
    half = ramp.s[2] / 2
    top_y = ramp.c[1] + ramp.s[1] / 2
    ang = math.atan2(ramp.s[1], ramp.s[2])
    print(f"{name}: ramp {ramp.s[1]:.0f} high over {ramp.s[2]:.0f} ({math.degrees(ang):.1f} deg), top {top_y:.1f}, foot {foot:.1f}, rises toward ({dx:.2f}, {dz:.2f}) at ({ramp.c[0]:.0f}, {ramp.c[2]:.0f})")
    for v in (60, 100, 150, 200):
        v2 = v * v - 2 * g.G * (top_y - foot)
        if v2 <= 0:
            print(f"   foot {v}: stalls on the ramp")
            continue
        vl = math.sqrt(v2)
        r = g.fly(prof, half + 0.05, top_y + 0.05, vl * math.cos(ang), vl * math.sin(ang))
        vn, sang = g.impact(prof, r)
        print(f"   foot {v}: {r['how']} on {r['part'].name if r['part'] else None} {r['s'] - half:6.1f} past the lip, {vn:5.1f} into it")


judge("Landmarks/GardenDeck", "Ramp", -0.22)
judge("Landmarks/LabsLaunch", "Kicker", -0.22)
