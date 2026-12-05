# tools/sky_bake.py (sky agent): write tools/sky_bake.lua's pads into the sky track modules as road.pads (replacing
# any earlier bake), one pad per line: { x0, z0, x1, z1, top }.
#   python -I sky_bake.py <pads.json> <Tracks folder>
import json, os, re, sys

data = json.load(open(sys.argv[1]))
folder = sys.argv[2]
for tid, pads in data.items():
    path = os.path.join(folder, tid + ".lua")
    src = open(path, encoding="utf-8").read()
    src = re.sub(r"\n\t\tpads = \{\n(?:\t\t\t\{[^\n]*\},\n)*\t\t\},", "", src)  # an earlier bake
    lines = "".join("\t\t\t{ %s },\n" % ", ".join(("%g" % v) for v in p) for p in pads)
    block = ("\n\t\t-- catch pads, baked by tools/sky_bake.lua from this road (TrackKit/Catch.compute): { x0, z0, x1, z1, top }\n"
             "\t\tpads = {\n" + lines + "\t\t},")
    src = re.sub(r"\n\t\t-- catch pads, baked by[^\n]*", "", src)
    m = re.search(r"\n\t\twidth = [^\n]*,", src)
    assert m, tid
    src = src[:m.end()] + block + src[m.end():]
    open(path, "w", encoding="utf-8", newline="\n").write(src)
    print(tid, len(pads), "pads baked")
