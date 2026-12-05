r"""tools/z2_splice.py (contract Z2, 2026-11-22): writes layouts/main.lua = the original (pre/Z2/layouts/main.lua, byte for
byte the file as it stood before contract Z2) with Jackpot City's structure block (tools/z2_block.lua) put in right
before the line `table.sort(W.Signals) -- (south's way: ...)` (after the north town's block: every chain before it keeps
its place and every older edge of the road data its index), and the layout's own deck-overlap check widened by ONE
clause (`or (W.Z2 ~= nil and W.Z2.over(p, q))`: the Skyway may pass over another deck where it is 18+ above it). Writes LF
line ends, ASCII only; refuses an original or a block that is not what it expects.

    python -I tools/z2_splice.py pre/Z2/layouts/main.lua tools/z2_block.lua layouts/main.lua
Undo: copy pre/Z2/layouts/main.lua back over layouts/main.lua.
"""
import sys

orig_path, block_path, out_path = sys.argv[1], sys.argv[2], sys.argv[3]
src = open(orig_path, "rb").read()
assert b"\r" not in src, "the original has CR bytes"
block = open(block_path, "rb").read().replace(b"\r\n", b"\n")
for i, ch in enumerate(block):
    assert ch < 128, "the block has a non-ASCII byte at %d" % i
anchor = b"table.sort(W.Signals) -- (south's way: a junction's place in RoadNetwork.Signals sets its lights' offset)\n"
assert src.count(anchor) == 1, "anchor"
i = src.index(anchor)
# the block ends with "end\n"; it goes right before the sort line (after the north town's block)
assert block.startswith(b"\n") and block.endswith(b"end\n")
out = src[:i] + block[1:] + src[i:]
old = (b"\t\t\tassert(dist >= p.half + q.half - 0.01 or shares(p.ch, q.ch, at, p.half + q.half + 60),\n")
new = (b"\t\t\tassert(dist >= p.half + q.half - 0.01 or shares(p.ch, q.ch, at, p.half + q.half + 60) or (W.Z2 ~= nil and W.Z2.over(p, q)), -- (Z2: W.Z2.over)\n")
assert out.count(old) == 1, "the check's assert line"
out = out.replace(old, new)
open(out_path, "wb").write(out)
print("written %s: %d bytes (original %d, block %d)" % (out_path, len(out), len(src), len(block) - 1))
