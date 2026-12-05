# Contract D: Halo City moves (one rigid shift of the built city, and of every number that says where it is)

You write Luau builder scripts for Roblox Studio. You do NOT run them: the planning session reads every line, runs them
in Studio itself and fixes what running shows. So write code that is correct by reading, small, and plain.

Project root: `C:\Users\physt\Desktop\Roblox Games\Fast Games\Roadster Escape` (game "Tesla Roadster Chase").
Work folder: `[update 2 tree\map-expansion\`. **Read first:** `HANDOVER.md`, `contracts\A_frame_roads.md` (the rules
every builder of this job follows: they hold here too, word for word, under "Rules that hold for everything"),
`reports\A.md`, `common.lua`, `60_world.lua`, `10_clear.lua`; in `NOTES.md` the last section ("SECOND SESSION"); then
City 2's builders, all of each, because they made what you move: `[update 2 tree\city2\layout.lua`, `common.lua`,
`40_roads.lua`, `45_signals.lua`, `50_sides.lua`, `55_buildings.lua`, `57_balloons.lua`, `58_landmarks.lua`,
`60_world.lua`, `65_quests.lua`, `66_codequests.lua`, `70_wall.lua`, `75_map.lua`, `80_ridewalls.lua`; and the scripts
that hold its numbers: `src\Shared\RoadNetwork.lua` (the block `-- CITY2 BEGIN` .. `-- CITY2 END` and how `node` /
`chain` build indexes), `src\Shared\Missions\Places.lua`, `Config.lua`, `Cast.lua` (their CITY2 blocks),
`src\Client\Controllers\BalloonFerryController.lua`, `MissionController.lua` (its CITY2 hook),
`src\Client\UI\MapData.lua` (`--[[C2B]]` .. `--[[C2E]]`, `districts`), `src\Shared\AdminAbuse\CineShots.lua` (check
whether any shot stands in Halo City). `CLAUDE.md` in the root is 1.7 MB: never read it whole; grep it.

## The user's words, and what was approved
"put downtown dead center, and halo more top right in that gap". Shown a drawn plan, the user said yes to: **Halo City
(internal name City2), as built, moves by T = (+2,048, 0, -5,120) studs** (whole terrain tiles): its centre
(8900, 576) -> (10,948, -4,544). (T's z was -4,608 in this contract's first hour: at that place the beltway's south
side sat on the edge of today's terrain. One constant in your file.) Its old ground becomes rolling mainland with a town on it (not your job).
Halo City is in the main place and is not published.

## What moves (the set S), and what does not
The region R = the beltway's centre line as a polygon (City 2's layout: chains BeltN + BeltS), grown by 120 studs.
Measured in the main place 2026-11-21 (parts whose Position lies in R): `Map.City2Buildings` Core 366, Landmarks 108,
Lower 728, Market 348, Outer 3,785, Shore 315, Spire 93; `Map.City2Land` Signals 384, StopSigns 54, Woods 381;
`Map.Roads.City2` 3,477; `Map.Roads.MXSouth` 5; `Map.Roads.SlipRoads` 23. Between 120 and 400 outside R:
`City2Land.Woods` 415, `Roads.City2` 60, `Roads.MXSouth` 18, and old edge walls.
- **Moves:** every model / part of `Map.City2Buildings`; `Map.City2Land.Signals` and `StopSigns`; the trees of
  `Map.City2Land.Woods` whose trunk stands within R grown by 400 (their ground moves with them: the new place's
  terrain is the old one shifted, out to 500 past the beltway); in `Map.Roads.City2` every chain that lies inside R
  (decide per chain from City 2's layout by geometry, never by a hard-coded list; the Midway and the Summit Road come
  in from outside and stay whole; assert that no other chain straddles R's edge and say which pieces of the Midway
  reach into R, if any: they stay); everything else under `Map` that City 2's builders made inside R and that the
  list above does not name (find it by reading those builders: for example a ferry dock, quest props, benches;
  `Map.City2Balloons` stands at the mountain outside R: it stays, assert that); pieces this job's `10_clear.lua` laid
  on the beltway (attribute MX) move with it, and the beltway pieces it took out to `ServerStorage.MXRemoved.Beds`
  are shifted where they lie (so its undo puts them back in the right place).
- **Stays:** `Map.Roads.MXSouth` (the Halo Bridge: the planning session re-lays its start), `Map.Roads.SlipRoads` (the
  planning session reverts the slip roads BEFORE your apply and lays them again after: assert that no SlipRoads part
  lies in R at apply, with a message saying so), `Map.Roads.Bayline`, the Midway, the Summit Road, the charge plaza,
  the balloon field, the tunnel, the old edge walls and bounds, the terrain (another builder writes the new ground
  first and reshapes the old after), `ServerStorage.City2Removed`.
- A Model whose every BasePart moves is moved with `PivotTo` (its pivot must follow); loose parts by CFrame. Use
  `workspace:BulkMoveTo` or one pass per model: about 10,000 parts in one call must not time out (work in a
  `task.spawn` with the usual `_G.MX_HaloMove` progress table if you cannot show it stays under ~5 s).
- Everything moved gets attribute `MXHaloMoved = true` on its top-most moved instance; undo shifts exactly those back
  by -T and clears the attribute; apply twice moves nothing twice.
- Attributes and values that hold WORLD positions on or under what moves (read the builders for every SetAttribute and
  every Value object: for example ride faces, quest anchors, `C2Parent` strings): list each in your report with what
  you do about it (shift it, or name the pass that measures it again: `80_ridewalls.lua` and `build\map\breakables.lua`
  are run again by the planning session after the move).

## The numbers in scripts (mode "data" / "data-undo"; edits Studio's ModuleScript Sources as `60_world.lua` does:
build the new text, `loadstring` it, write it only if it compiles, keep the text before in a StringValue under
`ServerStorage.MXRemoved.HaloMove` so "data-undo" restores it byte for byte)
1. `ReplicatedStorage` `Shared/RoadNetwork`: in the CITY2 block every `node(...)` whose (x, z) lies in R is shifted
   by T. **The Midway's chain ends at node `C2JW`, which moves: give the Midway a new last node `C2MW_61` at C2JW's
   old place (6950.00, 0.00, 576.00)**, so the Midway stands where it is. Put the new node line where every existing
   edge keeps its index and no existing node's index changes if indexes are observable (read how `node` / `chain`
   number them and say in the report what you found). The MX SOUTH block also names a moved node (`C2BS_33`, the
   Halo Bridge's first): leave that block alone; the planning session regenerates it from a changed south layout in
   the same lock session. Signals are names: unchanged.
2. `Shared/Missions/Places` (and `Config` / `Cast` if they hold positions): every position of Halo City's eight
   quests that lies in R grown by 400 is shifted; positions at the mountain, the charge plaza, the balloon field and
   the Summit Road stay. Read the forms the file really uses; do not assume `Vector3.new`.
3. `Controllers/BalloonFerryController` and whatever holds the Sky Ferry's two ends: shifted.
4. `UI/MapData`: the `--[[C2B]]` .. `--[[C2E]]` items that lie in R grown by 400 (footprints, canopies, paving) and
   `districts.HaloCity`; the same change in the StringValue `ServerStorage.MT2Assets.MapOriginals.MapData`. Items of
   that block outside it (the sea and beach south of the land, the mountain) stay. If `city2\75_map.lua` can simply be
   run again after the move with the same result, say so instead and do not transform text.
5. Anything else you find that holds a place in R (`CineShots`, teleports, safe zones, police spots: grep `src\` for
   numbers in x 6,800 .. 11,000 with z -1,200 .. 2,200 and judge each): shift it or list it as left alone with the
   reason.
The planning session reads each changed script back to `src\` and runs `pack.py`: you do not touch `src\`.

## Files to write (touch nothing else; no Studio or MCP call; no git; no agents of your own; ASCII only, LF)
- `[update 2 tree\map-expansion\35_halo_move.lua`: modes `"dry"` (counts per folder of what would move, what would
  stay inside R and why, every data edit as old -> new numbers with a count per script; writes nothing), `"apply"`,
  `"undo"`, `"data"`, `"data-undo"`, `"check"` (after apply: nothing of S left in R; every moved part's shift is
  exactly T; counts per folder equal the dry run's; nothing moved lies outside R + T; the five scripts compile and
  hold the shifted numbers). Run through this folder's `common.lua` (`C.run("35_halo_move.lua", mode)`), waypoints
  before and after, the place guard as every builder here.
- `[update 2 tree\map-expansion\reports\D.md`: what the file does; every assumption you could not check without Studio,
  with its line; every world-position attribute found and its treatment; the order to run it in; what you were asked
  for and did not do, plainly.
- You may add ONE marked comment at the top of `[update 2 tree\city2\layout.lua` (copy the file to
  `[update 2 tree\map-expansion\pre\halo_move\layout.lua` first) saying that since this move the city stands T away
  from this layout, so City 2's own builders must not be run again for anything inside the beltway.

## Done means
Both files exist and read cleanly top to bottom. Then stop: do not build anything else.
