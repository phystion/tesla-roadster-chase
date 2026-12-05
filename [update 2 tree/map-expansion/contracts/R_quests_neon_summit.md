# Contract R: QUESTS FOR NEON HARBOR AND SUMMIT CITY

You write ONE Roblox Studio builder (Luau) that adds people and quests for two new cities to the game's existing quest
system, plus a report. You do NOT run anything in Studio and use no MCP: the planning session reads every line, runs it
and fixes what running shows. Files only, no git, no agents of your own.

Project root: `C:\Users\physt\Desktop\Roblox Games\Fast Games\Roadster Escape` (game "Tesla Roadster Chase": an arcade
driving game; low-end phones are the limit). Work folder: `[update 2 tree\map-expansion\`.

## What the user asked (2026-11-21, word for word)
"make sure to add the quests, and banks/stores in each city ive said it many times"; "are you adding the quests, and
everything else we needed too for each city?". Jackpot City and Coral Key have theirs since 11-21 / 11-22. **Neon Harbor
and Summit City were built on 11-22 and have no people and no quests.** Banks and stores are another session's: never
touch `Shared/BankHeist`, `BankHeistService`, `BankHeistController`, the `bankjob` rows.

## Your model: read these first, in this order
1. `66_quests_mx.lua` in the work folder (1,190 lines; RUN IN THE MAIN PLACE ON 11-22, 358 of its checks passing): the
   pattern you copy. It edits `ReplicatedStorage.Shared.Missions.Config / Places / Cast` in Studio inside its own marked
   blocks, reads every place from the real map when it runs (a sidewalk under each person, a road deck under each gate),
   checks the generated modules on a throw-away copy of the WHOLE `Shared` folder (`probe`: keep that: a plain require of
   the standing modules is stale in edit mode), refuses to write when a quest cannot be placed, and has "dry" / "apply" /
   "undo" / "check". `reports\M.md` says why each thing is as it is and what a builder for these two cities needs
   (its last section).
2. The coordinator's five quests of 11-21: the blocks `-- MX QUESTS BEGIN .. END` in `src\Shared\Missions\Config.lua`,
   `Places.lua`, `Cast.lua` (people ACE, DICE, REEF, KAI; deliver and escape quests with `chase` rows): how a deliver
   and an escape quest are written as data. And the blocks `-- MX QUESTS 2 BEGIN .. END` (what 66 wrote).
3. `src\Shared\Missions\Rules.lua`, `ChaseRules.lua`, `src\Server\Services\MissionService.lua` (what a row must hold),
   `[UPDATE TREES\heist\DESIGN.md` (the design: people give quests, only people talk).
4. The two cities as built: `layouts\west.lua` (Neon Harbor: ring road WRing round box x -15,300 .. -10,900, z -3,600 ..
   0; 8 avenues x 11 streets, a central park, one diagonal avenue `WDiag...`, three dock roads, the Westway's sea bridge
   in from the east, district "NeonHarbor", grid tag "NH") and `layouts\east.lua` (Summit City: ring road ERing round box
   x 15,000 .. 19,600, z -1,700 .. 2,100, a snow ridge along x 17,300 with a crest road and a switchback, two flank
   grids "EW" / "EE", the Eastway's sea bridge in from the west, the ring's north side in an open cutting, district
   "SummitCity"). Their buildings: `Map.MXBuildings.FillNH`, `FillEW`, `FillEE` (`57_fill.lua`; attributes `C2Rect`,
   `Height`); sidewalks `Map.MXLand.SidewalksNH` / `SidewalksEW` / `SidewalksEE`; roads `Map.Roads.MXWest` / `MXEast`
   (parts named `Deck`). The highway stunt pieces `Map.MXLand.RoadStuntsmain`, bays `StuntBaysmain` (on the mainland).

## What to build: `67_quests_cities.lua` (modes "dry" | "apply" | "undo" | "check")
- Its own blocks `-- MX QUESTS 3 BEGIN` / `-- MX QUESTS 3 END` and order mark `--[[MX3]] .. --[[/MX3]]`; it never
  touches the `MX QUESTS` and `MX QUESTS 2` blocks (they count as old text in its "nothing outside my blocks changed"
  check). Two NEW arcs, `neon` and `summit`, each open from the start (its first quest has no `after`), each quest
  after the one before; in `Config.Order` before GETAWAY, after the `coral` arc's quests.
- **Neon Harbor: 2 people, 4 quests. Summit City: 2 people, 4 quests.** New people with their own names and looks
  (Cast rows from catalog pieces the existing cast already wears: nothing new to vet), each OUTSIDE on a sidewalk
  beside a street, found in the place as 66 finds LUX and FINN, never within 40 of another person.
- Existing quest kinds only, no new engine, and **each city's four of four different kinds** from: deliver (with or
  without a clock), escape (a `chase` row, as HOT STREAK / SHORE LEAVE), rings, tokens, reach. Each must use what is
  special there. Neon Harbor: the diagonal avenue, the docks, the central park's edge, the long ring road by night,
  the sea bridge. Summit City: the climb over the ridge, the crest road, the switchback (no AI traffic on it), the
  cutting, snow. One quest may send the player between the two cities or back to the mainland (as ISLAND HOP does).
  Not 1:1 with any existing quest: same systems, new content.
- Rewards on the scale that stands: $5,000 .. $10,000 a quest ($15,000 at most for a cross-map delivery), a city's four
  $24,000 .. $34,000. Repeats follow `Config.Repeat`. Say what an hour of repeating all the new-city quests (these
  eight + the ten that stand) pays at most.
- People talk, the player has no lines; 4 .. 16 words a line; no real brand names; the word "Tesla" never.
- Every number the planning session may want to change in one section at the top, as 66 has it. Roads there climb
  (Summit) and cross at skew angles (Neon Harbor's diagonal): a gate's or token's height comes from the road surface
  under it (66's `roadTop`), its frame from the road's own direction there (read the deck's CFrame, not the layout).
- A flaw found on 11-22 that you must not repeat: "auto" offsets read from deck corners were 31 studs out. Read places
  from parts where they stand, or from the layout's numbers, never from a bounding corner.

## Standing in the scripts that you must keep (other sessions', 2026-11-21 / 22)
- `Missions/Config` ends its mission table with the bank session's marked block `-- ROBBERY PLACES BEGIN .. END` (a loop
  that makes one quest row per robbery place: `bankjob`, `bankjob_jackpot`, `bankjob_coral`, stores): never inside
  your anchors, never changed. 66's anchors (the lines `Config.Missions = {`, `Config.People = {`,
  `Config.Hello = {`, `Config.Convos = {`, and the order's end: the line `"getaway",` followed by `}`) worked on today's file: check each is still unique in
  `src\Shared\Missions\Config.lua` as it stands when you write (re-read it: 66,666 bytes on 11-22).
- `src\Shared\Missions\` is now what Studio holds (295 / 295 scripts equal on 11-22 02:1xZ): run your offline suite on it.

## Checks you write into it (as 66's `verify`)
Every person on a sidewalk part (ray), open sky, nothing in their box, a road within 20 ahead; every gate / token /
zone over a road deck with the car's centre inside its reach; delivery ends = people's spots; rows as `Rules` pays and
unlocks them; `Rules.arcsDone` true with everything cleared; a clock no faster than 65 % of a stock car's top speed
(120 studs/s) over the straight-line way; nothing outside its blocks changed.

## Files you own
`67_quests_cities.lua`, `reports\R.md` (STATE first, kept true as you go: a usage limit may cut you off). Touch nothing
else (no `src\` edits: the builder edits the scripts in Studio; the planning session reads them back). Helper scripts
stay outside the project; write files with your file tool, never a shell heredoc. Compile-check in a real Luau (Lune
at `C:\Users\physt\Desktop\Roblox Games\+1 Jump Verity\world2-work\tools\lune.exe`, another project's tool, execute
only: `require("@lune/luau").compile(source)`); run it offline on stand-ins as far as you can, as report M describes.

## Done means
The builder compiles and ran offline end to end; `reports\R.md` gives each person (name, role, look, where) and each
quest (title, kind, what the player does, clock, reward, where it sits), the hour's-income figure, every assumption
that needs Studio with its line, how to run it. Then stop.
