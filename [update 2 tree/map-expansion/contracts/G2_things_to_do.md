# Contract G2: things to do on the new land (2026-11-23). FILES ONLY: a plan picture first, then staged code + a builder.

Read `contracts\_COMMON_2026-11-22.md` first (its rules bind you: files only, no Studio). MX = `[update 2
tree\map-expansion\`. Also read `MX\HANDOVER.md` (whole) and the reports named below.

## The user (2026-11-23, word for word)
"ok also see the night city, and the usa city make the roads have more dpeth and change like this, also see usa city
for other things to add like either buildings or more complex things in the area. you may use own freedom alongside
the game like adding more things like cool ramps, futuristic things, better stores that are interactive -> we have
banks and stores, but maybe one area with the tesla store that has cool tech. Like mini racetracks, certain points on
the map that are unique like golfing using the car, etc, maybe like a jump boost, wind turbine blowing you up, and
overall try to fill more open space like i said with side roads"
Asked what should come first, they chose: **"Things to do first"**. (Roads with depth and more side roads are
separate later contracts: do not design those; but every place of yours stands ON a road that exists today.)

## What to make: five kinds of thing, each a PLACE on an existing road (a side road of region "rural", a roadside
## stop, a city street or plaza), never loose on open ground; spread over all five lands so no region is without one
1. **Mini racetracks (3 or 4):** short closed circuits (600 .. 1,500 studs a lap) with their own look each (a kart
   oval with banked ends, a dirt figure-eight with a crossover bridge, a harbour slalom, a snow rally loop ...),
   run through the race system the game already has (find it: RaceSchedule, RaceHud, the RACES button, ground races,
   `RaceBoost`, `RaceNext`): a time trial a player starts by driving through a start gate, a best time kept, shown on
   a board at the track. Reuse the game's race code paths wherever they fit; say what you reuse and what is new.
2. **Car golf (2 courses of 3 holes):** a big ball (about 8 across) the car pushes over a fairway into a wide cup;
   strokes = separate touches, a par per hole, a score board. The ball is server-owned physics (decide and justify:
   one ball per player seen only by them and simulated on their client with a server check of the result, or a
   shared server ball: think about 16 players, griefing and network cost).
3. **Jump-boost pads (8 .. 12):** a pad that throws the car UP and forward along a marked arc to a landing place
   that exists (a roof, a deck, an island, the far side of a river or a road): each one proven with the game's own
   reach maths (`world_reach` in `build\tools\` / `[UPDATE TREES\heist\`), with a landing zone and nothing in the
   arc. Looks different from the forward boost pad (the game's own `Map.LoopBoosts` Model with six chevrons).
4. **Wind-turbine updrafts (4 .. 6):** a turbine (the place has `ServerStorage.MXKit.Windmill` and
   `Map.MXLand.Windmills` with `Controllers/SpinController`, tag MXSpin) laid flat or a purpose-built fan in the
   ground whose column of air lifts a car that drives over it and carries it up to a marked height, from where it
   glides (the car can FLY already: read how FLY, `FlyFloor` and the road stunts' glide corridor of low gravity
   in `MX\62_roadstunts.lua` work, and build the updraft on those, not a new physics system).
5. **One tech showroom (the "store with cool tech"):** a walk-in building in one city (your pick, say why) that is
   NOT a robbery store: a showroom of the game's cars on turning platforms the player walks round, with two or
   three interactive things made from what the game has (e.g. step on a plate and the car on the turntable changes
   paint / body through the shop's own preview code; a holo-table that shows the world map; a wind-tunnel booth
   with moving streamers; a door that opens as you come near, as the banks' do). It may open the game's SHOP at a
   counter. **Naming: the game's public name is "Tesla Roadster Chase" and its story is about the Roadster; do not
   put any other real brand or logo anywhere; the building's sign reads ROADSTER SHOWROOM unless you find the game
   already has a name for its showroom (the intro's stage, the heist's showroom): then use that.**

## Rules for all of it
- **Data-driven and modular:** one `Shared/Activities` config (every place a row: kind, position, numbers), one
  server service, one client controller, small per-kind modules; a new place = a row + its parts. Server authority
  for anything that pays or records (times, strokes): the client reports, the server checks plausibility (the
  project's style: Services / Controllers, NetDefs remotes, DataService fields NEVER renamed; a new saved field is
  one table `profile.activities`).
- **Pay:** small and capped; propose numbers but mark every one as a proposal for the user. Model farming
  adversarially (the best a player can earn an hour by repeating the best-paying thing, with every cash multiplier
  the game has: 2x pass, VIP, boosts) and keep it under what a normal chase pays in the same time (find that
  number in the code and state it). No "coming soon" text, no HUD button that duplicates a world action: icons,
  numbers and bars over words; the camera is never moved by code.
- **Every prop crashable, every building at the game's scale** (Pack >= x0.62, Prefab >= x0.9, the House x1, doors
  6.2+; part-built buildings with doors 7.5 .. 8), every body solid; phones: within 1,024 of any place at most
  3,500 parts and 20 lights added; in all at most 9,000 parts and 120 lights.
- **Highways have four lanes of 15** (`RoadNetwork.Lanes`); junction mouths are open and paved; do not lay anything
  in a lane, on a slip lane, or within 60 of a quest person; keep clear of everything in
  `MX\reports\X_obstacles_from_studio.csv`, the banks and stores, and the districts being re-laid (Bowline in Neon
  Harbor's south-west, Highstep on Summit City's west flank, Jackpot City's south half, Coral Key: stay out of
  those four areas entirely).

## Output
1. **FIRST: `MX\reports\G2_plan.png`** (the whole map with every place marked by kind, and one close-up drawing
   per kind: a track, a golf hole, a jump pad's arc, an updraft, the showroom's floor) and `MX\reports\G2.md`
   section 1 (each place: where, on which road, what it is in one line, the nearest existing thing and what is
   different). The planning session shows these to the user.
2. Then the staged code (`MX\fixes\stage_activities\src\...`, `pre\src\...`, `push_rows.lua`; pattern
   `MX\stage_skydive_chase\`), a builder `MX\77_activities.lua` (dry / apply / undo / check; one kind per call
   possible; yields; waypoints; everything under `Map.MXLand.Activities` and `Map.MXBuildings.Activities`), a
   fake-world check of the rules (the project has such checks; a real Luau is named in the common rules), compile
   checks, and the rest of `G2.md` (the code's shape with file:line, the pay model with its numbers, every check's
   real counts, what only a play test shows, run order, undo).
Final message, five to ten lines.

## CHANGE 2026-11-23 ~06:25Z (the user, after the agent started; sent to the agent as a message)
"a tech showroom we dont need not what im talking about, just think of more fun unique ways todo with a car -> the
tesla place could have like futuristic things outside of a realistic fantacy". So: kind 5 is NOT a walk-in showroom;
it is one futuristic DRIVING zone (science-fiction rules welcome: magnetic wall / ceiling track, launch rail, gravity
ring, low-gravity dome, portal gates, hologram track ...: three or four built on FLY / FlyFloor / the glide corridor /
loop guides / boost pads), each a thing done in the car with a start, a goal and a score. The other kinds lean to the
stranger, car-centred version (car bowling, darts / long jump, drift circle, car football ...). No place is a flat
sheet (see `G1_relief_rule.md`).
