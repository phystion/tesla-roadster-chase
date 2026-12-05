"""Adds the no-breakdown-lane step to this job's PUBLISH STATE bullet in the project's CLAUDE.md (once; bytes and CRLF kept)."""
import os

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))))
PATH = os.path.join(ROOT, "CLAUDE.md")
ANCHOR = b"(The numbers further down this bullet are the first build"
ADD = (
    "NO BREAKDOWN LANES (same day, 11:48-11:51Z, under the lock; the user: \"for the highhways dont add a breakdown "
    "lane\", and of Halo City's: \"Halo's highways too\"): every highway of this job AND of City 2 is 66 wide (was 96 = "
    "the lanes + a 15-stud shoulder each side): the island's ring road and both bridges (`layout.lua` `RING_W = 66`), and "
    "City 2's Bayline east of its tunnel, Midway, BeltN, BeltS (`[update 2 tree\\city2\\layout.lua`, its `40_roads` run "
    "chain by chain), with AeroWest / AeroEast, Link1 / 2 / 4 / 5 and the Summit Road re-laid to the narrower decks; the "
    "charge plaza's and balloon field's `Apron` parts stretched 15 toward the road in place (attribute MXApron; "
    "`city2\\50_sides.lua` still hard-codes the old edge: fix it before it is run again); the slip roads laid again "
    "(385 lane pieces, 19 noses; the beltway lamp at (8989, 2087) moved to `ServerStorage.TrafficOverhaul2026_10_27_Removed`). "
    "Traffic.build 1,469 cars, 0 dropped, old routes unchanged; road samples 0 off level. NOT run (a play test started "
    "in the window): `verify_all`, City 2's `90_check`, and **`build\\map\\breakables.lua`: the re-laid highways' lamps "
    "and all of this job's lamps are not breakable until it runs**. Record: `[update 2 tree\\map-expansion\\NOTES.md`. "
).encode("ascii")
d = open(PATH, "rb").read()
assert d.count(ANCHOR) == 1, d.count(ANCHOR)
if ADD not in d:
    d = d.replace(ANCHOR, ADD + ANCHOR)
    open(PATH, "wb").write(d)
print("ok; CRLF kept:", d.count(b"\r\n") == d.count(b"\n"))
