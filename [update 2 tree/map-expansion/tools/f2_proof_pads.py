# =====================================================================================================================
# 4. PADS (73 "pads" on the dump's plates; RoadNetwork's lanes as they are today: a highway four lanes of 15, the
# dashed line between a carriageway's two at 16: a 20-wide game pad goes on 16 (spanning both lanes); the loop bays'
# entry pads (LoopEntryPad, 74_stunt_register.lua: loop_01 / loop_02) only get their chevrons where they stand)
# =====================================================================================================================
pads = [b for b in B if b.k == "pad"]
bare = [b for b in pads if b.row.get("chev", 0) == 0 and b.row.get("mx") is not None]
done = [b for b in pads if b.row.get("chev", 0) > 0]
edges = net["edges"]
LANES = dict(count=4, width=15, centre=2)  # (RoadNetwork.Lanes.highway today)


def lane_offset(lane):
    half = LANES["count"] / 2
    lw = LANES["width"]
    c0 = LANES["centre"] / 2 / lw
    if lane > half:
        return (c0 + (lane - half) - 0.5) * lw
    return -((c0 + (half + 1 - lane) - 0.5) * lw)


def lane_lines():
    lw = LANES["width"]
    c0 = LANES["centre"] / 2 / lw
    return [(c0 + k) * lw for k in range(1, LANES["count"] // 2)]


def highway_slot(lat, width):
    s = 1 if lat >= 0 else -1
    if width > LANES["width"] - 1 and lane_lines():
        best = min(lane_lines(), key=lambda l: abs(l - abs(lat)))
        return s * best, "the dashed line at %.1f" % best
    best = min(range(1, LANES["count"] + 1), key=lambda l: abs(lane_offset(l) - lat))
    return lane_offset(best), "lane %d's middle %.1f" % (best, lane_offset(best))


def nearest_edge(p, kind=None):
    best, bd, lat, dirv, w, lanes = None, 1e18, 0, None, 0, 0
    for e in edges:
        if kind and e["kind"] != kind:
            continue
        a, c = N[e["a"]], N[e["b"]]
        if abs(p[0] - a[0]) > 400 and abs(p[0] - c[0]) > 400:
            continue
        d, _ = G.seg_dist2d(p, a, c)
        if d < bd and abs(p[1] - (a[1] + c[1]) / 2) < 12:
            u = G.unit(G.flat(c - a))
            best, bd, dirv, w, lanes = e, d, u, e["width"], e["lanes"]
            lat = float(G.flat(p - a) @ G.unit(np.cross(u, [0, 1, 0])))
    return best, lat, dirv, w, lanes


used = set()
pad_plans = []
for i, p in enumerate(bare):
    if i in used:
        continue
    used.add(i)
    if p.g == "StuntBaysmain" and p.f in ("loop_01", "loop_02"):
        # (in the place these carry LoopEntryPad = true since 74_stunt_register.lua moved them 40 across: chevrons only)
        pad_plans.append(dict(olds=[p], c=p.p.copy(), f=G.unit(G.flat(p.look)), where="loop entry (chevrons where it stands)", size=(p.s[0], p.s[2]), entry=True))
        continue
    partner = None
    for j, q in enumerate(bare):
        if j not in used and q.g == p.g and q.f == p.f and np.linalg.norm(q.p - p.p) < 16 and float(q.look @ p.look) < -0.9:
            partner = j
            break
    c = p.p.copy()
    if partner is not None:
        used.add(partner)
        c = (p.p + bare[partner].p) / 2
    f = G.unit(G.flat(p.look))
    e, lat, dirv, w, lanes = nearest_edge(c, "highway")
    where = "apron"
    if e and abs(lat) < w / 2:
        want, what = highway_slot(lat, p.s[0])
        r = G.unit(np.cross(dirv, [0, 1, 0]))
        c = c + r * (want - lat)
        f = dirv if f @ dirv >= 0 else -dirv
        where = "highway %s, %s (lateral %+.1f -> %+.1f)" % (e["road"], what, lat, want)
    elif partner is not None:
        e2, lat2, dir2, w2, _ = nearest_edge(c)
        if e2 and abs(lat2) < w2 / 2:
            r = G.unit(np.cross(dir2, [0, 1, 0]))
            c = c - r * lat2
            f = dir2 if f @ dir2 >= 0 else -dir2
            where = "%s middle (was %+.2f off)" % (e2["road"], lat2)
    pad_plans.append(dict(olds=[p] + ([bare[partner]] if partner is not None else []), c=c, f=f, where=where, size=(p.s[0], p.s[2])))
# verification: the footprint over a deck at its middle and four corners; the deck's unevenness about the fitted plane;
# on a highway: the 20-wide pad within its carriageway between the centre strip (1) and the edge line (31.5)
in_deck = 0
bad_pad = []
resid_worst = 0.0
strad = 0
for pl in pad_plans:
    c, f = pl["c"], pl["f"]
    r = G.unit(np.cross(f, [0, 1, 0]))
    hx, hz = pl["size"][0] / 2, pl["size"][1] / 2
    pts3 = []
    for ox, oz in ((0, 0), (hx, hz), (-hx, hz), (hx, -hz), (-hx, -hz)):
        q = c + r * ox + f * oz
        g = floor.probe(q[0], q[2], c[1] - 0.1, 1.2)
        pts3.append(None if g is None else (ox, oz, g[0]))
    if all(t is not None for t in pts3):
        in_deck += 1
        A = np.array([[1, x, z] for x, z, _ in pts3])
        y = np.array([t for _, _, t in pts3])
        coef, *_ = np.linalg.lstsq(A, y, rcond=None)
        resid_worst = max(resid_worst, float(np.max(np.abs(y - A @ coef))))
    else:
        bad_pad.append(pl)
    if "highway" in pl["where"]:
        lat_after = float(pl["where"].split("-> ")[1].rstrip(")"))
        lo, hi = abs(lat_after) - hx, abs(lat_after) + hx
        if lo < 1.0 or hi > 31.5:
            strad += 1
merged = sum(1 for pl in pad_plans if len(pl["olds"]) == 2)
entry = sum(1 for pl in pad_plans if pl.get("entry"))
hw_pads = [pl for pl in pad_plans if "highway" in pl["where"]]
say("PADS (the dump's plates; the four-lane highways of today):")
say("  boost plates dumped: %d (%d with chevrons: the game's own six at Map.LoopBoosts, the glide rows' own three; left); bare: %d"
    % (len(pads), len(done), len(bare)))
say("  -> %d: %d pairs on a 28-wide side road merged onto its middle (in the place 68_rural_places.lua has since laid these as 46 game pads: \"pads\" leaves them), %d highway pads on the dashed line between their carriageway's two lanes (16: a 20-wide pad spans both lanes, 6 .. 26), %d on a bay's or stop's apron, %d loop entry pads given their chevrons where they stand"
    % (len(pad_plans), merged, len(hw_pads), sum(1 for pl in pad_plans if pl["where"] == "apron"), entry))
say("  footprint over a deck at the middle and all four corners: %d of %d (%s); the deck about the plate's fitted plane: worst %.3f (the plate's top 0.07 over that plane: 0.03 .. 0.1 holds up to 0.03)"
    % (in_deck, len(pad_plans), ", ".join("(%.0f, %.0f) %s" % (pl["c"][0], pl["c"][2], pl["where"]) for pl in bad_pad) or "none off", resid_worst))
moved = sum(1 for pl in hw_pads if abs(float(pl["where"].split("(lateral ")[1].split(" ->")[0]) - float(pl["where"].split("-> ")[1].rstrip(")"))) > 0.05)
say("  highway pads moved across onto 16: %d of %d (59_fun.lua laid them at 16.5, the old six-lane middle); over the centre strip or the edge line after: %d" % (moved, len(hw_pads), strad))
OUT["pads"] = [dict(c=[float(v) for v in pl["c"]], f=[float(v) for v in pl["f"]], where=pl["where"], olds=[[float(v) for v in o.p] for o in pl["olds"]]) for pl in pad_plans]
