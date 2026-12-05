--!nocheck
-- tools/z4b_layout_dump.luau (contract Z4b, 2026-11-23): loads an east layout (layouts/east.lua or layouts/east_z4b.lua)
-- OFFLINE with Lune's real Roblox datatypes, as layout.lua does in Studio, and writes everything a checker needs as JSON:
-- every chain with all its options and points, the slip rows, the junctions with lights, the grids (functions dropped),
-- the spots, the map's road names, W.Z4b when the layout has it, and the layout's own ground (W.height, W.sdf, W.roadGap)
-- sampled on a grid over the district and round it (8 studs; `step` to change) so Python can draw and test it.
--   lune run tools/z4b_layout_dump.luau <layout.lua> <out.json> [step]
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local process = require("@lune/process")

local path, out = process.args[1], process.args[2]
local step = tonumber(process.args[3] or "8") or 8
assert(path and out, "usage: lune run tools/z4b_layout_dump.luau <layout.lua> <out.json> [step]")

local genv = getfenv(1)
local env = setmetatable({ Vector3 = roblox.Vector3, CFrame = roblox.CFrame, Color3 = roblox.Color3, _G = {} }, { __index = genv })
local src = fs.readFile(path)
local ok, fnOrErr = pcall(luau.load, src, { debugName = path, environment = env })
assert(ok, "compile: " .. tostring(fnOrErr))
local t0 = os.clock()
local W = fnOrErr()
local loadTime = os.clock() - t0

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
	source = path, loadSeconds = loadTime, region = W.root, chains = chains, slips = plain(W.Slips), signals = plain(W.Signals), grids = plain(W.Grids),
	spots = plain(W.Spots), existing = plain(W.Existing), profiles = plain(W.Profiles), bounds = plain(W.Bounds),
	mapRoads = plain(W.Map and W.Map.roads), z4b = plain(W.Z4b),
}
-- the ground: W.height (and its material), W.sdf, W.roadGap on a grid over the district and round it
do
	local box = { x0 = 15600, x1 = 17480, z0 = -1720, z1 = 2080, step = step }
	local rows = {}
	local mats = {}
	local matIndex = {}
	for z = box.z0, box.z1, box.step do
		local row = {}
		for x = box.x0, box.x1, box.step do
			local h, m = W.height(x, z)
			if not matIndex[m] then
				table.insert(mats, m)
				matIndex[m] = #mats
			end
			local g = W.roadGap(x, z)
			table.insert(row, { math.floor(h * 100 + 0.5) / 100, matIndex[m], if g > 1e6 then 9999 else math.floor(g * 10 + 0.5) / 10 })
		end
		table.insert(rows, row)
	end
	dump.field = { box = box, rows = rows, mats = mats }
end
fs.writeFile(out, serde.encode("json", dump, false))
print(("dumped %s: %d chains, %d slips, %d signals, loaded in %.2f s -> %s"):format(path, #W.Chains, #W.Slips, #W.Signals, loadTime, out))
