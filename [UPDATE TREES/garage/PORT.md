# Porting the garage building to the live place

Built and checked in `[UPDATE TREES\Admin abuse + garage.rbxl`. Nothing here is live and nothing is saved until the user saves that file.

## What changes

Only `Workspace.Map.Upgrade.TuningShop`. **No script is touched.** `GarageZones` / `GarageZone` are not touched. No uploads.

Removed by name: `Window`, `BayFrame`, `RoofStripe`, `Wrench`, `BackGlow`, `CeilingLight`, `PadEdge`.

Kept as they are, same size, place and collision: `Apron`, `Curb`, `WallBack`, `WallNorth`, `WallSouth`, `FrontLeft`, `FrontRight`, `Header`, `Roof`, `Floor`, `Pad`, `LiftPost`, `ApronLamp`.
- `WallNorth`, `WallSouth`, `FrontLeft`, `FrontRight`, `LiftPost`: Transparency 1, collision only.
- `WallBack`, `Header`, `Roof`, `Floor`: colour only. Materials stay, so tyres read what they always read.
- `Pad`: material and colour only (Rubber, RGB 56 60 68). CanCollide, CanTouch and CanQuery are off on it, so no tyre or ray reads it.

Added: folder `TuningShop.Skin` (110 parts: Walls, Band, Glazing, Portal, Canopy, Inside, PadEdge, RoofDeck, Skylight). Every part in it is CanCollide, CanTouch and CanQuery off.

## How (pick one)

**A. Run the builder (preferred: it keeps any hand edits to the shell).** In the live place's edit mode, through `execute_luau` or the command bar, run `build_garage.lua`. It is one file with no dependencies beyond `ReplicatedStorage.Shared.DriveConfig` and `Shared.AChassis.WallFaces`. The first line it returns ends with `ride faces same as before: true`: **if that says false, read the two strings it prints under it before going on.** Run on a fresh copy of `Upgrade_before.rbxm`, it came out identical to the place, part by part (re-checked 2026-11-04 after the lighting change: 216 instances, in a scratch place; the one difference was the canopy lamp's on / off, which I had switched there and the game switches at night). It sets undo waypoints "Before garage skin" and "Garage skin". Re-running throws `Skin` away and builds it again.

Over the project's file server:

```lua
loadstring(game:GetService("HttpService"):GetAsync("http://127.0.0.1:58761/%5BUPDATE%20TREES/garage/build_garage.lua", true), "=build_garage")()
```

**B. Import the model.** Delete `Workspace.Map.Upgrade`, import `Upgrade_after.rbxm` under `Workspace.Map`. Exported from the local copy on 2026-11-04 after the lighting change; the first version read back identical to the place, with tags, attributes and pivot. Overwrites any hand edit made to the shop in the live place since this copy was taken. The look before the lighting change is `superseded\Upgrade_after_first_look.rbxm`.

`Upgrade_before.rbxm` is the shop as this copy had it: compare the live shop with it first. A piece renamed or added by hand there stays where it is and may show through.

## Map passes after it

**None.** The collision boxes didn't move, so `RideFaces` comes out byte-identical (the builder re-runs `WallFaces.analyse` and compares), and `check_overlaps.lua` finds no flat overlap in the shop except `Arm` / `Head` inside the two `ApronLamp`s (props, `overlaps.lua` skips them, not changed). Run `check_overlaps.lua` after the port if you like: it changes nothing.

**After a full map rebuild** (`home.lua` makes the old shop again; it was not changed):
1. Run the usual passes.
2. Run `build_garage.lua` **last, after `finish.lua`**. `finish.lua` tags every Light under the map `NightLight`, which would turn the hall's eight lamps off by day and leave the hall dark. If it did run after, remove that tag from the lights in the `Lamp` attachments under `Skin.Inside.LedLine`; the canopy's lamp and the two `ApronLamp`s are meant to have it.

`overlaps.lua` skips parts with Transparency 0.99 and up, so the collision-only walls are safe; `ridewalls.lua` doesn't need re-running, and re-running it does no harm.

