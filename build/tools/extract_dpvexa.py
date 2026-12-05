"""Extract every script of the DP VEXA Chassis place (read only) into a mirrored tree and
census anything that could hide code: PackageLinks, scripts under odd parents, long string
values, attributes. Usage:
    python -I build/tools/extract_dpvexa.py "<DP VEXA Chassis.rbxl>" build/extract/dpvexa
Never writes to the input file.
"""
import collections
import json
import os
import re
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from rbxl_parse import load  # noqa: E402

SCRIPTS = {"Script", "LocalScript", "ModuleScript"}
BAD = re.compile(r'[<>:"/\\|?*\x00-\x1f]')


def safe(name):
    s = BAD.sub("_", name).strip().rstrip(".")
    return s or "_"


def path_of(inst):
    parts = []
    while inst is not None:
        parts.append(inst.name or inst.cls)
        inst = inst.parent
    return list(reversed(parts))


def main():
    src, out = sys.argv[1], sys.argv[2]
    place = load(src)
    os.makedirs(out, exist_ok=True)
    index = []
    census = collections.Counter()
    odd = []
    used = set()
    for inst in place.instances.values():
        census[inst.cls] += 1
        if inst.cls == "PackageLink":
            odd.append(("PackageLink", "/".join(path_of(inst)), str(inst.props.get("PackageId"))))
        if inst.cls in ("StringValue",):
            v = inst.props.get("Value")
            if isinstance(v, str) and len(v) > 200:
                odd.append(("LongStringValue", "/".join(path_of(inst)), str(len(v))))
        if inst.cls in SCRIPTS:
            p = path_of(inst)
            parent_cls = inst.parent.cls if inst.parent else "-"
            rel = [safe(x) for x in p[:-1]]
            fname = safe(p[-1]) + "." + inst.cls + ".lua"
            d = os.path.join(out, *rel)
            key = os.path.join(d, fname).lower()
            n = 1
            while key in used:
                n += 1
                fname = safe(p[-1]) + "~" + str(n) + "." + inst.cls + ".lua"
                key = os.path.join(d, fname).lower()
            used.add(key)
            os.makedirs(d, exist_ok=True)
            source = inst.props.get("Source", "")
            if isinstance(source, bytes):
                source = source.decode("latin-1")
            with open(os.path.join(d, fname), "w", encoding="utf-8", newline="\n") as f:
                f.write(source)
            index.append({
                "class": inst.cls,
                "path": "/".join(p),
                "file": os.path.relpath(os.path.join(d, fname), out).replace("\\", "/"),
                "parentClass": parent_cls,
                "disabled": inst.props.get("Disabled"),
                "enabled": inst.props.get("Enabled"),
                "runContext": inst.props.get("RunContext"),
                "lines": source.count("\n") + 1,
                "bytes": len(source),
            })
            if parent_cls not in ("Folder", "Model", "Script", "LocalScript", "ModuleScript", "Workspace",
                                  "ServerScriptService", "ReplicatedStorage", "StarterPlayerScripts",
                                  "StarterCharacterScripts", "StarterGui", "ScreenGui", "ServerStorage",
                                  "ReplicatedFirst", "StarterPack", "Configuration", "VehicleSeat", "Frame",
                                  "Part", "Tool"):
                odd.append(("ScriptUnderOddParent", "/".join(p), parent_cls))
    index.sort(key=lambda e: e["path"])
    with open(os.path.join(out, "index.json"), "w", encoding="utf-8") as f:
        json.dump({"scripts": index, "odd": odd, "census": dict(census.most_common())}, f, indent=1)
    print(len(index), "scripts;", len(odd), "odd;", sum(census.values()), "instances")


if __name__ == "__main__":
    main()
