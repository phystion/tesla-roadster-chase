--!nocheck
-- tools/h1_builder_test.luau (contract H1, 2026-11-23): a copy of tools/z4b_builder_test.luau (contract Z4b's fake
-- world, unchanged but for what is marked H1) that runs the H1 modes of 72_district_E.lua OFFLINE, in the order the place
-- will see them: Highstep built first by the file as it stood before H1 (pre/H1/72_district_E.lua: dry, clear,
-- terrain, roads, apply: its part-built chalets), then H1's file on that standing district: dry, rebuild, check,
-- unrebuild (the chalets back where they stood?), rebuild twice (the second lays nothing), check, undo (the fake world
-- as the first clear found it, the held chalets gone with the district), then a fresh build by H1's own apply (kit
-- buildings laid in place of the chalets), check, undo. The kit (78_citykit.lua) runs for real: C.run("78_citykit.lua",
-- "lib") loads it in this fake world, its Prefab rebuilt in ServerStorage.MapProps.Buildings.Prefab from
-- tools/h1_data/kit_modules.json (each module moved, turned and given another pivot, as tools/h1_env.luau does).
-- What it proves: each mode runs to its end with no error on the real data and lays what it says; unrebuild and undo
-- put back what they took. What it cannot: Roblox's own geometry and rays at real parts, the real place's part counts
-- (the fake place holds only Highstep and a few things: "rebuild"'s measured budget is far looser here). Not a test of
-- how anything looks.
--   lune run tools/h1_builder_test.luau        (from the map-expansion folder)
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")

local V3, CF, C3 = roblox.Vector3, roblox.CFrame, roblox.Color3
local genv = getfenv(1)
-- (H1) THIS Lune's CFrame.lookAt and CFrame.new(at, target) MIRROR the look's Z (lookAt toward +Z gives LookVector -Z;
-- Roblox gives +Z: tools/h1_data/builder_test_last.txt, the note at its end). Every part laid with lookAt (the terrace
-- walls, the fake decks) stood mirrored, and the check's rays met walls that are not there. Roblox's rule rebuilt from
-- fromMatrix (proved right by the kit's proof) for this harness and everything it loads:
do
	local raw = roblox.CFrame
	local function lookAt(at, target, up)
		up = up or V3.new(0, 1, 0)
		local look = target - at
		if look.Magnitude < 1e-9 then return raw.new(at) end
		look = look.Unit
		local right = look:Cross(up)
		if right.Magnitude < 1e-6 then right = look:Cross(V3.new(0, 0, 1)) end
		right = right.Unit
		return raw.fromMatrix(at, right, right:Cross(look), -look)
	end
	CF = setmetatable({
		lookAt = lookAt,
		new = function(...)
			local a, b = ...
			if select("#", ...) == 2 and typeof(a) == "Vector3" and typeof(b) == "Vector3" then return lookAt(a, b) end
			return raw.new(...)
		end,
	}, { __index = raw })
	local t = CF.lookAt(V3.new(0, 0, 0), V3.new(0, 0, 10)).LookVector
	assert(t.Z > 0.99, "the lookAt fix: " .. tostring(t))
end

----------------------------------------------------------------------------------------------------------------------------
-- the layout, as the dump loads it
----------------------------------------------------------------------------------------------------------------------------
local lenv = setmetatable({ Vector3 = V3, CFrame = CF, Color3 = C3, _G = {} }, { __index = genv })
local W = luau.load(fs.readFile("layouts/east_z4b.lua"), { debugName = "east_z4b", environment = lenv })()
W.region = "east"

----------------------------------------------------------------------------------------------------------------------------
-- FAKE INSTANCES
----------------------------------------------------------------------------------------------------------------------------
local BASEPARTS = { Part = true, WedgePart = true, CornerWedgePart = true, MeshPart = true, TrussPart = true }
local LIGHTS = { SpotLight = true, PointLight = true, SurfaceLight = true }
local Inst = {}
local all = {}
local function isA(cls: string, want: string): boolean
	if cls == want then return true end
	if want == "BasePart" then return BASEPARTS[cls] == true end
	if want == "Light" then return LIGHTS[cls] == true end
	if want == "PVInstance" then return BASEPARTS[cls] == true or cls == "Model" end
	if want == "Instance" then return true end
	return false
end
local methods = {}
local function new(cls: string): any
	local o = { __cls = cls, __props = { Name = cls }, __children = {}, __attrs = {}, __tags = {}, __parent = nil }
	if BASEPARTS[cls] then
		o.__props.CFrame = CF.new()
		o.__props.Size = V3.new(4, 1, 2)
		o.__props.CanCollide = true
		o.__props.CanQuery = true
		o.__props.Anchored = false
	end
	setmetatable(o, Inst)
	table.insert(all, o)
	return o
end
Inst.__index = function(o, k)
	if k == "ClassName" then return o.__cls end
	if k == "Parent" then return o.__parent end
	if k == "Position" and BASEPARTS[o.__cls] then return o.__props.CFrame.Position end
	if k == "WorldPivot" and o.__cls == "Model" then
		if o.__props.WorldPivot then return o.__props.WorldPivot end
		for _, d in methods.GetDescendants(o) do
			if BASEPARTS[d.__cls] then return d.__props.CFrame end
		end
		return CF.new()
	end
	if methods[k] then return methods[k] end
	local v = o.__props[k]
	if v ~= nil then return v end
	-- a child by name (as Roblox's o.Child)
	for _, c in o.__children do
		if c.__props.Name == k then return c end
	end
	return nil
end
Inst.__newindex = function(o, k, v)
	if k == "Parent" then
		if o.__parent then
			local list = o.__parent.__children
			for i, c in list do
				if c == o then table.remove(list, i) break end
			end
		end
		o.__parent = v
		if v then table.insert(v.__children, o) end
		return
	end
	if k == "Position" then
		local cf = o.__props.CFrame
		o.__props.CFrame = cf - cf.Position + v
		return
	end
	if type(v) == "number" and v ~= v then error("NaN written to " .. tostring(k) .. " of " .. o.__props.Name) end
	if typeof(v) == "Vector3" and (v.X ~= v.X or v.Y ~= v.Y or v.Z ~= v.Z) then error("NaN Vector3 written to " .. tostring(k) .. " of " .. o.__props.Name) end
	if typeof(v) == "CFrame" then
		local p = v.Position
		if p.X ~= p.X or p.Y ~= p.Y or p.Z ~= p.Z then error("NaN CFrame written to " .. o.__props.Name) end
	end
	o.__props[k] = v
end
Inst.__tostring = function(o) return o.__props.Name end
function methods.GetChildren(o) return table.clone(o.__children) end
function methods.GetDescendants(o)
	local res = {}
	local function walk(x)
		for _, c in x.__children do
			table.insert(res, c)
			walk(c)
		end
	end
	walk(o)
	return res
end
function methods.FindFirstChild(o, name, rec)
	for _, c in o.__children do
		if c.__props.Name == name then return c end
	end
	if rec then
		for _, c in o.__children do
			local r = methods.FindFirstChild(c, name, true)
			if r then return r end
		end
	end
	return nil
end
function methods.IsA(o, cls) return isA(o.__cls, cls) end
function methods.IsDescendantOf(o, a)
	local p = o.__parent
	while p do
		if p == a then return true end
		p = p.__parent
	end
	return false
end
function methods.SetAttribute(o, k, v) o.__attrs[k] = v end
function methods.GetAttribute(o, k) return o.__attrs[k] end
function methods.Destroy(o)
	o.Parent = nil
	o.__destroyed = true
end
function methods.GetFullName(o)
	local parts = {}
	local p = o
	while p do
		table.insert(parts, 1, p.__props.Name)
		p = p.__parent
	end
	return table.concat(parts, ".")
end
function methods.Clone(o)
	local c = new(o.__cls)
	for k, v in o.__props do c.__props[k] = v end
	for k, v in o.__attrs do c.__attrs[k] = v end
	for k, v in o.__tags do c.__tags[k] = v end
	for _, ch in o.__children do
		local cc = methods.Clone(ch)
		cc.Parent = c
	end
	return c
end
function methods.GetPivot(o)
	if BASEPARTS[o.__cls] then return o.__props.CFrame end
	return o.WorldPivot
end
function methods.PivotTo(o, cf)
	local old = methods.GetPivot(o)
	local delta = cf * old:Inverse()
	if BASEPARTS[o.__cls] then
		o.__props.CFrame = cf
		return
	end
	for _, d in methods.GetDescendants(o) do
		if BASEPARTS[d.__cls] then d.__props.CFrame = delta * d.__props.CFrame end
	end
	o.__props.WorldPivot = cf
end
function methods.ScaleTo(o, s)
	local piv = methods.GetPivot(o)
	for _, d in methods.GetDescendants(o) do
		if BASEPARTS[d.__cls] then
			local rel = piv:Inverse() * d.__props.CFrame
			d.__props.CFrame = piv * (rel - rel.Position + rel.Position * s)
			d.__props.Size = d.__props.Size * s
		end
	end
end
function methods.GetBoundingBox(o)
	local lo, hi = V3.new(math.huge, math.huge, math.huge), V3.new(-math.huge, -math.huge, -math.huge)
	for _, d in methods.GetDescendants(o) do
		if BASEPARTS[d.__cls] then
			local p, s = d.__props.CFrame.Position, d.__props.Size / 2
			lo, hi = lo:Min(p - s), hi:Max(p + s)
		end
	end
	if lo.X == math.huge then return CF.new(), V3.new(0, 0, 0) end
	return CF.new((lo + hi) / 2), hi - lo
end
local Instance = { new = function(cls, parent)
	local o = new(cls)
	if parent then o.Parent = parent end
	return o
end }

----------------------------------------------------------------------------------------------------------------------------
-- FAKE SERVICES, TERRAIN, RAYS, ENUMS, RANDOM, TASK
----------------------------------------------------------------------------------------------------------------------------
local game = new("DataModel")
game.Name = "Game"
local workspace = new("Workspace")
workspace.Name = "Workspace"
workspace.Parent = game
local SS = new("ServerStorage")
SS.Name = "ServerStorage"
SS.Parent = game
local tags = {}
local CollectionService = {
	AddTag = function(_, o, t) o.__tags[t] = true end,
	HasTag = function(_, o, t) return o.__tags[t] == true end,
	RemoveTag = function(_, o, t) o.__tags[t] = nil end,
	GetTagged = function(_, t)
		local r = {}
		for _, o in all do if o.__tags[t] and not o.__destroyed then table.insert(r, o) end end
		return r
	end,
}
local services = { ServerStorage = SS, CollectionService = CollectionService, Workspace = workspace,
	ChangeHistoryService = { SetWaypoint = function() end }, RunService = { IsEdit = function() return true end, IsRunning = function() return false end } }
methods.GetService = function(_, name) return assert(services[name], "no fake service " .. name) end
methods.AddTag = function(o, t) o.__tags[t] = true end
methods.HasTag = function(o, t) return o.__tags[t] == true end

-- the terrain: voxels kept in a table by cell (only what is written; unwritten cells read as the layout's old ground
-- would: air above 0 here, which is enough to run)
local voxels = {}
local writes, copies, pastes = 0, 0, 0
local Terrain = new("Terrain")
Terrain.Name = "Terrain"
Terrain.Parent = workspace
local function vkey(i, j, k) return i .. "," .. j .. "," .. k end
function methods.ReadVoxelChannels(o, region, res, chans)
	local lo = region.CFrame.Position - region.Size / 2
	local nx, ny, nz = math.floor(region.Size.X / 4 + 0.5), math.floor(region.Size.Y / 4 + 0.5), math.floor(region.Size.Z / 4 + 0.5)
	local out = { Size = V3.new(nx, ny, nz) }
	for _, ch in chans do
		local a = {}
		for i = 1, nx do
			a[i] = {}
			for j = 1, ny do
				a[i][j] = {}
				for k = 1, nz do
					local cell = voxels[vkey(math.floor(lo.X / 4) + i - 1, math.floor(lo.Y / 4) + j - 1, math.floor(lo.Z / 4) + k - 1)]
					if ch == "SolidOccupancy" then a[i][j][k] = cell and cell[2] or 0
					elseif ch == "SolidMaterial" then a[i][j][k] = cell and cell[1] or "Air"
					else a[i][j][k] = 0 end
				end
			end
		end
		out[ch] = a
	end
	return out
end
function methods.WriteVoxelChannels(o, region, res, chans)
	local lo = region.CFrame.Position - region.Size / 2
	local occ, mat = chans.SolidOccupancy, chans.SolidMaterial
	for i = 1, #occ do
		for j = 1, #occ[i] do
			for k = 1, #occ[i][j] do
				local key = vkey(math.floor(lo.X / 4) + i - 1, math.floor(lo.Y / 4) + j - 1, math.floor(lo.Z / 4) + k - 1)
				if occ[i][j][k] ~= 0 or voxels[key] then voxels[key] = { mat[i][j][k], occ[i][j][k] } end
			end
		end
	end
	writes += 1
end
function methods.CopyRegion(o, r)
	copies += 1
	local tr = new("TerrainRegion")
	return tr
end
function methods.PasteRegion(o, tr, corner, empty)
	pastes += 1
end

-- a ray down: the layout's ground (W.height) under it, or a fake part's top if one is hit first (pavings and sidewalks)
local rayCells = {}
local function buildRayIndex()
	rayCells = {}
	for _, o in all do
		if not o.__destroyed and BASEPARTS[o.__cls] and methods.IsDescendantOf(o, workspace) then
			local c, s = o.__props.CFrame.Position, o.__props.Size
			local r = math.sqrt(s.X * s.X + s.Z * s.Z) / 2
			for gx = math.floor((c.X - r) / 64), math.floor((c.X + r) / 64) do
				for gz = math.floor((c.Z - r) / 64), math.floor((c.Z + r) / 64) do
					local k = gx .. "," .. gz
					rayCells[k] = rayCells[k] or {}
					table.insert(rayCells[k], o)
				end
			end
		end
	end
end
function methods.Raycast(o, origin, dir, params)
	if dir.Y >= 0 then return nil end
	local x, z = origin.X, origin.Z
	local best = nil
	local exclude = {}
	if params and params.FilterType == "Exclude" then
		for _, e in params.FilterDescendantsInstances or {} do
			exclude[e] = true
			for _, d in methods.GetDescendants(e) do exclude[d] = true end
		end
	end
	local onlyTerrain = params and params.FilterType == "Include"
	if not onlyTerrain then
		for _, p in rayCells[math.floor(x / 64) .. "," .. math.floor(z / 64)] or {} do
			local tri = p.__props.__tri
			local inside = true
			if tri then
				local function side(a, b2) return (b2.X - a.X) * (z - a.Z) - (b2.Z - a.Z) * (x - a.X) end
				local s1, s2, s3 = side(tri[1], tri[2]), side(tri[2], tri[3]), side(tri[3], tri[1])
				inside = (s1 >= 0 and s2 >= 0 and s3 >= 0) or (s1 <= 0 and s2 <= 0 and s3 <= 0)
			end
			if inside and not exclude[p] and not p.__destroyed and not (params and params.RespectCanCollide and p.__props.CanCollide == false) then
				-- the vertical ray clipped against the part's own box (any rotation): the entry point is its hit; a WedgePart
				-- (not a triangle's stand-in) only where the entry lies on its solid side (local y / Sy <= z / Sz)
				local cf, s = p.__props.CFrame, p.__props.Size / 2
				local a = cf:PointToObjectSpace(origin)
				local e = cf:PointToObjectSpace(origin + dir)
				local t0, t1, ok = 0, 1, true
				for _, ax in { "X", "Y", "Z" } do
					local da = e[ax] - a[ax]
					if math.abs(da) < 1e-9 then
						if a[ax] < -s[ax] or a[ax] > s[ax] then ok = false end
					else
						local u0, u1 = (-s[ax] - a[ax]) / da, (s[ax] - a[ax]) / da
						if u0 > u1 then u0, u1 = u1, u0 end
						t0, t1 = math.max(t0, u0), math.min(t1, u1)
						if t0 > t1 then ok = false end
					end
				end
				if ok and p.__cls == "WedgePart" and not tri then
					local q = a:Lerp(e, t0)
					if q.Y / (2 * s.Y) > q.Z / (2 * s.Z) + 1e-6 then ok = false end
				end
				if ok then
					local top = origin.Y + dir.Y * t0
					if not best or top > best.Position.Y then
						best = { Position = V3.new(x, top, z), Instance = p }
					end
				end
			end
		end
	end
	local g = W.height(x, z)
	if g <= origin.Y and g >= origin.Y + dir.Y and (not best or g > best.Position.Y) then
		best = { Position = V3.new(x, g, z), Instance = Terrain }
	end
	return best
end
local RaycastParams = { new = function() return { FilterType = "Exclude", FilterDescendantsInstances = {} } end }

local function enumProxy(kind)
	return setmetatable({}, { __index = function(t, k)
		local v = setmetatable({ Name = k, EnumType = kind }, { __tostring = function() return kind .. "." .. k end, __eq = function(a, b) return rawget(a, "Name") == rawget(b, "Name") end })
		rawset(t, k, v)
		return v
	end })
end
local Enum = setmetatable({}, { __index = function(t, kind)
	if kind == "RaycastFilterType" then
		local e = { Exclude = "Exclude", Include = "Include" }
		rawset(t, kind, e)
		return e
	end
	local p = enumProxy(kind)
	rawset(t, kind, p)
	return p
end })

local Random = {}
Random.__index = Random
function Random.new(seed)
	return setmetatable({ s = (math.floor(seed or 1) % 2147483646) + 1 }, Random)
end
function Random:_next()
	self.s = (self.s * 48271) % 2147483647
	return self.s / 2147483647
end
function Random:NextNumber(a, b)
	a, b = a or 0, b or 1
	return a + (b - a) * self:_next()
end
function Random:NextInteger(a, b)
	return math.min(b, a + math.floor((b - a + 1) * self:_next()))
end
local task = { wait = function() end, spawn = function(f, ...) f(...) end }
local Region3 = {}
Region3.__index = Region3
function Region3.new(lo, hi)
	return setmetatable({ CFrame = CF.new((lo + hi) / 2), Size = hi - lo, lo = lo, hi = hi }, Region3)
end
function Region3:ExpandToGrid(res)
	local lo = V3.new(math.floor(self.lo.X / res) * res, math.floor(self.lo.Y / res) * res, math.floor(self.lo.Z / res) * res)
	local hi = V3.new(math.ceil(self.hi.X / res) * res, math.ceil(self.hi.Y / res) * res, math.ceil(self.hi.Z / res) * res)
	return Region3.new(lo, hi)
end
local Vector3int16 = { new = function(x, y, z) return { X = x, Y = y, Z = z } end }
local Region3int16 = { new = function(a, b) return { a, b } end }

----------------------------------------------------------------------------------------------------------------------------
-- THE FAKE PLACE: what the clear finds (a few of each kind, inside, on the kept strips and outside), the catalogue and
-- the pines in MapProps
----------------------------------------------------------------------------------------------------------------------------
local function folder(parent, name)
	local f = parent:FindFirstChild(name)
	if not f then
		f = new("Folder")
		f.Name = name
		f.Parent = parent
	end
	return f
end
local function fakePart(parent, name, pos, size)
	local p = new("Part")
	p.Name = name
	p.CFrame = CF.new(pos)
	p.Size = size or V3.new(4, 1, 4)
	p.Parent = parent
	return p
end
local function fakeModel(parent, name, pos, parts)
	local m = new("Model")
	m.Name = name
	for i, pr in parts do fakePart(m, pr[1], pos + pr[2], pr[3]) end
	m.Parent = parent
	return m
end
local Map = folder(workspace, "Map")
local roads = folder(folder(Map, "Roads"), "MXEast")
for _, n in W.Z4b.gone do fakePart(folder(roads, n), "Deck", V3.new(16200, 0, 0)) end
for _, n in W.Z4b.relaid do
	local f = folder(roads, n)
	for k = 1, 6 do fakePart(f, "Deck", V3.new(16300 + 200 * k, 40, 0), V3.new(36, 1, 26)) end
end
folder(roads, "ECrestN")
local bld = folder(Map, "MXBuildings")
local land = folder(Map, "MXLand")
local fill = folder(bld, "FillEW")
fakeModel(fill, "EW_101", V3.new(15980, 0, -800), { { "Wall", V3.new(0, 10, 0), V3.new(40, 20, 40) } })
fakeModel(fill, "EW_102", V3.new(15500, 0, -800), { { "Wall", V3.new(0, 10, 0), V3.new(40, 20, 40) } })
local palms = folder(land, "PalmsEW")
fakeModel(palms, "Pine1", V3.new(15784, 0, 600), { { "Trunk", V3.new(0, 5, 0), V3.new(2, 10, 2) } }) -- (kept strip)
fakeModel(palms, "Pine2", V3.new(16100, 0, -700), { { "Trunk", V3.new(0, 5, 0), V3.new(2, 10, 2) } }) -- (goes)
fakeModel(palms, "Pine2", V3.new(15400, 0, -700), { { "Trunk", V3.new(0, 5, 0), V3.new(2, 10, 2) } }) -- (outside)
fakeModel(folder(land, "Roadsideeast"), "Tree3", V3.new(16800, 40, -600), { { "Trunk", V3.new(0, 5, 0), V3.new(2, 10, 2) } })
local sw = folder(land, "SidewalksEW")
fakePart(sw, "Sidewalk", V3.new(15784, -0.2, 400), V3.new(12, 2, 30)) -- (BRAM's: kept; its top 0.8)
fakePart(sw, "Sidewalk", V3.new(16100, 0.3, -400), V3.new(12, 1, 30)) -- (goes)
folder(land, "SignalsEW")
local other = folder(bld, "SomethingElse")
fakeModel(other, "Thing", V3.new(16500, 30, 0), { { "P", V3.new(0, 1, 0), V3.new(2, 2, 2) } })
local banks = folder(Map, "Banks")
folder(banks, "summit")
local stores = folder(Map, "Stores")
folder(stores, "summit1")
folder(stores, "summit2")
local props = folder(SS, "MapProps")
local np = folder(props, "NorthPole")
for _, n in { "Pine1", "Pine2" } do
	local m = fakeModel(np, n, V3.new(0, 0, 0), { { "Trunk", V3.new(0, 20, 0), V3.new(4, 40, 4) }, { "Foliage", V3.new(0, 50, 0), V3.new(40, 60, 40) } })
	m.WorldPivot = CF.new(0, 0, 0)
end
local pack = folder(folder(props, "Buildings"), "Pack")
for _, b in W.Z4b.buildings do
	if b.kind == "pack" and not pack:FindFirstChild(b.model) then
		local m = fakeModel(pack, b.model, V3.new(0, 0, 0), { { "Wall", V3.new(0, 40, 0), V3.new(140, 80, 120) }, { "Trim", V3.new(0, 81, 0), V3.new(140, 2, 120) } })
		local l = new("PointLight")
		l.Parent = m.Wall
		m.WorldPivot = CF.new(0, 0, 0)
	end
end
-- (H1) the city's building kit: ServerStorage.MapProps.Buildings.Prefab.<design>.<folder>.<module> from the dump, each
-- module moved and turned in its design and its pivot put somewhere else (the kit must find its convention by its
-- reference part, as in the place)
local prefab = folder(folder(props, "Buildings"), "Prefab")
local nPrefabParts = 0
do
	local data = serde.decode("json", fs.readFile("tools/h1_data/kit_modules.json"))
	local k = 0
	for name, m in data.modules do
		k += 1
		local design, fold = string.match(m.from, "^([^%.]+)%.(.+)$")
		local parent = folder(folder(prefab, design), fold)
		local holder = nil
		if m.kind ~= "loose" then
			holder = new("Model")
			holder.Name = name
		end
		local place = CF.new(30 + k * 7.3, 2.5 * (k % 5), -40 + k * 3.1) * CF.Angles(0, math.rad((k * 37) % 360), 0)
		local pivotOff = CF.new(1.7 * (k % 3), 0.9, -2.2) * CF.Angles(0, math.rad((k * 53) % 360), 0)
		for _, p in m.partsList do
			local part = new(p.c)
			part.Name = p.n
			part.Size = V3.new(p.s[1], p.s[2], p.s[3])
			part.CFrame = place * CF.new(p.cf[1], p.cf[2], p.cf[3]) * CF.fromOrientation(math.rad(p.cf[4]), math.rad(p.cf[5]), math.rad(p.cf[6]))
			part.Material = Enum.Material[p.mat or "Plastic"]
			part.Color = C3.fromRGB(p.col[1], p.col[2], p.col[3])
			part.CanCollide = p.coll ~= false
			part.Transparency = p.tr or 0
			part.Anchored = true
			for _, kid in p.kids or {} do
				if kid == "Texture" or kid == "SurfaceAppearance" or kid == "Decal" then
					local t = new(kid)
					t.Name = kid
					t.Parent = part
				end
			end
			part.Parent = holder or parent
			nPrefabParts += 1
		end
		if holder then
			holder.WorldPivot = place * pivotOff
			holder.Parent = parent
		end
	end
end

----------------------------------------------------------------------------------------------------------------------------
-- FAKE C and L (only what 72_district_E.lua calls; C.takeOut / putBack / removed / with / count as common.lua's)
----------------------------------------------------------------------------------------------------------------------------
local L = {}
L.C = { Sidewalk = C3.fromRGB(150, 146, 140), LineWhite = C3.fromRGB(214, 220, 228), DarkMetal = C3.fromRGB(24, 26, 30), Lamp = C3.fromRGB(255, 220, 170) }
L.MV = { Path = "Concrete 1" }
function L.folder(parent, name, clear)
	local f = parent:FindFirstChild(name)
	if f and clear then
		f:Destroy()
		f = nil
	end
	if not f then
		f = new("Folder")
		f.Name = name
		f.Parent = parent
	end
	return f
end
function L.model(parent, name)
	local m = new("Model")
	m.Name = name
	m.Parent = parent
	return m
end
local laidParts = 0
function L.part(props, class)
	local p = new(class or "Part")
	p.Anchored = true
	local parent = props.Parent
	for k, v in props do
		if k ~= "Parent" and k ~= "Tags" then p[k] = v end
	end
	for _, t in props.Tags or {} do p.__tags[t] = true end
	assert(p.Size.X > 0 and p.Size.Y > 0 and p.Size.Z > 0, "a part with a size not over 0: " .. tostring(props.Name) .. " " .. tostring(p.Size))
	assert(p.Size.X < 2048 and p.Size.Y < 2048 and p.Size.Z < 2048, "a part too big: " .. tostring(props.Name))
	p.Parent = parent
	laidParts += 1
	return p
end
function L.deco(props, class)
	props.CanCollide = false
	props.CanQuery = false
	if props.CastShadow == nil then props.CastShadow = false end
	return L.part(props, class)
end
function L.triangle(a, b, c, thick, props)
	assert(thick > 0, "a triangle with no thickness")
	local area = ((b - a):Cross(c - a)).Magnitude / 2
	assert(area == area, "a NaN triangle")
	local out = {}
	local lo, hi = a:Min(b):Min(c), a:Max(b):Max(c)
	for i = 1, 2 do
		local pr = table.clone(props)
		pr.Size = V3.new(math.max(0.2, hi.X - lo.X), thick, math.max(0.2, hi.Z - lo.Z))
		pr.CFrame = CF.new(V3.new((lo.X + hi.X) / 2, a.Y - thick / 2, (lo.Z + hi.Z) / 2))
		local w = L.part(pr, "WedgePart")
		w.__tri = { a, b, c }
		table.insert(out, w)
	end
	return out
end
function L.place(proto, pos, yaw, scale, parent)
	local m = proto:Clone()
	if scale and scale ~= 1 then m:ScaleTo(scale) end
	m:PivotTo(CF.new(pos) * CF.Angles(0, yaw, 0))
	m.Parent = parent
	return m
end
function L.realBuilding(proto, base, front, scale, parent, rng, lit)
	local m = proto:Clone()
	if scale ~= 1 then m:ScaleTo(scale) end
	m:PivotTo(CF.lookAt(base, base + front))
	m.Parent = parent
	return m
end
local painted = 0
function L.paintLine(a, b, width, color, opts)
	assert((b - a).Magnitude > 0.5, "a painted line of no length")
	painted += 1
	return 1
end

local C = { region = "east", rootName = "MXEast", label = "Summit City (east)", map = Map }
function C.world() return W end
function C.lib() return L end
function C.waypoint(name) end
function C.removed(name)
	return L.folder(L.folder(SS, "MXRemoved"), name)
end
function C.takeOut(inst, name)
	inst:SetAttribute("MXParent", inst.Parent:GetFullName())
	inst.Parent = C.removed(name)
end
function C.putBack(inst)
	local parent = game
	for i, seg in string.split(inst:GetAttribute("MXParent"), ".") do
		if i > 1 then parent = parent and parent:FindFirstChild(seg) end
	end
	assert(parent, "where " .. inst.Name .. " stood is gone: " .. inst:GetAttribute("MXParent"))
	inst:SetAttribute("MXParent", nil)
	inst.Parent = parent
end
function C.with(base, more)
	local t = table.clone(base)
	for k, v in more do t[k] = v end
	return t
end
function C.count(inst)
	local parts, lights, guis, n = 0, 0, 0, 0
	for _, d in inst:GetDescendants() do
		n += 1
		if d:IsA("BasePart") then parts += 1 elseif d:IsA("Light") then lights += 1 end
	end
	return parts, lights, guis, n
end
function C.groundY(x, z, from)
	return (W.height(x, z))
end
function C.lamp(parent, gnd, inward, o)
	local m = new("Model")
	m.Name = (o and o.name) or "HighwayLamp"
	local h = (o and o.height) or 30
	local sink = (o and o.sink) or 1
	L.part({ Name = "Pole", Size = V3.new(0.9, h + sink, 0.9), CFrame = CF.new(gnd + V3.new(0, (h - sink) / 2, 0)), Parent = m })
	L.part({ Name = "Head", Size = V3.new(1.5, 0.55, 4), CFrame = CF.new(gnd + V3.new(0, h, 0)), Parent = m })
	local g = L.part({ Name = "Glow", Size = V3.new(1.3, 0.2, 3), CFrame = CF.new(gnd + V3.new(0, h - 0.4, 0)), Parent = m })
	local sp = new("SpotLight")
	sp.Parent = g
	m.Parent = parent
	return m
end
local roadsLaid = 0
-- (H1) the kit: 78_citykit.lua in mode "lib", loaded in this fake world (as common.lua's C.run loads a sibling file)
local kitEnv = nil
local kitLoads = 0
function C.run(path, mode, n)
	if path == "78_citykit.lua" then
		assert(mode == "lib", "C.run 78_citykit.lua " .. tostring(mode))
		kitLoads += 1
		return luau.load(fs.readFile("78_citykit.lua"), { debugName = "78_citykit", environment = kitEnv })(C, "lib")
	end
	assert(path == "40_roads.lua" and mode == "apply", "C.run " .. path)
	local ch = nil
	for _, c in W.Chains do if c.name == n then ch = c end end
	assert(ch, "no chain " .. n)
	local f = L.folder(roads, n)
	local relaid = false
	for _, r in W.Z4b.relaid do if r == n then relaid = true end end
	for i = 2, #ch.pts do
		local a, b = ch.pts[i - 1], ch.pts[i]
		if (b - a).Magnitude > 0.1 and not (relaid and (a + b).X / 2 > 17330) then
			L.part({ Name = "Deck", Size = V3.new(ch.width, 1, (b - a).Magnitude), CFrame = CF.lookAt((a + b) / 2 + V3.new(0, W.TOP - 0.5, 0), b + V3.new(0, W.TOP - 0.5, 0)), Parent = f })
		end
	end
	-- (the 3 streets over the ridge: their east halves laid as the old folder had them, so "check" can compare)
	local old = SS:FindFirstChild("MXRemoved") and SS.MXRemoved:FindFirstChild("DistrictE") and SS.MXRemoved.DistrictE:FindFirstChild(n)
	if old then
		for _, d in old:GetChildren() do
			if d:IsA("BasePart") and d.Position.X > 17330 then
				local c = d:Clone()
				c.Parent = f
			end
		end
	end
	roadsLaid += 1
	_G.MX_Roads = { finished = true }
	return "laid " .. n
end
function C.city2(path, mode)
	assert(path == "55_buildings.lua" and mode == "kit", "C.city2 " .. path)
	return {
		SINK = 0.6,
		span = function(r)
			local lo, hi = math.huge, -math.huge
			for i = -2, 2 do
				for j = -2, 2 do
					local x = r.cx + r.ux * r.hw * i / 2 - r.uz * r.hd * j / 2
					local z = r.cz + r.uz * r.hw * i / 2 + r.ux * r.hd * j / 2
					local y = W.height(x, z)
					lo, hi = math.min(lo, y), math.max(hi, y)
				end
			end
			return lo, hi
		end,
		foundation = function(m, r, lo, hi) return hi - lo > 0.5 end,
	}
end

----------------------------------------------------------------------------------------------------------------------------
-- RUN (H1): Highstep as the place has it (the file before H1), H1's modes on it, undo, then H1's own build
----------------------------------------------------------------------------------------------------------------------------
local env = setmetatable({ game = game, workspace = workspace, Instance = Instance, Enum = Enum, Random = Random, RaycastParams = RaycastParams, task = task,
	Vector3 = V3, CFrame = CF, Color3 = C3, Region3 = Region3, Region3int16 = Region3int16, Vector3int16 = Vector3int16, _G = _G,
	typeof = function(v)
		if type(v) == "table" and getmetatable(v) == Inst then return "Instance" end
		return typeof(v)
	end }, { __index = genv })
kitEnv = env
local chunkPre = luau.load(fs.readFile("pre/H1/72_district_E.lua"), { debugName = "72_district_E (before H1)", environment = env })
local chunkH1 = luau.load(fs.readFile("72_district_E.lua"), { debugName = "72_district_E", environment = env })
local failed, problems = 0, {}
local function problem(fmt, ...)
	local s = string.format(fmt, ...)
	table.insert(problems, s)
	print("   PROBLEM: " .. s)
end
local function run(chunk, label, mode)
	local t0 = os.clock()
	buildRayIndex()
	local ok, res = pcall(chunk, C, mode)
	if not ok then
		failed += 1
		print(("== %s %s: ERROR %s"):format(label, mode, tostring(res)))
		return false, ""
	end
	print(("== %s %s (%.1f s)\n%s"):format(label, mode, os.clock() - t0, tostring(res)))
	return true, tostring(res)
end
local function looks(res)
	local n = 0
	for _ in string.gmatch(res, "LOOK:") do n += 1 end
	return n
end
-- the district's buildings by kind; the part-built ones' places as one string (to compare after unrebuild)
local function census(label)
	local B = Map.MXBuildings:FindFirstChild("DistrictE")
	local r = { chalets = 0, chaletParts = 0, kit = 0, kitParts = 0, cat = 0, other = 0, held = 0, sig = "" }
	local sigs = {}
	for _, m in (if B then B:GetChildren() else {}) do
		local np, sx, sy, sz = 0, 0, 0, 0
		for _, d in m:GetDescendants() do
			if d:IsA("BasePart") then
				np += 1
				local p = d.CFrame.Position
				sx, sy, sz = sx + p.X, sy + p.Y, sz + p.Z
			end
		end
		if m:GetAttribute("CityKit") then
			r.kit += 1
			r.kitParts += np
		elseif m:GetAttribute("Catalogue") then
			r.cat += 1
		elseif string.match(m.Name, "^H%d+$") then
			r.chalets += 1
			r.chaletParts += np
			table.insert(sigs, ("%s@%.2f,%.2f,%.2f/%d"):format(m.Name, sx, sy, sz, np))
		else
			r.other += 1
		end
	end
	table.sort(sigs)
	r.sig = table.concat(sigs, ";")
	local rec = SS:FindFirstChild("MXRemoved") and SS.MXRemoved:FindFirstChild("DistrictE")
	local held = rec and rec:FindFirstChild("Chalets")
	r.held = if held then #held:GetChildren() else 0
	r.heldFolder = held ~= nil
	local n = 0
	for _, root in { B, Map.MXLand:FindFirstChild("DistrictE") } do
		for _, d in (if root then root:GetDescendants() else {}) do
			if d:IsA("BasePart") then n += 1 end
		end
	end
	print(("   (%s: part-built %d (%d parts), city-kit %d (%d parts), catalogue %d, others %d; held in MXRemoved.DistrictE.Chalets %d; the builder's parts in all %d)"):format(
		label, r.chalets, r.chaletParts, r.kit, r.kitParts, r.cat, r.other, r.held, n))
	return r
end
-- the breakables pass's stand-in: tag the Models it knows (so "check" sees what the real one would tag)
local function breakables()
	for _, d in Map:GetDescendants() do
		if d:IsA("Model") and (d.Name == "Bench" or d.Name == "BeachUmbrella" or d.Name == "PowerPole" or d.Name == "Pine1" or d.Name == "Pine2" or (d:FindFirstChild("Pole") and d:FindFirstChild("Head") and d:FindFirstChild("Glow"))) then
			d.__tags.Breakable = true
		end
	end
end
local before = {}
for _, f in { "MXBuildings.FillEW", "MXLand.PalmsEW", "MXLand.SidewalksEW", "MXLand.Roadsideeast", "Roads.MXEast" } do
	local x = Map
	for _, s in string.split(f, ".") do x = x:FindFirstChild(s) end
	before[f] = #x:GetChildren()
end
local function undoneAsFound(label)
	for f, n in before do
		local x = Map
		for _, s in string.split(f, ".") do x = x and x:FindFirstChild(s) end
		local now = if x then #x:GetChildren() else -1
		if now ~= n then problem("%s: %s has %d children (before the first clear %d)", label, f, now, n) end
	end
	if Map.MXBuildings:FindFirstChild("DistrictE") then problem("%s: Map.MXBuildings.DistrictE still there", label) end
	local rec = SS:FindFirstChild("MXRemoved") and SS.MXRemoved:FindFirstChild("DistrictE")
	if rec and rec:FindFirstChild("Chalets") then problem("%s: MXRemoved.DistrictE.Chalets still there", label) end
end
print(("(the fake Prefab: %d parts in the kit's modules)"):format(nPrefabParts))
-- (the check's foot rays again, each one off its ground named with what it hit: what the check's LOOK lines stand on)
local function feetDiag(label)
	local B = Map.MXBuildings:FindFirstChild("DistrictE")
	local rp = RaycastParams.new()
	rp.FilterType = "Exclude"
	rp.RespectCanCollide = true
	local n = 0
	for _, m in (if B then B:GetChildren() else {}) do
		if m:GetAttribute("CityKit") then
			local pv = m:GetPivot()
			local rect = string.split(tostring(m:GetAttribute("C2Rect") or ""), ",")
			local hw, hd = tonumber(rect[5]) or 10, tonumber(rect[6]) or 10
			rp.FilterDescendantsInstances = { m }
			for _, sxz in { { 0, 0 }, { -1, -1 }, { 1, -1 }, { 1, 1 }, { -1, 1 } } do
				local p = pv * V3.new(sxz[1] * (hw - 1.5), 0, sxz[2] * (hd - 1.5))
				local hit = workspace:Raycast(p + V3.new(0, 6, 0), V3.new(0, -20, 0), rp)
				if hit then
					local dy = pv.Position.Y - hit.Position.Y
					if dy < -0.9 or dy > 0.3 then
						n += 1
						local inst = hit.Instance
						print(("   %s: %s corner (%d, %d) at (%.1f, %.1f): the foot %.2f, the hit %.2f (%s %s, size %s, at %s); W.height there %.2f"):format(label, m.Name, sxz[1], sxz[2], p.X, p.Z,
							pv.Position.Y, hit.Position.Y, inst.ClassName, inst:GetFullName(), tostring(inst.Size), tostring(inst.Position), (W.height(p.X, p.Z))))
					end
				end
			end
		end
	end
	print(("   (%s: %d foot rays off their ground)"):format(label, n))
end
local QUICK = table.find(require("@lune/process").args, "quick") ~= nil
if QUICK then
	print("\n######## QUICK: H1's apply alone (no terrain written: the fake rays read W.height), the foot rays named, check, undo")
	_G.MX_H1Pass = 8
	run(chunkH1, "H1", "clear")
	run(chunkH1, "H1", "roads")
	run(chunkH1, "H1", "apply")
	census("after H1's apply")
	breakables()
	buildRayIndex()
	feetDiag("apply")
	run(chunkH1, "H1", "check")
	run(chunkH1, "H1", "undo")
	_G.MX_H1Pass = nil
	return
end

print("\n######## A. HIGHSTEP AS THE PLACE HAS IT: the file before H1 (pre/H1/72_district_E.lua)")
run(chunkPre, "before-H1", "dry")
run(chunkPre, "before-H1", "clear")
run(chunkPre, "before-H1", "terrain")
run(chunkPre, "before-H1", "roads")
run(chunkPre, "before-H1", "apply")
local A = census("Highstep as built before H1")
breakables()
if A.chalets == 0 then problem("the file before H1 laid no part-built building") end

print("\n######## B. H1 ON THE STANDING DISTRICT")
_G.MX_H1Pass = 8 -- ("dry": the constant budget's pass at once; the offline run says pass 8 holds)
run(chunkH1, "H1", "dry")
_G.MX_H1Pass = nil -- ("rebuild": the place measured, every pass from the first)
local ok1, r1 = run(chunkH1, "H1", "rebuild")
local B1 = census("after rebuild")
if B1.kit == 0 then problem("rebuild laid no kit building") end
if B1.chalets + B1.held ~= A.chalets then problem("rebuild: %d part-built standing + %d held, but %d stood before", B1.chalets, B1.held, A.chalets) end
breakables()
local okc1, c1 = run(chunkH1, "H1", "check")
if looks(c1) > 0 then problem("check after rebuild: %d LOOK lines", looks(c1)) end
local okR, rr = run(chunkH1, "H1", "rebuild") -- (refused: kit buildings stand)
if not string.find(rr, "not done", 1, true) then problem("a second rebuild on a rebuilt district was not refused") end
run(chunkH1, "H1", "unrebuild")
local U = census("after unrebuild")
if U.kit ~= 0 then problem("unrebuild left %d kit buildings", U.kit) end
if U.chalets ~= A.chalets or U.chaletParts ~= A.chaletParts then problem("unrebuild: %d part-built (%d parts), before %d (%d)", U.chalets, U.chaletParts, A.chalets, A.chaletParts) end
if U.sig ~= A.sig then problem("unrebuild: the part-built buildings are not where they stood") end
if U.held ~= 0 then problem("unrebuild left %d held", U.held) end
local okU2, ru2 = run(chunkH1, "H1", "unrebuild") -- (refused: nothing held)
if not string.find(ru2, "not done", 1, true) then problem("an unrebuild with nothing held was not refused") end
run(chunkH1, "H1", "rebuild")
local B2 = census("after the second rebuild")
if B2.kit ~= B1.kit or B2.kitParts ~= B1.kitParts then problem("the second rebuild laid %d kit buildings (%d parts), the first %d (%d)", B2.kit, B2.kitParts, B1.kit, B1.kitParts) end
breakables()
local okc2, c2 = run(chunkH1, "H1", "check")
if looks(c2) > 0 then problem("check after the second rebuild: %d LOOK lines", looks(c2)) end

print("\n######## C. UNDO (the held part-built buildings go with the district)")
run(chunkH1, "H1", "undo")
undoneAsFound("undo after rebuild")

print("\n######## D. H1'S OWN BUILD (kit buildings laid by apply)")
_G.MX_H1Pass = 8
run(chunkH1, "H1", "clear")
run(chunkH1, "H1", "terrain")
run(chunkH1, "H1", "roads")
run(chunkH1, "H1", "apply")
local D = census("after H1's apply")
if D.kit == 0 then problem("H1's apply laid no kit building") end
if D.chalets ~= 0 then problem("H1's apply laid %d part-built buildings", D.chalets) end
breakables()
local okc3, c3 = run(chunkH1, "H1", "check")
if looks(c3) > 0 then problem("check after H1's apply: %d LOOK lines", looks(c3)) end
local okU3, ru3 = run(chunkH1, "H1", "unrebuild") -- (refused: nothing held)
if not string.find(ru3, "not done", 1, true) then problem("unrebuild on an apply-built district was not refused") end
run(chunkH1, "H1", "undo")
undoneAsFound("undo after H1's apply")
_G.MX_H1Pass = nil

print(("\nthe kit loaded %d times (once a run of the file); parts laid by the fake library in all: %d; chains laid: %d; terrain pastes %d"):format(kitLoads, laidParts, roadsLaid, pastes))
print(("RESULT: %d modes failed, %d problems"):format(failed, #problems))
for _, p in problems do print("  " .. p) end
