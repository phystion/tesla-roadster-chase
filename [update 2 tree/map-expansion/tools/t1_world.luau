--!nocheck
-- tools/t1_world.luau (contract T1b): 79_tunnels.lua run in a FAKE WORLD (Lune), every mode in the session's order, with
-- the standing builders it calls (common.lua, city2/common.lua, layout.lua, layouts/main_t1.lua as layouts/main.lua,
-- 40_roads.lua, city2/40_roads.lua, build/map/lib.lua: all the real files), and THE CARVE PROVEN ON A VOXEL MODEL.
-- The world: Jackpot City's ground as a voxel grid (the city's paved level -0.2: the cell [-4, 0) at occupancy 0.45 over
-- full cells), the things that stand round the pilot as the layouts and the F4 dump place them (fill buildings J_026,
-- J_027, J_030, J_092, J_095, J_096, J_104; the Skyway Park's lawn tiles, palms and benches; the car park's tiles; AvWest's
-- and AvEast's decks, sidewalks, kerb palms and lamps; the Strip's deck and two lamps over THE VAULT), and RoadNetwork as
-- tools/t1_net.luau wrote it (the session's "net"). NOT Roblox: parts are boxes (vertical cylinders exact), rays and
-- box queries are exact for those; the terrain's surface is modelled CONSERVATIVELY: a solid cell's ground reaches up to
-- 2 studs past its box in every direction (the contract's rule: at most 2 into the empty cell beside it).
-- This Lune's CFrame.lookAt points backwards along Z: corrected HERE (never in the builder).
--   lune run tools/t1_world.luau [stop]     ("stop": an unplanned building is put in the shaft; "dry" must say STOP)
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")
local process = require("@lune/process")
local ROOT = "C:/Users/physt/Desktop/Roblox Games/Fast Games/Roadster Escape/"
local WORK = ROOT .. "[update 2 tree/map-expansion/"
local STOP_TEST = process.args[1] == "stop"
local V3 = roblox.Vector3
local Vector3 = setmetatable({ xAxis = V3.new(1, 0, 0), yAxis = V3.new(0, 1, 0), zAxis = V3.new(0, 0, 1), zero = V3.new(0, 0, 0), one = V3.new(1, 1, 1) }, { __index = V3 })
local CF0 = roblox.CFrame
local CFrame = setmetatable({
	lookAt = function(at, target, up)
		local look = (target - at).Unit
		local right = look:Cross(up or V3.new(0, 1, 0))
		if right.Magnitude < 1e-6 then right = look:Cross(V3.new(0, 0, 1)) end
		right = right.Unit
		return CF0.fromMatrix(at, right, right:Cross(look), -look)
	end,
}, { __index = CF0 })
local Enum = roblox.Enum
local lines, fails = {}, 0
local function say(fmt, ...)
	local s = string.format(fmt, ...)
	print(s)
	table.insert(lines, s)
end
local function fail(fmt, ...)
	fails += 1
	say("FAIL: " .. fmt, ...)
end

-- Random (a stand-in: deterministic)
local Random = {}
Random.__index = Random
function Random.new(seed)
	local s = math.floor(seed or 7) % 4294967296
	if s == 0 then s = 2463534242 end
	return setmetatable({ s = s }, Random)
end
function Random:_n()
	local x = self.s
	x = bit32.bxor(x, bit32.lshift(x, 13))
	x = bit32.bxor(x, bit32.rshift(x, 17))
	x = bit32.bxor(x, bit32.lshift(x, 5))
	self.s = x
	return x
end
function Random:NextNumber(a, b)
	local u = self:_n() / 4294967296
	return if a then a + (b - a) * u else u
end
function Random:NextInteger(a, b)
	return a + math.floor(self:_n() / 4294967296 * (b - a + 1))
end

----------------------------------------------------------------------------------------------------------------------------
-- INSTANCES
----------------------------------------------------------------------------------------------------------------------------
local SUPER = {
	Part = "BasePart", WedgePart = "BasePart", MeshPart = "BasePart", UnionOperation = "BasePart", Terrain = "BasePart",
	BasePart = "PVInstance", Model = "PVInstance", Workspace = "Model", PVInstance = "Instance", Folder = "Instance",
	SpotLight = "Light", SurfaceLight = "Light", PointLight = "Light", Light = "Instance", SurfaceGui = "Instance", Frame = "GuiObject",
	TextLabel = "GuiObject", GuiObject = "Instance", UICorner = "Instance", UIStroke = "Instance", TerrainRegion = "Instance", ModuleScript = "Instance",
	DataModel = "Instance", Attachment = "Instance", Service = "Instance",
}
local function isA(class, want)
	local c = class
	while c do
		if c == want then return true end
		c = SUPER[c]
	end
	return want == "Instance"
end
local Inst = {}
local tagged = {} -- tag -> { [inst] = true }
local spatialDirty = true
local allParts = {} -- [inst] = true (parts in the DataModel)
local DM -- the DataModel
local methods = {}
local function new(class, name)
	local o = { _class = class, _props = { Name = name or class }, _children = {}, _attrs = {}, _tags = {} }
	if isA(class, "BasePart") then
		o._props.Anchored, o._props.CanCollide, o._props.CanQuery, o._props.CanTouch = false, true, true, true
		o._props.Size = V3.new(4, 1, 2)
		o._props.CFrame = CF0.new()
		o._props.Transparency = 0
		o._props.Shape = Enum.PartType.Block
	end
	return setmetatable(o, Inst)
end
local function inDM(o)
	local c = o
	while c do
		if c == DM then return true end
		c = rawget(c, "_parent")
	end
	return false
end
local function track(o, on)
	if isA(o._class, "BasePart") and o._class ~= "Terrain" then
		allParts[o] = if on then true else nil
		spatialDirty = true
	end
	for _, c in o._children do track(c, on) end
end
Inst.__index = function(o, k)
	local m = methods[k]
	if m then return m end
	if k == "Parent" then return rawget(o, "_parent") end
	if k == "ClassName" then return o._class end
	if k == "Position" and isA(o._class, "BasePart") then return o._props.CFrame and o._props.CFrame.Position end
	if k == "Rotation" then return nil end
	local v = o._props[k]
	if v ~= nil then return v end
	-- a child by name (Roblox's dot access)
	for _, c in o._children do
		if c._props.Name == k then return c end
	end
	return nil
end
Inst.__newindex = function(o, k, v)
	if k == "Parent" then
		local old = rawget(o, "_parent")
		if old == v then return end
		local wasIn = inDM(o)
		if old then
			local list = old._children
			for i, c in list do
				if c == o then
					table.remove(list, i)
					break
				end
			end
		end
		rawset(o, "_parent", v)
		if v then table.insert(v._children, o) end
		local nowIn = inDM(o)
		if wasIn ~= nowIn then track(o, nowIn) end
		return
	end
	if k == "Position" and isA(o._class, "BasePart") then
		local cf = o._props.CFrame
		o._props.CFrame = cf.Rotation + v
		spatialDirty = true
		return
	end
	if k == "CFrame" or k == "Size" or k == "Shape" then spatialDirty = true end
	o._props[k] = v
end
Inst.__tostring = function(o) return o._props.Name end
function methods.IsA(o, c) return isA(o._class, c) end
function methods.GetChildren(o) return table.clone(o._children) end
function methods.GetDescendants(o)
	local out = {}
	local function walk(x)
		for _, c in x._children do
			table.insert(out, c)
			walk(c)
		end
	end
	walk(o)
	return out
end
function methods.FindFirstChild(o, name, rec)
	for _, c in o._children do
		if c._props.Name == name then return c end
	end
	if rec then
		for _, c in o._children do
			local f = methods.FindFirstChild(c, name, true)
			if f then return f end
		end
	end
	return nil
end
function methods.WaitForChild(o, name) return assert(methods.FindFirstChild(o, name), "WaitForChild " .. name) end
function methods.FindFirstChildOfClass(o, cls)
	for _, c in o._children do
		if c._class == cls then return c end
	end
	return nil
end
function methods.IsDescendantOf(o, a)
	local c = rawget(o, "_parent")
	while c do
		if c == a then return true end
		c = rawget(c, "_parent")
	end
	return false
end
function methods.GetFullName(o)
	local names = {}
	local c = o
	while c and c ~= DM do
		table.insert(names, 1, c._props.Name)
		c = rawget(c, "_parent")
	end
	return table.concat(names, ".")
end
function methods.SetAttribute(o, k, v) o._attrs[k] = v end
function methods.GetAttribute(o, k) return o._attrs[k] end
function methods.GetAttributes(o) return table.clone(o._attrs) end
function methods.Destroy(o)
	o.Parent = nil
	for _, c in table.clone(o._children) do methods.Destroy(c) end
end
function methods.ClearAllChildren(o)
	for _, c in table.clone(o._children) do methods.Destroy(c) end
end
function methods.Clone(o)
	local c = new(o._class)
	for k, v in o._props do c._props[k] = v end
	for k, v in o._attrs do c._attrs[k] = v end
	for t in o._tags do
		c._tags[t] = true
		tagged[t] = tagged[t] or {}
		tagged[t][c] = true
	end
	for _, ch in o._children do
		local cc = methods.Clone(ch)
		cc.Parent = c
	end
	return c
end
function methods.HasTag(o, t) return o._tags[t] == true end
function methods.AddTag(o, t)
	o._tags[t] = true
	tagged[t] = tagged[t] or {}
	tagged[t][o] = true
end
function methods.RemoveTag(o, t)
	o._tags[t] = nil
	if tagged[t] then tagged[t][o] = nil end
end
local function partsOf(o)
	local list = {}
	if isA(o._class, "BasePart") then table.insert(list, o) end
	for _, d in methods.GetDescendants(o) do
		if isA(d._class, "BasePart") then table.insert(list, d) end
	end
	return list
end
function methods.GetPivot(o)
	if isA(o._class, "BasePart") then return o._props.CFrame end
	if o._props.WorldPivot then return o._props.WorldPivot end
	local lo, hi = V3.new(math.huge, math.huge, math.huge), V3.new(-math.huge, -math.huge, -math.huge)
	for _, p in partsOf(o) do
		lo, hi = lo:Min(p._props.CFrame.Position), hi:Max(p._props.CFrame.Position)
	end
	return if lo.X < math.huge then CF0.new((lo + hi) / 2) else CF0.new()
end
function methods.PivotTo(o, cf)
	local was = methods.GetPivot(o)
	local delta = cf * was:Inverse()
	for _, p in partsOf(o) do p.CFrame = delta * p._props.CFrame end
	if o._props.WorldPivot then o._props.WorldPivot = cf end
end
function methods.GetBoundingBox(o)
	local lo, hi = V3.new(math.huge, math.huge, math.huge), V3.new(-math.huge, -math.huge, -math.huge)
	for _, p in partsOf(o) do
		local cf, s = p._props.CFrame, p._props.Size / 2
		for _, sx in { -1, 1 } do
			for _, sy in { -1, 1 } do
				for _, sz in { -1, 1 } do
					local w = cf:PointToWorldSpace(V3.new(s.X * sx, s.Y * sy, s.Z * sz))
					lo, hi = lo:Min(w), hi:Max(w)
				end
			end
		end
	end
	return CF0.new((lo + hi) / 2), hi - lo
end

local Instance = { new = function(class) return new(class) end }

----------------------------------------------------------------------------------------------------------------------------
-- THE VOXEL GROUND (cells of 4: index (i, j, k) = floor(world / 4)); unwritten cells are the city's paved ground
----------------------------------------------------------------------------------------------------------------------------
local cells = {}
local function key(i, j, k) return (i + 20000) * 1e8 + (j + 200) * 1e5 + (k + 20000) end
local GROUND_TOP = -0.2
local function defaultCell(i, j, k)
	local b = 4 * j
	if b + 4 <= -4 then return Enum.Material.Ground, 1, 0 end
	if b == -4 then return Enum.Material.Pavement, (GROUND_TOP - b) / 4 - 0.5, 0 end
	return Enum.Material.Air, 0, 0
end
local function cellAt(i, j, k)
	local c = cells[key(i, j, k)]
	if c then return c[1], c[2], c[3] end
	return defaultCell(i, j, k)
end
local function setCell(i, j, k, m, o, l)
	cells[key(i, j, k)] = { m, o, l }
end
local function regionCells(region, res)
	local cf, size = region.CFrame, region.Size
	local lo, hi = cf.Position - size / 2, cf.Position + size / 2
	return math.floor(lo.X / 4 + 0.5), math.floor(hi.X / 4 + 0.5) - 1, math.floor(lo.Y / 4 + 0.5), math.floor(hi.Y / 4 + 0.5) - 1, math.floor(lo.Z / 4 + 0.5), math.floor(hi.Z / 4 + 0.5) - 1
end
local voxelWrites = 0

----------------------------------------------------------------------------------------------------------------------------
-- SPATIAL: boxes, vertical cylinders, rays, box queries
----------------------------------------------------------------------------------------------------------------------------
local GRID = 64
local grid = {}
local function partAABB(p)
	local cf, s = p._props.CFrame, p._props.Size / 2
	local r, u, l = cf.RightVector, cf.UpVector, cf.LookVector
	local ex = V3.new(math.abs(r.X) * s.X + math.abs(u.X) * s.Y + math.abs(l.X) * s.Z, math.abs(r.Y) * s.X + math.abs(u.Y) * s.Y + math.abs(l.Y) * s.Z,
		math.abs(r.Z) * s.X + math.abs(u.Z) * s.Y + math.abs(l.Z) * s.Z)
	return cf.Position - ex, cf.Position + ex
end
local function rebuild()
	if not spatialDirty then return end
	grid = {}
	for p in allParts do
		local lo, hi = partAABB(p)
		for gx = math.floor(lo.X / GRID), math.floor(hi.X / GRID) do
			for gz = math.floor(lo.Z / GRID), math.floor(hi.Z / GRID) do
				local kk = gx * 100000 + gz
				grid[kk] = grid[kk] or {}
				table.insert(grid[kk], p)
			end
		end
	end
	spatialDirty = false
end
local function candidates(lo, hi)
	rebuild()
	local seen, list = {}, {}
	for gx = math.floor(lo.X / GRID), math.floor(hi.X / GRID) do
		for gz = math.floor(lo.Z / GRID), math.floor(hi.Z / GRID) do
			for _, p in grid[gx * 100000 + gz] or {} do
				if not seen[p] then
					seen[p] = true
					table.insert(list, p)
				end
			end
		end
	end
	return list
end
local function vcyl(p)
	-- a cylinder whose axis (X) is vertical: centre, radius, y0, y1
	if p._props.Shape ~= Enum.PartType.Cylinder then return nil end
	local cf = p._props.CFrame
	if math.abs(cf.RightVector.Y) < 0.999 then return nil end
	local s = p._props.Size
	return cf.Position, math.min(s.Y, s.Z) / 2, cf.Position.Y - s.X / 2, cf.Position.Y + s.X / 2
end
local function passes(p, params)
	if not params then return true end
	if p._props.CanQuery == false then return false end
	if params.RespectCanCollide and p._props.CanCollide == false then return false end
	local list = params.FilterDescendantsInstances or {}
	local inList = false
	for _, f in list do
		if p == f or methods.IsDescendantOf(p, f) then
			inList = true
			break
		end
	end
	if params.FilterType == Enum.RaycastFilterType.Include then return inList end
	return not inList
end
local function rayPart(p, o, d)
	local c, r, y0, y1 = vcyl(p)
	if c then
		-- vertical cylinder
		local best = nil
		local ox, oz, dx, dz = o.X - c.X, o.Z - c.Z, d.X, d.Z
		local a = dx * dx + dz * dz
		local b = 2 * (ox * dx + oz * dz)
		local cc = ox * ox + oz * oz - r * r
		local cands = {}
		if a > 1e-12 then
			local disc = b * b - 4 * a * cc
			if disc >= 0 then
				local sq = math.sqrt(disc)
				table.insert(cands, (-b - sq) / (2 * a))
				table.insert(cands, (-b + sq) / (2 * a))
			end
		end
		if math.abs(d.Y) > 1e-12 then
			table.insert(cands, (y0 - o.Y) / d.Y)
			table.insert(cands, (y1 - o.Y) / d.Y)
		end
		-- (in plain numbers: Lune's Vector3 is single precision, 4e-4 off at x 5,000, so the boundary test needs room)
		for _, t in cands do
			if t >= 0 and t <= 1 then
				local qx, qy, qz = o.X + d.X * t, o.Y + d.Y * t, o.Z + d.Z * t
				local inside = (qx - c.X) ^ 2 + (qz - c.Z) ^ 2 <= r * r + 0.05 * r and qy >= y0 - 1e-3 and qy <= y1 + 1e-3
				if inside and (not best or t < best) then best = t end
			end
		end
		-- starting inside: no hit (as Roblox)
		if (o.X - c.X) ^ 2 + (o.Z - c.Z) ^ 2 < r * r and o.Y > y0 and o.Y < y1 then return nil end
		return best
	end
	local cf, s = p._props.CFrame, p._props.Size / 2
	local lo = cf:PointToObjectSpace(o)
	local ld = cf:VectorToObjectSpace(d)
	local t0, t1 = 0, 1
	for _, ax in { "X", "Y", "Z" } do
		local oo, dd, h = lo[ax], ld[ax], s[ax]
		if math.abs(dd) < 1e-12 then
			if oo < -h or oo > h then return nil end
		else
			local a, b = (-h - oo) / dd, (h - oo) / dd
			if a > b then a, b = b, a end
			t0, t1 = math.max(t0, a), math.min(t1, b)
			if t0 > t1 then return nil end
		end
	end
	-- a WedgePart: the box less its front-top half (its sloped face rises from the front's foot to the back's top: in the
	-- part's frame y <= (sy / sz) z)
	local wedge = p._class == "WedgePart"
	if wedge then
		local g0 = lo.Y * s.Z - lo.Z * s.Y
		local g1 = ld.Y * s.Z - ld.Z * s.Y
		if math.abs(g1) < 1e-12 then
			if g0 > 0 then return nil end
		elseif g1 > 0 then
			t1 = math.min(t1, -g0 / g1)
		else
			t0 = math.max(t0, -g0 / g1)
		end
		if t0 > t1 then return nil end
	end
	if math.abs(lo.X) < s.X and math.abs(lo.Y) < s.Y and math.abs(lo.Z) < s.Z and (not wedge or lo.Y * s.Z - lo.Z * s.Y < 0) then return nil end
	return t0
end
-- the ground, conservatively: a solid cell's ground stands from its bottom face (2 into an empty cell under it at most:
-- (occupancy + 0.5) x 4 down from its top, the rule turned over) up to its surface (the contract's rule: its bottom +
-- (occupancy + 0.5) x 4 when the cell over it is empty, so up to 2 into that cell), and reaches 2 sideways past its box
-- at those heights (the rule's 2 studs, in every direction)
local function solid(i, j, k)
	local m, occ = cellAt(i, j, k)
	return m ~= Enum.Material.Air and occ > 0.01, occ
end
local function groundAt(q)
	local i0, j0, k0 = math.floor(q.X / 4), math.floor(q.Y / 4), math.floor(q.Z / 4)
	for i = i0 - 1, i0 + 1 do
		for j = j0 - 1, j0 + 1 do
			for k = k0 - 1, k0 + 1 do
				local s, occ = solid(i, j, k)
				if s then
					local b = 4 * j
					local yTop = if solid(i, j + 1, k) then b + 4 else b + (occ + 0.5) * 4
					local yBot = if solid(i, j - 1, k) then b else b + 4 - (occ + 0.5) * 4
					if q.Y >= yBot and q.Y <= yTop then
						local dx = math.max(4 * i - q.X, 0, q.X - (4 * i + 4))
						local dz = math.max(4 * k - q.Z, 0, q.Z - (4 * k + 4))
						if dx * dx + dz * dz < 4 then return true end
					end
				end
			end
		end
	end
	return false
end
local function terrainRay(o, d)
	local len = d.Magnitude
	local n = math.ceil(len / 0.5)
	for s = 0, n do
		local q = o + d * (s / n)
		if groundAt(q) then return s / n, q end
	end
	return nil
end
local workspaceMethods = {}
function workspaceMethods.Raycast(_, o, d, params)
	local lo, hi = o:Min(o + d), o:Max(o + d)
	local best, bp = nil, nil
	for _, p in candidates(lo - V3.new(1, 1, 1), hi + V3.new(1, 1, 1)) do
		if passes(p, params) then
			local t = rayPart(p, o, d)
			if t and (not best or t < best) then best, bp = t, p end
		end
	end
	local terrainOk = true
	if params then
		local list = params.FilterDescendantsInstances or {}
		local inList = false
		for _, f in list do
			if f == DM.Workspace.Terrain then inList = true end
		end
		terrainOk = if params.FilterType == Enum.RaycastFilterType.Include then inList else not inList
	end
	if terrainOk then
		local t = terrainRay(o, if best then d * best else d)
		if t then
			local tt = t * (best or 1)
			return { Instance = DM.Workspace.Terrain, Position = o + d * tt, Distance = d.Magnitude * tt, Normal = V3.new(0, 1, 0), Material = Enum.Material.Ground }
		end
	end
	if best then
		local pos = o + d * best
		-- the face's normal (the box's axis the hit lies on)
		local cf, s = bp._props.CFrame, bp._props.Size / 2
		local lp = cf:PointToObjectSpace(pos)
		local nrm = V3.new(0, 1, 0)
		local bestE = math.huge
		for _, ax in { { "X", cf.RightVector }, { "Y", cf.UpVector }, { "Z", -cf.LookVector } } do
			local e = math.abs(math.abs(lp[ax[1]]) - s[ax[1]])
			if e < bestE then
				bestE = e
				nrm = ax[2] * (if lp[ax[1]] >= 0 then 1 else -1)
			end
		end
		return { Instance = bp, Position = pos, Distance = d.Magnitude * best, Normal = nrm, Material = bp._props.Material }
	end
	return nil
end
local function obbOverlap(cfA, hA, cfB, hB)
	local A = { cfA.RightVector, cfA.UpVector, cfA.LookVector }
	local B = { cfB.RightVector, cfB.UpVector, cfB.LookVector }
	local ha, hb = { hA.X, hA.Y, hA.Z }, { hB.X, hB.Y, hB.Z }
	local t = cfB.Position - cfA.Position
	local axes = {}
	for _, a in A do table.insert(axes, a) end
	for _, b in B do table.insert(axes, b) end
	for _, a in A do
		for _, b in B do
			local c = a:Cross(b)
			if c.Magnitude > 1e-6 then table.insert(axes, c.Unit) end
		end
	end
	for _, ax in axes do
		local ra, rb = 0, 0
		for i = 1, 3 do
			ra += ha[i] * math.abs(A[i]:Dot(ax))
			rb += hb[i] * math.abs(B[i]:Dot(ax))
		end
		if math.abs(t:Dot(ax)) > ra + rb then return false end
	end
	return true
end
function workspaceMethods.GetPartBoundsInBox(_, cf, size, params)
	local h = size / 2
	local r, u, l = cf.RightVector, cf.UpVector, cf.LookVector
	local ex = V3.new(math.abs(r.X) * h.X + math.abs(u.X) * h.Y + math.abs(l.X) * h.Z, math.abs(r.Y) * h.X + math.abs(u.Y) * h.Y + math.abs(l.Y) * h.Z,
		math.abs(r.Z) * h.X + math.abs(u.Z) * h.Y + math.abs(l.Z) * h.Z)
	local out = {}
	for _, p in candidates(cf.Position - ex, cf.Position + ex) do
		if passes(p, params) then
			local c, rad, y0, y1 = vcyl(p)
			if c then
				-- the box's flat footprint against the circle, and the heights
				local lp = cf:PointToObjectSpace(V3.new(c.X, cf.Position.Y, c.Z))
				local dx = math.max(math.abs(lp.X) - h.X, 0)
				local dz = math.max(math.abs(lp.Z) - h.Z, 0)
				local yl, yh = cf.Position.Y - ex.Y, cf.Position.Y + ex.Y
				if dx * dx + dz * dz < rad * rad and y1 > yl and y0 < yh then table.insert(out, p) end
			elseif obbOverlap(cf, h, p._props.CFrame, p._props.Size / 2) then
				table.insert(out, p)
			end
		end
	end
	return out
end
function workspaceMethods.GetPartBoundsInRadius(_, pos, r, params)
	return workspaceMethods.GetPartBoundsInBox(nil, CF0.new(pos), V3.new(2 * r, 2 * r, 2 * r), params)
end

----------------------------------------------------------------------------------------------------------------------------
-- TERRAIN's methods
----------------------------------------------------------------------------------------------------------------------------
local terrainMethods = {}
local function readChannels(region, wantOcc)
	local i0, i1, j0, j1, k0, k1 = regionCells(region)
	local M, O, Lq = {}, {}, {}
	for i = i0, i1 do
		local mi, oi, li = {}, {}, {}
		for j = j0, j1 do
			local mj, oj, lj = {}, {}, {}
			for k = k0, k1 do
				local m, o, l = cellAt(i, j, k)
				mj[k - k0 + 1], oj[k - k0 + 1], lj[k - k0 + 1] = m, o, l
			end
			mi[j - j0 + 1], oi[j - j0 + 1], li[j - j0 + 1] = mj, oj, lj
		end
		M[i - i0 + 1], O[i - i0 + 1], Lq[i - i0 + 1] = mi, oi, li
	end
	local size = V3.new(i1 - i0 + 1, j1 - j0 + 1, k1 - k0 + 1)
	M.Size, O.Size, Lq.Size = size, size, size
	return M, O, Lq
end
local function writeChannels(region, M, O, Lq)
	local i0, i1, j0, j1, k0, k1 = regionCells(region)
	for i = i0, i1 do
		for j = j0, j1 do
			for k = k0, k1 do
				local m, o = M[i - i0 + 1][j - j0 + 1][k - k0 + 1], O[i - i0 + 1][j - j0 + 1][k - k0 + 1]
				local l = if Lq then Lq[i - i0 + 1][j - j0 + 1][k - k0 + 1] else select(3, cellAt(i, j, k))
				local m0, o0, l0 = cellAt(i, j, k)
				if m ~= m0 or math.abs(o - o0) > 1e-9 or math.abs(l - l0) > 1e-9 then
					setCell(i, j, k, m, o, l)
					voxelWrites += 1
				end
			end
		end
	end
end
function terrainMethods.ReadVoxels(_, region, res) local M, O = readChannels(region) return M, O end
function terrainMethods.WriteVoxels(_, region, res, M, O) writeChannels(region, M, O, nil) end
function terrainMethods.ReadVoxelChannels(_, region, res, channels)
	local M, O, Lq = readChannels(region)
	return { SolidMaterial = M, SolidOccupancy = O, LiquidOccupancy = Lq }
end
function terrainMethods.WriteVoxelChannels(_, region, res, ch) writeChannels(region, ch.SolidMaterial, ch.SolidOccupancy, ch.LiquidOccupancy) end
function terrainMethods.CopyRegion(_, r16)
	local tr = new("TerrainRegion")
	local mn, mx = r16.Min, r16.Max
	local snap = {}
	for i = mn.X, mx.X do
		for j = mn.Y, mx.Y do
			for k = mn.Z, mx.Z do
				local m, o, l = cellAt(i, j, k)
				table.insert(snap, { i - mn.X, j - mn.Y, k - mn.Z, m, o, l })
			end
		end
	end
	tr._snap = snap
	return tr
end
function terrainMethods.PasteRegion(_, tr, corner, empty)
	for _, c in tr._snap do setCell(corner.X + c[1], corner.Y + c[2], corner.Z + c[3], c[4], c[5], c[6]) end
end
function terrainMethods.FillBlock() error("FillBlock: not used by the pilot") end

----------------------------------------------------------------------------------------------------------------------------
-- THE DATAMODEL AND SERVICES
----------------------------------------------------------------------------------------------------------------------------
DM = new("DataModel", "Place1")
DM._props.PlaceId = 122379697375766
local workspace = new("Workspace", "Workspace")
workspace.Parent = DM
local terrain = new("Terrain", "Terrain")
terrain.Parent = workspace
for k, f in workspaceMethods do rawset(workspace, k, f) end
for k, f in terrainMethods do rawset(terrain, k, f) end
local services = {}
local waypoints = {}
local function service(name)
	if services[name] then return services[name] end
	local s = methods.FindFirstChild(DM, name) or new("Service", name)
	if not rawget(s, "_parent") then s.Parent = DM end
	services[name] = s
	return s
end
services.Workspace = workspace
for _, n in { "ReplicatedStorage", "ServerStorage", "StarterPlayer", "Lighting" } do service(n) end
local CS = service("CollectionService")
rawset(CS, "AddTag", function(_, o, t) methods.AddTag(o, t) end)
rawset(CS, "RemoveTag", function(_, o, t) methods.RemoveTag(o, t) end)
rawset(CS, "HasTag", function(_, o, t) return methods.HasTag(o, t) end)
rawset(CS, "GetTagged", function(_, t)
	local out = {}
	for o in tagged[t] or {} do
		if inDM(o) then table.insert(out, o) end
	end
	return out
end)
local CHS = service("ChangeHistoryService")
rawset(CHS, "SetWaypoint", function(_, n) table.insert(waypoints, n) end)
local SES = service("ScriptEditorService")
rawset(SES, "UpdateSourceAsync", function(_, scr, fn) scr._props.Source = fn(scr._props.Source) end)
local RS = service("RunService")
rawset(RS, "IsEdit", function() return true end)
rawset(RS, "IsRunning", function() return false end)
local HS = service("HttpService")
local function urlFile(url)
	local path = string.gsub(url, "^http://127%.0%.0%.1:58761/", "")
	path = string.gsub(path, "%%5B", "[")
	path = string.gsub(path, "%%20", " ")
	if path == "[update 2 tree/map-expansion/layouts/main.lua" then path = "[update 2 tree/map-expansion/layouts/main_t1.lua" end
	return ROOT .. path
end
rawset(HS, "GetAsync", function(_, url) return fs.readFile(urlFile(url)) end)
rawset(DM, "GetService", function(_, n) return service(n) end)
local shared = new("Folder", "Shared")
shared.Parent = services.ReplicatedStorage
local rnScript = new("ModuleScript", "RoadNetwork")
rnScript._props.Source = (string.gsub(fs.readFile(ROOT .. "src/Shared/RoadNetwork.lua"), "\r", ""))
rnScript.Parent = shared

local RaycastParams = { new = function()
	return { FilterType = Enum.RaycastFilterType.Exclude, FilterDescendantsInstances = {}, RespectCanCollide = false, IgnoreWater = false,
		AddToFilter = function(self, x) table.insert(self.FilterDescendantsInstances, x) end }
end }
local OverlapParams = RaycastParams
local G = {}
local ENV
local function loadstring(src, name)
	local ok, fn = pcall(luau.load, (string.gsub(src, "\r", "")), { debugName = name or "chunk", environment = ENV })
	if not ok then return nil, fn end
	return fn
end
local taskLib = { wait = function() return 0 end, spawn = function(f, ...) f(...) end, defer = function(f, ...) f(...) end, delay = function(_, f, ...) f(...) end }
ENV = setmetatable({
	game = DM, workspace = workspace, Instance = Instance, Vector3 = Vector3, CFrame = CFrame, Color3 = roblox.Color3, Vector2 = roblox.Vector2,
	UDim2 = roblox.UDim2, UDim = roblox.UDim, Enum = Enum, Region3 = roblox.Region3, Region3int16 = roblox.Region3int16, Vector3int16 = roblox.Vector3int16,
	RaycastParams = RaycastParams, OverlapParams = OverlapParams, Random = Random, task = taskLib, loadstring = loadstring, _G = G,
	typeof = function(v)
		if type(v) == "table" and getmetatable(v) == Inst then return "Instance" end
		return typeof(v)
	end,
	NumberSequence = roblox.NumberSequence, ColorSequence = roblox.ColorSequence, NumberRange = roblox.NumberRange,
}, { __index = _G })

----------------------------------------------------------------------------------------------------------------------------
-- THE WORLD ROUND THE PILOT (as the layouts and the F4 dump place it)
----------------------------------------------------------------------------------------------------------------------------
local function folder(parent, name)
	local f = methods.FindFirstChild(parent, name)
	if f then return f end
	f = new("Folder", name)
	f.Parent = parent
	return f
end
local function part(parent, name, cf, size, extra)
	local p = new("Part", name)
	p._props.Anchored = true
	p.CFrame = cf
	p.Size = size
	for k, v in extra or {} do p._props[k] = v end
	p.Parent = parent
	return p
end
local Map = folder(workspace, "Map")
folder(Map, "CityStunts") -- (the place's: city2/40_roads.lua looks in it for the Bayline's tunnel)
local Roads = folder(Map, "Roads")
local MXMain = folder(Roads, "MXMain")
local MXLand = folder(Map, "MXLand")
local MXB = folder(Map, "MXBuildings")
-- a building of a few boxes in its footprint (x0, x1, z0, z1, height)
local function building(parent, name, x0, x1, z0, z1, h)
	local m = new("Model", name)
	part(m, "Body", CF0.new((x0 + x1) / 2, h / 2, (z0 + z1) / 2), V3.new(x1 - x0, h, z1 - z0))
	part(m, "Roof", CF0.new((x0 + x1) / 2, h + 0.5, (z0 + z1) / 2), V3.new(x1 - x0 + 2, 1, z1 - z0 + 2))
	m.Parent = parent
	return m
end
local FillJ = folder(MXB, "FillJ")
for _, b in { { "J_026", -265, -59, -5656, -5525, 279 }, { "J_027", -43, 86, -5679, -5525, 263 }, { "J_030", -265, -165, -5849, -5666, 72 },
	{ "J_092", 445, 584, -5664, -5525, 112 }, { "J_095", 845, 968, -5693, -5525, 184 }, { "J_096", 983, 1239, -5665, -5525, 102 },
	{ "J_104", 1177, 1265, -5965, -5805, 68 } } do
	building(FillJ, b[1], b[2], b[3], b[4], b[5], b[6])
end
if STOP_TEST then building(FillJ, "J_999", 1090, 1130, -5820, -5780, 40) end
-- the streets' decks (top 0.4) and a lamp model like C.lamp's (a SpotLight, Range 60)
local function deck(f, x0, x1, z0, z1)
	part(f, "Deck", CF0.new((x0 + x1) / 2, -0.6, (z0 + z1) / 2), V3.new(x1 - x0, 2, z1 - z0), { Material = Enum.Material.Concrete })
end
local function lamp(f, x, z)
	local m = new("Model", "StreetLamp")
	part(m, "Pole", CF0.new(x, 11, z) * CF0.Angles(0, 0, math.pi / 2), V3.new(22, 0.9, 0.9), { Shape = Enum.PartType.Cylinder })
	local glow = part(m, "Glow", CF0.new(x, 21.5, z), V3.new(1.3, 0.2, 3), { CanCollide = false, CanQuery = false })
	local sp = new("SpotLight", "SpotLight")
	sp._props.Range = 60
	sp.Parent = glow
	m._attrs.Kind = "Lamp"
	methods.AddTag(m, "Breakable")
	m.Parent = f
	return m
end
local avW, avE, strip = folder(MXMain, "JAvWest"), folder(MXMain, "JAvEast"), folder(MXMain, "JStrip")
deck(avW, -318, -282, -6120, -5480)
deck(avE, 1282, 1318, -6120, -5480)
deck(strip, 374, 426, -6120, -5480)
lamp(avW, -276, -5712) -- (in the west mouth: moved)
lamp(avW, -276, -5952)
lamp(avE, 1276, -5728) -- (in the east mouth: moved)
lamp(strip, 429, -5700) -- (over THE VAULT: Range cut to 30)
lamp(strip, 371, -5860) -- (over THE VAULT's edge)
lamp(strip, 429, -6100) -- (far: untouched)
-- sidewalks (top 0.8, bottom -1.2), kerb palms
local SW = folder(MXLand, "SidewalksJ")
part(SW, "Sidewalk", CF0.new(-276, -0.2, -5800), V3.new(12, 2, 600), { Material = Enum.Material.Cobblestone })
part(SW, "Sidewalk", CF0.new(1276, -0.2, -5800), V3.new(12, 2, 600), { Material = Enum.Material.Cobblestone })
local PalmsJ = folder(MXLand, "PalmsJ")
local function palm(f, x, z, kind)
	local m = new("Model", kind or "Palm")
	part(m, "Trunk", CF0.new(x, 8, z), V3.new(1.4, 16, 1.4))
	m._attrs.Kind = kind or "Palm"
	methods.AddTag(m, "Breakable")
	m.Parent = f
	return m
end
palm(PalmsJ, -276, -5724)
palm(PalmsJ, -276, -5600)
palm(PalmsJ, 1276, -5716)
-- Z2's Skyway Park and car park (71_structure_J.lua's tiles: x -90 .. 150 step 38, z -5910 .. -5742 step 42, 30 x 34; the car
-- park 48 x 40 from (616, -5912)), the park's palms and benches
local StructJ = folder(MXLand, "StructJ")
local park = folder(StructJ, "SkywayPark")
for x = -90, 150, 38 do
	for z = -5910, -5736, 42 do
		if not (z == -5826 and x > 90) then -- (a tile the Skyway's pier keeps out: a hole in the grid, as in the place)
			part(park, "Paving", CF0.new(x + 15, 0.5 - 0.6, z + 17), V3.new(30, 1.2, 34), { Material = Enum.Material.Grass })
		end
	end
end
for _, p in { { -70, -5720 }, { 44, -5716 }, { 150, -5730 }, { -60, -5860 }, { 185, -5900 } } do palm(park, p[1], p[2]) end
for _, p in { { 10, -5746 }, { 90, -5746 } } do
	local m = new("Model", "Bench")
	part(m, "Seat", CF0.new(p[1], 1, p[2]), V3.new(5, 1.2, 2))
	m._attrs.Kind = "Bench"
	methods.AddTag(m, "Breakable")
	m.Parent = park
end
local cp = folder(StructJ, "CarPark")
for x = 616, 952, 48 do
	for z = -5912, -5732, 40 do
		part(cp, "Paving", CF0.new(x + 24, 0.35 - 0.6, z + 20), V3.new(48, 1.2, 40), { Material = Enum.Material.Asphalt })
	end
end
local function snapshot()
	local s = {}
	for p in allParts do s[p] = tostring(p._props.CFrame) .. "|" .. tostring(p._props.Size) .. "|" .. methods.GetFullName(p) end
	return s
end
local before = snapshot()
local beforeN = 0
for _ in before do beforeN += 1 end
local lampsBefore = {}
for _, d in methods.GetDescendants(Roads) do
	if d._class == "SpotLight" then lampsBefore[d] = d._props.Range end
end
say("the fake world: %d parts; the ground the city's paved level %.1f; RoadNetwork %d bytes", beforeN, GROUND_TOP, #rnScript._props.Source)

----------------------------------------------------------------------------------------------------------------------------
-- RUN THE BUILDER, MODE BY MODE (the session's order; "net" = RoadNetwork as tools/t1_net.luau wrote it)
----------------------------------------------------------------------------------------------------------------------------
G.MX_MAIN = true
G.MX_REGION = "main"
local function runMode(m, opt)
	local src = fs.readFile(WORK .. "common.lua")
	local fn = assert(loadstring(src, "=common.lua"))
	local C = fn()
	local t0 = os.clock()
	local ok, res = pcall(C.run, "79_tunnels.lua", m, opt)
	say("")
	say("=== 79_tunnels.lua \"%s\" (%.1f s) ===", m, os.clock() - t0)
	if not ok then
		fail("mode %s errored: %s", m, tostring(res))
		return nil
	end
	for _, l in string.split(tostring(res), "\n") do say("  %s", l) end
	return res, C
end
local dry = runMode("dry")
if STOP_TEST then
	if not dry or not string.find(dry, "^STOP") then fail("an unplanned building in the shaft: \"dry\" did not say STOP") end
	local cl = runMode("clear")
	if not cl or not string.find(cl, "^STOP") then fail("\"clear\" did not refuse") end
	say("RESULT (stop test): %d failed", fails)
	fs.writeFile(WORK .. "tools/t1_data/t1_world_stop_last.txt", table.concat(lines, "\n") .. "\n")
	return
end
if dry and string.find(dry, "^STOP") then fail("\"dry\" says STOP in the planned world") end
runMode("clear")
runMode("terrain")
local cellsAfterCarve = 0
for _ in cells do cellsAfterCarve += 1 end
local _, C = runMode("roads")
-- the session's "net" (the pilot's network as tools/t1_net.luau writes it, but without the TUNNELS block: apply puts it in)
do
	local t = string.gsub(fs.readFile(WORK .. "tools/t1_data/RoadNetwork_t1.lua.txt"), "\r", "")
	local b0 = string.find(t, "-- TUNNELS BEGIN", 1, true)
	local _, e1 = string.find(t, "-- TUNNELS END\n", b0, true)
	rnScript._props.Source = string.sub(t, 1, b0 - 1) .. string.sub(t, e1 + 1)
end
runMode("apply")
local applyAgain = runMode("apply")
local checkRes = runMode("check")

----------------------------------------------------------------------------------------------------------------------------
-- THE CARVE ON THE VOXEL MODEL: no ground (by the surface rule, 2 past every solid cell) inside a tube, the hall, the
-- open cutting or the shaft; a full cell over every covered column; nothing changed outside the claims
----------------------------------------------------------------------------------------------------------------------------
say("")
say("=== the carve on the voxel model ===")
local W = C.world()
local T = W.T1b
local S = T.S
local byName = {}
for _, ch in W.Chains do byName[ch.name] = ch end
local function geomOf(name)
	local ch = byName[name]
	local cum = { 0 }
	for i = 2, #ch.pts do cum[i] = cum[i - 1] + math.sqrt((ch.pts[i].X - ch.pts[i - 1].X) ^ 2 + (ch.pts[i].Z - ch.pts[i - 1].Z) ^ 2) end
	return { pts = ch.pts, cum = cum }
end
local function yAlong(g, x)
	-- (the pilot's straight lines along z -5720: the node height by x)
	local p = g.pts
	for i = 2, #p do
		local a, b = p[i - 1], p[i]
		if (x - a.X) * (x - b.X) <= 0 and math.abs(b.X - a.X) > 1e-9 then return a.Y + (b.Y - a.Y) * (x - a.X) / (b.X - a.X) end
	end
	return nil
end
local wg, wt, et = geomOf("LoopWestGate"), geomOf("LoopWestTube"), geomOf("LoopEastTube")
local SH, H = T.shaft, T.hall
local function helixTop(x, z)
	local a = math.deg(math.atan2(z - SH.c.Z, x - SH.c.X))
	return SH.foot + (SH.top - SH.foot) * (((90 - a) % 360) / 360) + S.deckTop
end
-- the inside volumes at a flat point: { y0, y1 } (open to y 30 where it is open)
local function inside(x, z)
	local list = {}
	local lat = z - (-5720)
	if math.abs(lat) < 20 then
		if x >= -270 and x <= 123 then
			local y = yAlong(wg, x)
			if y then table.insert(list, { y + S.deckTop + 0.05, 30, "the cutting" }) end
		elseif x > 123 and x < 310 then
			local y = yAlong(wt, x)
			if y then table.insert(list, { y + S.deckTop + 0.05, y + S.deckTop + S.clear - 0.05, "the west tube" }) end
		elseif x > 490 and x < SH.c.X then
			local r = math.sqrt((x - SH.c.X) ^ 2 + (z - SH.c.Z) ^ 2)
			local top = if r < SH.wallIn and r > SH.core then helixTop(x, z) - 3.6 else -36 + S.deckTop + S.clear
			table.insert(list, { -36 + S.deckTop + 0.05, top - 0.05, "the east tube" })
		end
	end
	local rh = math.sqrt((x - H.c.X) ^ 2 + (z - H.c.Z) ^ 2)
	if rh < H.wallIn and rh > H.island then table.insert(list, { -35.6 + 0.05, -10.6 - 0.05, "THE VAULT" }) end
	local rs = math.sqrt((x - SH.c.X) ^ 2 + (z - SH.c.Z) ^ 2)
	if rs > SH.core + 0.5 and rs < SH.wallIn - 0.5 then
		local onArm = math.abs(lat) < 25 and x <= SH.c.X
		if not onArm then table.insert(list, { helixTop(x, z) + 0.05, 30, "the shaft" }) end
	end
	return list
end
local bad, points, cols = 0, 0, 0
local badBy = {}
for x = -268, 1150, 2 do
	for z = -5884, -5700, 2 do
		local vols = inside(x + 1, z + 1)
		if #vols > 0 then
			cols += 1
			for _, v in vols do
				for y = v[1], v[2], 1 do
					points += 1
					if groundAt(V3.new(x + 1, y, z + 1)) then
						bad += 1
						badBy[v[3]] = (badBy[v[3]] or 0) + 1
						if bad <= 8 then fail("ground inside %s at (%.0f, %.1f, %.0f)", v[3], x + 1, y, z + 1) end
					end
				end
			end
		end
	end
end
say("points inside the tubes, the hall, the cutting and the shaft (every 2 studs across, 1 up): %d in %d columns; ground (the rule, 2 past every solid cell) at %d", points, cols, bad)
-- a full cell over every covered column, and the claims written exactly
local Tn = W.T1b
local coverCols, thin, notCleared, leaked = 0, 0, 0, 0
local claimed = {}
local x0, x1, z0, z1 = -330, 1210, -5932, -5652
-- (the builder's own claims, by running its claimsAt through a tiny probe: the cleared cells must be exactly those)
for i = math.floor(x0 / 4), math.floor(x1 / 4) do
	for k = math.floor(z0 / 4), math.floor(z1 / 4) do
		for j = -12, 9 do
			local m, occ, l = cellAt(i, j, k)
			local m0, o0, l0 = defaultCell(i, j, k)
			if (m ~= m0 or math.abs(occ - o0) > 1e-9 or l ~= l0) then claimed[key(i, 0, k)] = true end
		end
	end
end
-- the covered columns: in a tube or the hall but not in an open claim; the cell over their cleared top full
for key2 in claimed do
	local i = math.floor(key2 / 1e8) - 20000
	local k = key2 % 1e5 - 20000
	local x, z = 4 * i + 2, 4 * k + 2
	-- the top cleared cell
	local top = nil
	for j = 9, -12, -1 do
		local m, occ = cellAt(i, j, k)
		local m0 = defaultCell(i, j, k)
		if m == Enum.Material.Air and m0 ~= Enum.Material.Air then
			top = j
			break
		end
	end
	if top and top < 9 then
		local m, occ = cellAt(i, top + 1, k)
		-- (a column cleared from below the city's ground up into air: an open one)
		local openCol = defaultCell(i, top + 1, k) == Enum.Material.Air
		if not openCol then
			coverCols += 1
			if m == Enum.Material.Air or occ < 0.99 then
				thin += 1
				if thin <= 5 then fail("the cell over the covered column (%d, %d) at y %d is not full", x, z, 4 * (top + 1)) end
			end
		end
	end
end
say("covered columns: %d; the cell over the cleared top not full: %d", coverCols, thin)
-- outside the pieces' claims nothing written: every written cell's column within a wall's outer face of a piece
local outside = 0
for key2 in claimed do
	local i = math.floor(key2 / 1e8) - 20000
	local k = key2 % 1e5 - 20000
	local x, z = 4 * i + 2, 4 * k + 2
	local lat = math.abs(z + 5720)
	local rh = math.sqrt((x - H.c.X) ^ 2 + (z - H.c.Z) ^ 2)
	local rs = math.sqrt((x - SH.c.X) ^ 2 + (z - SH.c.Z) ^ 2)
	-- (or under a gate's deck at grade: the road layer caps the ground there, 1.2 under the deck, as under every street)
	local ok = (lat < 25 and x >= -272 and x <= SH.c.X + 2) or rh < 95 or rs < SH.wallOut or (lat < 18 and x >= -284 and x <= 1284)
	if not ok then
		outside += 1
		if outside <= 5 then fail("a cell written outside every piece at (%d, %d)", x, z) end
	end
end
say("columns written: %d; outside every piece's walls: %d; voxel writes in all %d", (function() local n = 0 for _ in claimed do n += 1 end return n end)(), outside, voxelWrites)

----------------------------------------------------------------------------------------------------------------------------
-- THE SHELL'S GEOMETRY IN THE WORLD: lanes clear, the hall's arms open, nothing of the shell on a deck's top
----------------------------------------------------------------------------------------------------------------------------
say("")
say("=== the shell in the fake world ===")
local land = methods.FindFirstChild(MXLand, "Tunnels")
local shellParts = land and #partsOf(land) or 0
say("Map.MXLand.Tunnels: %d parts, RideDoors %s; \"apply\" again gives the same count: %s", shellParts, tostring(land and land._attrs.RideDoors),
	tostring(applyAgain ~= nil and string.find(applyAgain, tostring(shellParts) .. " parts", 1, true) ~= nil))
if not land or land._attrs.RideDoors ~= true then fail("no shell folder with RideDoors") end
-- a car driven along every chain at 4 over the deck, on both lanes: nothing of the shell in its box (the check's own
-- test, here with exact boxes and cylinders)
local hits = 0
local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Include
params.FilterDescendantsInstances = { land }
for _, name in T.chains do
	local ch = byName[name]
	for i = 2, #ch.pts do
		local a, b = ch.pts[i - 1], ch.pts[i]
		local f = V3.new(b.X - a.X, 0, b.Z - a.Z)
		if f.Magnitude > 1 then
			local d = f.Unit
			local r = V3.new(-d.Z, 0, d.X)
			for t = 0.5, f.Magnitude - 0.5, 4 do
				local p = a:Lerp(b, t / f.Magnitude)
				local skip = (i == 2 and t < (ch.trim0 or 0) + 3) or (i == #ch.pts and t > f.Magnitude - (ch.trim1 or 0) - 3)
				if not skip then
					for _, side in { -1, 1 } do
						local c = V3.new(p.X, p.Y + S.deckTop + 2.6, p.Z) + r * side * (if ch.width < 30 then 7 else 8)
						local got = workspaceMethods.GetPartBoundsInBox(nil, CF0.fromMatrix(c, r, V3.new(0, 1, 0), -d), V3.new(6.6, 4, 7), params)
						if #got > 0 then
							hits += 1
							if hits <= 6 then fail("a car box on %s at (%.0f, %.1f, %.0f) meets the shell's %s", name, c.X, c.Y, c.Z, got[1]._props.Name) end
						end
					end
				end
			end
		end
	end
end
say("car boxes along every lane of the six chains (every 4 studs): meeting the shell %d", hits)
-- the hall's arms: a car box from each arm's tube into the ring, through the wall
for _, ax in { { 300, 330 }, { 470, 500 } } do
	local open = 0
	for x = ax[1], ax[2], 2 do
		for _, lat in { -8, 8 } do
			local got = workspaceMethods.GetPartBoundsInBox(nil, CF0.new(x, -36 + S.deckTop + 2.6, -5720 + lat), V3.new(2, 4, 6.6), params)
			if #got > 0 then
				open += 1
				fail("the arm's way into THE VAULT at x %d is blocked by %s", x, got[1]._props.Name)
			end
		end
	end
end
-- the ceiling of each tube: rays up from the deck meet the roof at deck + 18 (or the spiral over the entry)
local ceil = { n = 0, bad = 0 }
for _, x in { 130, 200, 290, 520, 700, 900, 970 } do
	local g = if x < 310 then wt else et
	local y = yAlong(g, x) or -36
	local hit = workspaceMethods.Raycast(nil, V3.new(x, y + S.deckTop + 1, -5720), V3.new(0, 30, 0), params)
	ceil.n += 1
	if not hit or math.abs(hit.Position.Y - (y + S.deckTop + S.clear)) > 0.3 then
		ceil.bad += 1
		fail("the ceiling over x %d: %s", x, if hit then string.format("%.2f (%s)", hit.Position.Y, hit.Instance._props.Name) else "nothing")
	end
end
say("tube ceilings measured: %d, off by more than 0.3: %d", ceil.n, ceil.bad)
-- the walls: rays sideways from the tubes' axes meet the shell at 20 (no gap in the walls)
local sideBad, sideN = 0, 0
for x = 128, 1056, 4 do
	if x < 305 or (x > 495) then
		local g = if x < 310 then wt else et
		local y = yAlong(g, x) or -36
		for _, h in { 1, 9, 17 } do
			for _, s in { -1, 1 } do
				sideN += 1
				local hit = workspaceMethods.Raycast(nil, V3.new(x, y + S.deckTop + h, -5720), V3.new(0, 0, 30 * s), nil)
				local inShaft = x > 975
				if not hit or hit.Instance == terrain or (not inShaft and math.abs(math.abs(hit.Position.Z + 5720) - 20) > 0.6) then
					sideBad += 1
					if sideBad <= 6 then fail("a ray sideways at x %d, %d up, side %d: %s", x, h, s, if hit then (hit.Instance._props.Name .. string.format(" at %.2f", hit.Position.Z + 5720)) else "nothing") end
				end
			end
		end
	end
end
say("rays sideways from the tubes' axes (every 4, three heights, both sides): %d, not meeting a wall at 20: %d", sideN, sideBad)
do
	-- (the core near the foot: a ray north at x 1052 must meet the core's cylinder at about lateral -20.4)
	local core
	for _, d in methods.GetDescendants(land) do
		if d._props.Name == "Core" then core = d end
	end
	local hit = workspaceMethods.Raycast(nil, V3.new(1052, -34.6, -5720), V3.new(0, 0, -30), nil)
	if core then
		local cands = candidates(V3.new(1051, -36, -5751), V3.new(1053, -33, -5719))
		say("  (debug: rayPart on the core %s; the core among %d candidates: %s)", tostring(rayPart(core, V3.new(1052, -34.6, -5720), V3.new(0, 0, -30))), #cands,
			tostring(table.find(cands, core) ~= nil))
	end
	say("  (the ray north at x 1052: %s; the core: %s, shape %s, size %s, at %s)", if hit then (hit.Instance._props.Name .. string.format(" at lateral %.2f", hit.Position.Z + 5720)) else "nothing",
		tostring(core ~= nil), tostring(core and core._props.Shape), tostring(core and core._props.Size), tostring(core and core._props.CFrame.Position))
end

-- Z-FIGHTING (rule 2): two of the shell's parts (or a part and a road deck of the pilot's chains) with faces in one plane,
-- facing the same way and overlapping: none (a pair of faces facing each other, two boxes touching, is hidden)
do
	local list = {}
	for _, p in partsOf(land) do table.insert(list, p) end
	for _, r in { methods.FindFirstChild(Roads, "MXTunnels"), methods.FindFirstChild(MXMain, "LoopWestGate"), methods.FindFirstChild(MXMain, "LoopEastGate") } do
		if r then
			for _, p in partsOf(r) do
				if p._class == "Part" then table.insert(list, p) end
			end
		end
	end
	local function faces(p)
		local cf, s = p._props.CFrame, p._props.Size / 2
		local out = {}
		local axes = { { cf.RightVector, s.X, cf.UpVector, s.Y, -cf.LookVector, s.Z }, { cf.UpVector, s.Y, cf.RightVector, s.X, -cf.LookVector, s.Z },
			{ -cf.LookVector, s.Z, cf.RightVector, s.X, cf.UpVector, s.Y } }
		for _, a in axes do
			for _, sg in { 1, -1 } do
				local n = a[1] * sg
				local c = cf.Position + n * a[2]
				table.insert(out, { n = n, d = n:Dot(c), c = c, u = a[3], hu = a[4], v = a[5], hv = a[6] })
			end
		end
		return out
	end
	local function overlapArea(f, g)
		-- both rects in the plane: sample g's rect on a 5 x 5 grid, count the points inside f's rect
		local inside = 0
		for i = -2, 2 do
			for j = -2, 2 do
				local q = g.c + g.u * (g.hu * i / 2.2) + g.v * (g.hv * j / 2.2)
				local dq = q - f.c
				if math.abs(dq:Dot(f.u)) < f.hu - 0.01 and math.abs(dq:Dot(f.v)) < f.hv - 0.01 then inside += 1 end
			end
		end
		return inside
	end
	local zf, pairs_ = 0, 0
	ZCAT = {}
	local shellN = #partsOf(land) -- (the shell's parts come first in the list: a pair needs one of them; deck to deck is the road layer's own)
	for i = 1, shellN do
		local a = list[i]
		local alo, ahi = partAABB(a)
		local fa = nil
		for j = i + 1, #list do
			local b = list[j]
			local blo, bhi = partAABB(b)
			if alo.X <= bhi.X + 0.01 and blo.X <= ahi.X + 0.01 and alo.Y <= bhi.Y + 0.01 and blo.Y <= ahi.Y + 0.01 and alo.Z <= bhi.Z + 0.01 and blo.Z <= ahi.Z + 0.01 then
				pairs_ += 1
				fa = fa or faces(a)
				local fb = faces(b)
				local hit = false
				for _, f in fa do
					for _, g in fb do
						if not hit and f.n:Dot(g.n) > 0.9999 and math.abs(f.d - g.d) < 0.01 and (overlapArea(f, g) > 0 or overlapArea(g, f) > 0) then
							-- (a cylinder's round side is no plane: its end caps only)
							local cylSide = (a._props.Shape == Enum.PartType.Cylinder and math.abs(f.n:Dot(a._props.CFrame.RightVector)) < 0.99)
								or (b._props.Shape == Enum.PartType.Cylinder and math.abs(g.n:Dot(b._props.CFrame.RightVector)) < 0.99)
							if not cylSide then
								hit = true
								zf += 1
								local key = ("%s.%s / %s.%s facing (%.0f, %.0f, %.0f)"):format(a.Parent._props.Name, a._props.Name, b.Parent._props.Name, b._props.Name, f.n.X, f.n.Y, f.n.Z)
								ZCAT[key] = (ZCAT[key] or 0) + 1
								if zf <= 3 then fail("z-fighting: %s and %s share a face plane facing (%.2f, %.2f, %.2f) at %.2f", methods.GetFullName(a), methods.GetFullName(b), f.n.X, f.n.Y, f.n.Z, f.d) end
							end
						end
					end
				end
			end
		end
	end
	say("pairs of the shell's parts and the pilot's decks that touch or overlap: %d; with a shared face plane facing the same way: %d", pairs_, zf)
	for k, n in ZCAT do say("    %d x %s", n, k) end
	if zf > 3 then fail("%d more pairs sharing a face plane", zf - 3) end
end

-- HOLES: rays down from just over every walking and driving surface of the pilot meet a part at that surface (no gap a
-- wheel or a foot finds down to the ground): the hall's floor inside the wall, the tubes' and the cutting's walkways, the
-- spiral's walkways and deck, the bridge
local allP = RaycastParams.new()
allP.FilterType = Enum.RaycastFilterType.Exclude
local holes, probes = 0, 0
local function down(x, z, yTop, what)
	probes += 1
	local hit = workspaceMethods.Raycast(nil, V3.new(x, yTop + 1.5, z), V3.new(0, -4, 0), allP)
	if not hit or hit.Instance == terrain or math.abs(hit.Position.Y - yTop) > 0.65 then
		holes += 1
		if holes <= 8 then fail("a hole in %s at (%.1f, %.1f): %s", what, x, z, if hit then string.format("%s at %.2f (want %.2f)", hit.Instance._props.Name, hit.Position.Y, yTop) else "nothing") end
	end
end
for x = 312, 488, 3 do
	for z = -5808, -5632, 3 do
		local r = math.sqrt((x - H.c.X) ^ 2 + (z - H.c.Z) ^ 2)
		if r < H.wallIn - 0.3 and r > H.drum + 0.5 then
			local top = if r <= H.island + 0.2 then -35.2 elseif r >= 44 and r <= 72 then -35.6 else -35.75
			if not (r > 71.5 and r < 72.6) and not (r > 43.4 and r < 44.4) and not (math.abs(z + 5720) < 20.5 and r > 88) then down(x, z, top, "THE VAULT's floor") end
		end
	end
end
for x = -268, 1058, 2 do
	if x < 305 or x > 495 then
		local g = if x <= 123 then wg elseif x < 310 then wt else et
		local y = yAlong(g, x)
		if y then
			for _, lat in { -19.5, -18, -16.5, 16.5, 18, 19.5 } do
				if not (x > 1043 and lat < 0) then down(x, -5720 + lat, y + S.deckTop + S.kerb, "a walkway") end
			end
		end
	end
end
for a = 0, 359, 3 do
	local rad = math.rad(a)
	local top = helixTop(SH.c.X + 70 * math.cos(rad), SH.c.Z + 70 * math.sin(rad))
	if not (a > 86 and a < 94) then
		for _, r in { 53, 55.5, 57, 72, 87, 89, 91.5 } do
			local x, z = SH.c.X + r * math.cos(rad), SH.c.Z + r * math.sin(rad)
			local want = if r < 56 or r > 88 then top + S.kerb else top
			down(x, z, want, "the spiral")
		end
	end
end
for x = 1062, 1138, 3 do
	for _, lat in { -19, -10, 0, 10, 19 } do down(x, -5720 + lat, if math.abs(lat) > 16 then 0.8 else 0.4, "the bridge") end
end
say("rays down onto the pilot's floors, walkways, the spiral and the bridge: %d, a hole (nothing, the ground, or a surface 0.65 off): %d", probes, holes)

----------------------------------------------------------------------------------------------------------------------------
-- UNDO: the world as it was
----------------------------------------------------------------------------------------------------------------------------
runMode("undo")
local after = snapshot()
local missing, extra, movedP = 0, 0, 0
for p, s in before do
	if not after[p] then missing += 1 elseif after[p] ~= s then movedP += 1 end
end
for p in after do
	if not before[p] then extra += 1 end
end
local cellsLeft = 0
for kk, c in cells do
	local i = math.floor(kk / 1e8) - 20000
	local j = math.floor((kk % 1e8) / 1e5) - 200
	local k = kk % 1e5 - 20000
	local m0, o0, l0 = defaultCell(i, j, k)
	if c[1] ~= m0 or math.abs(c[2] - o0) > 1e-9 or c[3] ~= l0 then cellsLeft += 1 end
end
local lampsOff = 0
for l, r in lampsBefore do
	if l._props.Range ~= r then lampsOff += 1 end
end
local blockLeft = string.find(rnScript._props.Source, "-- TUNNELS BEGIN", 1, true) ~= nil
say("after \"undo\": parts missing %d, extra %d, moved %d; voxels not as before %d; lamps not as before %d; the TUNNELS block left %s",
	missing, extra, movedP, cellsLeft, lampsOff, tostring(blockLeft))
if missing + extra + movedP + cellsLeft + lampsOff > 0 or blockLeft then fail("undo did not give the world back") end
say("waypoints set: %d", #waypoints)
say("")
say("RESULT: %d failed", fails)
fs.writeFile(WORK .. "tools/t1_data/t1_world_last.txt", table.concat(lines, "\n") .. "\n")
