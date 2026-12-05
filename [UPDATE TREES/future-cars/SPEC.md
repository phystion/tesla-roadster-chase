# Future cars: build spec (2026-11-21)

Read `CONTRACT.md` in this folder first: it is the map of the existing code with `file:line` for everything named here. This file
says what to build. Where the two disagree, this file wins; where this file is silent, CONTRACT.md section 8 is the design.

## Ground rules (every agent)

- Work ONLY in `[UPDATE TREES\future-cars\`. Scripts are edited in `stage\src\` (a full copy of the game's `src\`, made 11-21);
  `pre\src\` is the untouched baseline for diffs. NEVER touch the game's real `src\`, `build\`, `CLAUDE.md`, any `.rbxl`, the main
  Studio window ("[UPD] Tesla Roadster Chase") or " [MAPS] Testing Server". No git commands. No uploads. No play tests.
- The session pushes the scripts into the local copy; agents do not push. Agents may run READ-ONLY and scratch code in the local
  copy `carsmodels.rbxl` (Studio `instance:ub5-foz`, PlaceId 0) through `mcp__robloxstudio__execute_luau` with that `instance_id`:
  compile checks (`loadstring`), and edit-mode builds from the staged files into a temporary folder that the same call destroys.
  Files reach Studio through the relay: `HttpService:GetAsync("http://127.0.0.1:58761/%5BUPDATE%20TREES/future-cars/<path>?t="..os.clock(), true)`.
  No emoji literals in any Luau sent to Studio. A module that requires siblings can be loaded from disk into a temp tree of
  ModuleScripts under a Folder in ServerStorage (destroy it in a `finally`-style pcall wrapper), never by editing the place's scripts.
- The code is reviewed line by line for unneeded, redundant or poor code. Smallest change that does the job; reuse what exists
  (CONTRACT.md 2 lists the helpers); no speculative options, no dead branches, no copies of existing logic; comments say why, in
  the file's existing style (plain sentences, the date and the user's words where a rule comes from them). Tabs, as the files use.
- The Roadster and the Roadster V2 must build and behave exactly as before. `Shared/VisualsV2.lua` is not edited. `Shared/Visuals.lua`
  gets NO new top-level locals (it is near Luau's 200-local limit): new state lives in fields of the dispatcher's `D` table.
- Config-driven: a new car = one `BodyKits.Rows` entry + one `Config.Cosmetics.Body` row + its template model. No car id may appear
  in code outside those two tables (the existing "V2" tests inside V2-only features stay).

## The user's words this serves (2026-11-21)

"for the futuristic car, we need to do a combination of making new ones in roblox referencing images, using toolbox ones i give you
and either adjusting them + also stripping them from harmful/malicious code, and then also i have 1 meshy one that I want you to
setup"; of Toolbox 15681295144: "is a cool model just change the colors around and make sure no harmful scripts"; "dont use actual
names, so use names like Lambro etc"; of the V2: "v2 should have better traction - we need the higher traction to work better for v2
specifically so faster accelorating cars".

## Interfaces (fixed: both runs code against these)

### `Shared/BodyKits.lua` (new; leaf module, requires nothing; server + client)
```lua
BodyKits.Rows = { [id] = row }          -- build rows, fields below
BodyKits.get(id) -> row                  -- nil / unknown id -> Rows.Roadster
BodyKits.hit(id) -> halfW, halfL         -- row.hit or 3.5, 7.3
BodyKits.eye(id, passenger) -> Vector3   -- row.eye / row.eyePassenger or the Roadster's (-1.3, 3.45, 1.05) / (1.3, 3.45, 1.05)
```
Row fields (all optional except `module`; Roadster = `{ module = "Visuals", ... }`, V2 = `{ module = "VisualsV2", ... }`):
`module` "Visuals" | "VisualsV2" | "KitCar"; `template` string (child of `ReplicatedStorage.RoadsterAssets.Bodies`); `size` Vector3
(W, H, L); `wheels` = list of `{ corner = "FL"|"FR"|"RL"|"RR", at = Vector3 axle centre in the visual frame, radius = number, steer = bool }`
(empty or nil with `hover = true`); `hover` bool; `arch` number | false (highest visual axle y; false = no clamp; nil = the Roadster's);
`jets` = 4 Vector3 FLY nozzle exits in order FL FR RL RR; `thrusters` = list of Vector3 BOOST outlets; `sideJets` Vector3 | false
(right side; nil = CarFeelConfig.Fly.Side); `lamps` = `{ head = { CFrame }, ... }` only for what the template's own lamp parts cannot give;
`plate` = `{ cf = CFrame, size = Vector2 }` | nil; `eye`, `eyePassenger` Vector3; `hit` = `{ halfW, halfL }`; `glow` = the underglow /
trail numbers CosmeticTiers.kitOf needs (CONTRACT 8.3) or `geometry` = a geometry module name (Roadster, V2); `stars` =
`{ visuals = moduleName, geometry = moduleName }` | false; `accent` = `{ r, g, b }` (the colour of the template's KitRole "Accent" parts);
`trim` = `{ r, g, b }` (KitRole "Trim" parts; nil = as the template has them).

### `Visuals.Kit` (new field, set inside the dispatcher's do-block; references to existing locals, no behaviour change)
`resolveColor, paintAccent, paintGalaxy, weld, setGalaxy, advanceGalaxy, updateLamps, lampFace, lampSpot, LAMP, HEADLIGHT, plateFace,
PLATE_VIP, startPlateShine, COLORS, GALAXY` (CONTRACT 2, last paragraph). Run A exports exactly these names; if one of them turns out
not to exist under that name or to be unusable from outside (closes over a builder), run A says so in its report and exports the nearest
usable thing under a clear name; run B then reads run A's staged `Visuals.lua` for the truth.

### Template (`ReplicatedStorage.RoadsterAssets.Bodies.<template>`), CONTRACT 1.6 with these roles
Part attribute `KitRole`: "Paint" (takes the player's paint incl. galaxy paints; no TextureID / SurfaceAppearance), "Trim", "Accent",
"Interior", "HeadLamp", "TailLamp", "ReverseLamp" (the template's own lens parts, switched by the lamp update), none = left as it is.
Glass = Material Glass with a name starting "Body" is NOT tinted; glass that should take the TINT item = Material Glass named
otherwise or `CosmeticRole = "Glass"`. Wheel: one part per wheel with attribute `KitWheel = "FL"|"FR"|"RL"|"RR"` at the axle, the
wheel's other pieces welded to it. Root = "ChassisRoot" as CONTRACT 1.1; welds are children of the part they move.

## Run A: the registry, the dispatcher, the consumers, the V2's traction (edits to existing files + `BodyKits.lua`)

CONTRACT 8.5 steps 1, 2, 3 and the traction half of step 6, in that order:
1. `Shared/BodyKits.lua` with the Roadster and V2 rows ONLY (their `geometry` / `stars` / `hit` / `eye` numbers = what the code uses today,
   moved, not changed) and the three functions above. `Shared/Visuals.lua` dispatcher as CONTRACT 8.4 (route by `D.modOf`, V2 through its
   row) + `Visuals.Kit`.
2. Consumers keyed by the body id instead of "V2 else Roadster": `UI/ItemPreview` (bodyCar key), `UI/ItemVisual` (carKey),
   `Shared/PaintStars` (source from the row's `stars`; false / missing = no spots, and step must then do nothing), `Shared/CosmeticTiers`
   (`kitOf` takes numbers, today's as the Roadster's; `kitFor(body)` from the row: `geometry` or `glow`), `UI/CardArt` (a row's `card` art id
   first), `UI/Garage` (the UPGRADES Body loop skips `ownedOnly` rows the player does not own).
3. Per-body numbers where the Roadster's are hard-coded: `CarVisualController` wheel pairing reads knuckle attributes `ArchMax`
   (number; absent = today's Roadster clamp; -1 = no clamp) and `SpinScale` (number; absent = 1) and uses them at the arch clamp and the
   spin; `CameraController` first-person eyes from `BodyKits.eye`; `TireFxController` skips bodies whose row has `hover`;
   `TrafficController` and `PoliceController` take my hit box from `BodyKits.hit` of my car's Body; `ExhaustFxController` side jets from the
   row's `sideJets` (false = none); `DriveController` re-tunes also when `Accel` or the new `Traction` attribute changes.
4. Traction (the user's ask, CONTRACT 5 (b)): Body row `stat.grip` (added to the grip sum in `Config.stats`) and `stat.traction`
   (a new `Config.stats` field, default 1 -> car attribute `Traction` in `VehicleService` applyLook -> `Tune.forCar`:
   `TireFrictionWeight = 3 x traction`). The V2's row gets `grip = 0.45, traction = 7` (CONTRACT 5: f 2, weight 21, mu ~1.94 = its whole
   stock launch). No arcade launch force. Nothing changes for a body without those fields (prove it: the Roadster's stats table and tune
   are equal before and after for stock and maxed levels).

Checks run A must run and report with numbers: every changed file compiles (loadstring in the copy); from the staged files in a temp tree,
in edit mode: a Roadster and a V2 build through `Visuals.createRoadster` with the same part counts and attributes as the same build from
`pre\src\` (list any difference); `Config.stats` old vs new for the Roadster (stock, maxed, with Aurora) identical, and the V2's new
grip / traction values; `CosmeticTiers.kitFor("Roadster")` / `("V2")` deep-equal before and after; `BodyKits.get(nil)`, `get("nope")`,
`hit`, `eye` answers. Also `diff` every changed file against `pre\src\` and list the hunks' purposes in the report.

## Run B: the kit car and the first car (new files only)

Files: `stage\src\Shared\KitCar.lua` (new), `tools\kit_template.lua` (new), `rows\Devlo.lua` (new: the BodyKits row and the Config row for
the first car as Lua text for the session to merge; run B does NOT edit `BodyKits.lua`, `Config.lua` or any file run A edits).

1. `tools\kit_template.lua` (runs in the local copy, modes "dry" | "apply" by `_G.KIT_TEMPLATE = { name =, roles = { [part name] = role },
   wheelPart = "<name of the part in each Wheel_* model that carries the wheel>", rename = { [old] = new }, mode = }`): turns
   `ServerStorage.CarIntake.<name>` (made by `tools\toolbox_strip.lua`: Models `Body` and `Wheel_FL` .. `Wheel_RR` with `Axle` / `Radius`
   attributes, model attribute `SeatHip`; all parts anchored, in the car frame, 0 scripts) into the template of CONTRACT 1.6 at
   `ReplicatedStorage.RoadsterAssets.Bodies.<name>`: ChassisRoot, flags, welds as children of the moved part, `KitRole` / `KitWheel`
   attributes, no reserved names (CONTRACT 1.3: rename clashes), CastShadow off on parts whose largest side is under 1.5 studs, no tags.
   It refuses any class outside the strip tool's whitelist, replaces an existing template of that name, sets ChangeHistory waypoints, and
   returns a report (parts, welds, roles, wheels, bounds). The intake model stays where it is.
2. `Shared/KitCar.lua`: the generic builder with VisualsV2's public set (CONTRACT 2 table, "Smallest kit behaviour" column, and 8.6):
   createRoadster (clone the template, build `WheelKnuckle` + `Tyre` per wheel per CONTRACT 1.5 with `WheelOffset`, `ArchMax`,
   `SpinScale` set from the row, lamps, plate if the row has one, `Thruster<i>` / `Exhaust<i>` attachments, attributes `Body` = the id,
   `BodyMode` "Kit", `WheelMode` "Mesh", sizes), owns, nozzleOffsets, setPlate, applyCustomization (paint + galaxy on KitRole Paint; row
   `accent` / `trim`; Interior), animate (lamps via `Visuals.Kit.updateLamps` on the same `st.lamps` shape if the template's own lens parts
   fit that shape, else the smallest own switch: say which in the report; galaxy drift; wheels spin / steer unless `info.skipWheels`),
   driftGalaxy, the no-op set (setFlight, animateJets, setDoors, setWing, poseWingAt, setInteriorView; wingOn / cameraInside false;
   yoke nil, 0), ensureMesh / ensureCabin / ensureWheels true, prefetch (PreloadAsync of the template in a thread), ready true. A missing
   template or row: createRoadster errors (the dispatcher falls back to the Roadster). State per model in a registry cleaned up when the
   model is destroyed, as Visuals does.
3. The first car, id `Devlo`, name "Devlo X" (Toolbox 15681295144, intake already at `ServerStorage.CarIntake.Devlo` in the copy:
   16.0 long, 7.2 wide; wheels r 1.116, axles z -5.11 / +5.11, half track 2.58 / 2.67; see the notes in the report of the strip:
   parts `Paint Job` x3 Metal gold = Paint, the Neon `Paint Job` + `BackNeons` + `Light Housing` + `Light Shield` = Accent, `Head Lights` =
   HeadLamp, `Tail Lights` + `Tail Lights 2` = TailLamp, `Parts` x3 + `Back Vent` + `Tail Bolts` = Trim, `Windows` = glass (rename so the
   TINT item tints it, colour neutral dark instead of red)). Row: `accent = { 60, 220, 255 }` (cyan: the user asked for the colours to be
   changed; the body takes the player's paint), `trim` as the template's darks; wheels, jets (under each wheel arch, as the Roadster's
   pattern), two thrusters at the twin exhausts, `hit` from its size, `eye` from `SeatHip` + head height, `glow` numbers measured from the
   template's outline; `arch` and `SpinScale` so its 1.116 wheels sit on the road and roll at the right rate. Config row (text only):
   `{ id = "Devlo", name = "Devlo X", color = { 60, 220, 255 }, rarity = "Legendary", cost = 250000, stat = { topMul = 1.05, accelMul = 1.3 } }`
   (price and stats are placeholders the user will change).

Checks run B must run and report with numbers (edit mode, the local copy, temp trees destroyed in the same call): `kit_template` dry then
apply (the template is the one deliberate change to the place; report its counts); from the staged files (run A's `Visuals.lua` if it is
there, else a stand-in exposing the interface above: say which): `KitCar.createRoadster` builds the Devlo with Body / BodyMode /
WheelMode set, a PrimaryPart, 4 knuckles each with a `Tyre` whose Weld's Part0 is the knuckle, every weld a child of its Part1, no part
anchored except the root, no collisions, 0 scripts, part and instance counts; wheels' lowest point within 0.02 of y = 0 and every wheel
centre inside the body's arch (ray or bounds test); `nozzleOffsets` = 4 CFrames looking down; `applyCustomization` with two different
paints changes exactly the Paint-role parts; `animate` for 1 s at 60 studs/s turns each wheel by 60 / radius radians (within 2 %) and
steers the front pair only; lamps: head on at night, tail brighter on brake; the model destroyed -> registry empty.

## Reports (each run's final message, under 400 words)
What was built, the files with line counts, each check with its numbers, every deviation from this spec with the reason, and a plain list
of what was not checked. No claims about how anything looks or plays.
