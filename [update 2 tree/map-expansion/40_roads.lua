-- map-expansion/40_roads.lua: the region's roads laid by City 2's road layer (city2/40_roads.lua) from its layout into
-- Map.Roads.<W.root> (MXSouth, MXMain), the ground-level decks casting no shadow. Run after 10_clear.lua (its lamp
-- culling under the raised decks then finds nothing) and 20_terrain.lua (piers stand on the ground or the sea floor; the
-- ground under the level decks is lowered 1.2 by the layer's terrain cap, under the raised ones never).
--   mode "dry" (what it would lay; nothing written) | "apply" (in the background: _G.MX_Roads; a chain's name after the
--   mode lays that chain alone, e.g. south's "HaloBridgeStub0") | "undo" (Map.Roads.<W.root> gone; the ground lowered
--   under the decks stays so)
local C, mode, only = ...
if mode == "apply" then
	C.noGroundShadows = true
	return C.city2("40_roads.lua", only or C.rootName)
elseif mode == "undo" then
	local f = C.map.Roads:FindFirstChild(C.rootName)
	C.waypoint("Before " .. C.label .. " roads (undo)")
	if f then f:Destroy() end
	C.waypoint(C.label .. " roads (undo)")
	return if f then "Map.Roads." .. C.rootName .. " removed" else "nothing to remove"
end
assert(mode == "dry", "mode: dry | apply | undo")
local W = C.world()
local sum = {}
for _, ch in W.Chains do
	local key = ch.kind .. (if ch.raised then " (raised)" else "")
	local s = sum[key] or { chains = 0, segments = 0, studs = 0 }
	s.chains += 1
	s.segments += #ch.pts - 1
	for i = 2, #ch.pts do s.studs += (ch.pts[i] - ch.pts[i - 1]).Magnitude end
	sum[key] = s
end
local out = { ("DRY RUN: %d chains into Map.Roads.%s (it exists now: %s)"):format(#W.Chains, C.rootName, tostring(C.map.Roads:FindFirstChild(C.rootName) ~= nil)) }
for key, s in sum do table.insert(out, ("  %s: %d chains, %d segments, %.0f studs"):format(key, s.chains, s.segments, s.studs)) end
return table.concat(out, "\n")
