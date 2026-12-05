# Contract Zb: one district of a city RE-LAID so it is no longer a grid (2026-11-23). FILES ONLY.
# Z2b = JACKPOT CITY, Z3b = CORAL KEY, Z4b = SUMMIT CITY. Your prompt says which is yours.

Read `contracts\_COMMON_2026-11-22.md` (its rules bind you), `refs\bigusa_notes.md` with its two pictures and the
Night City plan in `refs\`. MX = `[update 2 tree\map-expansion\`.

## Why, and what the user said
The user looked at the new cities: "cities seem strcturally basic", "roads of cities can be more complex, not just a
copy of the main layout pasted, moreunique buildings layouts", "cities need more diversity"; their references are
Night City and "big city usa ... an incredible city reference of how to structure a city". A pilot re-laid Neon
Harbor's south-west quarter as a second grid turned 28.9 degrees with bowed streets ("Bowline": contract
`contracts\Z1b_neon_harbor_turned_district.md`, report `reports\Z1b.md`, pictures `reports\Z1b_plan.png` /
`Z1b_plan_big.png`, builder `72_district_NH.lua`, layout `layouts\west.lua` as built). Asked "Should the other cities
get a turned, bowed district like Bowline?", the user answered: **"Yes, all three"**.

**READ THE PILOT FIRST, whole: `reports\Z1b.md` and `72_district_NH.lua`. It is your worked example for the method
(what goes and how it is kept for undo, the ground, the roads chain by chain, sidewalks in chords, buildings turned
to their streets, the checks, the run and undo order). It is NOT your plan: three districts that look like Bowline
would be the "same layout pasted" again.**

## Your city's own organising idea (each district must be recognisably different from the other three)
- **Z2b JACKPOT CITY (region "main", desert, the Las Vegas strip): A STAR.** A grand circus with five or six
  avenues radiating from it and two or three ring streets curving round it at different radii, so the blocks are
  wedges and curved trapezoids; the rays bend into the standing streets at the district's edge. The circus is big
  enough to hold a landmark and to be driven round at speed.
- **Z3b CORAL KEY (region "south", a beach island, Miami): A SHORE FAN.** Long crescents that follow the island's
  shore line and the ring road's curve, crossed by short streets that fan out toward the water, with a lagoon or
  canal basin (water by terrain) and two or three small bridges where streets cross it, if you can prove offline
  that no terrain ends over a deck and the water cannot reach a road; if you cannot prove it, a long oval park takes
  the basin's place.
- **Z4b SUMMIT CITY (region "east", snow, a mountain town): TERRACES.** Streets that follow the ridge's contours in
  steps up its flank, joined by short switchback links (grades at most 8 %, the layout's height data as the east's
  roads use it), a village square on a level shelf, lanes between chalet rows. Buildings stand level on their
  street's shelf (retaining walls of parts where the ground falls: solid, no gaps a car wheel fits).
In every one of them: streets at an angle to the standing grid, streets that bow (chords of 44 or less), unequal
blocks no two neighbours alike, a street hierarchy that shows (one spine 52 wide, streets 36, lanes 24), block
interiors used (courts, car parks, gardens), buildings turned to their own street, and one square or circus that
is FURNISHED this time (a landmark built from parts, benches, lamps, a fountain or sculpture: every reachable prop
crashable). The pilot left out odd-shaped footprints: put at least six L / U / pair-round-a-court groups into your
district (catalogue pieces set at right angles round a paved court count).

## Size and place
At least a quarter of your city's blocks, contiguous, at an edge of its grid. Pick it so that as few fixed things
as possible lie inside, and say why. Things of the earlier additive rework that lie inside may go (kept for undo,
listed); everything outside stays byte for byte and part for part.

## Fixed things (prove each offline; positions are the place's)
- **All cities:** the ring road / trunks and every slip side (`Shared/RoadNetwork` in `src\` is today's: 79 slip
  sides, the block `MX RURAL` whose side roads join rings and trunks: none of their nodes may move); every bank and
  store with its door on a sidewalk of a street that stays or is re-laid in the same place; every quest person on a
  sidewalk with a road within 14; the stunt pieces on a ring's outer side; `57_fill.lua`'s `TAKEN` lots.
- **Jackpot City:** the bank at (360, -5626), stores `jackpot1` (729.5, -6090) and `jackpot2` (952.5, -6790);
  ACE (433, -5923), DICE (1021, -5513); NEON MILE's ten ring gates over the Strip and LONG ODDS (`66_quests_mx.lua`);
  the Skyway and contract Z2's places (`71_structure_J.lua`, `reports\Z2.md`): you may take Z2's things INSIDE your
  district out, never the Skyway's own deck or piers.
- **Coral Key:** the bank at (7329, 6090..6130), store `coral1` (7528.5, 5615); REEF, KAI and FINN (their spots in
  `src\Shared\Missions\Places.lua`, blocks `MX QUESTS` / `MX QUESTS 2`); BEACH BALLS (tokens down the boulevard),
  ISLAND RECORD (twelve gates round the ring road), OVER THE TOP (the Halo Bridge); both sea bridges' landings; the
  four road stunt pieces on the ring's outer side; the rural PalmLoop / ReefLoop joins at MXCR_60 / 62 / 26 / 28.
- **Summit City:** the bank at (15611.5, 160), stores `summit1` (15350, 522.5) and `summit2` (18430, 509);
  BRAM (15784, 400), ELKE (18424, -400); HIGH PASS (the crest road), HAIRPINS (the switchback: its gates),
  SNOWDRIFT (the ring's cutting), LONG HAUL (`67_quests_cities.lua`); the kerb pines outside your district; the
  rural PassRoad / EastLink / FirLane joins at MXER_19 / 126 / 30 / 34.
- Budget: within 1,024 of any point of your city at most 12,500 parts and 165 lights after it.

## Lessons of the pilot's build: design for them
1. **AI traffic ON, and it must pass.** The planner builds no lane on a traffic edge shorter than 4 studs: NO traffic
   edge under 6 studs anywhere in your district (move nodes to chord middles). Give your spine and two or three
   through streets street traffic (every traffic edge continued by another at both ends, crossings and T's near
   right angles), behind a switch as the pilot's `W.Z1b.Traffic` but DEFAULT TRUE. Run the game's own planner offline
   as the pilot's section 14 did (`tools\z1b_*`, `tools\z2_*` show how: `src\Shared\Traffic.lua` + RoadNetwork in
   Lune, odds over 30 seeds): your layout must schedule every tour at least as often as today's network does, and
   say the numbers. In the place the gate is `tools\g1_traffic.lua` `run({ base = true })`; today it reads 2,567
   cars, 88 tours, 0 dropped, 0 forced turns, attempt 3. Deliver two fallback variants (fewer streets with traffic)
   as the pilot did.
2. **Quests whose gates or tokens are written into `Shared/Missions/Places` at their builder's "apply"** stay on
   the OLD line when you re-lay a street under them (BROADWAY failed 4 checks until `67_quests_cities.lua` "apply"
   ran again). Name every quest builder whose "apply" must run again after your build, and prove its checks would
   pass on your layout.
3. **Two traps, in your run and undo orders:** after ANY region's `60_world` "net" the rural region's "net" must
   run again, and after any region's `75_map` "apply" the east's again (each region writes its own, smaller world
   bounds). For the east itself: say which region's "net" must follow it today.
4. **Yield** in every long loop (the pilot's rates); a step that does not yield freezes Studio's bridge.
5. **Props stand on the ground the build wrote** (rays do not see freshly written terrain for a few frames: the
   side roads' builder `68_rural_places.lua` shows the settled way), fences and rails follow slopes panel by panel,
   nothing more than 0.3 over or 0.6 into the ground; your "check" measures it.
6. **No sidewalk slivers left out:** every corner closed (a wedge or a mitred piece), no gap a player falls into.
7. The run order ends with: ride walls (the line to add to `80_ridewalls.lua` MORE), `build\map\breakables.lua`,
   your "check", the quest checks, the traffic gate, read-backs (which scripts), `verify_all`.

## Yours to write (files only; another agent writes each other city at the same time: touch only your own)
| | layout (a COPY of the built one, re-laid) | builder | tools | report + pictures |
|---|---|---|---|---|
| Z2b | `layouts\main_z2b.lua` | `72_district_J.lua` | `tools\z2b_*` | `reports\Z2b.md`, `Z2b_plan.png`, `Z2b_plan_big.png` |
| Z3b | `layouts\south_z3b.lua` | `72_district_C.lua` | `tools\z3b_*` | `reports\Z3b.md`, `Z3b_plan.png`, `Z3b_plan_big.png` |
| Z4b | `layouts\east_z4b.lua` | `72_district_E.lua` | `tools\z4b_*` | `reports\Z4b.md`, `Z4b_plan.png`, `Z4b_plan_big.png` |
Never edit `layouts\main.lua`, `south.lua`, `east.lua`, `west.lua`, `rural.lua`, `sky.lua` (the built state) or any
shared builder; what you need from one, say in the report. The pictures: today beside the district re-laid, same
scale, standing in grey, new in colour; a reader must see at a glance that it is no longer a grid and that it is
not Bowline. The report as the pilot's: the district and why, what goes and where it is kept, the numbers, every
offline check with real counts, the planner's odds, the quests, the exact run order and undo order, what cannot be
checked offline, your choices.

Final message, five to ten lines: the district, its idea, what it replaces, the numbers, the planner's odds, the
check counts, what you left out.
