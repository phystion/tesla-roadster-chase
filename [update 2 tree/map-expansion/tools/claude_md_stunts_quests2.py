"""CLAUDE.md + HANDOVER.md + NOTES.md: the new road stunt pieces and five more quests (2026-11-22 ~02:0xZ). Run once."""
import os

HERE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ROOT = os.path.dirname(os.path.dirname(HERE))
TEXT = (
    "SEVEN NEW ROAD STUNT PIECES AND FIVE MORE QUESTS (2026-11-22 ~01:55-02:1xZ, under the lock; builders by Fable "
    "subagents from `contracts\\N_road_stunts_unique.md` / `M_quests_new_cities.md`, read line by line; reports "
    "`reports\\N.md` / `M.md`; NOT published). STUNTS (the user: \"add things like side walls to drive off too, be "
    "more unqieu then just adding what we already have\"): `62_roadstunts.lua` (dry / apply / undo / check) built "
    "`Map.MXLand.RoadStuntsmain` = 7 pieces made from parts by code, each part of a highway (its edge barrier "
    "opened, kept in `ServerStorage.MXRemoved.RoadStuntsmain`): 2 LONG WALLS (the deck's edge curls up into a wall "
    "30 high: North Spur (-261, -8251), Halo Spur (10948, -988)), 2 WAVE WALLS (three peaks 36 high: Westway (-3401, "
    "-279), Mesa Road (6806, -4686)), 2 KICK WALLS (the wall's end bends 12 degrees toward the road and throws the "
    "car back over its lanes: Westway (-4880, -460), Mesa Road (7567, -4544)), 1 GAP JUMP with three lit hexagon "
    "rings (Eastway (9834, 576)); 305 parts, 16 lights; tags Stick / Ramp / StuntGate / StuntRing / NightLight, no "
    "new script. Its own checks in the place: 0 pieces flagged (nothing in the lanes under 9 studs, foot steps at "
    "most 0.03, no faces in one plane, all anchored, CanTouch off); no stunt part touches a stop or bay. NO ROOM "
    "was found for the corkscrew (boost pads lie on the decks where it fits), the half tube and the glide (the "
    "ground beside the decks is not level). `APART` was lowered 900 -> 600 and the roadside stops were added to its "
    "list of bays. ORDER RULE: 61, then 62, then 63; undo 63 before 62 and 62 before 61 (a barrier piece two of "
    "them trimmed would come back twice). The 11 roadside stops were taken out and built again after it. QUESTS: "
    "`66_quests_mx.lua` \"apply\" with `skip = { highwire = true }` wrote blocks `-- MX QUESTS 2 BEGIN .. END` (and "
    "the order mark `--[[MX2]]`) into `Shared/Missions/Config` (66,666 bytes), `Places` (50,325), `Cast` (23,200), "
    "read back to `src\\`: arc `jackpot` + NEON MILE (ACE, ten ring gates over the Strip, 85 s, $5,400) and LONG "
    "ODDS (DICE, reach the stunt bay `pipe_04` on the Mesa Road, 50 s, $6,600); arc `coral` + BEACH BALLS (KAI, "
    "balloon tokens down the boulevard, 55 s, $5,400), OVER THE TOP (a NEW person FINN, ferry captain, at (7474, "
    "5330): reach the Halo Bridge's top, 60 s, $6,600), ISLAND RECORD (REEF, twelve gates round the ring road, "
    "280 s, $9,000); $33,000 of first clears, the two arcs $78,000. 358 of the builder's own checks, 0 failed (every "
    "person on a sidewalk, every gate / ball over a road deck, rows as Rules pays them, nothing outside its blocks "
    "changed). LEFT OUT: the roof run HIGH WIRE and its person LUX: of 121 roof-to-roof hops over Jackpot City none "
    "passed the game's own reach rules. Two fixes by the planning session: the builder's test copy is of the whole "
    "`Shared` folder (in edit mode a plain require of the standing `Shared.BankHeist` hands back the copy cached "
    "before the bank session's last push), and Coral Key's offset is written (-800, -1600) (\"auto\" read (-831, "
    "-1631)). These five lengthen the two arcs that hold THE BOSS's GETAWAY back (ten quests there now). Undo: "
    "`66_quests_mx.lua` \"undo\" BEFORE the coordinator's `MX QUESTS` block is ever taken out. Nothing played; no "
    "stills (Studio's viewport would not draw).")

P = os.path.join(ROOT, "CLAUDE.md")
d = open(P, "rb").read()
assert b"SEVEN NEW ROAD STUNT PIECES AND FIVE MORE QUESTS" not in d
ANCHOR = b" (The numbers further down this bullet are the first build"
assert d.count(ANCHOR) == 1
d = d.replace(ANCHOR, b" " + TEXT.encode("ascii") + ANCHOR)
open(P, "wb").write(d)

H = os.path.join(HERE, "HANDOVER.md")
h = open(H, "rb").read().decode("utf-8")
OLDH = "- **11-22 01:5xZ, READ THIS FIRST"
assert h.count(OLDH) == 1
open(H, "wb").write(h.replace(OLDH, "- **11-22 02:1xZ: " + TEXT + "**\n" + OLDH).encode("utf-8"))

N = os.path.join(HERE, "NOTES.md")
n = open(N, "rb").read().decode("utf-8")
open(N, "wb").write((n + "\n## NEW STUNT PIECES AND FIVE MORE QUESTS (2026-11-22 ~01:55-02:1xZ)\n" + TEXT + "\n").encode("utf-8"))
print("written", len(d))
