# f5_built.py (F5 phase 2, 2026-11-24): the flights over what 82_jump_fixes.lua would lay (its own plan, written by
# checks/F5_built.luau to reports/F5_built_specs.json) plus what stays of each piece in the dump; reports/F5_built.png;
# reports/F5_built_flights.txt. Exits 1 if an entry speed in the design range does not land under the design limit.
import os, sys, json, math
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import f5_geom as g
from PIL import Image, ImageDraw, ImageFont

MX = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SPECS = json.load(open(os.path.join(MX, "reports", "F5_built_specs.json"), encoding="utf-8"))
TUBE = json.load(open(os.path.join(MX, "reports", "F5_tube_check_data.json"), encoding="utf-8"))
U = g.load_units()
LIMIT = 48.0
ENTRIES = {"bay": (60, 80, 100, 130, 160, 200, 240, 280, 310), "gap": (30, 60, 100, 130, 160, 200, 240, 280, 310),
           "glide": (30, 60, 100, 130, 160, 200, 240, 280, 310)}
LANDS = {"bay": {"JumpLanding"}, "gap": {"Table"}, "glide": {"Apron", "Ground"}}


def solid_of_spec(sp):
    cf = sp["cf"]
    k = {"WedgePart": "WedgePart", "Cylinder": "Cylinder"}.get(sp["class"], "Block")
    return g.Solid({"n": sp["name"], "k": k, "cf": cf, "s": sp["size"], "cc": sp["cc"]})


def kept(u, removed):
    out = []
    for p in u["parts"]:
        if not p.get("cc") or p["k"] not in ("Block", "WedgePart", "Cylinder"):
            continue
        par = p.get("p") or ""
        if p["n"] in removed:
            continue
        if "@Boost" in removed and par == "Boost":
            continue
        if "@Boost_F2" in removed and par.startswith("Boost_F2"):
            continue
        out.append(g.Solid(p))
    return out


def ground(y, x, z):
    return g.Solid({"n": "Ground", "k": "Block", "cf": [x, y - 1, z, 1, 0, 0, 0, 1, 0, 0, 0, 1], "s": [4000, 2, 4000], "cc": True})


results, lines, bad = {}, [], 0
for pid, rec in sorted(SPECS.items()):
    if rec["kind"] == "tube":
        continue
    u = U[pid]
    o, dvec = rec["frame"]["o"], rec["frame"]["d"]
    line = g.Line(o[0], o[2], dvec[0], dvec[2])
    sol = kept(u, set(rec["removed"])) + [solid_of_spec(sp) for sp in rec["specs"] if sp["cc"]] + [ground(rec["top"], o[0], o[2])]
    prof = g.Profile(sol, line, -90, 760, 0.5, (-2.5, 0, 2.5))
    zone = [sp for sp in rec["specs"] if sp["name"] == "LaunchZone"][0]
    zs, _ = line.st(zone["cf"][0], zone["cf"][2])
    V, Uu, T = zone["attrs"]["LaunchV"], zone["attrs"]["LaunchU"], zone["attrs"]["LaunchTime"]
    fb = None
    if rec["kind"] == "glide":
        z = [g.Solid(p) for p in u["parts"] if p["n"] == "FloatZone"][0]
        sc, _ = line.st(z.c[0], z.c[2])
        z0 = sc - z.s[2] / 2
        fb = (z0, z0 + rec["zoneLen"], z.c[1] - z.s[1] / 2, z.c[1] + z.s[1] / 2)
    rows = []
    for v in ENTRIES[rec["kind"]]:
        r = g.fly(prof, zs, rec["top"] + 0.04 + 0.05, float(v), 0.0, launch=(V, Uu, T), float_box=fb)
        vn, ang = g.impact(prof, r)
        on = r["part"].name if r["part"] else None
        okk = r["how"] == "top" and on in LANDS[rec["kind"]] and vn <= LIMIT
        if not okk:
            bad += 1
        rows.append({"v": v, "s": r["s"], "vn": vn, "on": on, "ok": okk, "path": [(a, b) for (a, b) in r["path"][::4]] + [(r["s"], r["y"])]})
        lines.append(f"{pid}: in at {v:3d} -> {r['how']} on {on} at {r['s']:6.1f} along, {vn:5.1f} into it {'ok' if okk else 'NOT OK'}")
    results[pid] = {"prof": prof, "rows": rows, "zs": zs, "fb": fb, "rec": rec}
