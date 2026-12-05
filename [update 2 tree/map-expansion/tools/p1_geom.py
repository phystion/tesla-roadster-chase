# P1 (walking people in every city), 2026-11-24. PEDS EVERYWHERE 2026-11-24.
# Geometry of the measured sidewalk parts: each part's flat footprint (a rectangle) and its top height at a point.
#   footprint: a Part lying flat or tilted on a grade = its X / Z axes' flat parts x half sizes; a WedgePart lying on its
#   side (the corner fills: its up vector flat) = its back axis x sz/2 and the flat normal to it x sy/2 (a wedge's
#   triangle is taken as its whole rectangle: at most half its short side too generous; the fills are 0.3 .. 2 wide).
#   top: flat = centre y + the vertical half size; tilted = the top face's centre + its slope along the back axis. The
#   readback has r00 r02 r20 r22 and the up vector's Y only, so a tilted part's slope SIGN is unknown: `top_at` takes the
#   sign that climbs the way the street climbs (`climb` = the street's flat climb direction, from the road nodes).
import json
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import p1_parts

HERE = os.path.dirname(os.path.abspath(__file__))
CELL = 32.0

CITY_OF_FOLDER = {
    "DistrictC": "Coral Key", "SidewalksC": "Coral Key",
    "DistrictE": "Summit City", "SidewalksEE": "Summit City", "SidewalksEW": "Summit City",
    "DistrictJ": "Jackpot City", "SidewalksJ": "Jackpot City", "StructJ": "Jackpot City",
    "DistrictNH": "Neon Harbor", "SidewalksNH": "Neon Harbor", "StructNH": "Neon Harbor",
    "SidewalksSK": "Cloud Nine",
    "SidewalksTE": "East Town", "SidewalksTN": "North Town", "SidewalksTW": "West Town",
    "Tunnels": None,
    "DistrictH": "Halo City",  # ROUND 6 (contract P1b, 2026-11-24): the Double Helix district, the only Halo City sidewalks
}


class Foot:
    __slots__ = ("cx", "cz", "ax", "az", "bx", "bz", "ha", "hb", "y", "top", "slope", "row", "city", "minx", "maxx", "minz", "maxz", "tilted")

    def __init__(self, r):
        self.row = r
        top = r["path"].split(".")[1]
        self.city = CITY_OF_FOLDER.get(top)
        self.cx, self.cz = r["x"], r["z"]
        upY = r["upY"]
        rx, rz = r["r00"], r["r20"]
        bx, bz = r["r02"], r["r22"]
        mr, mb = math.hypot(rx, rz), math.hypot(bx, bz)
        self.slope = 0.0
        self.tilted = False
        if upY > 0.05:
            # flat or tilted: X and Z axes flat-ish; Y vertical-ish
            ux, uz, ha = rx / max(mr, 1e-9), rz / max(mr, 1e-9), r["sx"] / 2 * mr
            vx, vz, hb = bx / max(mb, 1e-9), bz / max(mb, 1e-9), r["sz"] / 2 * mb
            self.top = r["y"] + upY * r["sy"] / 2
            if upY < 0.9995 and mr > 0.995:
                # tilted about its right axis: the back axis climbs r12 per unit (|r12| = sqrt(1 - mb^2)), per flat stud
                r12 = math.sqrt(max(0.0, 1 - mb * mb))
                self.slope = r12 / max(mb, 1e-9)
                self.tilted = True
            elif upY < 0.9995:
                self.tilted = True  # (banked: not seen in the data; the slope term left out)
        elif mr < 0.2:
            # right axis vertical (a wedge on its side): thickness sx
            ux, uz, ha = bx / max(mb, 1e-9), bz / max(mb, 1e-9), r["sz"] / 2
            vx, vz, hb = -uz, ux, r["sy"] / 2
            self.top = r["y"] + r["sx"] / 2
        else:
            # back axis vertical: thickness sz
            ux, uz, ha = rx / max(mr, 1e-9), rz / max(mr, 1e-9), r["sx"] / 2
            vx, vz, hb = -uz, ux, r["sy"] / 2
            self.top = r["y"] + r["sz"] / 2
        self.ax, self.az, self.ha = ux, uz, ha
        self.bx, self.bz, self.hb = vx, vz, hb
        ex = abs(ux) * ha + abs(vx) * hb
        ez = abs(uz) * ha + abs(vz) * hb
        self.minx, self.maxx, self.minz, self.maxz = self.cx - ex, self.cx + ex, self.cz - ez, self.cz + ez

    def local(self, x, z):
        dx, dz = x - self.cx, z - self.cz
        return dx * self.ax + dz * self.az, dx * self.bx + dz * self.bz

    def dist(self, x, z):
        a, b = self.local(x, z)
        da = max(0.0, abs(a) - self.ha)
        db = max(0.0, abs(b) - self.hb)
        return math.hypot(da, db)

    def top_at(self, x, z, climb=None):
        if self.slope == 0.0:
            return self.top
        a, b = self.local(x, z)
        s = self.slope
        if climb is not None:
            # the back axis's flat direction against the street's climb: pick the sign that climbs with the street
            dot = self.bx * climb[0] + self.bz * climb[1]
            if dot < 0:
                s = -s
        return self.top + s * b


class Index:
    def __init__(self, foots):
        self.foots = foots
        self.grid = {}
        for i, f in enumerate(foots):
            for gx in range(int(math.floor(f.minx / CELL)), int(math.floor(f.maxx / CELL)) + 1):
                for gz in range(int(math.floor(f.minz / CELL)), int(math.floor(f.maxz / CELL)) + 1):
                    self.grid.setdefault((gx, gz), []).append(i)

    def near(self, x, z, r):
        seen = set()
        out = []
        for gx in range(int(math.floor((x - r) / CELL)), int(math.floor((x + r) / CELL)) + 1):
            for gz in range(int(math.floor((z - r) / CELL)), int(math.floor((z + r) / CELL)) + 1):
                for i in self.grid.get((gx, gz), ()):
                    if i not in seen:
                        seen.add(i)
                        out.append(self.foots[i])
        return out

    def nearest(self, x, z, r=6.0):
        best, bf = math.inf, None
        for f in self.near(x, z, r):
            d = f.dist(x, z)
            if d < best:
                best, bf = d, f
        return best, bf


def load_foots():
    rows = p1_parts.walk_rows(p1_parts.load())
    foots = [Foot(r) for r in rows]
    return foots


def load_net():
    with open(os.path.join(HERE, "p1_data", "net.json"), encoding="utf-8") as f:
        return json.load(f)
