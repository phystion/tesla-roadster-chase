# Report N: new stunt pieces of the new land's own, built into its highways (`62_roadstunts.lua`)

## STATE (final; written 2026-11-21)
- **`62_roadstunts.lua` is WRITTEN and WHOLE (1,130 lines). It compiles in a real Luau (Lune 0.10.5, `luau.compile`)
  and all four of its modes ("dry", "apply", "check", "undo") ran from end to end in a stand-in world in that Luau.**
  **It has never run in Studio, and no car has ever driven a piece.**
- The stand-in world: real Roblox datatypes and Instances (Lune's), the mainland's layout (`layouts\main.lua`, run for
  real) laid as Deck / Barrier parts and HighwayLamp models the way `..\city2\40_roads.lua` lays them, the two road
  blocks where NOTES.md puts them, flat ground 0.6 under the decks, a row of stand-in roadside trees, and (in one run)
  four stand-in stunt bays. What the place really holds (61's bays, the farm, windmills, old roads, the terrain) was
  NOT there: the plan Studio prints will differ from the one below.
- Seven kinds of piece, all made from parts by code, plus a boost run of its own look. Offline, no bays standing: 12
  pieces placed, 749 parts, 28 lights; the builder's own checks: 0 pieces to look at. With four stand-in bays: 9 pieces.
- An independent probe (the ideal surfaces written down a second time; about 130,000 samples of them, a ray each at the
  built parts) found no hole, no step and no surplus surface on any wall, peak, lip or on the corkscrew's strip from
  one edge of the road to the other (24 surfaces of the 12 pieces, 0 holes, 0 off by more than a chord's sag).
- "undo" brought the stand-in roads back part for part (724 parts / 1,036 instances and 82 trees before and after).
- No other file of the project was touched; no new script is needed (every effect is an existing tag). Helper scripts
  are in the session's scratch folder, outside the project (it does not survive a reboot):
  `C:\Users\physt\AppData\Local\Temp\claude\b07dc0221fa454cb\a97a133f-102d-4c53-ae8f-953c4e45b1e8\scratchpad\n\`
  (`env.luau` = the stand-in, `run62.luau` = the run, `probe.luau` = the probe).

## How to run it (order)
1. After `61_stuntbays.lua` (it reads that folder's `Apron` parts and keeps 900 from each bay's middle).
2. `_G.MX_MAIN = true; _G.MX_REGION = "main"` -> `C.run("62_roadstunts.lua", "dry")`: read the plan and the NO ROOM lines.
   `_G.MX_ROADSTUNTS = { glide = 0, ribbon = 1 }` before a run sets how many of a kind (2 each when unset).
3. `"apply"` (one lock take; it undoes its own earlier build first, builds, then prints the checks), `"check"` = the
   checks again on what stands, `"undo"` = everything back. Then `build\map\breakables.lua` is NOT needed for it (it
   lays no prop) and `80_ridewalls.lua` must NOT list its folder (Stick pieces never carry RideWall).
4. **Undo 62 BEFORE any run of 61** ("apply" of 61 starts with its own undo): where both trimmed one barrier part, 61's
   undo would put the whole part back while 62's trimmed copies still stand, and 62's later undo would add 61's old
   trimmed copy again (lines 1091-1102 keep 61's copy in `MXRemoved.RoadStuntsmain` and clear `MXBay` on their own).
5. It owns `Map.MXLand.RoadStunts<tag>` (one Model a piece) and `ServerStorage.MXRemoved.RoadStunts<tag>` (the
   highway's barrier pieces, its lamps and the roadside trees that made way; "undo" puts each back and deletes the
   folder). Terrain is never touched: a spot whose ground stands over the deck's level is refused instead.

## What the car's code needs, and what each part carries (read in the files the contract lists)
- **`Stick`** (Arcade.lua 94-100, 650-730, 1039-1057): a tyre probe that meets a part tagged Stick turns gravity onto
  that surface (1.25 g into it, 0.35 g downhill along it). Every ride panel carries it. Anything tagged Stick or Ramp is
  also left alone by `WallFaces.climbable` (882-898), `Ledge.excluded` (47-59) and the police (`PoliceService`
  about 1372), so **no invisible helper pipe or ramp is ever laid on these pieces**.
- **`StickGuide = "wall"`** (Arcade 805-891): with no steering, on a panel steeper than 60 degrees the heading eases along
  the panel's LookVector, aimed 10 degrees below level. All wall panels steeper than 60 degrees carry it (line 256);
  their boxes are built so LookVector runs along the wall. The kick wall's upper panels also carry **`GuideAxis`** tilted
  10 degrees up the wall (lines 427-432), which cancels those 10 degrees for a car going the wall's way.
- **`StickGuide = true` + `GuideAxis`** (the loop guide, same lines of Arcade): the heading turns onto the axis when
  within 25 degrees and the car slides to the panel's middle line. Only the corkscrew's boxes carry it (495-497); its
  edge triangles carry the axis but not the guide (their middles are not the strip's middle).
- **`Ramp`** on kickers and the landing table. **`StuntGate`** zones (attributes Stunt, Order, Reward, Window, Feature,
  Cooldown) and **`StuntRing`** models (attribute Radius, pivot = centre, LookVector through it) CAN be placed by a
  builder: `StuntService.rebuildSeqs` (108-145) and `RingService.rebuild` (88-109) find them by tag anywhere under
  Workspace; a gate's own Reward pays x 1/3 (`Rewards.GateScale`) under the name made from `Stunt` ("GapJump" shows
  as GAP JUMP). The game's own gates have CanTouch on; the service only does maths on their boxes, so these are off.
- **`RaceBoost`** on a pad's plate (RaceFeatureController 546-576: the chassis over the plate, moving within 60
  degrees of its LookVector; the flash looks for children named BoostPad / Chevron). **`RaceFloat`** + attribute `Lift`
  on the glide's box (578-611: 0.3 of the car's gravity inside, the driver's own car only).
- **`NightLight`** (DayNightController 212-246): on a Light = switched; on a part = its Night* / Day* attributes
  written. Every lit strip and its PointLight carry it, built in the night look, as `city2\common.lua`'s lamp. No Neon.
- **One Model a piece**: `Lib\AnyWall` (51-81) keys a wall ride by the nearest Model, so a piece pays WALL RIDE once per
  300 s however many panels were ridden. No name holds "Loop" (AnyWall skips those).
- **Backing blocks are NOT tagged** (named Backing, as the game's stunt walls' backs): a car that drives into the back
  of a wall from the open ground is taken up it by the game's own "any wall" ride and comes over the top onto the pipe.

## The pieces
Heights are over the deck, d is studs outside the deck's edge (the lanes end at d 0 = 33 from the centre line).
Speeds: the contract's 120 .. 190 studs/s; the car's own gravity is 90.

### 1. LONG WALL (`longwall`): "the edge of the highway curls up into a wall you ride along"
```
      |  wall 20 -> 30 high (lit rail on top)
      |
     /   quarter pipe R 20, 8 flat bands (11.25 degrees each)
   _/    foot on the deck's edge             behind / under the shell: 4 plain blocks to the ground
lanes  d 0 ............ 20 | 21.6
```
- 360 long, 21.6 deep, 30 high; needs 508 studs of road. **38 parts**, 2 lights. 27 Stick (9 bands: a box + a flat
  triangle at each end), 4 Backing, 2 lit rails, 3 paving, 2 barrier pieces.
- Not the old map's wall: its ends are ONE slanted edge (each band begins and ends as a flat triangle 12 long, so
  the wall grows out of the deck's edge over 108 studs and no band's square end faces the traffic), no stair of ends,
  no cap, a shell with stepped blocks behind, two colours, a lit rail whose colour changes at the middle.
- In: steer right over the deck's edge anywhere along it (a kink of 5.6 degrees, then 11.25 a band: at 190 and 15
  degrees to the wall that is 10 studs/s a joint, under the 22 that sounds a crash). Out: steer down, or let the wall
  guide bring the car down (10 degrees below level), or ride off the falling edge at the end.
- Ends: before it the highway's barrier comes to 2 studs from the first band and bends 5 out (only the lowest band's
  tip can be reached from behind); after it a barrier runs from behind the wall's end back to the highway's over 110
  studs (11 degrees) with paving inside, so whoever drops off the end is led back onto the lanes.

### 2. WAVE WALL (`wave`): "the same wall, but its top is three peaks: ride over them or hop the gaps"
```
      /\      /\      /\        peaks 36 high, 69 long each (lit edges)
     /  \    /  \    /  \
    |----------------------|    wall 20 -> 24
     \  quarter pipe R 20
```
- 440 long, peaks to 36; needs 588. **48 parts**, 3 lights. 33 Stick (27 + 6 peak triangles), 6 lit edges.
- The peaks lie in the wall's own flat plane, so a car that rides off a falling edge drops along the wall and the
  wall is still there under its tyres; nothing of a peak stands proud.

### 3. KICK WALL (`kickwall`): "ride high and the wall throws you back over your own lanes"
```
plan:  ===== wall =========\\\___ lip: 3 steps of 4 degrees toward the road (12 in all), then 30 of falling edge
       lanes -------------------------------
section at the lip:   | wall + bands 7, 8  (over the paving, 12 .. 30 up)
                      .
                 __/     bands 1 .. 3 run on underneath (to 3.4 high)
```
- 250 straight + 84 of lip; needs 482. **49 parts**, 2 lights. 36 Stick.
- Bands 4 .. 6 end before the lip (their riders are set down on the low bands), 1 .. 3 run on under it, and bands 7,
  8 and the wall bend toward the road. Probe: the lip's ride surface lies 37.7 .. 52.9 from the centre line, so
  nothing of it is over the lanes. A car leaving the lip 20 .. 30 up at 12 degrees to the road comes down 13 .. 22
  from the centre line at 120 .. 150 studs/s and 7 .. 13 at 190: on its own side.
- Each lip panel reaches past its joint by its depth x tan 2 degrees, so neighbours meet on the joint's bisecting
  plane; tops of neighbours stand 0.04 apart.

### 4. HALF TUBE (`halftube`): "a wall on each side at the same spot"
- Two long walls 280 long facing each other, one for each direction of travel (the left one is the right one built
  in the road's other direction). Needs 508. **76 parts**, 4 lights, 54 Stick. Crossing over = down one, across the
  lanes, up the other; nothing spans the road here.

### 5. THE CORKSCREW (`ribbon`): "a ribbon that takes you up the wall, upside down across the whole road, and down the other side"
```
          ___________________ ceiling 36 up, 66 wide
        /                     \
       |   lanes (clear 36)    |     half tube R 18 on each edge
        \_                   _/
strip on the unrolled section: 20 degrees to the road, 120 along it wide (41 across); 612 from mouth to mouth
```
- Needs 831 studs of road. **142 parts**, 2 lights. 90 Stick (30 bands: a box and two flat triangles each, so the
  strip's two edges are straight lines), 6 Backing, 6 StuntGate (CORKSCREW, either way), 6 boost pads (24 flat parts).
- In: three arrows on the deck turn the car 20 degrees toward the mouth; on the first band the loop guide takes the
  heading onto the strip and holds the car on its middle. 15 degrees a joint: 13 studs/s at 150, 17 at 190. Out: onto
  the deck at the far edge, heading 20 degrees toward the centre line, ON THE ONCOMING SIDE. The same strip taken
  from the other end serves the other direction.
- Probe: the strip is one unbroken surface from the right edge of the road to the left (4,710 samples, worst 0.155 =
  the chord's sag), nothing just outside its edges, the lowest solid point over the lanes 36.0.

### 6. GAP JUMP (`gapjump`): "a curved kicker, a gap, a table to land on, three lit hexagons to fly through"
```
              o     o     o          rings r 12 on the arc of a car at 150
        __/                ___________
   ____/   gap 50      __/  table 7   \_____________   paving
   5 / 11 / 18 degrees     up 30, top 90, down 80
```
- A bay 448 x 44 beside the deck (tapers 100 in, 200 out); needs 748. **35 parts**, 2 lights. 6 Ramp, 3 StuntRing, 2
  StuntGate (GAP JUMP).
- The kicker is two short panels and a solid wedge (lip 8.7 up); kinks 5, 6.5 and 6.5 degrees (21.5 studs/s at 190,
  under the 22 that sounds a crash; the old kickers' single kink is 17 .. 20 degrees). The table is solid with a wedge up to it: a car at 100 lands on the
  wedge and drives up, 120 lands on the top 99 past the lip, 150 at 152, 190 on the way down at 241. Probe: no step up
  over 0.081 between samples 0.25 apart.

### 7. THE GLIDE (`glide`): the one nobody asked for: "three boosts, a low kicker, and then the car floats"
- A bay 706 x 44; needs 1,006. Three arrows, a kicker (14 degrees, 6.5 up), then a box 220 long of low gravity (the
  race tracks' float zone: 0.3 of the car's gravity) shown by two open frames of lit bars, three rings r 13 inside,
  flat paving to 520 past the lip. **49 parts**, 2 lights. 3 RaceBoost, 3 Ramp, 1 RaceFloat, 3 StuntRing, 2 StuntGate.
- By the numbers a car leaving the lip at 120 / 150 / 190 / 222 comes down 261 / 333 / 428 / 512 past it and is up
  to 51 high. Shares the float zone with the sky races; new: it stands beside a road, with a run-up of boosts.

### The BOOST RUN
- Three pads of this land's look in a row (a dark plate with ONE long arrow; the game's pad wears three chevrons):
  into each mouth of the corkscrew (on the deck, on the mouth's own half of the road, turned 20 degrees) and before
  the glide's kicker. Each is the game's push (+60 over 0.5 s, never past top speed x 1.85). **The six on a deck are the
  only parts of this job inside the lanes: flat, not solid, under 0.3 (the check counts them apart).**

### Styles and lights
`STYLES` (line 102): plain (grey shell, cyan + orange), desert (sand shell, pink + gold: where `W.height` says Sand),
coast (pale shell, sea green + coral: within 900 of the shore). Offline the two pieces on the Mesa Road's west end
came out desert, the rest plain; no highway stretch lies within 900 of the shore, so coast never shows on the mainland.
Lights: 2 .. 4 PointLights a piece (range 44 .. 50, no shadows), all tagged NightLight.

### Why none traps a car
- Nothing is hollow where a car can get to: a pipe's shell has blocks behind and under it with one flat upright back;
  kickers and the table are solid. Measured by the probe at the kick wall: 10.5 studs of room straight under the
  lip's panels (a car is 4.4 tall). NOT measured, by my arithmetic only: the spaces left between a shell and its
  blocks are closed toward the road and the back; where a wall's first 48 studs rise, the space under band 4 is
  open to the back and at most 3.0 high.
- Every foot line lies on the deck's edge (0.000) or 0.03 over a bay's paving; every band end is a slanted edge.
- A car that leaves a wall's falling end lands on paving inside a barrier that closes at 11 degrees.
- What can still happen: see "decide" below (wrong-way cars, the corkscrew's exit).

## Placement
Straight level stretches of ground-level highways as 61 finds them (500+ long); a spot is taken when its whole length
is 400+ from every junction (each highway's two ends, every mouth in its barrier) and from every other road of the
layout, no road part of another road stands within 400 (a box query: catches the old roads and slip lanes), it is
not behind a road block (61's rule), the ground beside the deck is level and not over it, nothing stands in its
reach (trees of `Roadside*` aside: they are moved out and kept), and its middle is 900+ from every other piece and
every stunt bay. Kinds in the order longwall, wave, kickwall, ribbon, gapjump, halftube, glide; one of each first.
Offline plan (no bays): longwall x2, wave x2, kickwall x2, ribbon x2, gapjump x2, halftube x1, glide x1 on the Mesa
Road (6), Halo Spur (3), North Spur (2), Eastway (1); NO ROOM for a second half tube and glide. With four stand-in
bays: 9 pieces. **With 61's real bays (up to 14, 1,600 apart) expect fewer: "dry" says which.**

## The checks the builder runs (lines 684-835) and what they gave offline
Per piece: unanchored 0, CanTouch 0; parts within the lanes under 9 studs 0 (a 5 x 5 x 9 lattice of every part's box);
foot lines against what lies beside them, worst 0.030; faces of two parts in one plane looking the same way 0 (the
first runs found and fixed five: paving on paving, the kicker's sides, barrier ends, a block's end on a band's);
parts, lights and tags; the densest spot. Offline the densest spot counts only this job's parts and the stand-in
road (237): **the real number comes from Studio.**

## What could NOT be checked without Studio (by line)
1. **Everything about driving.** Whether a car at 120 .. 190 holds the corkscrew's ceiling and is steered by the loop
   guide through 15-degree joints (495-497); whether the kick wall's GuideAxis trick holds a car level to the lip (427-
   432) and where it really lands; the wave's hops; every landing distance above (plain ballistics, gravity 90; the air
   tilt and the float zone's easing are not in them); the glide's low gravity outside a race (639-640).
2. `CFrame.lookAt` (lines 152, 280, 315, 522 and the gates' and zone's): this Lune's own lookAt is wrong off the axes, so the stand-in
   uses Roblox's definition written out; the parts made with it (strips, barriers, rings, pads, zones) were checked
   only against that definition. Every ride panel is made with `CFrame.fromMatrix`, which was right.
3. A WedgePart's shape (lines 210-219, 270-275, 574, 603-605): taken from `build\map\lib.lua` `L.triangle` (the right
   angle at -Y, +Z); if a flat triangle shows mirrored in Studio, that is the line.
4. The place itself: the ground rays (851-854), the three box queries (999, 1004, 1010: the stand-in answers them with
   a coarse test), the barrier parts' names and axes (1080-1103, as 61 reads them), `MaterialVariant` names (112-116),
   `Model.WorldPivot` (323), the foot rays against real decks (753).
5. Time: "apply" took 11 .. 14 s in the stand-in; the face check is the slow part (the corkscrew's 142 parts).
6. Looks, colours by day and night, the lights' reach, shadows (only blocks, the kicker and the table cast one).

## For the planning session to decide
- **The corkscrew sets a car down on the oncoming side** (any piece from one side "over the lanes to the other side"
  does). If that is not wanted: `ribbon = 0`.
- **Six boost pads lie on the deck** at each corkscrew (flat, not solid). If the lanes must hold nothing: delete the
  loop at lines 520-523.
- **Wrong-way cars**: a wall's entry end admits only the lowest band from behind; a car riding a wall against its
  direction and leaving band 2 high at that end can meet the bent barrier's end face (2 x 4.2) head-on. Not fixed.
- **A car that leaves a wall's falling end high lands outside the closing barrier** when it is still over d 14 .. 20
  there (the old map's walls do the same); it must fly or jump back.
- A corkscrew ride also pays WALL RIDE once (AnyWall) beside CORKSCREW; rewards (240 / 150 / 180 before x 1/3) and
  the 15 s cooldown are mine.
- The glide needs 1,006 studs and may find no room once 61's bays stand; the half tube is last but one in the order.
- Styles' colours are mine; "coast" is never used on the mainland as laid.
