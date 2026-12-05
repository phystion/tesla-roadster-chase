# Contract X (side roads), offline: the 700-stud coverage of the dry land, before and after the side roads, from the
# land shape in the layouts' terrain data (x_dump.luau's grids: the least signed shore distance over the four lands
# and the ground's height, every 32 studs) and the roads (the road data's edges as built, plus the side roads).
#   python -I x_coverage.py <dump folder> [rural.json]
# A point counts as covered when it lies within 700 of a road's deck edge (its centre-line distance less half its
# width) or of a place's footprint. Excused (the contract's): Summit City's ridge where the ground slopes over 8 %,
# and beach strips under 250 wide (an uncovered point within 250 of the shore).
import json, math, sys, os
import numpy as np

X0, Z0, STEP, NX, NZ = -19200, -10304, 32, 1357, 658
REACH = 700


def load(folder):
    with open(os.path.join(folder, "world.json"), "r") as f:
        world = json.load(f)
    land = np.fromfile(os.path.join(folder, "land32.f32"), dtype="<f4").reshape(NZ, NX)
    height = np.fromfile(os.path.join(folder, "height32.f32"), dtype="<f4").reshape(NZ, NX)
    region = np.fromfile(os.path.join(folder, "region32.u8"), dtype=np.uint8).reshape(NZ, NX)
    return world, land, height, region


def ground_at(height, x, z):
    i = int(round((x - X0) / STEP)); k = int(round((z - Z0) / STEP))
    i = max(0, min(NX - 1, i)); k = max(0, min(NZ - 1, k))
    return float(height[k, i])


# a road whose deck stands this far or more over the ground under it (the sky city's streets and its road up, 420 up)
# serves nobody on the ground there: it does not count
HIGH = 30.0


def road_segments(world, height=None):
    """the road data's edges as segments (ax, az, bx, bz, half): every drivable road as built (but decks HIGH or
    more over the land under both their ends)"""
    nodes = world["roads"]["nodes"]
    segs = []
    for e in world["roads"]["edges"]:
        a, b, kind, width = e[0], e[1], e[2], e[3]
        pa, pb = nodes[a], nodes[b]
        if height is not None:
            ga, gb = max(ground_at(height, pa[0], pa[2]), -3), max(ground_at(height, pb[0], pb[2]), -3)
            if pa[1] - ga >= HIGH and pb[1] - gb >= HIGH:
                continue
        segs.append((pa[0], pa[2], pb[0], pb[2], width / 2.0))
    return np.array(segs, dtype=np.float64)


# THE OLD MAP's terrain box (build/map/terrain.lua: x -2,800 .. 4,000, z -2,400 .. 3,600): the contract keeps the side
# roads out of the old map; an uncovered point in it is counted apart, not as a gap of this job
OLDMAP = (-2800, 4000, -2400, 3600)


def dist_field(segs, reach=REACH, base=None):
    """distance from every grid point to the nearest segment's deck edge (math.inf beyond reach + 64)"""
    d = np.full((NZ, NX), np.inf) if base is None else base.copy()
    xs = X0 + STEP * np.arange(NX)
    zs = Z0 + STEP * np.arange(NZ)
    for ax, az, bx, bz, half in segs:
        r = reach + half + 64
        i0 = max(0, int(math.floor((min(ax, bx) - r - X0) / STEP)))
        i1 = min(NX - 1, int(math.ceil((max(ax, bx) + r - X0) / STEP)))
        k0 = max(0, int(math.floor((min(az, bz) - r - Z0) / STEP)))
        k1 = min(NZ - 1, int(math.ceil((max(az, bz) + r - Z0) / STEP)))
        if i1 < i0 or k1 < k0:
            continue
        X, Z = np.meshgrid(xs[i0:i1 + 1], zs[k0:k1 + 1])
        dx, dz = bx - ax, bz - az
        l2 = dx * dx + dz * dz
        if l2 > 1e-9:
            u = np.clip(((X - ax) * dx + (Z - az) * dz) / l2, 0, 1)
        else:
            u = np.zeros_like(X)
        dd = np.sqrt((ax + dx * u - X) ** 2 + (az + dz * u - Z) ** 2) - half
        sub = d[k0:k1 + 1, i0:i1 + 1]
        np.minimum(sub, dd, out=sub)
    return d


