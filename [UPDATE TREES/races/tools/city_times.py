"""City agent: race-time estimate for the ground routes (a speed profile along tools/city_paths.json).

Model (rough, for the 1.5-3 minute target, not physics): the car brakes for every corner of the route line to
v = sqrt(LatAcc x r), r = the corner radius the polyline allows (tight street corners capped at 40 studs), loop tops
at 55 studs/s; it accelerates with a(v) = Accel x (1 - (v / Top)^2) (+ BOOST's 70 studs/s^2 for BoostShare of the
time, top x 1.35 while boosting), brakes at 90 studs/s^2. Lap 1 starts from rest; the laps after start rolling.
  python -I city_times.py
"""
import json
import math
import os

HERE = os.path.dirname(os.path.abspath(__file__))
PATHS = os.path.join(HERE, "city_paths.json")
LAPS = {"CityDowntown": 2, "CityRing": 2, "CityCoast": 2, "CityUptown": 2, "CityIndustry": 2, "CityPark": 2, "CityViaduct": 2}

CARS = {
    # top speed studs/s (Config.stats: 120 + 8 x Speed level, + engine), accel studs/s^2 (38 + 3 x level, + engine)
    "stock": {"top": 120.0, "accel": 38.0, "boost": 0.25},
    "mid": {"top": 150.0, "accel": 50.0, "boost": 0.35},
    "maxed": {"top": 180.0, "accel": 60.0, "boost": 0.45},
}
LAT = 70.0  # studs/s^2 of cornering grip (arcade)
BRAKE = 90.0
TIGHT_R = 40.0  # a street corner (over 50 degrees) can't be taken wider than this
LOOP_V = 55.0


def profile(pts, closed, car):
    n = len(pts)
    segs = []
    order = list(range(n)) + ([0] if closed else [])
    for a, b in zip(order[:-1], order[1:]):
        pa, pb = pts[a], pts[b]
        L = math.dist((pa["x"], pa["y"], pa["z"]), (pb["x"], pb["y"], pb["z"]))
        segs.append((a, b, L))
    # corner speed cap at each vertex
    cap = [1e9] * n
    for i in range(n):
        if not closed and (i == 0 or i == n - 1):
            continue
        p0, p1, p2 = pts[i - 1], pts[i], pts[(i + 1) % n]
        v1 = (p1["x"] - p0["x"], p1["z"] - p0["z"])
        v2 = (p2["x"] - p1["x"], p2["z"] - p1["z"])
        l1, l2 = math.hypot(*v1), math.hypot(*v2)
        if l1 < 1e-6 or l2 < 1e-6:
            continue
        c = max(-1.0, min(1.0, (v1[0] * v2[0] + v1[1] * v2[1]) / (l1 * l2)))
        th = math.acos(c)
        if th < 0.02:
            continue
        r = (min(l1, l2) / 2) / math.tan(th / 2)
        if th > math.radians(50):
            r = min(r, TIGHT_R)
        cap[i] = math.sqrt(LAT * max(r, 8.0))
        if p1.get("feature") and p1.get("cp") and abs(p1["y"] - p0["y"]) > 30:
            cap[i] = LOOP_V
    top = car["top"] * (1 + 0.35 * car["boost"])
    def acc(v):
        return car["accel"] * max(0.08, 1 - (v / car["top"]) ** 2) + 70.0 * car["boost"] * max(0.0, 1 - (v / top) ** 2)
    # the speed at each vertex: forward pass with acceleration, backward pass with braking
    def run(v0):
        v = [0.0] * (len(segs) + 1)
        v[0] = v0
        for k, (a, b, L) in enumerate(segs):
            # integrate acceleration over L in small steps
            s, vv = 0.0, v[k]
            while s < L:
                ds = min(4.0, L - s)
                vv = math.sqrt(max(0.0, vv * vv + 2 * acc(vv) * ds))
                s += ds
            v[k + 1] = min(vv, cap[b] if b < n else 1e9, top)
        for k in range(len(segs) - 1, -1, -1):
            a, b, L = segs[k]
            v[k] = min(v[k], math.sqrt(v[k + 1] ** 2 + 2 * BRAKE * L), cap[a] if not (k == 0 and v0 == 0.0) else v[k])
        t = 0.0
        for k, (a, b, L) in enumerate(segs):
            avg = max(5.0, (v[k] + v[k + 1]) / 2)
            t += L / avg
        return t, v[-1]
    return run


def main():
    data = json.load(open(PATHS))
    print("%-13s %7s %5s  %s" % ("route", "lap", "laps", "  ".join("%-17s" % k for k in CARS)))
    out = {}
    for rid, P in data.items():
        pts, closed = P["path"], P["closed"]
        L = sum(math.dist((pts[i]["x"], pts[i]["y"], pts[i]["z"]), (pts[(i + 1) % len(pts)]["x"], pts[(i + 1) % len(pts)]["y"], pts[(i + 1) % len(pts)]["z"]))
                for i in range(len(pts) if closed else len(pts) - 1))
        laps = LAPS.get(rid, 1)
        cells = []
        out[rid] = {"lap": L, "laps": laps}
        for name, car in CARS.items():
            run = profile(pts, closed, car)
            t1, vend = run(0.0)
            total = t1
            for _ in range(laps - 1):
                t, vend = run(vend)
                total += t
            out[rid][name] = total
            cells.append("%5.0f s (%4.1f min)" % (total, total / 60))
        print("%-13s %7.0f %5d  %s" % (rid, L, laps, "  ".join(cells)))
    json.dump(out, open(os.path.join(HERE, "city_times.json"), "w"), indent=1)


if __name__ == "__main__":
    main()
