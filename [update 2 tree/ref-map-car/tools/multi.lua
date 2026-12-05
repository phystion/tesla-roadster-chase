-- ref-map-car/tools/multi.lua: several measure.lua calls in one job. opts = { { ...measure opts... }, ... }
local G, list = ...
local out = {}
for i, o in list do
	out[#out + 1] = "== " .. i .. " " .. tostring(o.mode)
	out[#out + 1] = tostring(G.load("tools/measure.lua", G, o))
end
return table.concat(out, "\n")
