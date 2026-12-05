# Roadster Escape overhaul: shared contract

Every module owner works from this file. If you need a contract change, ask the coordinator (the main session); do not invent one-sided changes.

Project: `C:\Users\physt\Desktop\Roblox Games\Fast Games\Roadster Escape`
Local sources: `src\` (the source of truth; the coordinator syncs them into Studio).
Reference images: `claude-model\reference-{front,side,rear,interior}.png`
Backup of the pre-overhaul state: `backups\2026-10-18-pre-overhaul\` (never edit).

## File ownership

| File | Owner |
|---|---|
| `src/Config.lua`, `src/Simulation.lua`, `src/Server.server.lua`, `src/Client.client.lua` | coordinator |
| `src/Visuals.lua` (+ optional `src/RoadsterGeometry.lua`) | car agent |
| `src/World.lua`, `src/Cinematic.lua` (new) | world agent |
| `src/UI.lua` | UI agent |

Write only your own files. Read anything.

## Runtime layout (Studio)

```
ReplicatedStorage.RoadsterEscape (Folder)
  Config, Simulation, Visuals, World, Cinematic, UI   (ModuleScripts; RoadsterGeometry if it exists)
  Command, State                                      (RemoteEvents, created by the server)
ServerScriptService.RoadsterServer (Script)
StarterPlayer.StarterPlayerScripts.RoadsterClient (LocalScript)
```

Modules return a table and do nothing on require. All world presentation is client-side, anchored or welded to an anchored root, `CanCollide/CanTouch/CanQuery = false`, and never parented under a character.

## Conventions

* Studs. Cars face **-Z**, wheels rest on **y = 0**, centred on x = 0 / z = 0. The road frame from `World.frame` uses the same convention, so `car:PivotTo(World.frame(...))` works.
* Lanes x = -15, -5, 5, 15. Road is 44 studs wide. The player is clamped to |x| <= 18.
* The hero car is about 16 long, 7.6 wide, 4.0 tall. Traffic is normalised to 15.5 long.
* No numeric `require`, no `loadstring` in game code, no HttpService in game code, no audio IDs except the engine loop `rbxassetid://91466488581733` already used by the client.
* Built-in client textures (`rbxasset://textures/...`, e.g. `rbxasset://textures/particles/smoke_main.dds`, `sparkles_main.dds`, `fire_main.dds`) are fine for particles and beams. `UserInputService:GetImageForKeyCode()` is fine for gamepad glyphs. Do **not** upload anything.
* Never write emoji or other non-BMP characters literally in code sent to Studio. Avoid glyphs fonts may not have (arrows, dingbats). Draw shapes with frames instead.
* Mobile budget: the hero car at most about 250 parts plus meshes; highway at most about 2,500 active parts; showroom about 600; premiere stage about 900. Build in batches with `task.wait()` about every 200 instances, not every instance. No per-frame `GetDescendants`; cache references at build time.

## Palette (UI and world accents)

Charcoal `#14171B` / panel `#1C2026` / raised `#262B32` / hairline `#3A4049`, silver text `#E6E9ED`, muted `#8C939C`, signal red `#E0313B` (danger, police, primary CTA accents), cyan `#5FE3FF` (rockets, ready state). Restrained: red and cyan are accents, never large fills.

## Network (server is authoritative; schema is fixed)

Client to server: `Command:FireServer(action, payload)`

| action | payload |
|---|---|
| `Profile` | nil |
| `Start` | `{tutorial = bool}` |
| `Input` | `{steer = -1..1}` |
| `Launch`, `Roll`, `Quit` | nil |
| `Buy` | `{category = "Boost"/"Speed"/"Handling"}` or `{category = "Paint"/"BoostColor"/"Interior", id = string}` |
| `Equip` | `{category, id}` |

Server to client: `State.OnClientEvent(kind, data)`