## Undo

Ctrl+Z to "Before garage skin" in the same session, or delete `Workspace.Map.Upgrade` and import `Upgrade_before.rbxm`. Note it holds the old `GarageZone` too, with its tag.

## The one prop

**Kept: the user's decision, 2026-11-04 ("Keep the lift").** `Skin.Inside.Lift`: Creator Store model **10130240891** "### Car Lift" by l0rd_mem3 (verified, free, details say 0 scripts, 6,438 tris, 16 MeshParts; loaded with `game:GetObjects`, checked for scripts, anything not geometry deleted by the builder). It replaces the two red boxes and stands where they stood; the boxes stay as its collision, 18 apart, its posts within about 0.5 of them. It is about 85 % of the shop's triangles. **To drop it:** set `LIFT_ID` to 0 in the builder and re-run: the red boxes come back. If that account's assets are ever removed, the lift goes and only invisible boxes remain.

## The sign

The existing image `rbxassetid://90151392002149` (`MenuKit`'s `upgrades` icon, the chrome wrench and gauge on the shop's UPGRADES tab), on a SurfaceGui. If it ever stops loading the sign is blank, not broken.

## Cost, measured (solo test, Level21, everything else on the client hidden, same camera, day; the difference from an empty scene)

| | parts | triangles | draws | SurfaceGuis (UI draws) | lights on by day / at night |
|---|---|---|---|---|---|
| old, from the road | 44 | 540 | 8 | 96 (38) | 0 / 12 |
| new, from the road | 131 | 7,626 | 28 | 23 (21) | 8 / 11 (first version 2 / 5) |
| old, inside the bay | | 204 | 6 | (3) | |
| new, inside the bay | | 6,822 | 23 | (8) | |
| old, 240 studs away | | 648 | 8 | (40) | |
| new, 240 studs away | | 7,722 | 30 | (12) | |
| old, road, Level05 | | 540 | 12 | (38) | |
| new, road, Level05 | | 7,626 | 33 | (21) | |

Drawn from the road, parts plus SurfaceGuis: 46 draws before, 49 after. Measured at 131 parts; `RoofDeck` came after: +1 part, +12 tris, not measured again. Parts casting a shadow: 17 before, 21 after. `RenderFidelity` Automatic takes nothing off the lift at 240 studs. Shadow draws don't show in those frames (cached), so they aren't in the table.

**The lighting change added six lights and no parts or triangles.** None casts a shadow. 8 lamps against 2, same camera, in the scratch place below on this PC (Ryzen 9 5900X, RTX 2070 Super, other Studios open), 3 s windows in the order 2, 8, 8, 2, GPU ms: Level05 inside 0.59, 0.70, 0.75, 0.56; Level05 road 0.58, 0.50, 0.47, 0.57; Level21 inside 1.35, 1.39, 1.34, 1.44; Level21 road 1.16, 1.23, 1.22, 1.27. At most about 0.15 ms, inside the noise. No phone measured. The old shop had 12 lights at night.

## The pad's glare and the grey hall on phones (user, 2026-11-04: "Yes, fix both")

- **Glare:** `Pad` was SmoothPlastic under the lamps. Now Rubber, a little lighter. A soft sheen is left on high graphics.
- **Grey hall:** with the hall's lamps switched off at Level05 the hall is near black, so the sun isn't what reaches it. The two strong PointLights were the whole wash: below about level 5 they spread flat over walls, ceiling and floor. SpotLights keep their falloff there.
- **Now, all in `Lamp` attachments on the middle `LedLine`, none tagged `NightLight`, numbers at the top of the builder:** one weak PointLight (0.8, was two at 2.5), four SpotLights straight down over the floor (5), two along the hall at the side walls (0.7; at 5 the walls went pale on phones again), one behind the lift at the back wall (0.8, so the lift stays red at night).
- **Mean brightness, inside the bay, by day, same camera, before -> after (0-255):**

