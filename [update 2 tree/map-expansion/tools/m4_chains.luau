-- m4_chains.luau (contract M4, map names): every road CHAIN of Shared/RoadNetwork as data: its region block (the
-- generator's BEGIN / END markers), kind, edges, length, centre, box, mean height, traffic, under, and the name the REAL
-- UI/MapRoadNames gives it today (nameOf). Writes JSON for m4_names.py.
-- Run: lune run m4_chains.luau <project root> <MapRoadNames.lua path> <out.json>
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local serde = require("@lune/serde")
local roblox = require("@lune/roblox") :: any

local ROOT, MRN, OUT = process.args[1], process.args[2], process.args[3]
local src = fs.readFile(ROOT .. "/src/Shared/RoadNetwork.lua")

-- the block each chain is made in
local blockOf: { [string]: string } = {}
local block = "OLD"
for line in string.gmatch(src, "[^\n]+") do
	local b = string.match(line, "^%-%- ([%w ]+) BEGIN")
	if b then
		block = b
	elseif string.match(line, "^%-%- [%w ]+ END") then
		block = "OLD"
	else
		for name in string.gmatch(line, 'chain%("([^"]+)"') do
			blockOf[name] = blockOf[name] or block
		end
	end
end

local function typeofX(x: any): string
	return typeof(x)
end
local RN = luau.load(src, { debugName = "RoadNetwork", environment = { Vector3 = roblox.Vector3, CFrame = roblox.CFrame, typeof = typeofX, warn = function() end } })()

-- the real MapRoadNames' nameOf (its NAMES, COLNAME, ROWNAME), loaded with a stand-in UIKit
local mrnSrc = fs.readFile(MRN)
local stubScript = { Parent = { WaitForChild = function(_, n)
	return n
end } }
local MapRoadNames = luau.load(mrnSrc, { debugName = "MapRoadNames", environment = {
	script = stubScript,
	game = { GetService = function()
		return {}
	end },
	require = function()
		return { F = { body = "body" }, optional = function()
			return RN
		end }
	end,
	typeof = typeofX, Vector2 = roblox.Vector2, Color3 = roblox.Color3, UDim2 = roblox.UDim2, Instance = {},
} })()

local chains: { [string]: any } = {}
local order = {}
for i, e in RN.Edges do
	local a, b = e.a or e[1], e.b or e[2]
	local A, B = RN.Nodes[a], RN.Nodes[b]
	if A and B then
		local key = e.road or "?"
		if key == "City" then
			key = "City:" .. (MapRoadNames.nameOf(e) or "?")
		end
		local c = chains[key]
		if not c then
			c = { road = e.road, key = key, kind = e.kind or "road", n = 0, len = 0, sx = 0, sz = 0, sy = 0, x0 = 1e9, z0 = 1e9, x1 = -1e9, z1 = -1e9,
				traffic = e.traffic ~= false, under = e.under == true, block = blockOf[e.road] or "OLD", name = MapRoadNames.nameOf(e), width = e.width }
			chains[key] = c
			table.insert(order, key)
		end
		local l = (B - A).Magnitude
		c.n += 1
		c.len += l
		c.sx += (A.X + B.X) / 2 * l
		c.sz += (A.Z + B.Z) / 2 * l
		c.sy += (A.Y + B.Y) / 2 * l
		c.x0 = math.min(c.x0, A.X, B.X)
		c.z0 = math.min(c.z0, A.Z, B.Z)
		c.x1 = math.max(c.x1, A.X, B.X)
		c.z1 = math.max(c.z1, A.Z, B.Z)
		if e.kind ~= c.kind then
			c.mixed = true
		end
	end
end
local out = {}
for _, key in order do
	local c = chains[key]
	local l = math.max(c.len, 1e-6)
	table.insert(out, {
		key = c.key, road = c.road, kind = c.kind, n = c.n, len = math.floor(c.len + 0.5), cx = math.floor(c.sx / l + 0.5), cz = math.floor(c.sz / l + 0.5),
		y = math.floor(c.sy / l * 10 + 0.5) / 10, box = { c.x0, c.z0, c.x1, c.z1 }, traffic = c.traffic, under = c.under, block = c.block, name = c.name,
		width = c.width,
	})
end
fs.writeFile(OUT, serde.encode("json", out))
local named, total = 0, 0
for _, c in out do
	total += 1
	if c.name then
		named += 1
	end
end
print(("m4_chains: %d chains, %d with a name today -> %s"):format(total, named, OUT))
