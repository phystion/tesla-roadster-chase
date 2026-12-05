# Contract Z1b: one district of Neon Harbor RE-LAID as a turned, bowed grid (2026-11-23). A PILOT, FILES ONLY.

Read `contracts\_COMMON_2026-11-22.md` again (its rules bind you) and `refs\bigusa_notes.md` with its two pictures.
MX = `[update 2 tree\map-expansion\`.

## Why
Z1 is BUILT in the place (your files ran with 0 flags: `Map.Roads.MXWestZ` 24 chains, 584 parts; StructNH 54 bodies;
its "check": 6 bent caps 0.2 .. 0.35 into the ramps' deck from below, left; 167 lights at the densest spot). It gave
the city levels, courts, lanes and landmarks. But seen from above it is still the same rectangular grid, because
contract Z was ADD-only. The user's words stand: "roads of cities can be more complex, not just a copy of the main
layout pasted", and Big USA City is "an incredible city reference of how to structure a city". Its three main points
are exactly what ADD-only could not do: (1) two grids that meet at an angle in bent streets and wedge blocks,
(2) streets that bow, (3) unequal blocks. This contract lifts the ADD-only rule for ONE district, as a pilot the user
looks at (your plan picture) BEFORE anything is torn down. If they like it, the other cities follow its pattern.

## What to design
Pick ONE contiguous district of Neon Harbor's grid: at least a quarter of its blocks (20+ of the 77), at an edge of
the grid so it meets the ring road on one or two sides. In it the standing streets, sidewalks, lights, signs, kerb
palms and fill buildings are REMOVED and replaced by:
1. **A second grid, turned 20 .. 35 degrees** (Broadway's own angle is the natural choice: the district can be the
   part of the city Broadway already cuts), meeting the standing grid along a seam where every street BENDS into its
   partner (no street ends dead at the seam; no new dead ends except courts). The seam makes wedge, trapezoid and
   triangular blocks, at least one five- or six-way junction or circus, and one triangular square.
2. **Streets that bow:** in the turned district the long streets are gentle arcs (a sideways drift of 100 .. 250
   over their length, in chords short enough to drive smoothly: 44 or less), not lines.
3. **Unequal blocks:** small blocks 180 .. 300 across with 24-wide lanes between them toward the middle of the
   district, large ones 450+ toward its edge; no two neighbouring blocks the same shape.
4. **A street hierarchy that shows:** one boulevard (52+ wide, a planted median if the road kinds allow two
   carriageways, else 52 with a painted median) as the district's spine, ordinary streets 36, lanes 24.
5. **Buildings that follow the streets:** on a bent or turned street the fronts stand along the street's own line
   (each building turned to its street), corners get a building set to the corner, and big blocks get odd-shaped
   footprints (L, U, pairs round a court) made from the catalogue's pieces or part-built bodies. Every block
   interior is a paved court, a car park or a small park, never bare ground. Heights and dressing differ from the
   rest of Neon Harbor so the district reads as its own quarter.
6. **Sidewalks, lights and signs** along every new street (sidewalks in chords along the arcs, as Z1's crescents'),
   signals at the junctions the game's rules give lights to, stop signs elsewhere by its rules.
7. **AI traffic:** the district's standing streets carry street routes today. Design the new main streets (the
   boulevard and two or three through streets) so they CAN carry street traffic under the planner's rules
   (HANDOVER "Gotchas"), mark them with a switch `W.Z1b.Traffic` (default false), and say exactly which standing
   routes lose roads when the old streets go and what the planner gate must show.

## What stays fixed (prove each offline)
The ring road and its 20 slip sides; the Harbor Line and everything of Z1 OUTSIDE your district; the bank
(`neon`, frame (-13866, 2.3, -1608)), the stores `neon1` (-13013, -2422) and `neon2` (-12801, -1127.5) with their
doors on a sidewalk of a street that still stands or is re-laid in the same place; NIKO (-11196, -1060) and OPAL
(-13345, -1950) on their sidewalks with a road within 14; the quests CARGO SPILL (dock roads), MARKET RUN, LIGHTS
OUT, and BROADWAY (a ring gate over each stretch of the diagonal: if your district re-lays Broadway's stretches,
give the new gate positions and the edit to `67_quests_cities.lua`'s data as text for the planning session, with
its "check" in mind: every gate over a road deck, level); the two stunt pieces on the ring; the rural roads' joins
at MXWR_11 / 41 / 59. Budget: within 1,024 of any point at most 12,500 parts and 165 lights after it.

## Yours to write (files only; nothing is run until the user has seen the plan)
- `reports\Z1b_plan.png`: FIRST and most important: today (with Z1) beside the district re-laid, same scale, top
  down, standing in grey, new in colour, the seam marked; and a second picture `reports\Z1b_plan_big.png` of the
  district alone at twice the scale with street widths, block types and building footprints. A reader must see at
  a glance that it is no longer a grid.
- `layouts\west_z1b.lua` = a COPY of `layouts\west.lua` with the district re-laid (do not edit `layouts\west.lua`
  itself: it is the built state); `72_district_NH.lua` (dry / clear / apply / undo / check) for everything that is
  not a road; `tools\z1b_*` for your offline checks.
- `reports\Z1b.md`: the district you picked and why; what is removed (chains, parts of Z1, fill buildings, counts)
  and where it is kept for undo; the numbers; every offline check with real counts (as Z1's: the layout loads,
  no crossing but at a junction, deck steps, clearances to every fixed thing, footprints clear, density); the
  eight Big USA points again for the district; the exact run order and undo order, with the two traps the build
  of Z1 met written in (after a region's `60_world` "net" the rural region's "net" must run again and after its
  `75_map` "apply" the east's again: each region writes its own smaller world bounds; a builder step that does not
  yield freezes Studio's bridge for minutes: yield in long loops, e.g. every sidewalk cut); what cannot be checked
  offline.
- Also, a small fix in YOUR `71_structure_NH.lua` only if it is safe to leave unbuilt: make "clear" yield between
  sidewalk pieces (it ran about ten minutes without answering).

## Not 1:1
The district must not be a copy of Jackpot City's Old Town (angled streets ending in courts inside one block) or of
Big USA City's street plan: take the three structural points, lay them out for THIS shore, ring and park.

Final message, five to ten lines: the district, what it replaces, the numbers, the check counts, what you left out.
