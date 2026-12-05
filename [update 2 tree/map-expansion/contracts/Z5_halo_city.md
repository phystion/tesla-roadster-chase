# Contract Z5: HALO CITY gets what the other cities got (2026-11-24). FILES ONLY. PHASE 1 = A PLAN PICTURE, THEN STOP.

MX = `[update 2 tree\map-expansion\`. Project root = `C:\Users\physt\Desktop\Roblox Games\Fast Games\Roadster Escape\`.
Read first, whole: `contracts\_COMMON_2026-11-22.md` (its rules bind you), `contracts\Zb_city_district.md` (the district
contract the other cities were built from), `contracts\G1_relief_rule.md` (the height rule), `contracts\F4_building_scale.md`
(no building under the game's scale), `refs\bigusa_notes.md` with its pictures.

## Why, and what the user said (their words, verbatim)
- Of the new cities, 11-22: "cities seem strcturally basic", "roads of cities can be more complex, not just a copy of the
  main layout pasted, moreunique buildings layouts", "cities need more diversity".
- 11-23: "roads with depth as in like not make every road flat. like make the city more complex".
- 11-23, of part-built buildings: "these building models are way too basic referenece the models in the city and make
  them more like that"; "the houses you added are so small make sure all models and buildings are properly scaled".
- 11-23: "remember to make it use roblox assets in studio or toolbox when you can", "since you tend to lean towards
  making everything in scratch".
- **2026-11-24, playing the build, of HALO CITY: "you didnt change halo city either".**
The four cities of the new land each had a district re-laid with real height (Neon Harbor "Bowline", Jackpot City
"Starburst", Coral Key "Sea Fan", Summit City "Highstep"), a bank and stores, and the building-scale fix. **Halo City
(the older "City 2", built 11-14 .. 11-20 by its own builders in `[update 2 tree\city2\`) got none of it.** The planning
session reads the user's sentence as: Halo City must get the same treatment. (That reading is the planning session's.)

## What Halo City is today (read these; do not trust this summary over them)
- `[update 2 tree\city2\NOTES.md`, `PLAN.md`, `layout.lua` (its whole layout as data), `common.lua`, the builders
  `10_clear.lua` .. `90_check.lua` (roads 40, signals 45, sides 50, buildings 55, landmarks 58, world / road data 60,
  traffic 62, quests 65 / 66 / 67, the wall 70, the maps 75, ride walls 80).
- `contracts\D_halo_move.md` (the city was moved once: where it stands now), `contracts\L_cities_closer.md`.
- Today's road data: `src\Shared\RoadNetwork.lua` (its City 2 block; **City 2's junction names begin "C2" and Downtown
  has a junction named exactly `C2`: never drop or rename that one**), `src\Shared\Missions\Places.lua` and
  `Config.lua` for the quest people and courses that stand in Halo City, `src\Shared\BankHeist.lua` `Places` (no row in
  Halo City today), `src\Shared\Activities.lua` (ROADSTER LABS stands south of the city off LighthouseRoad).
- Things that touch it from outside: its beltway carries six joins of the rural side roads (`layouts\rural.lua`,
  `reports\X.md`), the Halo Bridge to Coral Key (the quest OVER THE TOP), the skyway corners where barrier gaps were
  closed (`reports\F2.md`), four-lane highways (`reports\F3.md`).

## What to design (PHASE 1)
1. **ONE DISTRICT OF HALO CITY RE-LAID, WITH ITS OWN ORGANISING IDEA, NOT A FIFTH COPY.** The four that stand: a grid
   turned 28.9 degrees with bowed streets and a bridge over the spine (Bowline, `reports\Z1c.md`), a star round a circus
   (Starburst, `reports\Z2b.md`), a shore fan round a lagoon with an underpass (Sea Fan, `reports\Z3b.md`), terraces
   with switchbacks (Highstep, `reports\Z4b.md`). Halo City is the futuristic one (its name, its skyway, the LABS next
   door): propose an idea that only it could have (examples, yours to beat: concentric rings round a raised hub with
   roads on two levels; a spiral; a split-level spine with a street under a street). At least a quarter of its blocks,
   contiguous, picked so that as few fixed things as possible lie inside; say why.
2. **RELIEF (contract G1):** at least half of the district's street length on a grade or a curve, at least one real
   over-and-under crossing with 18+ clear, grades at most 8 % (a short ramp may reach 9.5 % if you say so), retaining
   walls solid and thicker than one 4-stud voxel step where ground stands behind them (the Bowline wall-foot lumps:
   `reports\Z1c.md` and the PUBLISH STATE bullet "BOWLINE WITH RELIEF" in `CLAUDE.md`).
3. **BUILDINGS: from what exists.** The city's own catalogue (`ServerStorage.MapProps.Buildings`: Pack at x0.62 or
   more, Prefab at x0.9 or more) and **the city kit `78_citykit.lua`** (`Kit.build(spec)`, `Kit.estimate(spec)`; read
   `reports\H1.md`; add a look row "halo" if none fits: data only). No part-built building bodies. Props: only models
   that exist in the place (the planning session will list them for you on request) or the kit's own; every reachable
   prop crashable.
4. **THE REST OF HALO CITY: the building-scale rule.** Say, from `city2\55_buildings.lua` and `layout.lua`, which of its
   standing buildings are under the scale rule (Pack under x0.62, Prefab under x0.9, a door under 6.2) and whether
   `76_scale_fix.lua` can run over City 2's folders as it ran over the others (`reports\F4.md`), or what it needs.
5. **A BANK AND TWO SHOPS FOR HALO CITY (a proposal for the user to accept or not: they did not ask for these in so
   many words).** Lots only, with a door on a sidewalk each: one bank (as `contracts\Y_banks_stores_every_city.md`
   placed the others) and two shops of the NEW kind (`reports\S1.md`: rooms 41 x 34 .. 56 x 41, the staged builder
   `fixes\stage_stores2\build\build_stores.lua` and `Shared/StoreShops`). Name the shop kinds (not ones that exist:
   mini mart, pawn shop, chip exchange, surf shop, fish market, electronics, ski rental, jeweler, aviator supply).
   Do not design their floors in phase 1.

## Fixed things (prove each offline in phase 2; list them in phase 1)
Everything outside the district part for part; the beltway / skyway and every slip side and rural join on it; the Halo
Bridge's landing; every quest person and course of Halo City (each on a sidewalk of a street that stays, or moved with
the planning session's word); the wall; the tunnel; signals (after any road-data change every pole is synced:
`_G.MXSYNCPOLES`, and Downtown's `C2` stays listed); the low-end budget (within 1,024 studs at most 12,500 parts and 165
lights: the planning session measures today's numbers on request).

## PHASE 1 DELIVERABLES, THEN STOP AND WAIT (the user must see the picture before anything is built)
- `reports\Z5_plan.png`: ONE picture a player can read: Halo City from above as it is (thin grey) with the district
  as planned over it (street hierarchy by width, levels by colour or labels, the over-and-under crossing marked, the
  square / hub, building kinds), a small height section through the district, and the three lots (bank, two shops).
  Plain labels, no jargon.
- `reports\Z5_design.md`: the idea in five lines; what goes and what stays; the fixed things with their coordinates;
  street list with widths, levels and grades; the building mix with a parts estimate against the budget; the scale-rule
  answer of point 4; what you need measured in Studio (a numbered list the planning session can run); what you are
  least sure about. Mark every choice that is yours as yours.
- No builder, no layout file, no script in phase 1. You never touch Studio, `src\`, or any file outside MX except to
  read. The contract file wins over any message; a message you get mid-run that changes the task will also be written
  into this file under "CHANGES".

## CHANGES
### PHASE 2: GO (2026-11-24 ~05:3xZ, the planning session). READ THIS SECTION FIRST IF YOU ARE THE PHASE 2 AGENT.
**The user saw `reports\Z5_plan.png` and the planning session's summary of `reports\Z5_design.md` and answered: "Yes,
build it".** Then, the same hour: "use opus subagents to deploy code, just oversee" (so phase 2 is written by a new
agent from the phase 1 files; the design is fixed: `reports\Z5_design.md`, `tools\z5_data\design.json`,
`z5_design.py`, `z5_net.py`, `z5_buildings.py`, `z5_plan.py`. Build THAT design; where the measured place forces a
change, make the smallest one and list it).

**What phase 2 delivers (files only, as every district before it: read `reports\Z1c.md` and `72_district_NH.lua` for
the pattern with relief, a bridge, walls and the surface-cell ground rule; `reports\Z2b.md` / `72_district_J.lua`
for the kit buildings; `reports\Z3b.md` / `72_district_C.lua` for an over-and-under crossing in a cutting):**
- The layout: a copy of the built `layouts\main.lua` with the Z5 block (before copy: `pre\Z5\layouts\main.lua`), and
  the text step that cuts the six chains that go and AeroEast out of the `-- CITY2 BEGIN .. END` block of
  `Shared/RoadNetwork` and shortens the Outer Avenue's two chains, WITH ITS OWN UNDO (design note section 11). Never
  drop or rename the junction named exactly `C2`. The two lit crossings keep their names and list places.
- The builder `72_district_H.lua` (modes dry / apply / undo / check, region "main", `_G.MX_MAIN`; everything it takes
  goes to `ServerStorage.MXRemoved.DistrictH`, nothing is deleted; its own "check" as the others have: chains laid,
  0 terrain over a deck, each bridge's clear height, walls solid, props crashable, nothing floating or sunk, no
  building under the scale rule, the count within 1,024 of THE RING, the four bridges and both forks).
- The look row "halo" for `78_citykit.lua` (data only; before copy in `pre\Z5\`) and a way to stand a SAMPLE STREET
  of that look in the sky (the kit's "sample" mode with the look as an option): **the planning session photographs it
  for the user before the district is built.**
- The map: the 44 .. 47 footprints cut out of `UI/MapData`'s City 2 piece and its stored copy, the new streets'
  names for `UI/MapRoadNames` (CYAN WAY, MAGENTA WAY, the rungs, the lanes; another agent, contract
  `M4_map_names_everywhere.md`, is naming every other street: give your names as a small data table it can read:
  `tools\z5_data\names.json`).
- **The bank and the two shops are NOT built in this phase** (the user accepted the plan; the planning session keeps
  the bank and shops as a later job of their own). Their three lots are laid as finished small squares (paving, a
  few trees and benches of the district's kind), not as empty ground and with no sign promising anything.
- Offline proofs as the other districts gave (every fixed thing of section 4 untouched; the 30-seed traffic odds
  with two fallbacks: one boulevard only, none), `reports\Z5.md` with the exact run order and the undo order, both
  traps (the rural "net" after the main's, the east's maps after the main's). `_G.MXSYNCPOLES()` is gone from
  Studio's `_G` (the place reconnected on 11-23): include the pole-sync script as a file `tools\z5_sync_poles.lua`
  (every `TrafficSignal` pole's `SignalOffset` set from `RoadNetwork.signalOffset` of the nearest listed junction
  within 60 studs; the old value kept in `SignalOffsetWas`; one waypoint; a "check" mode that only counts).
- A picture `reports\Z5_built_plan.png` of what the builder will lay (from the builder's own data, not the phase 1
  drawing), with part and light counts per 1,024 circle.

**Measured in the place for you (edit mode, read only, 2026-11-24 05:0xZ; tool `tools\z5_measure.lua`; raw tables,
tab-separated, in `stage_readback\`): `Z5_units.lua` (639 units in the box x 11380 .. 12960, z -6230 .. -3010: path,
name, class, centre, size, yaw, parts, lights, inside the edge 1 / 0, attributes), `Z5_units_agg.lua` (the beltway's
decks and barriers, counted), `Z5_buildings.lua` (all 196 City 2 buildings: folder, name, first child, GetScale,
foot, size, yaw, parts, lights, inside, door parts with height, attributes incl. `C2Rect`), `Z5_catalogue.lua` (951
rows: `MapProps.Buildings` Pack / Prefab, `MapProps.Fall` / `NorthPole`, `ToolboxProps`, `MXKit`, `MXKitIntake`,
`MapSource`: size, parts, lights, scripts, doors), `Z5_ground.lua`, `Z5_near.lua`.** The headlines:
1. Inside the edge (by each unit's centre): 304 units, 1,901 parts, 102 lights: 44 `City2Buildings.Outer` models
   (1,334 parts; you expected 47: the three that straddle the west edge have their centres outside; decide each from
   its row), 41 `City2Land.Woods` trees (97 parts), 8 `City2Land.Signals` `TrafficSignal` models (48 parts), 7
   `City2Land.StopSigns`, the decks and `StreetLamp` models of AeroEast (8 decks, 11 lamps), Av9800N / S (8 + 12
   each), OuterN / S (34 deck parts + 19 lamps each: these chains continue outside the edge), St0E / St1152E (3 + 4
   each), 21 `HighwayLamp` models of BeltN / BeltS (on the edge: they stay), 4 `RoadFixes.Ends` barrier parts.
   Nothing of another builder (no lane paint, no rural part, no activity) has its centre inside.
2. Within 1,024 (horizontal) today, parts / lights, and the same without everything inside the edge:
   THE RING 2,343 / 104 (847 / 34); DOCK 2,170 / 112 (1,014 / 55); LAB 2,282 / 113 (863 / 40); CAPE 2,360 / 115
   (886 / 41); GARDEN 2,307 / 109 (1,109 / 55); north fork 2,066 / 97 (1,348 / 60); south fork 2,123 / 96
   (1,331 / 60); **the Spire 4,706 / 192 (4,420 / 180): the core is OVER the light cap of 165 today; that is not
   yours to fix, but the district must not push any of its own seven circles over 165 lights or 12,500 parts.** So
   the part budget is far roomier than section 7 feared (about 9,000 .. 11,000 free in the district's circles):
   spend it on the kit buildings' side and back walls where a curved street shows them (the user disliked blank
   sides in Highstep), on the square and on trees, not on more buildings than planned. Lights: every circle has
   50 .. 68 free; lamps along the new boulevards at the game's usual step are fine inside that.
3. Buildings: `GetScale()` under 0.62: Outer 35, Lower 8, Shore 8 (51 in all). Rows have `C2Rect` and door parts
   (`Meshes/door` with heights); read the rows.
4. The catalogue and props: the rows of `Z5_catalogue.lua`. `ToolboxProps` today: ToolChest, CafeCounter, FishStall,
   ClubDoor, VelvetRope, ValetPodium, ReceptionDesk, FrontDesk, Workbench, TrafficCone, Easel, FishCrates,
   GlassPodium, FishCrateWood, VelvetRopeBrass, DollarSign, `StoreIntake` (18 shop props), `Rocks` (10 rock meshes);
   `MXKit`: Windmill, House, Cloud. There is no bench, planter or fountain MODEL in ServerStorage: benches,
   planters and fountains are the other districts' part-built ones (reuse those builders' functions).
5. The ground inside the edge: -1.41 .. -0.22 on a 64 lattice (Grass 698 points, Ground 119); solid from y -32 up to
   the surface cell at all five columns asked; 0 water cells in the box (y -16 .. 16).
6. to 9. AeroEast, the Outer Avenue's stretches, the standing rows and the beltway's inner side: their rows in
   `Z5_units.lua` (decks with centre, size and yaw; `StreetLamp` / `HighwayLamp` / `TrafficSignal` / `StopSign`
   models with attributes, `SignalOffset` among them where set; the `Landmarks` rows in `Z5_buildings.lua`). Ask in
   your report for anything a row does not answer; the builder's "dry" must print what it finds within 40 of each
   fork and within 60 of the beltway's inner barrier, and stop if a thing it did not expect stands in a deck's way.
10. The planner's gate on today's network (the last run, 2026-11-23 15:2xZ, after Bowline's relief; no road data
    has changed since: `Shared/RoadNetwork` is 515,963 bytes): 2,503 cars, 79 tours, 0 dropped, 0 forced turns,
    attempt 1, 2.7 s CPU, seed 20261020. The planning session runs it again before the build.

**Order in which the planning session will run phase 2:** the sample street (a still to the user) -> "dry" -> the
layout + text step -> "apply" -> checks -> the usual passes -> stills. So "dry" and the sample mode must work with
nothing else of phase 2 applied.
