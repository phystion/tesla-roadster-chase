--!nocheck
-- tools/z2_env.luau (contract Z2; contract T's stand-in place, env.luau, with a layout file path): a helper of the z2 tools, read only.
-- Contract T, offline (Lune): a stand-in Studio for map-expansion/57_fill.lua. Fake instances, a stand-in Random (logs
-- every draw), the REAL layouts (loaded as layout.lua / common.lua do), the REAL city2/55_buildings.lua "kit" and the
-- REAL 50_sidewalks.lua (its parts caught as fake parts in Map.MXLand.Sidewalks<tag>), the region's decks as fake Deck
-- parts (each chain piece a box, its trims applied), vertical rays and box queries answered on those boxes.
local fs = require("@lune/fs")
local roblox = require("@lune/roblox")
local luau = require("@lune/luau")
local Vector3, CFrame, Color3 = roblox.Vector3, roblox.CFrame, roblox.Color3
local V3 = Vector3.new
local ROOT = "C:/Users/physt/Desktop/Roblox Games/Fast Games/Roadster Escape/"
local WORK = ROOT .. "[update 2 tree/map-expansion/"
local CITY2 = ROOT .. "[update 2 tree/city2/"
local E = { WORK = WORK, ROOT = ROOT }

----------------------------------------------------------------------------------------------------------------
-- fake instances
----------------------------------------------------------------------------------------------------------------
local M = {}
local Meta = {}
Meta.__index = function(o, k)
	if k == "Parent" then return rawget(o, "_parent") end
	if k == "ClassName" then return rawget(o, "_class") end
	local f = M[k]
	if f then return f end
	if type(k) == "string" and string.sub(k, 1, 1) ~= "_" then
		for _, c in rawget(o, "_kids") do
			if c.Name == k then return c end
		end
	end
	return nil
end
Meta.__newindex = function(o, k, v)
	if k == "Parent" then
		local old = rawget(o, "_parent")
		if old then
			local kids = old._kids
			for i, c in kids do
				if c == o then
					table.remove(kids, i)
					break
				end
			end
		end
		rawset(o, "_parent", v)
		if v then table.insert(v._kids, o) end
	else
		rawset(o, k, v)
	end
end
local PARTS = { Part = true, MeshPart = true, WedgePart = true }
local function new(class: string, name: string?)
	local o = setmetatable({ _class = class, _kids = {}, _attrs = {} }, Meta)
	rawset(o, "Name", name or class)
	if PARTS[class] then
		rawset(o, "Size", V3(1, 1, 1))
		rawset(o, "CFrame", CFrame.new())
		rawset(o, "CanCollide", true)
		rawset(o, "CanQuery", true)
		rawset(o, "Transparency", 0)
		rawset(o, "Material", "Plastic")
		rawset(o, "Color", Color3.new(0.5, 0.5, 0.5))
	end
	return o
end
E.new = new
function M.IsA(o, c)
	if c == "BasePart" then return PARTS[o._class] == true end
	if c == "Instance" then return true end
	return o._class == c
end
function M.FindFirstChild(o, name, deep)
	for _, c in o._kids do
		if c.Name == name then return c end
	end
	if deep then
		for _, c in o._kids do
			local f = c:FindFirstChild(name, true)
			if f then return f end
		end
	end
	return nil
end
function M.GetChildren(o)
	return table.clone(o._kids)
end
function M.GetDescendants(o)
	local out = {}
	local function walk(p)
		for _, c in p._kids do
			table.insert(out, c)
			walk(c)
		end
	end
	walk(o)
	return out
end
function M.GetAttribute(o, k)
	return o._attrs[k]
end
function M.SetAttribute(o, k, v)
	o._attrs[k] = v
end
function M.Destroy(o)
	o.Parent = nil
	rawset(o, "_destroyed", true)
end
function M.GetFullName(o)
	local p = rawget(o, "_parent")
	return if p and p.Name ~= "game" then p:GetFullName() .. "." .. o.Name else o.Name
end
function M.IsDescendantOf(o, a)
	local p = rawget(o, "_parent")
	while p do
		if p == a then return true end
		p = rawget(p, "_parent")
	end
	return false
end
function M.GetBoundingBox(o)
	local b = rawget(o, "_bbox")
	if b then return CFrame.new(), b end
	return CFrame.new(), V3(10, 10, 10)
end
function M.Clone(o)
	local c = setmetatable({ _class = o._class, _kids = {}, _attrs = table.clone(o._attrs) }, Meta)
	for k, v in o do
		if k ~= "_parent" and k ~= "_kids" and k ~= "_attrs" and k ~= "_class" then rawset(c, k, v) end
	end
	for _, k in o._kids do
		k:Clone().Parent = c
	end
	return c
end
-- (models: a part's place is kept as `_rel` = its CFrame from the model's pivot; ScaleTo / PivotTo act on that)
function M.ScaleTo(o, s)
	rawset(o, "_scale", (rawget(o, "_scale") or 1) * s)
	for _, d in o:GetDescendants() do
		if d:IsA("BasePart") then
			d.Size = d.Size * s
			local rel = rawget(d, "_rel") or CFrame.new()
			rawset(d, "_rel", CFrame.new(rel.Position * s) * (rel - rel.Position))
		end
	end
end
function M.PivotTo(o, cf)
	rawset(o, "_pivot", cf)
	for _, d in o:GetDescendants() do
		if d:IsA("BasePart") then d.CFrame = cf * (rawget(d, "_rel") or CFrame.new()) end
	end
end
function M.GetPivot(o)
	return rawget(o, "_pivot") or CFrame.new()
end

----------------------------------------------------------------------------------------------------------------
-- a stand-in Random: a fixed generator, every draw logged per instance (so two runs can be compared draw for draw)
----------------------------------------------------------------------------------------------------------------
E.randoms = {}
local Random = {}
Random.__index = Random
function Random.new(seed)
	local r = setmetatable({ seed = seed, s = (seed * 2654435761) % 4294967296 + 1, log = {} }, Random)
	table.insert(E.randoms, r)
	return r
end
local function nxt(r)
	-- (a 32-bit linear congruential step, as a float in [0, 1))
	r.s = (r.s * 1664525 + 1013904223) % 4294967296
	return r.s / 4294967296
end
function Random:NextNumber(a, b)
	local u = nxt(self)
	local v = if a then a + (b - a) * u else u
	table.insert(self.log, ("N%.6f"):format(v))
	return v
end
function Random:NextInteger(a, b)
	local v = a + math.floor(nxt(self) * (b - a + 1))
	table.insert(self.log, "I" .. v)
	return v
end
E.Random = Random

----------------------------------------------------------------------------------------------------------------
-- box geometry (every box here turns about y only)
----------------------------------------------------------------------------------------------------------------
local function axes(cf)
	local r, l = cf.RightVector, cf.LookVector
	return V3(r.X, 0, r.Z).Unit, V3(l.X, 0, l.Z).Unit
end
-- do two y-turned boxes overlap (separating axes in the plan, an interval in y)
local function overlap(cfA, sA, cfB, sB): boolean
	local ya, yb = cfA.Position.Y, cfB.Position.Y
	if math.abs(ya - yb) > (sA.Y + sB.Y) / 2 then return false end
	local ar, al = axes(cfA)
	local br, bl = axes(cfB)
	local d = V3(cfB.Position.X - cfA.Position.X, 0, cfB.Position.Z - cfA.Position.Z)
	for _, ax in { ar, al, br, bl } do
		local ra = math.abs(ar:Dot(ax)) * sA.X / 2 + math.abs(al:Dot(ax)) * sA.Z / 2
		local rb = math.abs(br:Dot(ax)) * sB.X / 2 + math.abs(bl:Dot(ax)) * sB.Z / 2
		if math.abs(d:Dot(ax)) > ra + rb then return false end
	end
	return true
end
E.overlap = overlap
-- distance in the plan from (x, z) to a y-turned box (0 inside)
local function boxDist(cf, s, x, z): number
	local r, l = axes(cf)
	local d = V3(x - cf.Position.X, 0, z - cf.Position.Z)
	local a, b = math.abs(d:Dot(r)) - s.X / 2, math.abs(d:Dot(l)) - s.Z / 2
	return math.sqrt(math.max(a, 0) ^ 2 + math.max(b, 0) ^ 2) + math.min(math.max(a, b), 0)
end
E.boxDist = boxDist
-- where along a ray (0 .. 1 of dir) it enters a y-turned box, or nil
function E.rayBox(cf, s, o, d)
	local r, l = axes(cf)
	local rel = o - cf.Position
	local os = { rel:Dot(r), rel.Y, rel:Dot(l) }
	local ds = { d:Dot(r), d.Y, d:Dot(l) }
	local hs = { s.X / 2, s.Y / 2, s.Z / 2 }
	local t0, t1 = 0, 1
	for i = 1, 3 do
		if math.abs(ds[i]) < 1e-9 then
			if math.abs(os[i]) > hs[i] then return nil end
		else
			local a, b = (-hs[i] - os[i]) / ds[i], (hs[i] - os[i]) / ds[i]
			if a > b then a, b = b, a end
			t0, t1 = math.max(t0, a), math.min(t1, b)
			if t0 > t1 then return nil end
		end
	end
	return t0
end
local function partsUnder(list)
	local out = {}
	for _, root in list do
		if root:IsA("BasePart") then table.insert(out, root) end
		for _, d in root:GetDescendants() do
			if d:IsA("BasePart") then table.insert(out, d) end
		end
	end
	return out
end

----------------------------------------------------------------------------------------------------------------
-- the layout (as layout.lua / common.lua load it; the mainland's reads City 2's through C.city2)
----------------------------------------------------------------------------------------------------------------
function E.layout(region: string)
	local src = fs.readFile(E.layoutPath or (WORK .. "layouts/" .. region .. ".lua"))
	local env = setmetatable({ Vector3 = Vector3, _G = setmetatable({}, { __index = _G }) }, { __index = _G })
	local C = {}
	function C.city2(p: string, ...)
		local s = (string.gsub(fs.readFile(CITY2 .. p), "\r", ""))
		return luau.load(s, { debugName = "city2/" .. p, environment = setmetatable({ Vector3 = Vector3 }, { __index = _G }) })(C, ...)
	end
	local W = luau.load(src, { debugName = "layouts/" .. region, environment = env })(C)
	W.region = region
	return W
end

----------------------------------------------------------------------------------------------------------------
-- a stand-in place for one region: Map (Roads with the region's decks, MXLand with its sidewalks once laid),
-- ServerStorage.MapProps (a stand-in catalogue, the fall trees, optionally the pines), workspace queries
----------------------------------------------------------------------------------------------------------------
local Enum = setmetatable({}, { __index = function(_, k) return setmetatable({}, { __index = function(_, k2) return k .. "." .. k2 end }) end })
E.Enum = Enum
-- a stand-in tree: a Trunk part, optionally solid branches (more parts named Trunk: a cross of two bars `reach` out
-- from the trunk at `at` over its foot, as PropConfig.lua describes a Tree1's and a big pine's), and Foliage (no
-- collision, no queries, as fallprops.lua / npprops.lua make them)
local function tree(name: string, trunkW: number, trunkH: number, trunkD: number?, branch: any?)
	local m = new("Model", name)
	local t = new("MeshPart", "Trunk")
	t.Size = V3(trunkW, trunkH, trunkD or trunkW)
	rawset(t, "_rel", CFrame.new(0, trunkH / 2, 0))
	t.Parent = m
	if branch then
		for _, size in { V3(2 * branch.reach, 1.5, 1.5), V3(1.5, 1.5, 2 * branch.reach) } do
			local b = new("MeshPart", "Trunk")
			b.Size = size
			rawset(b, "_rel", CFrame.new(0, branch.at, 0))
			b.Parent = m
		end
	end
	local f = new("MeshPart", "Foliage")
	f.Size = V3(14, 20, 14)
	f.CanCollide = false
	f.CanQuery = false
	rawset(f, "_rel", CFrame.new(0, trunkH + 6, 0))
	f.Parent = m
	return m
end
-- opts: pines = true (MapProps.NorthPole.Pine1 / Pine2), trunk = the fall trees' trunk width (default 2), house = true
function E.place(region: string, opts: any?)
	opts = opts or {}
	local W = E.layout(region)
	local game = new("DataModel", "game")
	local map = new("Folder", "Map")
	local ws = new("Workspace", "Workspace")
	ws.Parent = game
	map.Parent = ws
	local SS = new("ServerStorage", "ServerStorage")
	SS.Parent = game
	local props = new("Folder", "MapProps")
	props.Parent = SS
	local BL = new("Folder", "Buildings")
	BL.Parent = props
	local pack, prefab = new("Folder", "Pack"), new("Folder", "Prefab")
	pack.Parent, prefab.Parent = BL, BL
	-- (stand-in sizes: fixed, so the old and the new builder see the same catalogue)
	for i = 1, 12 do
		local b = new("Model", ("building_%02d"):format(i))
		b:SetAttribute("Width", 80 + i * 9)
		b:SetAttribute("Depth", 70 + (i * 37) % 60)
		b:SetAttribute("Height", 60 + (i * 53) % 190)
		b:SetAttribute("Kind", "Pack")
		for k = 1, 10 + i do
			local p = new("Part", "Wall" .. k)
			rawset(p, "_rel", CFrame.new(0, k, 0))
			p.Parent = b
		end
		b.Parent = pack
	end
	for i, n in { "A", "B", "C", "E", "F", "G", "H", "I", "J", "K", "M" } do
		local b = new("Model", n)
		b:SetAttribute("Width", 40 + i * 5)
		b:SetAttribute("Depth", 40 + (i * 13) % 30)
		b:SetAttribute("Height", if i >= 7 and i <= 10 then 150 + i * 10 else 40 + i * 6)
		for k = 1, 20 do
			local p = new("Part", if k % 3 == 0 then "Trim" .. k else "Wall" .. k)
			rawset(p, "_rel", CFrame.new(0, k, 0))
			p.Parent = b
		end
		b.Parent = prefab
	end
	local FALL = new("Folder", "Fall")
	FALL.Parent = props
	tree("Tree1", opts.trunk or 2, 14, opts.trunkD, opts.tree1Branch).Parent = FALL
	tree("Tree3", opts.trunk or 2, 10, opts.trunkD).Parent = FALL
	tree("Palm", 1.6, 30).Parent = FALL
	if opts.pines then
		local np = new("Folder", "NorthPole")
		np.Parent = props
		tree("Pine1", 2.4, 30, nil, opts.pineBranch).Parent = np
		tree("Pine2", 2.4, 26, nil, opts.pineBranch).Parent = np
	end
	if opts.house then
		local kitF = new("Folder", "MXKit")
		kitF.Parent = SS
		local h = new("Model", "House")
		rawset(h, "_bbox", V3(62, 30, 74))
		for k = 1, 30 do new("Part", "P" .. k).Parent = h end
		h.Parent = kitF
	end
	-- the region's decks: Map.Roads.<root>.<chain>.Deck, one box per chain piece (its trims applied), its top at the
	-- road's top
	local roads = new("Folder", "Roads")
	roads.Parent = map
	local rootF = new("Folder", W.root)
	rootF.Parent = roads
	local decks = {}
	for _, ch in W.Chains do
		local f = new("Folder", ch.name)
		f.Parent = rootF
		local pts = table.clone(ch.pts)
		local n = #pts
		if ch.trim0 then pts[1] += (pts[2] - pts[1]).Unit * ch.trim0 end
		if ch.trim1 then pts[n] += (pts[n - 1] - pts[n]).Unit * ch.trim1 end
		for i = 1, n - 1 do
			local a, b = pts[i], pts[i + 1]
			local flat = V3(b.X - a.X, 0, b.Z - a.Z)
			if flat.Magnitude > 0.01 then
				local yaw = math.atan2(-flat.X, -flat.Z) -- (CFrame.Angles(0, yaw, 0) looks along flat)
				local mid = (a + b) / 2
				local p = new("Part", "Deck")
				p.Size = V3(ch.width, 1, flat.Magnitude)
				p.CFrame = CFrame.new(mid.X, mid.Y + (W.TOP or 0.4) - 0.5, mid.Z) * CFrame.Angles(0, yaw, 0)
				p.Parent = f
				table.insert(decks, { part = p, chain = ch.name, width = ch.width })
			end
		end
	end
	local slips = new("Folder", "SlipRoads")
	slips.Parent = roads
	local land = new("Folder", "MXLand")
	land.Parent = map
	-- the lib the builders take (only what 57_fill / 50_sidewalks / 55_buildings "kit" call)
	local C2 = Color3.fromRGB
	local L = {
		MV = { Path = "Path" }, C = { Sidewalk = C2(150, 150, 150), Fall = { C2(214, 110, 40), C2(186, 58, 38), C2(226, 170, 60) } },
		EMBED = { Tree1 = 0.8, Tree3 = 0.8, Palm = 0.8, Bush = 0.35 },
	}
	function L.folder(parent, name, clear)
		local f = parent:FindFirstChild(name)
		if f and clear then
			f:Destroy()
			f = nil
		end
		if not f then
			f = new("Folder", name)
			f.Parent = parent
		end
		return f
	end
	function L.part(props)
		local p = new(props.ClassName or "Part", props.Name)
		for k, v in props do
			if k ~= "Parent" and k ~= "Tags" and k ~= "Name" then rawset(p, k, v) end
		end
		p.Parent = props.Parent
		return p
	end
	function L.place(proto, pos, yaw, scale, parent)
		local m = proto:Clone()
		if scale and scale ~= 1 then m:ScaleTo(scale) end
		m:PivotTo(CFrame.new(pos) * CFrame.Angles(0, yaw, 0))
		m.Parent = parent
		return m
	end
	E.realCalls = {}
	function L.realBuilding(proto, base, front, scale, parent, rng, lit)
		local m = proto:Clone()
		if scale ~= 1 then m:ScaleTo(scale) end
		m:PivotTo(CFrame.new(base))
		m.Parent = parent
		table.insert(E.realCalls, ("%s %.3f,%.3f,%.3f f%.0f,%.0f s%.5f lit%s"):format(proto.Name, base.X, base.Y, base.Z, front.X, front.Z, scale, tostring(lit)))
		return m
	end
	-- (the old builder's kerb trees: L.fallTree stood each on its ray's first hit from y 700; here on y 0.8, its draws as the lib's)
	function L.fallTree(proto, pos, rng, scale, parent, palette)
		local m = L.place(proto, V3(pos.X, 0.8, pos.Z), rng:NextNumber(0, math.pi * 2), scale, parent)
		local pal = palette or L.C.Fall
		local base = pal[rng:NextInteger(1, #pal)]
		for _, d in m:GetDescendants() do
			if d:IsA("BasePart") and d.Name == "Foliage" then rng:NextNumber(-0.08, 0.08) end
		end
		return m
	end
	-- workspace queries over the fake parts
	local workspace = ws
	-- a ray against every queryable part of the include list (each a box turned about y only): the nearest hit
	function ws.Raycast(_, origin, dir, params)
		local best, bestT
		for _, p in partsUnder(params.FilterDescendantsInstances) do
			if p.CanQuery then
				local t = E.rayBox(p.CFrame, p.Size, origin, dir)
				if t and (not bestT or t < bestT) then best, bestT = p, t end
			end
		end
		return if best then { Instance = best, Position = origin + dir * bestT } else nil
	end
	E.queries = 0
	function ws.GetPartBoundsInBox(_, cf, size, params)
		E.queries += 1
		local out = {}
		for _, p in partsUnder(params.FilterDescendantsInstances) do
			if p.CanQuery and overlap(cf, size, p.CFrame, p.Size) then table.insert(out, p) end
		end
		return out
	end
	function game.GetService(_, name)
		return game:FindFirstChild(name) or error("no service " .. name)
	end
	local G = setmetatable({}, { __index = _G })
	local env = {
		Vector3 = Vector3, CFrame = CFrame, Color3 = Color3, Random = Random, Enum = Enum, game = game, workspace = workspace,
		RaycastParams = { new = function() return {} end }, OverlapParams = { new = function() return {} end },
		Instance = { new = function(c) return new(c) end },
		task = { spawn = function(f, ...) f(...) end, wait = function() end },
		_G = G,
	}
	setmetatable(env, { __index = _G })
	local C = { map = map, label = W.label }
	function C.world() return W end
	function C.lib() return L end
	function C.waypoint() end
	function C.landRoot() return land end
	function C.own(parent, name) return L.folder(parent, name, true) end
	function C.with(base, more)
		local t = table.clone(base)
		for k, v in more do t[k] = v end
		return t
	end
	function C.count(inst)
		local n = 0
		for _, d in inst:GetDescendants() do
			if d:IsA("BasePart") then n += 1 end
		end
		return n, 0
	end
	function C.groundY() return 0 end
	C.WALL = {}
	E.remembered = {}
	function C.city2(path, ...)
		local s = (string.gsub(fs.readFile(CITY2 .. path), "\r", ""))
		local k = luau.load(s, { debugName = "city2/" .. path, environment = env })(C, ...)
		if type(k) == "table" and k.remember then
			local remember = k.remember
			k.remember = function(m, r)
				table.insert(E.remembered, ("%.4f,%.4f,%.4f,%.4f,%.4f,%.4f,%s"):format(r.cx, r.cz, r.ux, r.uz, r.hw, r.hd, tostring(r.gap)))
				return remember(m, r)
			end
		end
		return k
	end
	local P = { W = W, game = game, map = map, land = land, roads = roads, decks = decks, L = L, C = C, env = env, G = G, SS = SS }
	-- run a builder file of this folder (or a source text) with this place
	function P.run(srcOrPath: string, ...)
		local src = if string.find(srcOrPath, "\n") then srcOrPath else fs.readFile(srcOrPath)
		return luau.load(src, { debugName = "builder", environment = env })(C, ...)
	end
	return P
end
return E
