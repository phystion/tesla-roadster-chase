# RACES: build spec for the `races.rbxl` local copy (2026-11-06)

Read all of this before touching anything. It is the contract between five agents working at the same time:
**hud**, **server**, **ui**, **sky**, **city**. Keep to the names, paths, formats and messages below. If something in
here is impossible, pick the simplest option that keeps every other agent's contract working and say so in your report.

## 0. Hard rules (no exceptions)

- **LOCAL COPY ONLY. NEVER PORT.** The user, 2026-11-06: "do NOT port to live game ever yet". Work only in the Studio whose
  place name is `races.rbxl` (robloxstudio MCP; today `instance:4io-dku`; the id changes if Studio reopens, so check
  `get_connected_instances` and pick `placeName == "races.rbxl"`). Never touch the main Studio "Tesla Roadster Chase"
  (placeId 122379697375766) or any other Studio (`heist.rbxl`, `cops reward timer + community + crew.rbxl`,
  `Admin abuse + garage.rbxl`, `car model.rbxl`: other sessions are working in them right now). Never edit the
  project's `src\` folder (that is the live game's source). Never save, never publish, never press save shortcuts.
- Your files live under `[UPDATE TREES\races\` only:
  - `src\<DataModel path>.lua` the scripts you write or change (e.g. `src\StarterPlayer\StarterPlayerScripts\UI\Hud.lua`).
  - `pre\<DataModel path>.lua` the races copy as it was before anyone touched it (all 137 scripts, verified equal to
    Studio). For an existing script, start your `src` copy from `pre` (never from the project's `src\`: 6 scripts differ).
  - `pushed\<DataModel path>.lua` the last version pushed into Studio (copy your file here after each ok push).
  - `notes\<agent>.md` your notes (what, why, numbers, what is not checked). `PORT.md`: append your section (new scripts,
    exact hook lines in existing scripts) for a LATER port; it is documentation only, nobody ports now.
  - `tools\<agent>_*.lua|py` your checks and builders. `shots\<agent>\` your screenshots.
- Push only with `tools\push.lua` (compare-and-swap against pre / pushed, compile check, undo waypoints, refuses any
  Studio that isn't races.rbxl). Push only YOUR files (section 3). After an ok push: `cp` each file to `pushed\`, then
  close the review tabs in a separate call (`build\tools\close_tabs.lua` from the project root).
  The project folder is served at `http://127.0.0.1:58761/` (`[UPDATE TREES` = `%5BUPDATE%20TREES` in URLs). If it is
  down: `python -I -m http.server 58761 --bind 127.0.0.1 --directory "C:\Users\physt\Desktop\Roblox Games\Fast Games\Roadster Escape"` (in the background).
- Every edit made through execute_luau sits between `ChangeHistoryService:SetWaypoint` calls. Never put emoji or
  other non-ASCII literals in execute_luau code (it hangs Studio). Keep each execute_luau call under ~20 s: it blocks
  that Studio for everyone, and five agents share it.
- **The user does the play testing and judges by eye.** Do not run play tests to see whether something works. Check by
  code what they cannot check (geometry scans, maths, sims of the real modules on a fake world and clock in edit mode,
  measured pixel rects on device emulators, several players at once). A play test is allowed only for such a check,
  only while you hold the play-test lock: `mkdir "[UPDATE TREES\races\locks\playtest"` succeeds = yours (write your
  agent name and the time into `locks\playtest\owner.txt`), `rm -r` it when your test is stopped. Tag your test
  (`TestOwner` attribute on workspace = your agent name) and never stop a test that isn't yours. Test sound plays over
  the user's other Studios: mute (SoundService volume) in tests.
- Edit-mode previews (building a track to look at it) go into `workspace.RacePreview_<agent>` and are deleted before
  you finish, between waypoints. Nothing you build by hand stays in the place: tracks are built at runtime by code.
- Look at the place's real code before using an API. The project's notes are `..\..\CLAUDE.md` (huge: grep it, read the
  sections you need: "Where things live", "Syncing and testing", "HUD", "City stunts", "Ledges and building wall rides",
  "Performance pass").

## 1. What the user asked (verbatim)

