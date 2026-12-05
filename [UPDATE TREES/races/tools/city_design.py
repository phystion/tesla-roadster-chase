"""City agent (+ tracks2, 2026-11-06): turns the route specs (city_routes.py) into track modules for
ReplicatedStorage.Shared.Race.Tracks.

  python -I city_recv.py               (in the background: a 127.0.0.1:58773 receiver writing into city_work/)
  python -I city_design.py probe       -> writes tools/city_probe_in.json (every point that needs a surface Y)
  (run tools/city_probe.lua in the races Studio with post = ".../probe_out.json": it posts city_work/probe_out.json)
  python -I city_design.py write       -> reads the probe result, fits the gates to the road, writes
                                          src/.../Race/Tracks/City*.lua and tools/city_paths.json
  then tools/route_paths.py, tools/city_validate.lua + tools/tracks2_audit.lua (Studio), tools/push.lua,
  tools/skip_check.lua (Studio, after the push).

tracks2 (2026-11-06; user: "for the ones in the actual map make it so they are placed properly in map. Rings on ground
should be bigger and take up entire road -> rings should give a boost"; every race allows FLY now):
  * the grid ON THE ROAD just behind the start / finish line, in lanes (Route.grid_lanes)
  * every gate on a road centred on the road (the probe walks the asphalt / dirt road across the gate), its box as wide
    as the drivable ground round it (FIT_CAP either side, never narrower than the road + 6), 60 tall (a car flying low
    over the road counts); its DRAWN arch (`arch` in the data) spans the road with the pylons where the probe found
    room (no lamp, sign, tree, awning, barrier or building in them: tools/tracks2_index.lua sees every map part), the
    beam lowered under a deck. A jump gate ("air") stands on the ground under the jump with a tall box (counts a car on
    the road or in the air above it) and draws its arch on the ground, or nothing where a big ring marks the jump.
  * rings: "road" = spans the road (it meets the surface just past the road's edges, its lower part under it: `floor`),
    "air" = over a jump / in a pipe at a given size, "wall" = inside a wall ride's quarter pipe (fitted from rays)
  * boost pads tilted onto the surface (sloped roads), floats' posts down to the ground (`floor`)
  * allowFly = true

Heading convention (the modules' cf(x, y, z, yaw)): yaw 0 = north (-Z), 90 = west, 180 = south, -90 = east.
"""
import json
import math
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)

import city_core as dc  # noqa: E402

RACES = os.path.dirname(HERE)  # the races work folder ([UPDATE TREES/races)
WORK = os.path.join(HERE, "city_work")
TRACKS_DIR = os.path.join(RACES, "src", "ReplicatedStorage", "Shared", "Race", "Tracks")
PROBE_IN = os.path.join(RACES, "tools", "city_probe_in.json")
PROBE_OUT = os.path.join(WORK, "probe_out.json")
SUMMARY = os.path.join(WORK, "design_summary.json")
PATHS_OUT = os.path.join(RACES, "tools", "city_paths.json")
NODES = os.path.join(HERE, "city_nodes.json")  # the RoadNetwork nodes the routes name (Skyway SKnn, East Viaduct EVnn)


def resolve_nodes(route):
    """Fill x/z of via points given as RoadNetwork node names from city_nodes.json."""
    nodes = None
    for k, d in route.items:
        if d.get("node") and d.get("x") is None:
            if nodes is None:
                with open(NODES, "r", encoding="utf-8") as f:
                    nodes = json.load(f)
            p = nodes[d["node"]]
            d["x"], d["z"] = p[0], p[2]
            d.setdefault("yhint", p[1] + 0.4)


RESPAWN_AHEAD = 14.0
FIT_CAP = 45.0  # a gate's box reaches at most this far either side of the road's centre
DEFAULT_H = 60.0  # ground gate boxes (FeatureConfig.Gate.Height): a car flying low over the road still counts
LOOP_TOP_H = 26.0  # loop-top gates hang down into the loop: kept short (a taller box would reach the ground inside)
DEFAULT_D = 10.0
ARCH_H = 24.0  # FeatureConfig.Gate.ArchHeight
TUBE = 1.6  # FeatureConfig.Hoop.Tube


def load_routes():
    import importlib

    mod = importlib.import_module("city_routes")
    return mod


def _smooth(u):
    u = max(0.0, min(1.0, u))
    return u * u * (3 - 2 * u)