| kind | data |
|---|---|
| `Profile` | `{cash, best, tutorialDone, levels={Boost,Speed,Handling}, equipped={Paint,BoostColor,Interior}, owned={Paint={id=true}, ...}, saveStatus, persistence, loaded=true}` |
| `Snapshot` | see below, about 12 per second |
| `Event` | `{type="Hit", hp}`, `{type="NearMiss", cash}`, `{type="Launch"}`, `{type="Land"}`, `{type="Roll", cash}`, `{type="Roadblock"}`, `{type="Armed"}` |
| `Ended` | `{reason="BUSTED"/"CHASE ENDED", cash, distance, time, best, newBest=bool, nearMisses, tutorial=bool}` |
| `StartFailed` | `{reason=string}` (server closing etc.; client returns to menu) |
| `Notice` | string (garage and save messages only) |

### Snapshot fields

```
active, time, distance, x, vx, speed, hp, cash, nearMisses, invulnerable,
flight (-1 on ground, else seconds into the flight), flightDuration, height (0..15),
roll (-1 idle, else seconds into the 0.75 s roll), charge (0..1), recharge (seconds for a full charge),
survivalTime, survivalDistance, tutorialStage (0 normal run, 1 steer left, 2 steer right, 3 launch, 4 roll, 5 done),
warning ("" / "ROADBLOCK AHEAD" / "LAUNCH NOW"),
alert (0 none, 1 roadblock ahead: hold rockets, 2 launch now),
blockEta (seconds until the roadblock reaches the car, -1 if none),
launchEarliest, launchLatest (blockEta range in which launching clears it; valid when blockEta >= 0),
armed (true when a launch was pressed early and will fire automatically at the right moment),
canLaunch (rockets charged, on the ground, run active), canRoll (airborne, not yet rolled this flight, enough flight left),
features = { {kind="Tunnel"/"HalfPipe"/"Loop", s0, s1} } (current/next road feature, same space as distance), feature (kind the car is inside, or ""),
tunnel (wall-ride state: 0 none, 1 inside a Tunnel or HalfPipe, 2 exit stretch: auto-steered back to the floor), tunnels (legacy: Tunnel-kind spans only), tunnelExit (seconds to exit, -1 outside),
targetSpeed (the speed the car is recovering toward; speed well below it means the car slowed, e.g. after a hit),
-- Inside a tunnel, x is distance around the cross-section (Config.tunnelPoint / Config.wrapLateral), wrapping over the ceiling.
traffic = { {id, s, x, speed, kind="Sedan"/"Van"/"Sports"/"Roadblock", colorIndex}, ... }
```

`s` is the car's distance along the road in the same space as `distance`. All traffic moves at `Config.TrafficSpeed`. A `Roadblock` row fills all four lanes and must be cleared with rockets.

The client renders with lag compensation and a render offset (`renderDistance = distance + offset`, same offset added to every traffic `s`). World code must therefore never assume `distance` starts at 0.

## Visuals.lua (car agent)

```lua
Visuals.createRoadster(parent, equipped, Config) -> Model
```
Hero car. `Model.PrimaryPart` = invisible anchored `ChassisRoot` at the origin. Every other part is unanchored, Massless, and welded to the root with `Weld` (explicit C0; never WeldConstraint). Moving the car is `Visuals.place(model, cframe)`. Equipped = `{Paint=id, BoostColor=id, Interior=id}`; colours come from `Config.Cosmetics`. Must work twice in one session (garage car and cinematic car are the same instance; do not assume one call).

```lua
Visuals.place(model, cframe)                 -- move any Visuals model (root.CFrame, or PivotTo when not in Workspace)
Visuals.applyCustomization(model, equipped, Config)   -- Paint, Interior, BoostColor independently
Visuals.setFlight(model, on, roll)           -- rocket flames, glow, particles on/off; cached, cheap to call every frame
Visuals.animate(model, dt, info)             -- info = {speed=studs/s, steer=-1..1, thrust=0..1, time=seconds, height=studs above road}; spins wheels, steers fronts, stretches the four under-wheel vapor columns to the ground; cheap
Visuals.nozzleOffsets(model) -> {CFrame}     -- the four under-wheel rocket nozzles relative to ChassisRoot
Visuals.createTraffic(parent, kind, colorIndex) -> Model   -- kind: "Sedan","Van","Sports","Roadblock","Police" (case-insensitive)
Visuals.setTrafficColor(model, colorIndex)   -- recolour a pooled traffic model
Visuals.setPoliceLights(model, t)            -- flash a Police or Roadblock model's lightbar for time t; cached parts
Visuals.meshMode()                           -- "EditableMesh" or "Parts": which body path the last build used
```

