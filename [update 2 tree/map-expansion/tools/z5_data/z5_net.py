# Z5 (Halo City), phase 1: read today's road data (src/Shared/RoadNetwork.lua) into plain tables.
# Read-only on src/. Writes tools/z5_data/net.json (nodes, chains, slip rows, signals) for the plan picture.
# Run: python -I z5_net.py
import json
import os
import re

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.normpath(os.path.join(HERE, "..", "..", "..", ".."))
SRC = os.path.join(ROOT, "src", "Shared", "RoadNetwork.lua")

NODE = re.compile(r'^\s*node\("([^"]+)",\s*(-?[\d.]+),\s*(-?[\d.]+),\s*(-?[\d.]+)\)')
CHAIN = re.compile(r'^\s*chain\("([^"]+)",\s*\{([^}]*)\}\s*(?:,\s*\{([^}]*)\})?')
SLIP = re.compile(r'\{\s*node\s*=\s*"([^"]+)",\s*(street|road)\s*=\s*"([^"]+)"')


def parse():
    nodes, chains, slips, block = {}, [], [], "OLD"
    with open(SRC, encoding="utf-8") as f:
        lines = f.read().split("\n")
    for ln in lines:
        m = re.match(r"^-- (CITY2|MX [A-Z]+|TUNNELS) BEGIN", ln)
        if m:
            block = m.group(1)
            continue
        if re.match(r"^-- (CITY2|MX [A-Z]+|TUNNELS) END", ln):
            block = "OLD"
            continue
        m = NODE.match(ln)
        if m:
            nodes[m.group(1)] = [float(m.group(2)), float(m.group(3)), float(m.group(4)), block]
            continue
        m = CHAIN.match(ln)
        if m:
            names = re.findall(r'"([^"]+)"', m.group(2))
            opt = {}
            for k, v in re.findall(r'(\w+)\s*=\s*("[^"]*"|[\w.\-]+)', m.group(3) or ""):
                v = v.strip('"')
                if v in ("true", "false"):
                    opt[k] = v == "true"
                else:
                    try:
                        opt[k] = float(v)
                    except ValueError:
                        opt[k] = v
            chains.append({"name": m.group(1), "nodes": names, "opt": opt, "block": block})
            continue
        m = SLIP.search(ln)
        if m:
            slips.append({"node": m.group(1), "kind": m.group(2), "to": m.group(3)})
    # the lights list
    text = "\n".join(lines)
    sig = []
    m = re.search(r"RoadNetwork\.Signals\s*=\s*\{(.*?)\n\}", text, re.S)
    if m:
        sig = re.findall(r'"([^"]+)"', m.group(1))
    return nodes, chains, slips, sig


if __name__ == "__main__":
    nodes, chains, slips, sig = parse()
    out = {"nodes": nodes, "chains": chains, "slips": slips, "signals": sig}
    with open(os.path.join(HERE, "net.json"), "w", encoding="utf-8") as f:
        json.dump(out, f)
    by = {}
    for c in chains:
        by[c["block"]] = by.get(c["block"], 0) + 1
    print("nodes", len(nodes), "chains", len(chains), "slips", len(slips), "signals", len(sig))
    print(by)
    missing = sorted({n for c in chains for n in c["nodes"] if n not in nodes})
    print("chain nodes without a node line:", len(missing), missing[:12])
