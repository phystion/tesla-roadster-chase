-- map-expansion/20_terrain.lua: the south sea and the island (W.Slabs, W.sdf, W.height) by City 2's tile writer
-- (city2/20_terrain.lua) in its new-terrain mode (W.TerrainRecord): a tile that holds terrain today is never written,
-- the tiles written are recorded in ServerStorage.MXRemoved.Terrain and "undo" clears exactly those.
--   mode "count" (tiles by kind, how many hold terrain today, the heights' cost; writes nothing) | "apply" (in the
--   background: _G.MX_Terrain) | "undo" (the recorded tiles back to nothing, in the background)
local C, mode = ...
assert(mode == "count" or mode == "apply" or mode == "undo", "mode: count | apply | undo")
return C.city2("20_terrain.lua", mode)
