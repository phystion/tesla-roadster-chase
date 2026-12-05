# j2_flights.py (J2, 2026-11-24): THE FLIGHTS TABLE over what 82_jump_fixes.lua lays (reports/J2_built_specs.json, from
# tools/j2_built.luau: the builder's own plan run offline) and everything round it in the place's dump (stage_readback/
# J2_*), with the car's rules (tools/j2_flight.py: gravity 90, the LAUNCH push, BOOST held in the air). Entry 30 .. 310
# in steps of 20, with and without BOOST, on several lines across each piece (GardenDeck: its lane, -5 / 0 / +5 off the
# middle; LabsLaunch: the plate's width, -12 / 0 / +12). Writes reports/J2_flights.txt and reports/J2_flights.json.
#   python -I tools/j2_flights.py
import os, sys, json, math
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import j2_data as J
import j2_flight as F
import f5_geom as g

MX = J.MX
ENTRY = list(range(30, 311, 20))
B = json.load(open(os.path.join(MX, "reports", "J2_built_specs.json"), encoding="utf-8"))


def spec_solid(sp):
    c = sp["cf"]
    k = "WedgePart" if sp["class"] == "WedgePart" else "Block"
    return g.Solid({"n": sp["name"], "k": k, "cf": c, "s": sp["size"], "cc": True})


def line_of(fr, tc):
    o, d, r = fr["o"], fr["d"], fr["r"]
    return g.Line(o[0] + r[0] * tc, o[2] + r[2] * tc, d[0], d[2])


def deck():
    b = B["GardenDeck"]
    head, parts, grid = J.load("GardenDeck")
    Gd = J.Grid(grid)
    sol = J.flight_solids(parts) + J.flight_solids(b["own_after"]) + [spec_solid(sp) for sp in b["specs"] if sp["cc"]]
    fr = b["frame"]
    dk = [p for p in b["own_after"] if p["n"] == "Deck"][0]
    d = fr["d"]
    sd = (dk["cf"][0] - fr["o"][0]) * d[0] + (dk["cf"][2] - fr["o"][2]) * d[2]
    faceS = sd + 15.0
    theta = math.radians(b["theta"])
    top = b["newTop"]
    rise = top - b["gtop"]
    rows = []
    for tc in (-5.0, 0.0, 5.0):
        line = line_of(fr, tc)
        prof = g.Profile(sol, line, -60, 700, 0.5, F.LATS)
        ground = F.Ground(Gd, line)
        for v in ENTRY:
            for boost in (False, True):
                vc = F.ramp_exit(v, rise)
                if vc is None or vc < 20:
                    rows.append({"v": v, "boost": boost, "tc": tc, "how": "drives up", "on": "Deck", "s": None, "vn": 0.0, "verdict": "clean",
                                 "what": "climbs the approach under power onto the deck", "path": []})
                    continue
                r = F.fly(prof, ground, b["faceN"] + 0.05, top + 0.05, vc * math.cos(theta), vc * math.sin(theta), boost=boost, pitch0=theta)
                legs = [r]
                if r["how"] == "top" and r["on"] == "Deck":
                    r2 = F.fly(prof, ground, faceS + 0.05, top + 0.02, max(r["vs"], 5.0), 0.0, boost=boost, pitch0=0.0)
                    legs.append(r2)
                worst = max(legs, key=lambda q: (q["how"] != "top", q["vn"]))
                last = legs[-1]
                what = (f"on the deck {r['s']:.0f} along ({r['vn']:.0f} into it), off its far edge onto the {last['on']} {last['s']:.0f} along ({last['vn']:.0f})"
                        if len(legs) > 1 else f"over the deck onto the {r['on']} {r['s']:.0f} along")
                path = []
                for q in legs:
                    path += [(round(a, 1), round(bb, 2)) for (a, bb) in q["path"][::5]] + [(round(q["s"], 1), round(q["y"], 2))]
                rows.append({"v": v, "boost": boost, "tc": tc, "how": worst["how"], "on": worst["on"], "s": round(last["s"], 1), "vn": round(worst["vn"], 1),
                             "verdict": F.verdict(worst), "what": what, "path": path})
    return {"rows": rows, "faceN": b["faceN"], "faceS": faceS, "top": top, "gtop": b["gtop"], "theta": b["theta"]}


