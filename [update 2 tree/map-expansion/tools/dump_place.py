"""Read-only: dump every BasePart of a .rbxl (pos, size, rotation, flags, colour, folder path) to an .npz + print a tree."""
import sys
import json
import collections
import numpy as np

sys.path.insert(0, r"C:\Users\physt\Desktop\Roblox Games\Fast Games\Roadster Escape\build\tools")
from rbxl_parse import load

src, out = sys.argv[1], sys.argv[2]
place = load(src)
print("instances", len(place.instances))
ws = place.service("Workspace")
PARTS = {"Part", "MeshPart", "WedgePart", "CornerWedgePart", "UnionOperation", "TrussPart", "SpawnLocation", "Seat",
         "VehicleSeat", "NegateOperation", "PartOperation", "IntersectOperation"}


def count(inst):
    n = 0
    stack = [inst]
    while stack:
        c = stack.pop()
        n += 1
        stack.extend(c.children)
    return n


# tree: workspace children, two levels, big ones only
lines = []
for c in sorted(ws.children, key=lambda c: -count(c)):
    n = count(c)
    lines.append(f"{c.cls} | {c.name} | {n}")
    if n > 1500:
        sub = collections.Counter()
        subn = collections.Counter()
        for d in c.children:
            sub[(d.cls, d.name)] += 1
            subn[(d.cls, d.name)] += count(d)
        for (cl, nm), k in sorted(sub.items(), key=lambda kv: -subn[kv[0]])[:14]:
            lines.append(f"    {cl} | {nm} | x{k} | {subn[(cl, nm)]}")
print("\n".join(lines))

cls_all = collections.Counter(i.cls for i in ws.descendants())
print("classes:", dict(cls_all.most_common(40)))

rows = []
paths = {}
path_list = []
meta = []
for top in ws.children:
    stack = [(top, top.name, top.name)]
    while stack:
        inst, p1, p2 = stack.pop()
        if inst.cls in PARTS or ("CFrame" in inst.props and "size" in inst.props):
            cf = inst.props.get("CFrame")
            sz = inst.props.get("size") or inst.props.get("Size")
            if cf and sz:
                key = p2
                if key not in paths:
                    paths[key] = len(path_list)
                    path_list.append(key)
                col = inst.props.get("Color3uint8") or (163, 162, 165)
                has_img = 0
                for ch in inst.children:
                    if ch.cls in ("Decal", "Texture", "SurfaceGui", "SurfaceAppearance"):
                        has_img = 1
                rows.append(tuple(cf) + tuple(sz) + (
                    1.0 if inst.props.get("CanCollide", True) else 0.0,
                    float(inst.props.get("Transparency", 0.0) or 0.0),
                    col[0], col[1], col[2], paths[key], has_img,
                    {"Part": 0, "MeshPart": 1, "WedgePart": 2, "UnionOperation": 3}.get(inst.cls, 4),
                    float(inst.props.get("shape", 1) or 1) if inst.cls == "Part" else -1,
                ))
                meta.append((inst.cls, inst.name, inst.props.get("MeshId") or inst.props.get("MeshContent") or "",
                             inst.props.get("TextureID") or inst.props.get("TextureContent") or ""))
        for ch in inst.children:
            if ch.cls in ("Folder", "Model") and inst is top:
                stack.append((ch, p1, p1 + "/" + ch.name))
            else:
                stack.append((ch, p1, p2))
arr = np.array(rows, dtype=np.float64)
print("parts", arr.shape)
np.savez_compressed(out, a=arr)
json.dump({"paths": path_list, "meta": meta}, open(out + ".json", "w"))
print("bounds min", arr[:, 0:3].min(0), "max", arr[:, 0:3].max(0))
lighting = place.service("Lighting")
print("streaming", ws.props.get("StreamingEnabled"), "lighting children", [(c.cls, c.name) for c in lighting.children] if lighting else None)
if lighting:
    print({k: lighting.props.get(k) for k in ("ClockTime", "TimeOfDay", "Brightness", "FogEnd", "FogStart", "Technology", "Ambient", "OutdoorAmbient")})