> For hud add a second column that includes "Crew" "Races" and put "reward " there too. adjust for each device as we
> have our device hud differences. for Races -> add a way for races to occur every 15 minutes, races can also be custom
> races with friends or inviting random people in the lobby. Players can turn this off in settings. Racing -> make 15
> Different races -> players when races starts gets a Race in: 3, etc timer with sfx. It takes them to the game. And the
> player either can be in sky. or ground. Reference current layout and make racetracks some that if the player falls
> they fall into a platform with a checkpoint, or if on ground add cool things to make them do like loops, wall rides,
> floating, going through hoops, etc. For crew we weill do that later just focus on races

Then: "do NOT port to live game ever yet".

## 2. Design decisions (main session's reading; keep them)

**HUD.** The left side today: one column SHOP / QUESTS / SETTINGS (tablets: a 2 x 2 grid with the DAILY gift cell, which
only the old Direct test arm ever had; the experiment ended, so live players never see it). New: a second column
**CREW / RACES / REWARD** right beside the first, same cell look and size, per device (PC/console, phones, tablets).
- REWARD = the daily reward (the gift icon, the pulsing red dot while `LocalPlayer.DailyReady`, opens
  `PanelHost.openDaily()`), now for every player. The old DAILY cell under the minimap (`UI/DailyButton`) retires.
- RACES opens the RACES panel (`PanelHost.open("Races")`); red dot while invites wait; a small m:ss chip while the next
  scheduled race is 60 s or less away.
- CREW: the button only, press does nothing yet (the user: crew later). No "coming soon" text, no toast.

**Races.**
- **Scheduled**: every 15 minutes on the server clock (`workspace:GetServerTimeNow()`, slots at multiples of 900 s, so
  every server races at the same moments), the track rotating through all 15 by `order`. 30 s before: a small heads-up
  banner (track, SKY/GROUND icon, countdown, an X to SKIP this one). Everyone eligible with the RACES setting on is taken
  in: up to 8 per race; more eligible players = a second race on the next track in the rotation (if 2+ are left).
  Not taken: RACES setting off, skipped, in the tutorial, in the menu / garage / intro, in an active police chase or
  being arrested, already in a lobby or race. A player alone still races (against the clock).
- **Custom**: in the RACES panel pick a track, invite players in the server (friends first, or INVITE ALL = random
  people in the lobby), they get a popup (accept / decline, 20 s). The host presses START. Invites only reach players
  whose RACES setting is on and who are free (not chased, not racing, not in the tutorial).
- **Setting**: `profile.settings.races` (toggle, default on; row "RACES" in Settings, already added to ProgressConfig by
  main). Off = no scheduled races, no invites. You can still open RACES and host / join yourself.
- **Start**: "RACE IN 3, 2, 1" in big numbers with a beep each (sfx), then the player is taken to the track (their car
  teleported onto the start grid; on foot = put in their car there), held still while the start lights run
  (red, red, red, GREEN GO, with sfx; ~2.5 s, the time streaming needs), then GO.
- **Race**: checkpoints in order (laps on circuits, a finish line on sprints). The HUD shows position, lap,
  checkpoint, time, the next checkpoint (marker over the gate + a screen-edge chevron when it is off screen; never move
  the camera). Police are off for racers and come back as they were after. Racers ghost through every other car
  (racers, players, police, traffic) and still hit the world and the track. FLY: allowed on sky tracks (part of them),
  off on ground tracks. BOOST: on.
- **Sky tracks (8)**: floating roads high over the current map, in the map's own look. **Falling = landing on a catch
  platform (a pad with a checkpoint flag) under the track, then back on the track at your last checkpoint.** Below
  `killY` = the same, as a backstop. Gaps, jumps, loops, wall rides, hoops, float zones, boost pads, banked turns.
- **Ground tracks (7)**: routes through the CURRENT city ("reference current layout"): its roads and its stunt
  features (loops, highway wall rides, the Coast tunnel tube, ramps, building climbs, the Stunt Park), plus race
  features added along the route while the race runs: hoops, float zones ("floating"), boost pads, and where a route
  needs one, an extra loop / wall ride / ramp OFF the traffic lanes. Grids off the traffic lanes (lots, plazas).
- **Finish**: first finisher starts a `FinishWindow` (30 s) for the rest, then DNF. Results (positions, avatars, times,
  cash), then everyone goes back to where they were before the race (their car), police mode restored.