with open(os.path.join(MX, "reports", "F5_built_flights.txt"), "w", encoding="utf-8") as f:
    f.write("\n".join(lines) + f"\nNOT OK: {bad}\n")
print("\n".join(lines))
print("NOT OK:", bad)

# ------------------------------------------------------------------------------------------------- the picture
F = "C:/Windows/Fonts/"
f_title = ImageFont.truetype(F + "arialbd.ttf", 38)
f_head = ImageFont.truetype(F + "arialbd.ttf", 26)
f_txt = ImageFont.truetype(F + "arial.ttf", 19)
f_small = ImageFont.truetype(F + "arial.ttf", 17)
BG, PANEL, INK, GREY = (246, 244, 239), (252, 251, 248), (34, 36, 42), (115, 117, 123)
NEWC = (40, 150, 85)
COL = {"Apron": (168, 168, 166), "Ground": (196, 190, 172), "JumpLanding": (150, 104, 70), "JumpLandingBack": (150, 104, 70), "Table": (88, 92, 104),
       "Barrier": (110, 110, 112), "LaunchPlate": (40, 190, 225), "Rim": (255, 150, 40)}
W = 2600
img = Image.new("RGB", (W, 2700), BG)
d = ImageDraw.Draw(img)


def text(xy, s, font=f_txt, fill=INK, anchor="la"):
    d.text(xy, s, font=font, fill=fill, anchor=anchor)


def side(x, y, w, h, pid, s0, s1, ymax, title, note):
    R = results[pid]
    prof = R["prof"]
    k = min(w / (s1 - s0), h / (ymax + 2))
    d.rectangle([x, y, x + w, y + h], fill=PANEL, outline=(200, 198, 190))

    def P(s, yy):
        return (x + (s - s0) * k, y + h - (yy - R["rec"]["top"] + 2) * k)
    newnames = {sp["name"] for sp in R["rec"]["specs"]}
    for i in range(0, prof.n, 2):
        s = prof.s0 + i * prof.step
        if not (s0 <= s <= s1):
            continue
        for (a, b, so) in prof.cols[i]:
            a2, b2 = max(a, R["rec"]["top"] - 2), min(b, R["rec"]["top"] + ymax)
            if b2 <= a2:
                continue
            c = COL.get(so.name, (150, 150, 150))
            if so.name in ("JumpLandingBack",):
                c = (60, 150, 90)
            xa, yb = P(s - 1, a2)
            xb, yt = P(s + 1, b2)
            d.rectangle([xa, yt, xb, yb], fill=c)
    if R["fb"]:
        fb = R["fb"]
        a = P(fb[0], fb[3])
        b = P(fb[1], fb[2])
        d.rectangle([a[0], a[1], b[0], b[1]], outline=(120, 170, 230), width=2)
        text((a[0] + 6, b[1] - 24), f"low gravity, {fb[1] - fb[0]:.0f} long", f_small, (80, 130, 200))
    # rings (gap / glide)
    acc = {}
    for p in U[pid]["parts"]:
        if p["n"] == "Ring" and p.get("p"):
            acc.setdefault(p["p"], []).append(p["cf"][:3])
    o, dv = R["rec"]["frame"]["o"], R["rec"]["frame"]["d"]
    for pts in acc.values():
        mx = sum(q[0] for q in pts) / len(pts)
        my = sum(q[1] for q in pts) / len(pts)
        mz = sum(q[2] for q in pts) / len(pts)
        s = (mx - o[0]) * dv[0] + (mz - o[2]) * dv[2]
        cxx, cyy = P(s, my)
        d.ellipse([cxx - 4, cyy - 12 * k, cxx + 4, cyy + 12 * k], outline=(70, 170, 225), width=3)
    zx = P(R["zs"] - 12, R["rec"]["top"])
    zx2 = P(R["zs"] + 12, R["rec"]["top"])
    d.rectangle([zx[0], zx[1] - 5, zx2[0], zx[1] + 1], fill=COL["LaunchPlate"])
    picks = [r for r in R["rows"] if r["v"] in (ENTRIES[R["rec"]["kind"]][0], 160, 310)]
    cols = [(30, 145, 65), (30, 120, 180), (120, 60, 170)]
    for i, r in enumerate(picks):
        q = [P(a, b) for (a, b) in r["path"] if s0 <= a <= s1]
        if len(q) > 1:
            d.line(q, fill=cols[i], width=4, joint="curve")
            ex, ey = q[-1]
            d.ellipse([ex - 6, ey - 6, ex + 6, ey + 6], fill=cols[i])
        text((x + 16, y + 44 + i * 24), f"in at {r['v']}: lands {r['vn']:.0f} into the {r['on']}" + ("" if r["ok"] else "  (NOT OK)"), f_small, cols[i])
    text((x + 16, y + 12), title, f_head, NEWC)
    sb = 50 * k
    d.line([x + w - 340 - sb, y + 22, x + w - 340, y + 22], fill=INK, width=3)
    text((x + w - 330, y + 12), "50 studs, to scale both ways", f_small, GREY)
    yy = y + h + 8
    for s in note:
        text((x, yy), s, f_small)
        yy += 23
    return yy


