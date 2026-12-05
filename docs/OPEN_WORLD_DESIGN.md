# Roadster Escape: open world (design and contracts)

Every agent works from this file. The coordinator (main session) owns it; ask the coordinator for contract changes instead of inventing one-sided ones.

## What the user asked for (2026-10-19)
- "this game is kind of boring, make it an open world instead."
- Chosen: **escape the police** (wanted level, lose the cops to bank cash); **full driving** (gas, brake/reverse, steer; rockets = boost jump, Q = air roll); **desert city + stunt park** map (compact city, highways/ring road, desert with ramps, a 360 loop, wall-ride tunnel, half-pipes); **map built and saved in the place**.
- "other players should be able to be in map too": multiplayer, everyone in one shared map.
- "give extra cash for stunts, running from police, avoiding traffic": rewards for stunts, chase time and near misses.
- "a lot of cars also aren't rendered with color": traffic must show real colours.
- "make traffic more frequent and add cooler things to avoid cops."
- "left to right swivel and player can switch from 3rd to 1st person": free-look camera plus a 1st/3rd person toggle.
- "add a radio too."
- "look at the 2 person driving game, it's a different game": reuse its systems. "this UI should be styled like it is now since it's a Tesla Roadster": keep the current charcoal, silver, red and cyan Roadster UI style.
- Car design decisions from the previous phase still hold (see `CLAUDE.md`, "User design decisions").

## Reference game to port from (READ ONLY)
Studio instance **`instance:828-iz2`**, "Simple map, driving system , 2 player driving game.rbxl". It is the user's own older game; **never modify it** (read sources with execute_luau returning `.Source`, export pieces with `export_rbxm`). It has a proven, conventions-style driving stack:
- `ReplicatedStorage.Shared.CarPhysics`: arcade raycast car (4 probes, VectorForce ride height, LinearVelocity drive, AlignOrientation to ground), shared between the owning client (DriveController) and server AI (AiCarService).
- `ReplicatedStorage.Shared.RoadNetwork`: roads as data (nodes/edges); the map builder, GPS and AI all read it.
- `ServerScriptService.Services.CarService` (spawns cars, network ownership), `AiCarService` (server-driven AI cars on the road autopilot), `RadioService` (server-played station radio in the car, licensed Creator Store songs in `Shared.Config.Radio`).
- Client `Controllers.DriveController`, `CameraController` (first-person driver view with free look: right mouse drag, finger drag, right stick), `CarVisualController`, `EngineSoundController`, `GpsController`, `MusicController`; UI `DriveHud` (touch pedals and steering), `RadioPanel`, `UIKit`.
- `workspace.Town` (about 5,300 parts, about 2,100 x 1,900 studs) and its `RoadNetwork`.
- Net/NetDefs/Bootstrap are already ported into this project.

## Project layout and sync
```
src/Shared/*.lua            -> ReplicatedStorage.Shared.<name>             (ModuleScript)
src/Server/Services/*.lua   -> ServerScriptService.Services.<name>         (ModuleScript)
src/Server/Lib/*.lua        -> ServerScriptService.Lib.<name>
src/Client/Controllers/*.lua-> StarterPlayer.StarterPlayerScripts.Controllers.<name>
src/Client/UI/*.lua         -> StarterPlayer.StarterPlayerScripts.UI.<name>
src/Server/Bootstrap.lua    -> ServerScriptService.Bootstrap (Script)
src/Client/Bootstrap.lua    -> StarterPlayer.StarterPlayerScripts.Bootstrap (LocalScript)
```
Two Bootstraps load every module, call `:Init()` on all (own state and remote handlers only), then `:Start()` on all. Services and Controllers return a table and do nothing on require. Use `--!strict` in new modules. Remotes come only from `Shared/NetDefs` via `Shared/Net` (rate limit + type check); ask the coordinator to add one. Continuous per-player state replicates as **Player attributes**; one-shots go through the `Event` remote.

Tooling: `python -I build/tools/pack.py` writes `build/manifest.json`. `build/tools/push_paths.lua`, `verify.lua`, `compile_check.lua` and `close_tabs.lua` run in Studio via execute_luau and read the project over `http://127.0.0.1:58761/`. **Only the coordinator pushes scripts into Place1.** Agents with a lab Studio may push into their lab.

