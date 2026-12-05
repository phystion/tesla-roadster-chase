"""CLAUDE.md + HANDOVER.md + NOTES.md: quests for Neon Harbor and Summit City (2026-11-22 05:58-06:0xZ). Run once."""
import os

HERE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ROOT = os.path.dirname(os.path.dirname(HERE))
TEXT = (
    "QUESTS FOR NEON HARBOR AND SUMMIT CITY: FOUR NEW PEOPLE, EIGHT QUESTS (2026-11-22 05:58-06:0xZ, window "
    "`instance:c4r-f2c`, under the lock; builder by an OPUS subagent at high effort from "
    "`contracts\\R_quests_neon_summit.md`, read by the planning session; report `reports\\R.md`; NOT published; the "
    "user that hour: \"use opus to deploy code now\"). `67_quests_cities.lua` (dry / apply / undo / check, modelled on "
    "66) wrote blocks `-- MX QUESTS 3 BEGIN .. END` and the order mark `--[[MX3]]` (before GETAWAY) into "
    "`Shared/Missions/Config` (76,157 bytes), `Places` (56,412), `Cast` (25,033), read back to `src\\` (before: "
    "`backups\\2026-11-21-map-expansion-stage1\\pre_quests3\\`); the `MX QUESTS`, `MX QUESTS 2` and the bank session's "
    "`ROBBERY PLACES` blocks untouched. NEON HARBOR, arc `neon` ($27,900): NIKO, crane operator, (-11196, -1060) on "
    "avenue 8's sidewalk by the docks; OPAL, night-market cook, (-13345, -1950) on the park's west edge; CARGO SPILL "
    "(NIKO, tokens along the three dock roads, 200 s, $6,000), MARKET RUN (NIKO -> OPAL, 75 s, $5,400), BROADWAY "
    "(OPAL, a ring gate over each stretch of the diagonal avenue, 165 s, $7,500), LIGHTS OUT (OPAL, escape 150 s, "
    "police stage 2 .. 4 a stage every 45 s, $9,000). SUMMIT CITY, arc `summit` ($33,000): BRAM, ski patrol, (15784, "
    "400) on the west flank; ELKE, hut keeper, (18424, -400) at the switchback's foot; HIGH PASS (BRAM, reach the "
    "crest road at (17300, 90, -326), 55 s, $5,400), HAIRPINS (ELKE, ring gates up the switchback, 70 s, $6,600), "
    "SNOWDRIFT (ELKE, tokens along the ring road's cutting, 100 s, $6,000), LONG HAUL (BRAM -> NIKO in Neon Harbor, "
    "27,019 studs straight, no clock, $15,000). Both arcs are open from the start. The builder's own checks in the "
    "place: 656, 0 failed (each person on a sidewalk at 0.80 with a road 6 ahead and nothing in their box; every "
    "gate / token / zone over a road deck; rows as Rules pays and unlocks them; no clock over 38 studs/s in straight "
    "lines; the bank block byte for byte unchanged). One change by the planning session: the switchback's gates "
    "stand LEVEL (the builder leaned them with the deck; every ring the game has is level). The 18 new-city quests "
    "pay $138,900 in first clears; repeating them all as often as the 10-minute rule allows is $208,350 an hour at "
    "most (not reachable: the drives are long). FOUR ARCS now hold THE BOSS's GETAWAY back (jackpot, coral, neon, "
    "summit: 18 quests). Studio = disk 295 / 295. NOT played: the four people's looks, every clock at real driving "
    "speed, police routing in Neon Harbor for LIGHTS OUT, turning round at the dock roads' dead ends. A tunnel tube "
    "in the cutting would fail SNOWDRIFT's \"nothing over the road\" check: run its \"check\" after any tunnel work. "
    "Undo: `67_quests_cities.lua` \"undo\". ALSO (files only): `57_fill.lua` `TAKEN` = the lots other sessions build "
    "on (two banks, three store lots offered to the bank session: `FillJ.J_100`, `FillJ.J_069`, `FillC.C_273`, its "
    "note `store-lots-from-map-session.md` in the group's notes).")

P = os.path.join(ROOT, "CLAUDE.md")
d = open(P, "rb").read()
assert b"QUESTS FOR NEON HARBOR AND SUMMIT CITY: FOUR NEW PEOPLE" not in d
ANCHOR = b" (The numbers further down this bullet are the first build"
assert d.count(ANCHOR) == 1
d = d.replace(ANCHOR, b" " + TEXT.encode("ascii") + ANCHOR)
open(P, "wb").write(d)

H = os.path.join(HERE, "HANDOVER.md")
h = open(H, "rb").read().decode("utf-8")
OLDH = "- **11-22 05:4xZ: THE USER: \"use opus to deploy code now\""
assert h.count(OLDH) == 1
open(H, "wb").write(h.replace(OLDH, "- **11-22 06:0xZ: " + TEXT + "**\n" + OLDH).encode("utf-8"))

N = os.path.join(HERE, "NOTES.md")
n = open(N, "rb").read().decode("utf-8")
open(N, "wb").write((n + "\n## QUESTS FOR NEON HARBOR AND SUMMIT CITY (2026-11-22 05:58-06:0xZ)\n" + TEXT + "\n").encode("utf-8"))
print("written", len(d))
