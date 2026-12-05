"""City agent route design core: route specs (XZ + headings), probes for Y, Lua module writer, renders.

Heading convention (degrees, same as the modules' cf(x, y, z, yaw)): yaw 0 = north (-Z), 90 = west (-X),
180 = south (+Z), -90 = east (+X). LookVector = (-sin yaw, 0, -cos yaw).
"""
import json
import math
import os

HERE = os.path.dirname(os.path.abspath(__file__))


def yaw_of(dx, dz):
    """Yaw (deg) whose LookVector points along (dx, dz)."""
    return math.degrees(math.atan2(-dx, -dz))


def look_of(yaw):
    r = math.radians(yaw)
    return (-math.sin(r), -math.cos(r))


def right_of(yaw):
    """RightVector (XZ) for a level CFrame with this yaw: look x up."""
    lx, lz = look_of(yaw)
    # right = look x up = (lx,0,lz) x (0,1,0) = (0*0 - lz*1, lz*0 - lx*0, lx*1 - 0*0) = (-lz, 0, lx)
    return (-lz, lx)


def dist(a, b):
    return math.hypot(b[0] - a[0], b[1] - a[1])


def norm(dx, dz):
    m = math.hypot(dx, dz)
    return (dx / m, dz / m) if m > 1e-9 else (0.0, -1.0)


class Route:
    def __init__(self, tid, name, order, laps, note="", closed=True):
        # closed = a circuit (the route comes back to its start / finish line; the grid stands behind it), whatever
        # the number of laps (every race is 1 lap since 2026-11-06: user, "Make races 1 lap")
        self.id, self.name, self.order, self.laps, self.note, self.closed = tid, name, order, laps, note, closed
        self.items = []  # ordered: ("cp", dict) | ("via", dict)
        self.features = []
        self.grid_spec = None
        self.grid_cfs = None  # resolved later

    # path -------------------------------------------------------------------------------------
    def cp(self, x, z, w, **kw):
        d = {"x": x, "z": z, "w": w}
        d.update(kw)
        self.items.append(("cp", d))
        return d

    def via(self, x, z, **kw):
        d = {"x": x, "z": z}
        d.update(kw)
        self.items.append(("via", d))
        return d

    # features ---------------------------------------------------------------------------------
    def feat(self, kind, **kw):
        d = {"kind": kind}
        d.update(kw)
        self.features.append(d)
        return d

    def grid(self, x, z, yaw, rows=4, gap_x=12.0, gap_z=18.0, stagger=0.0, **kw):
        self.grid_spec = {"x": x, "z": z, "yaw": yaw, "rows": rows, "gap_x": gap_x, "gap_z": gap_z, "stagger": stagger}
        self.grid_spec.update(kw)

    def grid_lanes(self, lanes, rows=4, front=14.0, gap=18.0, stagger=9.0):
        """tracks2 (2026-11-06): the grid ON THE ROAD just behind the start / finish line (the last checkpoint), in
        lanes: two columns at these offsets (studs right of the line's centre, looking along the race), rows `gap`
        apart starting `front` behind the line, the right column `stagger` further back. The line's x / z must be
        the road's centre and the road behind it straight for front + 3 gaps + stagger + 8 studs."""
        self.grid_spec = {"lanes": tuple(lanes), "rows": rows, "front": front, "gap": gap, "stagger": stagger}

    # derived ----------------------------------------------------------------------------------
    def cps(self):
        return [d for k, d in self.items if k == "cp"]

    def points(self):
        return [d for k, d in self.items]

    def grid_yaw(self):
        g = self.grid_spec
        if "lanes" in g:
            return self.cps()[-1]["yaw"]
        return g["yaw"]

    def grid_slots_xz(self):
        g = self.grid_spec
        if "lanes" in g:
            sf = self.cps()[-1]
            lx, lz = look_of(sf["yaw"])
            rx, rz = right_of(sf["yaw"])
            out = []
            for row in range(g["rows"]):
                for col in (0, 1):
                    back = g["front"] + row * g["gap"] + (g["stagger"] if col == 1 else 0.0)
                    lat = g["lanes"][col]
                    out.append((sf["x"] - lx * back + rx * lat, sf["z"] - lz * back + rz * lat))
            return out
        lx, lz = look_of(g["yaw"])
        rx, rz = right_of(g["yaw"])
        out = []
        for row in range(g["rows"]):
            for col in (0, 1):
                side = -1 if col == 0 else 1  # slot 1 left (pole), slot 2 right
                back = row * g["gap_z"] + (g["stagger"] if col == 1 else 0.0)
                x = g["x"] + rx * side * g["gap_x"] / 2 - lx * back
                z = g["z"] + rz * side * g["gap_x"] / 2 - lz * back
                out.append((x, z))
        return out

    def resolve_headings(self, closed):
        """Each cp gets yaw: explicit 'yaw', or the direction from the previous path point to the next."""
        pts = self.points()
        n = len(pts)
        for i, d in enumerate(pts):
            if d.get("yaw") is not None:
                continue
            if i == 0:
                prev = pts[-1] if closed else None
            else:
                prev = pts[i - 1]
            nxt = pts[i + 1] if i + 1 < n else (pts[0] if closed else None)
            mode = d.get("look", "in")
            if mode == "in" and prev is not None:
                vx, vz = norm(d["x"] - prev["x"], d["z"] - prev["z"])
            elif mode == "out" and nxt is not None:
                vx, vz = norm(nxt["x"] - d["x"], nxt["z"] - d["z"])
            else:  # bisector
                a = norm(d["x"] - prev["x"], d["z"] - prev["z"]) if prev else (0, 0)
                b = norm(nxt["x"] - d["x"], nxt["z"] - d["z"]) if nxt else (0, 0)
                vx, vz = norm(a[0] + b[0], a[1] + b[1])
            d["yaw"] = yaw_of(vx, vz)

    def lap_length(self, closed):
        pts = self.points()
        L = 0.0
        for i in range(len(pts) - 1):
            L += dist((pts[i]["x"], pts[i]["z"]), (pts[i + 1]["x"], pts[i + 1]["z"]))
        if closed and pts:
            L += dist((pts[-1]["x"], pts[-1]["z"]), (pts[0]["x"], pts[0]["z"]))
        return L


def fmt(v, nd=1):
    s = ("%." + str(nd) + "f") % v
    if "." in s:
        s = s.rstrip("0").rstrip(".")
    if s in ("-0", ""):
        s = "0"
    return s
