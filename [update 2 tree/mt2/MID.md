# maptest2: the MID-MAP plan (current; local copy only, never ported by us)

History of this copy on 2026-11-14 (all the user's words): Loop 1 (52,000 studs north) lost in a Studio crash and rejected ("things
were spaced too far from each other and too much open space with nothing going on"); the north strip (places behind the old north
wall) rejected ("dont add them to the edjes add it to the middle open sections, make it have more variety and expand a little
more too in terms of the road seeing the shuto expressway. For the skatepark i told you to make things bigger and add more
variety") and UNDONE (16 undo steps: the file was never saved; RoadNetwork put back by hand). NOTES.md / NORTH_PARK.md are
records of those two; their builders must not be re-run except through mid.lua.

## What is in the file now (NOT saved by us: the user saves; nothing driven)
All of it is in the open flat land south of the Ring, between it, the suburbs and the Coast highway (z 1150..1950).
- **South Link** (`Map.Roads.SouthLink`; layout_mid.lua; RoadNetwork nodes SL_02..SL_25, a marked block): a Shuto-style raised
  expressway, 66 wide, 1,852 long: off the Western Viaduct at node C038 (-2000, 30, 1252) at deck height 30 on piers every 72
  (open ground under it), a long S, then a 470-long ramp (9.5 % at its steepest) down to the suburbs' road at BC_1 (-160, 1300).
  Barriers, deck lamps, the old viaduct's east barrier opened at the mouth (2 pieces in ServerStorage.MT2Removed.Beds, stubs
  rebuilt). No AI traffic on it (with traffic Traffic.build dropped an old tour: 449 cars; without: 504 cars, 0 dropped).
- **Skate park** (`Map.MidPark.SkatePark`, x -136..876, z 1160..1950 = 1,012 x 790, between the suburbs' road and the Marina
  road): the Midnight Skatepark's own 14 pieces at x5 (`Midnight`: bowl 396 x 328, 43 deep under the plaza, precise collision;
  DoubleRamp, InclineRamp, rails (not solid), graffiti wall along the south edge, concrete side walls; its floor mesh lies on
  the plaza, not solid) + the game's own pieces: along the north side loop -> wooden mega jump -> loop, a fun box west of the
  bowl, a 600-long half pipe down the east side, the wall-ride tunnel down the west side; 12 lamps. 622 parts.
