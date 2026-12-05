# F4 (contract F4_building_scale.md): the offline geometry shared by the F4 tools: the dump's buildings as footprints on
# the ground, the road network's decks as segments, the quest spots, the lots other sessions hold, a grid index.
# Read-only on every input. Python 3, numpy not needed.
import json, math, os, re

HERE = os.path.dirname(os.path.abspath(__file__))
MX = os.path.dirname(HERE)

# THE RULE (contract F4): the least scale a catalogue building may stand at, by its kind; a door never under 6.2
LEAST = {"Pack": 0.62, "Prefab": 0.9, "House": 1.0}
DOOR_MIN = 6.2
# the folders on the new land the builder fixes (Downtown is the reference and Rural is right: both left alone)
FIX_FOLDERS = ["FillJ", "FillC", "FillTW", "FillTE", "FillTN", "FillNH", "FillEW", "FillEE", "FillSK", "StructNH", "StructJ",
               "DistrictNH", "Stopsmain"]


def load_dump():
    D = json.load(open(os.path.join(MX, "fixes", "dump_building_scale.json"), encoding="utf-8"))
    return D["buildings"], D["prototypes"]


def match_design(b, protos):
    """the prototype a catalogue building was cloned from: its local box / its scale against each prototype's box"""
    kind = b.get("kind")
    if kind not in ("Pack", "Prefab"):
        return None, None
    s = b["scale"]
    best, err = None, 1e9
    for p in protos:
        if p["group"] != kind:
            continue
        e = abs(b["sx"] / s - p["sx"]) + abs(b["sz"] / s - p["sz"]) + 0.5 * abs(b["sy"] / s - p["sy"])
        if e < err:
            best, err = p, e
    return best, err


def folder_of(b):
    """the folder name the builder works per ("Stopsmain/stop_03" -> "Stopsmain")"""
    return b["f"].split("/")[0]


def kind_of(b):
    """Pack / Prefab / House (the kit house, by its door 8 x scale and its box) / None (part-built)"""
    k = b.get("kind")
    if k in ("Pack", "Prefab"):
        return k
    s = b["scale"]
    if s > 0 and abs(b["sx"] / s - 61.7) < 3 and abs(b["sz"] / s - 74.5) < 4 and abs(b["sy"] / s - 15.6) < 3:
        return "House"
    return None


# a footprint: centre, the unit vector of its local X (u) and of its local Z (v), half sizes along them
class Rect:
    __slots__ = ("cx", "cz", "ux", "uz", "vx", "vz", "hw", "hd", "tag")

    def __init__(self, cx, cz, ux, uz, hw, hd, tag=None):
        self.cx, self.cz, self.ux, self.uz, self.hw, self.hd, self.tag = cx, cz, ux, uz, hw, hd, tag
        # local Z = local X turned: for a Roblox frame with Y up, Z = X x Y = (ux, 0, uz) x (0, 1, 0) = (-uz, 0, ux)... the
        # right-handed frame has X x Y = Z: (ux,0,uz) x (0,1,0) = (0*0 - uz*1, uz*0 - ux*0, ux*1 - 0*0) = (-uz, 0, ux)
        self.vx, self.vz = -uz, ux

    def corners(self):
        out = []
        for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
            out.append((self.cx + self.ux * self.hw * a + self.vx * self.hd * b, self.cz + self.uz * self.hw * a + self.vz * self.hd * b))
        return out

    def radius(self):
        return math.hypot(self.hw, self.hd)

    def moved(self, along_u, along_v):
        return Rect(self.cx + self.ux * along_u + self.vx * along_v, self.cz + self.uz * along_u + self.vz * along_v, self.ux, self.uz, self.hw, self.hd, self.tag)

    def grown(self, k):
        return Rect(self.cx, self.cz, self.ux, self.uz, self.hw * k, self.hd * k, self.tag)

    def to_local(self, x, z):
        dx, dz = x - self.cx, z - self.cz
        return dx * self.ux + dz * self.uz, dx * self.vx + dz * self.vz


def rects_meet(A, B, gap):
    """the separating-axis test of two footprints grown by gap (True: closer than gap)"""
    dx, dz = B.cx - A.cx, B.cz - A.cz
    for ax, az in ((A.ux, A.uz), (A.vx, A.vz), (B.ux, B.uz), (B.vx, B.vz)):
        ra = A.hw * abs(A.ux * ax + A.uz * az) + A.hd * abs(A.vx * ax + A.vz * az)
        rb = B.hw * abs(B.ux * ax + B.uz * az) + B.hd * abs(B.vx * ax + B.vz * az)
        if abs(dx * ax + dz * az) > ra + rb + gap:
            return False
    return True


def seg_dist_point(ax, az, bx, bz, x, z):
    dx, dz = bx - ax, bz - az
    l2 = dx * dx + dz * dz
    u = 0 if l2 <= 0 else max(0.0, min(1.0, ((x - ax) * dx + (z - az) * dz) / l2))
    return math.hypot(ax + dx * u - x, az + dz * u - z)


def seg_seg_dist(p1, p2, q1, q2):
    """the least distance between two segments on the ground"""
    def inter(a, b, c, d):
        def cross(o, p, q):
            return (p[0] - o[0]) * (q[1] - o[1]) - (p[1] - o[1]) * (q[0] - o[0])
        d1, d2, d3, d4 = cross(c, d, a), cross(c, d, b), cross(a, b, c), cross(a, b, d)
        return ((d1 > 0) != (d2 > 0)) and ((d3 > 0) != (d4 > 0))
    if inter(p1, p2, q1, q2):
        return 0.0
    return min(seg_dist_point(q1[0], q1[1], q2[0], q2[1], p1[0], p1[1]), seg_dist_point(q1[0], q1[1], q2[0], q2[1], p2[0], p2[1]),
               seg_dist_point(p1[0], p1[1], p2[0], p2[1], q1[0], q1[1]), seg_dist_point(p1[0], p1[1], p2[0], p2[1], q2[0], q2[1]))