text((40, 26), "F5 PHASE 2: WHAT 82_jump_fixes.lua LAYS (its own plan, offline), and the flights over it", f_title)
text((40, 76), "From reports\\F5_built_specs.json (82's planBay / planGap / planGlide / planTube run in Lune on the dump's pieces) + what stays of each piece. "
     "Flights: gravity 90, the LAUNCH push mirrored.", f_txt, GREY)
y = 120
D = SPECS["StuntBaysmain/jump_07"]
y1 = side(40, y, 1240, 300, "StuntBaysmain/jump_07", -90, 430, 40, "BAY JUMP (jump_07; jump_08 the same)",
          ["Out: Kicker, MegaLanding (records). New: plate 40 before the old kicker (LaunchV 150, U 44, T 0.4, MinSpeed 60),",
           "landing wedge 16.23 high, 140 long (6.6 deg, solid), back wedge 12 deg (green). Approach pad moved to 270 along."])
y2 = side(1320, y, 1240, 300, "RoadStuntsmain/gapjump_1", -90, 430, 40, "GAP JUMP (gapjump_1; gapjump_2 the same)",
          ["Out: the curved kicker (3 parts) and its Lip. New: plate 16 before the kicker's middle (LaunchV 160, U 40, T 0.3).",
           "Table and rings stay; GapJump gate 1 lowered to 8 over the apron (the arc passes it at 3-9)."])
y = max(y1, y2) + 24
y3 = side(40, y, 2520, 300, "RoadStuntsmain/glide_1", -90, 700, 70, "GLIDE (glide_1; glide_2 the same)",
          ["Out: the kicker (3 parts), its Lip, the three Boost pads. New: plate 16 before the kicker (LaunchV 115, U 40, T 0.4); the FloatZone 220 -> 460 long",
           "(same start; its far frame of 3 lit bars moved 240 on). The rings stay."])
y = y3 + 24
# the tunnel bays: what is laid (from above, tunnel_06), the gates before / after (end view), the corkscrew (unrolled)
text((40, y), "TUNNEL BAYS (tunnel_05 North Spur, tunnel_06 Halo Spur): StickGuide = \"tube\" on the 20 panels, a lead wedge at each mouth, the six gates upright, the pad out", f_head)
y += 40
# end view of the tube with the gates before / after
rec = SPECS["StuntBaysmain/tunnel_06"]
cx, cy, sc = 340, y + 260, 3.4
d.rectangle([40, y, 640, y + 520], fill=PANEL, outline=(200, 198, 190))
text((56, y + 12), "End view (looking along the tube)", f_head, INK)
axis_x = 10870.0
axis_y = 34.6
for p in U["StuntBaysmain/tunnel_06"]["parts"]:
    if p["n"] == "TunnelPanel":
        so = g.Solid(p)
        px, py = so.c[0] - axis_x, so.c[1] - axis_y
        hw = so.s[0] / 2
        ex, ey = so.X[0], so.X[1]
        a = (cx + (px - ex * hw) * sc, cy - (py - ey * hw) * sc)
        b = (cx + (px + ex * hw) * sc, cy - (py + ey * hw) * sc)
        d.line([a, b], fill=(70, 72, 78), width=6)


