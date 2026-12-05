--!nocheck
-- Contract T1 (tunnels and an underground system, PLAN ONLY), offline (Lune), read only: everything the plan is drawn and
-- checked from, as one JSON file.
--   lune run tools/t1_dump.luau <out.json>
-- What it holds:
--   regions.<r>: every standing layout as layout.lua loads it today (layouts/<r>.lua: the districts are in them): chains
--     (points with their heights), grids, bounds, land, spots, W.Tunnels, and each district's / structure's own tables
--     (W.Z1, Z1b, Z2, Z2b, Z3b, Z4b) without functions and without the bulky ones (sidewalk pieces, kerb lines, bays, trees);
--   roads: src/Shared/RoadNetwork.lua as it stands (nodes, edges, chains, signals, WorldBounds, SeaLevel);
--   places: src/Shared/Missions/Places.lua (quest people, courses, zones), BankHeist.Places, Activities.Places.
-- Reuses contract X's loader (tools/x_lib.luau), unchanged.
local fs = require("@lune/fs")
local serde = require("@lune/serde")
local process = require("@lune/process")
local luau = require("@lune/luau")
local L = require("./x_lib")
local out = process.args[1]
assert(out, "lune run t1_dump.luau <out.json>")

local SKIP = { Trees = true, Rocks = true, grid = true, kerb = true, bays = true, trees = true, walks = true, benches = true,
	Chains = true, Slabs = true, Beds = true, Map = true, Profiles = true, Existing = true, Seam = true }
local function san(v, depth, seen)
	local t = typeof(v)
	if t == "Vector3" then
		return { v.X, v.Y, v.Z }
	elseif t == "CFrame" then
		local p, l, r = v.Position, v.LookVector, v.RightVector
		return { cf = { p.X, p.Y, p.Z, l.X, l.Y, l.Z, r.X, r.Y, r.Z } }
	elseif t == "number" then
		if v ~= v or v == math.huge or v == -math.huge then
			return tostring(v)
		end
		return v
	elseif t == "string" or t == "boolean" then
		return v
	elseif t == "EnumItem" then
		return tostring(v)
	elseif t == "Color3" then
		return { v.R, v.G, v.B }
	elseif t == "table" then
		if depth > 8 then
			return "{...}"
		end
		if seen[v] then
			return "<cycle>"
		end
		seen[v] = true
		local o = {}
		local n = #v
		local isArr = n > 0
		for k in v do
			if type(k) ~= "number" or k < 1 or k > n or k % 1 ~= 0 then
				isArr = false
				break
			end
		end
		if isArr then
			for i = 1, n do
				local s = san(v[i], depth + 1, seen)
				o[i] = if s == nil then false else s
			end
		else
			for k, x in v do
				if type(x) ~= "function" and not (depth <= 1 and SKIP[tostring(k)]) and not SKIP[tostring(k)] then
					local s = san(x, depth + 1, seen)
					if s ~= nil then
						o[tostring(k)] = s
					end
				end
			end
		end
		seen[v] = nil
		return o
	end
	return nil
end

local world = { regions = {}, roads = {}, places = {} }
for _, r in { "south", "main", "west", "east", "sky", "rural" } do
	local ok, w = pcall(L.load, r)
	if not ok then
		print("FAILED to load " .. r .. ": " .. tostring(w))
		continue
	end
	local chains = {}
	for _, ch in w.Chains or {} do
		local pts = {}
		for i, p in ch.pts do
			pts[i] = { p.X, p.Y, p.Z }
		end
		table.insert(chains, { name = ch.name, kind = ch.kind, width = ch.width, lanes = ch.lanes, traffic = ch.traffic ~= false,
			root = ch.root, district = ch.district, raised = ch.raised == true, piers = ch.piers == true, flyover = ch.flyover == true,
			closed = ch.closed == true, lowStart = ch.lowStart == true, endPad = ch.endPad, pts = pts, nodes = ch.nodes })
	end
	local R = san(w, 0, {})
	R.chains = chains
	if r == "rural" then
		local places = {}
		for _, p in w.Places do
			table.insert(places, { id = p.id, kind = p.kind, style = p.style, road = p.road, front = { p.front.X, p.front.Y, p.front.Z },
				n = { p.n.X, p.n.Y, p.n.Z }, w = p.w, d = p.d, roadY = p.roadY })
		end
		R.places = places
		R.Places = nil
	end
	world.regions[r] = R
	print(("%s: %d chains"):format(r, #chains))
end

-- the game's road data as src has it
local RN = L.roads()
local nodes = {}
for name, p in RN.Nodes do
	nodes[name] = { p.X, p.Y, p.Z }
end
local edges = {}
for _, e in RN.Edges do
	table.insert(edges, { e.a, e.b, e.kind, e.width, e.traffic ~= false, e.road, e.lanes })
end
local rchains = {}
for _, c in RN.Chains do
	table.insert(rchains, { name = c.name, nodes = c.nodes, kind = c.kind, width = c.width, flyover = c.flyover == true, district = c.district })
end
world.roads = { nodes = nodes, edges = edges, chains = rchains, signals = RN.Signals, sea = RN.SeaLevel,
	bounds = { RN.WorldBounds.min.X, RN.WorldBounds.min.Y, RN.WorldBounds.min.Z, RN.WorldBounds.max.X, RN.WorldBounds.max.Y, RN.WorldBounds.max.Z },
	lanes = san(RN.Lanes, 0, {}), widths = san(RN.Width, 0, {}), slips = san(if RN.slipSides then RN.slipSides() else {}, 0, {}) }
print(("roads: %d edges"):format(#edges))

-- the pure data modules of src (no requires in them)
local roblox = require("@lune/roblox")
local function loadPure(rel: string)
	local src = string.gsub(fs.readFile(L.ROOT .. "src/Shared/" .. rel), "\r", "")
	local env = L.envOf()
	env.Color3 = roblox.Color3
	env.Enum = roblox.Enum
	env.NumberSequence = roblox.NumberSequence
	env.ColorSequence = roblox.ColorSequence
	env.NumberRange = roblox.NumberRange
	env.UDim2 = roblox.UDim2
	env.Vector2 = roblox.Vector2
	return luau.load(src, { debugName = rel, environment = env })()
end
local okP, P = pcall(loadPure, "Missions/Places.lua")
if okP then
	world.places.missions = san(P, 0, {})
else
	print("Places: " .. tostring(P))
end
local okB, B = pcall(loadPure, "BankHeist.lua")
if okB then
	world.places.bank = san(B.Places, 0, {})
else
	print("BankHeist: " .. tostring(B))
end
local okA, A = pcall(loadPure, "Activities.lua")
if okA then
	world.places.activities = san(A.Places, 0, {})
else
	print("Activities: " .. tostring(A))
end

fs.writeFile(out, serde.encode("json", world))
print("written " .. out)
