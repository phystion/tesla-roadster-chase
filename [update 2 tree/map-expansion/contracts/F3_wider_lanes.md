# Contract F3: wider lanes, above all on highways (2026-11-23). FILES ONLY: analysis first, then a staged change.

Project root: `C:\Users\physt\Desktop\Roblox Games\Fast Games\Roadster Escape` = the Roblox game "Tesla Roadster
Chase". Scripts in `src\`; the map only in the open Studio place. MX = `[update 2 tree\map-expansion\`. **No Studio,
no MCP, no push, no edit under `src\` (stage copies), no edit of `CLAUDE.md` (1.8 MB: never read it whole), no
play test, no other agents.** Read `MX\HANDOVER.md` (how builders run) and `MX\contracts\_COMMON_2026-11-22.md`.

## The user (2026-11-23, relaying testers): "make lanes overall a little bit wider esepcailly on highways"

## What is known (the planning session's reading of `src\Shared\RoadNetwork.lua`)
- A highway is 66 wide with 6 lanes: `RoadNetwork.LANE_WIDTH = 11` (the lanes fill the deck edge to edge; a car is
  7 wide: 2 studs to spare each side). City streets: 36 wide, 2 lanes (18 each, `LANE_OFFSET = 9`). Boulevards: 52
  wide, 4 lanes (13 each). Side roads: 28 wide, 2 lanes (14 each).
- So the narrow ones are the highway lanes (11) and the boulevards' (13).
- Decks, barriers, bridges, slip roads, stunt bays and roadside stops are BUILT for a 66-wide highway on some
  230,000 studs of road: widening the decks means laying all of it again.

## Part 1: the analysis (`MX\reports\F3.md`, section 1), with file:line for every claim
Everything that knows a lane's width, count or place: `RoadNetwork` (laneOffset, laneForward, edgeFrame,
trafficLanes, the Width table), `Shared/Traffic` (the planner's bands, turns, the express lanes), TrafficService /
TrafficController (how an AI car is drawn in its lane), PoliceService and the police cars' driving, the road paint
(which builder paints lane lines onto which parts: `build\map\roads.lua`, `[update 2 tree\city2\40_roads.lua`,
`MX\40_roads.lua`, `build\map\sliproads.lua`'s strokes, the SurfaceGuis' attributes), the slip roads' geometry
(where an exit lane leaves and a merge lane joins: in lanes or in studs from the edge?), races and their lines,
the minimap, quests' gates over lanes, boost pads' places, anything else your grep finds.
Then lay out the ways to make lanes wider, each with what changes, what must be rebuilt in the place, the risk
and the effort:
- **A: fewer, wider lanes on today's decks.** A highway of 4 lanes on its 66 (lanes about 15 with a painted centre
  strip; or 4 x 16.5), boulevards as they are or 52 with 3 + a turn lane ... : your numbers. What it does to AI
  traffic (cars per highway, the planner's result, overlaps), to the paint (a repaint pass: how, on how many
  parts), to slip roads, police, races.
- **B: the same lane count on wider decks** (e.g. 6 x 13 = 78): what would have to be laid again.
- **C: anything cheaper you find** (e.g. AI cars keeping to their lane's outer part, narrower AI car boxes: say
  honestly if it does not really widen anything).
Recommend one. The planning session's lean is A for highways; say if the code proves that wrong.

## Part 2: stage the recommended change so ONE number sets it
- The road data and code under `MX\fixes\stage_lanes\src\...` with `pre\src\...` copies and a `push_rows.lua`
  (pattern: `MX\stage_skydive_chase\`), the lane width and count per road kind in ONE place (e.g.
  `RoadNetwork.Lanes = { highway = { count = 4, width = 15, centre = 6 }, ... }`), every reader taking it from
  there; today's values must give today's behaviour bit for bit (prove: the planner's plan identical on today's
  numbers).
- A repaint builder `MX\75_lane_paint.lua` (dry / apply / undo / check; yields; waypoints; everything it replaces
  kept for undo) that redraws the lane lines of every highway (old Ring and Coast, Halo City's beltway and trunks,
  the new land's trunks, rings and bridges, the slip lanes' strokes where they meet the new outer lane) from the
  road data, so paint and AI lanes agree. If the paint is made by the road builders at lay time only, say exactly
  how the existing strokes are stored and replace just them.
- Prove offline: the planner on the new numbers (0 dropped, 0 forced turns, no overlaps between AI cars: the
  project's traffic tests in `tests\` and `MX\tools\g1_traffic.lua` show the measures; say the car counts before
  and after), compile checks, and a picture `MX\reports\F3_lanes.png` of a highway's cross-section and a junction
  top-down, before and after.
- Other agents are right now writing a junction / barrier / boost-pad repair (`MX\contracts\F2_...`: pads centred
  on lanes) and three city districts: do not touch their files; say in your report what they must re-run or
  re-centre once lanes change.

Final message, five to ten lines: the recommendation with its numbers, what is staged, the proof's counts, what the
planning session runs, what the user will notice (fewer AI cars? different paint?).