- **Rewards**: cash by finishing position, scaled by track length; scheduled races pay full; custom races pay only with
  2+ racers, less, and decay with repeats (anti-farm). Numbers in `RaceConfig`, checked with an adversarial model
  (two friends farming custom races for an hour; compare with chase pay: NORMAL ~1.2k/min, HARD ~2.5k/min).
- Respawn: the game's own stuck / reset buttons (RESET CAR, TELEPORT TO ROAD) send a racer back to their last
  checkpoint during a race. Falling, death, a destroyed car: the same.

## 3. Files and owners (one owner per file; never edit another owner's file)

| Owner | New scripts | Existing scripts changed (start from `pre\`) |
|---|---|---|
| **main** | | `ReplicatedStorage/Shared/ProgressConfig` (done: `Settings.races`, `SettingOrder`; icon ids later) |
| **hud** | | `StarterPlayer/StarterPlayerScripts/UI/Hud`, `UI/DailyButton`, `UI/ShopIcons`; if needed `UI/TutorialOverlay`, `Controllers/TutorialController` |
| **server** | `ReplicatedStorage/Shared/Race/RaceConfig`, `ServerScriptService/Services/RaceService`, `ServerScriptService/Lib/Race*` (split as you like, <~400 lines each) | `ReplicatedStorage/Shared/NetDefs`, `ServerScriptService/Services/ChaseService`, `Services/VehicleService`, `Services/CharacterService`; only if needed: `Services/DataService`, `Services/PoliceService`, `Services/ArrestService`, `Services/TutorialService` |
| **ui** | `ReplicatedStorage/Shared/Race/RaceUIConfig`, `StarterPlayer/StarterPlayerScripts/Controllers/RaceController`, `UI/RacesPanel`, `UI/RaceHud` (+ `UI/Race*` as needed) | `UI/PanelHost`, `Controllers/DriveController`; only if needed: `UI/Minimap`, `UI/MinimapPOI`, `UI/RoadButton`, `Controllers/TrafficController` (client-side ghosting of traffic) |
| **sky** | `ReplicatedStorage/Shared/Race/TrackKit` (+ children), `ReplicatedStorage/Shared/Race/RaceTracks`, `ReplicatedStorage/Shared/Race/FeatureConfig`, `ReplicatedStorage/Shared/Race/Tracks/Sky*` (8), `StarterPlayer/StarterPlayerScripts/Controllers/RaceFeatureController` | only if the feature effects need a hook: `ReplicatedStorage/Shared/AChassis/Arcade` |
| **city** | `ReplicatedStorage/Shared/Race/Tracks/City*` (7) | none |

New scripts are ModuleScripts (Bootstraps boot every module under ServerScriptService.Services, and under
StarterPlayerScripts.Controllers / UI; `Lib` modules are not booted). `--!strict`, `Init` = own state + remote handlers,
`Start` = everything else. Config owns the numbers and the functions derived from them. Anything in ReplicatedStorage is
public: no server secrets there.

## 4. Contracts

### 4.1 Track data (`ReplicatedStorage.Shared.Race.Tracks.<Id>` returns one table)

```lua
{
  id = "SkyLoop",            -- unique; sky ids start with "Sky", ground ids with "City"
  name = "CLOUD LOOP",       -- 1-2 short words, shown on cards
  kind = "Sky" | "Ground",
  order = 1,                 -- rotation slot 1..15: sky = odd 1,3,..,15 (8), ground = even 2,4,..,14 (7)
  laps = 1,                  -- circuits 2-3, sprints 1 (finish away from the grid)
  allowFly = true,           -- sky true, ground false
  -- GROUND (and optional for sky): explicit world data
  grid = { CFrame, ... },    -- 8 slots: on the surface, LookVector = race direction
  checkpoints = { { cf = CFrame, size = Vector3?, respawn = CFrame?, style = "Gate" | "Hoop"? }, ... },
      -- one lap in order; cf at the road surface centre, LookVector = travel; size = (width, height, depth),
      -- default (road width + 6, 26, 10); respawn defaults to 14 studs past cf; the LAST entry is the finish
      -- (sprint) or the start/finish line (circuit: crossing it ends a lap; the grid sits just behind it)
  features = { { kind = "Hoop", ... }, ... },  -- placed features (4.2), built only while a race on this track runs
  -- SKY: the sky agent's own road format (e.g. chain = { ... } from an origin CFrame), resolved by TrackKit
  killY = number?,           -- sky: below this, back to the last checkpoint
}
```

### 4.2 Placed feature kinds (TrackKit builds them; every track can use them)

| kind | fields | what |
|---|---|---|
| `Hoop` | `cf, r` | a ring standing at cf (LookVector = through), inner radius r (>= 10). CanCollide false. Driving / flying through it: a speed kick (`FeatureConfig.Hoop`). Tag `RaceHoop`. |
| `Float` | `cf, size, lift?` | anti-gravity box ("floating"): inside, the car's gravity drops to `FeatureConfig.Float.Gravity` of normal plus `lift` up. CanCollide false. Tag `RaceFloat`. |
| `Boost` | `cf, size` | a pad on the surface (cf on the surface, LookVector = push): + speed forward, capped (`FeatureConfig.Boost`). CanCollide false. Tag `RaceBoost`. |
| `Loop` | `cf, r?, w?, shift?` | a loop like the city's (`build\map\citystunts.lua` loop(): Stick, LoopSegment, GuideAxis; R 36), entry at cf. |
| `Wall` | `cf, len, side, R?, H?` | a wall-ride bank like the city's highway profile (citystunts bank(), tag Stick). |
| `Ramp` | `cf, len, w, h` | a kicker wedge (tag Ramp); cf = centre of the low edge on the ground, LookVector = up the slope. |
| `Road` | `a, b, w, bank?` | a flat road slab from a to b (connectors). |
| `Platform` | `cf, size, catch?` | a flat slab; `catch = true`: landing on it = back to the last checkpoint (the sky catch pads). |

Feature effects (Hoop, Float, Boost) run on each client for its OWN car (`Controllers/RaceFeatureController`, sky
agent), for anyone who drives into them, and must stay inside the server's movement sanity limits
(`DriveConfig.Sanity`, VehicleService "moved implausibly") and work with the A-Chassis Arcade (a one-frame velocity
kick reads as a crash: spread it out; see the ramp-test note in CLAUDE.md "City stunts").

### 4.3 TrackKit API (sky agent implements; server, ui and city rely on it)

```lua
local TrackKit = require(ReplicatedStorage.Shared.Race.TrackKit)
TrackKit.resolve(track) -> {                 -- pure data, no instances, cached by id; same result on server and client
  id, kind, laps, allowFly,
  grid = { CFrame x8 },
  cps = { { cf = CFrame, size = Vector3, respawn = CFrame, style = string } },   -- one lap, in order
  catch = { { cf = CFrame, size = Vector3 } },  -- catch boxes (sky)
  killY = number?, length = number,            -- studs of one lap along the route
  bounds = { min = Vector3, max = Vector3 },   -- box round the whole track
  focus = Vector3,                             -- a point for streaming / previews
}
TrackKit.build(track, parent: Instance) -> Model   -- server: road (sky), features, checkpoint gates, start / finish
                                                    -- arches, grid marks, catch pads; named the track id; tagged
TrackKit.destroy(model)                             -- (or model:Destroy())
```
`ReplicatedStorage.Shared.Race.RaceTracks` (sky agent): `RaceTracks.all()` (sorted by `order`), `RaceTracks.get(id)`;
it requires every ModuleScript under `Race.Tracks` (so the city agent only adds modules there).

### 4.4 Remotes (`Shared/NetDefs`, server agent adds them)

ToServer:
```lua
RaceCreate = { rate = 1, args = { "string" } },             -- host a custom race on this track id
RaceInvite = { rate = 4, args = { "number" } },             -- invite this UserId to my lobby (0 = everyone free)
RaceReply = { rate = 2, args = { "string", "boolean" } },   -- lobby id, accept?
RaceStart = { rate = 1, args = {} },                        -- host: start my lobby now
RaceLeave = { rate = 1, args = {} },                        -- leave my lobby / quit my race (DNF, back to the city)
RaceSkip = { rate = 1, args = {} },                         -- sit out the next scheduled race
RaceRespawn = { rate = 0.5, args = {} },                    -- back to my last checkpoint
```
ToClient: `"Race"` = (kind: string, data: table):
- `"lobby"` `{ id, host, track, members = { userId }, invited = { userId }, max }` (to members; `nil` data = no lobby)
- `"invite"` `{ id, from, track, expires }` / `"inviteGone"` `{ id }`
- `"soon"` `{ at, track }` (scheduled heads-up, to eligible players) / `"soonGone"` `{}`
- `"count"` `{ id, track, at }` (the teleport happens at server time `at`; RACE IN counts down to it)
- `"grid"` `{ id, track, slot, goAt, racers = { userId } }` / `"go"` `{ id, at }`
- `"cp"` `{ index, lap, time }` / `"respawn"` `{ reason }`
- `"finish"` `{ pos, time, cash }` / `"results"` `{ id, track, rows = { { userId, name, pos, time, dnf, cash } } }`
- `"end"` `{ id }` (back in the city)
Player attributes (server writes): `RaceState` nil | "Lobby" | "Count" | "Grid" | "Racing" | "Finished",
`RaceId`, `RaceTrack`, `RaceNext` (next checkpoint index, 1-based, within the lap), `RaceLap`, `RacePos`,
`RaceCount` (racers), `RaceStartAt` (server time of GO), `RaceInvites` (pending invites).
`ReplicatedStorage.RaceState` (Folder, server makes it) attributes: `NextAt` (server time of the next scheduled race),
`NextTrack` (id).
Car attributes (server): `RaceNoFly` (true while racing on a track with allowFly false; DriveController treats FLY as
unavailable), `RaceGhost` (true while ghosted).
Settings: `profile.settings.races ~= false` = on.

### 4.5 Flow timing (server)
Scheduled slot k: `T = k * 900 + Schedule.Offset`. `T - 30`: "soon". `T - 3`: state Count, "count" (at = T); the track
is built and streaming requested around the grid. `T`: teleport onto the grid, held (state Grid, "grid" with
`goAt = T + GridHold`). `goAt`: released (state Racing, "go"). Custom START: the same from `T = now + 3`.
Concurrent races use different tracks. A track model lives in `workspace.Races.<trackId>` from its count until its
race's results are done.

## 5. Style and performance rules (the user checks these by eye)

- UI: the game's own kit (`UI/UIKit`, `UI/MenuKit` "Midnight Chrome", `UI/ShopIcons`, `UI/UISounds`). Minimal text,
  icons over words, one-word labels, numbers and colour. Fill reaches under the stroke (`BorderStrokePosition.Center`);
  a stroke is a darker shade of the fill it goes round; cards have depth (darker lip, soft shadow, gentle gradient);
  price / equip buttons flat. X and + drawn from bars, not glyphs. Robux icon, never "R$". Only a tap outside closes a
  menu (PanelHost does this). The cash bar never moves or resizes. Phones / tablets: readouts may sit in the bottom
  corners; buttons never on the steering pad, pedals, jump button or thumbstick. Touch sizes proportional to the other
  HUD buttons on every device. Billboards sized in studs. No placeholder "coming soon" text.
- Never move the player's camera to show them something: screen-edge chevrons instead.
- Builds: fewest parts (merge straight runs, square boxes on curves: no steps at joints, CLAUDE.md / memory "track
  joint steps"), Smooth surfaces on every new Part, CanTouch off everywhere (checkpoints are checked by maths on the
  server, not Touched), CastShadow off on sky tracks (no giant shadows on the city) and on flat / small parts, CanQuery
  off on purely visual parts (never on drivable surfaces: wheels raycast them), no Neon (lights are SmoothPlastic
  lenses + a Light), no huge translucent parts (they draw over billboards), every SurfaceGui with a MaxDistance,
  meshes RenderFidelity Automatic. Report part counts.
- Sounds: Roblox-made or already-used ids, checked to load (IsLoaded / TimeLength) in Studio; levels set by measuring
  (`GetWaveformAsync`), not by ear. SFX go through the SFX volume (the `RoadsterSfx` SoundGroup).

## 6. Done = 
- Your scripts pushed into races.rbxl (push tool ok, read back), 0 compile errors, `pushed\` updated.
- Your code checks run and their results in `notes\<agent>.md` (what was checked, numbers, what was NOT checked).
- Your PORT.md section written (for later; nobody ports now).
- A short report back: files, what works by code check, open questions, anything another agent must know.
