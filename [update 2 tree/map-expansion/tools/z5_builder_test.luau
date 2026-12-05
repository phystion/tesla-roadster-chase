--!nocheck
-- tools/z5_builder_test.luau (contract Z5, phase 2, 2026-11-24): runs 72_district_H.lua OFFLINE, every mode in its run
-- order, on the real layouts (today's layouts/main.lua for the first "dry", then layouts/main_z5.lua as if copied) and a
-- FAKE place built from the place's OWN MEASURE of Halo City's east side (tools/z5_data/measured.json, from the planning
-- session's stage_readback/Z5_units.lua and Z5_buildings.lua: every unit in the box x 11380 .. 12960, z -6230 .. -3010
-- at its centre and size with its attributes, every City 2 building), today's Shared/RoadNetwork and UI/MapData text
-- (src, read only), a dense block of parts west of the district (so "apply" must drop where a circle is short), the
-- catalogue's designs and the Fall trees. The fake instances, terrain and rays are contract Z1c's
-- (tools/z1c_builder_test.luau, read only; copied here and changed). What it proves: every mode runs to its end with no
-- error on the real data; "dry" finds NOTHING unplanned inside the district (the plan against the measured place);
-- the text steps cut and put back byte for byte; what each mode lays; every piece's numbers finite and its size over 0;
-- "apply" measures the budget and drops in its order; "undo" leaves the place's folders as "clear" found them. What it
-- cannot: Roblox's own geometry and queries, the real road layer and its paint, 45_signals' poles (a stand-in), real
-- terrain. Not a test of how anything looks.
--   lune run tools/z5_builder_test.luau        (from the map-expansion folder)
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")

local V3, CF, C3 = roblox.Vector3, roblox.CFrame, roblox.Color3
local genv = getfenv(1)
local ROOT = "C:/Users/physt/Desktop/Roblox Games/Fast Games/Roadster Escape/"
local MX = ROOT .. "[update 2 tree/map-expansion/"
local CITY2 = ROOT .. "[update 2 tree/city2/"

----------------------------------------------------------------------------------------------------------------------------
-- the layouts, as layout.lua loads them (tools/z2_lib.luau's way)
----------------------------------------------------------------------------------------------------------------------------
local function loadLayout(path)
	local src = fs.readFile(path)
	local G = setmetatable({}, { __index = _G })
	local env = setmetatable({ Vector3 = V3, _G = G }, { __index = genv })
	local LC = {}
	function LC.city2(p, ...)
		local s = (string.gsub(fs.readFile(CITY2 .. p), "\r", ""))
		return luau.load(s, { debugName = "city2/" .. p, environment = setmetatable({ Vector3 = V3 }, { __index = genv }) })(LC, ...)
	end
	local W = luau.load(src, { debugName = path, environment = env })(LC)
	W.region = "main"
	return W
end
local t0 = os.clock()
local W0 = loadLayout(MX .. "layouts/main.lua")
local W5 = loadLayout(MX .. "layouts/main_z5.lua")
local Z = assert(W5.Z5, "main_z5.lua has no Z5 block")
print(("(the two layouts loaded in %.1f s; the Z5 block's own checks passed at load)"):format(os.clock() - t0))
local copied = false -- (layouts/main.lua is today's until the test "copies" main_z5 over it)

----------------------------------------------------------------------------------------------------------------------------
-- FAKE INSTANCES (contract Z1c's; a Part's Shape is Block unless set; Source kept as a property so a clone carries it)
----------------------------------------------------------------------------------------------------------------------------
local Enum
local BASEPARTS = { Part = true, WedgePart = true, CornerWedgePart = true, MeshPart = true, TrussPart = true }
local LIGHTS = { SpotLight = true, PointLight = true, SurfaceLight = true }
local Inst = {}
local all = {}
local function isA(cls, want)
	if cls == want then return true end
	if want == "BasePart" then return BASEPARTS[cls] == true end
	if want == "Light" then return LIGHTS[cls] == true end
	if want == "PVInstance" then return BASEPARTS[cls] == true or cls == "Model" end
	if want == "LuaSourceContainer" then return cls == "ModuleScript" or cls == "LocalScript" or cls == "Script" end
	if want == "Instance" then return true end
	return false
end
local methods = {}
local function new(cls)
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
-- FAKE SERVICES, TERRAIN (per column), RAYS, BOUNDS QUERIES, ENUMS, RANDOM, TASK
----------------------------------------------------------------------------------------------------------------------------
local game = new("DataModel")
game.Name = "Game"
local workspace = new("Workspace")
workspace.Name = "Workspace"
workspace.Parent = game
local SS = new("ServerStorage")
SS.Name = "ServerStorage"
SS.Parent = game
local RS = new("ReplicatedStorage")
RS.Name = "ReplicatedStorage"
RS.Parent = game
local SP = new("StarterPlayer")
SP.Name = "StarterPlayer"
SP.Parent = game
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
local updates = 0
local SES = {
	GetEditorSource = function(_, s) return assert(s.__props.Source, "no source: " .. s.__props.Name) end,
	UpdateSourceAsync = function(_, s, fn)
		s.__props.Source = fn(s.__props.Source)
		updates += 1
	end,
}
local services = { ServerStorage = SS, CollectionService = CollectionService, Workspace = workspace, ReplicatedStorage = RS, StarterPlayer = SP,
	ScriptEditorService = SES, ChangeHistoryService = { SetWaypoint = function() end }, RunService = { IsEdit = function() return true end, IsRunning = function() return false end } }
methods.GetService = function(_, name) return assert(services[name], "no fake service " .. name) end

local COLS = {}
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
local rays, bounds = 0, 0
local function filtered(params)
	local exclude, include, terrainToo = {}, nil, true
	if params and params.FilterType == "Exclude" then
		for _, e in params.FilterDescendantsInstances or {} do
			exclude[e] = true
			for _, d in methods.GetDescendants(e) do exclude[d] = true end
		end
	end
	if params and params.FilterType == "Include" then
		include, terrainToo = {}, false
		for _, e in params.FilterDescendantsInstances or {} do
			if e == Terrain then terrainToo = true end
			include[e] = true
			for _, d in methods.GetDescendants(e) do include[d] = true end
		end
	end
	return exclude, include, terrainToo
end
function methods.Raycast(o, origin, dir, params)
	rays += 1
	local x, z = origin.X, origin.Z
	local best, bestT = nil, math.huge
	local exclude, include, terrainToo = filtered(params)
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
					local t0_, t1_, ok = 0, 1, true
					for _, ax in { "X", "Y", "Z" } do
						local da = e[ax] - a[ax]
						if math.abs(da) < 1e-9 then
							if a[ax] < -s[ax] or a[ax] > s[ax] then ok = false end
						else
							local u0, u1 = (-s[ax] - a[ax]) / da, (s[ax] - a[ax]) / da
							if u0 > u1 then u0, u1 = u1, u0 end
							t0_, t1_ = math.max(t0_, u0), math.min(t1_, u1)
							if t0_ > t1_ then ok = false end
						end
					end
					if ok and t0_ < bestT then
						bestT = t0_
						best = { Position = origin + dir * t0_, Instance = p, Normal = V3.new(0, 1, 0), Material = "Plastic" }
					end
				end
			end
		end
	end
	if terrainToo and dir.Y < 0 and math.abs(dir.X) < 1e-9 and math.abs(dir.Z) < 1e-9 then
		local g = (if copied then W5 else W0).height(x, z)
		if g <= origin.Y and g >= origin.Y + dir.Y then
			local t = (g - origin.Y) / dir.Y
			if t < bestT then best = { Position = V3.new(x, g, z), Instance = Terrain, Normal = V3.new(0, 1, 0), Material = "Grass" } end
		end
	end
	return best
end
function methods.GetPartBoundsInRadius(o, pos, r, params)
	bounds += 1
	local exclude, include = filtered(params)
	local res, seen = {}, {}
	for gx = math.floor((pos.X - r) / 64), math.floor((pos.X + r) / 64) do
		for gz = math.floor((pos.Z - r) / 64), math.floor((pos.Z + r) / 64) do
			for _, p in rayCells[gx .. "," .. gz] or {} do
				if seen[p] then continue end
				seen[p] = true
				if not exclude[p] and not p.__destroyed and (not include or include[p]) then
					local c, s = p.__props.CFrame.Position, p.__props.Size
					if (c - pos).Magnitude <= r + s.Magnitude / 2 then table.insert(res, p) end
				end
			end
		end
	end
	return res
end
local RaycastParams = { new = function() return { FilterType = "Exclude", FilterDescendantsInstances = {} } end }
local OverlapParams = { new = function() return { FilterType = "Exclude", FilterDescendantsInstances = {} } end }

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
local Vector3int16 = { new = function(x, y, z) return { X = x, Y = y, Z = z } end }
local Region3int16 = { new = function(a, b) return { a, b } end }

----------------------------------------------------------------------------------------------------------------------------
-- THE FAKE PLACE: the measured units and buildings of the box (their paths, centres, sizes, parts, lights, attributes),
-- today's RoadNetwork and MapData text, MapProps, a dense block west of the district
----------------------------------------------------------------------------------------------------------------------------
local function folderAt(path)
	local cur = game
	for i, seg in string.split(path, "/") do
		if i == 1 and seg == "Map" then cur = workspace end
		local f = cur:FindFirstChild(seg)
		if not f then
			f = new("Folder")
			f.Name = seg
			f.Parent = cur
		end
		cur = f
	end
	return cur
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
local function attrValue(v)
	if type(v) ~= "string" then return v end
	local a, b, c = string.match(v, "^%s*(%-?[%d%.]+),%s*(%-?[%d%.]+),%s*(%-?[%d%.]+)%s*$")
	if a then return V3.new(tonumber(a), tonumber(b), tonumber(c)) end
	if v == "true" then return true elseif v == "false" then return false end
	local n = tonumber(v)
	if n then return n end
	return v
end
local MEAS = serde.decode("json", fs.readFile(MX .. "tools/z5_data/measured.json"))
local Map = folderAt("Map")
local nUnits, nInside = 0, 0
for _, u in MEAS.units do
	if string.find(u.path, "City2Buildings", 1, true) then continue end -- (the buildings come from their own rows below)
	local parent = folderAt(u.path)
	local c = V3.new(u.c[1], u.c[2], u.c[3])
	local s = V3.new(math.max(0.2, u.s[1]), math.max(0.2, u.s[2]), math.max(0.2, u.s[3]))
	local inst
	if u.class == "Model" then
		inst = new("Model")
		inst.Name = u.name
		local first = fakePart(inst, "Body", c, s)
		for k = 2, (u.parts or 1) do fakePart(inst, "Piece", c + V3.new(0, 0.01 * k, 0), V3.new(0.5, 0.5, 0.5)) end
		for _ = 1, (u.lights or 0) do new("SpotLight").Parent = first end
		inst.WorldPivot = CF.new(c)
		inst.Parent = parent
	else
		inst = fakePart(parent, u.name, c, s)
		for _ = 1, (u.lights or 0) do new("SpotLight").Parent = inst end
	end
	for k, v in u.attrs or {} do inst:SetAttribute(k, attrValue(v)) end
	if u.name == "TrafficSignal" then inst.__tags.TrafficSignal = true end
	nUnits += 1
	if u.inside then nInside += 1 end
end
local nBld = 0
for _, b in MEAS.buildings do
	local parent = folderAt("Map/City2Buildings/" .. b.folder)
	local m = new("Model")
	m.Name = b.name
	local c = V3.new(tonumber(b.px), tonumber(b.py) + tonumber(b.sy) / 2, tonumber(b.pz))
	fakePart(m, "Body", c, V3.new(tonumber(b.sx), tonumber(b.sy), tonumber(b.sz)))
	for k = 2, tonumber(b.parts) or 1 do fakePart(m, "Piece", c + V3.new(0, 0.01 * k, 0), V3.new(0.5, 0.5, 0.5)) end
	m.WorldPivot = CF.new(tonumber(b.px), tonumber(b.py), tonumber(b.pz))
	m.Parent = parent
	nBld += 1
end
print(("(the fake place: %d measured units (%d inside the edge), %d City 2 buildings)"):format(nUnits, nInside, nBld))
-- (a dense block WEST of the district, outside it: 2,600 parts in a 100-stud square within 1,024 of THE RING and the
-- two west bridges, so "apply" has circles that are short and must drop)
local dense = folderAt("Map/MXLand/DenseTest")
local DX, DZ = 11320, -4700
assert(not Z.inDistrict(DX, DZ) and not Z.inDistrict(DX + 200, DZ + 200), "the dense block is inside the district")
for i = 0, 2599 do
	local p = new("Part")
	p.Name = "D"
	p.CFrame = CF.new(DX + (i % 100) * 2, 1, DZ + (i // 100) * 2)
	p.Size = V3.new(1, 1, 1)
	p.Anchored = true
	p.Parent = dense
end
-- the scripts' text
local shared = folderAt("ReplicatedStorage/Shared")
local RNmod = new("ModuleScript")
RNmod.Name = "RoadNetwork"
RNmod.Source = (string.gsub(fs.readFile(ROOT .. "src/Shared/RoadNetwork.lua"), "\r", ""))
RNmod.Parent = shared
local RN_TODAY = RNmod.Source
local ui = folderAt("StarterPlayer/StarterPlayerScripts/UI")
local MD = new("ModuleScript")
MD.Name = "MapData"
MD.Source = (string.gsub(fs.readFile(ROOT .. "src/Client/UI/MapData.lua"), "\r", ""))
MD.Parent = ui
local MD_TODAY = MD.Source
local orig = folderAt("ServerStorage/MT2Assets/MapOriginals")
local MDcopy = new("StringValue")
MDcopy.Name = "MapData"
MDcopy.Value = MD_TODAY
MDcopy.Parent = orig
-- MapProps: the Fall trees and the catalogue's Pack designs used (as many parts as the layout says the design has)
local fall = folderAt("ServerStorage/MapProps/Fall")
for _, nm in { "Tree1", "Tree3" } do
	local m = new("Model")
	m.Name = nm
	fakePart(m, "Trunk", V3.new(0, 10, 0), V3.new(2, 20, 2))
	fakePart(m, "Foliage", V3.new(0, 22, 0), V3.new(24, 4, 24))
	m.WorldPivot = CF.new(0, 0, 0)
	m.Parent = fall
end
folderAt("ServerStorage/MapProps/Buildings/Prefab")
local pack = folderAt("ServerStorage/MapProps/Buildings/Pack")
for _, b in Z.buildings do
	if b.kind == "Pack" and not pack:FindFirstChild(b.model) then
		local m = new("Model")
		m.Name = b.model
		fakePart(m, "Wall", V3.new(0, 40, 0), V3.new(100, 80, 100))
		for k = 2, b.parts do fakePart(m, "Trim", V3.new(-45 + (k % 10) * 10, 2 + (k // 10) * 8, -50.5), V3.new(9, 1, 1)) end
		new("PointLight").Parent = m.Wall
		m.WorldPivot = CF.new(0, 0, 0)
		m.Parent = pack
	end
end

----------------------------------------------------------------------------------------------------------------------------
-- FAKE C and L (what 72_district_H.lua calls); THE KIT: 78_citykit.lua's own "lib" (plan, estimate) with a stand-in build
----------------------------------------------------------------------------------------------------------------------------
local L = {}
L.C = { Sidewalk = C3.fromRGB(150, 146, 140), LineWhite = C3.fromRGB(214, 220, 228), DarkMetal = C3.fromRGB(24, 26, 30), Lamp = C3.fromRGB(255, 220, 170),
	Fall = { C3.fromRGB(196, 120, 52), C3.fromRGB(170, 70, 40), C3.fromRGB(214, 170, 60) } }
L.MV = { Path = "Concrete 1", Concrete = "Concrete 1" }
L.EMBED = { Tree1 = 0.8, Tree3 = 0.8 }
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
local function finite(v) return v == v and v ~= math.huge and v ~= -math.huge end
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
	assert(pos.Y > -60 and pos.Y < 260, "a part at y " .. pos.Y .. ": " .. tostring(props.Name))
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
local neonParts = 0
function L.neon(props)
	props.Light = nil
	props.Material = Enum.Material.SmoothPlastic
	neonParts += 1
	return L.deco(props)
end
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
		table.insert(out, L.part(pr, "WedgePart"))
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

local KitLib = luau.load(fs.readFile(MX .. "78_citykit.lua"), { debugName = "78_citykit.lua" })(nil, "lib")
assert(KitLib.Looks and KitLib.Looks.halo, "78_citykit.lua has no look halo")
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

local env -- (the builder's environment; set below)
local C = { region = "main", rootName = "MXMain", label = "MX Main", map = Map }
C.ROAD = { Name = "Deck" }
C.WALL = { Material = Enum.Material.Concrete, MaterialVariant = "DP Wall" }
function C.world() return if copied then W5 else W0 end
function C.lib() return L end
function C.waypoint(name) end
function C.load(path, ...)
	if path == "layouts/main_z5.lua" then return loadLayout(MX .. path) end
	local src = (string.gsub(fs.readFile(MX .. path), "\r", ""))
	return luau.load(src, { debugName = path, environment = env })(...)
end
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
local roadsRoot = folderAt("Map/Roads/MXMain")
local roadsLaid, deckParts, lampsLaid = 0, 0, 0
function C.run(path, mode, n)
	if path == "78_citykit.lua" then
		assert(mode == "lib", "C.run 78_citykit.lua " .. tostring(mode))
		return KitFake
	end
	assert(path == "40_roads.lua" and mode == "apply", "C.run " .. path)
	local ch = nil
	for _, c in C.world().Chains do if c.name == n then ch = c end end
	assert(ch, "no chain " .. n)
	local f = L.folder(roadsRoot, n, true)
	-- (40_roads' own: the first point 0.05 low on a lowStart; the trims move the end points along their chords)
	local pts = {}
	for i, p in ch.pts do pts[i] = p - V3.new(0, if ch.lowStart and i == 1 then 0.05 else 0, 0) end
	if ch.trim0 then pts[1] += (pts[2] - pts[1]).Unit * ch.trim0 end
	if ch.trim1 then pts[#pts] += (pts[#pts - 1] - pts[#pts]).Unit * ch.trim1 end
	local along = 0
	for i = 2, #pts do
		local a, b = pts[i - 1], pts[i]
		if (b - a).Magnitude > 0.1 then
			L.beam(a + V3.new(0, W5.TOP, 0), b + V3.new(0, W5.TOP, 0), ch.width, 2, V3.new(0, 1, 0), { Name = "Deck", Parent = f }, 0)
			deckParts += 1
		end
		local l = (V3.new(b.X, 0, b.Z) - V3.new(a.X, 0, a.Z)).Magnitude
		local step = ch.lampStep or 300
		for k = math.floor(along / step) + 1, math.floor((along + l) / step) do
			local s = k * step
			local gap = false
			for _, g in ch.lampGaps or {} do
				if s >= g[1] and s <= g[2] then gap = true end
			end
			if not gap and l > 0.1 then
				local p = a:Lerp(b, (s - along) / l)
				local side = V3.new(-(b.Z - a.Z), 0, b.X - a.X).Unit * (ch.width / 2 + 3)
				local m = new("Model")
				m.Name = "StreetLamp"
				L.part({ Name = "Pole", Size = V3.new(0.9, 24, 0.9), CFrame = CF.new(p + side + V3.new(0, 12, 0)), Parent = m })
				L.part({ Name = "Head", Size = V3.new(1.5, 0.55, 4), CFrame = CF.new(p + side + V3.new(0, 24, 0)), Parent = m })
				local gl = L.part({ Name = "Glow", Size = V3.new(1.3, 0.2, 3), CFrame = CF.new(p + side + V3.new(0, 23.6, 0)), Parent = m })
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
	assert(path == "45_signals.lua", "C.city2 " .. path)
	assert(opts.root == "MXMain" and opts.prefix == "MXDH_" and opts.signals == "SignalsDH" and opts.stops == "StopSignsDH", "45_signals options")
	signsRun += 1
	-- (a stand-in: four poles at each lit crossing with the attributes 45_signals gives them, a stop sign at each give-way)
	local land = folderAt("Map/MXLand")
	local fs_ = L.folder(land, opts.signals, true)
	local ft = L.folder(land, opts.stops, true)
	for _, key in { "XM", "XC" } do
		local j = Z.junctions[key]
		for _, d in { { -30, -30 }, { 30, -30 }, { -30, 30 }, { 30, 30 } } do
			local m = new("Model")
			m.Name = "TrafficSignal"
			fakePart(m, "Pole", V3.new(j.x + d[1], 9, j.z + d[2]), V3.new(0.9, 18, 0.9))
			m:SetAttribute("SignalJunction", j.node)
			m.__tags.TrafficSignal = true
			m.Parent = fs_
		end
	end
	for _, key in { "FN", "FS", "RCN", "RMN", "RMS", "LT", "CT", "DK", "GD" } do
		local j = Z.junctions[key]
		local m = new("Model")
		m.Name = "StopSign"
		fakePart(m, "Pole", V3.new(j.x + 20, 3, j.z + 20), V3.new(0.4, 6, 0.4))
		m.Parent = ft
	end
	return "stub: 45_signals (lights at 2, stop signs at 9 junctions)"
end

----------------------------------------------------------------------------------------------------------------------------
-- RUN every mode in order
----------------------------------------------------------------------------------------------------------------------------
local function loadstringFake(src, name)
	local ok, fn = pcall(luau.load, src, { debugName = name, environment = setmetatable({ Vector3 = V3, CFrame = CF, Color3 = C3 }, { __index = genv }) })
	if ok then return fn end
	return nil, tostring(fn)
end
local function requireFake(m)
	local fn = assert(loadstringFake(m.Source, m.Name))
	return fn()
end
env = setmetatable({ game = game, workspace = workspace, Instance = Instance, Enum = Enum, Random = Random, RaycastParams = RaycastParams, OverlapParams = OverlapParams,
	task = task, Vector3 = V3, CFrame = CF, Color3 = C3, Region3 = Region3, Region3int16 = Region3int16, Vector3int16 = Vector3int16, _G = _G,
	loadstring = loadstringFake, require = requireFake,
	typeof = function(v)
		if type(v) == "table" and getmetatable(v) == Inst then return "Instance" end
		return typeof(v)
	end }, { __index = genv })
local src = fs.readFile(MX .. "72_district_H.lua")
local chunk = luau.load(src, { debugName = "72_district_H", environment = env })
local failed = 0
local results = {}
local function run(mode, expect, opt)
	local t1 = os.clock()
	buildRayIndex()
	local ok, res = pcall(chunk, C, mode, opt)
	if not ok then
		failed += 1
		print(("== %s: ERROR %s"):format(mode, tostring(res)))
	else
		local text = tostring(res)
		if #text > 6000 then text = string.sub(text, 1, 6000) .. "\n   ..." end
		print(("== %s (%.1f s)\n%s"):format(mode, os.clock() - t1, text))
		if expect and not string.find(tostring(res), expect, 1, true) then
			failed += 1
			print(("   FAIL: expected the words: %s"):format(expect))
		end
	end
	results[mode] = res
	return res
end
local function check(cond, what)
	if not cond then
		failed += 1
		print("   FAIL: " .. what)
	else
		print("   ok: " .. what)
	end
end
local function childCount(path)
	local x = game
	for i, s in string.split(path, ".") do
		x = x and (if i == 1 and s == "Workspace" then workspace else x:FindFirstChild(s))
	end
	return if x then #x:GetChildren() else -1
end
local WATCH = { "Workspace.Map.Roads.City2.AeroEast", "Workspace.Map.Roads.City2.OuterN", "Workspace.Map.Roads.City2.OuterS", "Workspace.Map.City2Land.Signals",
	"Workspace.Map.City2Land.StopSigns", "Workspace.Map.City2Land.Woods", "Workspace.Map.City2Buildings.Outer", "Workspace.Map.Roads.City2" }
local before = {}
for _, f in WATCH do before[f] = childCount(f) end

-- 1. "dry" with nothing of phase 2 in the place (the layout NOT copied: the builder reads main_z5.lua itself)
run("dry", "unplanned things inside the district: none")
check(string.find(tostring(results.dry), "NOT copied yet", 1, true) ~= nil, "dry says the layout is not copied")
check(string.find(tostring(results.dry), "in a new deck's way: nothing", 1, true) ~= nil, "dry: nothing in a new deck's way")
-- 2. the text step on RoadNetwork, there and back
run("netcut", "RoadNetwork:")
local cutText = RNmod.Source
check(cutText ~= RN_TODAY, "netcut changed RoadNetwork")
run("netcut", "cut already")
run("netuncut", "every City 2 line back")
check(RNmod.Source == RN_TODAY, "netuncut gives today's RoadNetwork byte for byte")
run("netcut", "RoadNetwork:")
check(RNmod.Source == cutText, "netcut again gives the same text")
-- 3. the map's footprints, there and back
run("mapcut", "footprints out")
local mdCut = MD.Source
check(mdCut ~= MD_TODAY and MDcopy.Value ~= MD_TODAY, "mapcut changed MapData and its stored copy")
run("mapcut", "cut already")
run("mapuncut")
check(MD.Source == MD_TODAY and MDcopy.Value == MD_TODAY, "mapuncut gives MapData and its stored copy back byte for byte")
run("mapcut", "footprints out")
-- 4. the layout copied; "net" (60_world's) stood in for by the set A road data tools/z5_net.luau wrote
copied = true
run("apply", "not applied: the new roads are not laid")
run("clear", "moved to ServerStorage.MXRemoved.DistrictH")
run("dry", "to move: 0 of City 2's road folders")
run("terrain", "ground written")
print(("   (terrain: %d tiles written, %d kept, %d columns held, %d not full under their top)"):format(writes, copies, (function()
	local k = 0
	for _ in COLS do k += 1 end
	return k
end)(), nonMono))
run("roads", "failed: none")
print(("   (roads: %d chains laid, %d deck parts, %d lamps)"):format(roadsLaid, deckParts, lampsLaid))
run("apply", "not applied: the road data has not the district's network")
RNmod.Source = (string.gsub(fs.readFile(MX .. "tools/z5_data/RoadNetwork_z5_A.lua.txt"), "\r", ""))
run("apply", "DOUBLE HELIX: sidewalks")
local n, lights = 0, 0
for _, root in { Map.MXBuildings:FindFirstChild("DistrictH"), Map.MXLand:FindFirstChild("DistrictH") } do
	for _, d in (if root then root:GetDescendants() else {}) do
		if d:IsA("BasePart") then n += 1 elseif d:IsA("Light") then lights += 1 end
	end
end
print(("   (after apply: %d parts and %d lights of this builder in the fake place; %d triangles; matte strips %d; the kit built %d buildings, %d parts; 45_signals run %d)"):format(
	n, lights, triangles, neonParts, kitBuilt, kitPartsBuilt, signsRun))
check(lights == 0, "the builder's own folders hold no light (the Pack designs' lights taken out)")
local drops = 0
for _ in string.gmatch(tostring(results.apply), "DROP ") do drops += 1 end
check(drops > 0, ("the dense block made the budget short: %d drops listed"):format(drops))
check(string.find(tostring(results.apply), "FAILED", 1, true) == nil, "no part of apply failed")
local names = {}
for k, v in byName do table.insert(names, ("%s %d"):format(k, v)) end
table.sort(names)
print("   parts by name: " .. table.concat(names, ", "))
run("apply", "stands already")
run("clear", ": 0 in all", nil)
-- the breakables pass's stand-in: tag the Models it knows
for _, d in Map:GetDescendants() do
	if d:IsA("Model") and (d.Name == "Bench" or d.Name == "Tree1" or d.Name == "Tree3" or d.Name == "StreetLamp") then d.__tags.Breakable = true end
end
run("check", "RESULT")
-- 5. undo, and the text steps back
run("undo", "undone")
local same = true
for _, f in WATCH do
	local now = childCount(f)
	if now ~= before[f] then
		same = false
		print(("   after undo %s has %d children (before the clear %d)"):format(f, now, before[f]))
	end
end
check(same, "undo: every folder the clear took from back as it was")
check(Map.MXBuildings:FindFirstChild("DistrictH") == nil and Map.MXLand:FindFirstChild("DistrictH") == nil and Map.MXLand:FindFirstChild("SignalsDH") == nil,
	"undo: this builder's folders gone")
local rest = 0
for _, n_ in Z.chains do
	if roadsRoot:FindFirstChild(n_) then rest += 1 end
end
check(rest == 0, "undo: the 20 road folders gone")
copied = false
RNmod.Source = cutText
run("netuncut", "every City 2 line back")
check(RNmod.Source == RN_TODAY, "after undo, netuncut: today's RoadNetwork")
run("mapuncut")
check(MD.Source == MD_TODAY and MDcopy.Value == MD_TODAY, "after undo, mapuncut: today's MapData")
print(("parts laid by the fake library in all: %d (decks %d); chains laid: %d; rays %d; bounds queries %d; script updates %d; terrain pastes %d"):format(
	laidParts, deckParts, roadsLaid, rays, bounds, updates, pastes))
print(("RESULT: %d failed"):format(failed))
