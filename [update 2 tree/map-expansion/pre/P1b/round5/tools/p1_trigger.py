# P1 (walking people in every city), 2026-11-24. PEDS EVERYWHERE 2026-11-24.
# Can a city's people be due before its plan is ready? The client's own policy (Shared/Peds pending / surplus / grow,
# PedController's pick) replayed frame by frame on straight drives at the fastest car's speed between every pair of
# places (Downtown + the 8 cities) and from the spawn, with each city's build taking the number of 2 ms slices MEASURED
# (tools/p1_data/slices.json, one slice a frame), at 60 and 30 fps, and x3 slices for a slow phone.
#   desktop: every city wanted, nearest first, from the start of the session (spawn Downtown, nothing built)
#   phone:   the 2 nearest wanted, ranked from where the camera will be in LookAhead s; a swap only for a city SwapMargin
#            nearer than the farthest kept, never dropping one within KeepNear of the camera; steady start (the two nearest
#            of the start already built)
# "Due" = the camera within Draw.Out (desktop 280, phone 200) of a city's box. A miss = due while not built: its length
# in seconds is the time a ped of that city could have been drawn but was not (it fades in when ready).
#   python -I p1_trigger.py
import json
import math
import os
import re
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
MX = os.path.normpath(os.path.join(HERE, ".."))
SPEED = 310.0
PICK = 0.25
SWAP = float(sys.argv[1]) if len(sys.argv) > 1 else 300.0  # PedConfig.Walks.SwapMargin
LOOK = float(sys.argv[2]) if len(sys.argv) > 2 else 5.0  # PedConfig.Walks.LookAhead: the phone ranks cities from where the camera will be in LOOK s
KEEP_PHONE = 2
KEEPNEAR = 600.0  # PedConfig.Walks.KeepNear


def boxes():
    src = open(os.path.join(MX, "fixes", "stage_peds", "src", "Shared", "PedWalks.lua"), encoding="utf-8").read()
    out = {}
    for m in re.finditer(r'name = "([^"]+)",\s*id = (\d+),.*?box = \{ (-?\d+), (-?\d+), (-?\d+), (-?\d+) \}', src, re.S):
        out[m.group(1)] = tuple(float(m.group(i)) for i in range(3, 7))
    return out


def bdist(b, x, z):
    dx = max(b[0] - x, 0, x - b[2])
    dz = max(b[1] - z, 0, z - b[3])
    return math.hypot(dx, dz)


def run(B, frames, start, end, fps, keep, out_r, steady, factor):
    names = list(B)
    pos = list(start)
    L = math.hypot(end[0] - start[0], end[1] - start[1])
    T = L / SPEED + 3.0
    built, building = set(), None
    if steady:
        ds = sorted(names, key=lambda n: bdist(B[n], *start))
        built = set(ds[:keep])
    t, nextPick = 0.0, 0.0
    miss = {}
    dt = 1.0 / fps
    while t <= T:
        f = min(1.0, t * SPEED / L) if L > 0 else 1.0
        x, z = start[0] + (end[0] - start[0]) * f, start[1] + (end[1] - start[1]) * f
        if t >= nextPick:
            nextPick += PICK
            # (where the camera will be: its velocity x LOOK ahead, a phone only; the drive's own straight line here)
            ax, az = x, z
            if keep:
                ux, uz = (end[0] - start[0]) / max(L, 1e-9), (end[1] - start[1]) / max(L, 1e-9)
                moving = t * SPEED < L
                ax, az = (x + ux * SPEED * LOOK, z + uz * SPEED * LOOK) if moving else (x, z)
            if building is None:
                x0, z0 = x, z
                x, z = ax, az
                ds = sorted(names, key=lambda n: bdist(B[n], x, z))
                want = ds[:keep] if keep else ds
                cand = [n for n in want if n not in built]
                if cand:
                    c = cand[0]
                    ok = True
                    if keep and len(built) >= keep:
                        # (Peds.pending's margin, then Peds.surplus: the farthest not wanted, never one within KEEPNEAR of
                        # the camera itself; nothing droppable = no build)
                        far = max(built, key=lambda n: bdist(B[n], x, z))
                        if bdist(B[c], x, z) + SWAP > bdist(B[far], x, z):
                            ok = False
                        else:
                            cand2 = [n for n in built if n not in want and bdist(B[n], x0, z0) > KEEPNEAR]
                            if cand2:
                                built.discard(max(cand2, key=lambda n: bdist(B[n], x, z)))
                            else:
                                ok = False
                    if ok:
                        building = [c, math.ceil(frames[c] * factor)]
                x, z = x0, z0
        if building:
            building[1] -= 1
            if building[1] <= 0:
                built.add(building[0])
                building = None
        for n in names:
            if bdist(B[n], x, z) <= out_r and n not in built:
                miss[n] = miss.get(n, 0) + dt
        t += dt
    return miss


def main():
    B = boxes()
    sl = json.load(open(os.path.join(HERE, "p1_data", "slices.json"), encoding="utf-8"))
    frames = {r["name"]: r["frames"] for r in sl["rows"]}
    places = dict((n, ((b[0] + b[2]) / 2, (b[1] + b[3]) / 2)) for n, b in B.items())
    places["Downtown"] = (100.0, -100.0)
    lines = []
    for label, keep, out_r, steady in (("desktop", None, 280, False), ("phone", KEEP_PHONE, 200, True)):
        for fps in (60, 30):
            for factor in (1, 3):
                worst, total, drives, bad = 0.0, 0, 0, []
                starts = [("spawn", places["Downtown"])] if not steady else list(places.items())
                for sname, sp in starts:
                    for ename, ep in places.items():
                        if ename == sname:
                            continue
                        drives += 1
                        m = run(B, frames, sp, ep, fps, keep, out_r, steady, factor)
                        for n, s in m.items():
                            total += 1
                            worst = max(worst, s)
                            bad.append("%s -> %s: %s %.1f s" % (sname, ename, n, s))
                bad.sort(key=lambda s: -float(s.split()[-2]))
                lines.append("%-7s %d fps, slices x%d: %d drives at %d studs/s, %d with a city due before ready, worst %.1f s%s" % (
                    label, fps, factor, drives, SPEED, total, worst, ("; " + "; ".join(bad[:4])) if bad else ""))
    for ln in lines:
        print(ln)
    with open(os.path.join(HERE, "p1_data", "trigger_last.txt"), "w", encoding="utf-8") as f:
        f.write("\n".join(lines) + "\n")


if __name__ == "__main__":
    main()
