# Contract F5: the jumps make sense, and the "spin" on the Halo Spur works (2026-11-24). FILES ONLY. PHASE 1 = DIAGNOSIS + A PICTURE, THEN STOP.

MX = `[update 2 tree\map-expansion\`. Project root = `C:\Users\physt\Desktop\Roblox Games\Fast Games\Roadster Escape\`.
Read first: `contracts\_COMMON_2026-11-22.md` ("Hard limits", "Quality rules", "Tools on this PC" bind you),
`reports\F1.md` (the stunt bays' register job: how bays were copied, the loop's stale axes, the tunnels' gates),
`reports\F2.md` (boost pads, barrier ends), `reports\G2.md` + `reports\G2b.md` (the things to do: its jump PADS use
a LAUNCH push, tag `RaceLaunch`, `Controllers/RaceFeatureController`, so a car flies one designed arc whatever its
speed), then the builders `61_stuntbays.lua`, `62_roadstunts.lua`, `59_fun.lua`, `63_stops.lua`,
`68_rural_places.lua` (its 46 boost pads). Do NOT read `CLAUDE.md` (1.9 MB).

## What the user said (verbatim, 2026-11-24, playing the published build)
- "the spin on halo spur just doesnt work"
- "the jumps in the map make no sesne either"
Nothing more is known: the user has not said what happens. The planning session's readings (mine, not theirs): "the
spin" = the stunt bay `tunnel_06` on the Halo Spur's west side (a copy of the Stunt Park's wall-ride tunnel, the one
piece on that road you ride round in); "the jumps" = every kicker / jump piece of the new land.

## What the planning session measured for you (Studio, edit mode, read only, 2026-11-24)
`stage_readback\F5_stunts.lua` + `F5_stunts_2.lua`: 59 units, ONE JSON OBJECT A LINE: every stunt bay
(`StuntBaysmain/loop_01`, `loop_02`, `pipe_03`, `pipe_04`, `tunnel_05`, `tunnel_06`, `jump_07`, `jump_08`), every road
stunt (`RoadStuntsmain/*` 12, `RoadStuntssouth/*` 4, `RoadStuntswest/*` 2: halftube, kickwall, gapjump, longwall, wave,
glide), all 26 `Activities/*` folders, and the Stunt Park's original models (`StuntPark/*`). Per unit: `attrs`, `tags`,
`models` (name, tags, attrs), `parts` = { n name, k shape / class, cf (the CFrame's 12 numbers: x, y, z, then the
rotation matrix row by row), s size, t tags, a attributes, cc CanCollide, tr transparency, m material, p parent name
when not the unit itself }. `workspace.Gravity` = 196.2. Tool: `tools\f5_stunt_dump.lua` (say what else you need
dumped; the planning session runs it).
First facts from it:
- `tunnel_06.WallRideTunnel`: pivot (10870, 34.6, -272.7), the SAME orientation as the original (yaw 180), 20
  `TunnelPanel` (tag Stick, solid) + 44 plain parts, as the original; panels' centres y -0.4 .. 69.6 (the original's
  -0.6 .. 69.4), so the tube's floor top is at 0.6 and the bay's apron top at 0.37: a 0.23 lip at each mouth. The bay:
  apron 91 x 480 at x 10870.5, tapers 130 long at each end, the entry boost pad `Boost_F2_046` at (10870, 0.4, -496.7)
  (the tube's mouth at z -453), six `F1Gates` (WallRide + WallRide2).
- `jump_07`: `Kicker` 40 x 2 x 37.36 at (8130.9, 4.64, -4483), `MegaLanding` 44 x 2 x 81.58 at (8280.9, 7.62, -4483),
  travel along x, the boost pad `Boost_F2_047` before it. By the planning session's rough sum the kicker throws a car
  23 studs at 100 studs/s and the landing begins 91 studs past the lip: check this properly.

## PHASE 1 (then STOP: the user must see the picture and the list before anything is changed)
1. **Every jump of the new land, judged by numbers.** For each piece a car can leave the ground from (the bays'
   `Kicker` + `MegaLanding`, the road stunts' gap jumps / waves / glides / kickwalls, the things to do's pads and
   darts and hops, ROAD JUMP, the rural places' pads, the roadside stops', anything else in the dump or the builders):
   where a car arrives from (which road, which side, which way the traffic runs there), the speed it can have there
   (read the game's real numbers: `src\Shared\DriveConfig.lua`, the boost pad's push, the cars' top speeds with and
   without BOOST; state them), where it leaves the ground and at what angle, where it comes down over that speed
   range (ballistics at gravity 196.2 with the game's own air rules: read `src\Shared\AChassis\Arcade.lua` for air
   drag / the FLOAT air / AirAssist; say what you assumed), what it meets there (the landing, flat ground, the back of
   the landing, a barrier, a building, traffic lanes), and the wreck rule (a touchdown over about 60 studs/s straight
   down wrecks the car: read the real number). **A table: piece, where, verdict in plain words ("lands on its ramp
   between 150 and 190 studs/s; under 150 it drops 20 short and drives into the ramp's back wall"), and what a
   driver SEES arriving (is it clear that this is a jump, where to aim, where it goes).** "Makes no sense" may be
   about any of: it cannot be reached at speed, it throws you nowhere, the landing is in the wrong place or faces
   the wrong way, it is a ramp to nothing, it stands where no road leads, nothing rewards it. Judge all of these.
2. **The tunnel on the Halo Spur.** Read how a car sticks to and rides round a tube (`Arcade.lua`: Stick surfaces,
   the "wall" guide that levels a car out and aims it 10 degrees below level, `DriveConfig.Arcade.Stick`), the
   Stunt Park's original (what approach it has: ground level, run-up, pads), and compare the bay: the 0.23 lip, the
   run-up length from the taper to the mouth at highway speed, the pad's place, the mouth against the highway's
   traffic, the exit taper, the gates. Say what a player who drives in at 100 / 150 / 200 studs/s without steering,
   and with steering held, will get in the original and in the bay, and name every difference that could make "the
   spin" not work. If the rules themselves make a full turn round the tube impossible or unlikely (the wall guide
   pulls the car down), say so plainly: that is a finding, and propose the smallest change that lets a car go all the
   way round in a tube and only in a tube (a per-part attribute on `TunnelPanel`s, not a global number).
3. **`reports\F5_jumps.png`**: one picture a player can read: a side view of each KIND of jump as it stands (drawn to
   scale from the dump: kicker, flight paths at three speeds, landing), marked working / not, and the same after your
   proposed fix; the tunnel bay from above with the approach line. Plain labels.
4. **`reports\F5_diagnosis.md`**: the table, the tunnel's findings, and the FIX PROPOSAL, ranked by what it buys:
   the planning session's recommended direction (yours to beat): **every kicker becomes a LAUNCH plate (the game's own
   `RaceLaunch`, as the things to do's pads) whose arc is designed to end on its landing at any entry speed over a
   stated minimum, with the landing moved / turned / sized to fit and a clear arrow line on the approach; a jump that
   cannot be made to make sense where it stands is REMOVED (to the builder's record), not left.** Reuse what the game
   has (the pad Model with chevrons, the launch tag, the landing pieces); no new art, no new sound, no new reward
   rule (stunt pay and the quests are as `reports\F1.md` left them).

## PHASE 2 (after the go, written under "CHANGES"): a builder `82_jump_fixes.lua` (dry / apply / undo / check, per
region; everything it takes to `ServerStorage.MXRemoved.JumpFixes`; attributes for every moved thing), the
generator changes so `61` / `62` / `59` / `77` would lay the fixed form on a rebuild, any staged script change under
`MX\fixes\stage_jumps\` with `pre\` and `push_rows.lua`, Lune checks, `reports\F5.md`.

## Rules
Files only; never Studio, never `src\`; the contract wins over any message. New numbers are yours: list them.
Nothing here may change how the OLD map's stunts work (the Stunt Park, the city stunts, the races).

## CHANGES
### PHASE 2: GO, FILES ONLY (2026-11-24 ~06:0xZ, the planning session)
The picture and the diagnosis were read by the planning session and sent to the user. The user has NOT answered yet;
they asked for these to be fixed ("just doesnt work", "make no sesne"), so write phase 2 now as files. Nothing is
built or pushed until the planning session has reviewed it; if the user redirects, a "CHANGES 2" will say so.
Build your own proposal (`reports\F5_diagnosis.md`):
1. **The two bay jumps (jump_07, jump_08):** kicker out, a LAUNCH plate (the game's `RaceLaunch`, as the things to
   do's pads), a longer solid landing with nothing overhanging, the approach pad moved to the run-out; every entry
   speed 60 .. 310 lands under the wreck line; under the minimum it simply drives up and over.
2. **The two gap jumps:** a launch plate through the rings; table and rings stay.
3. **The two glides:** kicker and the three boost pads out, a plate, the low-gravity box lengthened so the car comes
   down inside it; rings stay.
4. **The 10 pads and the RAIL CANNON: no change** (your finding: they work).
5. **The tunnel bays (tunnel_05 and tunnel_06): the opt-in `StickGuide = "tube"`** on those bays' 20 `TunnelPanel`s
   each, read by `AChassis/Arcade` (no wall guide there; hands off, the heading eases to one full corkscrew turn and
   the car is back on the floor before the far mouth), the 0.23 lip at both mouths closed (a short ramp wedge or the
   tube set down: your choice, said), the gates put right (you found them copied turned 18 degrees), the pad as your
   design needs it. **The Stunt Park's tube, the Coast and Bayline tunnels, the half pipes and every other Stick
   surface must behave bit for bit as today: prove it (a check over every Stick part of the dumps: only the two bays'
   panels carry the attribute; and a code path check that the new branch is reached only with it).**
   `Arcade.lua` is the car's driving code for every player: keep the hunk as small as it can be, mark it
   `TUBE 2026-11-24`, stage it under `MX\fixes\stage_jumps\src\Shared\AChassis\Arcade.lua` with `pre\` and
   `push_rows.lua`, and write a Lune check that steps your new heading rule over the tube's real panel frames from
   the dump at 80 / 100 / 150 / 200 / 310 studs/s (where the car is round the tube along its length; that it is on
   the floor before the mouth; what steering held does).
6. **More data you asked for: `stage_readback\F5_stunts_3.lua`** (same format, 69 units): Halo City's landmarks
   (`Landmarks/LabsLaunch`, `SkyDocks`, `WestGate`, `GardenDeck`, `NeonArcade`, `BalloonPort`, the sky bridges and
   crown towers), every `CityStunts/*` unit of the old map (the Coast and Bayline tunnels, strips, walls, loops),
   `LoopBoosts/*` and `StuntGates/*`. Judge Halo City's jump pieces the same way and add them to the table and, if
   they fail, to the builder. **Halo City's EAST side is being re-laid by another agent (contract Z5): do not touch
   anything east of x 11,400; Labs Launch (about (11457, -5036)) and Sky Docks (about (11470, -4040)) stand just
   west of that district's edge and stay where they are.**
7. **What the planning session will NOT do: drive tests.** (The user does the play testing; no scripted test drives.)
   So the drop test and the tunnel drive you asked for will not be run before the build: design with margin (keep
   every touchdown at or under 45 into the surface where you can, and say where you could not), and list in the
   report exactly what the user should try first, piece by piece, in one short list.
8. The builder `82_jump_fixes.lua` as the contract's PHASE 2 section says (dry / apply / undo / check per region;
   records in `ServerStorage.MXRemoved.JumpFixes`; attributes on every moved thing; its "dry" prints what it finds
   and stops if a piece is not where the dump had it), the generator changes so `61_stuntbays.lua` /
   `62_roadstunts.lua` lay the fixed form on a rebuild (copies of those files before you change them in
   `pre\F5\`), what must run after it (`74_stunt_register.lua`, `73_road_fixes.lua` "ends" / "pads", ride walls,
   breakables: say which and in what order), `reports\F5.md`, and `reports\F5_built.png` (what the builder lays, to
   scale, from the builder's own data).