def north_y(x):
    """Ground level of the ring's north straight at x (the overpass profile, RoadNetwork.northY)."""
    if x <= -830 or x >= -220:
        return 0.0
    if x < -600:
        return 24 * _smooth((x + 830) / 230)
    if x <= -460:
        return 24.0
    return 24 * _smooth((-220 - x) / 240)


def auto_yhint(x, z):
    if x is not None and abs(z + 1150) < 45 and -830 < x < -220:
        return north_y(x) + 0.4
    return 0.4


def prepare(route):
    """Resolve node vias, headings, derived points (respawns, grid). Returns the probe point list."""
    resolve_nodes(route)
    closed = route.closed
    route.resolve_headings(closed)
    for k, d in route.items:
        if d.get("yhint") is None and d.get("x") is not None:
            d["yhint"] = auto_yhint(d["x"], d["z"])
    for f in route.features:
        if f.get("yhint") is None:
            f["yhint"] = auto_yhint(f["x"], f["z"])
    pts = []
    cps = route.cps()
    for i, c in enumerate(cps):
        yh = c.get("yhint", 0.4)
        if c.get("loop_top"):
            continue  # computed from the loop's own geometry (probe of the top piece below)
        last = i == len(cps) - 1
        p = {"id": "%s:cp:%d" % (route.id, i + 1), "x": c["x"], "z": c["z"], "yhint": yh, "yaw": c["yaw"]}
        if c.get("style") != "Hoop" and not c.get("arch_none"):
            p["arch"] = {"kind": "sf" if last else "gate", "cap": c.get("arch_cap", c["w"] / 2)}
            # a gate whose arch can't stand clear may slide along the road (not the start / finish: the grid hangs
            # off it; not jump gates or loop gates: their spot is the stunt's)
            if not last and not c.get("air") and c.get("slide", True):
                p["slide"] = True
        pts.append(p)
        if c.get("style") == "Hoop":
            # the gate's drawn ring (Pieces.gate): checked against the map like a feature ring
            hr, hcy = hoop_ring(c)
            pts.append({"id": "%s:hoopgate:%d" % (route.id, i + 1), "x": c["x"], "z": c["z"], "yhint": yh, "yaw": c["yaw"],
                        "ring": "air", "r": hr, "cy": hcy})
        # respawn: explicit rs=(x, z[, yaw]) or RESPAWN_AHEAD studs ahead along the gate's heading
        rs = c.get("rs")
        if rs is None:
            lx, lz = dc.look_of(c["yaw"])
            rs = (c["x"] + lx * RESPAWN_AHEAD, c["z"] + lz * RESPAWN_AHEAD)
        c["_rs"] = rs
        pts.append({"id": "%s:rs:%d" % (route.id, i + 1), "x": rs[0], "z": rs[1],
                    "yhint": c.get("rs_yhint", auto_yhint(rs[0], rs[1]) if c.get("yhint") in (None, 0.4) else yh)})
    for c in cps:
        if c.get("loop_top"):
            L = route_loops()[c["loop_top"]]
            # probe straight down onto the top piece (its outer face is 2 above the inner surface)
            pts.append({"id": "%s:loop:%s" % (route.id, c["loop_top"]), "x": L["top"][0], "z": L["top"][1],
                        "yhint": L["entryY"] + 2 * L["R"] + 2, "up": 10, "down": 10})
            pts.append({"id": "%s:loopentry:%s" % (route.id, c["loop_top"]), "x": L["entry"][0], "z": L["entry"][1],
                        "yhint": L["entryY"]})
            rs = c.get("rs") or L["exitRun"]
            c["_rs"] = (rs[0], rs[1], dc.yaw_of(L["look"][0], L["look"][1])) if len(rs) == 2 else rs
            pts.append({"id": "%s:rs:%d" % (route.id, cps.index(c) + 1), "x": rs[0], "z": rs[1], "yhint": L["entryY"]})
    for k, d in route.items:
        if k == "via":
            pts.append({"id": "%s:via:%d" % (route.id, route.items.index((k, d))), "x": d["x"], "z": d["z"],
                        "yhint": d.get("yhint", 0.4)})
    if route.grid_spec:
        g = route.grid_spec
        gyaw = route.grid_yaw()
        for j, (x, z) in enumerate(route.grid_slots_xz()):
            pts.append({"id": "%s:grid:%d" % (route.id, j + 1), "x": x, "z": z, "yhint": g.get("yhint", 0.4),
                        "yaw": gyaw, "grid": True})
    for j, f in enumerate(route.features):
        p = {"id": "%s:feat:%d" % (route.id, j + 1), "x": f["x"], "z": f["z"], "yhint": f.get("yhint", 0.4)}
        k = f["kind"]
        if k == "Hoop":
            ring = f.get("ring", "air")
            p["yaw"] = f["yaw"]
            p["ring"] = ring
            if ring == "road":
                if f.get("hwCap"):
                    p["hwCap"] = f["hwCap"]
                if f.get("hwMin"):
                    p["hwMin"] = f["hwMin"]
            elif ring == "air":
                p["r"] = f["r"]
                # the centre height over the ground: given (h), or an absolute y (worked out after the probe: a guess here)
                p["cy"] = f.get("h", 14.0) if f.get("y") is None else f["y"] - f.get("yhint", 0.4)
                if f.get("y") is not None:
                    p["yabs"] = f["y"]
                p["down"] = 200
            elif ring == "wall":
                p["side"] = f.get("side", 1)
        elif k == "Boost":
            p["yaw"] = f["yaw"]
            p["pad"] = [f["size"][0], f["size"][2]]
        elif k == "Float":
            sx, sy, sz = f["size"]
            p["yaw"] = f["yaw"]
            p["down"] = 200
            p["float"] = {"sx": sx, "sy": sy, "sz": sz, "y": f["y"] if f.get("y") is not None else None}
        pts.append(p)
    return pts


