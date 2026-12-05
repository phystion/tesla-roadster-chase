-- tools/z1_layout_dump.luau (contract Z1, 2026-11-22): loads a region layout (layouts/<region>.lua) OFFLINE with Lune's
-- real Roblox datatypes, the way layout.lua does in Studio (no C needed by the region layouts), and writes everything a
-- checker needs as JSON: every chain with all its options and points, the slip rows, the junctions with lights, the
-- grids (functions dropped), the spots, the map's road names and Z1's structure data (W.Z1) when the layout has it.
--   lune run tools/z1_layout_dump.luau <layout.lua> <out.json>
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local process = require("@lune/process")

local path, out = process.args[1], process.args[2]
assert(path and out, "usage: lune run tools/z1_layout_dump.luau <layout.lua> <out.json>")

local genv = getfenv(1)
local env = setmetatable({ Vector3 = roblox.Vector3, CFrame = roblox.CFrame, Color3 = roblox.Color3, _G = {} }, { __index = genv })
local src = fs.readFile(path)
local ok, fnOrErr = pcall(luau.load, src, { debugName = path, environment = env })
assert(ok, "compile: " .. tostring(fnOrErr))
local W = fnOrErr()

-- plain data from anything (Vector3 -> { x, y, z }; functions dropped; cycles cut)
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
		local isArray = #v > 0
		local o = {}
		if isArray then
			for i, x in ipairs(v) do
				local p = plain(x, seen)
				if p ~= nil then o[i] = p end
			end
			-- (mixed tables: the named keys too)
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
for _, ch in W.Chains do
	table.insert(chains, plain(ch))
end
local dump = {
	region = W.root,
	chains = chains,
	slips = plain(W.Slips),
	signals = plain(W.Signals),
	grids = plain(W.Grids),
	spots = plain(W.Spots),
	existing = plain(W.Existing),
	profiles = plain(W.Profiles),
	bounds = plain(W.Bounds),
	mapRoads = plain(W.Map and W.Map.roads),
	land = plain(W.Land),
	z1 = plain(W.Z1),
}
-- the layout's own ground and deck functions sampled where a checker needs them: W.sdf / W.height / W.roadGap on a grid
-- over the city box (24 studs), so Python can draw the land and test clearances without re-implementing them
do
	local box = { x0 = -15600, x1 = -9600, z0 = -3900, z1 = 300, step = 24 }
	local rows = {}
	for z = box.z0, box.z1, box.step do
		local row = {}
		for x = box.x0, box.x1, box.step do
			local h = W.height(x, z)
			table.insert(row, { math.floor(W.sdf(x, z) * 10 + 0.5) / 10, math.floor(h * 100 + 0.5) / 100 })
		end
		table.insert(rows, row)
	end
	dump.field = { box = box, rows = rows }
end
fs.writeFile(out, serde.encode("json", dump, false))
print(("dumped %s: %d chains, %d slips, %d signals -> %s"):format(path, #W.Chains, #W.Slips, #W.Signals, out))
