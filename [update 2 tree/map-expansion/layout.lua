-- map-expansion/layout.lua: the region switch. One set of builders builds any region of the map expansion: the one
-- _G.MX_REGION names ("south" when it is unset: stage 1, exactly as before). This runs layouts/<region>.lua with this
-- folder's C and returns its W with W.region set; common.lua loads it once per run (C.world()) and takes the region's
-- names from it (W.root, W.label, W.tag), so no builder names a region itself.
local C = ...
local region = _G.MX_REGION or "south"
local W = C.load("layouts/" .. region .. ".lua", C)
W.region = region
return W
