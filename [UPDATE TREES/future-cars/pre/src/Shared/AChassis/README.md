# Shared/AChassis: vetted A-Chassis port (vendor code)

**Origin:** "DP VEXA Chassis.rbxl" (`D:\[Roblox Dev\Asset Packs\Car Packs\A-Chassis System\`), an
A-Chassis 6.x driving kit (Tune renamed `ECT`, Initialize `ECT/ChassisLoadHandler`, Interface `ECI`,
Drive `ECI/Drive`). Vetted offline on 2026-10-20: no backdoor, no remote requires, no obfuscation.
Full report: `build/extract/dpvexa/VETTING.md` (sources mirrored next to it).

No DP VEXA instance or script is inserted into the place. These modules are rewrites of the
algorithms so they fit Roadster Escape's conventions (no characters, no seats, server authority
over spawning, owner-client physics):

| Module | Runs on | Ported from |
|---|---|---|
| `Units` | both | `ReplicatedStorage.Modules.Units` (unchanged) |
| `Tune` | both | S14 `ECT` tune, retuned for the Roadster (AWD, GravComp 90) + upgrade mapping; since 2026-10-20 an 8000 rpm 6-speed from `Shared/CarFeelConfig` |
| `Build` | server (VehicleService) | `ECT/ChassisLoadHandler`: wheel rig, steering, motors, swing-arm suspension, weight brick, gravity compensation, flip gyro |
| `Drive` | owner client (DriveController) | `ECT/ECI/Drive`: drivetrain, gearbox, TCS/ABS/diffs, brakes, steering |
| `Tires` | every client (TireFxController) | `Init/Modular/Tires` (Simulated + Friction/Server): skid marks, smoke, screech |
| `Arcade` | owner client (DriveController) | ours: rockets, air roll, Stick surfaces, downforce, crash handling, flip recovery |

Sound ids reused from the kit: 406864489 (transmission whine, used as the EV motor whine),
115081054169943 (shift), 2458731104 (tyre screech), 4471836491 (body/road noise), skid texture 14987871952.

2026-10-20 feel pass: the engine is a layered combustion sound per engine tier (EngineSoundController,
ids in `Shared/CarFeelConfig`); the motor whine 406864489 is no longer used. Tyre marks are pooled
decals, tyres are in collision group `CarWheels`, and Drive has a wheel safety net (see CLAUDE.md, Car feel).
