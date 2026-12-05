# Contract A: the frame of stage 1 (layout data, land and sea, roads, road data, border, checks)

You write Luau builder scripts for Roblox Studio. You do NOT run them: the planning session reads every line, runs them
in Studio itself and fixes what running shows. So write code that is correct by reading, small, and plain.

Project root: `C:\Users\physt\Desktop\Roblox Games\Fast Games\Roadster Escape` (game "Tesla Roadster Chase").
Work folder: `[update 2 tree\map-expansion\`. **Read first, in this order:** `STAGE1.md` (the design: every number you
build), `NOTES.md` (the user's words, gate G1), `PLAN.md`; then the City 2 builders you reuse, all of each:
`[update 2 tree\city2\common.lua`, `layout.lua`, `10_clear.lua`, `20_terrain.lua`, `40_roads.lua`, `60_world.lua`,
`62_traffic.lua`, `70_wall.lua`, `90_check.lua`; `build\map\bounds.lua`, `build\map\edgeblock.lua`; in
`build\map\lib.lua` the functions those use. `tools\g1_network.py` shows the grid and ring geometry already used for
the traffic gate (your layout must give the same network: same node places, same chain split).
`CLAUDE.md` in the root is 1.5 MB: never read it whole; grep it if you need a fact.

## Rules that hold for everything
- **Touch only:** new files in `[update 2 tree\map-expansion\` named below, and the three City 2 files listed under
  "Allowed edits". Nothing in `src\`, `build\`, `CLAUDE.md`, memory, or any other folder. No Studio calls at all (no
  MCP Studio tool, read or write): another session is working in that Studio. No git. No agents of your own.
- **Reuse, never copy:** the game has one road layer (`city2\40_roads.lua`), one lamp (`C.lamp`), one terrain tile
  writer, one bounds wall. If you need them to do something new, add a backward-compatible option (default = today's
  behaviour, byte-for-byte the same output for City 2's own layout) and say so in your report. Do not write a second
  road layer, lamp, barrier or paint routine.
- Every builder: runs only in edit mode; refuses any place but the main one (PlaceId 122379697375766) with
  `_G.MX_MAIN == true` set by the runner, or a local copy named `mapx.rbxl`; has modes `"dry"` (counts and what it
  would move, writes nothing), `"apply"`, `"undo"`; is re-runnable (apply twice = the same place); sets a
  ChangeHistory waypoint before and after; long jobs run in a `task.spawn` with progress in a `_G.MX_<Name>` table
  (`phase`, `done`, `total`, `finished`, `err`, `report`) and yield every 0.15 s of work, as City 2's do.
- Whatever a builder moves out of the map goes to `ServerStorage.MXRemoved.<name>` with attribute `MXParent` (its old
  parent's full name), and undo puts it back. Nothing is destroyed that it did not make.
- Everything it makes carries attribute `MX = "south"` (parts in shared folders such as `Map.Bounds`) or lives in its
  own folder (`Map.Roads.MXSouth`, `Map.MXLand`), so undo and re-run find exactly their own work.
- Parts: anchored, `CanTouch = false`, Smooth surfaces (never the default studs), `CastShadow = false` on flat
  ground-level and small parts, no Neon material, fewest parts (merge straight runs). No overlapping coplanar faces:
  two surfaces that meet are trimmed square or sit 0.04 apart.
- No emoji or non-ASCII characters in any file. Luau with type annotations where City 2's files have them. Comments
  say why, not what; no dead code, no options nobody uses, no second way to do one thing.

## Files to write
1. **`common.lua`**: as `city2\common.lua`, for this folder: the place guard above, `C.BASE` = this folder,
   `C.rootName` default `"MXSouth"`, `C.landRoot()` = `Map.MXLand`, `C.removed(name)` under `ServerStorage.MXRemoved`,
   `C.lamp` etc. NOT copied: load City 2's common and wrap it if you can do so cleanly (its asserts run at load, so
   you will most likely have to add one backward-compatible switch to `city2\common.lua`: allowed), else say why not.
   `C.city2(path, ...)` runs a City 2 builder with THIS `C` (so `C.world()` is this folder's layout).
2. **`layout.lua`**: stage 1 as data in City 2's layout shape (`W.TOP`, `W.SURF`, `W.SEA`, `W.FLOOR`, `W.Slab` or a
   list of slabs, `W.sdf`, `W.height(x, z) -> (y, material)`, `W.Chains`, `W.Signals`, `W.Bounds`, `W.OldBounds`,
   `W.Existing`, `W.roadLevel`, `W.bench`, `W.roadGap`), holding exactly STAGE1.md: the island's shape and beach, the
   ring, the grid (avenues as one chain each through every crossing; each street split into one chain per block
   between two avenues, trimmed at both ends, so no two decks overlap; the links), the two bridges with their height
   profiles, the no-traffic end pieces as their own chains (`traffic = false`), the border polyline (`W.Border`), the
   city's data for the other contract:
   `W.CityC = { tag = "C", box = { x0, z0, x1, z1 }, ring = { x0 = 5500, z0 = 6400, x1 = 11000, z1 = 8900, r = 600 },
   xs = { ... 11 }, zs = { ... 5 }, wideX = { [4] = true, [8] = true }, wideZ = { [3] = true }, widths = { wide = 52,
   narrow = 36 }, sidewalk = { wide = 14, narrow = 12 }, ground = W.SURF }` (indexes 1-based).
   Node names: `MXC_...` for the city, `MXCB_nn` for the Coast Bridge, `MXHB_nn` for the Halo Bridge, `MXCR_nn` for
   the ring; the existing nodes C150 and C2BS_33 by their own names (`W.Existing`). Each chain carries what
   `60_world` needs to write it (`sidewalk`, `district = "CityC"` on the city's streets).
3. **`10_clear.lua`**: what stands in the bridges' beds: the pines / trees whose trunks lie within the Coast Bridge's
   deck + 12 on land, the Coast highway's outer barrier pieces and lamp where the bridge leaves it (the deck starts
   where it clears the Coast deck: compute it, do not hard-code 250), the beltway's outer barrier within 52 of x 8,900
   and its lamp if it stands there. Moves, never destroys. "dry" lists each thing with its path and place.
4. **`20_terrain.lua`**: the sea and the island per STAGE1.md, with City 2's tile writer logic (reuse it by running
   `city2\20_terrain.lua` with this `C` if its hard-coded parts allow; else the smallest generalisation of that file).
   Never rewrites a tile that holds solid ground today (read before writing). "count" mode returns tiles by kind and
   an estimate; "apply" in the background; "undo" clears only what it wrote (keep a record of the tiles written in a
   ModuleScript or attributes under `ServerStorage.MXRemoved`).
5. **`40_roads.lua`**: runs City 2's road layer on this layout (root `MXSouth`). Needs from that file (add as
   options with today's values as defaults): the pier spacing (`ch.pierStep`, default 72), the pier depth for water
   (a pier stands on the SEA FLOOR: the ray must reach it through 80 studs of air and 19 of water; terrain rays there
   use `IgnoreWater`), the progress table's name and the waypoint's label from `C`, and no terrain cap under bridge
   decks. Check its lamp culling and `Bayline.Joints` lines do nothing here.
6. **`60_world.lua`**: `"net"` writes this layout's nodes and chains into `ReplicatedStorage.Shared.RoadNetwork` as
   a marked block `-- MX SOUTH BEGIN` .. `-- MX SOUTH END` right after `-- CITY2 END` (every old edge keeps its
   index), the new `WorldBounds`, the `Signals` list with this plan's names appended (old names keep their places:
   a junction's place in the list sets its lights' offset); `"net-undo"` takes it all out. Chains with `sidewalk` /
   `district` write those options (see how `chain()` in `src\Shared\RoadNetwork.lua` takes them; Uptown's chains
   show the form). The result must compile (loadstring) before it is written, as City 2's does.
   `"traffic"` / `"traffic-undo"`: `ChaseConfig.Traffic.MaxCars` 900 <-> 1600 (City 2's `62_traffic.lua` way).
   Prefer generalising `city2\60_world.lua` by options over a second copy.
7. **`70_border.lua`**: STAGE1.md's border: the unseen walls and the visible sea wall along `W.Border`, the old south
   bound's pieces moved out, Map attributes WorldMin / WorldMax, in `Map.Bounds` (attribute `MX`) and
   `Map.EdgeWall` (the visible wall: the game's WallFaces never climbs that folder). Undo restores all.
8. **`90_check.lua`**: modes `"road"` (surface samples along every chain: the deck within 0.3 of the node line, a
   car box 8 x 5 x 16 free over it; 0 expected), `"net"` (every chain end reached from node D1 = Downtown, the
   farthest with its length), `"border"` (walk `W.Border`: no gap wider than 2 between consecutive unseen walls, none
   shorter than 1,020), `"count"` (parts / lights / SurfaceGuis per folder made, and within 1,024 of the island's
   middle and of each ring corner). City 2's `90_check.lua` has the first two: reuse.

## Allowed edits outside this folder
`[update 2 tree\city2\common.lua`, `40_roads.lua`, `60_world.lua`, `20_terrain.lua`, `90_check.lua`: only options
whose defaults leave City 2's behaviour unchanged. Before editing one, copy it to
`[update 2 tree\map-expansion\pre\city2\<name>` (the undo).

## Done means
Every file above exists, reads cleanly top to bottom, and follows the rules. `reports\A.md` in the work folder holds:
what each file does in two lines; every option you added to a City 2 file and why its default is safe; every
assumption you could not check without Studio (name the line); the order to run the builders in with their modes;
what you were asked for and did not do, plainly. Then stop: do not build anything else.
