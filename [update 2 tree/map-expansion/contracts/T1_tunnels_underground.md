# Contract T1: tunnels and an underground system (2026-11-23). PLAN ONLY: a picture and one report section, then STOP.

Read `contracts\_COMMON_2026-11-22.md` first (its rules bind you: files only, no Studio). MX = `[update 2
tree\map-expansion\`. Then `MX\HANDOVER.md` (the first 70 lines), `contracts\G1_relief_rule.md`, and the reports of
what stands: `reports\Z1b.md` (Bowline), `Z2b.md` (Starburst), `Z3b.md` (Sea Fan: its underpass), `Z4b.md`
(Highstep), `X.md` (the side roads), `G2.md` section 1 (the things to do).

## The user (2026-11-23), after seeing stills of the three re-laid city districts and the things to do
**"maybe even add more like tunnels or even cooler like underground systems"**. Earlier the same day: "roads with
depth as in like not make every road flat. like make the city more complex", "ok also see the night city, and the
usa city make the roads have more dpeth and change like this", "just think of more fun unique ways todo with a
car", "the tesla place could have like futuristic things outside of a realistic fantacy", and of the map: "open
space should not be open space, it should be minimized".

## This contract is a PLAN. Why it stops there
The user asked to be shown pictures before work is built ("please keep showing me images so i can tell oyu how to
adjust and fix"), and to avoid work they have not seen a plan of. So: **deliver the plan picture and the report's
section 1 and 2, then end. No builder, no layout edits, no staged code.** The planning session shows the picture
to the user and comes back to you with their answer.

## What to plan (ideas are pointers; better them; the mix and the places are yours)
An underground layer a driver finds, uses and remembers, each piece entered from a road that stands today:
- **Road tunnels with a reason:** through Summit's ridge (the game has one: `Map` holds the Summit Tunnel; find how it
  is built and what the ride-wall pass does with it), under a city centre as a quick way across (portals in the
  middle of a boulevard, a ramp down between the carriageways), under a river or the sea between two lands (an
  undersea tube with glass sides beside one of the long bridges), a spiral tunnel that gains height inside a hill.
- **An underground SYSTEM under one city** (your pick, say why): more than one tunnel: an underground ring or
  spine with several ways in and out (street portals, a car park's lower floors, a storm-drain mouth, a metro
  station's ramp), junctions underground, a cavern or hall where routes meet, a level change inside. It should
  work as a place to lose the police in and as a shortcut, and it should connect things that stand (the bank, the
  Strip, the harbour, the things to do).
- **Other underground kinds, one or two at most:** an open concrete storm channel that dives into culverts under
  streets; old metro tunnels with platforms a car drives along (the game has a train on the surface line: read
  `Shared/Train`, do not touch the train); a mine or quarry gallery at the side roads' quarry; an ice cave under
  Summit; a service tunnel under ROADSTER LABS in its beyond-real style.
- Height is the point: every tunnel changes level inside (a dip, a climb, a split onto two levels), none is a flat
  pipe.

## What the plan must settle (each with the file and line you read it in)
1. **How a tunnel is made here.** Terrain is a 4-stud voxel grid and the districts' builders write the ground as a
   height field (`W.height`): a tunnel needs ground kept ABOVE it. Parts for the tube (floor deck, walls, roof) with
   the ground cut round them. Measured in the place this morning: **terrain's surface stands at its top solid
   cell's bottom + (occupancy + 0.5) x 4, up to 2 studs inside the empty cell above; an Air fill "above a deck"
   leaves ground standing through it** (two builders got this wrong). Say how your tubes clear their inside and
   keep their roof covered, how portals meet the surface (retaining walls, no gap a wheel finds), and what a
   driver sees from above (nothing but portals) and from inside (no daylight through seams).
2. **Clearances and sizes:** the car is 7 wide, 14.6 long, 4 tall; the third-person camera sits behind and above
   (find its distance and height in `Controllers/CameraController`: the camera is never moved by code, so the
   roof must clear it or the camera's own collision must be read and proven kind); FLY exists (what happens to a
   flying car under a roof); lanes as `RoadNetwork.Lanes` gives them for the road kind you use.
3. **Light without lights:** within 1,024 studs the map allows 165 Light instances and the cities are near it.
   Tunnels are lit by Neon-material strips and panels, emissive signs, the portals' daylight; a few real lights
   where a cavern needs them. Say what a tunnel looks like at night and by day (the game has a day / night cycle:
   `DayNightConfig`), and on a low-end phone.
4. **The game's rules that underground driving meets:** a car in the sea or under the map is put back (find the
   rule: fall / water / `FlyFloor` / teleport-to-road / the server's position checks) and a tunnel below sea level
   must not trip it; the minimap and the big map draw roads from `RoadNetwork` and land from `UI/MapData` (how an
   underground road is shown: your proposal, e.g. a dashed line, and which portal icons, under the user's rule of
   few map marks); police cars and AI traffic drive the network's nodes at their heights (can a chase go
   underground; does AI traffic use the tunnels: recommend, with the planner's cost in mind: the current network
   schedules in one attempt with `ChaseConfig.Traffic.Seed`, and any road change needs a new seed search);
   quests' pings and the 3D arrow when the target is above or below; breakable props and ride walls underground.
5. **Budgets:** parts and lights per piece and the most within 1,024 of any point with what stands (Downtown
   13,146 / 171 before today's work; the districts' own numbers are in their reports); what is occluded
   underground still costs parts.
6. **Where exactly:** every portal on a named road that stands, clear of banks, stores, quest people (60), the
   stunt pieces, the things to do, the districts' walls and lots (their reports' data files give the lots).

## Output
1. **`MX\reports\T1_plan.png`:** the whole map with every tunnel and the system marked (portals as dots, underground
   lines dashed, the standing roads grey), then one close-up per piece: a plan with the streets above drawn faint,
   a long section showing depth against length with what it passes under, and a cross-section with a car and the
   camera for scale; for the system, an exploded view of its levels. Make it read at a glance: the user will see
   only this.
2. **`MX\reports\T1.md` section 1** (each piece: where, which roads its portals are on, length, depth, what it is
   in one line, what it connects, the nearest thing already in the game and what is different) **and section 2**
   (the six points above, each answered with file:line; a rough size: parts, lights, studs of road; the order
   you would build in and which piece you would build first as a pilot; what you are unsure of).
Then STOP. Final message, five to ten lines: the pieces, the city you chose for the system and why, the two or
three hardest technical points and your answer to each, the rough size.
