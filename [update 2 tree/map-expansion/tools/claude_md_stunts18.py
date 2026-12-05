"""CLAUDE.md + HANDOVER.md: eighteen stunt pieces across three regions (2026-11-22 07:45-08:0xZ). Run once."""
import os

HERE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ROOT = os.path.dirname(os.path.dirname(HERE))
TEXT = (
    "EIGHTEEN ROAD STUNT PIECES ACROSS THE MAINLAND, CORAL KEY AND NEON HARBOR (2026-11-22 07:45-08:0xZ, window "
    "`instance:c4r-f2c`, one lock take; code by an OPUS subagent at high effort from "
    "`contracts\\S_roadstunts_more_room.md`, every changed line read; report `reports\\S.md`; NOT published; the user: "
    "\"use opus agents to deploy\"). THIS REPLACES THE SEVEN PIECES OF 02:0xZ. `62_roadstunts.lua` now: a junction "
    "closes only its own side of a highway (a one-sided piece may stand across the road from one when its own "
    "barrier runs unbroken 60 past each end and every slip nose across is 150+ along from its opening); the cities' "
    "ring roads take one-sided pieces on their OUTER side; ground beside a deck that is within 10 of level, at most "
    "6 over and 6 under the deck is levelled to 2.4 under the deck's top in the material found there (the planning "
    "session's numbers: the agent's 7 under left 5 studs of air under a wall's backing), each box of terrain copied "
    "first (`Terrain:CopyRegion`, kept in `ServerStorage.MXRemoved.RoadStunts<tag>`, pasted back by \"undo\"); the "
    "corkscrew's `want` is 0 (it sets a car down on the oncoming side: the user has not asked for it). BUILT: "
    "`Map.MXLand.RoadStuntsmain` = 12 (2 long walls, 2 wave walls, 2 plain \"kick\" walls, 2 gap jumps with rings, 2 "
    "half tubes, 2 glides with a low-gravity corridor; 568 parts, 30 lights; 142 terrain boxes copied, cuts up to "
    "1.8, fills up to 1.6), `RoadStuntssouth` = 4 on the Coral Loop's outer side (2 long walls, 1 wave, 1 kick wall; "
    "162 parts), `RoadStuntswest` = 2 on Neon Harbor's ring (86 parts); the east none (its ground would need a "
    "17.9 cut into the ridge). The mainland's roadside stops were taken out before and built again after: FIVE now "
    "(the pieces took their stretches). CHECKS IN THE PLACE: 0 pieces flagged in all three regions (nothing in the "
    "lanes under 9 studs, foot steps at most 0.03, no faces in one plane, no terrain at or over a road within 40, all "
    "anchored, CanTouch off); no stunt part touches a stop or bay; terrain over a road on the whole network: the "
    "same 39 points on 3 old roads; breakables 10,874 units; the quest builders' own \"check\" after it 362 / 0 and "
    "652 / 0. Workspace 182,107 parts. `ServerStorage.MXRemoved.KickwallPlain` holds parts of pieces that are gone: "
    "never run `tools\\kickwall_plain.lua` \"undo\". ORDER RULE: 61, 62, 63; undo 63 before 62 and 62 before 61. "
    "Nothing driven: whether a car holds a wall, the glide's low gravity outside a race and every landing are the "
    "user's to try.")

P = os.path.join(ROOT, "CLAUDE.md")
d = open(P, "rb").read()
assert b"EIGHTEEN ROAD STUNT PIECES ACROSS THE MAINLAND" not in d
ANCHOR = b" (The numbers further down this bullet are the first build"
assert d.count(ANCHOR) == 1
d = d.replace(ANCHOR, b" " + TEXT.encode("ascii") + ANCHOR)
open(P, "wb").write(d)

H = os.path.join(HERE, "HANDOVER.md")
h = open(H, "rb").read().decode("utf-8")
OLDH = "- **11-22 06:0xZ: "
assert h.count(OLDH) == 1
open(H, "wb").write(h.replace(OLDH, "- **11-22 08:0xZ: " + TEXT + "**\n" + OLDH).encode("utf-8"))
print("written", len(d))