## Ownership
| Area | Files | Owner |
|---|---|---|
| Economy, catalog, upgrades, profile, saves, radio, bootstraps, Net | `Shared/Config.lua`, `Shared/NetDefs.lua`, `Shared/Net.lua`, `Server/Services/DataService.lua`, `Server/Services/GarageService.lua`, `Server/Services/RadioService.lua`, Bootstraps | coordinator |
| Car model and visuals | `Shared/Visuals.lua`, `Shared/RoadsterGeometry.lua` | car agent (done; ask the coordinator for changes) |
| Driving | `Shared/CarPhysics.lua`, `Shared/DriveConfig.lua`, `Server/Services/VehicleService.lua`, `Client/Controllers/DriveController.lua`, `CameraController.lua`, `CarVisualController.lua`, `EngineSoundController.lua` | drive agent |
| Map | `workspace.Map` in Place1, `Shared/RoadNetwork.lua`, `build/map/*.lua`, `assets/Map.rbxm` | map agent |
| Police, heat, traffic, stunts, rewards, gadgets | `Shared/ChaseConfig.lua`, `Shared/Traffic.lua`, `Server/Services/ChaseService.lua`, `PoliceService.lua`, `TrafficService.lua`, `StuntService.lua`, `Client/Controllers/TrafficController.lua`, `PoliceController.lua`, `GadgetController.lua`, `EffectsController.lua` | chase agent |
| HUD, menus, garage, radio panel, minimap, touch controls | `Client/UI/*.lua` (replaces `LegacyUI.lua`) | UI agent |
| Showroom (garage scene) and premiere cinematic | `Shared/Showroom.lua`, `Shared/Cinematic.lua` | world agent |
| App flow (title, garage, intro, driving) | `Client/Controllers/MenuController.lua` | coordinator |

## Contracts

### World layout
- `workspace.Map` (static, built in Place1, streamed):
  - Folders: `Roads`, `City`, `Desert`, `StuntPark`, `Venue`, `Props`
  - `Spawns`: parts tagged `PlayerSpawn`, and `PoliceSpawn` at police stations and highway on-ramps
  - `Hideouts`: zone parts tagged `Hideout`
  - `StuntGates`: one Folder per stunt with gate parts
  - `Escapes`: special escape features, see Chase
- `workspace.Cars`: server-created player cars and police cars. Traffic is client-local in `workspace.LocalTraffic`.
- Ground is around Y = 0. Road surfaces sit at `RoadNetwork.ROAD_TOP`.

### CollectionService tags (set by the map agent)
| Tag | Meaning |
|---|---|
| `Stick` | Surfaces the car sticks to (loop, wall-ride tunnel, half-pipe): gravity follows the surface normal. Police never use them. |
| `Hideout` | Zone parts (car wash, parking garage, underpass). Staying inside lowers heat fast. |
| `StuntGate` | Parts with attributes `Stunt` (string), `Order` (1..n), `Reward` (number), `Window` (seconds to complete). |
| `PlayerSpawn` / `PoliceSpawn` | Spawn points; the part's CFrame faces along the road. |
| `Ramp` | Optional; marks jump ramps for AI avoidance and the minimap. |
| `Breakable` | Props a car knocks over at speed: trees, lamp posts, power poles, benches (Models, tagged by `build/map/breakables.lua`) and the escapes' fences, crates, barrels, gate arms (single parts). Attributes `Kind`, `Base`, `HitRadius`, `CoreTop`, `Height`. PropService/PropController (Shared/PropConfig): server-synced fall, respawn after 60 s. |

### RoadNetwork (`Shared/RoadNetwork.lua`, map agent)
Same shape as the reference: `Nodes = {name = Vector3}` and `Edges = { {a, b, kind = "road"|"highway"|"dirt", lanes = 2|4|6, speed = studs/s} }`, plus `ROAD_TOP`, `LANE_WIDTH`, and helpers `nearestNode(pos)`, `path(fromNode, toNode)` (A*), `edgeFrame(edge, t, laneIndex)` (CFrame on lane), `neighbours(node)`. Nodes at least every 80 studs along curves. Pure data and maths only: no Instances.