def hoop_ring(c):
    """The ring a Hoop-style gate draws (Pieces.gate): radius, centre height over the gate's cf."""
    w = c["w"]
    h = c.get("h", DEFAULT_H)
    r = c.get("hoop_r") or max(min(w, h) / 2.0 - 1.6, 10.0)
    cy = c.get("hoop_cy") or (r + 2.0)
    return r, cy


def route_loops():
    import city_routes

    out = {}
    for name, L in city_routes.LOOPS.items():
        ex, ez = L["entry"]
        lx, lz = L["look"]
        sx, sz = L["shift"]
        out[name] = {
            "entry": (ex, ez), "look": (lx, lz), "R": L["R"], "w": L["w"], "entryY": L.get("entryY", 0.4),
            "top": (ex + sx / 2, ez + sz / 2), "exitRun": (ex + sx + lx * 20, ez + sz + lz * 20),
        }
    return out


def write_probe(routes):
    allpts = []
    for r in routes:
        allpts += prepare(r)
    # floats need the zone's absolute bottom: an explicit y, else the ground + y0 (the ground comes from the probe of
    # the same point: the float post test uses the probe's own ground there)
    for p in allpts:
        fl = p.get("float")
        if fl and fl.get("y") is None:
            fl["y"] = 0.4  # replaced in the second pass (write) once the ground is known; posts are re-checked by the audit
    with open(PROBE_IN, "w", encoding="utf-8") as f:
        json.dump({"points": allpts}, f)
    print("probe points:", len(allpts), "->", PROBE_IN)


def ground_y(probe, pid, default=None):
    e = probe.get(pid)
    if not e or not e.get("ground"):
        return default
    return e["hits"][e["ground"] - 1]["y"]


def ground_n(probe, pid):
    e = probe.get(pid)
    if not e or not e.get("ground"):
        return None
    return e["hits"][e["ground"] - 1]["n"]


F = dc.fmt


def point_xz(d, loops):
    if d.get("loop_top"):
        L = loops[d["loop_top"]]
        return L["entry"]
    return (d["x"], d["z"])


def route_length3d(route, probe, loops):
    """One lap along the route line: path points at their probed surface; a loop adds its circle (2 pi R)."""
    closed = route.closed
    pts = []
    ci = 0
    for idx, (kind, d) in enumerate(route.items):
        if kind == "cp":
            ci += 1
            if d.get("loop_top"):
                L = loops[d["loop_top"]]
                pts.append(("loop", L))
                continue
            y = ground_y(probe, "%s:cp:%d" % (route.id, ci))
        else:
            y = ground_y(probe, "%s:via:%d" % (route.id, idx))
        pts.append(("pt", (d["x"], y if y is not None else d.get("yhint", 0.4), d["z"])))
    total = 0.0
    seq = pts + ([pts[0]] if closed else [])
    prev = None
    for kind, v in seq:
        if kind == "loop":
            total += 2 * math.pi * v["R"]
            continue
        if prev is not None:
            total += math.sqrt((v[0] - prev[0]) ** 2 + (v[1] - prev[1]) ** 2 + (v[2] - prev[2]) ** 2)
        prev = v
    return total


