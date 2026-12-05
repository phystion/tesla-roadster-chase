# F5 PHASE 1: the jumps and the "spin", diagnosed (2026-11-24). Files only; nothing built, nothing in `src\` changed.

Picture: `reports\F5_jumps.png`. Numbers: `tools\f5_jumps.py` (as it stands), `tools\f5_design.py` (the fix),
`tools\f5_tube.py` (the tunnel), on `tools\f5_geom.py` (the dump's parts as solids, a car's flight over them). Data:
`reports\F5_jumps_data.json`, `F5_design_data.json`, `F5_tube_data.json`.

## 0. The game's rules I used (read in `src\`)
| rule | value | where |
|---|---|---|
| gravity the car feels | **90** studs/s^2 (not 196.2: every part carries a #GRAVCOMP force) | `AChassis/Tune.lua:67`, `Build.lua:359-371` |
| air drag / air push with no input | none; air tilt turns the car, not its path (hands off) | `AChassis/Arcade.lua:917-1035, 1128-1152` |
| wreck | one frame's velocity change over **60** (crash sound over 22) | `Arcade.lua:636-647`, `DriveConfig.Crash.WreckSpeed` |
| boost pad (RaceBoost) | +60 over 0.5 s, never past top x 1.85; pushes ADD (three pads = +180) | `Race/FeatureConfig.lua:51-62`, `RaceFeatureController.lua:652-682, 745-752` |
| launch plate (RaceLaunch) | velocity driven to (LaunchV along, LaunchU up) over LaunchTime, weight held, at most 420 studs/s^2, up to 0.25 s more | `RaceFeatureController.lua:684-719, 775-790` |
| low-gravity box (RaceFloat) | 0.3 of gravity inside, eased over 0.2 s | `FeatureConfig.Float`, `RaceFeatureController.lua:721-774` |
| top speed | stock 120; Speed 5 = 160; + Hyper 180; + Aurora pass ~191; bodies x1.0-1.2 (~230) | `Config.stats` (`Config.lua:476-511`) |
| BOOST | x1.35 top (x up to 1.5 by body): stock 162, maxed Roadster 243-258, fastest body ~310 | `DriveConfig.AChassis.Boost`, `Config.stats.boostTop` |
| traffic side | right-hand: every bay is on the right of its traffic | `RoadNetwork.lua` header, `61_stuntbays.lua:93` |

ASSUMED: the speed at a kicker's lip = sqrt(foot^2 - 2 g h) (no engine push up the ramp); the car's wheel point flies as a
point; its roof is 4.2 over it; "into the surface" = the speed across the surface at touchdown. Bands I use: under 45
clean, 45-60 hard, over 60 a wreck (the code's one-frame rule; how much the springs soften it is NOT knowable from files).
Calibration: the Stunt Park's own kicker, which nobody has complained of, lands 49-59 into the plaza at 100-160.

## 1. Every jump piece of the new land (17 judged; 13 work as they stand)
Speeds are at the kicker's foot. Where a car comes from: every bay / road stunt is entered from the highway's near lane on
its right (the bay's taper), with the traffic; the things to do's plates from their own lane off a side road.

| piece | where, arriving from | speed there | verdict in plain words | what a driver sees |
|---|---|---|---|---|
| **jump_07** (stunt bay) | Mesa Road (8130, -4483), +x traffic, bay on its right | pad +60: stock ~180, maxed 240, fastest 300+ | **Lands only between 152 and 163.** At 180 (a stock car flat out + the pad) it flies over the whole landing and comes down 63 into the flat apron: wreck. At 240 it leaves the bay into its end barrier. Under 150 it is short: it hits the landing's back edge (150) or drops UNDER the landing's high end (14 studs of open space) and its roof runs into the ramp's underside (100-140). | a wooden kicker, a bigger ramp beyond it, a pad with chevrons. Nothing says how fast; the landing is HIGHER than the kicker |
| **jump_08** | North Spur (-761, -5081), +z traffic | the same | the same piece, the same numbers | the same |
| gapjump_1 | Mesa Road (6929, -4700) | no pad: the car's own: stock 120 / 162 BOOST, maxed 180 / 243 | **Works from ~85 to 190** (on the table, 39-54 into it; 90-110 lands on the table's front wedge, 59). Over ~195 it clears the table and lands 72-100 into the flat: a maxed car with BOOST held wrecks. Rings are on the arc of 150: a stock car at 120 passes under them. | a curved kicker, a dark table, three lit rings |
| gapjump_2 | Mesa Road (2611, -5535) | the same | the same | the same |
| **glide_1** | Eastway (9834, 521), -x traffic | three pads +180 (capped at 1.85 x top): stock 222, maxed 333 | **Never works.** The pads take every car to 222+; it leaves the 220-long low-gravity box 40-50 up and falls at full gravity: 65 into the ground at 160, 88 at 220, 107 at 300. Only under ~150 (impossible after the pads) does it land. | three arrow pads, a low kicker, a lit frame, three rings |
| **glide_2** | Eastway (9972, 631), +x traffic | the same | the same | the same |
| PAD_ROADJUMP | HeathRoad lane (-3054, -3486) | its lane from a stop: 60-80; any speed works | works: over the road onto the far paving, 127-174 out, 53-54 into it, at every entry 35-250 | a round cyan plate, an arrow, a lit arc |
| PAD_MESA | OrchardRoad (2848, -4114) | as above | works: onto the deck 22 up, 54-57 into it | as above |
| PAD_FARMDARTS | MillRoad (5527, -1269) | | works: onto the target, 53-55 | as above |
| PAD_SEADARTS | CapeRoad (13355, -6803) | | works: onto the raft, 51-56 | as above |
| PAD_RINGTOSS | HarbourLoop (-16588, 205) | | works: onto the deck 12 up, 54-56 | as above + a hoop |
| PAD_SALTHOP | SaltPanLane (-11105, 1448) | | works, 53-57 | as above |
| PAD_FROSTDARTS | PassRoad (22451, 803) | | works, 53-55 | as above |
| PAD_RIDGEHOP | PassRoad (21938, -2028) | | works, 52-56 | as above |
| PAD_DUNEHOP | ReefLoop (11533, 5291) | | works, 53-57 | as above |
| PAD_LAGOON | PalmLoop (1479, 6109) | | works, 51-56 | as above |
| LABS_CANNON | Roadster Labs (11794, -1982) | | works: onto the tower / target 30 up, 53-57 | a rail with 3 pads, a plate, a tower |

Also looked at, not "jumps": the long / wave / kick walls and half tubes (ride pieces, no take-off by design); the
time trials' humps (DOCKSIDE's table-top 6.5 high at 12 deg lands 46-54 into the flat at 150-200; FROSTBITE's crests):
part of a race line, fine; golf's Kicker / TeeRamp (for the ball). **Not in the dump, not judged:** City 2 / Halo City's
Labs Launch kicker and the Garden Deck / charge plaza ramps (F1's table); the loose 59_fun pieces were deleted 11-21.

**Reference, the old map:** the Stunt Park's MegaRamp -> MegaLanding works from 110 to 137 at its foot (its run-up is a
grass field: city speeds). The bays took its LANDING and paired it with the park's smaller 10-high kicker: that pairing
is why the bays fail (`61_stuntbays.lua:265-283`: the largest `Kicker` + `MegaLanding`, 150 apart).

"Makes no sense", by kind: the bay jump throws you OVER its landing at the speed its own pad gives (or under it when
slow) and its landing faces you higher than the kicker; the glide's own pads make it a guaranteed wreck; the gap jump
punishes BOOST. Nothing is unreachable or ramp-to-nothing; nothing rewards a jump at the bays (no gate, F1's shape rule
pays 33 for a JUMP off a Ramp part, not for landing it).

## 2. The tunnel on the Halo Spur (tunnel_06)
**How a car rides a tube (Arcade):** a TunnelPanel is tagged Stick: while a tyre probe touches it, world gravity is
cancelled and the car is pulled into the panel (1.25 g, never under 0.3 g), with 0.35 g pulling it downhill along the
surface (`Arcade.lua:1039-1061`). It lets go only if slower than 16 studs/s for 0.8 s on an overhang (`:718-727`). So
the Stick rules alone would hold a car anywhere round the tube, even upside down. BUT TunnelPanel is also in
`WALL_GUIDE` (`Arcade.lua:103`, `:810`): with hands off (|steer| < 0.3), on the steep sides (60-120 and 240-300 degrees
round, `WallSteepY` 0.5), the heading AND velocity are yawed back along the tube and aimed 10 degrees DOWN
(`WallDescent`), at 2.5 x the angle per second, whenever the heading is within 85 degrees of that line (`:860-881`).

**What a player gets (model `f5_tube.py`, entering at 150; 100 and 200 alike):**
- straight in on the pad's line, hands off, any speed: drives the floor through the tube and out. Nothing else.
- steered 15-45 deg up the wall and let go: 20-56 deg round at most, then back down to the floor (the guide).
- steered 60+ deg (very hard turn at the mouth) and let go: may pass the top; then it leaves the far mouth still high
  (up to 66 up) and falls onto the apron: a wreck by the 60 rule (falling 66 = 109 down).
- steering held (any steer of 0.3+ switches the guide off; a keyboard is always full): the car turns a circle of
  radius ~v^2/150 on the surface: 1.5 turns round at 150 but it comes back OUT THE MOUTH IT WENT IN, from the ceiling.
- **So a full turn round the tube is impossible hands off, and with steering it is a U-turn, not a spin.** These are
  the game's rules, the same in the Stunt Park's original (`build\map\stunts.lua:145-176`).

**Original vs bay, every difference that could matter:**
| | Stunt Park original | tunnel_06 |
|---|---|---|
| tube | 20 panels, R 34, 360 long, yaw 180 | the same (pivot (10870, 34.6, -272.7)) |
| floor top vs ground | 0.40 vs the plaza's 0.20 (builder; plaza not dumped) | 0.60 vs the apron's 0.37: a 0.23 step; the loop bays' same 0.23 step got `RunwayLead` wedges (F1), the tunnels did not |
| approach | an open plaza: any line, any angle (diagonal entries make a wall climb easy) | a 91-wide apron: from the near lane 55 across in ~210 studs, a pad on the axis 31 before the mouth pushing +60 STRAIGHT along it (more speed = a wider turning circle = harder to climb) |
| traffic | none | the mouth meets the Halo Spur's +z traffic correctly (WallRide2 order) |
| gates (WALL RIDE 120) | gate 2 = the top cap: needs ~113+ deg round | `F1Gates` copied with an 18-deg roll (74 took the frame from a panel; the tube is 20-fold symmetric): gate 2 needs 95+ deg up the right wall or 131+ on the left. Either way past the guide's band: hands off, the gated WALL RIDE never counts; AnyWall counts at 68+ deg once per 300 s |
| far mouth | open plaza | apron, then a 130 taper back to the highway; a car high on the wall falls out |

**Cannot be known from files:** whether "the spin" means this tube at all (the Halo Spur has no other ride piece; the
glides stand on the Eastway near its junction; MXSpin windmills spin by themselves); how the A-Chassis steering and the
18-deg panel joints feel on a wall; whether the 0.23 step jolts a car at 200+.

## 3. FIX PROPOSAL, ranked by what it buys (phase 2 only after the user's go)
1. **Glides (2): a launch plate, no pads, a longer low-gravity box.** Kicker and the three pads to the builder's record;
   a launch plate (the pads' Model: plate, rims, arrows, LaunchZone, arc) at the kicker's foot: **LaunchV 115, LaunchU 40,
   LaunchTime 0.4, MaxAngle 50, MinSpeed 30**; the FloatZone 220 -> **460** long (same start) so the car comes down inside
   it. Every entry 30-310 lands on the apron 42-46 into it; the three rings stay and are threaded from 30 to 240.
   Buys: two pieces that wreck every time become rides.
2. **Bay jumps (2): a launch plate, a longer solid landing.** Kicker to the record; a launch plate **40 before the old
   kicker's middle**: **LaunchV 150, LaunchU 44, LaunchTime 0.4, MinSpeed 60**; the MegaLanding replaced by the same
   slab LENGTHENED to 140 at 6.6 deg from the same high edge (16.6) down to the apron, solid under it (one wedge), and a
   12-deg back wedge up to its high edge (no overhang to drive under). The approach pad moves to the run-out (past the
   landing). Every entry 60-310 lands, 16-34 into it; under 60 nothing throws it: it drives up and over.
3. **The tunnel(s): attribute `StickGuide = "tube"` on the 20 panels of tunnel_06 (and tunnel_05), never the Stunt
   Park's.** In `Arcade.step`'s guide choice (`:806-815`) a panel whose StickGuide is "tube" gets guide "tube" instead of
   "wall": hands off and at 80+ studs/s the heading eases (WallAssist 2.5/s) to a **55-deg corkscrew** on its own side
   (straight in: up the right-hand wall, `TubeSide` +1); within the last **180** studs before the far mouth (the panel's
   own length and the car's place along it) the heading is aimed **40 deg downhill** on any panel, so it is on the floor
   by the end. Model: every entry 100-250, straight or angled, makes one full turn and leaves on the floor (0-4 up).
   Steering 0.3+ still overrides (no guide). Plus two `RunwayLead`-style wedges (0.23 over 10) at each tube mouth. The
   gates (18-deg roll) are then passed by the turn; re-place them from the tube's own axis if Studio shows otherwise.
   New numbers: TubeHelix 55, TubeMin 80, TubeExit 180, TubeExitDescent 40 (as attributes with these defaults).
4. **Gap jumps (2), optional:** they work for most; a launch plate at the kicker's foot (**LaunchV 160, LaunchU 40,
   LaunchTime 0.3**) makes 30-310 land on the table (31-38 into it) and threads all three rings up to 200. Recommended
   for consistency with 1-2 (the planning session's direction: every kicker a plate).
5. **Pads (11): no change.** Their 51-57 touchdowns are the closest to the wreck line in the map: a drop test first.

Reuse only: the pads' Model and RaceLaunch tag, the boost pad, the MegaLanding's own slab, plain wedges in the bay's
materials, the FloatZone. No new art, sound or reward rule. Nothing changes the Stunt Park, the city stunts or the races
(the tube rule is opt-in by attribute; LAUNCH / FLOAT already exist).

## 4. My choices (the recommended one each time)
Gravity 90 not 196.2 (the car's own); wreck bands 45 / 60; entry range 30-310 (60-310 at the bays); the design touchdown
limit 48; ring "threaded" = within 8.5 of its centre; the tube's helix 55, minimum 80, exit stretch 180 / 40 deg; the
right-hand wall for a straight entry; the bays' plate 40 before the old kicker, landing 140 long; the glide box 460;
moving the bay pad to the run-out; removing the glide's three pads; reading "the spin" as tunnel_06. A_LAT 150 (tyre
grip) and ACC 40 in the tube model are assumptions.

## 5. What to measure or try in Studio to be sure
1. A drop test: the Roadster dropped flat at 45 / 54 / 60 / 70 studs/s down: does it wreck (`Arcade` impact)? (Says how
   close the pads are and where my bands sit.)
2. Drive tunnel_06 at 100 / 150 / 200: straight in; steered up and let go; steer held; and over the 0.23 mouth step.
3. Dump for completeness: every `Ramp`-tagged part under `Workspace.Map` outside StuntPark / CityStunts / MidPark
   (City 2's kickers), and the Stunt Park's `Plaza` top (to confirm the original's 0.2 step).
4. After phase 2: one run of each fixed piece at a stock car's 120 and a maxed car's 243 with BOOST.

## CHANGES
(none: phase 1 only)