### Player car (VehicleService, drive agent)
- Model `Roadster_<UserId>` in `workspace.Cars`. PrimaryPart `Chassis` (invisible collider about the size of the Roadster). Network owner = that player.
- Attributes:
  - `Owner` (UserId)
  - `Paint`, `BoostColor`, `Interior`, `Wing`: equipped ids, kept in sync by GarageService/DataService
  - `Boosting` (bool) and `Rolling` (bool), set by the server after validating `Boost`/`Roll` so every client shows the flames and roll
  - `SpikedUntil` (workspace:GetServerTimeNow() value)
- Every client builds the Roadster visuals for every car in `workspace.Cars` with `Visuals.createRoadster` and welds them to the chassis (CarVisualController), with LOD for far cars.
- Player characters stay hidden; a small nameplate floats over other players' cars.
- Player cars don't collide with each other (collision group), so nobody can grief.
- Controls:
  - Keyboard: W/S or Up/Down = gas/brake-reverse, A/D = steer, Space = rocket, Q = roll, E = EMP, F = oil, V = camera, R = radio, Backspace = reset
  - Gamepad: RT/LT = gas/brake, left stick = steer, A = rocket, X = roll, Y = EMP, B = oil, R3 or RB = camera, Select = reset
  - Touch: steering pad, gas/brake pedals, ROCKET, ROLL, EMP and OIL buttons