def path_yaw_after(route, c, rs, closed, loops):
    """Yaw from the respawn point toward the first route point ahead of it (past the checkpoint)."""
    pts = route.points()
    k = next(i for i, d in enumerate(pts) if d is c)
    look = dc.look_of(c["yaw"]) if not c.get("loop_top") else (loops[c["loop_top"]]["look"][0], loops[c["loop_top"]]["look"][1])
    n = len(pts)
    for step in range(1, n):
        j = k + step
        if j >= n:
            if not closed:
                break
            j -= n
        q = point_xz(pts[j], loops)
        if pts[j].get("loop_top"):
            continue
        dx, dz = q[0] - rs[0], q[1] - rs[1]
        if math.hypot(dx, dz) > 6 and (dx * look[0] + dz * look[1]) > -2:
            return dc.yaw_of(dx, dz)
    return c["yaw"] if not c.get("loop_top") else dc.yaw_of(look[0], look[1])


def lua_cf(x, y, z, yaw):
    return "cf(%s, %s, %s, %s)" % (F(x, 2), F(y, 2), F(z, 2), F(((yaw + 180) % 360) - 180, 2))


def lua_cf_matrix(pos, right, up):
    return "CFrame.fromMatrix(V(%s, %s, %s), V(%s, %s, %s), V(%s, %s, %s))" % (
        F(pos[0], 2), F(pos[1], 2), F(pos[2], 2), F(right[0], 4), F(right[1], 4), F(right[2], 4),
        F(up[0], 4), F(up[1], 4), F(up[2], 4))


def cross(a, b):
    return (a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0])


def unit(v):
    m = math.sqrt(v[0] * v[0] + v[1] * v[1] + v[2] * v[2])
    return (v[0] / m, v[1] / m, v[2] / m)


def lua_arch(a):
    if a is None:
        return None
    if a.get("none"):
        return "{ none = true }"
    if a.get("r"):
        return "{ r = %s, cy = %s }" % (F(a["r"], 2), F(a["cy"], 2))
    parts = ["w = %s" % F(a["w"], 1)]
    if abs(a.get("x", 0)) >= 0.05:
        parts.append("x = %s" % F(a["x"], 1))
    if abs(a.get("h", ARCH_H) - ARCH_H) >= 0.05:
        parts.append("h = %s" % F(a["h"], 1))
    if a.get("base", 0) >= 0.05:
        parts.append("base = %s" % F(a["base"], 1))
    for k in ("yl", "yr"):
        v = a.get(k)
        if v is not None and abs(v) >= 0.15:
            parts.append("%s = %s" % (k, F(v, 1)))
    return "{ %s }" % ", ".join(parts)


