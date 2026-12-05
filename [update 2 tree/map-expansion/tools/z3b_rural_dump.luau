-- tools/z3b_rural_dump.luau (contract Zb / Z3b, 2026-11-23): the rural region's side roads round Coral Key (layouts/rural.lua,
-- read only): every chain with a point within 2,600 of Sea Fan's middle, as [[x, z], ...] lists, for tools/z3b_check.py's
-- parts count (contract X built them after the place's local copy was saved).
--   lune run tools/z3b_rural_dump.luau tools/z3b_data/rural_chains.json
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local process = require("@lune/process")
local genv = getfenv(1)
local env = setmetatable({ Vector3 = roblox.Vector3, CFrame = roblox.CFrame, Color3 = roblox.Color3, _G = {} }, { __index = genv })
local W = luau.load(fs.readFile("layouts/rural.lua"), { debugName = "layouts/rural.lua", environment = env })()
local out = {}
for _, ch in W.Chains do
	local near = false
	for _, p in ch.pts do
		if (p.X - 5600) ^ 2 + (p.Z - 6050) ^ 2 < 2600 * 2600 then near = true end
	end
	if near then
		local list = {}
		for _, p in ch.pts do table.insert(list, { math.floor(p.X * 10 + 0.5) / 10, math.floor(p.Z * 10 + 0.5) / 10 }) end
		table.insert(out, list)
		print(ch.name, #ch.pts)
	end
end
fs.writeFile(process.args[1], serde.encode("json", out, false))
