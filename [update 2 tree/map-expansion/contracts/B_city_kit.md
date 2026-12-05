# Contract B: the city kit of stage 1 (sidewalks, lights and signs, solid buildings, the sample block and bridge)

You write Luau builder scripts for Roblox Studio. You do NOT run them: the planning session reads every line, runs them
in Studio itself and fixes what running shows. So write code that is correct by reading, small, and plain.

Project root: `C:\Users\physt\Desktop\Roblox Games\Fast Games\Roadster Escape` (game "Tesla Roadster Chase").
Work folder: `[update 2 tree\map-expansion\`. **Read first, in this order:** `NOTES.md` (the user's words; what was
measured in the reference map "Night City"; look at the three stills `refs\nightcity_*.jpg`), `STAGE1.md` (the design:
every number), `PLAN.md`, `contracts\A_frame_roads.md` (another agent writes those files at the same time: you rely
on the data shape it names, `W.CityC` and `W.Chains`, and on `common.lua`'s `C`; do not write or edit its files).
Then the builders you reuse, all of each: `[update 2 tree\city2\common.lua`, `45_signals.lua`, `55_buildings.lua`,
`80_ridewalls.lua`, `50_sides.lua`; `build\map\city.lua` and `build\map\uptown.lua` for how Downtown's and Uptown's
sidewalks, corners and kerbs are made (names, sizes, materials, heights over the road, tags); `build\map\lib.lua`:
`L.building`, `L.part`, `L.deco`, `L.model`, `L.tag`, `L.sign`, the colours and materials; `build\map\ridewalls.lua`
and `src\Shared\AChassis\WallFaces.lua` for what makes a wall climbable; `src\Client\Controllers\DayNightController.lua`
(`setNightLight`) for how a NightLight-tagged part or gui switches between day and night.
`CLAUDE.md` in the root is 1.5 MB: never read it whole; grep it (e.g. "CITY 2'S HILL BUILDINGS LIFTED", "sidewalk").

## The user's requirement (it decides every choice here)
"Dont use the same models as the buildings themselves are 2d images, not 3d models which is important because the car
needs to climb on buildings and fly "not through" the buildings ... the night city is a good structure of a city but
with the 3d buildings -> you may create new buildings in similar style too". Measured in that reference: not one tower
is solid. **So every building here is one solid, anchored body (CanCollide true) that a car can drive up and land on,
tagged RideWall with its ride faces, and nothing in a building is a picture standing in for geometry.**
Standing rules of this user: fewest parts; no small shadows; no decoration nobody asked for (no props, signs,
billboards, plants, street furniture beyond lamps, lights and signs); no Neon material (the user disliked it; lit
things are unlit-looking SmoothPlastic or SurfaceGuis that the day / night switch drives); no overlapping coplanar
faces; Smooth surfaces, never the default studs; everything anchored with `CanTouch = false`.

## Rules that hold for everything
- **Touch only:** new files in `[update 2 tree\map-expansion\` named below, plus the "Allowed edits". Nothing in
  `src\`, `build\`, `CLAUDE.md`, memory, or any other folder. No Studio calls at all (no MCP Studio tool, read or
  write): another session is working in that Studio. No uploads, no asset ids invented: use only materials,
  MaterialVariants, textures and models the game already has (name where each is used today). No git. No agents of
  your own.
- **Reuse, never copy:** signals and stop signs are City 2's `45_signals.lua` (generalise it by options if its names
  are hard-coded; defaults = today's behaviour). Lamps are `C.lamp`. Pack buildings and `L.building` are placed the
  way `city2\55_buildings.lua` places them (its `pack`, `tower`, `span`, `footOf`, `foundation`, `remember`): make
  those reachable instead of rewriting them.
- Every builder: edit mode only; the place guard is `common.lua`'s; modes `"dry"`, `"apply"`, `"undo"`; re-runnable;
  ChangeHistory waypoints before and after; long jobs in `task.spawn` with progress in `_G.MX_<Name>`, yielding every
  0.15 s of work; owns its own folders (`Map.MXLand.SidewalksC`, `Map.MXLand.SignalsC` / `StopSignsC`,
  `Map.MXBuildings.CityC`, `Map.MXBuildings.Sample`), so undo and re-run find exactly their own work.
- No emoji or non-ASCII characters. Comments say why, not what; no dead code, no unused options.

## Files to write
1. **`50_sidewalks.lua`**: Downtown's sidewalk standard on City C's grid, from `W.CityC`: per block (between two
   neighbouring avenues and two neighbouring streets) ONE sidewalk ring made of four straight parts along the block's
   sides and four corner parts (or fewer parts if a block's ring can be made of 4 mitre-free rectangles with no
   overlap: say which you chose and why), each at Downtown's height over the road, material and colour, name
   `Sidewalk` / `Corner`, the tags Downtown's carry (check what `Shared/Peds` and `build\tools` look for), widths 14
   beside a boulevard and 12 beside a street, starting at the street's deck edge. The block's inner ground stays
   terrain. The outermost blocks' outer sides (facing the ring's inner verge) get a sidewalk too. Count: about
   66 blocks x 8 parts.
2. **`45_signals.lua`**: runs City 2's signals builder on this layout (lights at `W.Signals`, STOP signs where
   `RoadNetwork.approachControl` says "stop"), into `Map.MXLand.SignalsC` / `StopSignsC`.
3. **`55_buildings.lua`**: fills City C's blocks, and builds the sample.
   - **The night tower (new, `nightTower(parent, cf, w, d, h, rng, opts) -> Model`, cf = bottom centre, LookVector =
     street front):** ONE solid body part (w x h x d), dark (near-black glass or dark concrete, the game's own
     materials). On each street-facing face a window grid that is dark by day and lit at night: one SurfaceGui per
     such face (`LightInfluence` 0 at night so it reads lit, `MaxDistance` set, tagged for the day / night switch the
     way existing lit things are; never more than 3 lit faces a tower), drawn from a few Frames or one tiled image the
     game ALREADY has; if no suitable existing image is in the game, build the grid from at most 12 Frames per face
     with a UIGridLayout / UIGradient pattern and say so. Thin light lines along up to four vertical edges or the
     crown: SmoothPlastic parts 0.6 wide, standing 0.3 proud, switched by the same tag. A roof box. At most 10 parts
     and 3 SurfaceGuis a tower. Model attribute `Height`; tagged RideWall as `L.building`'s are; ride faces measured
     by the same pass City 2 uses.
   - **Lots:** each block side facing a street gets lots end to end between the corner lots: frontage 90 .. 160,
     depth 80 .. 130, a 6-stud gap between neighbours, set back 2 from the sidewalk's inner edge; the block's middle
     stays open ground. A seeded Random per block (seed from the block's indexes) picks for each lot: a pack building
     (the 26-29 part models in `ServerStorage.MapProps.Buildings`, scaled to the lot as City 2's `pack` does), an
     `L.building` tower, or a night tower; heights 60 .. 420, tallest beside the boulevards and toward the island's
     middle, lowest at the ring; about 55 % night towers, 25 % pack, 20 % `L.building`. Every model's base at the
     ground (City 2's lifted-buildings rule, on level ground simply the ground).
   - **Budget, asserted by the builder in "dry":** at most 6,500 parts and 150 lights (count PointLight / SpotLight /
     SurfaceLight only) within 1,024 studs of any block centre, counting roads' parts as 1,300 and lights as 110 there
     (the measured share); if the pick breaks it, the builder lowers the pack share for that block, never the count
     of buildings.
   - **`"sample"` mode (gate G4, before anything else of yours runs for real):** ONE block of City C (avenues 4-5,
     streets 2-3: the block north-east of the island's middle crossing) filled as above, plus one of each night tower
     variant standing in a row on the block's south side, into `Map.MXBuildings.Sample`. `"sample-undo"` removes it.
4. **`80_ridewalls.lua`**: runs City 2's ride-walls pass so that this folder's buildings get their ride faces and
   nothing else loses its tag (read `city2\80_ridewalls.lua` and CLAUDE.md "80_ridewalls" for the trap: the stock
   pass un-tags things).
5. **`92_solid_check.lua`** (read only): for every Model under `Map.MXBuildings`: rays straight down on a 5 x 5 grid
   over its footprint must hit that model's own solid part at its roof (within 3 of attribute `Height` over its
   base); rays along the street at 6, 30 and h - 6 over the ground from 40 studs out on each street side must hit it;
   its base within 0.3 of the terrain under its corners; no two buildings' bodies overlap (GetPartsInPart). Returns
   counts and the first 20 failures by name.

## Allowed edits outside this folder
`[update 2 tree\city2\45_signals.lua`, `55_buildings.lua`, `80_ridewalls.lua`: only options / exposed functions whose
defaults leave City 2's behaviour unchanged. Before editing one, copy it to
`[update 2 tree\map-expansion\pre\city2\<name>` (the undo).

## Done means
Every file above exists, reads cleanly top to bottom, and follows the rules. `reports\B.md` in the work folder holds:
what each file does in two lines; the night tower's part / gui count per variant and what each piece is made of
(which existing material, image or colour, and where the game uses it today); every option you added to a City 2 file
and why its default is safe; every assumption you could not check without Studio (name the line); the order to run
with modes; what you were asked for and did not do, plainly. Then stop: do not build anything else.