def rect_seg_dist(R, a, b):
    """the least distance from a footprint to a segment (0 if they cross or the segment is inside)"""
    la, lb = R.to_local(*a), R.to_local(*b)
    # inside?
    for p in (la, lb):
        if abs(p[0]) <= R.hw and abs(p[1]) <= R.hd:
            return 0.0
    cs = R.corners()
    best = 1e18
    for i in range(4):
        best = min(best, seg_seg_dist(cs[i], cs[(i + 1) % 4], a, b))
    return best


def rect_point_dist(R, x, z):
    lx, lz = R.to_local(x, z)
    ex, ez = max(0.0, abs(lx) - R.hw), max(0.0, abs(lz) - R.hd)
    return math.hypot(ex, ez)


class Grid:
    """a plain bucket index on the ground"""

    def __init__(self, cell=128.0):
        self.cell = cell
        self.b = {}

    def add(self, x0, z0, x1, z1, item):
        c = self.cell
        for i in range(int(math.floor(x0 / c)), int(math.floor(x1 / c)) + 1):
            for k in range(int(math.floor(z0 / c)), int(math.floor(z1 / c)) + 1):
                self.b.setdefault((i, k), []).append(item)

    def near(self, x0, z0, x1, z1):
        c = self.cell
        seen, out = set(), []
        for i in range(int(math.floor(x0 / c)), int(math.floor(x1 / c)) + 1):
            for k in range(int(math.floor(z0 / c)), int(math.floor(z1 / c)) + 1):
                for it in self.b.get((i, k), ()):
                    if id(it) not in seen:
                        seen.add(id(it))
                        out.append(it)
        return out


def yaw_axes(yaw_deg, conv):
    """(ux, uz) of the model's local X (RightVector) and its LookVector, for the dump's yaw under a convention:
    'ry' = CFrame.Angles(0, ry, 0) (ToOrientation's Y): Right (cos, -sin), Look (-sin, -cos)
    'neg' = the other sign"""
    r = math.radians(yaw_deg if conv == "ry" else -yaw_deg)
    return (math.cos(r), -math.sin(r)), (-math.sin(r), -math.cos(r))


def footprint(b, conv="ry"):
    (ux, uz), _ = yaw_axes(b["yaw"], conv)
    return Rect(b["x"], b["z"], ux, uz, b["sx"] / 2, b["sz"] / 2, b)


def look_of(b, conv="ry"):
    return yaw_axes(b["yaw"], conv)[1]


def load_net():
    N = json.load(open(os.path.join(MX, "tools", "f2_data", "net.json"), encoding="utf-8"))
    nodes = N["nodes"]
    segs = []  # (ax, az, bx, bz, half width, kind, width, y)
    for ch in N["chains"]:
        w = ch.get("width") or 36
        ns = ch["nodes"]
        for i in range(1, len(ns)):
            a, b = nodes.get(ns[i - 1]), nodes.get(ns[i])
            if a and b:
                segs.append((a[0], a[2], b[0], b[2], w / 2, ch.get("kind"), w, (a[1] + b[1]) / 2))
    for cv in N.get("curves", []):
        pts = cv["pts"]
        w = cv.get("width", 14)
        for i in range(1, len(pts)):
            a, b = pts[i - 1], pts[i]
            segs.append((a[0], a[2], b[0], b[2], w / 2, "slip", w, (a[1] + b[1]) / 2))
    return segs


def seg_grid(segs, cell=128.0):
    G = Grid(cell)
    for s in segs:
        pad = s[4] + 20
        G.add(min(s[0], s[2]) - pad, min(s[1], s[3]) - pad, max(s[0], s[2]) + pad, max(s[1], s[3]) + pad, s)
    return G


def walk_of(seg):
    """the sidewalk a street of this width has (layouts: WALK = { wide = 14, narrow = 12 }); roads with none: 0"""
    kind, w = seg[5], seg[6]
    if kind in ("highway", "slip", "dirt"):
        return 0.0
    if w >= 50:
        return 14.0
    if w in (36, 40, 32, 30):
        return 12.0
    if w == 24:
        return 8.0  # (Bowline's lanes: tools/z1b_blocks.py WALK = {52: 14, 36: 12, 24: 8})
    return 0.0  # (the rural roads, 28 wide, have no sidewalks)


def load_spots():
    W = json.load(open(os.path.join(MX, "tools", "x_dump", "world.json"), encoding="utf-8"))
    out = []
    for name, p in W["places"]["spots"].items():
        out.append((name, p[0], p[2]))
    return out


def load_taken():
    """57_fill.lua's TAKEN (the lots other sessions build on: banks, stores, the parachute shop), as boxes x0, x1, z0, z1,
    and Cloud Nine's store box (HANDOVER: not in TAKEN yet)"""
    src = open(os.path.join(MX, "57_fill.lua"), encoding="utf-8").read()
    m = re.search(r"local TAKEN = \{(.*?)\n\}", src, re.S)
    boxes = []
    if m:
        for tag, body in re.findall(r"(\w+) = \{(.*?)\},\s*(?:--[^\n]*)?\n", m.group(1) + "\n"):
            for q in re.findall(r"\{\s*(-?[\d.]+),\s*(-?[\d.]+),\s*(-?[\d.]+),\s*(-?[\d.]+)\s*\}", body):
                boxes.append((tag, float(q[0]), float(q[1]), float(q[2]), float(q[3])))
    boxes.append(("SK", 1927.3, 1960.0, 4674.4, 4705.6))  # (Cloud Nine's store, cloud1)
    return boxes
