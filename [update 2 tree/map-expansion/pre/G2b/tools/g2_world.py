# Contract G2 (things to do): the shared world data for the design and plan tools, offline, read only.
#   from g2_world import World; w = World()
# Sources: tools/g2_data/world.json (tools/g2_dump.luau: every standing layout's chains, the side roads' places, groves,
# rocks, boost pads, the designed ground per region on a 64 grid), tools/x_dump (contract X's dump: the shore distance
# and the ground on a 32 grid, the quest spots), reports/X_obstacles_from_studio.csv (what Studio measured standing).
import json, os, math, csv
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
MX = os.path.dirname(HERE)
X0, Z0, STEP, NX, NZ = -19200, -10304, 32, 1357, 658  # x_dump's grids (tools/x_coverage.py)


class World:
    def __init__(self):
        with open(os.path.join(HERE, "g2_data", "world.json"), "r") as f:
            self.w = json.load(f)
        xd = os.path.join(HERE, "x_dump")
        self.land = np.fromfile(os.path.join(xd, "land32.f32"), dtype="<f4").reshape(NZ, NX)
        self.height = np.fromfile(os.path.join(xd, "height32.f32"), dtype="<f4").reshape(NZ, NX)
        self.region = np.fromfile(os.path.join(xd, "region32.u8"), dtype=np.uint8).reshape(NZ, NX)
        with open(os.path.join(xd, "world.json"), "r") as f:
            xw = json.load(f)
        self.spots = xw["places"]["spots"]  # quest people (name -> {cf / pos})
        self.courses = xw["places"].get("courses", {})
        self.zones = xw["places"].get("zones", {})
        self.obstacles = []
        with open(os.path.join(MX, "reports", "X_obstacles_from_studio.csv"), newline="") as f:
            for row in csv.DictReader(f):
                self.obstacles.append({k: (float(v) if k not in ("kind", "name") else v) for k, v in row.items()})
        self.rural = self.w["regions"]["rural"]

    # the ground of the layouts (x_dump's 32 grid), bilinear; the sea floor at sea
    def ground(self, x, z):
        fx, fz = (x - X0) / STEP, (z - Z0) / STEP
        ix, iz = int(math.floor(fx)), int(math.floor(fz))
        if ix < 0 or iz < 0 or ix >= NX - 1 or iz >= NZ - 1:
            return -30.0
        tx, tz = fx - ix, fz - iz
        h = self.height
        a = h[iz, ix] * (1 - tx) + h[iz, ix + 1] * tx
        b = h[iz + 1, ix] * (1 - tx) + h[iz + 1, ix + 1] * tx
        return float(a * (1 - tz) + b * tz)

    def shore(self, x, z):  # signed distance to the shore, negative on land
        ix, iz = int(round((x - X0) / STEP)), int(round((z - Z0) / STEP))
        if ix < 0 or iz < 0 or ix >= NX or iz >= NZ:
            return 1e9
        return float(self.land[iz, ix])

    def regionAt(self, x, z):  # 0 sea, 1 south, 2 main, 3 west, 4 east
        ix, iz = int(round((x - X0) / STEP)), int(round((z - Z0) / STEP))
        if ix < 0 or iz < 0 or ix >= NX or iz >= NZ:
            return 0
        return int(self.region[iz, ix])

    def chains(self, regions=None):
        for r, R in self.w["regions"].items():
            if regions and r not in regions:
                continue
            for ch in R["chains"]:
                yield r, ch

    def spot_points(self):
        out = []
        for name, s in self.spots.items():
            p = s.get("pos") or s.get("cf") if isinstance(s, dict) else s
            if isinstance(p, list) and len(p) >= 3:
                out.append((name, p[0], p[2]))
            elif isinstance(p, dict) and "x" in p:
                out.append((name, p["x"], p["z"]))
        return out


def seg_dist(px, pz, ax, az, bx, bz):
    dx, dz = bx - ax, bz - az
    l2 = dx * dx + dz * dz
    t = 0.0 if l2 < 1e-9 else max(0.0, min(1.0, ((px - ax) * dx + (pz - az) * dz) / l2))
    qx, qz = ax + dx * t, az + dz * t
    return math.hypot(px - qx, pz - qz), t