- **Stunt yard** (`Map.MidPark.StuntYard`, x -1830..-1280, z 1343..1950, just south of the South Link's viaduct): two loops, the
  mega jump between, a fun box, curled rim walls; a driveway to the suburbs' west road (x -900) at z 1800. 531 parts.
- **Soccer** (`Map.MidPark.Soccer`, pitch x 1002..1302, z 1200..1660, east of the Marina road): boards, two goals, scoreboards,
  a 14-stud ball; `SoccerBall` = a plain server Script in the model (never run). Driveway from the Marina road at z 1696.
- **Jump lane** (`Map.MidPark.JumpLane`, x 1360..1620): the beach's kicker-loop-landing line, the Ring's wall-ride wall.
- Trees that stood in these places: ServerStorage.MT2Removed.Mid / Strip / Beds (attribute MT2Parent = where each was).
- Counts: workspace 34,741 -> 35,916 parts, 71,323 -> 72,926 instances.

## Soccer field v2 (2026-11-14, `soccer2.lua` + `soccer_server.lua` + `soccer_client.lua`; replaces the Soccer bullet above)
User: "make it so players can drive in on it, and then when going into the filed the walls go up for each client. make the ball
have a little less weight to it and make it go faster if flipping into it. have a white trail behind the ball. if scoring add a
confetti effect + sfx and little ball vfx and spawn it back to middle. make it so the ball cant escape the walls and if hit above
the barrier it should bounce back into the field. also make it so the faster you go into the ball the furthur it goes. And then
for the walls adjust so they are curved up for players to go onto the wall."
- No solid boards: the field is open on every side. `ReplicatedStorage.SoccerField.Walls` = the half pipe's curled wall round the
  pitch (72 parts); `StarterPlayerScripts.SoccerFieldClient` (a plain LocalScript, not one of the game's Controllers) clones it
  into that player's world sunk 64 studs, and raises it over 1 s once the player is 20+ studs inside the lines; it goes down
  again when they are 150+ outside. With the walls up the only ways out are FLY or over a goal.
- The ball: density 0.08 -> 0.05 (mass 72), elasticity 0.75, a white Trail, collision group SoccerBall. An invisible cage
  (`BallCage`: four walls at the curved walls' backs + a lid at 170, group SoccerCage, which only SoccerBall touches) keeps it in
  for everyone; the server Script re-applies that rule every 3 s (the cars register their groups at run time).
- Hits: the LocalScript adds an impulse when its own car touches the ball and that client simulates it: ball mass x closing
  speed x 0.55 (x 1.0 and more lift when the car spins faster than 4.5 rad/s = a flip), capped at 260 studs/s of closing speed.
  The server Script gives the ball's simulation to the nearest player within 260 studs.
- A goal: the board counts, five confetti emitters over that goal for 0.9 s, a burst on the ball, the goal sound (the game's
  ring sound 125811601210646 at x1.3: there is no goal sound yet), the ball back on the centre spot after 1.5 s.
- Never run by anyone.

## Checked by code
South Link: a surface within 0.13 of its level at all 194 samples, nothing in a car's way. No old (non-forest) part stands inside
any new plaza. The network requires; a path runs along the link. Traffic.build: 504 cars, 0 dropped tours.

## Not done
The train; quests; reward rings / boost pads on the new pieces; the minimap's ground picture; a gantry or signs on the South
Link; the reference meshes' loading in the published group game is unchecked (another creator's assets).

## Rebuild (edit mode, maptest2 only; `C.layoutFile = "layout_mid.lua"; C.rootName = "SouthLink"` before anything)
`10_clear` dry / apply -> `40_roads` -> `60_world` "net" -> import `skatepark_ref.rbxm` under Workspace.Map ->
`mid.lua` "skate", "stunt", "soccer", "lane".

## Round 3 (2026-11-14, after the user's first drive of the mid-map places; nothing of it run by us)
- **Copied loops were broken**: every loop segment carries a world-space `GuideAxis` (read by `AChassis/Arcade`); a copy that was
  turned kept the original's, so the loop steered the car along the old loop's line (user: "fix the loop im on its comeletely
  broken or i dont know if you are moving my car for me"). `piece()` in mid.lua / strip.lua / skate3.lua now turns it with the copy;
  the jump lane's beach line was corrected in place (58 of 60 segments).
- **Skate park v3** (`skate3.lua`, replaces mid.lua "skate"): THE BASIN: the whole park is one dip, 952 x 730, 20 deep, a curved
  bank (radius 56, 50 degrees at the rim) all the way round with rounded corners; no walls, no fun box. In its floor four of the
  reference's bowls (x4, x3, x3, x2.5; lowest point y -54.2, above the game's y -60 floor), the front straight (loop -> wooden
  mega jump -> loop), the reference's wooden ramps (DoubleRamp twice, InclineRamp once), six wooden kickers, five graffiti murals
  on the floor (the reference wall's texture as Decals on thin panels). 690 parts. The reference pieces are kept unscaled in
  `ServerStorage.MT2Assets.SkateparkRef`. Not seen by us (the user's test owned the viewport).
- **Soccer v3** (`soccer2.lua`, `soccer_server.lua`, `soccer_client.lua`; the v2 files are kept as `*_v2_old.lua`): no invisible
  cage (cars met it): both scripts bounce the ball off the field's edge and a lid at 170 wherever it is simulated; the pitch's
  halves in their side's colour (blue north, orange south); the walls' corners rounded (radius 50; 336 template parts); an EXIT
  button (top centre) drops your walls until you have left; goals = a white frame + a curved ramp behind the line (radius 45,
  70 degrees: drive up it and out), a little deeper; the ball: density 0.02 (mass 29), half its weight held up by a VectorForce,
  hits x0.6 of ball mass x closing speed (x1.1 and more lift in a flip); a kick sound on every car hit (the game's "thud"
  9113805607 at x1.5); the first hit starts a 5:00 clock on both scoreboards, at 0:00 counts and clock start over; a goal: the
  ball explodes at once (an Explosion with no blast pressure), confetti, the goal sound, back on the centre spot after 1.5 s.
  Scoreboards moved to the two long sides at the halfway line, over the walls, with the clock above the counts.
- Counts: workspace 36,006 parts, 73,061 instances.

## Round 4 (2026-11-14; this is where things stand NOW; not saved by us, nothing driven by us)
User: "the skatepark shouldnt be next to the soccer field, as for the skatepark are the gaps in the actual game, also your
placement of assets is poor they are over each other etc. also you added the rounded edges to the soccer fied side walls too
right, also ground colors dont match their actual colors its not vibrant enough", then "move the skate park , not the soccer
field".
- **The gaps were real** (ray grid on v3: 7,297 of 82,152 rays hit nothing): the floor was cut round each bowl's BOX while a
  bowl is a rounded kidney shape, and the ground was cut as a rectangle while the bank's corners are round.
- **The pieces did stand in each other** (measured footprints: loop 310 x 186, mega jump 210 x 44, bowl 66 x 79 a unit of scale
  at yaw 0, DoubleRamp 130 x 105, InclineRamp 145 x 137 at yaw 90, kicker 37 x 40; v3 was laid out with the bowl's two sides
  swapped and the loops' size guessed).
- **Skate park v4** (`skate3.lua`, `mid.lua` "skate"): now in the WEST slot, rim x -1900..-950, z 1304..2032 (950 x 728),
  between the Western Viaduct, the South Link (20 north of the rim), the suburbs' west road and the Coast road's south-west
  curve (24+ clear). Ground cut in the rounded shape + a 9-wide concrete collar round the rim; the floor follows each bowl's
  outline (rays on a 2-stud grid, nine a cell, merged: 579 fills); bank corner strips as long as their outer arc. Layout from
  the floor's corner (u, v): loops at (160, 101) and (704, 101), mega jump (432, 101); bowls x4 (436, 366), x3 (126.5, 314),
  x3 (740.5, 314), x2.5 (129, 544.5); DoubleRamp (642, 500) and (436, 587), InclineRamp (788, 530); six kickers; 2 floor
  murals + 10 on the bank. **The builder's own AUDIT: 16 pieces, 0 clashes (nearest two 6.9 apart), 82,731 rays, 0 holes,
  0 ground showing inside.** 1,299 parts. (Raycasts straight after a terrain cut read the old ground for a moment: a first
  run may report false "ground showing"; run it again.)
- **`skate_move.lua`** (run once, "apply"): the old park out of the middle slot, its ground filled back (grass, top cell 0.45
  full = the map's level -0.19; a box up to -0.19 itself comes out 2 studs high: fixed in place by WriteVoxels and in the
  file), 141 trees back where they stood.
- **Stunt yard** moved into the middle slot's east end (`mid.lua` "stunt": CX 571 -> x 296..846, z 1343..1950), beside the
  Marina road; the slot's west part (x -136..296) is the map's forest again.
- **Driveways** (`mid.lua` "drives", 4): Marina road -> soccer apron -> jump lane (z 1696), the suburbs' west road -> the skate
  park's rim (z 1800), the Marina road -> the stunt yard's open south-east corner (z 1926).
- **Soccer** stays east of the Marina road. Pitch halves in the sides' exact colours (cyan 90,210,255 north, orange 255,150,60
  south; SmoothPlastic, the darker Grass tones are gone); scoreboards 4 closer to the field (the east one stood 2 studs onto
  the jump lane's slab); 12 trees / bushes out of the field's edge (they stood in the walls' line, a board and a goal's ramp;
  `soccer2.lua` now clears them itself). The client walls already have rounded corners (264 of 336 template parts are corner
  parts, radius 50).
- Places apart (boxes): skate park - stunt yard 1,237, skate park - soccer 1,882, stunt yard - soccer 96 (the Marina road
  between), soccer - jump lane touching (by design, a driveway joins them). No old-map part inside the stunt yard's box; the
  skate park's box holds only the Coast road in its square south-west corner, outside the rounded rim.
- Counts: workspace 36,678 parts, 73,753 instances.

## Round 5 (2026-11-14 afternoon) + THE PORT INTO THE MAIN PLACE
User: "remove floating things from skatepark. fix invisible barriers, fix clipping and make ramps double sided. fix gaps too",
"if you cant make it double sided at least add a wall players can climb up on other side of ramp", "adjusted skatepark
positioning so its much better" (their own Studio edit), "remove the bench sticking out for the two gaps selected" (the west x3
bowl and the south-west x2.5 bowl were selected), then the soccer list ("exit button isnt scaled properly on mobile, the ramps
should be part of the net itself and the ball still has no acceleration after being hit. also going into the stadium from
outside isnt a smooth drive ... when client leavs stadium the walls should go down, and going in it should go up. after 5
minutes make walls go down, if player hits ball then walkls go up again. add exit button actually scaled right on
mobile/tablet bottom left not over hud of joystick or left side hud, also make sure it works on console too. hitting ball after
pressing exit should raise the walls again") and "then import this all the changes we made into live game".
- **Skate park v5** (`skate3.lua`; v4 kept as `skate3_v4_old.lua`). THE USER'S LAYOUT (read from Studio, now the builder's
  numbers): no loops; mega jump (432, 101); DoubleRamps at (786.14, 87.56, yaw 90) and (121.08, 87.09, yaw -90); big bowl at u
  433.58. What was wrong and is fixed: 11 floor pieces hung over the bowls' insides (rays slipped through the rough collision);
  the reference meshes had Default (rough) collision and were single-sided = solid but unseen from behind ("invisible
  barriers") -> precise two-sided copies made with AssetService:CreateMeshPartAsync, kept in
  ServerStorage.MT2Assets.SkateparkPrecise; each bowl's rim stood 0.5-0.9 over the floor -> level (+0.08); the floor now
  follows the outline on a 1.5-stud grid by "outside = reached from the box's edge without crossing the rim" and runs one cell
  under the rim's flat top (v4 left sky showing in a slit beside the rim and tile corners poking into the bowl); 36 unseen
  patches lie in the bowls' surface under the openings between the collision's convex pieces (up to 7 x 4 studs); a concrete
  wall tagged RideWall on the tall back of each wooden ramp (5 wall parts); bank graffiti lies flat on one strip. AUDIT: 14
  pieces, 0 clashes, 82,731 rays, 0 holes. 1,084 parts.
- **The "bench" on the two selected bowls is NOT removed**: it is part of the bowl's one mesh (another creator's asset);
  EditableMesh refuses it ("no permission to load asset") and CSG refuses it ("Non-manifold mesh part"). Open with the user:
  swap those two for a bowl without it, or leave.
- **Stunt yard:** the user deleted its fun box by hand; `strip.lua` no longer builds one.
- **Soccer v4** (`soccer2.lua`, `soccer_server.lua`, `soccer_client.lua`; v3 kept as `soccer2_v3_old.lua`): the kick never
  fired in v3 (it measured the closing speed after the bounce) -> the ball now leaves at the car's speed x 1.45 (x 2.0 in a
  flip) + 20, capped 460, set by the hitter's own game or, where another game simulates the ball, by the server through
  `SoccerField.Kick`; a sloped skirt all round the pitch (it stood 0.6 over the grass: the "invisible wall"); each goal is a net
  (126 Beams, nothing solid but the ramp at its back); the walls' rules and the EXIT button as in the user's list (touch: right
  of the HUD's SteerPad, sized from it; keys L; controller L3 with its glyph); `SoccerField.TimeUp`.
- **THE PORT (17:42-17:46Z, on the user's word)**: the builders run in the main window (`_G.MT2_PORT_MAIN = true`; `C.main`:
  no scripts made), scripts from disk by `build\tools\push_files.lua`; record in the project's CLAUDE.md (PUBLISH STATE, first
  block). Tools: `port\recv.py` (a receiver on 58799 for text POSTed from Studio), `port\make_modules.py` (the two soccer
  modules), `port\stage\` (what was pushed), `mapdata.lua` mode "post". **From now on a change made in maptest2 is not in the
  main place until its builder is run there too** (and the other way round).

- **Round 6 (17:5xZ, copy AND main):** user: "Swap those two" (the bench question) and "the curve in goals doesnt need to be so
  extreme". `skate3.lua`: the west and south-west bowls are `{ "own", u, v, scale }` = copies of the game's own
  `Map.StuntPark.Bowl` (x1.3 at (126.5, 314), x1.12 at (129, 544.5)); the floor may run under every coping cell of a game bowl
  (its coping is one cell wide; 7 hairlines otherwise); v5 with four reference bowls kept as `skate3_v5_old.lua`. `soccer2.lua`:
  `RAMP_R, RAMP_DEG = 70, 42` + cords closing the net's back above the ramp. Both rebuilt in maptest2 and in the main place
  (skate 1,266 parts, AUDIT 0 / 0 in both); MapData made again in both. In the main place `mapdata.lua` "post" needs
  `ServerStorage.MT2Assets.MapOriginals` (made there from `backups\2026-11-14-map-port\pre\`): without it the additions were
  added twice (caught: park 3, structures 66).

- **Round 7 (18:0xZ, copy AND main): the goals are plain nets.** User: "the net curve bottom is still way too long, first off
  dont make the ramp white or different opacity then regular net, make the net itself slightly curfed in its back", "expand
  the back of the net so its furthur back", "you dont need to have net under it just make the back furthur back".
  `soccer2.lua`: `RAMP_R, RAMP_DEG, LEAD = 14, 75, 19`: a net 38 deep; its back = a curve at the foot (radius 14 up to 75
  degrees) + one straight panel at 75 degrees to the roof, solid and unseen (Transparency 1); cords up the back, over the roof,
  down the sides, none on the ground; the goal zone starts 1.5 past the posts (it started 5 past: a ball rolling on the ground
  into a shallow net would not have counted). History of the back: radius 45 / 70 degrees (30 high) -> 70 / 42 (47 long, a
  see-through white ramp) -> this.

- **Round 8 (18:1xZ, copy AND main): kick v5, flat EXIT, the goal's frame.** User: "make it so when boosting, max speed,
  flipping the pall launches significantly faster than it does now, for the sides maek it so you can pitnch the ball against
  the wall and because of the speed mechanics it should be able ot move very fast, for the net, the back needs to be able to be
  climbed up against and look more properly integrated into the model", "for exit ui make it so theres no bottom drop shaddow
  in the inner button". `soccer_client.lua` `KICK`: x1.6 driving, x2.4 BOOST, x2.6 flip (x3.0 with BOOST), +0.5 at 140+
  studs/s, +25; PINCH (ball within 4 of a wall's foot, 25 %+ of the car's speed into the wall) x3.4 + extras + 60 along the
  wall; cap 900 (server 950). EXIT without its darker foot. `soccer2.lua`: `RAMP_R, RAMP_DEG, LEAD = 22, 75, 13` (same 38
  depth), the back tagged Stick, 26 unsolid frame rails; `SoccerField.WallFoot`. Modules regenerated (`port\make_modules.py`)
  and pushed to main. None of it tried in play.

- **Round 9 (18:2xZ, copy AND main): the unseen wall found; the net 55 deep.** User: "back of net needs to be furthur back and
  still driving into the stadium the invisible walls still are collidible before they go up". The unseen wall was the game's own
  wall-ride assist: `AChassis/WallRide` takes every RideWall-tagged instance, in the world or not, and the stored walls
  (`ReplicatedStorage.SoccerField.Walls`, at the walls' final place) had 6 tagged Backing parts. `soccer2.lua` `rim()` now
  removes the tag and RideFaces from every template part; `soccer_client.lua` strips it from its clone too. Checked: 0
  RideWall-tagged instances outside the workspace in both places (main had 6). `LEAD` 30 = net 55 deep + `GoalApron` (the
  pitch under the net, 3 sloped edges). Not driven.

- **Round 10 (18:3xZ maptest2; main 18:39-18:42Z after waiting for the City 2 port session's lock; both places done:
  SoccerService 10,187 and SoccerController 22,057 bytes pushed, Studio = disk 274 / 274).**
  User: "make ball completely still when it spawns back, add a "ball cam" which should make it so the camera follows the ball
  in the field and can be turned on/off. also make it so the nets are solid since you can drive through the top of them",
  "still make the ball floatier , accelerate faster and lower gravity".
  - Ball: anchored at its spot (resting height, was 0.2 over it) after every spawn / goal / time-up / start; the server sets
    it free when a car is within 60 studs (`PARK_REACH`), or on a reported hit. Float 0.72 of its weight (was 0.5 = it falls
    as under 28 % gravity). After a kick it gains 30 % more speed over 0.35 s (`KICK.After`, `AfterGain`).
  - BALL CAM (`soccer_client.lua`, off by default, stays as set): a RenderStep at Camera + 15 (after the game's driving
    camera, before a talk's and the free cam's): keeps the game camera's own distance and height from the car, swings round
    the car (9 / s) so the ball is ahead, looks at the ball; not in first person, not while TalkActive / FreeCam. Button
    BALL CAM (green = on) in the EXIT row while in the stadium; keys K; controller R3 (taken from the game's camera only
    while the button shows). The user's standing rule "never auto-move the player camera" stands elsewhere: this one is
    theirs to switch on.
  - Nets solid: unseen panels behind the roof's and each side's cords (`GoalNetWall`, 3 a goal), the frame rails solid. The
    way in and out of a goal is its mouth (the back can still be climbed, but the roof stops a car).
  - **Main: the builders' new soccer field needs the new SoccerService with it (the old one never frees an anchored ball):
    rebuild `mid.lua` "soccer" in main and push both modules in one go under the lock.**

## The map (minimap + world map), 2026-11-14 (`mapdata.lua`, "dry" / "apply"; not seen on screen by us)
User: "please update the map locations and names". The map is three scripts in StarterPlayerScripts.UI; the builder makes all
three again from their ORIGINALS (kept once as StringValues in `ServerStorage.MT2Assets.MapOriginals`) + the mid-map places,
so re-run it after any place moves (never hand-edit):
- **MinimapPOI.DISTRICTS** (the names written on both maps; a name on the world map can be tapped to ping it): + SKATE PARK
  (-1425, 1668), STUNT YARD (571, 1647), SOCCER FIELD (1152, 1330), JUMP LANE (1490, 1640). The last two are written 100 north /
  140 south of their middles so they never meet at the whole-map zoom. The names are mine (the builder's `PLACES` table).
- **MapData** (the ground picture): urban +7 (the skate basin 968 x 746, the stunt yard's and the jump lane's plazas, 4
  driveways), park +1 (the soccer pitch, park green: it reads as a field), structures +26 (16 skate pieces, the stunt yard's 2
  loops + mega jump + 3 rim walls, the jump lane's two lines, the two goals); the forest's canopies counted again from the
  pines that stand now by the map tool's own rule (177 -> 153: 26 gone, all in the mid-map places and along the South Link; 2
  new). Every other layer and every old row is unchanged (checked row by row).
- **MapRoadNames.NAMES**: SouthLink = "South Link" (the expressway had no name on the map; there are no street signs on it yet).
- The main game's map tool (`[UPDATE TREES\heist\tools\map_data.lua`) refuses any place but heist.rbxl; a port to the main
  game would need these additions made there the same way.
