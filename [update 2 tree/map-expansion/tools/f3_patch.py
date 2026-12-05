# tools/f3_patch.py (contract F3, wider lanes, 2026-11-23): makes the staged scripts of fixes/stage_lanes/ from src/ AS IT
# STANDS NOW, by anchored text edits (each anchor must be found exactly once, or nothing is written). Other sessions edit
# src/Shared/RoadNetwork.lua's marked road blocks all day: re-run this right before the push, so the staged copy carries
# their latest blocks plus these edits only.
#   python -I tools/f3_patch.py            -> pre/src/... (byte copies of src now) + src/... (staged), new numbers
#   python -I tools/f3_patch.py --today    -> the same edits with TODAY's numbers into a scratch file (the identity proof)
import sys, os, shutil

ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", ".."))
MX = os.path.join(ROOT, "[update 2 tree", "map-expansion")
STAGE = os.path.join(MX, "fixes", "stage_lanes")

# THE ONE NUMBER SET (contract F3): today's highway is { count = 6, width = 11, centre = 0 } (slip 27.5 = lane 3's middle)
NEW_ROW = "highway = { count = 4, width = 15, centre = 2, slip = 27.5 },"
TODAY_ROW = "highway = { count = 6, width = 11, centre = 0, slip = 27.5 },"

FILES = {
    "Shared/RoadNetwork.lua": [],
    "Shared/Traffic.lua": [],
    "Client/Controllers/CockpitScreenController.lua": [],
}

RN = FILES["Shared/RoadNetwork.lua"]
RN.append((
    "\t    lanes = 2 | 6,                          -- total lanes, both directions\n",
    "\t    lanes = 2 | 4 | 6,                      -- total lanes, both directions (a highway's: RoadNetwork.Lanes)\n"
    "\t    laneWidth, centre = (kinds in RoadNetwork.Lanes) studs a lane, studs of centre strip between directions\n",
))
RN.append((
    "\t  laneForward(edge, lane) -> true when the lane drives a -> b\n",
    "\t  laneForward(edge, lane) -> true when the lane drives a -> b\n"
    "\t  laneLines(edge) -> {studs}                  (the dashed lines between one direction's lanes, studs out from the centre)\n",
))
RN.append((
    "RoadNetwork.LANE_WIDTH = 11 -- highway lane\n",
    "-- LANES (contract F3, 2026-11-23; user, relaying testers: \"make lanes overall a little bit wider esepcailly on\n"
    "-- highways\", then \"Four wide lanes\"): a road kind's lanes in ONE place; every reader takes them from here\n"
    "-- (laneOffset, edgeFrame, rightLaneOffset, laneLines, the slip roads, Median.Lane, Shared/Traffic's lanes and bands, the\n"
    "-- cockpit screen; [update 2 tree/map-expansion/75_lane_paint.lua repaints the highways' lane lines from it).\n"
    "--   count  = lanes both ways (half each way)          width = studs a lane\n"
    "--   centre = studs between the two directions' inner lanes (the painted double yellow strip); the lanes run outward\n"
    "--            from it, what is left to the deck's edge is shoulder (the edge line stands 1.5 in from the edge)\n"
    "--   slip   = studs from the centre line where the exit / merge ramps leave and join the highway: the ramps as laid\n"
    "--            (build/map/sliproads.lua laid them from lane 3's middle, 27.5), so they need no relaying; nil = the\n"
    "--            curb lane's middle (then re-lay the ramps)\n"
    "-- A kind not listed fills its deck with its own lanes (chain width / lanes), as before.\n"
    "-- TODAY (until F3): highway = { count = 6, width = 11, centre = 0, slip = 27.5 }: six lanes edge to edge, the same\n"
    "-- behaviour bit for bit (tools/f3_traffic.luau \"identity\").\n"
    "RoadNetwork.Lanes = {\n"
    "\t" + NEW_ROW + "\n"
    "}\n"
    "RoadNetwork.LANE_WIDTH = RoadNetwork.Lanes.highway.width -- highway lane\n",
))
RN.append((
    "RoadNetwork.HIGHWAY_WIDTH = 66 -- ring (6 lanes)\n",
    "RoadNetwork.HIGHWAY_WIDTH = 66 -- the highways' decks (their lanes: RoadNetwork.Lanes.highway)\n",
))
RN.append((
    "\tlocal kind = o.kind or \"road\"\n"
    "\tlocal e = {\n"
    "\t\ta, b, a = a, b = b,\n"
    "\t\tkind = kind,\n"
    "\t\tlanes = o.lanes or (if kind == \"highway\" then 6 else 2),\n",
    "\tlocal kind = o.kind or \"road\"\n"
    "\tlocal lt = RoadNetwork.Lanes[kind] -- (contract F3: a listed kind's lanes come from the table, whatever the chain says)\n"
    "\tlocal e = {\n"
    "\t\ta, b, a = a, b = b,\n"
    "\t\tkind = kind,\n"
    "\t\tlanes = if lt then lt.count else o.lanes or (if kind == \"highway\" then 6 else 2),\n"
    "\t\tlaneWidth = if lt then lt.width else nil,\n"
    "\t\tcentre = if lt then lt.centre or 0 else nil,\n",
))
RN.append((
    "RoadNetwork.Median = { Half = 4.5, EdgeLine = 11, Start = 50, TerminusPad = 55, CoastEndPad = 47, TunnelPad = 40, Lane = 22 }\n",
    "-- (contract F3: Lane = the line between a carriageway's curb lane and the one inside it, from RoadNetwork.Lanes: 22 with\n"
    "-- six lanes, the dashed line between the two lanes with four. Half / EdgeLine / the pads are the old median's: unused.)\n"
    "local HWL = RoadNetwork.Lanes.highway\n"
    "RoadNetwork.Median = { Half = 4.5, EdgeLine = 11, Start = 50, TerminusPad = 55, CoastEndPad = 47, TunnelPad = 40,\n"
    "\tLane = (HWL.centre or 0) / 2 + HWL.width * (HWL.count // 2 - 1) }\n",
))
RN.append((
    "function RoadNetwork.rightLaneOffset(edge: any): number\n"
    "\tlocal e = toEdge(edge)\n"
    "\treturn e.width / math.max(1, e.lanes) * 0.5\n"
    "end\n",
    "function RoadNetwork.rightLaneOffset(edge: any): number\n"
    "\tlocal e = toEdge(edge)\n"
    "\tif e.laneWidth then\n"
    "\t\treturn RoadNetwork.laneOffset(e, e.lanes // 2 + 1) -- (contract F3: the lane table's first lane right of the centre)\n"
    "\tend\n"
    "\treturn e.width / math.max(1, e.lanes) * 0.5\n"
    "end\n",
))
RN.append((
    "function RoadNetwork.laneOffset(edge: any, lane: number): number\n"
    "\tlocal e = toEdge(edge)\n"
    "\tlocal w = e.width / e.lanes\n"
    "\treturn (lane - (e.lanes + 1) / 2) * w\n"
    "end\n",
    "-- (contract F3) a kind in RoadNetwork.Lanes: its lanes run outward from the centre strip, `laneWidth` each; c0 = the\n"
    "-- strip's half in lane widths (0 today: then this is the old formula's number exactly). Other roads: as before.\n"
    "function RoadNetwork.laneOffset(edge: any, lane: number): number\n"
    "\tlocal e = toEdge(edge)\n"
    "\tif not e.laneWidth then\n"
    "\t\tlocal w = e.width / e.lanes\n"
    "\t\treturn (lane - (e.lanes + 1) / 2) * w\n"
    "\tend\n"
    "\tlocal half = e.lanes / 2\n"
    "\tlocal lw = e.laneWidth\n"
    "\tlocal c0 = (e.centre or 0) / 2 / lw\n"
    "\tif lane > half then\n"
    "\t\treturn (c0 + (lane - half) - 0.5) * lw\n"
    "\tend\n"
    "\treturn -((c0 + (half + 1 - lane) - 0.5) * lw)\n"
    "end\n"
    "\n"
    "-- (contract F3) the dashed lines between one direction's lanes: studs out from the centre line, inner first (a\n"
    "-- highway today 11, 22; with four lanes the one line between the two). The painted lines and the AI lanes agree on it.\n"
    "function RoadNetwork.laneLines(edge: any): { number }\n"
    "\tlocal e = toEdge(edge)\n"
    "\tlocal half = math.max(1, e.lanes // 2)\n"
    "\tlocal lw = e.laneWidth or e.width / math.max(1, e.lanes)\n"
    "\tlocal c0 = if e.laneWidth then (e.centre or 0) / 2 / lw else 0\n"
    "\tlocal out = {}\n"
    "\tfor k = 1, half - 1 do\n"
    "\t\tout[k] = (c0 + k) * lw\n"
    "\tend\n"
    "\treturn out\n"
    "end\n",
))
RN.append((
    "function RoadNetwork.edgeFrame(edge: any, t: number, lane: number?): CFrame\n",
    "-- (contract F3: `off` = studs right of the centre line instead of the lane's own: the slip roads' pinned ends)\n"
    "function RoadNetwork.edgeFrame(edge: any, t: number, lane: number?, off: number?): CFrame\n",
))
RN.append((
    "\tlocal cf = base * CFrame.new(RoadNetwork.laneOffset(e, l), 0, 0)\n",
    "\tlocal cf = base * CFrame.new(off or RoadNetwork.laneOffset(e, l), 0, 0)\n",
))
RN.append((
    "local function laneFrameAt(e: any, idx: number, at: string, dist: number, inbound: boolean): CFrame\n"
    "\tlocal t = math.clamp(dist / e.length, 0, 1)\n"
    "\tlocal frac = if e.b == at then 1 - t else t\n"
    "\tlocal towardNode = if inbound then at else (if e.a == at then e.b else e.a)\n"
    "\treturn RoadNetwork.edgeFrame(e, frac, laneNumber(e, idx, towardNode))\n"
    "end\n",
    "-- (contract F3: `pinned` = a slip road's highway end: at RoadNetwork.Lanes[kind].slip studs out when the table sets it)\n"
    "local function laneFrameAt(e: any, idx: number, at: string, dist: number, inbound: boolean, pinned: boolean?): CFrame\n"
    "\tlocal t = math.clamp(dist / e.length, 0, 1)\n"
    "\tlocal frac = if e.b == at then 1 - t else t\n"
    "\tlocal towardNode = if inbound then at else (if e.a == at then e.b else e.a)\n"
    "\tlocal lane = laneNumber(e, idx, towardNode)\n"
    "\tlocal lt = if pinned then RoadNetwork.Lanes[e.kind] else nil\n"
    "\tlocal off = if lt and lt.slip then (if RoadNetwork.laneForward(e, lane) then lt.slip else -lt.slip) else nil\n"
    "\treturn RoadNetwork.edgeFrame(e, frac, lane, off)\n"
    "end\n"
    "\n"
    "-- (contract F3) a highway's curb lane: its traffic lane next to the edge (3 with six lanes, 2 with four)\n"
    "local function curbLane(e: any): number\n"
    "\treturn math.max(1, e.lanes // 2)\n"
    "end\n",
))
RN.append((
    "\t\t\ttable.insert(lanePairs, { 3, sLanes[#sLanes] })\n",
    "\t\t\ttable.insert(lanePairs, { curbLane(inEdge), sLanes[#sLanes] })\n",
))
RN.append((
    "\t\t\tlocal a = laneFrameAt(side.inEdge, hw, J, side.exit, true)\n",
    "\t\t\tlocal a = laneFrameAt(side.inEdge, hw, J, side.exit, true, true)\n",
))
RN.append((
    "\t\t\tlocal d = laneFrameAt(side.outEdge, hw, J, side.merge, false)\n",
    "\t\t\tlocal d = laneFrameAt(side.outEdge, hw, J, side.merge, false, true)\n",
))
RN.append((
    "\t\tif not out[key] or c.hw == 3 then\n",
    "\t\tif not out[key] or c.hw == curbLane(if c.kind == \"exit\" then c.fromEdge else c.toEdge) then\n",
))

TR = FILES["Shared/Traffic.lua"]
TR.append((
    "\t\t\t\tlaneSet = if RN.trafficLanes then RN.trafficLanes(e) else nil,\n",
    "\t\t\t\tlaneSet = if RN.trafficLanes then RN.trafficLanes(e) else nil,\n"
    "\t\t\t\t-- (contract F3: RoadNetwork.Lanes) studs a lane, and the centre strip's half in lane widths; nil = the deck\n"
    "\t\t\t\t-- filled with its lanes (width / lanes), as before\n"
    "\t\t\t\tlaneW = e.laneWidth,\n"
    "\t\t\t\tc0 = if e.laneWidth then (e.centre or 0) / 2 / e.laneWidth else nil,\n",
))
TR.append((
    "\t\t\tlocal w = e.width / max(1, e.lanes)\n"
    "\t\t\tlocal set = e.laneSet\n",
    "\t\t\tlocal w = e.laneW or e.width / max(1, e.lanes)\n"
    "\t\t\tlocal c0 = e.c0 or 0 -- (contract F3: lanes from the centre strip's edge; 0 = as before, the same numbers)\n"
    "\t\t\tlocal set = e.laneSet\n",
))
TR.append((
    "\t\t\t\tfor _, idx in set do\n"
    "\t\t\t\t\tmid += (idx - 0.5) / #set\n"
    "\t\t\t\tend\n"
    "\t\t\t\tband = {}\n"
    "\t\t\t\tfor _, idx in set do\n"
    "\t\t\t\t\ttable.insert(band, (idx - 0.5 - mid) * w)\n"
    "\t\t\t\tend\n",
    "\t\t\t\tfor _, idx in set do\n"
    "\t\t\t\t\tmid += (c0 + idx - 0.5) / #set\n"
    "\t\t\t\tend\n"
    "\t\t\t\tband = {}\n"
    "\t\t\t\tfor _, idx in set do\n"
    "\t\t\t\t\ttable.insert(band, (c0 + idx - 0.5 - mid) * w)\n"
    "\t\t\t\tend\n",
))
TR.append((
    "\t\t\t\t\ttable.insert(rows, { idx, idx - 0.5 })\n",
    "\t\t\t\t\ttable.insert(rows, { idx, c0 + idx - 0.5 })\n",
))

CK = FILES["Client/Controllers/CockpitScreenController.lua"]
CK.append((
    "\t\tlocal lw = width / lanes\n"
    "\t\tfor k = 1, lanes - 1 do\n"
    "\t\t\tif k * 2 ~= lanes then\n"
    "\t\t\t\tlocal x = (k - lanes / 2) * lw\n"
    "\t\t\t\tlocal d = math.ceil(lo / (DASH + GAP)) * (DASH + GAP)\n"
    "\t\t\t\twhile d + DASH <= hi do\n"
    "\t\t\t\t\tpiece(base * CFrame.new(x, 0.06, -(d + DASH / 2)), Vector3.new(0.9, 0.1, DASH), pal.dash)\n"
    "\t\t\t\t\td += DASH + GAP\n"
    "\t\t\t\tend\n"
    "\t\t\tend\n"
    "\t\tend\n",
    "\t\tlocal lw = width / lanes\n"
    "\t\t-- the dashed lane lines: RoadNetwork.laneLines (contract F3: where the road paint and the AI lanes have them)\n"
    "\t\tlocal xs = {}\n"
    "\t\tif RN.laneLines then\n"
    "\t\t\tfor _, s in RN.laneLines(e) do\n"
    "\t\t\t\ttable.insert(xs, -s)\n"
    "\t\t\t\ttable.insert(xs, s)\n"
    "\t\t\tend\n"
    "\t\telse\n"
    "\t\t\tfor k = 1, lanes - 1 do\n"
    "\t\t\t\tif k * 2 ~= lanes then\n"
    "\t\t\t\t\ttable.insert(xs, (k - lanes / 2) * lw)\n"
    "\t\t\t\tend\n"
    "\t\t\tend\n"
    "\t\tend\n"
    "\t\tfor _, x in xs do\n"
    "\t\t\tlocal d = math.ceil(lo / (DASH + GAP)) * (DASH + GAP)\n"
    "\t\t\twhile d + DASH <= hi do\n"
    "\t\t\t\tpiece(base * CFrame.new(x, 0.06, -(d + DASH / 2)), Vector3.new(0.9, 0.1, DASH), pal.dash)\n"
    "\t\t\t\td += DASH + GAP\n"
    "\t\t\tend\n"
    "\t\tend\n",
))


def patch(text, edits, row):
    for old, new in edits:
        n = text.count(old)
        if n != 1:
            raise SystemExit("anchor found %d times (must be 1): %r" % (n, old[:90]))
        text = text.replace(old, new.replace(NEW_ROW, row))
    return text


def main():
    today = "--today" in sys.argv
    out = {}
    for rel, edits in FILES.items():
        src = os.path.join(ROOT, "src", *rel.split("/"))
        with open(src, "rb") as f:
            raw = f.read()
        text = raw.decode("utf-8")
        assert "\r" not in text, rel + ": CRLF (not expected)"
        out[rel] = (raw, patch(text, edits, TODAY_ROW if today else NEW_ROW))
    if today:
        scratch = sys.argv[sys.argv.index("--today") + 1] if len(sys.argv) > sys.argv.index("--today") + 1 else None
        assert scratch, "--today <folder>"
        for rel, (_, text) in out.items():
            p = os.path.join(scratch, *rel.split("/"))
            os.makedirs(os.path.dirname(p), exist_ok=True)
            with open(p, "wb") as f:
                f.write(text.encode("utf-8"))
            print("today's numbers:", p, len(text.encode("utf-8")), "bytes")
        return
    for rel, (raw, text) in out.items():
        pre = os.path.join(STAGE, "pre", "src", *rel.split("/"))
        st = os.path.join(STAGE, "src", *rel.split("/"))
        os.makedirs(os.path.dirname(pre), exist_ok=True)
        os.makedirs(os.path.dirname(st), exist_ok=True)
        with open(pre, "wb") as f:
            f.write(raw)
        with open(st, "wb") as f:
            f.write(text.encode("utf-8"))
        print("%s: pre %d bytes, staged %d bytes" % (rel, len(raw), len(text.encode("utf-8"))))


main()
