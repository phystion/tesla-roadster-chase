# tools/t1_make_layout.py (contract T1b): layouts/main_t1.lua = today's layouts/main.lua with the pilot's block
# (tools/t1_block.lua) put in right before the layout's own checks (so the checks see the pilot's chains, and nothing
# before them does: the ground, the beds, the maps' highway names come out as today). Never edit main_t1.lua by hand:
# change the block and run this again.
#   python -I tools/t1_make_layout.py
import sys, pathlib
WORK = pathlib.Path(__file__).resolve().parent.parent
src = (WORK / "layouts" / "main.lua").read_bytes().decode("ascii")
assert "\r" not in src, "main.lua has CR line ends"
block = (WORK / "tools" / "t1_block.lua").read_bytes().decode("ascii")
assert "\r" not in block, "t1_block.lua has CR line ends"
ANCHOR = "----------------------------------------------------------------------------------------\n-- THE LAYOUT'S OWN CHECKS"
assert src.count(ANCHOR) == 1, "the anchor is not in main.lua once"
assert "CONTRACT T1b" not in src, "main.lua already holds a T1b block"
i = src.index(ANCHOR)
out = src[:i] + block + src[i:]
(WORK / "layouts" / "main_t1.lua").write_bytes(out.encode("ascii"))
print("layouts/main_t1.lua: %d bytes (main.lua %d + the block %d), the block at byte %d" % (len(out), len(src), len(block), i))
