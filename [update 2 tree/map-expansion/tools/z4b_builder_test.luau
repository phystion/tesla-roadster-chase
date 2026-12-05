--!nocheck
-- tools/z4b_builder_test.luau (contract Z4b, 2026-11-23): runs 72_district_E.lua OFFLINE, every mode in its run order
-- (dry, clear, terrain, roads, apply, check, undo), on the real layout (layouts/east_z4b.lua, loaded as the dump does)
-- and a FAKE world: Lune's real Vector3 / CFrame / Color3, and stand-ins written here for instances (folders, parts,
-- models: properties, attributes, tags, pivots, clones), the services, the terrain (voxel channels kept in memory), the
-- ray (the layout's own ground: W.height, as the terrain mode writes it) and the City 2 helpers it calls (C.lamp, the
-- building kit, 40_roads.lua's "apply" as a folder of one deck part per chain). What it proves: every mode runs to its
-- end with no error on the real data, what each lays (counts by kind), every builder piece's numbers finite, and
-- "undo" leaves the fake world as "clear" found it. What it cannot: Roblox's own geometry, the real road layer, the
-- real terrain, rays at parts. Not a test of how anything looks.
--   lune run tools/z4b_builder_test.luau        (from the map-expansion folder)
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")

local V3, CF, C3 = roblox.Vector3, roblox.CFrame, roblox.Color3
local genv = getfenv(1)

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
function C.run(path, mode, n)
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
-- RUN every mode in order
----------------------------------------------------------------------------------------------------------------------------
local src = fs.readFile("72_district_E.lua")
local env = setmetatable({ game = game, workspace = workspace, Instance = Instance, Enum = Enum, Random = Random, RaycastParams = RaycastParams, task = task,
	Vector3 = V3, CFrame = CF, Color3 = C3, Region3 = Region3, Region3int16 = Region3int16, Vector3int16 = Vector3int16, _G = _G,
	typeof = function(v)
		if type(v) == "table" and getmetatable(v) == Inst then return "Instance" end
		return typeof(v)
	end }, { __index = genv })
local chunk = luau.load(src, { debugName = "72_district_E", environment = env })
local failed = 0
local function run(mode)
	local t0 = os.clock()
	buildRayIndex()
	local ok, res = pcall(chunk, C, mode)
	if not ok then
		failed += 1
		print(("== %s: ERROR %s"):format(mode, tostring(res)))
	else
		print(("== %s (%.1f s)\n%s"):format(mode, os.clock() - t0, tostring(res)))
	end
end
local function census(label)
	local n, byKind = 0, {}
	for _, root in { Map.MXBuildings:FindFirstChild("DistrictE"), Map.MXLand:FindFirstChild("DistrictE") } do
		for _, d in (if root then root:GetDescendants() else {}) do
			if d:IsA("BasePart") then n += 1 end
		end
	end
	print(("   (%s: %d parts of this builder in the fake place)"):format(label, n))
end
local before = {}
for _, f in { "MXBuildings.FillEW", "MXLand.PalmsEW", "MXLand.SidewalksEW", "MXLand.Roadsideeast", "Roads.MXEast" } do
	local x = Map
	for _, s in string.split(f, ".") do x = x:FindFirstChild(s) end
	before[f] = #x:GetChildren()
end
run("dry")
run("clear")
run("dry")
run("terrain")
print(("   (terrain: %d tiles written, %d kept, %d voxel cells held)"):format(writes, copies, (function() local n = 0 for _ in voxels do n += 1 end return n end)()))
run("roads")
run("apply")
census("after apply")
-- the breakables pass's stand-in: tag the Models it knows (so "check" sees what the real one would tag)
for _, d in Map:GetDescendants() do
	if d:IsA("Model") and (d.Name == "Bench" or d.Name == "BeachUmbrella" or d.Name == "PowerPole" or d.Name == "Pine1" or d.Name == "Pine2" or (d:FindFirstChild("Pole") and d:FindFirstChild("Head") and d:FindFirstChild("Glow"))) then
		d.__tags.Breakable = true
	end
end
run("check")
run("undo")
local same = true
for f, n in before do
	local x = Map
	for _, s in string.split(f, ".") do x = x and x:FindFirstChild(s) end
	local now = if x then #x:GetChildren() else -1
	if now ~= n then
		same = false
		print(("   after undo %s has %d children (before the clear %d)"):format(f, now, n))
	end
end
print(("   (undo: every folder the clear took from back as it was: %s; terrain pastes %d)"):format(tostring(same), pastes))
print(("parts laid by the fake library in all: %d; bays painted: %d; chains laid: %d"):format(laidParts, painted, roadsLaid))
print(("RESULT: %d modes failed%s"):format(failed + (if same then 0 else 1), if same then "" else " (and undo did not restore the folders)"))
