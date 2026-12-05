# Contract J2: Halo City's two leftover jump pieces (GardenDeck, LabsLaunch) (2026-11-24). FILES ONLY. One round.

MX = `[update 2 tree\map-expansion\`. Project root = `C:\Users\physt\Desktop\Roblox Games\Fast Games\Roadster Escape\`.
Do NOT read `CLAUDE.md`. `MX\contracts\_COMMON_2026-11-22.md`: its "Hard limits" and "Tools on this PC" bind you.
You continue the jump job F5: read `MX\contracts\F5_jumps_and_spin.md`, `MX\reports\F5_diagnosis.md` and
`MX\reports\F5.md` first (the car's rules: its gravity is 90, a touchdown over 60 studs/s INTO the surface wrecks, the
game's launch plate `RaceLaunch` with its V / U, the builder `MX\82_jump_fixes.lua` and how its pieces, records, modes
and check are written). The user's words that started F5: "the jumps in the map make no sesne either".

## The two pieces (both stand in `Map.City2Buildings.Landmarks`; F5 left them)
- **GardenDeck** at (11121, -3849): `Ramp` WedgePart 36 x 12 x 30 (tag `Ramp`, 21.8 degrees) up onto `Deck` 36 x 12 x 30
  (a planted deck: two `Tree1` models, two `Planter`s, a `DeckGlow`). F5's numbers: at 60 studs/s a car drives up
  onto it; from about 100 it flies over the deck and its trees and lands 57 .. 86 into the ground: a wreck from ~110.
  "A viewing deck, not a jump."
- **LabsLaunch** at (11629, -4739): `Kicker` WedgePart 32 x 16 x 46 (tag `Ramp`, 19 degrees) + two `KickerGlow`: a
  kicker onto nothing: 55 into the ground at 60 studs/s, a wreck from ~100. Since F5 the DOUBLE HELIX district was
  built right beside it (x 11,628 .. 12,898: `Map.MXLand.DistrictH`, `Map.MXBuildings.DistrictH`, roads
  `Map.Roads` Helix chains): what its flight path crosses today is in the dump.

## Measured for you (the place today, read only; tool `MX\tools\j2_surround_dump.lua`)
`MX\stage_readback\J2_<piece>_head.lua` (JSON: the piece's own parts in full, pivot), `J2_<piece>_parts_1.lua` (JSON
rows: every other visible or solid part whose box reaches within 420 of it: name, full path, shape, CFrame 12 numbers,
size, collide, transparency, tags, attributes), `J2_<piece>_grid_1.lua` / `_2.lua` (JSON rows on a 10-stud grid:
x, z, terrain y, the highest thing's y, its name, the terrain's material). GardenDeck: 629 parts; LabsLaunch: 1,070.
**Part budget (measured 2026-11-24 after the day's builds, parts / lights within 1,024 studs): LabsLaunch 10,602 / 179,
and the district's densest point (11796, -4664), 180 studs from it, is at 12,561 against a cap of 12,500: the
LabsLaunch fix must not add parts in sum (take at least as many as it adds) and adds NO light. GardenDeck 5,997 / 171:
parts are free there, NO light (the cap is 165).**

## The job
For each piece, the smallest change that makes it make sense for every car and speed, in F5's own form:
1. **Diagnose from the dump** (which way it throws, what lies under and beyond the flight at 30 .. 310 studs/s, with
   and without BOOST held; the car's speed cap with BOOST is top speed x 1.35, a maxed car about 258).
2. **Design** (the recommended choice each time; list it):
   - GardenDeck stays a deck a car can drive up onto and stand on, with its trees and planters. No speed may end in a
     wreck: for example a long gentle approach instead of the 21.8-degree wedge, or a landing slope behind the deck,
     or F5's launch plate + landing pattern: whichever the ground and the things round it allow. Nothing new may
     stand in a road, a sidewalk, a building or another piece.
   - LabsLaunch: a launch that lands. A `RaceLaunch` plate with a landing that fits what stands beyond it today, or
     the kicker turned / moved a short way if its line now meets the district's wall, bank or road. **If no landing
     fits without touching the district or breaking the part budget, say so and propose the least bad option; do not
     remove the piece on your own (the user removes things by name only).**
3. **Build it as two more pieces of `82_jump_fixes.lua`** (copy it to `MX\pre\J2\82_jump_fixes.lua` first): the same
   modes (dry / apply / undo / check), everything new under the piece's `JumpFix` folder, everything taken kept in
   `ServerStorage.MXRemoved.JumpFixes.<piece>`, moved things keep their old CFrame as attributes. A mode argument or a
   table entry must let the planning session run ONLY these two pieces (the other eight are applied and must not be
   re-laid). New parts: anchored, Smooth surfaces (never Instance.new("Part")'s studs), CanTouch off unless a rule
   needs it, no Neon needed, no scripts, no lights. Where terrain must give way under a new solid slope, use the
   surface-cell rule F5 / G2 used (terrain's surface = top solid cell's bottom + (occupancy + 0.5) x 4), and keep the
   old cells for "undo".
4. **Flights table** (the car's rules over your geometry: entry 30 .. 310 studs/s in steps of 20, with and without
   BOOST): where each lands and how hard into the surface; none over 55.
5. **A picture** `MX\reports\J2_jumps.png`: both pieces before and after in plan and in section with a few flight
   arcs, drawn from the dump (Python + PIL as F5's picture was).

## Deliverables
`MX\82_jump_fixes.lua` (changed), `MX\pre\J2\`, your check script(s) under `MX\tools\j2_*`, `MX\reports\J2.md` (what
each piece was, what it becomes, the flights table, parts added / taken per piece, the run order for the planning
session, what cannot be known offline), the picture.
Final message: at most eight lines: per piece what it becomes, parts + / -, the worst touchdown, how to run only
these two, what you could not verify, anything the user must decide.