def labs():
    b = B["LabsLaunch"]
    head, parts, grid = J.load("LabsLaunch")
    Gd = J.Grid(grid)
    sol = J.flight_solids(parts)  # (its own new parts are not solid; the kicker and glows are gone)
    fr = b["frame"]
    D = b["design"]
    rows = []
    for tc in (-12.0, 0.0, 12.0):
        line = line_of(fr, tc)
        prof = g.Profile(sol, line, -30, 520, 0.5, F.LATS)
        ground = F.Ground(Gd, line)
        y0 = ground.y(0.0)
        for v in ENTRY:
            for boost in (False, True):
                r = F.fly(prof, ground, 0.0, y0 + 0.05, float(v), 0.0, boost=boost, pitch0=0.0, launch=(D["V"], D["U"], D["T"]))
                run = None
                if r["how"] == "top":
                    ss = r["s"]
                    while ss < 519:
                        gy = ground.y(ss)
                        if gy is None:
                            break
                        if prof.solid_at(ss, gy + 1.5) is not None or prof.solid_at(ss, gy + 0.6) is not None:
                            run = round(ss - r["s"], 1)
                            break
                        ss += 1.0
                apex = max(bb for (a, bb) in r["path"]) - y0
                rows.append({"v": v, "boost": boost, "tc": tc, "how": r["how"], "on": r["on"], "s": round(r["s"], 1), "vn": round(r["vn"], 1),
                             "verdict": F.verdict(r), "apex": round(apex, 1), "vs": round(r["vs"], 1), "run": run,
                             "what": f"on the {r['on']} {r['s']:.0f} along, apex {apex:.1f}, then {r['vs']:.0f} along",
                             "path": [(round(a, 1), round(bb - y0, 2)) for (a, bb) in r["path"][::5]] + [(round(r["s"], 1), round(r["y"] - y0, 2))]})
    return {"rows": rows, "gtop": b["gtop"], "design": D}


def table(name, res, lines):
    out = [f"== {name}"]
    out.append("entry  BOOST | lands (along the travel)                 | into it | verdict")
    for v in ENTRY:
        for boost in (False, True):
            rs = [r for r in res["rows"] if r["v"] == v and r["boost"] == boost]
            worst = max(rs, key=lambda q: q["vn"])
            ss = [r["s"] for r in rs if r["s"] is not None]
            where = (f"{min(ss):6.1f} .. {max(ss):6.1f} on {', '.join(sorted(set(str(r['on']) for r in rs)))}" if ss else "drives up onto the deck")
            verdicts = sorted(set(r["verdict"] for r in rs))
            out.append(f"{v:5d}  {'yes  ' if boost else 'no   '} | {where:40s} | {worst['vn']:7.1f} | {', '.join(verdicts)}")
    allv = [r["vn"] for r in res["rows"]]
    bad = [r for r in res["rows"] if r["verdict"] not in ("clean", "hard")]
    out.append(f"   worst into the surface over all {len(res['rows'])} flights ({lines}): {max(allv):.1f}; over 45: {sum(1 for x in allv if x > 45)}; not a clean / hard landing: {len(bad)}")
    return out, bad


if __name__ == "__main__":
    dres = deck()
    lres = labs()
    txt = ["J2 flights over the built geometry (tools/j2_flights.py; the car's rules: tools/j2_flight.py). 'into it' = the speed",
           "across the surface at touchdown (studs/s); under 45 clean, 45-55 hard, over 60 a wreck. The worst of the lines across the piece.", ""]
    t1, b1 = table("GARDENDECK (the approach 4.97 deg, the deck 4 high; lines -5 / 0 / +5 in its lane)", dres, "3 lines")
    t2, b2 = table("LABSLAUNCH (plate V 120, U 28, T 0.3, heading 20; lines -12 / 0 / +12 across the plate)", lres, "3 lines")
    txt += t1 + [""] + t2
    # LabsLaunch: the room after each landing (to the first solid thing on the line, inside the dump)
    runs = [r["run"] for r in lres["rows"] if r["run"] is not None]
    txt.append(f"   LabsLaunch: clear grass after the landing: {('at least ' + str(min(runs))) if runs else 'to the dump edge on every line'}; the dump ends about 440 along the line")
    far = max(r["s"] for r in dres["rows"] if r["s"] is not None)
    txt.append(f"   GardenDeck: the farthest touchdown {far:.0f} along (the field's south building at about 335 along)")
    open(os.path.join(MX, "reports", "J2_flights.txt"), "w", encoding="utf-8").write("\n".join(txt) + "\n")
    json.dump({"GardenDeck": dres, "LabsLaunch": lres}, open(os.path.join(MX, "reports", "J2_flights.json"), "w", encoding="utf-8"))
    print("\n".join(txt))
    if b1 or b2:
        print("NOT LANDING:", [(r["v"], r["boost"], r["tc"], r["how"], r["on"]) for r in b1 + b2])
        sys.exit(1)
