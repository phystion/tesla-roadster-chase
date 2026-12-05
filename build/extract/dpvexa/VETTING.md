# DP VEXA Chassis.rbxl - security vetting (2026-10-20)

Source: `D:\[Roblox Dev\Asset Packs\Car Packs\A-Chassis System\DP VEXA Chassis.rbxl` (read only, parsed offline).
Tools: `build/tools/extract_dpvexa.py` (mirrors every script under this folder, writes `index.json`),
`build/tools/scan_scripts.py` (pattern scan). 56,160 instances, 108 scripts (38 Script,
43 LocalScript, 27 ModuleScript), 74 unique sources (the six cars share copies).

## Verdict: no backdoor, no malware, no obfuscation

| Check | Result |
|---|---|
| `require(<number>)` / remote asset modules | 0. Every require is local (`script.Parent`, `car.ECT`, `ReplicatedStorage.Modules.*`, children of the loader). |
| `loadstring`, `getfenv`, `setfenv` | 0 |
| Obfuscation (`\ddd`/`\x` escape runs, `string.char`/`byte`/`reverse`, base64 blobs, lines over 400 chars, non-ASCII share) | 0 |
| HttpService, InsertService/LoadAsset, TeleportService, DataStore, MessagingService, AssetService | 0 |
| MarketplaceService | 1: `StarterGui/UI/Main/ModularHandler` gets the service and never uses it. |
| Kick / ban / UserId or group whitelists / CreatorId | 0 |
| `_G` / `shared` hooks | 0 |
| `.Source` writes, `Instance.new("Script")` | 0 |
| `GetService` with computed names | 0 (16 plain services) |
| PackageLinks | 0 |
| Scripts in odd places | Only A-Chassis's usual pattern: Scripts under RemoteEvents (server halves of plugins, enabled by the loader), ProximityPrompt seat scripts, one LocalScript in a ScrollingFrame (traffic settings UI). None inside Sounds, meshes or values. |
| Long StringValues | 0 |

## Weak spots (not malicious, not adopted)
- `Init/Modular/Radio/RadioHandler/UpdateRadio/Script`: any client can set `SoundId`, `Volume` and play state of **any** Sound it passes. Grief vector; we keep our own RadioService.
- `DynamicEngineHandler`, `Sounds/Server`, `MechanicalServer`, `Lights.Action`, `Unseat`: unvalidated client values (volumes, pitches, light states). Cosmetic only.
- `ModificationServer`: `require(ReplicatedStorage.Modules.Tuning:FindFirstChild(carName))` with a client-chosen name (limited to that folder).
- Bug: `Drive` uses `_Tune.Steerspeed` (lowercase s) for gamepad steering when `ContlrSteerSpeed` is 0, which is nil and errors. Fixed in our port.

## Classification
- **A-Chassis core (6.x, renamed: Tune = `ECT`, Initialize = `ECT/ChassisLoadHandler`, Interface = `ECT/ECI`, Drive = `ECI/Drive`)**: `ECT` (Tune), `ECT/CustomEngine`, `ECT/ChassisLoadHandler` (+ `MiscWeld`), `ECT/ECI/Drive`, `ReplicatedStorage/Modules/Units`, plugins `Init/Modular/*` (Tires/Simulated + Tires/Tune + Friction/Server, Aerodynamics, CameraClient, Gauges, HapticFeedback, LightHandler, MechanicalClient/Server, Unseat, ExhaustVibration), per-car `Addons` (Sounds + Sounds/Server, DynamicEngine + handler, CameraClient, MovingInterior, CarShake), `Lights`.
- **DP VEXA game systems**: `ServerScriptService/Mains` (spawn by remote, collision group "P&V"), `ModificationServer` (body kits, paint), `Sound` (SoundGroup), `StarterGui/UI/*` (vehicle menu, settings, tuner, paint, traffic toggle), `PromptClient`, `DisableResetButton`, `StarterCharacterScripts/RagdollSCript` + `Reverb`, `Modules/GFXPresets`, `RadioIDs`, `VehicleStats`, `Tuning/*`.
- **Sound / VFX**: Tires Friction/Server (smoke emitters, screech sounds, skid trails), Sounds addon, DynamicEngine, exhaust flames/backfire in MechanicalServer.
- **Unknown**: none.

## What Roadster Escape adopted (ported into `src/Shared/AChassis/`, see its README)
Algorithms only, rewritten as modules (no DP VEXA instance or script is inserted into the place):
- Tune format and values (S14 `ECT`), retuned for the Roadster.
- ChassisLoadHandler's wheel rig (Arm/Base/Axle/AxleP, steering hinge + align, `#AV` drive and `#BV` brake hinge motors, legacy swing-arm suspension with SpringConstraint, `#Weight` brick, `#GRAVCOMP` gravity compensation, flip gyro).
- Drive's electric torque curve, RPM/flywheel model, automatic gearbox, clutch, TCS, ABS, differential, brake/handbrake forces, steering with speed decay and counter-steer.
- Tires/Simulated + Friction/Server: slip stress, skid-mark trails (texture 14987871952), smoke (built-in smoke_main.dds), screech (2458731104).
- Sound ids: transmission whine 406864489 (used as the EV motor whine), shift 115081054169943, wind 188608071.