def write_modules(routes):
    with open(PROBE_OUT, "r", encoding="utf-8") as f:
        probe = json.load(f)
    loops = route_loops()
    summary = {}
    problems = []
    fits = []
    for r in routes:
        prepare(r)
        closed = r.closed
        cps = r.cps()
        lines = []
        rid = r.id
        lines.append("--!strict")
        lines.append("-- %s (city agent + tracks2, races local copy 2026-11-06): GROUND race \"%s\": %s." % (rid, r.name, r.note))
        lines.append("-- Generated by [UPDATE TREES\\races\\tools\\city_design.py from the route spec and the real surfaces of races.rbxl")
        lines.append("-- (tools/city_probe.lua); change the route there and regenerate. Checked by tools/city_validate.lua, tools/tracks2_audit.lua")
        lines.append("-- and tools/skip_check.lua. cf(x, y, z, yaw): yaw 0 = north (-Z), 90 = west, 180 = south, -90 = east. Checkpoint")
        lines.append("-- cf = the road's centre on its surface, LookVector = travel; size = (width, height, depth): the counting box (60 tall: a car")
        lines.append("-- flying low over the road counts); arch = the drawn gate (width pylon to pylon, centre x off cf, beam height h; none")
        lines.append("-- = nothing drawn). A loop-top checkpoint hangs under the loop's top piece (its UpVector points down into the loop),")
        lines.append("-- so only a car riding the loop crosses it. Rings: floor = the surface the ring stands in (drawn above it only).")
        lines.append("local V = Vector3.new")
        lines.append("local function cf(x: number, y: number, z: number, yaw: number): CFrame")
        lines.append("\treturn CFrame.new(x, y, z) * CFrame.Angles(0, math.rad(yaw), 0)")
        lines.append("end")
        lines.append("")
        lines.append("return {")
        lines.append("\tid = \"%s\"," % rid)
        lines.append("\tname = \"%s\"," % r.name)
        lines.append("\tkind = \"Ground\",")
        lines.append("\torder = %d," % r.order)
        lines.append("\tlaps = %d, -- every race is 1 lap (user, 2026-11-06: \"Make races 1 lap\")" % r.laps)
        lines.append("\tclosed = %s, -- a circuit: the grid stands behind the start / finish line (the last checkpoint)" % ("true" if r.closed else "false"))
        lines.append("\tallowFly = true, -- every race allows FLY (2026-11-06)")
        lines.append("\tlength = %d, -- studs of one lap along the route line (the race pays and times by it)" % round(route_length3d(r, probe, loops)))
        # grid: on the road behind the start / finish line
        lines.append("\tgrid = {")
        gyaw = r.grid_yaw()
        grid_out = []
        for j, (x, z) in enumerate(r.grid_slots_xz()):
            pid = "%s:grid:%d" % (rid, j + 1)
            y = ground_y(probe, pid)
            if y is None:
                problems.append("%s grid %d: no ground" % (rid, j + 1))
                y = 0.4
            gs = (probe.get(pid) or {}).get("gridSlot") or {}
            soft = gs and not gs.get("road") and (str(gs.get("fam", "")).startswith("T:") or gs.get("n", 1) < 0.985)
            if gs and (soft or gs.get("hits")):
                problems.append("%s grid %d: %s%s" % (rid, j + 1, "not on a road (%s, n %s)" % (gs.get("fam"), gs.get("n")) if soft else "",
                                                      " hits %s" % gs.get("hits") if gs.get("hits") else ""))
            elif gs and not gs.get("road"):
                fits.append("%s grid %d: on %s (the route's own surface), level" % (rid, j + 1, gs.get("fam")))
            lines.append("\t\t%s," % lua_cf(x, y, z, gyaw))
            grid_out.append((x, y, z))
        lines.append("\t},")
        # checkpoints
        lines.append("\tcheckpoints = {")
        cp_out = []
        for i, c in enumerate(cps):
            last = i == len(cps) - 1
            h = c.get("h", DEFAULT_H)
            d = c.get("d", DEFAULT_D)
            style = c.get("style")
            arch = None
            pid = "%s:cp:%d" % (rid, i + 1)
            pe = probe.get(pid) or {}
            if c.get("loop_top"):
                L = loops[c["loop_top"]]
                h = c.get("h", LOOP_TOP_H)
                yt = ground_y(probe, "%s:loop:%s" % (rid, c["loop_top"]))
                if yt is None:
                    problems.append("%s cp %d (%s): loop top not found" % (rid, i + 1, c["loop_top"]))
                    yt = L["entryY"] + 2 * L["R"] + 2
                inner = yt - 2.0
                lx, lz = L["look"]
                look = (-lx, 0.0, -lz)
                up = (0.0, -1.0, 0.0)
                right = cross(look, up)
                pos = (L["top"][0], inner, L["top"][1])
                cfs = lua_cf_matrix(pos, right, up)
                c["_y"] = inner
                c["_pos"] = pos
            else:
                y = ground_y(probe, pid)
                if y is None:
                    problems.append("%s cp %d (%s): no ground" % (rid, i + 1, c.get("name")))
                    y = c.get("yhint", 0.4)
                gx, gz = c["x"], c["z"]
                rx, rz = dc.right_of(c["yaw"])
                road = pe.get("road")
                cor = pe.get("corridor")
                pa0 = pe.get("arch") or {}
                if pa0.get("slide"):
                    # the probe found the arch's spot further along the road: the gate moves there
                    lx_, lz_ = dc.look_of(c["yaw"])
                    gx, gz = c["x"] + lx_ * pa0["slide"], c["z"] + lz_ * pa0["slide"]
                    y = pa0.get("gy", y)
                    road = pa0.get("road") or road
                    fits.append("%s cp %d %s: slid %+.0f along the road (arch clear there)" % (rid, i + 1, c.get("name"), pa0["slide"]))
                if c.get("air"):
                    # a jump gate stands on the ground under the jump (the lowest ground there), its box reaching
                    # Height over the road on either side of the jump: it counts a car rolling past or flying over
                    h = DEFAULT_H + max(0.0, c.get("roadY", 0.4) - y)
                # centre a gate standing on a road on the road (the probe walked the asphalt / dirt road across it)
                o = 0.0
                if road and road.get("road") and c.get("style") != "Hoop" and c.get("centre", True):
                    o = (road["R"] - road["L"]) / 2.0
                    if abs(o) > 0.05:
                        gx, gz = gx + rx * o, gz + rz * o
                        fits.append("%s cp %d %s: centred on the road (moved %.1f)" % (rid, i + 1, c.get("name"), o))
                # the box: the drivable ground round the road, each side capped at FIT_CAP, never narrower than the road + 6
                # or the spec's own width
                w = c["w"]
                if c.get("fit", True) and cor and c.get("style") != "Hoop" and not c.get("air") and w < 76:
                    cap = c.get("fit_cap", FIT_CAP)
                    reachL = cor[0] + o - (3 if cor[0] < 70 else 0)
                    reachR = cor[1] - o - (3 if cor[1] < 70 else 0)
                    half = max(w / 2.0, min(max(reachL, reachR), cap))
                    if road and road.get("road"):
                        half = max(half, (road["L"] + road["R"]) / 2.0 + 3)
                    if abs(2 * half - w) > 0.5:
                        fits.append("%s cp %d %s: box %.0f -> %.0f" % (rid, i + 1, c.get("name"), w, 2 * half))
                    w = 2 * half
                elif road and road.get("road") and not c.get("air"):
                    w = max(w, road["L"] + road["R"] + 6)
                c["w"] = w
                # the drawn arch from the probe's fit (laterals from the probe point; x relative to the new centre)
                if c.get("arch_none"):
                    arch = {"none": True}
                elif c.get("style") == "Hoop":
                    hr, hcy = hoop_ring(c)
                    if c.get("hoop_r"):
                        arch = {"r": hr, "cy": hcy}
                    hg = (probe.get("%s:hoopgate:%d" % (rid, i + 1)) or {}).get("ring") or {}
                    if hg.get("hits"):
                        problems.append("%s cp %d %s: gate ring (r %.1f, centre %.1f up) hits %s" % (rid, i + 1, c.get("name"), hr, hcy, hg["hits"]))
                elif c.get("style") != "Hoop":
                    pa = pe.get("arch")
                    if pa:
                        aw = pa["pr"] - pa["pl"]
                        ax = (pa["pl"] + pa["pr"]) / 2.0 - o
                        arch = {"w": aw, "x": ax, "h": pa.get("h", ARCH_H), "yl": pa.get("yl"), "yr": pa.get("yr")}
                        if not (pa.get("okL") and pa.get("okR")) or pa.get("beam"):
                            problems.append("%s cp %d %s: arch not clear (L %s %s, R %s %s, beam %s, h %s)" % (
                                rid, i + 1, c.get("name"), pa.get("okL"), pa.get("whyL"), pa.get("okR"), pa.get("whyR"), pa.get("beam"), pa.get("h")))
                        if c.get("arch_w"):
                            arch["w"] = c["arch_w"]
                        if last:
                            # the start / finish arch (Pieces.arch) is 34 tall: the beam height is not used there
                            arch.pop("h", None)
                cfs = lua_cf(gx, y, gz, c["yaw"])
                c["_y"] = y
                c["_pos"] = (gx, y, gz)
            rs = c["_rs"]
            ry = ground_y(probe, "%s:rs:%d" % (rid, i + 1))
            if ry is None:
                problems.append("%s cp %d respawn: no ground" % (rid, i + 1))
                ry = 0.4
            # respawn faces along the route: toward the first path point ahead of it (or rs[2])
            if len(rs) > 2:
                ryaw = rs[2]
            else:
                ryaw = path_yaw_after(r, c, rs, closed, loops)
            parts = ["cf = %s" % cfs, "size = V(%s, %s, %s)" % (F(c["w"]), F(h), F(d)), "respawn = %s" % lua_cf(rs[0], ry, rs[1], ryaw)]
            if style:
                parts.append("style = \"%s\"" % style)
            la = lua_arch(arch)
            if la:
                parts.append("arch = %s" % la)
            lines.append("\t\t{ %s }, -- %d %s" % (", ".join(parts), i + 1, c.get("name", "")))
            cp_out.append({"name": c.get("name"), "pos": c["_pos"], "yaw": c.get("yaw"), "w": c["w"], "h": h,
                           "loop_top": c.get("loop_top"), "rs": (rs[0], ry, rs[1], ryaw), "arch": arch, "air": bool(c.get("air"))})
        lines.append("\t},")
        # features
        lines.append("\tfeatures = {")
        feat_out = []
        for j, f in enumerate(r.features):
            pid = "%s:feat:%d" % (rid, j + 1)
            pe = probe.get(pid) or {}
            y = ground_y(probe, pid)
            if y is None:
                if f.get("y") is None:
                    problems.append("%s feature %d (%s): no ground" % (rid, j + 1, f["kind"]))
                y = f.get("yhint", 0.4)
            k = f["kind"]
            note = f.get("note", "")
            if k == "Hoop":
                ring = f.get("ring", "air")
                pr = pe.get("ring") or {}
                rx, rz = dc.right_of(f["yaw"])
                if not pr.get("ok", False):
                    problems.append("%s feature %d ring %s: probe failed %s" % (rid, j + 1, ring, json.dumps(pe.get("wall"))))
                if pr.get("hits"):
                    problems.append("%s feature %d ring %s (%s): hits %s" % (rid, j + 1, ring, note, pr["hits"]))
                cx, cy, rr, floor = pr.get("cx", 0.0), pr.get("cy", 14.0), pr.get("r", f.get("r", 14)), pr.get("floor", y)
                if ring == "air" and f.get("y") is not None:
                    cy = f["y"] - floor
                px, pz = f["x"] + rx * cx, f["z"] + rz * cx
                py = floor + cy
                extra = ""
                if ring in ("road", "air") and floor is not None and py - rr < floor + 0.5:
                    extra = ", floor = %s" % F(floor, 2)
                lines.append("\t\t{ kind = \"Hoop\", cf = %s, r = %s%s }, -- %s (%s ring)" % (lua_cf(px, py, pz, f["yaw"]), F(rr, 1), extra, note, ring))
                feat_out.append({"kind": "Hoop", "ring": ring, "pos": (px, py, pz), "r": rr, "floor": floor, "road": pe.get("roadRing")})
            elif k == "Ramp":
                lines.append("\t\t{ kind = \"Ramp\", cf = %s, len = %s, w = %s, h = %s }, -- %s" % (lua_cf(f["x"], y, f["z"], f["yaw"]), F(f["len"]), F(f["w"]), F(f["h"]), note))
            elif k == "Boost":
                sx, sy, sz = f["size"]
                pad = pe.get("pad") or {}
                ys = pad.get("ys") or []
                cfs = lua_cf(f["x"], y, f["z"], f["yaw"])
                if len(ys) == 9 and min(ys) > -900:
                    # rows: back (sz -0.45 .. no: sz = -0.45 is AHEAD: q = c - look * (sz * len)), centre, front
                    fwd = (ys[0] + ys[1] + ys[2]) / 3.0  # sz = -0.45: ahead along the look
                    bwd = (ys[6] + ys[7] + ys[8]) / 3.0
                    lft = (ys[0] + ys[3] + ys[6]) / 3.0
                    rgt = (ys[2] + ys[5] + ys[8]) / 3.0
                    yc = ys[4]
                    spread = max(ys) - min(ys)
                    pitch = math.atan2(fwd - bwd, 0.9 * sz)
                    roll = math.atan2(rgt - lft, 0.9 * sx)
                    if abs(pitch) > math.radians(0.4) or abs(roll) > math.radians(0.4):
                        lx, lz = dc.look_of(f["yaw"])
                        rx, rz = dc.right_of(f["yaw"])
                        look3 = unit((lx * math.cos(pitch), math.sin(pitch), lz * math.cos(pitch)))
                        right3 = unit((rx * math.cos(roll), math.sin(roll), rz * math.cos(roll)))
                        up3 = unit(cross(right3, look3))
                        right3 = unit(cross(look3, up3))
                        cfs = lua_cf_matrix((f["x"], yc, f["z"]), right3, up3)
                        fits.append("%s boost %s: tilted %.1f deg pitch, %.1f roll" % (rid, note, math.degrees(pitch), math.degrees(roll)))
                    else:
                        cfs = lua_cf(f["x"], yc, f["z"], f["yaw"])
                    # still off the surface after the tilt (a bump, a kerb, an edge)?
                    resid = 0.0
                    for qi in range(9):
                        cz_ = (qi // 3 - 1) * -0.45  # row 0 = ahead
                        cx_ = (qi % 3 - 1) * 0.45
                        want = yc + math.tan(pitch) * (cz_ * sz) + math.tan(roll) * (cx_ * sx)
                        resid = max(resid, abs(ys[qi] - want))
                    if resid > 0.2:
                        problems.append("%s boost %s: off the surface by %.2f after the tilt (spread %.2f, road %s)" % (rid, note, resid, spread, pad.get("road")))
                    elif not pad.get("road", True):
                        fits.append("%s boost %s: on the stunt / park surface (not a road), flat (spread %.2f)" % (rid, note, spread))
                else:
                    problems.append("%s boost %s: no pad probe" % (rid, note))
                lines.append("\t\t{ kind = \"Boost\", cf = %s, size = V(%s, %s, %s) }, -- %s" % (cfs, F(sx), F(sy), F(sz), note))
            elif k == "Float":
                sx, sy, sz = f["size"]
                bottom = (f["y"] if f.get("y") is not None else y + f.get("y0", 0.0))
                cy = bottom + sy / 2
                fl = pe.get("float") or {}
                if fl.get("hits"):
                    problems.append("%s float %s: posts hit %s" % (rid, note, fl["hits"]))
                extra = ""
                if y is not None and bottom - y > 0.5:
                    extra = ", floor = %s" % F(y, 2)
                lines.append("\t\t{ kind = \"Float\", cf = %s, size = V(%s, %s, %s), lift = %s%s }, -- %s" % (lua_cf(f["x"], cy, f["z"], f["yaw"]), F(sx), F(sy), F(sz), F(f.get("lift", 0)), extra, note))
            else:
                raise ValueError("feature kind " + k)
        lines.append("\t},")
        lines.append("}")
        src = "\n".join(lines) + "\n"
        os.makedirs(TRACKS_DIR, exist_ok=True)
        with open(os.path.join(TRACKS_DIR, rid + ".lua"), "w", encoding="utf-8", newline="\n") as fh:
            fh.write(src)
        # the route line for tools/city_validate.lua and Race/RoutePaths: every path point with its surface Y; points at
        # loop tops and jump gates are "feature" points (the segments touching them are stunts: no ground-line checks)
        pline = []
        ci = 0
        for idx, (kind, d) in enumerate(r.items):
            if kind == "cp":
                ci += 1
                if d.get("loop_top"):
                    pline.append({"x": d["_pos"][0], "y": d["_pos"][1], "z": d["_pos"][2], "cp": ci, "feature": True})
                else:
                    gy = ground_y(probe, "%s:cp:%d" % (rid, ci))
                    air = bool(d.get("air"))
                    pline.append({"x": d["_pos"][0], "y": gy if gy is not None else d["_pos"][1], "z": d["_pos"][2], "cp": ci,
                                  "feature": air})
            else:
                gy = ground_y(probe, "%s:via:%d" % (rid, idx))
                pline.append({"x": d["x"], "y": gy if gy is not None else d.get("yhint", 0.4), "z": d["z"],
                              "feature": bool(d.get("feature")), "gap": bool(d.get("gap"))})
        summary[rid] = {"lap": r.lap_length(closed), "cps": cp_out, "laps": r.laps, "closed": closed, "path": pline,
                        "grid": grid_out, "features": feat_out}
        print("%s: %d cps, %d features, lap %.0f studs, %d bytes" % (rid, len(cps), len(r.features), r.lap_length(closed), len(src)))
    os.makedirs(WORK, exist_ok=True)
    with open(SUMMARY, "w", encoding="utf-8") as f:
        json.dump(summary, f, indent=1)
    allpaths = {}
    if os.path.exists(PATHS_OUT):
        with open(PATHS_OUT, "r", encoding="utf-8") as f:
            allpaths = json.load(f)
    for rid, s in summary.items():
        allpaths[rid] = {"closed": s["closed"], "path": s["path"]}
    with open(PATHS_OUT, "w", encoding="utf-8") as f:
        json.dump(allpaths, f)
    for p in problems:
        print("PROBLEM:", p)
    with open(os.path.join(WORK, "fits.txt"), "w", encoding="utf-8") as f:
        f.write("\n".join(fits))
    with open(os.path.join(WORK, "problems.txt"), "w", encoding="utf-8") as f:
        f.write("\n".join(problems))
    print("fits:", len(fits), "problems:", len(problems))


if __name__ == "__main__":
    mod = load_routes()
    routes = mod.ROUTES
    if len(sys.argv) > 2:
        routes = [r for r in routes if r.id in sys.argv[2:]]
    if sys.argv[1] == "probe":
        write_probe(routes)
    elif sys.argv[1] == "merge":
        # the probe ran in parts (probe_part_<k>.json, posted by tools/city_probe.lua): one probe_out.json
        import glob
        merged = {}
        for fn in sorted(glob.glob(os.path.join(WORK, "probe_part_*.json"))):
            with open(fn, "r", encoding="utf-8") as f:
                merged.update(json.load(f))
        with open(PROBE_OUT, "w", encoding="utf-8") as f:
            json.dump(merged, f)
        print("merged", len(merged), "points ->", PROBE_OUT)
    elif sys.argv[1] == "write":
        write_modules(routes)
