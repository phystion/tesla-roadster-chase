# f5_roads.py (F5): which highway chain each jump piece / bay stands beside (from stage_readback\RoadNetwork.lua), its
# distance and the deck's direction there. Read-only.
import re, os, math, sys
P = r"C:\Users\physt\Desktop\Roblox Games\Fast Games\Roadster Escape\[update 2 tree\map-expansion\stage_readback\RoadNetwork.lua"
txt = open(P, encoding="utf-8").read()
nodes = {m.group(1): (float(m.group(2)), float(m.group(4))) for m in re.finditer(r'node\("([^"]+)",\s*([-\d.]+),\s*([-\d.]+),\s*([-\d.]+)\)', txt)}
chains = []
for m in re.finditer(r'chain\("([^"]+)",\s*\{([^}]*)\},\s*\{([^}]*)\}', txt):
    ids = re.findall(r'"([^"]+)"', m.group(2))
    chains.append((m.group(1), ids, m.group(3)))
PTS = {
    "jump_07": (8201, -4469), "jump_08": (-775, -5011), "tunnel_06": (10847, -293), "tunnel_05": (259, -2681),
    "gapjump_1": (6750, -4766), "gapjump_2": (2421, -5536), "glide_1": (9603, 520), "glide_2": (10203, 632),
}
for k, (x, z) in PTS.items():
    best = None
    for name, ids, opts in chains:
        if "highway" not in opts:
            continue
        for a, b in zip(ids, ids[1:]):
            if a not in nodes or b not in nodes:
                continue
            ax, az = nodes[a]
            bx, bz = nodes[b]
            vx, vz = bx - ax, bz - az
            L2 = vx * vx + vz * vz
            t = 0 if L2 < 1e-9 else max(0, min(1, ((x - ax) * vx + (z - az) * vz) / L2))
            d = math.hypot(x - (ax + vx * t), z - (az + vz * t))
            if best is None or d < best[0]:
                L = math.sqrt(L2)
                best = (d, name, (round(vx / L, 3), round(vz / L, 3)), a, b)
    print(k, "->", best)
