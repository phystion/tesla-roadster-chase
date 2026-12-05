# Report P: buildings from the two reference maps

## STATE (final, 2026-11-21)
- DONE. 27 stripped building shells are in `kit_intake\refs\` and all 27 are listed in `kit_intake\refs\catalogue.json`
  (checked: the JSON parses, every listed file exists, no file is unlisted): 16 from South Philly, 11 from New Hampshire.
- Also there: `layout_notes.md` (how each map lays out a block, in numbers), `shots\` (6 South Philly + 3 New Hampshire
  screenshots), `tools\mx_lib.lua` (the stripping library that was pasted into the two windows).
- Windows used: South Philly `instance:nsz-rua` and New Hampshire `instance:qgh-8im` only. No call was made on the
  main game (`instance:xs7-ckp`), carsmodels, Shuto Expressway or [MAPS] Testing Server. No git, no agents.
- The reference files as left: `ServerStorage` holds no `MXExport_` stage in either file (read back: 0 left);
  both cameras are back at the CFrame they had and CameraType Fixed; South Philly's `StarterGui.ShowDevelopmentGui`
  is true again (it was set false while screenshots were taken); nothing was inserted into Workspace; neither file
  was saved; none of their scripts ran (edit mode only). The South Philly Studio window was minimized when I started
  (Studio draws no 3D while minimized), so it was un-minimized without taking focus, kept behind the other windows,
  and minimized again at the end.
- Studio will show both files as changed (temporary clones, camera): if it asks on closing, "Don't Save" is right.
  The plugin's Lua memory in those two windows still holds my helper tables (`_G.MX`, `_G.PS`, `_G.MXA`); they are
  not part of the place files and vanish when Studio closes.

## What was not checked
- **No stripped model was ever seen.** They existed only inside `ServerStorage` (not drawn), and nothing may be
  inserted into either file, so each shell was judged by numbers: parts kept against parts seen by the rays, how
  closed each side is (`cover` in the catalogue), the footprint silhouette. Insert them in a spare place and look
  before building with them; the ones most worth a look are named under "What a builder needs to know".
- The `.rbxm` files were not re-opened. That they hold no script rests on the strip itself (a class whitelist) and on
  a count of script instances in each final model just before export: 0 in all 27.
- Fronts of 7 models were set from the nearest road only, without a screenshot from that side (marked "NOT looked
  at" in the catalogue): philly_rowhouse_07, philly_rowhouse_08, philly_apartment_02, nh_commercial_06, nh_house_01,
  nh_house_02, and the church (its long side faces the street; where its doors are is not known).

## What was taken
South Philly (16; parts after stripping):
| file | kind | W x D x H | parts | mesh | textures |
|---|---|---|---|---|---|
| philly_rowhouse_01 | rowhouse, red brick with porch | 16.3 x 40.8 x 22.9 | 190 | 29 | 286 |
| philly_rowhouse_02 | rowhouse twin, charcoal brick | 31.5 x 49.3 x 27.5 | 148 | 2 | 4 |
| philly_rowhouse_03 | rowhouse twin, grey brick | 25.5 x 50.8 x 27.8 | 93 | 1 | 5 |
| philly_rowhouse_04 | rowhouse, tan stucco | 19.3 x 50.5 x 34.1 | 79 | 17 | 124 |
| philly_rowhouse_05 | rowhouse twin, brown brick with bays | 40.5 x 43.5 x 28.4 | 96 | 0 | 15 |
| philly_rowhouse_06 | rowhouse, three-storey limestone bay | 27.3 x 55.3 x 32.3 | 171 | 5 | 14 |
| philly_rowhouse_07 | rowhouse, peach brick | 17.0 x 50.5 x 28.8 | 52 | 1 | 9 |
| philly_rowhouse_08 | rowhouse, narrow rose brick | 13.3 x 30.8 x 20.3 | 122 | 18 | 29 |
| philly_rowhouse_09 | rowhouse, pink brick with wooden stoop | 25.0 x 52.8 x 26.8 | 201 | 8 | 142 |
| philly_cornerstore_01 | corner store under flats (mini market) | 63.3 x 29.5 x 27.7 | 300 | 74 | 72 |
| philly_cornerstore_02 | corner store, low grey brick | 27.5 x 33.0 x 16.3 | 116 | 0 | 0 |
| philly_shop_01 | shop, one-storey convenience store | 43.5 x 72.3 x 17.6 | 66 | 7 | 33 |
| philly_shop_02 | shop, one-storey white corner bar | 84.0 x 74.0 x 16.3 | 277 | 12 | 67 |
| philly_apartment_01 | apartment block unit, three-storey brownstone | 26.0 x 40.8 x 38.5 | 179 | 0 | 10 |
| philly_apartment_02 | apartment block, brown brick housing block | 71.5 x 96.0 x 31.2 | 400 | 0 | 0 |
| philly_house_01 | house, detached derelict | 29.3 x 50.0 x 20.7 | 225 | 14 | 157 |
Against the targets: 9 attached rowhouse fronts (5 asked), 2 corner stores, 2 other shops, 2 apartment blocks,
1 detached house; the gas station is left out (below). 2,715 parts in all.

New Hampshire (11):
| file | kind | W x D x H | parts | mesh | textures |
|---|---|---|---|---|---|
| nh_commercial_01 | town commercial, two-storey brick shop | 33.0 x 45.8 x 34.2 | 82 | 1 | 1 |
| nh_commercial_02 | town commercial, dark brick shop at a row's end | 35.8 x 72.0 x 31.6 | 118 | 0 | 1 |
| nh_commercial_03 | town commercial, the '777' lodge hall | 61.3 x 42.3 x 30.8 | 130 | 5 | 4 |
| nh_commercial_04 | town commercial, six-storey yellow block | 36.5 x 88.5 x 69.7 | 101 | 0 | 0 |
| nh_commercial_05 | town commercial, three-storey grey block | 32.8 x 55.0 x 46.1 | 59 | 0 | 0 |
| nh_commercial_06 | town commercial, sage-green brick block | 40.8 x 62.5 x 30.8 | 45 | 0 | 0 |
| nh_commercial_07 | town commercial, yellow brick pharmacy | 33.8 x 44.8 x 34.8 | 221 | 8 | 0 |
| nh_civic_01 | civic, the church with a steeple | 100.0 x 28.8 x 60.9 | 300 | 0 | 6 |
| nh_house_01 | house, two-storey clapboard | 60.5 x 75.0 x 25.4 | 300 | 0 | 119 |
| nh_house_02 | house, trailer home | 29.5 x 62.8 x 16.0 | 162 | 25 | 98 |
| nh_shop_01 | shop, strip of two shops | 72.5 x 40.5 x 16.5 | 163 | 50 | 29 |
1,681 parts in all. The model the file calls "Marshall city building" is the small pharmacy (it is not a town
hall), so it is catalogued as town commercial; the church is the one civic building.

## How a building was stripped (the same for all; `tools\mx_lib.lua`)
1. The source is cloned in memory and every script in that clone destroyed (counted, sources pattern-checked) before
   anything reaches the DataModel.
2. That clone goes into `ServerStorage.MXExport_Stage`, a WorldModel, so it can be ray-tested without being in Workspace.
3. Whitelist: only parts, decals / textures, special meshes, surface appearances and SurfaceGuis (with their GUI
   objects only) stay. Everything else is destroyed: lights, sounds, welds, motors, constraints, attachments, click
   detectors, prompts, tools, values, particle emitters; also seats, spawn locations, models holding a Humanoid,
   things named like furniture, and invisible parts.
4. Rays: from each of the four sides of the building's box in 7 directions (straight, 40 degrees left and right, from
   above, from below, two mixed) and from the top in 5, on a 0.3 to 0.5 stud grid: 160,000 to 680,000 rays a building.
   A ray that meets glass goes on and can keep only a large part behind it (a wall or floor seen through a window,
   never furniture). A part no ray met is destroyed. That is what removes interiors.
5. If more parts than the cap are left, the least-seen go first (`leastSeenPartsDropped`: 0 for 22 of the 27).
6. Parts anchored, CanTouch off, shadows off under 10 studs; textures removed from faces of plain blocks no ray met.
7. One flat Model, pivot at the footprint centre on the sidewalk level, looking out of the front; attributes.
A first pass used a 0.8 grid and lost window blinds made of many thin slats; every model was redone at 0.3.

## What was left out, and why
- **South Philly gas station** (`Workspace.GasStation`, "Allso's", 3,405 parts): its stone base and red band are laid
  brick by brick (3,008 parts under 2 studs); 2,026 parts are visible from outside; cutting to 400 dropped 1,626 of
  them. It cannot be stripped to under 400. (In the map it is a convenience store by a parking lot; I saw no pumps.)
- **Real brands**: the strip mall (Subway, RadioShack signs), Burger King, McDonald's (2,141 parts), Pizza Hut.
- **Too heavy, not tried**: the hospital (4,392), the police station (1,992 parts, 94 scripts), the towers and
  "Apartment Complex" fillers (155 to 580 studs tall).
- **New Hampshire `Stream[212]` LanderFiller** (brown brick block with fire escapes, 1,303 parts): 1,275 visible; the
  cut to 350 dropped 925. Left out.
- **New Hampshire courthouse** (2,113 parts): 884 visible; the cut to 400 dropped 484, each one a part 47 or more rays
  had met. Left out, so there is no town hall: the church is the only civic building.
- The rounded corner building at the New Hampshire green is loose parts in `Map Props.Map Parts`, not a model.
- `1SG_House1` is in the kit already (`kit_intake\nh_house.rbxm`).
- Kept although at the limit: `philly_apartment_02` (400 parts after 496 of 897 visible ones were dropped: every part
  under 2 studs and small frames; all four sides still closed 97 to 100 %). Use it sparingly or drop it.

## Scripts
None of the 27 models holds a script. Three source models held any: the mini market floor 24 (shopkeeper NPC, shop
GUI, robbery), `hoodstore no interior` 3 (door open / close, a button), the housing block 1 (below).

**South Philly: 6,269 scripts** (4,604 Script, 1,146 LocalScript, 519 ModuleScript; ReplicatedStorage 2,828,
Workspace 1,834, ServerStorage 1,391, StarterGui 67, Lighting 57, StarterPlayer 38, ServerScriptService 37).
83 match a risk pattern. By name:
- **`WelderPart`, 17 copies, in `Workspace.Model.Model.Part`: the whole script is `require(5677592870)`.** A one-line
  require of an outside module hidden in a building part is the classic backdoor shape. 8 of them sit in the eight
  housing blocks (the source of `philly_apartment_02`).
- **`require(5045142580)` inside tool scripts in ServerStorage** ("Open Bag", "Jar Of Pounds", "Black Cap (Back)":
  `qPerfectionWeld` x4, `MouseIcon` x3, `ServerMain`, `NecklaceScript`, `SoundOnEquip`, `Handler`, `GiveToolToPlayer`,
  a LocalScript and a Script). `qPerfectionWeld` is a well-known weld script that needs no outside module: these
  copies have one added.
- Other requires by id: `HeliLoader` x4 (4637769722) and `ProximitySeatHandler` x4 (6243738916) in the helicopters,
  `KeypadScript` x2 (870594537) in a door.
- Obfuscated (getfenv + long encoded blobs or escaped bytes): `ServerScriptService.ServerRuntime.Scripts.Other.BlizzardGlobalR9`
  with its `Server` (451,574 characters) and `Client` (530,073); the whole `Workspace.AerowareWeatherSystem`
  (`Master`, `MasterScriptServer`, `MasterScriptLocal`, `ButtonController`, `SliderModule`, `RainController`,
  `LightingSettings`: 130,000 to 175,000 characters each); `Tweet`, `GlovesHandler`, `VehicleSpawnerHandler`, `/do`, `/me`.
- HttpService: `ACSHandler`, `Admin.Config.Settings`, `GunScript_Server` (in Lighting's gun tools), a tool LocalScript.
  InsertService: `Workspace.AerowareMaster.Scripts.Spawner`. MarketplaceService: `Draci Pass`, `Glock pass`, `Radio`,
  `IconController`.
- I read no script beyond these pattern checks and ran none. What the required modules do was not looked up.
**Rule for the game: take nothing from this file except stripped parts. Never a tool, a car, a whole model.**

**New Hampshire: 441 scripts** (377 Script, 38 LocalScript, 26 ModuleScript; 424 in Workspace). No script in the
map itself matches a pattern. The only two hits are in `PluginGuiService` (`changeLog.load`: require(9706099298) +
InsertService; `thankYou...main`: HttpService) and the same two appear in South Philly's PluginGuiService: that is
a Studio plugin's own window on this PC, not map content.

## The heaviest things, never to be taken
South Philly (303,583 parts):
- Row models are whole block faces with interiors: one of 12,186 parts and 21,960 textures (821 long), three of
  6,093 parts / 10,980 textures, the `Map` rows 2,073 to 3,455 parts / 5,679 to 9,465 textures each. The single-house
  models used here are the same fronts at 54 to 473 parts.
- A filler row of 10,140 parts; "80s" (7,576 parts, 172 scripts); the hospital 4,392; the gas station 3,405;
  McDonald's 2,141; the police station 1,992 parts and 94 scripts; `Prop Cars` (190 cars); 226,642 textures in all.
New Hampshire (473,724 parts):
- `Map Props.RandomProps` 149,135 parts (3,025 loose props, 191 scripts); `Environment` 33,023 tree models = 66,036
  parts (the lag the user felt); `Military Fence` 10,202; `covbase` 9,551; `Map Parts` 9,384 loose parts.
- Six furnished blocks of 4,018 parts each in `Stream`; the courthouse 2,113; about 100 copies of `1SG_House1` at 540
  parts and 30 of the two-storey house at 875 (stripped here to 300).

## What a builder needs to know
- **Placing:** every model's pivot looks out of its FRONT. `model:PivotTo(CFrame.lookAt(p, p + towardStreet))` with
  `p` on the sidewalk's back edge plus half the model's Depth puts its front on the sidewalk line. The pivot is at
  the source's sidewalk level; `Below` (0 to 8.5) is how far foundations go under it.
- **Rows:** lay units at `pitch` (catalogue), not at Width: philly_rowhouse_06, _09 and philly_apartment_01
  overlap their neighbours by 0.5 to 2.5 studs of cornice or bay. Every row unit has its own plain side walls, so a
  row can end anywhere and a single unit can stand alone; those end walls are bare.
- **Twins:** philly_rowhouse_02, _03, _05 are two houses in one model (31.5, 25.5, 40.5 wide).
- **Row length and block size:** `layout_notes.md`. In short: block 137 to 157 deep x 211 to 478 long kerb to kerb,
  streets 36 to 39 with 8 sidewalks, houses on the sidewalk's back edge with no setback, rows unbroken along the
  whole long face (16 to 17 twins, or 25 to 35 single houses), the middle either an 8-wide walk between
  back-to-back rows, a 32-wide alley, or an open lot; a corner store or a bare end wall at the corners.
- **Corner stores:** philly_cornerstore_01's second street face is its LEFT side (pivot -X) and its door is at
  that front-left corner; philly_cornerstore_02's second street side is its RIGHT (pivot +X), a blank wall.
- **New Hampshire's town is turned 5 degrees** in its file; the models are exported with their own pivots, so
  that does not matter when placing.
- **Collision:** CanCollide is as in the sources. philly_cornerstore_01 has 73 parts that do not collide and
  nh_shop_01 51, nh_commercial_07 29, philly_house_01 21 (trims, signs, glass). Shop glass may not stop a car: add
  the game's own collision / ride-wall boxes as for its other buildings. Small parts DO still collide in most
  models (stoops, railings): for a driving game consider CanCollide off on parts under about 3 studs.
- **Weight:** textures cost too: philly_rowhouse_01 has 286 textures on 190 parts, philly_house_01 157,
  philly_rowhouse_09 142, philly_rowhouse_04 124, nh_house_01 119, nh_house_02 98. The cheapest fronts are
  philly_rowhouse_07 (52 parts), nh_commercial_06 (45), nh_commercial_05 (59), philly_shop_01 (66),
  philly_rowhouse_04 (79), nh_commercial_01 (82), philly_rowhouse_03 (93), philly_rowhouse_05 (96). A block face of
  14 twins of philly_rowhouse_03 is about 1,300 parts.
- **Look before using:** the three with visible parts dropped (philly_apartment_02: 496; philly_cornerstore_01:
  43; nh_civic_01: 17; nh_house_01: 3); the two cut out of larger models by a box (philly_cornerstore_01,
  philly_rowhouse_09: check their cut edges); the seven whose front was not seen.
- **Names on signs:** "Mini Market #3", "Joy", "PHARMACY", "777", "Northern Computer Outlet" and a fried-chicken
  sign are in the models as textures or 3D letters. None is a real brand that I recognise.
- **Meshes, unions and textures are the source maps' own assets** (their creators' uploads): they load by asset id
  from Roblox. Whether each one loads in the game's group place was not tested.