The traffic models keep the vetted CarPack meshes already in the current `Visuals.lua`. Police and Roadblock read clearly as police: lightbar, livery, glow. Roadblock is a police cruiser in a rolling blockade; four of them side by side form a wall.

## World.lua and Cinematic.lua (world agent)

```lua
World.route(s) -> number
World.frame(s, origin, x, y) -> CFrame       -- unchanged maths; road-space frame relative to origin distance
World.chaseCamera(s) -> CFrame, fov          -- pure: ideal gameplay camera for render state s (speed, x, vx, height, flight, roll)
World.new(parent, Visuals, Config) -> world
world.car                                    -- the hero Roadster Model
world.mode                                   -- "Menu" / "Intro" / "Run"
world:setMode(mode)                          -- swaps sets and applies that mode's Lighting preset
world:updateMenu(dt)                         -- showroom turntable and ambience while mode == "Menu"
world:garageCamera(view, t) -> CFrame, fov   -- view: "Menu","Exterior","Rockets","Interior","Performance"
world:resetRun()                             -- clears pooled traffic and police smoothing for a new run
world:render(s, dt) -> CFrame                -- Run mode: road, scenery, traffic pool, police, car, effects; returns the car CFrame
world:effect(name, data)                     -- one-shots: "Launch","Land","Hit" (sparks + short spin-out wobble),"NearMiss","Roll"
world:startCrash(s)                          -- final bust: begin the crash from the last run render state s
world:updateCrash(dt) -> cameraCF, fov, done -- advance the tumbling car, effects and arriving police; camera follows the car; keeps returning a slow orbit after done (results overlay)
world:destroy()
```

```lua
Cinematic.new({world=, ui=, camera=, config=, visuals=}) -> director
director:play(onDone)      -- onDone(reason) exactly once, reason "finished" or "skipped"
director:skip()            -- fast fade, then onDone("skipped")
director:cancel()          -- stop with no callback; restore stage state
director:isPlaying() -> bool
director:handoff() -> state -- render state (distance, x, speed...) of the final frame; the client continues the run from it
```

At "finished" the camera must sit exactly at `World.chaseCamera(director:handoff())`, so gameplay continues with no cut. On skip, the director fades to black itself and leaves the fade covering the screen; the client fades back in once the run is set up.

## UI.lua (UI agent)

```lua
UI.new(player, callbacks) -> ui
```
Callbacks the UI calls (all optional-safe):
`start(tutorial)`, `garage()`, `menu()`, `replayIntro()`, `buy(category, id?)`, `equip(category, id)`, `preview(category?, id?)` (live garage preview, `preview(nil)` clears), `garageView(view)` ("Exterior","Rockets","Interior","Performance"), `steer(axis)` (touch), `launch()`, `roll()`, `quit()`, `skip()`, `cancelStart()`.

Methods the client calls:
`showMenu(profile)`, `showGarage(profile)`, `showHUD(isTutorial)`, `update(snapshot)`, `showResult(data)`, `showIntro()`, `subtitle(text, speaker?)`, `titleCard(title, subtitle?, seconds?)`, `fade(alpha, seconds) -> Tween`, `notify(text)`, `event(evt)` (the `Event` table above, plus `{type="NewBest"}`), `setProfile(profile)`, `setStatus(kind, text?)` with kind `"loading"` / `"ready"` / `"starting"` / `"error"`, `getMode()`, `destroy()`.