def gate_poly(cfc, size, color, width):
    c0 = (cfc[0], cfc[1])
    X = (cfc[3], cfc[6])
    Yv = (cfc[4], cfc[7])
    hx, hy = size[0] / 2, size[1] / 2
    pts = []
    for sx, sy in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
        wx = c0[0] + X[0] * hx * sx + Yv[0] * hy * sy - axis_x
        wy = c0[1] + X[1] * hx * sx + Yv[1] * hy * sy - axis_y
        pts.append((cx + wx * sc, cy - wy * sc))
    d.polygon(pts, outline=color, width=width)


for gt in rec["gates"]:
    if gt["name"] in ("Gate2",):
        gate_poly(gt["was"], gt["size"], (210, 60, 60), 2)
        gate_poly(gt["now"], gt["size"], NEWC, 3)
text((56, y + 470), "Gate 2 (the top one a WALL RIDE must pass): red as 74 made it", f_small, (210, 60, 60))
text((56, y + 492), "(rolled 18 deg), green upright as the Stunt Park's.", f_small, NEWC)
# the corkscrew, unrolled, from the Lune check over the real panel frames
x0, w0, h0 = 680, 1880, 520
d.rectangle([x0, y, x0 + w0, y + h0], fill=PANEL, outline=(200, 198, 190))
text((x0 + 16, y + 12), "Inside, unrolled (checks\\F5_tube_check.luau over the dump's panels, hands off): along the tube ->, round the tube ^", f_head, INK)
px0, py0, pw, ph = x0 + 120, y + 60, w0 - 520, h0 - 100
for deg, lab in ((0, "floor"), (90, "right wall"), (180, "ceiling"), (270, "left wall"), (360, "floor")):
    yy = py0 + ph - deg / 360 * ph
    d.line([px0, yy, px0 + pw, yy], fill=(225, 222, 214), width=1)
    text((px0 - 8, yy - 10), lab, f_small, GREY, anchor="ra")
cols = {80: (30, 145, 65), 150: (30, 120, 180), 200: (120, 60, 170), 240: (200, 110, 20), 310: (200, 50, 50)}
k = 0
for r in TUBE["StuntBaysmain/tunnel_06"]:
    if r["steer"] or r["psi"] != 0 or r["v"] not in cols:
        continue
    pts = [(px0 + tr["s"] / 360 * pw, py0 + ph - (tr["deg"] % 360) / 360 * ph) for tr in r["track"]]
    seg = []
    for p in pts:
        if seg and abs(p[1] - seg[-1][1]) > ph / 2:
            if len(seg) > 1:
                d.line(seg, fill=cols[r["v"]], width=4)
            seg = []
        seg.append(p)
    if len(seg) > 1:
        d.line(seg, fill=cols[r["v"]], width=4)
    text((px0 + pw + 20, py0 + 10 + k * 26), f"in at {r['v']}: {r['turns']:.2f} turns, {r['exitH']:.1f} up at the far mouth", f_small, cols[r["v"]])
    k += 1
text((px0 + pw + 20, py0 + 10 + k * 26 + 10), "Straight in faster than 215: no turn fits:", f_small, INK)
text((px0 + pw + 20, py0 + 10 + k * 26 + 32), "straight through on the floor.", f_small, INK)
text((px0 + pw + 20, py0 + 10 + k * 26 + 64), "Steering held: no guide (as today).", f_small, INK)
text((px0 + pw + 20, py0 + 10 + k * 26 + 86), "Under 80: no guide (as today).", f_small, INK)
text((px0, py0 + ph + 8), "mouth", f_small, GREY)
text((px0 + pw, py0 + ph + 8), "far mouth", f_small, GREY, anchor="ra")
y += h0 + 20
lw = [sp for sp in rec["specs"] if sp["name"] == "TubeLead"]
text((40, y), f"Lead wedges: {len(lw)} per tunnel, {lw[0]['size'][0]:.0f} wide, the floor's 0.23 step taken over 10 studs (+ 0.6 sunk). "
     f"Flights over the built pieces: {sum(len(v['rows']) for v in results.values())} runs, {bad} not landing under {LIMIT:.0f}.", f_txt)
img = img.crop((0, 0, W, y + 50))
img.save(os.path.join(MX, "reports", "F5_built.png"))
print("saved", img.size)
sys.exit(1 if bad else 0)
