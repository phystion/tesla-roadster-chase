--!nocheck
-- tools/z1c_builder_test.luau (contract Z1c, 2026-11-23): runs the revised 72_district_NH.lua OFFLINE, every mode in its
-- run order (dry, clear, dry again, terrain, roads, apply, check, undo), on the real layout (layouts/west_z1c.lua, loaded
-- as the dump loads it) and a FAKE world: contract Z3b's tools/z3b_builder_test.luau's (read only; copied here and changed
-- for Bowline: the flat Bowline standing as this morning's build left it, a dense block of parts beside the district so
-- "apply" has to drop things, the terrain kept per column, rays in any direction, the city kit's REAL plan (78_citykit.lua
-- "lib": its part counts, doors and outlines) with a stand-in build of that many parts). What it proves: every mode runs to
-- its end with no error on the real data; what each lays (counts); every piece's numbers finite and its size over 0;
-- "apply" measures the budget and drops in its order where a circle is over; "clear" refuses while the revision stands;
-- "undo" leaves the fake place's folders as "clear" found them. What it cannot: Roblox's own geometry, the real road layer,
-- the real terrain, rays at real parts (its "check" numbers are not the place's). Not a test of how anything looks.
--   lune run tools/z1c_builder_test.luau [layout]        (from the map-expansion folder)
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")
local process = require("@lune/process")

local V3, CF, C3 = roblox.Vector3, roblox.CFrame, roblox.Color3
local genv = getfenv(1)
local LAYOUT = process.args[1] or "layouts/west_z1c.lua"

----------------------------------------------------------------------------------------------------------------------------
-- the layout, as the dump loads it
----------------------------------------------------------------------------------------------------------------------------
local lenv = setmetatable({ Vector3 = V3, CFrame = CF, Color3 = C3, _G = {} }, { __index = genv })
local W = luau.load(fs.readFile(LAYOUT), { debugName = "west_z1c", environment = lenv })()
W.region = "west"
local ZC = assert(W.Z1c, "the layout has no Z1c block")

----------------------------------------------------------------------------------------------------------------------------
-- FAKE INSTANCES (tools/z3b_builder_test.luau's; a Part's Shape is Block unless set)
----------------------------------------------------------------------------------------------------------------------------
local Enum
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
	if LIGHTS[cls] then o.__props.Enabled = true end
	setmetatable(o, Inst)
	table.insert(all, o)
	return o
end
Inst.__index = function(o, k)
	if k == "ClassName" then return o.__cls end
	if k == "Parent" then return o.__parent end
	if k == "Position" and BASEPARTS[o.__cls] then return o.__props.CFrame.Position end
	if k == "Shape" and o.__cls == "Part" and o.__props.Shape == nil then return Enum.PartType.Block end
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
	for _, d in methods.GetDescendants(o) do d.__destroyed = true end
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
-- FAKE SERVICES, TERRAIN (kept per column: full under its top cell, the top cell's occupancy), RAYS, ENUMS, RANDOM, TASK
----------------------------------------------------------------------------------------------------------------------------
local game = new("DataModel")
game.Name = "Game"
local workspace = new("Workspace")
workspace.Name = "Workspace"
workspace.Parent = game
local SS = new("ServerStorage")
SS.Name = "ServerStorage"
SS.Parent = game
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

local COLS = {} -- column key -> { top voxel index, its occupancy, material }
local writes, copies, pastes, nonMono = 0, 0, 0, 0
local Terrain = new("Terrain")
Terrain.Name = "Terrain"
Terrain.Parent = workspace
local function ckey(ix, iz) return (ix + 100000) * 300000 + (iz + 100000) end
function methods.ReadVoxelChannels(o, region, res, chans)
	local lo = region.CFrame.Position - region.Size / 2
	local nx, ny, nz = math.floor(region.Size.X / 4 + 0.5), math.floor(region.Size.Y / 4 + 0.5), math.floor(region.Size.Z / 4 + 0.5)
	local bx, by, bz = math.floor(lo.X / 4), math.floor(lo.Y / 4), math.floor(lo.Z / 4)
	local out = { Size = V3.new(nx, ny, nz) }
	for _, ch in chans do
		local a = {}
		for i = 1, nx do
			a[i] = {}
			for j = 1, ny do a[i][j] = {} end
			for k = 1, nz do
				local col = COLS[ckey(bx + i - 1, bz + k - 1)]
				for j = 1, ny do
					local iy = by + j - 1
					local occ, mat = 0, "Air"
					if col then
						if iy < col[1] then occ, mat = 1, col[3] elseif iy == col[1] then occ, mat = col[2], col[3] end
					end
					if ch == "SolidOccupancy" then a[i][j][k] = occ
					elseif ch == "SolidMaterial" then a[i][j][k] = mat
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
	local bx, by, bz = math.floor(lo.X / 4), math.floor(lo.Y / 4), math.floor(lo.Z / 4)
	local occ, mat = chans.SolidOccupancy, chans.SolidMaterial
	for i = 1, #occ do
		local nk = #occ[i][1]
		for k = 1, nk do
			local top, otop, mtop = nil, 0, "Air"
			for j = 1, #occ[i] do
				local o_ = occ[i][j][k]
				assert(o_ == o_ and o_ >= 0 and o_ <= 1, "an occupancy out of 0 .. 1")
				if o_ > 0 then top, otop, mtop = by + j - 1, o_, mat[i][j][k] end
			end
			if top then
				for j = 1, top - by do
					if occ[i][j][k] < 1 - 1e-6 then nonMono += 1 break end
				end
				COLS[ckey(bx + i - 1, bz + k - 1)] = { top, otop, mtop }
			else
				COLS[ckey(bx + i - 1, bz + k - 1)] = nil
			end
		end
	end
	writes += 1
end
function methods.CopyRegion(o, r)
	copies += 1
	return new("TerrainRegion")
end
function methods.PasteRegion(o, tr, corner, empty)
	pastes += 1
end

local rayCells = {}
local function buildRayIndex()
	rayCells = {}
	for _, o in all do
		if not o.__destroyed and BASEPARTS[o.__cls] and methods.IsDescendantOf(o, workspace) then
			local c, s = o.__props.CFrame.Position, o.__props.Size
			local r = math.sqrt(s.X * s.X + s.Y * s.Y + s.Z * s.Z) / 2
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
local rays = 0
-- (any direction: the first part box the segment enters; the terrain (W.height) for a ray going down)
function methods.Raycast(o, origin, dir, params)
	rays += 1
	local x, z = origin.X, origin.Z
	local best, bestT = nil, math.huge
	local exclude = {}
	if params and params.FilterType == "Exclude" then
		for _, e in params.FilterDescendantsInstances or {} do
			exclude[e] = true
			for _, d in methods.GetDescendants(e) do exclude[d] = true end
		end
	end
	local include, terrainToo = nil, true
	if params and params.FilterType == "Include" then
		include, terrainToo = {}, false
		for _, e in params.FilterDescendantsInstances or {} do
			if e == Terrain then terrainToo = true end
			include[e] = true
			for _, d in methods.GetDescendants(e) do include[d] = true end
		end
	end
	local seen = {}
	local ex, ez = x + dir.X, z + dir.Z
	for gx = math.floor(math.min(x, ex) / 64), math.floor(math.max(x, ex) / 64) do
		for gz = math.floor(math.min(z, ez) / 64), math.floor(math.max(z, ez) / 64) do
			for _, p in rayCells[gx .. "," .. gz] or {} do
				if seen[p] then continue end
				seen[p] = true
				if not exclude[p] and not p.__destroyed and (not include or include[p]) then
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
					if ok and t0 < bestT then
						bestT = t0
						best = { Position = origin + dir * t0, Instance = p, Normal = V3.new(0, 1, 0), Material = "Plastic" }
					end
				end
			end
		end
	end
	if terrainToo and dir.Y < 0 and math.abs(dir.X) < 1e-9 and math.abs(dir.Z) < 1e-9 then
		local g = W.height(x, z)
		if g <= origin.Y and g >= origin.Y + dir.Y then
			local t = (g - origin.Y) / dir.Y
			if t < bestT then best = { Position = V3.new(x, g, z), Instance = Terrain, Normal = V3.new(0, 1, 0), Material = "Grass" } end
		end
	end
	return best
end
local RaycastParams = { new = function() return { FilterType = "Exclude", FilterDescendantsInstances = {} } end }

local function enumProxy(kind)
	return setmetatable({}, { __index = function(t, k)
		local v = setmetatable({ Name = k, EnumType = kind }, { __tostring = function() return kind .. "." .. k end })
		rawset(t, k, v)
		return v
	end })
end
Enum = setmetatable({}, { __index = function(t, kind)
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
-- THE FAKE PLACE: the flat Bowline as this morning's build left it (its 45 road folders, its two folders with a building
-- carrying Z1b, its stop signs and lights), a standing street and a fill building outside, a DENSE block of parts beside
-- the district (so the budget is short there), the catalogue's designs used and the Fall trees in MapProps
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
	p.Anchored = true
	p.Parent = parent
	return p
end
local function fakeModel(parent, name, pos, parts)
	local m = new("Model")
	m.Name = name
	for _, pr in parts do fakePart(m, pr[1], pos + pr[2], pr[3]) end
	m.Parent = parent
	return m
end
local CX, CZ = -13900, -1300 -- (inside the district)
assert(ZC.inDistrict(CX, CZ), "the test's inside point is not inside")
local Map = folder(workspace, "Map")
local roadsRoot = folder(Map, "Roads")
local roads = folder(roadsRoot, "MXWest")
for i, n in ZC.flat do
	local f = folder(roads, n)
	fakePart(f, "Deck", V3.new(CX + (i % 7) * 30, -0.6, CZ + (i // 7) * 30), V3.new(36, 2, 30))
end
fakePart(folder(roads, "WAv1"), "Deck", V3.new(-12500, -0.6, -1800), V3.new(52, 2, 60))
assert(not ZC.inDistrict(-12500, -1800), "the standing street's point is inside")
local bld = folder(Map, "MXBuildings")
local land = folder(Map, "MXLand")
do
	local db = folder(bld, "DistrictNH")
	local m = fakeModel(db, "NH_T01", V3.new(CX, 0, CZ + 200), { { "Wall", V3.new(0, 20, 0), V3.new(60, 40, 60) } })
	m:SetAttribute("Z1b", "the flat Bowline")
	local dl = folder(land, "DistrictNH")
	fakePart(folder(dl, "Sidewalks"), "Sidewalk", V3.new(CX + 40, 0, CZ), V3.new(12, 2, 30))
	fakeModel(folder(dl, "Trees"), "Tree3", V3.new(CX + 80, 0, CZ), { { "Trunk", V3.new(0, 5, 0), V3.new(2, 10, 2) } })
	fakePart(folder(land, "StopSignsNHT"), "Pole", V3.new(CX + 120, 3, CZ), V3.new(0.4, 6, 0.4))
	local sg = fakePart(folder(land, "SignalsNHT"), "SignalHead", V3.new(CX + 160, 12, CZ), V3.new(2, 4, 2))
	new("SpotLight").Parent = sg
end
local fillNH = folder(bld, "FillNH")
fakeModel(fillNH, "NH_900", V3.new(-12500, 0, -2400), { { "Wall", V3.new(0, 20, 0), V3.new(60, 40, 60) } })
-- (a dense block east of the district: 9,500 parts in a 200-stud square, so circles near the district's east are short)
local dense = folder(land, "DenseTest")
local DX, DZ = -12600, -1500
assert(not ZC.inDistrict(DX, DZ), "the dense block is inside the district")
for i = 0, 9499 do
	local p = new("Part")
	p.Name = "D"
	p.CFrame = CF.new(DX + (i % 100) * 2, 1, DZ + (i // 100) * 2)
	p.Size = V3.new(1, 1, 1)
	p.Anchored = true
	p.Parent = dense
end
local props = folder(SS, "MapProps")
local fall = folder(props, "Fall")
for _, nm in { "Tree1", "Tree3" } do
	local m = fakeModel(fall, nm, V3.new(0, 0, 0), { { "Trunk", V3.new(0, 10, 0), V3.new(2, 20, 2) }, { "Foliage", V3.new(0, 22, 0), V3.new(24, 4, 24) } })
	m.WorldPivot = CF.new(0, 0, 0)
end
local cat = folder(props, "Buildings")
folder(cat, "Prefab")
local pack = folder(cat, "Pack")
for _, b in ZC.buildings do
	if b.kind == "Pack" and not pack:FindFirstChild(b.model) then
		-- (as many parts as the layout says the design has: the budget counts the prototype's own)
		local m = new("Model")
		m.Name = b.model
		fakePart(m, "Wall", V3.new(0, 40, 0), V3.new(120, 80, 100))
		for k = 2, b.parts do fakePart(m, "Trim", V3.new(-55 + (k % 10) * 11, 2 + (k // 10) * 8, -50.5), V3.new(10, 1, 1)) end
		new("PointLight").Parent = m.Wall
		m.WorldPivot = CF.new(0, 0, 0)
		m.Parent = pack
	end
end

----------------------------------------------------------------------------------------------------------------------------
-- FAKE C and L (what 72_district_NH.lua calls); THE KIT: 78_citykit.lua's own "lib" (pure: plan, estimate, extent) with
-- a stand-in build of as many parts as its plan
----------------------------------------------------------------------------------------------------------------------------
local L = {}
L.C = { Sidewalk = C3.fromRGB(150, 146, 140), LineWhite = C3.fromRGB(214, 220, 228), DarkMetal = C3.fromRGB(24, 26, 30), Lamp = C3.fromRGB(255, 220, 170),
	Fall = { C3.fromRGB(196, 120, 52), C3.fromRGB(170, 70, 40), C3.fromRGB(214, 170, 60) } }
L.MV = { Path = "Concrete 1", Concrete = "Concrete 2" }
L.EMBED = { Tree1 = 0.6, Tree3 = 0.6 }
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
local laidParts, byName = 0, {}
local function finite(v: number): boolean
	return v == v and v ~= math.huge and v ~= -math.huge
end
function L.part(props, class)
	local p = new(class or "Part")
	p.Anchored = true
	local parent = props.Parent
	for k, v in props do
		if k ~= "Parent" and k ~= "Tags" then p[k] = v end
	end
	for _, t in props.Tags or {} do p.__tags[t] = true end
	local s, pos = p.Size, p.CFrame.Position
	assert(s.X > 0 and s.Y > 0 and s.Z > 0, "a part with a size not over 0: " .. tostring(props.Name) .. " " .. tostring(s))
	assert(s.X < 2048 and s.Y < 2048 and s.Z < 2048, "a part too big: " .. tostring(props.Name))
	assert(finite(pos.X) and finite(pos.Y) and finite(pos.Z), "a part off the map: " .. tostring(props.Name))
	assert(pos.Y > -40 and pos.Y < 260, "a part at y " .. pos.Y .. ": " .. tostring(props.Name))
	p.Parent = parent
	laidParts += 1
	local nm = tostring(props.Name or class or "Part")
	byName[nm] = (byName[nm] or 0) + 1
	return p
end
function L.deco(props, class)
	props.CanCollide = false
	props.CanQuery = false
	if props.CastShadow == nil then props.CastShadow = false end
	return L.part(props, class)
end
-- (build/map/lib.lua's L.sections / L.secPoint / L.isBox, as they are)
function L.flat(v) return V3.new(v.X, 0, v.Z) end
function L.sections(points, banks, closed)
	local n = #points
	local secs = {}
	local function flat(v) return V3.new(v.X, 0, v.Z) end
	for i = 1, n do
		local prev = points[i - 1] or (closed and points[n]) or nil
		local nxt = points[i + 1] or (closed and points[1]) or nil
		local tin = prev and flat(points[i] - prev).Unit or nil
		local tout = nxt and flat(nxt - points[i]).Unit or nil
		local t = if tin and tout then (tin + tout) else (tin or tout)
		if t.Magnitude < 1e-4 then t = tout or tin end
		t = t.Unit
		local r = t:Cross(V3.new(0, 1, 0)).Unit
		local m = 1
		if tin and tout then
			local rin = tin:Cross(V3.new(0, 1, 0)).Unit
			m = 1 / math.max(0.5, r:Dot(rin))
		end
		secs[i] = { c = points[i], r = r, m = m, bank = banks and banks[i] or 0, t = t }
	end
	return secs
end
function L.secPoint(sec, s)
	local b = math.rad(sec.bank)
	return sec.c + sec.r * (s * sec.m * math.cos(b)) + V3.new(0, 1, 0) * (s * math.sin(b))
end
function L.isBox(s1, s2)
	local d = L.flat(s2.c - s1.c).Unit
	return s1.r:Dot(s2.r) > 0.99999 and math.abs(s1.bank - s2.bank) < 1e-3 and math.abs(d:Dot(s1.r)) < 1e-3 and s1.m < 1.0001 and s2.m < 1.0001
end
function L.beam(a, b, width, thickness, up, props, extend)
	local dir = b - a
	assert(dir.Magnitude > 1e-6, "a beam of no length: " .. tostring(props.Name))
	local len = dir.Magnitude + (extend or 0)
	local look = dir.Unit
	local rightV = look:Cross(up).Unit
	local upV = rightV:Cross(look).Unit
	local p = table.clone(props)
	p.Size = V3.new(width, thickness, len)
	p.CFrame = CF.fromMatrix((a + b) / 2 - upV * (thickness / 2), rightV, upV, -look)
	return L.part(p)
end
local triangles = 0
function L.triangle(a, b, c, thick, props)
	assert(thick > 0, "a triangle with no thickness")
	local area = ((b - a):Cross(c - a)).Magnitude / 2
	assert(area == area, "a NaN triangle")
	if area < 1e-6 then return {} end
	triangles += 1
	local out = {}
	local lo, hi = a:Min(b):Min(c), a:Max(b):Max(c)
	for _ = 1, 2 do
		local pr = table.clone(props)
		pr.Size = V3.new(math.max(0.2, hi.X - lo.X), thick, math.max(0.2, hi.Z - lo.Z))
		pr.CFrame = CF.new(V3.new((lo.X + hi.X) / 2, (lo.Y + hi.Y) / 2 - thick / 2, (lo.Z + hi.Z) / 2))
		local w = L.part(pr, "WedgePart")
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
	assert(opts and opts.up and finite(opts.up.Y), "a painted line with no up")
	painted += 1
	return 1
end

local KitLib = luau.load(fs.readFile("78_citykit.lua"), { debugName = "78_citykit.lua" })(nil, "lib")
local kitBuilt, kitPartsBuilt = 0, 0
local KitFake = setmetatable({
	build = function(spec)
		local P = KitLib.plan(spec)
		local s = P.spec
		local m = new("Model")
		m.Name = s.name
		local h = 15 * s.storeys + 3
		L.part({ Name = "Core", Size = V3.new(s.w - 1.92, h, s.d - 1.92), CFrame = CF.new(0, h / 2, 0), Parent = m })
		for k = 2, P.parts do
			L.part({ Name = "WallPiece", Size = V3.new(7.4, 14.8, 1), CFrame = CF.new(-s.w / 2 + 3.75 + ((k * 7.5) % math.max(7.5, s.w - 7.5)), 7.5 + 15 * ((k // 9) % s.storeys), -s.d / 2), Parent = m })
		end
		m.WorldPivot = CF.new()
		kitBuilt += 1
		kitPartsBuilt += P.parts
		return m, { parts = P.parts, lights = 0, door = P.door * s.scale, plan = P.planKind, storeys = s.storeys, look = s.look }
	end,
}, { __index = KitLib })

local C = { region = "west", rootName = "MXWest", label = "Neon Harbor (west)", map = Map }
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
local roadsLaid, deckParts, lampsLaid = 0, 0, 0
function C.run(path, mode, n)
	if path == "78_citykit.lua" then
		assert(mode == "lib", "C.run 78_citykit.lua " .. tostring(mode))
		return KitFake
	end
	assert(path == "40_roads.lua" and mode == "apply", "C.run " .. path)
	local ch = nil
	for _, c in W.Chains do if c.name == n then ch = c end end
	assert(ch, "no chain " .. n)
	local f = L.folder(roads, n, true)
	-- (one deck part a chord, its top at the chain's own heights + W.TOP: 40_roads' deck line; a lamp of 3 parts and a
	-- light every lampStep at the roadside, none in a lamp gap)
	local along = 0
	for i = 2, #ch.pts do
		local a, b = ch.pts[i - 1], ch.pts[i]
		if (b - a).Magnitude > 0.1 then
			L.beam(a + V3.new(0, W.TOP, 0), b + V3.new(0, W.TOP, 0), ch.width, 2, V3.new(0, 1, 0), { Name = "Deck", Parent = f }, 0)
			deckParts += 1
		end
		local l = (V3.new(b.X, 0, b.Z) - V3.new(a.X, 0, a.Z)).Magnitude
		local step = ch.lampStep or 300
		local k0 = math.floor(along / step)
		local k1 = math.floor((along + l) / step)
		for k = k0 + 1, k1 do
			local s = k * step
			local gap = false
			for _, g in ch.lampGaps or {} do
				if s >= g[1] and s <= g[2] then gap = true end
			end
			if not gap and l > 0.1 then
				local t = (s - along) / l
				local p = a:Lerp(b, t)
				local side = V3.new(-(b.Z - a.Z), 0, b.X - a.X).Unit * (ch.width / 2 + 2)
				local m = new("Model")
				m.Name = "StreetLamp"
				L.part({ Name = "Pole", Size = V3.new(0.9, 24, 0.9), CFrame = CF.new(p + side + V3.new(0, 12 + W.TOP, 0)), Parent = m })
				L.part({ Name = "Head", Size = V3.new(1.5, 0.55, 4), CFrame = CF.new(p + side + V3.new(0, 24 + W.TOP, 0)), Parent = m })
				local gl = L.part({ Name = "Glow", Size = V3.new(1.3, 0.2, 3), CFrame = CF.new(p + side + V3.new(0, 23.6 + W.TOP, 0)), Parent = m })
				new("SpotLight").Parent = gl
				m.Parent = f
				lampsLaid += 1
			end
		end
		along += l
	end
	roadsLaid += 1
	_G.MX_Roads = { finished = true }
	return "laid " .. n
end
local signsRun = 0
function C.city2(path, opts)
	if path == "45_signals.lua" then
		signsRun += 1
		local f = L.folder(land, opts.stops)
		fakePart(f, "StopSign", V3.new(CX, 3, CZ), V3.new(0.4, 6, 0.4))
		return "stub: 45_signals (prefix " .. tostring(opts.prefix) .. ")"
	end
	assert(path == "55_buildings.lua" and opts == "kit", "C.city2 " .. path)
	return { SINK = 0, foundation = function() return false end }
end

----------------------------------------------------------------------------------------------------------------------------
-- RUN every mode in order
----------------------------------------------------------------------------------------------------------------------------
local src = fs.readFile("72_district_NH.lua")
local env = setmetatable({ game = game, workspace = workspace, Instance = Instance, Enum = Enum, Random = Random, RaycastParams = RaycastParams, task = task,
	Vector3 = V3, CFrame = CF, Color3 = C3, Region3 = Region3, Region3int16 = Region3int16, Vector3int16 = Vector3int16, _G = _G,
	typeof = function(v)
		if type(v) == "table" and getmetatable(v) == Inst then return "Instance" end
		return typeof(v)
	end }, { __index = genv })
local chunk = luau.load(src, { debugName = "72_district_NH", environment = env })
local failed = 0
local results = {}
local function run(mode, expect)
	local t0 = os.clock()
	buildRayIndex()
	local ok, res = pcall(chunk, C, mode)
	if not ok then
		failed += 1
		print(("== %s: ERROR %s"):format(mode, tostring(res)))
	else
		print(("== %s (%.1f s)\n%s"):format(mode, os.clock() - t0, tostring(res)))
		if expect and not string.find(tostring(res), expect, 1, true) then
			failed += 1
			print(("   (expected the words: %s)"):format(expect))
		end
	end
	results[mode] = res
	return res
end
local function childCount(path)
	local x = Map
	for _, s in string.split(path, ".") do x = x and x:FindFirstChild(s) end
	return if x then #x:GetChildren() else -1
end
local WATCH = { "MXBuildings.DistrictNH", "MXLand.DistrictNH", "MXLand.StopSignsNHT", "MXLand.SignalsNHT", "MXBuildings.FillNH", "Roads.MXWest" }
local before = {}
for _, f in WATCH do before[f] = childCount(f) end
local deckBefore = #roads:FindFirstChild("WDiagT3"):GetChildren()

run("dry", "unplanned things in the district's footprints: none")
run("apply", "not applied: the flat Bowline still stands")
run("clear", "moved to ServerStorage.MXRemoved.DistrictNHZ1c")
run("dry")
run("terrain", "ground written")
print(("   (terrain: %d tiles written, %d kept, %d columns held, %d not full under their top)"):format(writes, copies, (function()
	local k = 0
	for _ in COLS do k += 1 end
	return k
end)(), nonMono))
run("apply", "not applied: the new roads are not laid")
run("roads", "failed: none")
print(("   (roads: %d chains laid, %d deck parts, %d lamps)"):format(roadsLaid, deckParts, lampsLaid))
run("apply", "Bowline revised")
local n, lights = 0, 0
for _, root in { Map.MXBuildings:FindFirstChild("DistrictNH"), Map.MXLand:FindFirstChild("DistrictNH") } do
	for _, d in (if root then root:GetDescendants() else {}) do
		if d:IsA("BasePart") then n += 1 elseif d:IsA("Light") then lights += 1 end
	end
end
print(("   (after apply: %d parts and %d lights of this builder in the fake place; %d triangles; the kit built %d buildings, %d parts; 45_signals run %d)"):format(
	n, lights, triangles, kitBuilt, kitPartsBuilt, signsRun))
if lights > 0 then
	failed += 1
	print("   FAIL: the builder's own folders hold lights")
end
local drops = 0
for _ in string.gmatch(tostring(results.apply), "DROP ") do drops += 1 end
print(("   (the dense block made the budget short: %d drops listed)"):format(drops))
if drops == 0 then
	failed += 1
	print("   FAIL: nothing dropped beside the dense block")
end
local names = {}
for k, v in byName do table.insert(names, ("%s %d"):format(k, v)) end
table.sort(names)
print("   parts by name: " .. table.concat(names, ", "))
-- (the fake's rays, like Studio's in one step, do not see the pavings apply laid: "bays" as its own step, rays rebuilt)
run("bays", "bays painted: 501")
run("bays", "bays painted: 501")
print(("   (bays: lines painted in all %d by the two runs; the fake paint makes no SurfaceGui, so the clearing is not tested here)"):format(painted))
run("clear", "not cleared")
-- the breakables pass's stand-in: tag the Models it knows (so "check" sees what the real one would tag)
for _, d in Map:GetDescendants() do
	if d:IsA("Model") and (d.Name == "Bench" or d.Name == "Tree1" or d.Name == "Tree3" or d.Name == "StreetLamp") then
		d.__tags.Breakable = true
	end
end
run("check", "RESULT")
run("undo", "undone")
local same = true
for _, f in WATCH do
	local now = childCount(f)
	if now ~= before[f] then
		same = false
		print(("   after undo %s has %d children (before the clear %d)"):format(f, now, before[f]))
	end
end
local deckAfter = #roads:FindFirstChild("WDiagT3"):GetChildren()
if deckAfter ~= deckBefore then
	same = false
	print(("   after undo WDiagT3 holds %d (the flat's %d)"):format(deckAfter, deckBefore))
end
local flatBack = false
for _, m in Map.MXBuildings.DistrictNH:GetChildren() do
	if m:GetAttribute("Z1b") then flatBack = true end
end
if not flatBack then
	same = false
	print("   after undo the flat Bowline's building is not back")
end
print(("   (undo: every folder the clear took from back as it was: %s; terrain pastes %d)"):format(tostring(same), pastes))
print(("parts laid by the fake library in all: %d (decks %d); lines painted: %d; chains laid: %d; rays %d"):format(laidParts, deckParts, painted, roadsLaid, rays))
print(("RESULT: %d modes failed%s"):format(failed + (if same then 0 else 1), if same then "" else " (and undo did not restore the folders)"))