- Rockets (Space) launch the car up off the surface plus a forward boost for the flight time from `Config.stats` (rockets under the wheels fire down, as the car design says). Roll (Q) is a 360 barrel roll in the air. `Stick` surfaces keep the car glued so it can drive loops and walls.
- Camera: third-person chase by default; free look left/right (and a little up/down) with right mouse drag, right stick or finger drag on open screen, springing back behind the car when released; V toggles first-person cockpit (port the reference's first-person view). On Stick surfaces the camera rolls with the car.

### Police and heat (ChaseService/PoliceService, chase agent)
- Heat 0 (free roam) to 5. Chases start:
  - after the intro (heat 1)
  - when a patrol cop sees you speeding or you hit a cop
  - with the HUD's "HEAT" button
- Heat rises with chase time and with takedowns.
- Police are server-owned physics cars running `CarPhysics` with an AI input: the road-network path when far, direct pursuit and ramming when close. They cannot use `Stick` surfaces or ramps meant for stunts, so loops, walls and big jumps shake them.
- Police counts by heat 1-5: 2/3/4/5/6, with a global cap of 14 per server.
- Roadblocks (police cars across the road plus a spike strip) from heat 3. Spikes set `SpikedUntil`, which limits grip and top speed for 4 s.
- Busted: speed under 8 for 2.5 s with a cop within 16 studs. You keep 25% of the cash at risk.
- Escaped (cash at risk is banked with a heat bonus) by either:
  - no cop within 260 studs with line of sight for 10 s
  - staying in a `Hideout` for 4 s with no cop within 80 studs
- "Cooler things to avoid cops":
  - EMP (E): cops within 60 studs spin out and are disabled for 3 s, 25 s cooldown
  - Oil slick (F): dropped behind you; cops hitting it spin out, 20 s cooldown
  - Hideouts
  - Stunt routes cops can't follow
  - Jump ramps over canyons and rivers
  - Breakable fences into shortcuts
  - Car-wash and underpass hideouts
  - A drawbridge or jump gap on the ring road
  - Traffic the cops crash into
- Player attributes (server sets them at about 5 Hz): `Heat`, `ChaseTime`, `AtRisk` (unbanked cash), `EscapeMeter` 0-1, `BustedMeter` 0-1, `InHideout`, `EmpReadyAt`, `OilReadyAt` (workspace:GetServerTimeNow() values).
- `Event` payloads:
  - `{type="Escaped", cash, heat, time}`
  - `{type="Busted", lost, kept}`
  - `{type="HeatUp", heat}`
  - `{type="Stunt", name, cash}`
  - `{type="NearMiss", cash}`
  - `{type="Wrecked", cash}` (a cop disabled)
  - `{type="Spiked"}`
  - `{type="EmpHit", count}`
  - `{type="Spawned"}`

### Traffic (chase agent)
- Deterministic, so server and clients agree without replicating positions. `Shared/Traffic.lua` builds a plan from a seed and the RoadNetwork (routes, lane, speed, colour, model kind), and `Traffic.at(car, t) -> CFrame` gives any car's pose at server time `t` (`workspace:GetServerTimeNow()`).
- TrafficService sends the plan (`TrafficPlan`) and uses `Traffic.at` for near-miss rewards. TrafficController renders cars within about 700 studs from a pool of CarPack meshes, each wearing its stud-free greyscale atlas (`Shared/TrafficAtlases`) tinted with a paint from `ChaseConfig.Traffic.Paints` (a plan car's `set` indexes that list). The pack's own textures are lego-studded and never used. Police and roadblock cruisers come from `Visuals.createTraffic` (white Tesla Model 3, same atlas approach).
- Dense traffic: about 70-110 cars on the map, more on city streets and the ring road.
- Traffic parts are local. When the player hits one, the client applies a crash response (speed loss, spin) and the traffic car tumbles aside locally. Police also suffer traffic: the server reduces a cop's speed when `Traffic.at` overlaps it.

### Rewards (server only, never trusted from clients)
- Chase cash at risk: `$4/s x heat`.
- Near misses: passing within 1.5-5 studs of a traffic car (server maths) at 70+ studs/s, `$15 x max(1, heat)`.
- Stunts from gates/airtime: loop `$150`, wall-ride tunnel `$120`, half-pipe run `$80`, big air (airtime above 1.6 s, server raycast) `$40 + $25/s`, air roll while airborne `$10`. Rate-limited per stunt.
- Cop takedowns (EMP or oil spin-out, or crashed into traffic) `$60`.
- Escape bonus: at-risk cash x (1 + 0.25 x heat).
- Free roam (heat 0) pays stunts and near misses straight into cash at half rate.
- Leaderstats: Cash, Best Escape.

### Profile (DataService, coordinator)
`{cash, bestEscape, longestChase, tutorialDone, levels = {Boost, Speed, Handling}, equipped = {Paint, BoostColor, Interior, Wing}, owned = {...}, settings = {camera = "Third"|"First", radio = station, radioVolume, musicOn}}`, sent via the `Profile` remote. Session-locked saves with bounded retries (ported from the endless-runner server).

### Cross-module APIs
- **DataService (server, coordinator):**
  - `DataService:get(player) -> profile?`
  - `DataService:onReady(player, fn)`
  - `DataService:addCash(player, amount, reason)` (validated; the only way cash goes up)
  - `DataService:spendCash(player, amount) -> boolean`
  - `DataService:recordEscape(player, banked, chaseSeconds)` (updates bestEscape and longestChase)
  - `DataService:stats(player) -> Config.stats(levels)`
  - It fires `Profile` to the client after every change and keeps the car attributes Paint/BoostColor/Interior/Wing in sync through `VehicleService:applyLook(player)` when present.
- **VehicleService (server, drive agent):**
  - `VehicleService:spawn(player, cframe?) -> Model`
  - `VehicleService:despawn(player)`
  - `VehicleService:getCar(player) -> Model?`
  - `VehicleService:teleport(player, cframe)`
  - `VehicleService:applyLook(player)`
  - `VehicleService:setSpiked(player, seconds)`
  - `VehicleService:spawnPoint(kind) -> CFrame` (reads `PlayerSpawn` tags)
  - Signals: `VehicleService.CarSpawned(player, model)`, `CarRemoved(player)`
- **CarPhysics (shared, drive agent):** keep the reference's public API (new car state from a model, step with an input table, the road autopilot), so the chase agent's police AI can drive police cars with it. Document the final API at the top of the file.
- **DriveController (client, drive agent), used by the UI:**
  - `DriveController.state() -> {speed, grounded, airTime, rocketCharge (0-1), boosting, rolling, canRoll, camera = "Third"|"First", inCar}`
  - `DriveController.setTouch(throttle -1..1, steer -1..1)` (touch pedals and steering)
  - `DriveController.action(name)` for name in "Rocket", "Roll", "EMP", "Oil", "Camera", "Reset"
  - `DriveController.Changed` (BindableEvent-style signal when camera mode or inCar changes)
- **MenuController (client, coordinator):** the app flow (Title, Garage, Intro, Driving, Paused). It uses the UI screens, Showroom and Cinematic, and sends Spawn/Despawn/IntroDone.

### Radio (coordinator; RadioPanel is the UI agent's)
Port of the reference RadioService: the car's own radio part plays the station; each client scales volume. Stations with chase-friendly names reuse the reference's licensed Creator Store song ids. Car attributes `RadioOn`, `RadioStation`, `RadioSong`.

### UI (UI agent)
Keep the current Roadster style: charcoal/panel/raised greys, silver text, signal red and cyan accents, Michroma/Gotham typography, minimal text, icons and bars.
- HUD:
  - speedometer (MPH = studs/s x `Config.MphPerStud`), heat stars or bars, chase timer, AT RISK cash and banked cash
  - escape meter (cyan) and busted meter (red)
  - rocket charge, ROLL availability (in air), EMP/OIL cooldown rings
  - camera toggle, radio button and panel (station, song, prev/next, power)
  - minimap radar (player arrow, cops red, hideouts and stunt icons, roads drawn from RoadNetwork with frames)
  - stunt, near-miss and takedown popups; ESCAPED / BUSTED banners
- Menus: title (PLAY, GARAGE, INTRO, SETTINGS) and the existing garage tabs.
- Touch: steering, pedals, action buttons.
- Gamepad navigation everywhere. Phone landscape 844x390 baseline.

### Performance budget (mobile)
- Map: aim for 15k parts or fewer outside terrain, with StreamingEnabled.
- Each car's visuals: mesh body about 190 parts; LOD (no interior, simplified wheels) beyond 150 studs.
- Traffic: render 40 cars or fewer at once.
- Police: 14 or fewer server physics cars.
- No per-frame GetDescendants.

## Studio rules (multi-agent), updated 2026-10-20
Studio was restarted, so the old instance ids are gone and Place1 is closed.
- **The open-world game place is `Roadster Escape.rbxlx`** in the project folder, connected as `instance:09y-0s7` this session (re-check the name with `get_connected_instances`). It holds `workspace.Map` (the reference Town plus empty area folders, imported from the snapshot) and `ServerStorage.MapProps`. Map building, script pushes and play tests all happen here, so coordinate:
  - **PlayLock:** in Edit, check `workspace:GetAttribute("PlayLock")` and `PlayLockUntil` before any playtest. Set your name for at most 5 minutes, stop your own playtest and clear the lock after. Never stop someone else's playtest. Play blocks Edit, so the map agent pauses building while a playtest runs.
  - The **screen lock** (`docs/STUDIO_RULES.md`) covers camera moves and captures.
  - Agents may push their own scripts into this place (`build/tools/pack.py` + `push_paths.lua`) and must close the opened tabs after.
- **Do not touch** `RoadsterTest_no_Open_world.rbxl` (the user's snapshot of the runner version) or `Roadster Escape Open World.rbxl` (an unused copy). Never modify any other open Studio.
- **References are read from files, not Studio** (they're closed). Parse the binary place files offline with Python (`lz4` and `zstandard` are installed; the format is RBXL chunks INST/PROP/PRNT, with ZSTD or LZ4 compression):
  - the user's old driving game: `C:\Users\physt\Desktop\Roblox Games\Fast Games\Diva Roadtrip Makeover\Simple map, driving system , 2 player driving game.rbxl` (scripts' `Source`)
  - CarPack: `D:\[Roblox Dev\Asset Packs\Car Packs\CarPack.rbxl` (MeshParts and their SurfaceAppearance maps, per colour-variant set)
  - Put parsers under `build/tools/` and outputs under `build/extract/`. Never write to those files.
- Never put emoji literals in execute_luau. Keep each call under about 30 s.
