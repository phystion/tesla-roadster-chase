-- tools/z3b_layout_dump.luau (contract Zb / Z3b, 2026-11-23): loads a region layout (layouts/south.lua or south_z3b.lua)
-- OFFLINE with Lune's real Roblox datatypes, the way layout.lua does in Studio, and writes what the Z3b tools need as JSON:
-- every chain with all its options and points, the slip rows, the junctions with lights, the grids (functions dropped),
-- the spots, the map's road names, W.Z3b's plain data when the layout has it, and the layout's own W.sdf / W.height /
-- W.roadGap sampled on a grid over Coral Key's west (8 studs) so Python can test ground and clearances without a copy of
-- them. (Modelled on contract Z1's tools/z1_layout_dump.luau; its sample box is Neon Harbor's.)
--   lune run tools/z3b_layout_dump.luau <layout.lua> <out.json> [step]
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local process = require("@lune/process")

local path, out = process.args[1], process.args[2]
local STEP = tonumber(process.args[3] or "8") or 8
assert(path and out, "usage: lune run tools/z3b_layout_dump.luau <layout.lua> <out.json> [step]")

local genv = getfenv(1)
local env = setmetatable({ Vector3 = roblox.Vector3, CFrame = roblox.CFrame, Color3 = roblox.Color3, _G = {} }, { __index = genv })
local src = fs.readFile(path)
local ok, fnOrErr = pcall(luau.load, src, { debugName = path, environment = env })
assert(ok, "compile: " .. tostring(fnOrErr))
local W = fnOrErr()

local function plain(v: any, seen: { [any]: boolean }?): any
	local t = typeof(v)
	if t == "Vector3" then
		return { v.X, v.Y, v.Z }
	elseif t == "CFrame" then
		return { v.Position.X, v.Position.Y, v.Position.Z }
	elseif t == "Color3" then
		return { v.R, v.G, v.B }
	elseif t == "table" then
		seen = seen or {}
		if seen[v] then return "<cycle>" end
		seen[v] = true
		local o = {}
		if #v > 0 then
			for i, x in ipairs(v) do
				local p = plain(x, seen)
				if p ~= nil then o[i] = p end
			end
			for k, x in pairs(v) do
				if type(k) ~= "number" then
					local p = plain(x, seen)
					if p ~= nil then o[tostring(k)] = p end
				end
			end
		else
			for k, x in pairs(v) do
				local p = plain(x, seen)
				if p ~= nil then o[tostring(k)] = p end
			end
		end
		seen[v] = nil
		return o
	elseif t == "function" or t == "userdata" or t == "thread" then
		return nil
	end
	return v
end

local chains = {}
for _, ch in W.Chains do table.insert(chains, plain(ch)) end
local dump = {
	region = W.root, chains = chains, slips = plain(W.Slips), signals = plain(W.Signals), grids = plain(W.Grids), spots = plain(W.Spots),
	existing = plain(W.Existing), bounds = plain(W.Bounds), mapRoads = plain(W.Map and W.Map.roads), z3b = plain(W.Z3b),
}
-- the layout's own ground: x 4,600 .. 6,600, z 4,700 .. 7,400 (Coral Key's west, its ring and the verge), every STEP
do
	local box = { x0 = 4600, x1 = 6600, z0 = 4700, z1 = 7400, step = STEP }
	local rows = {}
	for z = box.z0, box.z1, box.step do
		local row = {}
		for x = box.x0, box.x1, box.step do
			local h, m = W.height(x, z)
			local g = W.roadGap(x, z)
			table.insert(row, { math.floor(h * 1000 + 0.5) / 1000, m, if g == math.huge then 9999 else math.floor(g * 100 + 0.5) / 100 })
		end
		table.insert(rows, row)
	end
	dump.field = { box = box, rows = rows }
end
fs.writeFile(out, serde.encode("json", dump, false))
print(("dumped %s: %d chains, %d slips, %d signals -> %s"):format(path, #W.Chains, #W.Slips, #W.Signals, out))
