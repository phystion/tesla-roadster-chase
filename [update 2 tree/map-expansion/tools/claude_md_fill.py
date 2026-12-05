"""Adds the west / east undo and the Jackpot City + Coral Key building fill to this job's PUBLISH STATE bullet in the
project's CLAUDE.md (once; bytes and CRLF kept)."""
import os

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))))
PATH = os.path.join(ROOT, "CLAUDE.md")
ANCHOR = b"(The numbers further down this bullet are the first build"
ADD = (
    "CHANGED IN THE MAIN PLACE, NOT PUBLISHED (17:19-17:41Z, under the lock; record: NOTES.md \"THE ONE-HOUR DEADLINE"
    "\"): THE WEST'S AND THE EAST'S FRAMES ARE TAKEN DOWN AGAIN; JACKPOT CITY AND CORAL KEY HAVE BUILDINGS. This "
    "overrides the two blocks before it. The user drove the frames: \"neon harbor is way too far, summit city is too "
    "far too. same with coral loop a little\"; measured from the old map's edge at the stock 120 studs/s: Neon Harbor "
    "2 min 47 s, Summit City 2 min 35 s, Coral Key's bridge 50 s, Halo City 1 min 36 s; they chose about 1 min 30 s and "
    "about 35 s and approved the picture `[update 2 tree\\map-expansion\\frame_overview_v4_small.png` (\"Yes, rebuild "
    "like this\": the mainland's empty west and east ends trimmed, short sea bridges; numbers in "
    "`tools\\frame_overview_v4.py`, contract `contracts\\L_cities_closer.md`, NOT WRITTEN YET). Both regions were "
    "removed with the builders' own undo modes: `Shared/RoadNetwork`, `UI/MapData`, `UI/MinimapPOI`, `UI/MapRoadNames` "
    "are byte for byte what they were before the west (152,788 / 45,416 / 24,106 / 17,035 bytes; WorldBounds x -10,712 "
    ".. 15,412), `ChaseConfig.Traffic.MaxCars` 2000 again; the Westway and the Eastway end at their end walls at the "
    "shore; slip roads laid again (29 sides). Then the user: \"i need a finished product for thousands of players "
    "within the next hour\" (polish in the days after), and of the first sample: \"only good building is the builkding "
    "you ported from main area\". So: the sample block is removed, and new builder "
    "`[update 2 tree\\map-expansion\\57_fill.lua` (dry / apply / undo, arg = a grid's tag; written directly) lays "
    "DOWNTOWN'S OWN CATALOGUE (City Building Pack + Modular Kit prefabs, by the game's `L.realBuilding`) along every "
    "block's street fronts: `Map.MXBuildings.FillJ` = JACKPOT CITY, 159 buildings; `Map.MXBuildings.FillC` = CORAL "
    "KEY, 366 buildings (the island NOT moved yet: a move means `57_fill` \"undo\" and \"apply\" again). All solid, "
    "anchored, RideWall with faces (`80_ridewalls.lua` knows both folders; tags 923), none on a road. Within 1,024: "
    "Downtown 14,315 parts / 205 lights; the Strip's middle 6,413 / 76; Coral Key's middle 12,591 / 155. Workspace "
    "94,880 parts / 205,183 instances. NOT DONE: the three towns' houses, roadside scenery (asked: \"add more things to "
    "the sides and around the map when driving\"), Neon Harbor and Summit City in their closer places, the Northern "
    "Causeway (held), tunnels, quests. Nothing driven by the session; one still `stills\\jackpot_strip_filled.jpg`. "
).encode("ascii")
d = open(PATH, "rb").read()
assert d.count(ANCHOR) == 1, d.count(ANCHOR)
if ADD not in d:
    d = d.replace(ANCHOR, ADD + ANCHOR)
    open(PATH, "wb").write(d)
print("ok; CRLF kept:", d.count(b"\r\n") == d.count(b"\n"))
