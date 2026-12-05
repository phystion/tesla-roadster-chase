# RoadsterKit: the Tesla Roadster as one drop-in folder

**Add the car to a new map**
1. Drag `RoadsterKit.rbxm` into Studio and put the `RoadsterKit` folder in **ServerScriptService**.
2. (Optional) Make a part named `RoadsterSpawn` where the car should start; its front face is the car's nose. Several parts = one per player in turn. With none, the kit uses the map's SpawnLocation, or finds drivable ground by itself.
3. Press Play. You spawn seated in the Roadster: same handling, camera, sounds, BOOST, FLY and wall ride as in the game.

**Controls** W A S D drive, Left Shift BOOST, Space FLY (twice = flip), V first / third person, Backspace flip the car upright, R back to the spawn. Controller and touch as in the game.

**Settings** Select the `RoadsterKit` folder; they are its Attributes in the Properties panel. None has to be set.
- `StockCar` false: fully upgraded, 191 studs/s. true: the stock car, 120.
- `Hud` true: speed, BOOST / FLY, touch pedals and steering, RESPAWN.
- `Boost`, `Fly`, `WallRide` true: switch an ability off with false.
- `RespawnKey` "R": any key name.
- Only if the kit guesses the map wrong, add: `WorldMin` / `WorldMax` (Vector3, the playable box), `FloorY` (number: below it the car is put back), `CeilingY` (number: how high FLY goes).

**What it works out by itself** the map's size (leave it and the car is put back), the floor under the lowest solid part, the flight ceiling 400 studs over the highest, and the last place the car stood on its wheels: falling under or off the map puts it back there.

**Remove it** Delete the `RoadsterKit` folder (and your `RoadsterSpawn` parts). Nothing else is saved in the place: everything it sets up exists only while the game runs.

**What to expect**
- The car drives on whatever is solid (CanCollide). On maps made of thin invisible colliders under picture meshes it drove 260 studs/s without falling through in our tests, but anything with no collider (grass beside an elevated road, a visual-only street) is a hole: drive off and you are put back.
- Wall ride takes any solid wall 9+ studs tall, also a road's sound wall. Turn `WallRide` off if that carries you off the road.
- It will not start if the place already has `ReplicatedStorage.Shared`, `ReplicatedStorage.Remotes`, `Workspace.Cars` or `Workspace.RideAssist` (the car's code uses those names), or inside Tesla Roadster Chase itself. The Output window says which.
- Other people's maps often carry scripts that load remote code (admin kits, "AntiCollide"). The kit does not touch them; check them before you press Play.
- A new map can be checked by code: in a Studio test run `require(game.ReplicatedStorage.RoadsterKitClient.Controllers.KitSelfTest).start()` on the client; `.report()` gives 0-100, top speed, falls.
