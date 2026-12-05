"""CLAUDE.md, the side-roads bullet of 2026-11-22: the open line about floating fences -> what was done (bytes, CRLF kept)."""
ROOT = r"C:\Users\physt\Desktop\Roblox Games\Fast Games\Roadster Escape"
path = ROOT + r"\CLAUDE.md"
data = open(path, "rb").read()
a = data.index(b"**OPEN: fences (and a telescope) float 6 .. 12 studs")
b = data.index(b"breakables again.**", a) + len(b"breakables again.**")
new = (
    "**The first build left fences (and a telescope) floating 6 .. 12 studs where a place's yard ends on falling ground "
    "(rays do not see freshly written terrain for a few frames; a later place's yard reshaped an earlier one's ground): "
    "the subagent changed `68_rural_places.lua` (every prop set on the ground the build itself wrote, each built place's "
    "footprint off-limits to later ones, a last settling pass; its check measures a foot as the lowest point of any "
    "part) and added `68_rural_roads.lua` \"pads\" (3 round end pads tilted into their climbing deck: two were real "
    "0.08 .. 0.12 steps). REBUILT 2026-11-23 00:40Z-01:1xZ (places \"undo\" + \"apply\", \"pads\", ride walls, breakables): "
    "65 places, 171 buildings, 2,004 props, 18,867 parts, 55 lights. By hand after it (the coordinator): 22 crates / "
    "bollards / lamps at NetHarbour, SaltPans and ReefYard lifted about 0.7 onto the ground, two mast huts lowered "
    "0.46 / 0.58, the two terrain spots over MillRoad's deck at (5127, -1972) lowered again (the places' undo brings them "
    "back: do it again after any places rebuild).**"
).encode("utf-8")
out = data[:a] + new + data[b:]
# and the checks line
old2 = b"3 deck points 0.08 .. 0.12 off their node line;"
assert out.count(old2) == 1
out = out.replace(old2, b"then, after the rebuild: roads 0 problems, places 5,834 props 0 not crashable, 0 floating, 3 fences 0.60 .. 0.62 into the ground at BrookFarm (left); ride walls 2,164 buildings tagged, breakables 15,042 units;")
open(path, "wb").write(out)
print("ok", len(data), "->", len(out))
