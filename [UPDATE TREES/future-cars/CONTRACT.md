# Future cars: the body contract

Read-only study of `src\` on 2026-11-21; nothing in `src\`, `build\` or any place was changed. Paths below are under `src\` (written with `/`),
`file:line` = today's line. "Kit car" = a body built from a pre-made template model by ONE generic module (proposed `Shared/KitCar.lua`); "V2" = the
Roadster V2 (`Shared/VisualsV2.lua`). Units: studs, s, studs/s, studs/s^2 (Config.MphPerStud 0.9: `Shared/Config.lua:10`).

## 0. Findings in one screen

1. The V2 did not change the physical car at all: one rig for every body (`Shared/AChassis/Tune.lua:28-47`; VisualsV2 says so at
   `Shared/VisualsV2.lua:978-979`). Bodies differ only in the client visual and in `Config.stats` (topMul / accelMul, `Shared/Config.lua:430-433`).
2. Every routed function already returns an "absent" value for a model no module owns (each starts `local st = registry[model]; if not st ... return`,
   e.g. `Shared/Visuals.lua:2661-2662, 2759-2760, 2838-2839, 3089-3090`). A kit car therefore needs no caller changes for the 14 routed functions, only the
   dispatcher (`Shared/Visuals.lua:3448-3525`) and a module that owns it.
3. Five consumers hard-code `== "V2" else Roadster` and would draw or cache the ROADSTER for a third body id: `Client/UI/ItemPreview.lua:234` (card 3D car),
   `Client/UI/ItemVisual.lua:142` (cache key: a kit car and the Roadster would share one cached master), `Shared/PaintStars.lua:113-115/128-129/211` (star
   spots of the Roadster's paint float round the kit car), `Shared/CosmeticTiers.lua:66-80` (underglow strips, road glow and trail at Roadster positions),
   `Client/UI/CardArt.lua:89` (no art: falls back to the 3D card, i.e. the ItemPreview bug).
4. CarVisualController traps for any new visual: it must carry the `Body` attribute; `BodyMode` / `WheelMode` / `CabinMode` must never be `"Parts"` (a 4 s
   rebuild loop: `Client/Controllers/CarVisualController.lua:770-801`); wheels must be `WheelKnuckle` + `Tyre` parts with welds parented in Part1 (:598-627);
   the arch clamp (:60-87, :931-934) and the spin rate (:713-740, physics radius 1.3) are the Roadster's.
5. Traction: launch = Accel x 1.84 (`Shared/CarFeelConfig.lua:47`, `Shared/AChassis/Tune.lua:250`) against a friction cap of about mu x 90 with mu =
   (3f + 0.7) / 4, f <= 2 (`Shared/AChassis/Drive.lua:855`). Stock V2 asks 175 and gets ~120 up to ~48 studs/s; a maxed V2 asks 290 and gets ~150-172 up to
   ~90 studs/s. Wings and Handling only raise tyre friction (no downforce), and the clamp at 2 caps that.
6. Police: nothing reads Body, and `kw` is read by nothing (unlocks moved to owned levels / engines on 10-30: `Shared/ChaseConfig.lua:48-53, 582-624`;
   PORT_V2.md:67 "the V2's kW unlocks the 4 / 5 star modes" is stale). Cop speeds are absolute; easier = faster body, narrower hit boxes, optional body ease.
7. Selling a body for cash or by a new game pass needs data rows only (`Server/Services/GarageService.lua:93-99`, `Server/Services/ShopService.lua:465-549`),
   plus the pass key in `ProgressConfig.PassOrder` so its price is fetched (`Client/UI/RobuxPrices.lua:120-122`). Garage UPGRADES lists every Body row and
   does not filter `ownedOnly` rows (`Client/UI/Garage.lua:1688` vs `:1796-1798`).

## 1. The visual model contract

### 1.1 Frame, root, welds
- Frame: the nose is -Z, wheels rest on y = 0 (the road), centred on x = 0 / z = 0 (`Shared/Visuals.lua:3`). z = 0 is the physics chassis centre: physics
  axles at z -4.8 / +5.0, wheel centres x +-3.2, radius 1.3 (`Shared/AChassis/Tune.lua:29-33`).
- Root: Part "ChassisRoot", 0.4 cube, Transparency 1, Anchored, CanCollide / CanTouch / CanQuery false, CastShadow false, CFrame.identity, =
  model.PrimaryPart (`Shared/Visuals.lua:223-241`). In the world CarVisualController unanchors it, makes it Massless and welds it to the chassis with
  C0 = (0, -ride, 0), ride = the car's RideHeight attribute (1.85 from `Shared/AChassis/Build.lua:434`) else DriveConfig.RideHeight 2.2
  (`Client/Controllers/CarVisualController.lua:540, 587-595`). Displays move it with `Visuals.place` (anchored root: CFrame, else PivotTo;
  `Shared/Visuals.lua:2666-2674`).
- No PrimaryPart: `root.Anchored = false` errors inside build() (CarVisualController.lua:587-588), so that car never gets a visual; CosmeticFx falls back to
  any BasePart (`Client/Controllers/CosmeticFxController.lua:241-243`); ExhaustFx builds no FLY / side jets (`ExhaustFxController.lua:931-985`);
  PaintStars.attach returns nil (`Shared/PaintStars.lua:301-304`).
- Every other part: Anchored false, Massless true, CanCollide / CanTouch / CanQuery false, smooth surfaces, joined by a `Weld` (never a WeldConstraint) that is
  a CHILD OF THE PART IT MOVES (Part1), Part0 = the root or the wheel's hub, C0 = Part0.CFrame:ToObjectSpace(Part1.CFrame) (`Shared/Visuals.lua:4-6,
  211-218, 249-277`). Readers that rely on "the part's own Weld child, Part1 = the part": the viewport bakers `Client/UI/ItemPreview.lua:134-159` and
  `Client/UI/ItemVisual.lua:103-128`, `Client/UI/DoorLoop.lua:55-75`, the wheel pairing `CarVisualController.lua:602-613`. A weld parented in Part0
  (A-Chassis style, `Shared/AChassis/Build.lua:115-123`) is invisible to them: the shop copies show the part where it was before welding.
- Why Massless / no collision: the visual is welded to the physics chassis (CarVisualController.lua:590-595, 628). The rig's mass is summed at build
  (`Shared/AChassis/Build.lua:343-357, 414-424`) and torque / brakes are mapped from Tune.mass (`Shared/AChassis/Tune.lua:249-254`): a massive visual makes
  the car slower and moves its centre of gravity; a colliding one collides with the world and the cops through the weld.

### 1.2 Model attributes
| Attribute | Roadster / V2 | Read by | Kit car | Missing / wrong |
|---|---|---|---|---|
| `Body` | V2 visuals "V2" (`Shared/VisualsV2.lua:317`); Roadster none (= "Roadster") | CarVisualController.lua:568 (rec.v2: wing by speed), :640 (rebuild when the car's Body differs), :776 / :798 (mesh checks per body); CosmeticFxController.lua:66 (kit), :1122; AirFlowFxController.lua:222; PaintStars.lua:305 | its row id, always | treated as the Roadster (Roadster glow / trail / stars); and a later switch back to "Roadster" is NOT rebuilt (:640 compares nil -> "Roadster" with "Roadster"): the kit visual stays on a Roadster car |
| `BodyMode` | "Asset" / "EditableMesh" / "Parts" (`Shared/Visuals.lua:795-797`) | CarVisualController.lua:790, :798 | "Kit" | "Parts": cleanup + rebuild every 4 s forever (the Roadster's ensureMesh is true, :796-800) |
| `WheelMode` | "Mesh" / "Parts" (`Shared/Visuals.lua:981-982`) | CarVisualController.lua:569 ("Mesh" = spin by rate), :791 / :797 | "Mesh" (or unset) | "Parts": the same rebuild loop |
| `CabinMode` | "Mesh" / "Parts" (`Shared/Visuals.lua:2449`) | CarVisualController.lua:790 / :797 | unset | "Parts": rebuild loop |
| `VehicleType`, `Length`, `Width`, `Height`, `RocketNozzles`, `FrontAxis`, `GeometryOnly`, `PartCount` | `Shared/Visuals.lua:238-239, 2625-2629, 2651`; VisualsV2.lua:2975-2979, 3002 | nothing in src reads them on a car visual (PoliceCar reads Width / Height / Length on its own template only, `Shared/PoliceCar.lua:116`) | set from the row (tools) | nothing |
| `Wing` | applyCustomization (`Shared/Visuals.lua:2872`) | nothing (the CAR's Wing attribute is a look key, CarVisualController.lua:136) | "None" | nothing |
| `MeshError`, `RearMode` | info / V2-internal (`Shared/Visuals.lua:798`, VisualsV2.lua:1309, 1536) | - | - | - |

Part attributes: `Detail` = hidden beyond 150 studs, with the names in DETAIL (CarVisualController.lua:123, 137-148, 202-219, 579); `CosmeticRole` RimFace / RimLip
/ RimSpoke / RimHub / Glass / WingPaint (CosmeticFxController.lua:50-57, 161-181); `WheelOffset` on a knuckle (CarVisualController.lua:620-622);
`LiveScreen` (:211; CockpitScreenController.lua:1184); `DisplaySize` / `MirrorEye` / `MirrorLook` / `RearMirror` = the V2 mirror display
(VisualsV2.lua:2532-2538; CockpitScreenController.lua:1090).

### 1.3 Reserved names (a template must avoid them unless it takes that role)
- `Driver*`: destroyed on every car and display copy (CarVisualController.lua:577-578; ItemPreview.lua:208, 241; ItemVisual.lua:169;
  `Shared/AdminAbuse/CineDirector.lua:375-379`). A Creator Store "DriverDoor" would vanish.
- `WheelKnuckle`, `Tyre` (CarVisualController.lua:603-626); `RearPort1..4`, `Exhaust*`, `Thruster*` (flame / BOOST anchors: ExhaustFxController.lua:32-39,
  140-166; ItemVisual.lua:1100); `LicensePlate` (the VIP close-up turns to its +X face: ItemVisual.lua:997-999); `CenterScreen`, `Mirror*` (a live screen / mirror
  is mounted on them: CockpitScreenController.lua:1207-1227); `RimDisc`, `WheelRim`, `RimEdge`, `StarSpoke`, `WheelDisc`, `HubCap`, `WheelHub`, `BodyGlass`,
  `WingBlade`, `WingTip`, `WingEndplate`, `WingLip` (recoloured by the Rims / Tint / Wing items: CosmeticFxController.lua:50-57; a MeshPart named as a spoke gets
  the six-bar glow plate sized for the Roadster wheel, :129, :302-360, :369-371); `WingAccent`, `Wing*`, `BodyWing*` (ItemPreview.lua:217-223, 284);
  `DoorHinge`, `BodyGlassShut`, `BodyGlass`, `DoorGlass[LR]`, `DoorRoofGlass[LR]` (DoorLoop.lua:106, 164-172); `YokeSoft` (CineDirector.lua:389); Texture `Galaxy`
  (Visuals.lua:2504, 2601).
- Material Glass on any part whose name does not start with "Body" is tinted by the TINT item (CosmeticFxController.lua:55, 170-172): lamp lenses must not be
  Glass. Parts are collected once per visual (:1063-1065): parts added later are never recoloured.

### 1.4 Tags
Nothing reads tags on a car visual except the VIP plate shine (`Shared/Visuals.lua:2694, 2711`). But `CollectionService:GetTagged` also returns instances in
ReplicatedStorage: `Shared/AChassis/WallRide.lua:91` takes EVERY `RideWall` (the 11-14 soccer bug in CLAUDE.md), and PropController.lua:685,
PropService.lua:337, StuntService.lua:111, RingService.lua:91, TrafficSignalController.lua:187, BillboardController.lua:554, DayNightController.lua:262,
PoliceService.lua:508, VehicleService.lua:463 do global scans. A template carries NO tags.

### 1.5 Wheels
- One wheel = a `WheelKnuckle` (0.2 cube, invisible) welded to the root at the axle + a part named `Tyre` whose own Weld has Part0 = that knuckle, the wheel's
  other pieces welded to the Tyre (`Shared/Visuals.lua:927-977`). The corner comes from the knuckle weld's C0 position: Z < 0 front, X < 0 left
  (CarVisualController.lua:614-615); the physical wheel `Wheels/<FL|FR|RL|RR>` is waited for 5 s (:616-617).
- On A-Chassis cars CarVisualController writes the knuckle C0 = physics wheel position + `WheelOffset` with the arm's steer / camber (:913-940) and the tyre C0
  = the spin (:941-955), and passes `skipWheels` (:908); displays (garage, shop, films) get no such writes: the builder's own animate poses them
  (`Shared/Visuals.lua:3104-3119`).
- `WheelOffset` = visual axle minus physics axle, in the root frame (VisualsV2.lua:979: `(-side * (3.2 - G.WX), 0, 0)`).
- x = 0 maps to the RIGHT wheel without the right side's 180-degree flip (:615-621). A two-wheeler puts both knuckles at x = -0.01 (the left wheels FL / RL) with
  WheelOffset.X = +3.19.
- Arch clamp: the visual axle never rises above the Roadster's arch (RoadsterGeometry RA 1.42 / RW 1.3: :60-87, applied :931-934). A bigger wheel (or a higher
  axle) is pushed into the road. Needs a per-knuckle limit.
- Spin: "Mesh" wheels turn at the PHYSICS wheel's rate (radius `pw.Size.Y / 2` = 1.3: :622, :713-740, :945), so a visual wheel of radius R turns 1.3 / R times
  too fast. Needs a per-knuckle scale. A hover body has no knuckles: rec.wheels stays empty and skipWheels is false (:908): nothing happens.

### 1.6 Template contract (proposed; `ReplicatedStorage.RoadsterAssets.Bodies.<template>`, the folder that already holds PoliceCar / PoliceHeli /
TrafficLowPoly: `Shared/PoliceCar.lua:102-106`, `Client/Controllers/HeliController.lua:47`)
- A Model at the identity pivot in the frame of 1.1; PrimaryPart = the root of 1.1; every part flagged and welded as in 1.1 (the prep tool bakes the welds, as
  PoliceCar's template is baked: `Shared/PoliceCar.lua:4-6`).
- No Scripts of any kind, Sounds, Seats / VehicleSeats, Humanoids, ProximityPrompts, ClickDetectors, lights, ParticleEmitters / Beams / Trails / Fire / Smoke,
  constraints or JointInstances other than those Welds, SurfaceGuis / BillboardGuis; no tags; no names from 1.3.
- Paint parts: attribute `KitRole = "Paint"` and no TextureID / SurfaceAppearance (else Color does not show); optional `KitRole = "Interior"`; glass = Material
  Glass or `CosmeticRole = "Glass"`; wheel hubs: attribute `KitWheel = "FL" | "FR" | "RL" | "RR"` on one part per wheel at the axle, the wheel's pieces welded to it.
- MeshParts: CollisionFidelity Box and RenderFidelity Automatic set in Studio (not settable at runtime); CastShadow off on small parts (optimize rule).

## 2. The routed functions

Dispatcher (`Shared/Visuals.lua:3448-3525`): VisualsV2 is required on the first V2 build (`D.v2`, :3450-3463); the 14 names at :3464-3474 go to VisualsV2 when
`VisualsV2.owns(model)` (registry, VisualsV2.lua:2968-2970), else to Visuals' own; createRoadster builds a V2 when `equipped.Body == "V2"`, falling back to the
Roadster on error (:3478-3490); ensureMesh / ensureCabin / ensureWheels / ready take a body and answer "V2" only if VisualsV2 is already loaded
(:3491-3508, 3519-3524); prefetch("V2") loads it (:3510-3517). Not routed: place (generic), paintSurface, wingAccent, galaxyTexture, preloadGalaxy, meshMode.

| Function | V2 does (state `st.*`) | Callers | Smallest kit behaviour |
|---|---|---|---|
| `createRoadster(parent, equipped, Config) -> Model` | builds st {kind, root, paint, trim, glass, interior, wheels, jets, nozzles, gaps, lamps{head, spots, tail, tailGlow, reverse, reverseGlow}, plateShade} + doors, glassWhole/Pieces, galaxyParts, plateText, wing, yoke... (VisualsV2.lua:2972-3008, 606-608, 814-821, 1378, 1687, 2712-2713) | CarVisualController.lua:558; ItemPreview.lua:54, 168, 203, 239; ItemVisual.lua:164; AdminRunBar.lua:302; CineDirector.lua:374; DropFilmProps.lua:1051; Cinematic.lua:1214, 2515; LobbyShowcase.lua:339, 366; Showroom.lua:452, 491 | clone template, build knuckles / Tyres, lamp slabs, plate, Thruster / Exhaust attachments, set Body / BodyMode "Kit" / WheelMode "Mesh" / sizes, register, applyCustomization, parent; error -> the dispatcher's Roadster fallback |
| `owns(model) -> bool` | registry[model] ~= nil (:2968-2970) | dispatcher :3469 | the same |
| `nozzleOffsets(model) -> {CFrame}` | clone of st.nozzles: 4 exits, LookVector down, order FL FR RL RR (`Shared/Visuals.lua:1702-1707, 2658-2664`) | ExhaustFxController.lua:933 (FLY + flip jets, by position :1356-1363); ItemVisual.lua:1091 | `CFrame.fromMatrix(p, Vector3.xAxis, Vector3.new(0, 0, -1), Vector3.yAxis)` per row jet |
| `setPlate(model, text, vip?)` | labels in st.plateText, VIP gold face + badge, watches the player's VIP (st.plateBase / plateWatch; VisualsV2.lua:3110-3206) | CarVisualController.lua:572-573; CineDirector.lua:381; Cinematic.lua:1218, 2518; LobbyShowcase.lua:344, 373; Showroom.lua:457, 498 | the same on its own LicensePlate (Visuals.lua:2758-2835 is ~80 lines; reuse plateFace / PLATE_VIP); no plate = no-op |
| `applyCustomization(model, equipped, Config)` | paint + galaxy, gaps, plate recess, interior, door lines, tintJets, wing + fixed event wing, attr Wing, st.colors (VisualsV2.lua:3208-3245) | CarVisualController.lua:647; ItemVisual.lua:197; AdminRunBar.lua:303; Showroom.lua:477, 511; LobbyShowcase.lua:410; Cinematic.lua:1250, 2741 | paint colour (resolveColor) on KitRole Paint + setGalaxy; Interior colour on KitRole Interior; attr Wing "None"; ignore BoostColor (ExhaustFx tints its own jets), Wing, Doors |
| `setFlight(model, on, roll)` | jet glows / beams on (st.jets, flight, rolling) | CarVisualController.lua:859 (non-A-Chassis cars only, :858); PoliceController.lua:1062; ItemVisual.lua:202; CineDirector.lua:764; Cinematic.lua:1252, 2876; LobbyShowcase.lua:355, 383; Showroom.lua:424 ... 698 | no-op (player cars' FLY is ExhaustFx's, CarVisualController.lua:124, 856-861) |
| `animateJets(model, dt, info)` | vapour columns | Visuals.animate; Cinematic.lua:2879 | no-op |
| `setDoors(model, state, style)` | st.doorOverride / doorStyleOverride | DoorLoop.lua:91-101; ItemPreview.lua:178; Showroom.lua:509, 689, 695 | no-op |
| `setWing(model, deployed, instant)` / `wingOn(model)` / `poseWingAt(model, p, settling)` | st.wing (override, held, t, active) | ItemPreview.lua:205; ItemVisual.lua:166; LobbyShowcase.lua:356, 384, 399, 411; Showroom.lua:638-653 | no-op / false / no-op |
| `cameraInside(model) -> bool` | st.camInside from CABIN_BOX at the last animate | CosmeticFxController.lua:728, 1248; ExhaustFxController.lua:1220; TalkController.lua:1582 | false |
| `yoke(model) -> (CFrame?, number)` | st.yokeFrame, st.yokeAngle | DriverPoseController.lua:269 | nil, 0 (plain hidden pose, :313-317) |
| `setInteriorView(model, on)` | glass "see" look, roof | CarVisualController.lua:636, 706; ItemVisual.lua:201; CineDirector.lua:1342-1344; DropFilmProps.lua:1730; TalkController.lua:1122, 1583; Showroom.lua:423, 510 | no-op |
| `animate(model, dt, info)` | glass / roof by camera, galaxy drift, lamps, doors, glass swap, wing, steer + wheels unless info.skipWheels, yoke, jets (VisualsV2.lua:3485-3533; info fields `Shared/Visuals.lua:3083-3087`) | CarVisualController.lua:906; DoorLoop.lua:93, 99; ItemPreview.lua:180; CineDirector.lua:792; DropFilmProps.lua:1066, 1734; Cinematic.lua:1687, 2882; LobbyShowcase.lua:400; Showroom.lua:699, 701 | updateLamps(st, info); advanceGalaxy; unless skipWheels: each wheel's spin += speed x dt / its radius, front knuckles steer by info.steer x 0.3 rad eased x10/s (`Shared/Visuals.lua:87, 3104-3119`) |
| `driftGalaxy(model)` | advanceGalaxy on st.galaxy; an unowned copy: every Texture "Galaxy" found once (`Shared/Visuals.lua:2590-2620`) | Showroom.lua:704; LobbyShowcase.lua:527; ItemVisual.lua:1309 (copies) | advanceGalaxy(st.galaxy, st.root) |
| `ensureMesh / ensureCabin / ensureWheels(body) -> bool` | V2's downloads done? | CarVisualController.lua:780-781, 798 | true |
| `prefetch(body)` / `ready(body) -> bool` | V2 starts / reports its downloads (VisualsV2.lua:3591-3607) | Garage.lua:341-344, 355-359 (bodyReady :1114-1130, 1893-1897, 2030-2036) | prefetch = ContentProvider:PreloadAsync(template) in a thread; ready = true |
| `paintSurface()` (not routed) | Paint-group triangles (VisualsV2.lua:2919-2927) | PaintStars.lua:131-132 | none in v1 (PaintStars must then find no spots) |

Helpers a kit builder wants, all top-level LOCALS of `Shared/Visuals.lua` today (not reachable): resolveColor :158, paintAccent :178, paintGalaxy :195, weld :211,
newBuilder / Builder :223-297, setGalaxy :2491-2515, advanceGalaxy :2522-2546, LAMP :1027-1040, HEADLIGHT :1041, lampFace :1045-1061, lampSpot :1064-1070,
updateLamps :2916-2950 (with the live ClockTime counter lampClock :2906-2909: lamps on at night = ClockTime < 6.4 or > 17.7, :2942), PLATE_VIP :2689,
startPlateShine :2698, plateFace :2721, COLORS :52, GALAXY :98-132 (event paints folded in :128-132). Reachable today: `Visuals.galaxyTexture(key)` :2557,
`Visuals.place` :2666, `Shared/GalaxyTiles` use / track / preload (`Shared/GalaxyTiles.lua:21-25`), `CosmeticTiers.kitFor`. Not needed: buildJets / tintJets
(A-Chassis cars draw FLY / BOOST with ExhaustFx). Cheapest share with no behaviour change: one table of references added inside the dispatcher's do-block,
`Visuals.Kit = { resolveColor = resolveColor, ... }` (a table constructor adds no local; the chunk is near Luau's 200-local limit: `Shared/Visuals.lua:117,
1567-1568, 3447`). updateLamps then works unchanged on a kit `st` built with the same `st.lamps` shape (it reads st.lamps and keeps st.braking / reversing / night /
nightCheck / lampClock: `Shared/Visuals.lua:2916-2950`).

## 3. Consumers that special-case the body or assume the Roadster's shape

| File | Today (Roadster vs V2) | A third body id gets | Change |
|---|---|---|---|
| `Shared/Visuals.lua:3478-3524` | `== "V2"` -> VisualsV2, else the Roadster | the Roadster (harmless, wrong car) | route by a body registry (8.4) |
| `Client/Controllers/CarVisualController.lua` | Body in LOOK_KEYS (:136) -> createRoadster (:194-200, 558); rebuild on Body change (:639-645); V2 wing by speed (:98, 898-901, 907); per-body mesh checks (:776, 798) | generic, but the arch clamp (:931-934), spin radius (:945), nameplate 3.6 + 0.8 x scale over the chassis (:974) are Roadster numbers | knuckle attrs `ArchMax`, `SpinScale` (1.5) |
| `Shared/CosmeticTiers.lua:43-80` | kitOf(RoadsterGeometry) / kitOf(RoadsterGeometryV2) | the Roadster kit: strips at x +-3.12 y 0.37 and a 4.6 nose / 4.8 tail strip (:50-56), outline halfX 3.42 (:59), trail at x +-WX z ZR + 0.55 (:61) | kitOf numbers as parameters (today's as defaults), kitFor from the row |
| `Client/Controllers/CosmeticFxController.lua` | kit via kitFor (:65-67, 679-680, 859); V2 wing reflectance (:1122) | Roadster kit; side lights at x +-3.95 for every car (:79-83, 669-678) | side light X from the kit outline (optional) |
| `Client/Controllers/ExhaustFxController.lua` | anchors by name (:140-166), FLY from nozzleOffsets (:933), rebuild when the visual changes (:1186-1189) | FLY = nothing without an owner ({}); side jets at CarFeelConfig.Fly.Side x +-3.7 y 1.9 z -4.3 (`Shared/CarFeelConfig.lua:382`; :940-967), off the side of a narrow body; a random pop anchor `NextInteger(1, #flames)` (:1075) would error with no anchors, but pops are off (header :12-16) | row `sideJets` (false = none) |
| `Client/Controllers/AirFlowFxController.lua:196-204, 222` | V2 only | nothing (harmless) | - |
| `Shared/DriverPose.lua:34-37, 205-207, 272-273` + `Client/Controllers/DriverPoseController.lua` | one Roadster seat / cabin / yoke; seated bodies hidden unless the camera is inside that car's cabin box (:72-82, 357-373) | every open vehicle (bike, jet ski) shows NO rider in third person; first-person arms only with a yoke (:267-293) | none in v1 (open question) |
| `Client/Controllers/CameraController.lua` | chase DIST 12.5 (+3.5 at speed), HEIGHT 2.4, FOCUS_UP 2.35 for every car (:56-59); FP eye (-1.3, 3.45, 1.05), passenger (1.3, ...) (:73-75, 380-382) | first person floats 1.3 left of a bike's centre line | eye from the row |
| `Client/UI/DoorLoop.lua:84-140` | captures DoorHinge turns | nil without DoorHinge (:117-119); callers keep nil (ItemVisual.lua:173-178) | - |
| `Client/UI/ItemVisual.lua:139-143` | carKey "V2" or "Roadster" + wing state | a kit car and the Roadster share the master cached under "Roadster|..." (:159-161, 187): whichever was built first shows for both | key by `attrs.Body or "Roadster"` |
| `Client/UI/ItemPreview.lua:232-252` | bodyCar key "V2" or "Roadster" | the Roadster on the kit's UPGRADES card | key = body |
| `Client/UI/Garage.lua` | UPGRADES: a card per Body row (:1685-1699), TOP / 0-60 bars from Config.stats with that body (:84, 1597-1618, 2040-2056); V2 prefetch (:355-359) | generic; the 13 cards scroll (PC 3-column grid :719-745, layoutItems :1761-1763; phones one sideways row :700-717); `ownedOnly` rows NOT hidden (:1688 vs :1796-1798) | filter ownedOnly in the Body loop |
| `Shared/Showroom.lua:470-513`, `Shared/LobbyShowcase.lua:403-416` | rebuild and cache by `look.Body or "Roadster"` | generic; fixed camera views sized for a 16-stud car (Showroom.lua:382-401) | - |
| `Client/UI/CardArt.lua:65, 89, 217-258` | BODIES = { Roadster, V2 } -> image | has() false -> Garage draws the ItemPreview 3D car (Garage.lua:1309-1314), flat cards a car icon (:1315-1317, ShopCrates.lua:374-384) | art id from the row |
| `Shared/PaintStars.lua:113-129, 211, 305` | stars on the Roadster's or V2's paint triangles | the Roadster's 60 spots floating round the kit car (step only skips when there are none, :326-329) | unknown body -> no spots |
| `Shared/GalaxyTiles.lua` | body-independent | - | - |
| `Shared/EventCosmetics.lua:164-169` | fixed event wings per "Roadster" / "V2" (Roadster's numbers otherwise), reached only via WING.fixed (`Shared/Visuals.lua:1569-1587`) | never reached by a kit | - |
| `Client/Controllers/TrafficController.lua` | throw x sqrt(row stat.throw) (:976-981); my hit box PlayerHalfWidth 3.5 / PlayerHalfLength 7.3 for every body (:967, 1002-1005; `Shared/ChaseConfig.lua:1457-1458`) | Roadster box | box from the row |
| `Server/Services/TrafficService.lua:321` | near-miss gap with PlayerHalfWidth | Roadster width | row (optional) |
| `Client/Controllers/PoliceController.lua:212-214` | my box for cop rams / blocks ME_HALF (3.6, 7.6), BODY_REACH 3.5 (used :307, 381, 394, 448, 477, 522) | Roadster box | box from the row |
| `Server/Services/PoliceService.lua:1061-1087` | full-BOOST ram = speed >= 0.95 x TopSpeed (`Shared/ChaseConfig.lua:1089`), crash-through >= BlockBelow 80 (:1107), NoRamThrough on 4 / 5 stars | generic (a higher TopSpeed raises the full-BOOST bar) | - |
| `Client/Controllers/PedHitController.lua:64-77, 308-316` | the car model's bounding box, cached per car model | generic; stale after a body swap on the same car model | - |
| `Server/Services/CharacterService.lua:140-150` | exit / officer door spots at (-6, 0, 0.5), (6, 0, 0.5), (0, 0, +-11) | fine up to ~11 wide / ~21 long | - |
| `Client/Controllers/TireFxController.lua:43-60` | marks, smoke, screech on every A-Chassis car | a hover body leaves tyre marks from its invisible wheels | skip hover rows |
| `Client/Controllers/CockpitScreenController.lua:1207-1227` | screen / mirrors by part name | none on a kit (fine) | - |
| `Client/Controllers/DriveController.lua:625-632` | re-tunes only when TopSpeed or GripScale change | a body that changes only Accel keeps the old torque until the car respawns | add Accel / Body to the test |
| Films: `CineDirector.lua:371-395`, `Cinematic.lua:1214, 1320-1324`, `AdminRunBar.lua:298-311`, `LobbyShowcase.lua:339, 366`; `DropFilmProps.lua:1051` = Roadster | build the player's car in their look (Body included; yoke lookup guarded :389-395) | the kit car stars in the Admin Abuse film, the intro / menu chase and the results card; cabin close-ups show an empty seat | - |
| Not car bodies: `Shared/BankHeist.lua:43` (the player's post), `Shared/Missions/Cast.lua:33` and `Shared/IntroCast.lua:184` (R6 body parts), `Client/UI/UIKit.lua:403` (the crown), `Client/Controllers/PedController.lua:260`, `Client/UI/Minimap.lua:113`, `PanelHost.lua:355`, `RacesPanel.lua:134` (frames named Body) | - | - | - |

## 4. The physical car

- Built on the server by `Shared/AChassis/Build.lua:305-437` from `Tune.Rig` only: Chassis collider 7.0 x 1.9 x 15.4 + Cabin 4.6 x 1.2 x 7.0 at (0, 1.55, 0.3)
  (`Tune.lua:35-36`; Build :311, 322); four cylinder wheels FL FR RL RR at x +-3.2, z -4.8 / 5.0, radius 1.3, width 0.9, 1.3 - 1.85 = -0.55 under the chassis
  (Build :135-148, 331-336), in group CarWheels that touches only the world (:42-61, 425-430); swing-arm springs F 30 / R 32, damping 7.2 / 8, length 1, stops
  9 / 11 degrees (Tune :46, 72-88); mass 1700 x 1/21.952 = 77.4 (Tune :62, Units.lua:6), 48 % front, CG 0.35 under the chassis centre (Tune :63-65, Build
  :343-357); the car feels gravity 90, not 196.2 (Tune :67, Build :359-374); RideHeight attribute = ChassisY 1.85 (Build :434). Seats are VehicleService's
  (DriverSeat (-1.3, -1.25, 0.6), PassengerSeat (1.3, ...), `Server/Services/VehicleService.lua:553-587`).
- VehicleService:spawn builds with no tune (defaults) at `lifted(at, RIDE)`, RIDE = Tune.Rig.ChassisY (`VehicleService.lua:65, 590-592, 699`); applyLook only
  sets attributes: looks (incl. Body) and TopSpeed / Accel / GripScale / BoostSeconds / FlySeconds / JetRecharge (:645-674). Equips anywhere (incl. mid-chase,
  `Server/Services/GarageService.lua:5-9`) reach it through DataService:push (`Server/Services/DataService.lua:463-466`). Spawn guard box FOOT 8 x 5 x 17
  (VehicleService.lua:269). Nothing on the server reads Body.
- The owner client drives it: DriveController.attach -> Tune.forCar(model) -> Drive.new / Arcade.new (`Client/Controllers/DriveController.lua:562-591`); every
  helper reads `tune.Rig`: Drive (Collider.Z, `Shared/AChassis/Drive.lua:458`), Arcade (WheelRadius / ChassisY: `Arcade.lua:631, 705, 901, 1116`), Ledge
  (:116, 137, 232, 288, 348), WallRide (:187, 200, 325, 434, 828-829). Flying, BOOST (force M x 70 to TopSpeed x 1.35: `Arcade.lua:1062-1071`,
  `Shared/DriveConfig.lua:167-172`) and the Steady hold (`DriveConfig.lua:670`) are mass-based, not size-based.
- Per-body physics plugs in at exactly these points: (1) `Tune.forCar(model, body?)` sets `t.Rig` from the body's row (Tune.lua:236-262; forCar is a shallow
  clone, so Rig is a shared table today); (2) `VehicleService:spawn` passes `{ tune = Tune.forCar(nil, body) }` to Build.create and lifts by that rig's ChassisY
  (:699, 590-592), with per-body SEATS (:553-558) and FOOT (:269); (3) applyLook respawns the car in place when the new body's rig differs (:645-674), because
  DriveController only re-tunes on TopSpeed / GripScale (:625-632) and a new model re-attaches with a fresh tune (:562-591).
- A hover body without wheels needs no physics change: the four physics wheels are already invisible (Build :93-113 Transparency 1); its visual simply has no
  knuckles. It still drives like a car on the road and cannot ride water (the sanity loop puts a car in the sea back on the road: VehicleService.lua:20-23).
- A real two-wheel rig is not possible today: Drive accepts "F" / "R" wheels (`Drive.lua:230`) but Build always makes four (:331-336), DriveController.applyFriction
  loops FL..RR (:552), CarVisualController maps FL / FR / RL / RR (:615), and nothing would hold a two-wheeler upright (Steady torque 12000 is deliberately
  weak, DriveConfig.lua:670). A narrower track also lowers the roll limit (about 90 x halfTrack / 1.5 studs/s^2 sideways). v1: four physics wheels, two drawn.

## 5. Traction (the V2: "faster accelerating cars")

- Drive force: launch acceleration = Accel attribute x LaunchGain 1.84 (`Shared/CarFeelConfig.lua:47`; `Tune.lua:249-251`), full torque up to 0.24 x 1.02 of top
  speed, then constant power (`CarFeelConfig.lua:48-49`; Tune :142-143, 247; Drive :726-728); AWD 70 % rear (`Drive.lua:750`, Tune :167-168). BOOST adds 70 along the
  nose regardless of the tyres (above).
- Grip: Roblox friction of the wheel (F 1.6, R 1.5, FrictionWeight 3: `Tune.lua:218-220`) against the road (Concrete with the "DP Road Wet" variant,
  `build\map\roads.lua:90-91`; Concrete's default friction 0.7, weight 1 is Roblox's, not set in code): mu = (3f + 0.7) / 4 = 1.375 front / 1.30 rear stock. Each
  frame the owner rewrites the wheels' friction = tyre friction x the surface's Grip x spikes, CLAMPED to 0..2, weight TireFrictionWeight (`Drive.lua:853-859`;
  `DriveController.lua:547-560`). Normal force = mass x 90 plus speed downforce 0.0016 v^2 up to 63 (`DriveConfig.lua:660`, `Arcade.lua:1153-1156`; 0 at launch).
- TCS: power is cut once a wheel slips more than 16 km/h (~15.9 studs/s) and to 12 % past 28 km/h (`Tune.lua:175-178`, `Drive.lua:776-781`). Roblox friction has one
  coefficient, so a spinning tyre still pushes at mu x N: the car accelerates at the cap and the rest of the torque is wheelspin (and lost side grip: power slides).
- Today (cap ~ mu x 90; stock mu ~1.33 -> ~120; max f 2 -> mu 1.675 -> ~150): stock Roadster asks 38 x 1.84 = 70 (under the cap); maxed Roadster + Aurora asks
  63 x 1.84 = 116 (under it with any Handling); stock V2 asks 95 x 1.84 = 175 and gets ~120 (69 %) until 175 x 33.2 / v = 120, v ~48 studs/s (43 MPH); maxed
  V2 + Aurora (157.5, top 216) asks 290 and gets ~150-172 (52-59 %) until ~90 studs/s (81 MPH). So the V2's 2.5 x pays off only above ~50-90 studs/s. The
  garage's 0-60 is nominal: 60 / (accel x 0.9) s (`Client/UI/Garage.lua:486-487`).
- Wings / Handling: Config.stats grip = 1 + Handling x 0.08 + the wing's stat.grip 0.06-0.14 (`Shared/Config.lua:114-117, 445`) -> car attribute GripScale
  (VehicleService.lua:670) -> Tune.forCar: friction x (1 + (grip - 1) x 0.6) and SteerDecay x (1 + (grip - 1) x 0.5) (`Tune.lua:241, 255-259`). No downforce
  anywhere comes from a wing (Config's "wings add downforce (grip)" comment, `Config.lua:103`, means friction). Handling 5 + Sport Wing (1.54) already reaches
  the 2.0 clamp (front at grip 1.42, rear 1.44).
- Where a per-body number plugs in: (a) `stat.grip` on the Body row, added in Config.stats (`Config.lua:445`: `+ (bs.grip or 0)`): data + one line; helps only up to
  the clamp (stock V2 +0.45 -> mu ~1.67 -> cap ~150). (b) `stat.traction` -> Config.stats field -> car attribute Traction (VehicleService.lua:667-673) ->
  Tune.forCar `TireFrictionWeight = 3 x traction` (Tune :220) and DriveController's re-tune test (:627). With f = 2: weight 10 -> mu 1.88, 21 -> 1.94, 100 -> 1.99. A
  stock V2 needs mu 175 / 90 = 1.94: f 2 (grip +0.45) and weight ~21 delivers its whole launch. (c) Nothing below ~290 is reachable by friction (1.99 x 90 = 179):
  the maxed V2's full launch needs an arcade launch force in Arcade.step's force sum (the BOOST pattern, `Arcade.lua:1062-1071`), which changes the feel.
  More friction is also more cornering grip: lateral ~175 against a roll limit ~90 x 3.2 / 1.5 = 192 (CG `Tune.lua:34, 65`): a play test decides.

## 6. Getting and owning a body

- Today: Roadster `default = true`; V2 `crate = true` with rarity Exotic (`Config.lua:99-102`), rolled in Street 0.05 % / Pro 0.75 % (uniform within the rarity:
  `ProgressConfig.lua:151-152, 1047-1066`) and Premium 1 % (per item: :161-163). Other rows: `cost` = cash (GarageService.lua:93-99), `robux` = a Products key
  (ShopService.lua:387-403), `pass` = a Passes key (ShopService.lua:465-549), `event` / `ownedOnly` = grant only, hidden from non-owners (`Config.lua:366-371`).
- (a) Cash body: one Config.Cosmetics.Body row with `cost = N` (and its rarity). No code: GarageService.buy spends and owns it (:84-103), the Garage detail shows the
  BUY button (Garage.lua:2084-2101), DataService keeps any catalog id (DataService.lua:300-326).
- (b) Body by a new 1,250 R$ pass: the pass made on Roblox; `ProgressConfig.Passes.<Key> = { id, robux = 1250, name, icon }` (:567-583; `robux` is only a
  reference, the UI reads the live price); `<Key>` in `ProgressConfig.PassOrder` (:584): RobuxPrices fetches only those (RobuxPrices.lua:120-122) and the ROBUX tab
  lists them unless `hidden = true` (Garage.lua:2311-2313); the Body row `pass = "<Key>"`, no cost / crate; a new rarity also needs `ProgressConfig.Rarities` +
  `Rarity` rows (:94-120). No code: ShopService grants on purchase and on join (:506-524, 528-549), the detail shows the pass button (Garage.lua:2125-2139,
  promptPass :137-144), equip is the normal Equip (GarageService.lua:112-116). Give the pass an `icon`: PurchaseScreen uses it, else a lower-cased slot icon
  "body" that ShopIcons lacks -> the cash icon (`Client/UI/PurchaseScreen.lua:226-237, 277`).
- Never `crate = true` on a new body unless meant: it joins its rarity's pool in Street / Pro and splits that pool's odds (ProgressConfig.lua:1047-1062).
- UPGRADES lists every Body row in Config order, any number (scrolls: the Garage row of section 3); add the ownedOnly filter before a hidden test row is used.

## 7. Police difficulty vs the car

- What the chase reads of the car: profile levels and the equipped engine's stat.top -> carShare (`Server/Services/ChaseService.lua:399-411`;
  `ChaseConfig.lua:673-678`) -> Ease (cops slower / lazier by Max 0.08 / 0.15 / 0.12 / 0.12: :208, 305, 402, 442; eased :694-726) and the weak-car arrest
  (:319, 446-488); levels -> StockSteps / NoPass / AirPass (:499-567); owned levels / engines -> the 4 / 5-star locks (:582-624: EXTREME = own Hyper or Aurora or all
  tracks 3, :359; INSANE = all but 1 level, :411); the car's TopSpeed -> driving income (ChaseService.lua:949) and the full-BOOST ram bar (PoliceService.lua:1061);
  hit boxes (3). Config.stats' `kw` (:444) is read by nothing.
- Cops are absolute: top speed NORMAL 90-106, HARD 118-134, EXTREME 138-160, INSANE 158-178 (`ChaseConfig.lua:170, 276, 368, 420`), x (1 + ramp) up to +20 / 30 / 45
  / 60 % (:221, 320, 377, 429), x CatchUpBoost 1.12 / 1.35 / 1.5 / 1.55 when far (:181, 282, 374, 426); a cop left Far behind for After s is teleported to 80-380 studs
  of you (Recycle.Land :220, 283, 375, 427); helicopters top 104 / 118 / 135 / 150 by stars (`Shared/HeliConfig.lua:26-29`), "following" within 320 studs (:57), and
  with none following the teleports come half as often (CLAUDE.md, PoliceService recycleOf).
- Aurora = Hyper + 31.1 studs/s, accel +10 (`Config.lua:92`): a maxed Roadster with it does 191 studs/s / accel 63; V2 x 1.13 / 2.5 -> 216 / 157.5.
- So "easier in vehicle X than with Aurora": (1) topMul / accelMul on its row (data; out-runs cops and helicopters longer, leaves the pull-over speed sooner after a
  hit: PullOver.StopSpeed 10 / 18 / 30 / 30 :206, 298, 385, 433); (2) narrower hit boxes (row -> TrafficController :967, PoliceController :213, later the
  collider); (3) optionally a body ease added at chase start (`ChaseService.lua:496-499`: `st.ease = CC.ease(...) + (row stat.ease or 0)`); note a higher TopSpeed
  raises the full-BOOST ram bar (0.95 x top). Teleports and the ramp cap how much pure speed helps.

## 8. Proposed design (smallest that makes "a new car = a data row + a model")

### 8.1 Modules
- NEW `Shared/BodyKits.lua` (leaf data module, no requires; server + client): `BodyKits.Rows[id]` build rows + `get(id)` (nil / unknown -> the Roadster row),
  `hit(id) -> halfW, halfL` (defaults 3.5 / 7.3), `eye(id, passenger)`.
- NEW `Shared/KitCar.lua` (client): the generic builder; API = VisualsV2's public set (owns, createRoadster, the 14 routed functions, ensureMesh / ensureCabin /
  ensureWheels / prefetch / ready); requires Visuals for `Visuals.Kit` helpers (no cycle: Visuals requires KitCar lazily at the first kit build).
- `Config.Cosmetics.Body` keeps the SHOP row (server needs it); BodyKits holds the BUILD row; both keyed by the same id.

### 8.2 Shop row (`Config.Cosmetics.Body`)
`id` string; `name`; `color` {r,g,b}; `rarity` (a ProgressConfig.Rarity key); one of `default` / `cost` (cash) / `robux` (Products key) / `pass` (Passes key) /
`crate` / `event` / `ownedOnly`; `desc` (garage text, Garage.lua:1544); `card` (art id, new, read by CardArt); `stat = { topMul, accelMul, throw }` (today) and new
optional `grip` (+GripScale), `traction` (x TireFrictionWeight), `ease` (+chase ease).

### 8.3 Build row (`BodyKits.Rows[id]`)
| Field | Type | Meaning |
|---|---|---|
| `module` | "Visuals" / "VisualsV2" / "KitCar" | who builds it (Roadster = "Visuals", V2 = "VisualsV2") |
| `template` | string | child of RoadsterAssets.Bodies |
| `size` | Vector3 (W, H, L) | the visual's box: attributes, glow and nameplate defaults |
| `wheels` | { { corner "FL".."RR", at Vector3 axle centre, radius number, steer bool } } | 0 (hover), 2 (FL + RL at x -0.01), or 4; KitCar finds the hub by the template's KitWheel |
| `hover` | bool | no wheels drawn; TireFx off |
| `arch` | number / false | highest visual axle y (knuckle ArchMax); false = no clamp; nil = the Roadster's |
| `jets` | { Vector3 } | FLY nozzle exits, order FL FR RL RR |
| `thrusters` | { Vector3 } | BOOST outlets; KitCar makes `Thruster<i>` + `Exhaust<i>` attachments with X = +Z (out the back) |
| `sideJets` | Vector3 / false | the right side jet (left mirrored); nil = CarFeelConfig.Fly.Side |
| `lamps` | { head = {CFrame}, tail = {{cf, size}}, reverse = {{cf, size}} } | SpotLight mounts (-Z out) and lens slabs (+X out) for updateLamps |
| `plate` | { cf CFrame, size Vector2 } / nil | LicensePlate slab, +X out of its face |
| `eye`, `eyePassenger` | Vector3 | first-person eyes in the visual frame |
| `hit` | { halfW, halfL } | traffic + police hit boxes |
| `glow` | { halfX, front, back, corner, sillX, sillY, noseW, tailW, sideZ0, sideZ1, trailX, trailZ } or `geometry` (module name, V2) | underglow / trail kit |
| `stars` | { visuals, geometry } / false | PaintStars source (Roadster and V2 only) |
| `nameY`, `camera` | number, { dist, height } | optional nameplate height / chase camera |
| `detailBelow` | number | parts smaller than this get Detail (LOD) |
| `seat`, `rig` | tables | phase 2 only (VehicleService SEATS, Tune.Rig overrides) |

### 8.4 Dispatcher (inside the existing do-block of `Shared/Visuals.lua`, fields of D only)
```lua
D.kits = require(script.Parent:WaitForChild("BodyKits"))
D.mods = {} -- module name -> table | false
function D.modOf(body, load) -- nil = this module builds it
	local name = D.kits.get(body).module
	if name == nil or name == "Visuals" then return nil end
	if D.mods[name] == nil and load then
		local ok, m = pcall(function() return require(script.Parent:WaitForChild(name, 10)) end)
		D.mods[name] = if ok and type(m) == "table" then m else false
		if not ok then warn("[Visuals] body module", name, m) end
	end
	return D.mods[name] or nil
end
-- routed: for _, m in D.mods do if m and m.owns(model) then return m[fn](model, ...) end end; return D.own[fn](model, ...)
-- createRoadster / prefetch: D.modOf(body, true); ensure* / ready: D.modOf(body, false) (today's "V2 only if loaded" rule)
```

### 8.5 Edits, in order (the game works after each; check each by compiling + an edit-mode build of Roadster / V2 / kit in a spare Studio)
1. NEW BodyKits with Roadster + V2 rows only. Visuals dispatcher as 8.4 + `Visuals.Kit` exports (2). Check: Roadster and V2 build exactly as before.
2. Consumers keyed by id, still no third row: ItemPreview.bodyCar key (:234); ItemVisual.carKey (:142); PaintStars bodyKey / spots / topOf from the row
   (:113-129, 211); CosmeticTiers kitOf parameters + kitFor from the row (:43-80); CardArt has / draw read `item.card` first (:225-228, 255-257); Garage Body
   loop skips not-owned ownedOnly rows (:1688).
3. Wheel and camera fixes: CarVisualController pairing reads knuckle `ArchMax` / `SpinScale` (:610-626) and uses them at :931-934 / :945; CameraController eye from
   BodyKits (:380-382); TireFxController skips hover rows (:44-52); TrafficController box (:967); PoliceController ME_HALF per my car's body (:213); ExhaustFx side
   jets from the row (:940-967); DriveController re-tune also on Accel / Body (:627).
4. NEW KitCar + one template in RoadsterAssets.Bodies + its BodyKits row + a Config row with `ownedOnly = true` (hidden), granted in Studio.
5. Sell it: Config row `cost` or `pass` (+ ProgressConfig.Passes / PassOrder, rarity rows), card art. The other seven = steps 4-5 only.
6. Optional: Config.stats grip / traction (:445) + VehicleService Traction attribute (:667-673) + Tune.forCar weight (:220-259); ChaseService body ease (:496-499);
   phase 2 physics (4: Tune.forCar per body, spawn rig, respawn on change, SEATS, DriverPose / DriverPoseController for visible riders).

### 8.6 What a kit car gets in v1
- YES: driving / flying / wall ride / BOOST (the shared rig); FLY + flip jets (nozzleOffsets -> ExhaustFx); BOOST flames + smoke (Thruster attachments); underglow and
  trail (kitFor from the row); lamps on brake / reverse / the day-night clock (updateLamps); one paint colour incl. galaxy paints (setGalaxy / advanceGalaxy, GalaxyTiles);
  window tint (CosmeticFx glass); spinning + steering wheels (1.5); plate + VIP plate; garage / showroom / shop / crate cards; stats; hit boxes; a first-person eye.
- NO, and what happens instead (no errors: each is the no-op its function already returns for an unowned model): opening doors (setDoors no-op, DoorState ignored,
  DoorLoop nil); cockpit / arms (yoke nil -> plain hidden pose, eye from the row; the saved "First" setting still works); wings (setWing no-op, wingOn false, Wing "None",
  no event wing); rim swaps (no rim names -> CosmeticFx paints nothing); cabin colour (unless KitRole Interior); paint stars (no spots); the V2 air flow; cockpit screen /
  mirrors; per-body physics; a visible rider on open vehicles (DriverPoseController hides it). The WING / RIMS / DOORS / CABIN tabs still equip (no visible change).

## 9. Risks and unknowns
- Luau limits: `Shared/Visuals.lua` is near 200 locals (:117, 1567-1568, 3447): no new top-level locals there, everything new in BodyKits / KitCar or fields of D.
  VisualsV2 untouched.
- Templates in ReplicatedStorage replicate at join (all eight to every client) and their mesh content downloads on first view (pop-in; prefetch with PreloadAsync).
  KitCar must WaitForChild the folder with a timeout and fall back to the Roadster (PoliceCar's pattern, `Shared/PoliceCar.lua:102-106, 122-124`). Tags on templates
  are picked up by global scans (1.4). New ModuleScripts must be created in Studio by the port tools (PORT_V2.md:10-12 shows the V2's three).
- Other creators' meshes: whether they load on a live server is not checked by code (CLAUDE.md notes the same for the skate park); the Blender jet ski mesh is an upload
  to the owning group (memory rules: one upload, stop on any anomaly).
- Physics stays the Roadster's in v1: a bike or jet ski hits poles and kerbs with invisible wheels 6.4 apart, uses the Roadster's collider for cops, cannot ride water.
- DriveController re-tune (:625-632) and PedHitController's cached box (:64-77) do not follow a mid-drive body swap on the same car model.
- The rider question, the V2 traction method (friction weight = more cornering grip near the roll limit, vs an arcade launch force), a body chase ease and hiding the
  WING / DOORS / RIMS / CABIN tabs are the user's decisions.
- Play test only: traction feel, hover look, wheels lining up with the physics wheels, first-person eye heights, hit-box fairness, the films with a kit car, phone
  frame rate with ~150-400-part templates (the V2 is 435 instances: PORT_V2.md:45).