def box_field(boxes, base):
    """the distance to a list of footprints (each a polygon of (x, z) corners): folded into `base`"""
    d = base.copy()
    xs = X0 + STEP * np.arange(NX)
    zs = Z0 + STEP * np.arange(NZ)
    for poly in boxes:
        P = np.array(poly, dtype=np.float64)
        x0, x1 = P[:, 0].min(), P[:, 0].max()
        z0, z1 = P[:, 1].min(), P[:, 1].max()
        r = REACH + 64
        i0 = max(0, int((x0 - r - X0) // STEP)); i1 = min(NX - 1, int((x1 + r - X0) // STEP) + 1)
        k0 = max(0, int((z0 - r - Z0) // STEP)); k1 = min(NZ - 1, int((z1 + r - Z0) // STEP) + 1)
        X, Z = np.meshgrid(xs[i0:i1 + 1], zs[k0:k1 + 1])
        best = np.full(X.shape, np.inf)
        inside = np.zeros(X.shape, dtype=bool)
        n = len(P)
        for j in range(n):
            ax, az = P[j]; bx, bz = P[(j + 1) % n]
            dx, dz = bx - ax, bz - az
            l2 = dx * dx + dz * dz
            u = np.clip(((X - ax) * dx + (Z - az) * dz) / l2, 0, 1)
            best = np.minimum(best, np.sqrt((ax + dx * u - X) ** 2 + (az + dz * u - Z) ** 2))
            cond = ((az > Z) != (bz > Z)) & (X < ax + dx * (Z - az) / np.where(dz == 0, 1e-9, dz))
            inside ^= cond
        best[inside] = 0
        sub = d[k0:k1 + 1, i0:i1 + 1]
        np.minimum(sub, best, out=sub)
    return d


def slope_field(height):
    gz, gx = np.gradient(height.astype(np.float64), STEP, STEP)
    return np.sqrt(gx * gx + gz * gz)


def coverage(dist, land, height, region):
    dry = land < 0
    slope = slope_field(height)
    ridge = (region == 4) & (slope > 0.08)
    covered = dry & (dist <= REACH)
    beach = dry & ~covered & (land > -250)
    xs = X0 + STEP * np.arange(NX)
    zs = Z0 + STEP * np.arange(NZ)
    Xg, Zg = np.meshgrid(xs, zs)
    old = (Xg >= OLDMAP[0]) & (Xg <= OLDMAP[1]) & (Zg >= OLDMAP[2]) & (Zg <= OLDMAP[3])
    oldmap = dry & ~covered & old & ~ridge & ~beach
    excused = dry & ~covered & (ridge | beach)
    bad = dry & ~covered & ~excused & ~oldmap
    n = int(dry.sum())
    cell = STEP * STEP
    stats = {
        "dry_points": n, "dry_area_Mstuds2": round(n * cell / 1e6, 1),
        "covered": int(covered.sum()), "covered_pct": round(100.0 * covered.sum() / n, 2),
        "excused_ridge": int((dry & ~covered & ridge).sum()), "excused_beach": int((dry & ~covered & beach & ~ridge).sum()),
        "uncovered_in_old_map": int(oldmap.sum()),
        "uncovered_not_excused": int(bad.sum()), "uncovered_not_excused_pct": round(100.0 * bad.sum() / n, 2),
        "farthest": float(np.nanmax(np.where(dry & ~excused & ~oldmap, np.minimum(dist, 99999), 0))),
    }
    per = {}
    for code, name in ((1, "south"), (2, "main"), (3, "west"), (4, "east")):
        m = dry & (region == code)
        k = int(m.sum())
        if k:
            per[name] = {"dry": k, "covered_pct": round(100.0 * (covered & m).sum() / k, 2),
                         "bad": int((bad & m).sum()), "bad_pct": round(100.0 * (bad & m).sum() / k, 2)}
    stats["per_region"] = per
    return stats, covered, excused, bad


if __name__ == "__main__":
    folder = sys.argv[1]
    world, land, height, region = load(folder)
    segs = road_segments(world, height)
    d0 = dist_field(segs)
    st, cov, exc, bad = coverage(d0, land, height, region)
    print("BEFORE:", json.dumps(st, indent=1))
    np.save(os.path.join(folder, "dist_before.npy"), d0)
    if len(sys.argv) > 2:
        with open(sys.argv[2], "r") as f:
            rural = json.load(f)
        segs2 = np.array(rural["segments"], dtype=np.float64)
        d1 = dist_field(segs2, base=d0)
        d1 = box_field(rural.get("footprints", []), d1)
        st1, cov1, exc1, bad1 = coverage(d1, land, height, region)
        print("AFTER:", json.dumps(st1, indent=1))
        np.save(os.path.join(folder, "dist_after.npy"), d1)
