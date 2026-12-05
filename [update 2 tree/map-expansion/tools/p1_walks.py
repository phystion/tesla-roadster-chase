# P1 (walking people in every city), 2026-11-24. PEDS EVERYWHERE 2026-11-24.
# The generator of Shared/PedWalks (fixes/stage_peds/src/Shared/PedWalks.lua): which chains the people of each city walk,
# each side's sidewalk width, and each city's head count. From DATA, never by hand:
#   tools/p1_data/chains.json + sides.json  (p1_sides.py / p1_chains.py: the measured sidewalk parts against the roads)
#   tools/p1_data/proof_off.json            (p1_proof.py: legs whose real walking line leaves the parts, or whose height
#                                             is off, found on the built plan: taken out per chain edge and side)
#   tools/p1_data/walked.json               (p1_peds.luau build: each group's walked length -> its head count at the
#                                             core's density; absent = 1 each, the first pass)
# Rules (the contract's question 1; numbers mine):
#   * a chain side is a candidate when its sidewalk run starting at the kerb covers SHARE_MIN of its samples outside the
#     junction mouths and stands KERB_LO .. KERB_HI over the road (a kerb: a part over or under the street, a tunnel's
#     walk under it, is not its sidewalk); width = the run's outer edge from the kerb (median), clamped W_MIN .. W_MAX
#   * an edge of it whose own samples are covered less than EDGE_MIN goes in that side's `off` list
#   * tunnels' walkways are not city sidewalks (p1_geom CITY_OF_FOLDER), so nothing is walked in a tunnel
#   * a group per city, fixed ids (a ped's id = id x 1000 + i), seed PedConfig.Seed + id
#   python -I p1_walks.py            (writes the staged PedWalks.lua and prints the table)
import json
import math
import os
import re
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import p1_geom

HERE = os.path.dirname(os.path.abspath(__file__))
MX = os.path.normpath(os.path.join(HERE, ".."))
OUT = os.path.join(MX, "fixes", "stage_peds", "src", "Shared", "PedWalks.lua")

SHARE_MIN = 0.6
EDGE_MIN = 0.9
KERB_LO, KERB_HI = 0.2, 0.6
W_MIN, W_MAX = 6.0, 16.0
CORE_COUNT = 90  # PedConfig.Count (group 0's people)
SEED = 20261120  # PedConfig.Seed
CITY_IDS = [("Jackpot City", 1), ("Neon Harbor", 2), ("Coral Key", 3), ("Summit City", 4), ("Cloud Nine", 5), ("West Town", 6), ("North Town", 7), ("East Town", 8), ("Halo City", 9)]
# (ROUND 6, contract P1b: 9 = Halo City, its Double Helix district's sidewalks)


def side_ok(r):
    # a chain side the people may walk (its sidewalk run at the kerb, at kerb level, a street)
    return bool(r["city"]) and r["share"] >= SHARE_MIN and r["kerb"] is not None and KERB_LO <= r["kerb"] <= KERB_HI and r["kind"] != "highway"


def width_of(r):
    return max(W_MIN, min(W_MAX, round((r["inner"] + r["width"]) * 2) / 2))


def main():
    with open(os.path.join(HERE, "p1_data", "chains.json"), encoding="utf-8") as f:
        rows = json.load(f)
    with open(os.path.join(HERE, "p1_data", "sides.json"), encoding="utf-8") as f:
        sides = json.load(f)
    net = p1_geom.load_net()
    chainNodes = {c["name"]: c["nodes"] for c in net["chains"]}
    edgeByIndex = {str(e["index"]): e for e in net["edges"]}
    proofOff, noCorner, noCross = {}, {}, {}
    p = os.path.join(HERE, "p1_data", "proof_off.json")
    if os.path.exists(p):
        with open(p, encoding="utf-8") as f:
            pf = json.load(f)
        proofOff = pf["legs"]  # "chain|side" -> [edge positions]
        noCorner = pf["noCorner"]  # group id (text) -> ["node>a>b"]
        noCross = pf["noCross"]  # group id (text) -> ["node>other"]
    xshift = {}
    p = os.path.join(HERE, "p1_data", "xshift.json")
    if os.path.exists(p):
        with open(p, encoding="utf-8") as f:
            xshift = json.load(f)  # group id (text) -> { "node>other" -> studs along the leg } (p1_xshift.py)
    walked = {}
    p = os.path.join(HERE, "p1_data", "walked.json")
    if os.path.exists(p):
        with open(p, encoding="utf-8") as f:
            walked = json.load(f)
    # an edge's position in its chain (1-based, the chain's own order)
    posOf = {}
    for e in net["edges"]:
        nodes = chainNodes.get(e["road"])
        if not nodes:
            continue
        for i in range(len(nodes) - 1):
            if (nodes[i] == e["a"] and nodes[i + 1] == e["b"]) or (nodes[i] == e["b"] and nodes[i + 1] == e["a"]):
                posOf[str(e["index"])] = (i + 1, nodes[i] == e["a"])
                break
    groups = {}
    stats = {"sides": 0, "offEdges": 0, "proofOff": 0}
    # ROUND 3 (PEDS EVERYWHERE 2026-11-24): each chain side's walking band clear of the kerb furniture (p1_bands.py)
    bands = {}
    p = os.path.join(HERE, "p1_data", "bands.json")
    if os.path.exists(p):
        with open(p, encoding="utf-8") as f:
            bands = json.load(f)
    stats["bandOff"] = 0
    for r in rows:
        city = r["city"]
        if not side_ok(r):
            continue
        w = width_of(r)
        g = groups.setdefault(city, {})
        ch = g.setdefault(r["chain"], {"l": None, "r": None, "offL": set(), "offR": set(), "bl": None, "br": None})
        key = "l" if r["side"] == "L" else "r"
        ch[key] = w
        stats["sides"] += 1
        band = bands.get(r["chain"] + "|" + r["side"])
        if band:
            ch["b" + key] = (band["c"], band["hb"])
            for i in band["off"]:
                (ch["offL"] if key == "l" else ch["offR"]).add(i)
                stats["bandOff"] += 1
        # edges of this side covered too little
        for ei, tot, hit in r["edges"]:
            rec = sides[str(ei)]
            pos = posOf.get(str(ei))
            if not pos:
                continue
            # the edge's own side, seen in the chain's order (an edge laid the other way round has its sides swapped)
            if tot > 0 and hit / tot < EDGE_MIN:
                (ch["offL"] if key == "l" else ch["offR"]).add(pos[0])
                stats["offEdges"] += 1
        for i in proofOff.get(r["chain"] + "|" + r["side"], []):
            (ch["offL"] if key == "l" else ch["offR"]).add(i)
            stats["proofOff"] += 1
    # (an edge laid against its chain's order: p1_sides measured its L / R in the EDGE's frame; chains.json keyed them by
    # the edge's road and that frame. Every chain edge is laid in the chain's order by RoadNetwork's chain(), so the two
    # frames are the same; checked here.)
    flipped = sum(1 for k, (i, fwd) in posOf.items() if not fwd)
    lines = []
    lines.append("--!strict")
    lines.append("-- Shared/PedWalks: GENERATED by [update 2 tree\\map-expansion\\tools\\p1_walks.py (PEDS EVERYWHERE 2026-11-24, contract P1;")
    lines.append("-- user: \"add walking npcs in all cities like main one\"). NEVER EDIT BY HAND: run the tool again after a city is re-laid")
    lines.append("-- (p1_sides.py, p1_chains.py, p1_walks.py, then p1_peds.luau build + p1_proof.py until it finds nothing new).")
    lines.append("-- Per city (a group of Shared/Peds): id (its people's ids are id x 1000 + 1 .. count), seed, count (its walked length at")
    lines.append("-- Downtown's density), box (x0, z0, x1, z1 of its chains' nodes), and per chain the sidewalk width on its left (l) /")
    lines.append("-- right (r) looking along its node order, from the")
    lines.append("-- measured sidewalk parts; offL / offR = the chain's edges (1 = its first) where that side is not walked (no sidewalk part")
    lines.append("-- under the walking line, or a height off). noCorner = corners (\"node>far node of leg A>of leg B\") and noCross = crossings")
    lines.append("-- (\"node>far node of the crossed leg\") whose walk pieces left the sidewalk parts or came onto a carriageway.")
    lines.append("-- ROUND 3 (2026-11-24; user, told people walked through kerb trees, poles and walls: \"Yes, fix them\"): bl / br = that side's")
    lines.append("-- walking BAND { centre out from the kerb, half width }, clear of every trunk / pole / wall / post of the side (tools/p1_bands.py,")
    lines.append("-- from stage_readback/P1_obstacles*.lua); an edge where the band is not clear is in offL / offR, a corner or crossing whose")
    lines.append("-- pieces meet one in noCorner / noCross (tools/p1_proof.py, the Studio survey's own two tests); xShift = a crossing's line")
    lines.append("-- moved along its leg (studs, + away from the junction) clear of a corner pole (tools/p1_xshift.py).")
    lines.append("-- ROUND 5 (2026-11-24, contract P1b): from round 3's plan, judged by every tree's solid from the ground beside it")
    lines.append("-- (stage_readback/P1_trunks2.lua) and every part beside a sidewalk (P1_near.lua: boxes and wedges, 1.0 clear), both Studio")
    lines.append("-- surveys' rows as point blockers, every city crossing proved whether open in this traffic or not (tools/p1_round5.sh).")
    lines.append("return {")
    lines.append("\tGroups = {")
    for city, gid in CITY_IDS:
        g = groups.get(city)
        if not g:
            continue
        count = 1
        wk = walked.get(city)
        if wk and walked.get("core"):
            count = max(1, int(math.floor(CORE_COUNT * wk / walked["core"] + 0.5)))
        lines.append("\t\t{")
        lines.append('\t\t\tname = "%s",' % city)
        lines.append("\t\t\tid = %d," % gid)
        lines.append("\t\t\tseed = %d," % (SEED + gid))
        lines.append("\t\t\tcount = %d," % count)
        # the city's flat box (its chains' nodes): Peds ranks the cities by it, nearest to the camera first
        xs, zs = [], []
        for name in g:
            for n in chainNodes.get(name, []):
                xs.append(net["nodes"][n][0])
                zs.append(net["nodes"][n][2])
        lines.append("\t\t\tbox = { %d, %d, %d, %d }," % (math.floor(min(xs)), math.floor(min(zs)), math.ceil(max(xs)), math.ceil(max(zs))))
        if noCorner.get(str(gid)):
            lines.append("\t\t\tnoCorner = { %s }," % ", ".join('"%s"' % k for k in sorted(noCorner[str(gid)])))
        xs_ = xshift.get(str(gid), {})
        xs_ = {k: v for k, v in xs_.items() if v != 0}
        if xs_:
            lines.append("			xShift = { %s }," % ", ".join('["%s"] = %s' % (k, fmt2(v)) for k, v in sorted(xs_.items())))
        if noCross.get(str(gid)):
            lines.append("\t\t\tnoCross = { %s }," % ", ".join('"%s"' % k for k in sorted(noCross[str(gid)])))
        lines.append("\t\t\tchains = {")
        for name in sorted(g):
            ch = g[name]
            parts = []
            if ch["l"] is not None:
                parts.append("l = %s" % fmt(ch["l"]))
            if ch["r"] is not None:
                parts.append("r = %s" % fmt(ch["r"]))
            if ch["bl"] and ch["l"] is not None:
                parts.append("bl = { %s, %s }" % (fmt2(ch["bl"][0]), fmt2(ch["bl"][1])))
            if ch["br"] and ch["r"] is not None:
                parts.append("br = { %s, %s }" % (fmt2(ch["br"][0]), fmt2(ch["br"][1])))
            if ch["offL"] and ch["l"] is not None:
                parts.append("offL = { %s }" % ", ".join(str(i) for i in sorted(ch["offL"])))
            if ch["offR"] and ch["r"] is not None:
                parts.append("offR = { %s }" % ", ".join(str(i) for i in sorted(ch["offR"])))
            lines.append('\t\t\t\t["%s"] = { %s },' % (name, ", ".join(parts)))
        lines.append("\t\t\t},")
        lines.append("\t\t},")
    lines.append("\t},")
    lines.append("}")
    text = "\n".join(lines) + "\n"
    # ROUND 6 (contract P1b, 2026-11-24): P1_FREEZE=<a PedWalks file> keeps every city that file holds BYTE FOR BYTE (its
    # header and its group blocks) and adds only the groups it does not hold (Halo City), each as generated here, before
    # the file's closing lines. The other eight cities stay exactly as round 5 pushed them.
    fz = os.environ.get("P1_FREEZE")
    if fz:
        with open(fz, encoding="utf-8") as f:
            frozen = f.read()
        have = set(re.findall(r'\t\t\tname = "([^"]+)",', frozen))
        blocks = re.split(r"(?=\n\t\t\{\n\t\t\tname = )", text)
        add = []
        for b in blocks[1:]:
            nm = re.search(r'name = "([^"]+)"', b).group(1)
            if nm not in have:
                b = b.split("\n\t},\n}")[0]
                add.append(b)
        tail = "\n\t},\n}\n"
        assert frozen.endswith(tail), "the frozen file's closing lines"
        text = frozen[: -len(tail)] + "".join(add) + tail
        print("P1_FREEZE: kept %d cities of %s byte for byte, added %s" % (len(have), os.path.basename(fz), [re.search(r'name = "([^"]+)"', b).group(1) for b in add]))
    with open(OUT, "w", encoding="utf-8", newline="\n") as f:
        f.write(text)
    print("wrote", OUT, "sides", stats["sides"], "edge offs (coverage)", stats["offEdges"], "band offs", stats["bandOff"], "proof offs", stats["proofOff"], "edges against their chain", flipped)
    for city, gid in CITY_IDS:
        if city in groups:
            print("  %-13s chains %3d" % (city, len(groups[city])))


def fmt(x):
    return ("%d" % x) if x == int(x) else ("%.1f" % x)


def fmt2(x):
    return ("%d" % x) if x == int(x) else ("%.2f" % x).rstrip("0")


if __name__ == "__main__":
    main()
