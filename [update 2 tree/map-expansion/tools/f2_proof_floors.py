# (contract F2) the FLOORS part of tools/f2_proof.py, spliced in by tools/f2_splice.py. Kept as its own file so the
# splice is exact; it is not run on its own.
# =====================================================================================================================
# 2. FLOORS: the corner polygons against the slip pieces as the slip builder lays them from TODAY's road data (the
# open-mouth run lays them all anew: at the nine stub joins the four-lane change moved the ramps' road ends 4 studs);
# no overlap with a slip lane; every point of each join's interior covered and level
# =====================================================================================================================
floor = Floor(net, rows)  # (BEFORE: the place as dumped)
chords = S.chord_boxes()
rows_no_slip = [r for r in rows if r["k"] != "slip"]
floor_after = Floor(net, rows_no_slip, extra_boxes=chords)  # (AFTER: today's slip pieces)
chord_top = [(b, [tuple(b.to_world((sx * b.s[0] / 2, b.s[1] / 2, sz * b.s[2] / 2))[[0, 2]]) for sx, sz in ((-1, -1), (1, -1), (1, 1), (-1, 1))]) for b in chords]
ccell = collections.defaultdict(list)
for i, (b, fp) in enumerate(chord_top):
    xs = [p[0] for p in fp]
    zs = [p[1] for p in fp]
    for cx in range(int(math.floor(min(xs) / 32)), int(math.floor(max(xs) / 32)) + 1):
        for cz in range(int(math.floor(min(zs) / 32)), int(math.floor(max(zs) / 32)) + 1):
            ccell[(cx, cz)].append(i)


def near_chords(x, z):
    out = set()
    for dx in (-1, 0, 1):
        for dz in (-1, 0, 1):
            out |= set(ccell.get((int(math.floor(x / 32)) + dx, int(math.floor(z / 32)) + dz), []))
    return out


def on_chord(x, z):
    return any(G.point_in_poly(x, z, chord_top[i][1]) for i in near_chords(x, z))


say("FLOORS (73's own corner polygons, tools/f2_data/corners.json; the slip pieces as laid from today's road data: %d, of which the dump holds %d)" % (len(chords), len(slipbox)))
# the builder's live test (73 disagree()): along each near-edge segment, 0.3 into the corner no slip piece, 0.3 across
# its edge a slip piece; a corner where half its segments or more disagree is left
kept, skipped = [], []
for s in corners:
    for c in s["corners"]:
        if "poly" not in c:
            continue
        P = [np.array([p[0], p[2]]) for p in c["poly"]]
        apex = P[-1]
        bad = n = 0
        for k in range(len(P) - 2):
            a, b = P[k], P[k + 1]
            if np.linalg.norm(b - a) < 1:
                continue
            n += 1
            m = (a + b) / 2
            d = (b - a) / np.linalg.norm(b - a)
            nn = np.array([-d[1], d[0]])
            if (apex - m) @ nn < 0:
                nn = -nn
            q_in, q_out = m + nn * 0.3, m - nn * 0.3
            if on_chord(q_in[0], q_in[1]) or not on_chord(q_out[0], q_out[1]):
                bad += 1
        rec = (s["key"], c, bad, n)
        if bad > 0 and bad * 2 >= n:
            skipped.append(rec)
        else:
            kept.append(rec)
ncorn = len(kept)
ntri = sum(len(c["poly"]) - 2 for _, c, _, _ in kept)
say("  %d corner polygons, %d laid (%d triangles = %d wedges, %.0f studs^2), %d left by the live test (the slip lane not where the road data puts it): %s"
    % (len(kept) + len(skipped), ncorn, ntri, 2 * ntri, sum(c["area"] for _, c, _, _ in kept), len(skipped), ", ".join("%s %s" % (k, c["kind"]) for k, c, _, _ in skipped) or "none"))
# overlap with today's slip pieces (top faces, exact): butted, never in one plane
worst_ov, tot_ov = 0.0, 0.0
for key, c, _, _ in kept:
    P = [(p[0], p[2]) for p in c["poly"]]
    xs = [p[0] for p in P]
    zs = [p[1] for p in P]
    cand = set()
    for x in np.arange(min(xs), max(xs) + 1, 16):
        for z in np.arange(min(zs), max(zs) + 1, 16):
            cand |= near_chords(x, z)
    ov = sum(G.fan_overlap(P, chord_top[i][1]) for i in cand)
    worst_ov = max(worst_ov, ov)
    tot_ov += ov
say("  corner paving over a slip piece's top face: worst corner %.4f studs^2, all corners %.4f studs^2 (butted to the lanes' edges)" % (worst_ov, tot_ov))
# the road decks' starts past the highway's edge (the dump's decks): the mouth strips
strips = []
for s in net["sides"]:
    J, al, rt, hw, rw = S.side_frame(s)
    out = G.unit(G.flat(N[s["street"]] - J))
    H = J[1] + 0.4
    start = None
    for t in np.arange(hw + 0.05, hw + 4, 0.25):
        p = J + out * t
        f = floor_after.probe(p[0], p[2], H, 0.4, ribbons=False)
        if f:
            start = t
            break
    if start is not None and start > hw + 0.1:
        strips.append((s["node"], s["street"], start - hw))
say("  roads whose deck starts past the highway's edge: %d %s" % (len(strips), ", ".join("%s|%s +%.2f" % st for st in strips) or "(73 measures it in the place: a strip tucked under both decks where one does)"))
corner_polys = collections.defaultdict(list)
for key, c, _, _ in kept:
    corner_polys[key].append(([(p[0], p[2]) for p in c["poly"]], c["top"]))
STEP = 1.0
before_pits = after_pits = pts = 0
worst_after = 0.0
step_worst = 0.0
step_pts = 0
pit_notes = []
for s in net["sides"]:
    key = (s["node"], s["street"])
    k2 = s["node"] + "|" + s["street"]
    J, al, rt, hw, rw = S.side_frame(s)
    H = J[1] + 0.4
    poly = S.INTERIOR[key]
    xs = [p[0] for p in poly]
    zs = [p[1] for p in poly]
    st = [x for x in strips if x[0] == s["node"] and x[1] == s["street"]]
    out = G.unit(G.flat(N[s["street"]] - J))
    for x in np.arange(min(xs), max(xs), STEP):
        for z in np.arange(min(zs), max(zs), STEP):
            if not G.point_in_poly(x, z, poly):
                continue
            q = np.array([x, 0, z]) - J
            if float(q @ rt) < hw + 0.02:
                continue  # (the highway's own deck)
            pts += 1
            f0 = floor.probe(x, z, H, 1.6)
            if f0 is None or f0[0] < H - 0.3:
                before_pits += 1
            f1 = floor_after.probe(x, z, H, 1.6)
            top1 = f1[0] if f1 else None
            for P, ptop in corner_polys.get(k2, []):
                if G.point_in_poly(x, z, P) and (top1 is None or ptop > top1):
                    top1 = ptop
            for (_, _, dt) in st:
                tt = float(q @ out)
                ll = abs(float(q @ G.unit(np.cross(out, [0, 1, 0]))))
                if hw - 0.5 <= tt <= hw + dt + 0.5 and ll <= rw and (top1 is None or H - 0.05 > top1):
                    top1 = H - 0.05
            if top1 is None or top1 < H - 0.3:
                after_pits += 1
                worst_after = max(worst_after, 99 if top1 is None else H - top1)
                if len(pit_notes) < 12:
                    pit_notes.append("    %s at (%.1f, %.1f) s %.1f t %.1f: %s" % (k2, x, z, float(q @ al), float(q @ rt), "no floor" if top1 is None else "%.2f under" % (H - top1)))
            for P, ptop in corner_polys.get(k2, []):
                if G.point_in_poly(x, z, P):
                    for dx, dz in ((STEP, 0), (-STEP, 0), (0, STEP), (0, -STEP)):
                        if not G.point_in_poly(x + dx, z + dz, P):
                            g = floor_after.probe(x + dx, z + dz, H, 0.4)
                            if g:
                                step_pts += 1
                                step_worst = max(step_worst, abs(g[0] - ptop))
say("  each join's interior beyond the highway's deck, every %.1f studs: %d points; BEFORE (as dumped) %d lower than 0.3 under the deck or with no floor; AFTER %d (worst %s)"
    % (STEP, pts, before_pits, after_pits, "no floor" if worst_after >= 99 else "%.2f" % worst_after))
for n in pit_notes:
    say(n)
say("  steps from the paving to a deck or slip piece beside it: %d boundary points, worst %.3f (0.05 at most wanted)" % (step_pts, step_worst))
OUT["floors"] = dict(corners=ncorn, triangles=ntri, wedges=2 * ntri, skipped=len(skipped), strips=len(strips), before_pits=before_pits, after_pits=after_pits, pts=pts)
OUT["corners_kept"] = [k + "|" + c["kind"] for k, c, _, _ in kept]
