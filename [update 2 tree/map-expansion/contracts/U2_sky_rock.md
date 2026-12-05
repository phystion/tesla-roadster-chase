# Contract U2: CLOUD NINE'S FLOATING ROCK, ITS CLOUDS, THE JUMP RUNWAY AND THE LANDING ISLET

You design and write ONE Roblox Studio builder (Luau), `30_skyrock.lua`, plus a report. You do NOT run anything in
Studio and use no MCP: the planning session reads every line, runs it and fixes what running shows. Files only, no
git, no agents of your own. Another agent writes the region's roads and layout (contract U1) from the same numbers:
do not write `layouts\sky.lua` or change any other builder.

Project root: `C:\Users\physt\Desktop\Roblox Games\Fast Games\Roadster Escape` (game "Tesla Roadster Chase": an arcade
driving game; the car boosts, flies short hops, rides walls; low-end phones are the limit).
Work folder: `[update 2 tree\map-expansion\`.

## What the user decided (2026-11-21 / 22, word for word where quoted)
"lets have one of the cities in the sky or part of the city in the sky"; asked: "Its own floating city" over the sea;
on the plan picture `sky_city_plan.png` (this folder): the streets **420 up**, the road **"One rising turn round
it"**, the base **"A floating rock island"** ("A chunk of rock with a tapered underside, clouds round its rim. Few big
parts, reads clearly from the ground."), the name **CLOUD NINE**. Of the cloud: "not sure if you put clouds in the
floating city yet \"71885479\"" (that Creator Store model, no script, is in the place as `ServerStorage.MXKit.Cloud`:
a Model of ONE mesh part 3 x 3 x 3; scale it). Later (phase 2, not yours): a parachute and a skydive: the player
drives off the city's edge, bails out, falls on foot through rings and lands on a target where the car waits.
What they refused that week, so you know the taste: buildings and shapes whose textures or surfaces look wrong or
unfinished ("the textures are completely messed up"; "a lot of these ... look really weird dont use them"; of a stunt
wall with a cut-off end: "why is this ramp cut off fix that"). Plain, solid, finished-looking shapes.

## Read first
- `HANDOVER.md` (rules; never read the root's `CLAUDE.md` whole: 1.7 MB); `common.lua` (`C.map`, `C.lib()`,
  `C.waypoint`, `C.removed`, `C.run`); `62_roadstunts.lua` (the newest builder of this job: how parts are made
  (`make`), lit strips the game's way (tag NightLight, no Neon), z-fighting avoided, a checks section that "apply" ends
  with, "dry" / "apply" / "undo"); `build\map\lib.lua` (helpers the game's map builders share: `L.triangle`, wedges).
- Model depth, never painted shading: one tone per material, real curves and recesses (the user's standing rule).

## The fixed numbers (shared with contract U1: change none of them)
World studs, +x east, +z south, y up. The sea's surface is y -3.0.
- City centre C = (2000, 4700). Street decks' tops at y 420.4 (U1 lays streets, sidewalks and buildings on your slab).
- **The rock's top slab: an oval, half-axes 620 (x) and 500 (z) about C, its top at y 419.8**, solid, level, one
  material (paving stone), big enough parts that a phone draws few; the car drives on it between the streets.
- The road up (U1's) arrives from the north along x 2000 and lands at (2000, 4300); before that it circles the rock
  once on a circle of radius 760 about C, between y 0 and y 400: nothing of yours may stand in a tube of radius 60
  round that circle at any height the road has there, nor over the arrival along x 2000 from z 3,940 to 4,300 (leave
  a notch 90 wide in the rim there). U1's report will give points to hang the turn from: take an optional list
  `_G.MX_SKY_HANG = { Vector3, ... }` and draw one slender cable from each point up to the nearest place on the rock's
  underside (no cable when the list is absent).
- THE JUMP RUNWAY: from the ring street's mouth at (2000, 5100) due south, level at y 420, 30 wide, out past the rim
  to (2000, 5400): low kerbs along it, a lit edge at its end, NO wall across the end (the player drives off it).
- THE LANDING ISLET: at sea level, centre (2260, 3300), radius 110, its flat sand top at y 0.4 (U1 brings a 36-wide
  street to (2180, 3300), deck top y 0.4): a round sandbank with a shallow shelving edge down under the water, and a
  target on its flat top (three concentric rings, flat, not solid, lit the game's way; the bull's-eye 20 across).

## What to build: `30_skyrock.lua` (modes "dry" | "apply" | "undo"; owns `Map.MXLand.SkyRock`; region by
`_G.MX_REGION`, used with "sky")
1. **The rock**: the top slab above; under it a floating rock that tapers to a ragged point about 260 below the
   slab (y about 160), built from BIG parts (blocks and wedges, tilted, overlapping into each other so no gap shows
   and no two faces share a plane): strata that step in as they go down, two or three hanging spurs, a few ledges.
   One rock tone and one darker tone, real Rock / Slate / Basalt materials, no textures, no decals. AT MOST 140 parts
   for the whole rock; shadows only on the largest. All anchored, CanTouch off; the slab and the rock's upper sides
   collide (a car that flies into the cliff must hit it), small deep parts need not.
2. **The rim**: a low stone parapet (3.5 tall, 3 thick) round the slab's edge, following the oval in straight pieces
   of 40 .. 70, with the two openings (the arrival notch at the north, the runway's mouth at the south). A car that
   hits it stops or rides it; it is not breakable (a wall, as the highway barriers).
3. **The clouds**: 36 to 44 copies of `ServerStorage.MXKit.Cloud`, each scaled to 90 .. 260 across, in a loose belt
   round the rock between y 330 and y 440 (outside the oval + 40, inside radius 1,100 about C, none inside the road's
   tube or over the runway's line), a few lower ones under the rock, none above y 470 (they must not hide the city
   from its own streets). Not solid, not queried, no shadows, anchored; one seeded Random so every run lays the same.
   Read the cloud's part at run time (its size, whether it is a MeshPart): scale by `Model:ScaleTo`.
4. **The runway and the islet** as above. The islet's sand in the beach's colour (read the colour of a part named
   `Sand` or use RGB(226, 206, 150)); its top solid and level so a car drives off the spur onto it.
5. **Night**: a ring of small warm lights under the rim (lit strips, tag NightLight with the attributes
   `62_roadstunts.lua`'s `lit` sets; a PointLight on at most 12 of them, no shadows), so the island reads from the
   mainland's beach at night.
6. **Checks ("apply" ends with them and reports numbers)**: part and light counts (the whole thing at most 300 parts
   without the clouds, 16 lights); every part anchored, CanTouch off; nothing inside the road's tube, the arrival
   notch or the runway's line; the slab's top level at 419.8 at 200 ray points; no gap in the slab (a ray grid every
   20 over the oval: every ray hits the slab or the rim); no two visible faces in one plane (as 62's check); the
   rim unbroken but for its two openings; the islet's top at 0.4 at 20 points and joined to (2180, 3300).
"dry" prints the plan (counts, the rock's strata, the clouds' places) and writes nothing; "undo" removes the folder.

## Report: `reports\U2.md`
STATE first (kept true as you go). Then: a plain description of the island as a player sees it from the beach, from
the road up and from its own streets; a text sketch of its cross-section (north-south and east-west); part counts by
piece; every number of yours; what could not be checked without Studio, by line; how to run it.

Offline: compile in a real Luau (Lune at `C:\Users\physt\Desktop\Roblox Games\+1 Jump Verity\world2-work\tools\
lune.exe`, another project's tool, execute only: `require("@lune/luau").compile(source)`), and run the geometry on a
stand-in as far as you can (the slab's cover of the oval, the tube and notch clearances, overlaps and shared planes).
Mind: Lune's own `CFrame.lookAt` is wrong off the axes (report N): build frames with `CFrame.fromMatrix`.

Files you own: `30_skyrock.lua`, `reports\U2.md`. Touch nothing else. Write files with your file tool, never a shell
heredoc; helper scripts stay outside the project.
