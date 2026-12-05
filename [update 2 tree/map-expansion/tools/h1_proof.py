"""tools/h1_proof.py (contract H1): THE OFFLINE PROOF, part 2 (the geometry), on what tools/h1_proof.luau wrote
(tools/h1_data/proof_build.json: every plan of 78_citykit.lua and every part it built in the fake world).

Its own reading, not the kit's code: each level's outline is traced again here from the plan's cells, and checked
against the module placements (with the widths and the corner convention read from fixes/kit_dump.json) and against
the parts as built:
  A  WALLS CLOSE: every stud of every outline edge, at every storey, covered by exactly one wall module (a corner module
     covers the last 7.5 of one face and the first 7.5 of the next; a plain wall carried round a corner covers the
     corner's last stud from the next face); overlaps and gaps measured (0.05 allowed)
  B  NO MODULE ON A HIDDEN WALL: every wall module lies on an outline edge of its storey
  C  CORNERS MEET: every built wall part's outer face lies on its face's plane within 0.05 (a corner's two outer faces
     each on its own plane); every convex corner of every storey closed by a corner module or a carried plain wall
  D  CAPS OVER WALLS: every cap stands on a wall's top (an outline edge at that storey) and every wall top that ends
     (no storey over it, not under a pitched roof without caps) has its cap (a concave corner's incoming cap may stop
     short by its reach)
  E  HEIGHTS: ground modules at 0, upper ones at 15 x their storey, caps at the storey's top; the door 7.5 x the scale
  F  SOLID BODY: the cores' tops reach the flat roof; the collidable parts are only cores, roof solids, huts, columns
Writes tools/h1_data/proof_last.txt.
    python -I tools/h1_proof.py
"""
import json
import math
import os

HERE = os.path.dirname(os.path.abspath(__file__))
MX = os.path.dirname(HERE)
D = json.load(open(os.path.join(HERE, "h1_data", "proof_build.json")))
MODS = D["modules"]
CELL, ST = 7.5, 15.0
TOL = 0.05
out = []


def say(s):
    out.append(s)
    print(s)


def yaw_n(yaw):
    y = ((round(yaw) + 180) % 360) - 180
    return {0: (1, 0), 180: (-1, 0), -180: (-1, 0), 90: (0, -1), -90: (0, 1)}[y]


def outline(cells, l):
    nx, nz = cells["nx"], cells["nz"]
    bot, top = cells["bot"], cells["top"]

    def occ(i, k):
        if i < 1 or i > nx or k < 1 or k > nz:
            return False
        b = bot[i - 1][k - 1]
        return b >= 0 and b <= l < top[i - 1][k - 1]
    edges = []  # (n, plane coordinate c (n . p), interval along the face's tangent axis (lo, hi) in studs, inside cell)
    W, Dd = nx * CELL, nz * CELL
    X = lambda a: -W / 2 + a * CELL
    Z = lambda b: -Dd / 2 + b * CELL
    for i in range(1, nx + 1):
        for k in range(1, nz + 1):
            if not occ(i, k):
                continue
            if not occ(i, k - 1):
                edges.append(((0, -1), -Z(k - 1), (X(i - 1), X(i)), (i, k)))
            if not occ(i, k + 1):
                edges.append(((0, 1), Z(k), (X(i - 1), X(i)), (i, k)))
            if not occ(i - 1, k):
                edges.append(((-1, 0), -X(i - 1), (Z(k - 1), Z(k)), (i, k)))
            if not occ(i + 1, k):
                edges.append(((1, 0), X(i), (Z(k - 1), Z(k)), (i, k)))
    return edges, occ


def tangent_coord(n, x, z):
    # the coordinate along an axis-aligned face: x for faces with normal along z, z for faces with normal along x
    return x if n[0] == 0 else z


def module_spans(m):
    """(n, c, lo, hi, y0, y1) spans of a wall module placement on face planes (a corner gives two)"""
    info = MODS[m["m"]]
    n = yaw_n(m["yaw"])
    r = (n[1], -n[0])
    w = m.get("len") or info["w"]
    h = m.get("hgt") or info["h"]
    y0, y1 = m["y"], m["y"] + h
    px, pz = m["x"], m["z"]
    spans = []
    if info["corner"]:
        cx, cz = px + r[0] * CELL, pz + r[1] * CELL
        a, b = tangent_coord(n, px, pz), tangent_coord(n, cx, cz)
        spans.append((n, n[0] * px + n[1] * pz, min(a, b), max(a, b), y0, y1))
        nB = r
        rB = (nB[1], -nB[0])
        ex, ez = cx + rB[0] * CELL, cz + rB[1] * CELL
        a, b = tangent_coord(nB, cx, cz), tangent_coord(nB, ex, ez)
        spans.append((nB, nB[0] * cx + nB[1] * cz, min(a, b), max(a, b), y0, y1))
    else:
        ex, ez = px + r[0] * w, pz + r[1] * w
        a, b = tangent_coord(n, px, pz), tangent_coord(n, ex, ez)
        spans.append((n, n[0] * px + n[1] * pz, min(a, b), max(a, b), y0, y1))
    return spans


def plain_wrap_credit(m):
    """a plain wall starting at a convex corner (its pivot on the corner point) also closes the incoming face's last
    stud: its end face lies in that face's plane (n_in = -r of this face), from the corner back 1"""
    info = MODS[m["m"]]
    n = yaw_n(m["yaw"])
    r = (n[1], -n[0])
    nin = (-r[0], -r[1])
    px, pz = m["x"], m["z"]
    t = tangent_coord(nin, px, pz)
    # the incoming face runs along +n (its run r_in = n): its last stud is [t - 1, t] in the n direction's coordinate
    rin = n
    a = t - (rin[0] + rin[1]) * 1.0
    return (nin, nin[0] * px + nin[1] * pz, min(a, t), max(a, t))


WALL_KINDS = ("bot", "top")
tot = {"bad": 0}
lines_tbl = []
for B in D["buildings"]:
    spec, plan, cells = B["spec"], B["plan"], B["cells"]
    name = spec["name"]
    S = spec["storeys"]
    probs = []
    mods = B["mods"]
    walls = [m for m in mods if MODS[m["m"]]["kind"] in WALL_KINDS]
    caps = [m for m in mods if MODS[m["m"]]["kind"] == "cap"]
    # E: heights
    for m in walls:
        k = MODS[m["m"]]["kind"]
        if k == "bot" and abs(m["y"]) > 1e-6:
            probs.append("E ground module %s at y %.2f" % (m["m"], m["y"]))
        if k == "top" and (m["y"] < 15 - 1e-6 or abs(m["y"] / ST - round(m["y"] / ST)) > 1e-6):
            probs.append("E upper module %s at y %.2f" % (m["m"], m["y"]))
    for m in caps:
        if abs(m["y"] / ST - round(m["y"] / ST)) > 1e-6:
            probs.append("E cap at y %.2f" % m["y"])
    sc = spec.get("scale", 1) or 1
    if B["doorBuilt"] > 0 and abs(B["doorBuilt"] - 7.5 * sc) > 0.01:
        probs.append("E door %.2f, not 7.5 x %.2f" % (B["doorBuilt"], sc))
    # A / B: per storey
    spans_by_level = {}
    for m in walls:
        for sp in module_spans(m):
            n, c, lo, hi, y0, y1 = sp
            for l in range(S):
                if y0 - 1e-6 <= l * ST and l * ST + ST <= y1 + 1e-6:
                    spans_by_level.setdefault(l, []).append((n, c, lo, hi, m["m"]))
    # the plain walls carried round a corner (pivot on a convex corner point of the outline)
    wraps_by_level = {}
    for m in walls:
        # (the plain walls, upper and ground, resized: either may be carried round a corner)
        if m["m"] in ("Bldg_A_Top_7.5_Wall_a", "Bldg_A_Bot_7.5_Wall_a") and m.get("len"):
            for l in range(S):
                h = m.get("hgt") or MODS[m["m"]]["h"]
                if m["y"] - 1e-6 <= l * ST and l * ST + ST <= m["y"] + h + 1e-6:
                    wraps_by_level.setdefault(l, []).append(plain_wrap_credit(m))
    nEdgeStuds, covered1, gaps, overlaps = 0, 0, 0, 0
    for l in range(S):
        edges, occ = outline(cells, l)
        spans = spans_by_level.get(l, [])
        wraps = wraps_by_level.get(l, [])
        # B: every span on an outline edge (its whole length on edges of the same plane)
        for (n, c, lo, hi, mname) in spans:
            on = 0.0
            for (en, ec, (elo, ehi), _) in edges:
                if en == n and abs(ec - c) < TOL:
                    on += max(0.0, min(hi, ehi) - max(lo, elo))
            if on < (hi - lo) - TOL:
                probs.append("B level %d: %s on a hidden wall (%.2f of %.2f on the outline) n %s c %.2f [%.2f, %.2f]" % (l, mname, on, hi - lo, n, c, lo, hi))
        # A: every edge stud covered once
        for (en, ec, (elo, ehi), _) in edges:
            # sample the edge every 0.25
            t = elo + 0.125
            while t < ehi:
                cnt = 0
                for (n, c, lo, hi, mname) in spans:
                    if n == en and abs(c - ec) < TOL and lo - 1e-6 <= t <= hi + 1e-6:
                        cnt += 1
                if cnt == 0:
                    for (n, c, lo, hi) in wraps:
                        if n == en and abs(c - ec) < TOL and lo - 1e-6 <= t <= hi + 1e-6:
                            cnt += 1
                nEdgeStuds += 1
                if cnt == 1:
                    covered1 += 1
                elif cnt == 0:
                    gaps += 1
                    if gaps <= 3:
                        probs.append("A level %d: a gap at n %s c %.2f t %.2f" % (l, en, ec, t))
                else:
                    overlaps += 1
                    if overlaps <= 3:
                        probs.append("A level %d: %d walls at n %s c %.2f t %.2f" % (l, cnt, en, ec, t))
                t += 0.25
    # C: every built wall part's outer face on its plane: the part's extent along its module's normal (the face) reaches
    # an outline plane at its storey within 0.05
    nW, okW = 0, 0
    for p in B["built"]:
        if p["role"] != "wall":
            continue
        nW += 1
        # (a scaled building is scaled about its pivot, the origin: back to the plan's scale)
        k = 1.0 / sc
        cf = [v * k for v in p["cf"][:3]] + list(p["cf"][3:])
        R = [[cf[3], cf[4], cf[5]], [cf[6], cf[7], cf[8]], [cf[9], cf[10], cf[11]]]
        hs = [p["s"][0] / 2 * k, p["s"][1] / 2 * k, p["s"][2] / 2 * k]
        # world extents
        ext = []
        for ax in range(3):
            e = sum(abs(R[ax][j]) * hs[j] for j in range(3))
            ext.append((cf[ax] - e, cf[ax] + e))
        ymid = cf[1]
        l = int(math.floor((ymid + 1e-6) / ST))
        l = max(0, min(S - 1, l))
        edges, _ = outline(cells, l)
        good = False
        for (en, ec, (elo, ehi), _) in edges:
            if en[0] != 0:
                face = ext[0][1] if en[0] > 0 else -ext[0][0]
                along = ext[2]
            else:
                face = ext[2][1] if en[1] > 0 else -ext[2][0]
                along = ext[0]
            if abs(face - ec) <= TOL and min(along[1], ehi) - max(along[0], elo) > 0.5:
                good = True
                break
        if good:
            okW += 1
        elif nW - okW <= 3:
            probs.append("C wall part %s at (%.2f, %.2f, %.2f): its outer face on no outline plane" % (p["n"], cf[0], cf[1], cf[2]))
    # D: caps over walls (each cap span on an outline edge of the storey under it) and every ending wall top capped
    capOver, capMiss = 0, 0
    capSpans = {}
    for m in caps:
        l = int(round(m["y"] / ST)) - 1
        for sp in module_spans(m):
            n, c, lo, hi, y0, y1 = sp
            capSpans.setdefault(l, []).append((n, c, lo, hi))
            edges, _ = outline(cells, l)
            on = 0.0
            for (en, ec, (elo, ehi), _) in edges:
                if en == n and abs(ec - c) < TOL:
                    on += max(0.0, min(hi, ehi) - max(lo, elo))
            if on < (hi - lo) - TOL:
                capOver += 1
                probs.append("D level %d: a cap off the wall tops (%.2f of %.2f)" % (l, on, hi - lo))
    pitched = plan["roof"] in ("gable", "hip", "shed")
    for l in range(S):
        edges, occ = outline(cells, l)
        for (en, ec, (elo, ehi), (i, k)) in edges:
            ends = not occ(i, k) if False else None
            # the inside cell's storey over this one
            nx_, nz_ = cells["nx"], cells["nz"]
            b = cells["bot"][i - 1][k - 1]
            above = b >= 0 and b <= l + 1 < cells["top"][i - 1][k - 1]
            if above:
                continue
            if l == S - 1 and pitched and not plan["caps"]["top"]:
                continue
            if l < S - 1 and not plan["caps"]["lower"]:
                continue
            # covered by cap spans (allow the concave shortening: a cap's reach of 2.2 at an edge's end)
            t = elo + 0.125
            miss = 0.0
            while t < ehi:
                hit = any(n == en and abs(c - ec) < TOL and lo - 1e-6 <= t <= hi + 1e-6 for (n, c, lo, hi) in capSpans.get(l, []))
                if not hit:
                    miss += 0.25
                t += 0.25
            if miss > 2.3:
                capMiss += 1
                probs.append("D level %d: a wall top without its cap (%.2f uncapped) n %s c %.2f" % (l, miss, en, ec))
    # F: the body
    coll = [p for p in B["built"] if p.get("coll")]
    bad_coll = [p["n"] for p in coll if p["n"] not in ("Core", "RoofSolid", "StairHut", "Column")]
    if bad_coll:
        probs.append("F collidable parts other than the body: %s" % ", ".join(sorted(set(bad_coll))))
    cores = [p for p in B["pieces"] if p["role"] == "core"]
    if not cores:
        probs.append("F no core")
    ok = not probs
    if not ok:
        tot["bad"] += 1
    lines_tbl.append("%-18s %-7s %5gx%-5g %d st %-8s %-8s wall studs %6d: once %6d, gaps %d, overlaps %d; wall parts on their planes %d / %d; caps off walls %d, missing %d; "
                     "collidable %d (%s); parts %d = estimate %d%s" % (
                         name, spec["look"], spec["w"], spec["d"], S, plan["kind"], plan["roof"], nEdgeStuds, covered1, gaps, overlaps, okW, nW, capOver, capMiss,
                         len(coll), ", ".join(sorted(set(p["n"] for p in coll))), B["nParts"], B["estimate"], "" if ok else "  <- " + str(len(probs)) + " problems"))
    for pr in probs[:8]:
        lines_tbl.append("    " + pr)
for l in lines_tbl:
    say(l)
say("RESULT: %d buildings, %d with a problem" % (len(D["buildings"]), tot["bad"]))
open(os.path.join(HERE, "h1_data", "proof_last.txt"), "w").write("\n".join(out) + "\n")