| | ceiling | side walls | back wall | floor | pad |
|---|---|---|---|---|---|
| Level05 | 74 -> 42 | 108, 113 -> 76, 79 | 118 -> 83 | 104-145 -> 95-119 | 68 -> 47 |
| Level21 | 35 -> 24 | 81, 46 -> 85, 35 | 169 -> 128 | 90-174 -> 117-147 | 113 -> 75 |

  These were read with the back wall's lamp at 0.9, the final 0.8 only lowers that wall a little. So high graphics are a little darker overall, the far walls most, and the floor is more even. The hall's sides by day are not improved; that wasn't asked.
- **Also better, not asked:** the lift no longer washes pale at night, on high or phone graphics.
- **How it was tried:** the Admin Abuse session held the test slot, so in a scratch place of only this model (a bare `.rbxlx` in its own Studio, closed after, with `Upgrade`, the place's Lighting children and `MaterialService.RoadsterEscape` imported, Lighting set from `DayNightConfig`'s Day and Night looks). `settings().Rendering.EditQualityLevel` sets the graphics level in edit mode. It reproduced this building's old Level05 and Level21 shots from the real test by eye. Restore it to `Automatic` after.

## Checked, in play (solo, tagged "garage", muted, stock car, a test driver)

These ran on the first lighting; collision is the same now: `ride faces same as before: true` in the local copy after the change, and `check_overlaps.lua` finds only the same two `ApronLamp` pieces.


- Through the bay at 81-104 studs/s with a wanted level: y 2.26-2.38, up.Y at least 0.9998, no lift or bump. The old shop: y 2.14-2.42, up.Y 0.9997.
- Heat 0: the garage opens (see below for fast cars). BACK puts the car on the pad facing out; full throttle out of the bay, y 2.27-3.07, up.Y at least 0.996 (the 3.07 is on the road, past the lot's edge; run on the build before the last look changes, same collision; old shop not measured for this).
- Climbing from outside: head-on over the top onto the roof on the front both sides of the door, the back, the north and south walls, the ribbed parts and both glass corners. The north and south runs had the curbs off in the test (below).
- Day, night, Level05, Level01: `shots\`. Sheet: `garage_before_after.jpg` (first lighting, in play with the car).
- **The new lighting, scratch place only, no map round it, no car:** day at Level01, 05, 08, 12, 21 inside; road at Level05 and 21 by day and night; chase and from-inside views at Level21. Sheet `glare_and_phone_fix.jpg`, shots `shots\fix_*`.

## Not checked

**The new lighting in a real test of the local copy: it's in that Studio, not yet played (the test slot was the Admin Abuse session's).** So not seen with the map round it, the car on the pad or the game's own effects. Also a real phone, a person driving, two players, the live place, cops inside the hall (their boxes didn't change), flicker by eye at a grazing angle beyond the shots.

## Found on the way, not changed (old map and scripts, not this building)

- **The shop can refuse a fast car.** `MenuController.checkShop` polls every 0.25 s and sends `EnterGarage` once; `VehicleService` re-checks where the server sees the car, which lags. On this build 6 of 14 runs at 53-90 studs/s were refused (logged: the server read x -226 and -232.1 where the zone with its margin starts at -234), 2 of 2 at 38-47 opened. Slower than that wasn't run, and the old shop wasn't run for this. By the code the screen then fades to black for 3 s, the car keeps going, and the client won't try again until the car has left the zone. Nothing in that path reads the building. A fix is a script change: not done, see the report.
- **The apron's north and south curbs stop a car dead coming off the grass** (58 studs/s to 0 at z 610, about 1.25 tall above the terrain there), so those two walls have only 20 studs of run-up from inside the apron. Same collision as before.

## Choices you may want to look at

- The portal (8 studs over the parapet, 2.5 proud of the front), the canopy (18 past the front, 16 over the ground) and the parapet have no collision, on purpose: solid ones would change the climbing. A car on the roof drives through the portal's back, a flying car through the canopy. The footprint on the ground is the old one; the model's box goes from 26 to 36 tall.
- The hall's eight lamps are on by day (not `NightLight`): without them the bay is near black by day, as in the old shop.
