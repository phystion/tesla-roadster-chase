--!nocheck
-- tools/s1_builder_test.luau (contract S1, phase 2): THE STAGED BUILDER RUN OFFLINE, in a stand-in place.
-- fixes/stage_stores2/build/build_stores.lua and the REAL bank builder's "lib" (backups/2026-11-20-garage-bank/
-- build_garage_bank.lua, as the builder itself loads it) run here on stand-in instances written in this file
-- (properties, children, Clone, PivotTo, ScaleTo, attributes, tags; a workspace that answers GetPartBoundsInBox and
-- straight-down rays; HttpService that reads the project's files), with:
--   * the kit: stand-in pieces at the sizes and by the pivot rule the contract's MEASURED 3 and the bank builder state
--     (a 15 window piece of families B and C with its _wall, _trim, _topTrim, _glass; the door piece with its
--     Bldg_Door_A; the 7.5 piece),
--   * every prop of PROPS as a stand-in model of the stored size (ONE of them kept turned and with a far-off pivot, one
--     a bare MeshPart, two with a Light / a Script inside: the builder must place them by their box and strip them),
--   * at every store's frame: the laser store that stands there today (a stand-in), the sidewalk, the ground at that
--     row's level, the lot's fill building already away, and at summit1 a kerb pine whose box reaches into the footprint.
-- For all nine stores: dry, preview (the built store measured against the floor's data: every block's box, every
-- prop inside its block, the windows opened, the doorway free, nothing of the shell in another part of it, the lamps,
-- the budget), apply (the laser store kept, the tree moved), apply again (replaced), undo (everything back), undo again.
-- NOT Roblox: what this proves is the builder's own logic and numbers; how the real props look and face is Studio's.
--   lune run tools/s1_builder_test.luau
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")
local H = require("./s1_host")
local API = require("./s1_fake").api -- (Roblox's own class list: every property name the builders write is held to it)
local T = H.tally()
local V3, CF, C3 = H.Vector3, H.CFrame, H.Color3
-- what THIS TEST's own scaffolding writes or reads on a stand-in that is no Roblox property (never a builder's doing)
local API_ALLOW: { [string]: string } = {}
local LIST_API = require("@lune/process").args[1] == "list"

---------------------------------------------------------------------------------------------------------------------
-- stand-in instances
---------------------------------------------------------------------------------------------------------------------
local BASEPARTS = { Part = true, WedgePart = true, CornerWedgePart = true, MeshPart = true, Terrain = true }
local LIGHTS = { SpotLight = true, PointLight = true, SurfaceLight = true }
local SCRIPTS = { Script = true, LocalScript = true, ModuleScript = true }
local methods = {}
local Inst = {}
local made = 0
local function new(cls)
	local o = { __cls = cls, __props = { Name = cls }, __children = {}, __attrs = {}, __tags = {}, __parent = nil }
	if BASEPARTS[cls] then
		local p = o.__props
		p.CFrame, p.Size = CF.new(), V3.new(4, 1, 2)
		p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow, p.Transparency = false, true, true, true, true, 0
	end
	made += 1
	return setmetatable(o, Inst)
end
Inst.__index = function(o, k)
	if k == "ClassName" then return o.__cls end
	if k == "Parent" then return o.__parent end
	if k == "Position" and BASEPARTS[o.__cls] then return o.__props.CFrame.Position end
	if methods[k] then return methods[k] end
	local v = o.__props[k]
	if v ~= nil then return v end
	local child = methods.FindFirstChild(o, k)
	if child == nil then
		API.noteRead(o.__cls, k) -- (nothing the stand-in knows of: a property never written, or a wrong name)
	end
	return child
end
Inst.__newindex = function(o, k, v)
	if type(v) ~= "function" then
		API.noteWrite(o.__cls, k)
	end
	if k == "Parent" then
		if o.__parent then
			local list = o.__parent.__children
			local i = table.find(list, o)
			if i then table.remove(list, i) end
		end
		o.__parent = v
		if v then table.insert(v.__children, o) end
		return
	end
	if k == "Size" and BASEPARTS[o.__cls] and (v.X < 0 or v.Y < 0 or v.Z < 0) then error("negative Size on " .. tostring(o.__props.Name)) end
	if H.typeof(v) == "CFrame" then
		local p = v.Position
		if p.X ~= p.X or p.Y ~= p.Y or p.Z ~= p.Z then error("NaN CFrame written to " .. tostring(o.__props.Name)) end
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
methods.WaitForChild = function(o, name)
	return assert(methods.FindFirstChild(o, name), "WaitForChild: no " .. tostring(name) .. " in " .. tostring(o))
end
local function isA(cls, want)
	if cls == want or want == "Instance" then return true end
	if want == "BasePart" or want == "PVInstance" then return BASEPARTS[cls] == true or (want == "PVInstance" and cls == "Model") end
	if want == "Light" then return LIGHTS[cls] == true end
	if want == "LuaSourceContainer" then return SCRIPTS[cls] == true end
	if want == "Constraint" then return cls == "WeldConstraint" or cls == "RopeConstraint" end
	if want == "GuiObject" then return cls == "TextLabel" or cls == "Frame" end
	return false
end
function methods.IsA(o, cls) return isA(o.__cls, cls) end
function methods.FindFirstChildOfClass(o, cls)
	for _, c in o.__children do
		if c.__cls == cls then return c end
	end
	return nil
end
function methods.FindFirstChildWhichIsA(o, cls, rec)
	for _, c in (if rec then methods.GetDescendants(o) else o.__children) do
		if isA(c.__cls, cls) then return c end
	end
	return nil
end
function methods.IsDescendantOf(o, anc)
	local x = o.__parent
	while x do
		if x == anc then return true end
		x = x.__parent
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
	local names = {}
	local x = o
	while x and x.__cls ~= "DataModel" do
		table.insert(names, 1, x.__props.Name)
		x = x.__parent
	end
	return table.concat(names, ".")
end
function methods.Clone(o)
	local map = {}
	local function copy(x)
		local c = new(x.__cls)
		map[x] = c
		for k, v in x.__props do c.__props[k] = v end
		for k, v in x.__attrs do c.__attrs[k] = v end
		for k, v in x.__tags do c.__tags[k] = v end
		for _, ch in x.__children do
			local cc = copy(ch)
			cc.__parent = c
			table.insert(c.__children, cc)
		end
		return c
	end
	local c = copy(o)
	for old, neu in map do
		local pp = old.__props.PrimaryPart
		if pp and map[pp] then neu.__props.PrimaryPart = map[pp] end
	end
	return c
end
local function partsOf(o)
	local res = {}
	if BASEPARTS[o.__cls] then res[1] = o end
	for _, d in methods.GetDescendants(o) do
		if BASEPARTS[d.__cls] then res[#res + 1] = d end
	end
	return res
end
-- the extents of some parts in a frame (the frame's own axes): min, max
local function extentsIn(frame, parts)
	local lo, hi = V3.new(math.huge, math.huge, math.huge), V3.new(-math.huge, -math.huge, -math.huge)
	local inv = frame:Inverse()
	for _, d in parts do
		local cf, h = inv * d.__props.CFrame, d.__props.Size / 2
		for _, sx in { -1, 1 } do
			for _, sy in { -1, 1 } do
				for _, sz in { -1, 1 } do
					local w = cf * V3.new(h.X * sx, h.Y * sy, h.Z * sz)
					lo = V3.new(math.min(lo.X, w.X), math.min(lo.Y, w.Y), math.min(lo.Z, w.Z))
					hi = V3.new(math.max(hi.X, w.X), math.max(hi.Y, w.Y), math.max(hi.Z, w.Z))
				end
			end
		end
	end
	return lo, hi
end
-- Roblox's rule: turned as the PrimaryPart if there is one, else as the world
function methods.GetBoundingBox(o)
	local pp = o.__props.PrimaryPart
	local frame = if pp then (pp.__props.CFrame - pp.__props.CFrame.Position) else CF.new()
	local lo, hi = extentsIn(frame, partsOf(o))
	return frame * CF.new((lo + hi) / 2), hi - lo
end
function methods.GetPivot(o)
	if BASEPARTS[o.__cls] then return o.__props.CFrame end
	local pp = o.__props.PrimaryPart
	if pp then return pp.__props.CFrame end
	if o.__props.WorldPivot then return o.__props.WorldPivot end
	local lo, hi = extentsIn(CF.new(), partsOf(o))
	return CF.new((lo + hi) / 2)
end
function methods.PivotTo(o, cf)
	if BASEPARTS[o.__cls] then
		o.__props.CFrame = cf
		return
	end
	local delta = cf * methods.GetPivot(o):Inverse()
	for _, d in partsOf(o) do
		d.__props.CFrame = delta * d.__props.CFrame
	end
	if not o.__props.PrimaryPart then o.__props.WorldPivot = cf end
	for _, m in methods.GetDescendants(o) do
		if m.__cls == "Model" and m.__props.WorldPivot then m.__props.WorldPivot = delta * m.__props.WorldPivot end
	end
end
function methods.ScaleTo(o, s)
	local pv = methods.GetPivot(o)
	local k = s / (o.__attrs.__scale or 1)
	for _, d in partsOf(o) do
		local rel = pv:Inverse() * d.__props.CFrame
		d.__props.CFrame = pv * (CF.new(rel.Position * k) * (rel - rel.Position))
		d.__props.Size = d.__props.Size * k
	end
	o.__attrs.__scale = s
end
function methods.GetScale(o) return o.__attrs.__scale or 1 end

local Instance = { new = function(cls, parent)
	local o = new(cls)
	if parent then o.Parent = parent end
	return o
end }
local Enum = setmetatable({}, { __index = function(t, k)
	local e = setmetatable({ __enum = k }, { __index = function(tt, v)
		local item = { Name = v, EnumType = k }
		rawset(tt, v, item)
		return item
	end })
	rawset(t, k, e)
	return e
end })

---------------------------------------------------------------------------------------------------------------------
-- the stand-in place
---------------------------------------------------------------------------------------------------------------------
local game = new("DataModel")
game.__props.Name = "game"
local services = {}
local function service(name)
	if not services[name] then
		local s = new(name)
		s.__props.Name = name
		s.Parent = game
		services[name] = s
	end
	return services[name]
end
game.__props.GetService = function(_, name) return service(name) end
local SS, RS, ws = service("ServerStorage"), service("ReplicatedStorage"), service("Workspace")
local waypoints = {}
service("ChangeHistoryService").__props.SetWaypoint = function(_, name) table.insert(waypoints, name) end
local CSs = service("CollectionService")
CSs.__props.AddTag = function(_, inst, tag) inst.__tags[tag] = true end
CSs.__props.HasTag = function(_, inst, tag) return inst.__tags[tag] == true end
service("HttpService").__props.GetAsync = function(_, url)
	local path = url:gsub("^http://127%.0%.0%.1:58761/", ""):gsub("%?t=.*$", ""):gsub("%%5B", "["):gsub("%%20", " ")
	return (fs.readFile(H.ROOT .. path):gsub("\r", ""))
end
local function folder(parent, name)
	local f = methods.FindFirstChild(parent, name)
	if not f then
		f = new("Folder")
		f.Name = name
		f.Parent = parent
	end
	return f
end
local function part(parent, name, cf, size, o)
	local p = new((o and o.class) or "Part")
	p.Name = name
	p.CFrame, p.Size = cf, size
	p.Anchored = true
	if o then
		for k, v in o do
			if k ~= "class" then p[k] = v end
		end
	end
	p.Parent = parent
	return p
end
local Map = folder(ws, "Map")
local terrain = new("Terrain")
terrain.__props.Name = "Terrain"
terrain.__props.Size = V3.new(0, 0, 0)
terrain.Parent = ws
ws.__props.Terrain = terrain
folder(RS, "RoadsterAssets")

-- THE KIT (the bank builder's pivot rule: the pivot at the piece's foot, at one end, on its wall's outer face; in the
-- pivot's frame X points out of the building, the piece runs toward -Z, its wall is the 1.0 behind the pivot's plane,
-- trims up to 0.4 proud). Stored turned and moved, each with its WorldPivot, so the builder must go by the pivot.
local KIT = folder(folder(folder(folder(SS, "MapSource"), "Modular Building Kit - Modern City"), "Modular Building Kit"), "Modular Building Kit")
local GLASS = { C = { tall = 11.08, wide = 10.88, drop = 1.88 }, B = { tall = 8.86, wide = 12.66, drop = 0.90 } }
local kitN = 0
local function kitPiece(family, name, build)
	kitN += 1
	local m = new("Model")
	m.Name = name
	-- (where it is kept: anywhere, square to the world or turned half round: the bank builder's kitFind tells a piece
	-- by its box's Y and Z, which only holds for a kit kept square to the world, as the real one is)
	local store = CF.new(40 * kitN, 3, -90) * CF.Angles(0, math.pi * (kitN % 2), 0)
	build(function(pname, size, at, o)
		return part(m, pname, store * CF.new(at), size, o)
	end, m, store)
	m.__props.WorldPivot = store
	m.Parent = folder(KIT, "BLDG_" .. family)
	return m
end
for _, fam in { "B", "C" } do
	local g = GLASS[fam]
	local base = "Bldg_" .. fam .. "_Bot_15_Window_a"
	kitPiece(fam, base, function(p)
		p(base .. "_wall", V3.new(1.0, 12.5, 15), V3.new(-0.5, 6.25, -7.5), { Material = Enum.Material.Brick })
		p(base .. "_trim", V3.new(0.75, g.tall + 0.3, g.wide + 0.4), V3.new(0.02, 7.5 - g.drop, -7.5))
		p(base .. "_topTrim", V3.new(1.4, 2.5, 15), V3.new(-0.3, 13.75, -7.5))
		p(base .. "_glass", V3.new(0.03, g.tall, g.wide), V3.new(-0.1, 7.5 - g.drop, -7.5), { class = "MeshPart" })
	end)
	kitPiece(fam, "Bldg_" .. fam .. "_Bot_15_Door_a", function(p, m, store)
		p("wall", V3.new(1.0, 12.5, 15), V3.new(-0.5, 6.25, -7.5), { Material = Enum.Material.Brick })
		p("topTrim", V3.new(1.4, 2.5, 15), V3.new(-0.3, 13.75, -7.5))
		p("shopGlass", V3.new(0.05, 9, 8), V3.new(-0.1, 5, -10.5))
		local door = new("Model")
		door.Name = "Bldg_Door_A"
		part(door, "DoorFrame", store * CF.new(-0.5, 3.75, -3.25), V3.new(0.3, 7.5, 4))
		part(door, "DoorGlass", store * CF.new(-0.5, 3.75, -3.25), V3.new(0.1, 6.9, 3.4))
		part(door, "DoorHandle", store * CF.new(-0.5, 3.5, -4.9), V3.new(0.5, 1.2, 0.2))
		door.__props.WorldPivot = store * CF.new(-0.5, 0, -3.25)
		door.Parent = m
	end)
	kitPiece(fam, "Bldg_" .. fam .. "_Bot_7.5_Window_a", function(p)
		p("wall", V3.new(1.0, 12.5, 7.5), V3.new(-0.5, 6.25, -3.75), { Material = Enum.Material.Brick })
		p("topTrim", V3.new(1.4, 2.5, 7.5), V3.new(-0.3, 13.75, -3.75))
		p("glass7", V3.new(0.03, 8, 4.5), V3.new(-0.1, 6, -3.75))
		p("trim7", V3.new(0.7, 8.4, 4.9), V3.new(0.0, 6, -3.75))
	end)
end
-- (the bank builder's kitFind asks for "Bot_7": a name that holds it)
for _, fam in { "B", "C" } do
	local m = methods.FindFirstChild(folder(KIT, "BLDG_" .. fam), "Bldg_" .. fam .. "_Bot_7.5_Window_a")
	m.Name = "Bldg_" .. fam .. "_Bot_7_Window_a"
end

---------------------------------------------------------------------------------------------------------------------
-- the environment the builder and the lib run in
---------------------------------------------------------------------------------------------------------------------
local G = {}
local env
local function loadstringFake(src, name)
	local ok, fn = pcall(luau.load, src, { debugName = name or "chunk", environment = env })
	if not ok then
		return nil, tostring(fn)
	end
	return fn
end
-- a box against every part under the workspace: the parts whose own box (in the asked box's frame) meets it
ws.__props.GetPartBoundsInBox = function(_, cf, size, op)
	local out = {}
	local skip = (op and op.FilterDescendantsInstances) or {}
	local half = size / 2
	for _, d in methods.GetDescendants(ws) do
		if BASEPARTS[d.__cls] and d.__cls ~= "Terrain" then
			local left = false
			for _, s in skip do
				if s and (d == s or methods.IsDescendantOf(d, s)) then
					left = true
					break
				end
			end
			if not left then
				local lo, hi = extentsIn(cf, { d })
				if lo.X < half.X and hi.X > -half.X and lo.Y < half.Y and hi.Y > -half.Y and lo.Z < half.Z and hi.Z > -half.Z then
					out[#out + 1] = d
				end
			end
		end
	end
	return out
end
-- a ray straight down: the highest top under its start among the parts it may see, or the ground (the stand-in
-- Terrain: level, at the height the nearest store's row says)
local groundAt = {} -- { { pos, y } }
ws.__props.Raycast = function(_, from, dir, params)
	local list, mode = (params and params.FilterDescendantsInstances) or {}, params and params.FilterType
	local include = mode == Enum.RaycastFilterType.Include
	local function allowed(d)
		local hit = false
		for _, s in list do
			if s and (d == s or methods.IsDescendantOf(d, s)) then
				hit = true
				break
			end
		end
		if include then return hit end
		return not hit
	end
	local best, bestY = nil, -math.huge
	for _, d in methods.GetDescendants(ws) do
		if BASEPARTS[d.__cls] and d.__cls ~= "Terrain" and d.__props.CanQuery ~= false and allowed(d) then
			local lo, hi = extentsIn(CF.new(), { d })
			if from.X >= lo.X and from.X <= hi.X and from.Z >= lo.Z and from.Z <= hi.Z and hi.Y <= from.Y and hi.Y >= from.Y + dir.Y and hi.Y > bestY then
				best, bestY = d, hi.Y
			end
		end
	end
	if allowed(terrain) then
		local near, nd = nil, math.huge
		for _, g in groundAt do
			local dd = (V3.new(g.pos.X, 0, g.pos.Z) - V3.new(from.X, 0, from.Z)).Magnitude
			if dd < nd then near, nd = g, dd end
		end
		if near and near.y and near.y > bestY and near.y <= from.Y and near.y >= from.Y + dir.Y then
			best, bestY = terrain, near.y
		end
	end
	if not best then return nil end
	return { Instance = best, Position = V3.new(from.X, bestY, from.Z) }
end
env = {
	math = math, string = string, table = table, pairs = pairs, ipairs = ipairs, next = next, type = type, tostring = tostring,
	tonumber = tonumber, select = select, pcall = pcall, xpcall = xpcall, error = error, assert = assert, setmetatable = setmetatable,
	getmetatable = getmetatable, rawget = rawget, rawset = rawset, unpack = unpack, print = print, bit32 = bit32, os = os,
	typeof = function(v)
		if type(v) == "table" and getmetatable(v) == Inst then return "Instance" end
		return H.typeof(v)
	end,
	Vector3 = V3, CFrame = CF, Color3 = C3, UDim2 = roblox.UDim2, UDim = roblox.UDim, Instance = Instance, Enum = Enum,
	game = game, workspace = ws, _G = G, loadstring = loadstringFake, warn = function() end,
	OverlapParams = { new = function() return {} end }, RaycastParams = { new = function() return {} end },
}

---------------------------------------------------------------------------------------------------------------------
-- the data the builder reads, and the place dressed for it
---------------------------------------------------------------------------------------------------------------------
local FL = luau.load(H.read(H.STAGE .. "build/store_floors.lua"), { debugName = "store_floors" })()
local W = H.world({ stage = true })
local Shops = W:shared("StoreShops")
local BUILDER = "%5Bupdate%202%20tree/map-expansion/fixes/stage_halo_robbery/build/build_stores.lua"
local OLD_BY = "backups/2026-11-20-garage-bank/build_stores.lua"
local function run(store, mode)
	G.GS_STORE, G.GS_MODE = store, mode
	local src = service("HttpService").GetAsync(nil, "http://127.0.0.1:58761/" .. BUILDER)
	local fn = assert(loadstringFake(src, "=build_stores2"))
	return fn()
end
-- the props: stand-ins of the stored size; width along X, front -Z (the floors' convention)
local intake = folder(folder(SS, "ToolboxProps"), "StoreIntake")
local function propModel(parent, name, size, n, o)
	o = o or {}
	local at = CF.new(-300 + 17 * made % 200, 20, 400) -- (kept somewhere; nothing may depend on where)
	if o.bare then
		local p = part(parent, name, at, V3.new(size[1], size[2], size[3]), { class = "MeshPart" })
		return p
	end
	local m = new("Model")
	m.Name = name
	part(m, "Body", at, V3.new(size[1], size[2], size[3]), { class = "MeshPart" })
	for i = 2, n do
		part(m, "Bit" .. i, at * CF.new(0, 0, 0), V3.new(size[1] * 0.3, size[2] * 0.3, size[3] * 0.3))
	end
	if o.light then
		local l = new(o.light)
		l.Name = "Glow"
		l.Parent = m.__children[1]
	end
	if o.script then
		local s = new("Script")
		s.Name = "Leftover"
		s.Parent = m
	end
	if o.farPivot then
		m.__props.WorldPivot = at * CF.new(31, -7, 12) * CF.Angles(0, 1.1, 0)
	end
	m.Parent = parent
	return m
end
for name, p in FL.props do
	local where = intake
	if name == "CafeCounter" or name == "FishCrates" then
		where = folder(SS, "ToolboxProps")
	elseif name == "Fridge" then
		where = folder(folder(SS, "MXKitIntake"), "MXExport_House")
	end
	propModel(where, name, p.size, p.parts, {
		bare = name == "Shelf", light = if name == "SlotMachineA" then "PointLight" elseif name == "Flashlight2" then "SpotLight" else nil,
		script = name == "CurvedTV", farPivot = name == "DisplayCase" or name == "Desk02",
	})
end
propModel(intake, "RegisterMesh", { 1.7, 1.4, 1.7 }, 1)
part(methods.FindFirstChild(intake, "HotAirBalloon"), "Base", CF.new(-300, 2, 400), V3.new(9, 4, 9)) -- (S4b: the balloon's basket union, as stored)

-- every store's site: the laser store that stands there, the sidewalk, the ground
local SITE = {}
for _, r in FL.stores do
	local up = V3.new(0, 1, 0)
	local front = V3.new(r.front[1], r.front[2], r.front[3])
	local frame = CF.fromMatrix(V3.new(r.at[1], r.at[2], r.at[3]), up:Cross(front), up, front)
	local base = r.at[2] - 1.1
	SITE[r.id] = { frame = frame, base = base, row = r }
	local level = if r.ground then (r.ground[1] + r.ground[2]) / 2 else 0
	local land = folder(Map, "MXLand")
	if r.groundIn then
		-- (Cloud Nine: no terrain; the ground is its rock's slab)
		local rock = folder(land, r.groundIn[2])
		part(rock, "Slab", frame * CF.new(0, base + level - 2 - r.at[2], -30), V3.new(400, 4, 400))
		table.insert(groundAt, { pos = frame.Position, y = nil })
	else
		table.insert(groundAt, { pos = frame.Position, y = base + level })
	end
	part(folder(land, "Sidewalks_" .. r.id), "Sidewalk", frame * CF.new(0, base + 0.8 - 1 - r.at[2], 7), V3.new(160, 2, 14))
	local old = folder(folder(Map, "Stores"), r.id)
	old:SetAttribute("BuiltBy", OLD_BY)
	old:SetAttribute("StoreId", r.id)
	local m = new("Model")
	m.Name = "Store"
	m.Parent = old
	part(m, "OldWall", frame * CF.new(0, 6, -14), V3.new(30, 12, 22))
	local heist = new("Model")
	heist.Name = "Heist"
	heist.Parent = m
	part(heist, "Origin", frame, V3.new(0.4, 0.4, 0.4), { CanCollide = false })
end
-- Summit City's kerb pine: one part whose box reaches into the ski rental's footprint (the contract's MEASURED 1)
do
	local s = SITE.summit1
	part(folder(folder(Map, "MXLand"), "PalmsEW"), "Pine2", s.frame * CF.new(-26, 12, 5) * CF.Angles(0, 0.6, 0), V3.new(30, 23, 30))
end

---------------------------------------------------------------------------------------------------------------------
-- the runs
---------------------------------------------------------------------------------------------------------------------
local r0 = run(nil, nil)
T.ok(type(r0) == "string" and r0:find("nothing done", 1, true), "no mode: nothing done, it says how to run it")
r0 = run("downtown1", "paint")
T.ok(type(r0) == "string" and r0:find("nothing done", 1, true), "an unknown mode: nothing done")
r0 = run("nowhere9", "dry")
T.ok(type(r0) == "string" and r0:find("no store", 1, true), "an unknown store: nothing done")
T.ok(G.GS_STORE == nil and G.GS_MODE == nil, "the store and the mode are cleared after a run")

local a1 = run(nil, "assets")
local tmpl = methods.FindFirstChild(RS.RoadsterAssets, "StoreProps")
T.ok(type(a1) == "string" and tmpl ~= nil and #tmpl.__children == #FL.clientProps, "assets: the client's templates are in ReplicatedStorage.RoadsterAssets.StoreProps (" .. tostring(a1):sub(1, 80) .. ")")
if tmpl then
	local bad = 0
	for _, d in methods.GetDescendants(tmpl) do
		if LIGHTS[d.__cls] or SCRIPTS[d.__cls] then bad += 1 end
		if BASEPARTS[d.__cls] and (d.CanCollide or d.CanTouch or d.CanQuery or d.CastShadow or not d.Anchored) then bad += 1 end
	end
	T.ok(bad == 0, "assets: no light, no script in a template; every part anchored and touching nothing")
	T.ok(methods.FindFirstChild(tmpl, "Flashlight2") ~= nil and methods.FindFirstChild(tmpl, "Flashlight2").__cls == "Model", "assets: the torch is there")
end

local function localBox(frame, p)
	local lo, hi = extentsIn(frame, { p })
	return lo.X, hi.X, lo.Y, hi.Y, -hi.Z, -lo.Z -- u0, u1, y0, y1, d0, d1
end
local totals = {}
for _, r in FL.stores do
	local id = r.id
	local floor = FL.floors[r.floor]
	local shop = Shops.Shops[r.floor]
	local site = SITE[id]
	local frame = site.frame
	local fy = 0 -- (heights over the floor: the frame's own y is the floor)
	-- dry
	local dry = run(id, "dry")
	T.ok(type(dry) == "string" and dry:find("an apply would go ahead", 1, true) ~= nil, id .. " dry: an apply would go ahead" .. (if type(dry) == "string" and dry:find("REFUSE") then ": " .. dry:sub(1, 600) else ""))
	T.ok(type(dry) == "string" and dry:find("the laser store stands there", 1, true) ~= nil, id .. " dry: it sees the laser store that stands there")
	if id == "summit1" then
		T.ok(dry:find("kerb tree", 1, true) ~= nil, "summit1 dry: the kerb pine is named (the apply moves it)")
	end
	-- preview
	local holder = run(id, "preview")
	T.ok(type(holder) == "table" and holder.__cls == "Folder", id .. " preview: a folder parented nowhere" .. (if type(holder) == "string" then ": " .. holder:sub(1, 500) else ""))
	if type(holder) ~= "table" then continue end
	T.ok(holder.__parent == nil and holder:GetAttribute("Shop") == r.floor and holder:GetAttribute("N") == floor.N, id .. " preview: its attributes (Shop, N)")
	local store = methods.FindFirstChild(holder, "Store")
	local parts = partsOf(holder)
	local solid, lights, kitParts, propParts, shadows = {}, 0, 0, 0, 0
	local kit, props = methods.FindFirstChild(store, "Kit"), methods.FindFirstChild(store, "Props")
	for _, d in methods.GetDescendants(holder) do
		if LIGHTS[d.__cls] then lights += 1 end
		T.ok(not SCRIPTS[d.__cls], id .. ": no script in the store (" .. d.Name .. ")")
	end
	for _, p in parts do
		if methods.IsDescendantOf(p, kit) then
			kitParts += 1
			T.ok(not p.CanCollide and not p.CanQuery and not p.CanTouch, id .. ": the kit collides with nothing (" .. p.Name .. ")")
		elseif methods.IsDescendantOf(p, props) then
			propParts += 1
			T.ok(not p.CanCollide and not p.CanQuery and not p.CanTouch and not p.CastShadow and p.Anchored, id .. ": no part of a prop clone collides, is touched, queried or casts a shadow (" .. p.Name .. ")")
		elseif p.CanCollide then
			solid[#solid + 1] = p
		end
		if p.CastShadow then shadows += 1 end
		T.ok(p.Anchored and not p.CanTouch, id .. ": every part anchored, CanTouch off (" .. p.Name .. ")")
		T.ok(p.Material ~= Enum.Material.Neon, id .. ": no Neon")
	end
	local Bd = FL.shell.budget
	T.ok(#parts <= Bd.parts and lights == (if SITE[id].row.clientLamps then 0 else #floor.lamps) and lights <= Bd.lights and shadows <= Bd.shadows, string.format("%s: the budget (%d parts of %d, %d lights of %d, %d casting shadows of %d)", id, #parts, Bd.parts, lights, Bd.lights, shadows, Bd.shadows))
	if id == "downtown1" then
		T.ok(lights == 3, "downtown1: 3 lights, as today (no extra light: Downtown is over the caps)")
	end
	-- the frame part
	local origin = methods.FindFirstChild(store, "Origin", true)
	T.ok(origin ~= nil and (origin.CFrame.Position - frame.Position).Magnitude < 1e-3 and (origin.CFrame.LookVector - frame.LookVector).Magnitude < 1e-4, id .. ": Heist.Origin stands on the row's frame")
	T.ok(methods.FindFirstChild(store, "Heist").ModelStreamingMode == Enum.ModelStreamingMode.Persistent, id .. ": Heist is Persistent")
	-- every block: its invisible box (or the shell's own part) at the floor's numbers; a spine in every tall prop block
	local boxes, inner = methods.FindFirstChild(store, "Boxes"), methods.FindFirstChild(store, "Inside")
	local nBox, nSpine = 0, 0
	for i, k in floor.blocks do
		local sb = shop.blocks[i]
		T.ok(sb.name == k.name and sb.u0 == k.u0 and sb.u1 == k.u1 and sb.d0 == k.d0 and sb.d1 == k.d1 and sb.h == k.h, id .. ": block " .. k.name .. " is the game's (Shared/StoreShops) number for number")
		local p = if k.shell then methods.FindFirstChild(inner, k.name) else methods.FindFirstChild(boxes, "Box_" .. k.name)
		T.ok(p ~= nil, id .. ": block " .. k.name .. " has its " .. (if k.shell then "part" else "box"))
		if p then
			local u0, u1, y0, y1, d0, d1 = localBox(frame, p)
			T.ok(math.abs(u0 - k.u0) < 1e-3 and math.abs(u1 - k.u1) < 1e-3 and math.abs(d0 - k.d0) < 1e-3 and math.abs(d1 - k.d1) < 1e-3 and math.abs(y0 - fy) < 1e-3 and math.abs(y1 - k.h) < 1e-3, id .. ": " .. p.Name .. " is the block's box")
			T.ok(p.CanCollide == true and (k.shell or p.Transparency == 1), id .. ": " .. p.Name .. " stops a body" .. (if k.shell then "" else " and is not seen"))
			if not k.shell then nBox += 1 end
		end
		if not k.shell and k.h >= 6.5 then
			local sp = methods.FindFirstChild(inner, "Spine_" .. k.name)
			T.ok(sp ~= nil and sp.Transparency == 0 and sp.CanCollide, id .. ": the tall block " .. k.name .. " has a seen spine (the camera stops at it)")
			if sp then
				nSpine += 1
				local u0, u1, y0, y1, d0, d1 = localBox(frame, sp)
				T.ok(u0 >= k.u0 - 1e-3 and u1 <= k.u1 + 1e-3 and d0 >= k.d0 - 1e-3 and d1 <= k.d1 + 1e-3 and y1 <= k.h, id .. ": " .. sp.Name .. " is inside its block")
			end
		end
	end
	-- every prop inside its block
	local byName = {}
	for _, k in floor.blocks do byName[k.name] = k end
	local placed = 0
	for i, p in floor.props do
		local m = methods.FindFirstChild(props, p.prop .. "_" .. i)
		T.ok(m ~= nil, id .. ": prop " .. p.prop .. "_" .. i .. " is placed")
		if m then
			placed += 1
			local lo, hi = extentsIn(frame, partsOf(m))
			local u0, u1, d0, d1 = lo.X, hi.X, -hi.Z, -lo.Z
			local k = byName[p.of]
			T.ok(k ~= nil and u0 >= k.u0 - 0.02 and u1 <= k.u1 + 0.02 and d0 >= k.d0 - 0.02 and d1 <= k.d1 + 0.02, string.format("%s: %s stands inside its block %s (u %.2f .. %.2f, d %.2f .. %.2f)", id, m.Name, tostring(p.of), u0, u1, d0, d1))
			T.ok(math.abs(lo.Y - (p.y or 0)) < 0.02 and k ~= nil and hi.Y <= k.h + 0.02, id .. ": " .. m.Name .. " stands on the floor and under its block's top")
			T.ok(math.abs((u0 + u1) / 2 - p.u) < 0.02 and math.abs((d0 + d1) / 2 - p.d) < 0.02, id .. ": " .. m.Name .. "'s box is centred on its spot")
		end
	end
	-- the windows: opened; a pane in each
	local nW = 0
	for _, c in floor.front do
		if c == "W" then nW += 1 end
	end
	local leftWall, panes = 0, 0
	for _, p in partsOf(kit) do
		local low = p.Name:lower()
		if low:sub(-5) == "_wall" or low:sub(-6) == "_glass" then leftWall += 1 end
	end
	local shell = methods.FindFirstChild(store, "Shell")
	for _, p in partsOf(shell) do
		if p.Name:sub(1, 4) == "Pane" then
			panes += 1
			T.ok(p.Transparency > 0.3 and p.Transparency < 0.8 and p.CanCollide and p.Material ~= Enum.Material.Glass, id .. ": " .. p.Name .. " is seen through, stops a body, is not Material Glass")
			local u0, u1, y0, y1, d0, d1 = localBox(frame, p)
			T.ok(u1 - u0 > 10 and y1 - y0 > 8 and y0 < 2.3 and d0 >= 2 and d1 <= 4, string.format("%s: %s is a shop window (%.1f wide, %.1f tall, from %.2f over the floor)", id, p.Name, u1 - u0, y1 - y0, y0))
		end
	end
	T.ok(leftWall == 0 and panes == nW and nW >= 1, string.format("%s: %d window piece(s) opened (their _wall and _glass out), a pane in each", id, nW))
	-- the doorway is free; one SwingDoor
	local swing = 0
	for _, d in methods.GetDescendants(holder) do
		if d.__tags.SwingDoor then swing += 1 end
	end
	T.ok(swing == 1, id .. ": one SwingDoor")
	local dw = floor.door
	local blocked = nil
	for _, p in solid do
		local u0, u1, y0, y1, d0, d1 = localBox(frame, p)
		if u1 > dw[1] + 0.05 and u0 < dw[2] - 0.05 and d1 > 0.3 and d0 < 6 and y1 > 0.05 and y0 < 7.45 then
			blocked = p.Name
		end
	end
	T.ok(blocked == nil, id .. ": the doorway (" .. dw[1] .. " .. " .. dw[2] .. ", 7.5 tall) is free from the sidewalk to 2 studs inside" .. (if blocked then " (" .. blocked .. " is in it)" else ""))
	-- nothing of the shell in another part of it (two solid parts that share a volume: a z-fight or a mistake); the
	-- boxes may hold their own spines
	local clash = nil
	for i = 1, #solid do
		local a = solid[i]
		local au0, au1, ay0, ay1, ad0, ad1 = localBox(frame, a)
		for j = i + 1, #solid do
			local b = solid[j]
			local own = (a.Name:sub(1, 4) == "Box_" and b.Name == "Spine_" .. a.Name:sub(5)) or (b.Name:sub(1, 4) == "Box_" and a.Name == "Spine_" .. b.Name:sub(5))
			if not own then
				local bu0, bu1, by0, by1, bd0, bd1 = localBox(frame, b)
				local ou, oy, od = math.min(au1, bu1) - math.max(au0, bu0), math.min(ay1, by1) - math.max(ay0, by0), math.min(ad1, bd1) - math.max(ad0, bd0)
				if ou > 0.01 and oy > 0.01 and od > 0.01 then
					clash = a.Name .. " / " .. b.Name
				end
			end
		end
	end
	T.ok(clash == nil, id .. ": no two solid parts share a volume" .. (if clash then " (" .. clash .. ")" else ""))
	-- the room is closed: the walls, the floor and the roof reach each other
	local function box(name)
		local p = methods.FindFirstChild(shell, name)
		if not p then return nil end
		return { localBox(frame, p) }
	end
	local wa, wb, wk, fl, rf, ft, ap = box("WallA"), box("WallB"), box("WallBack"), box("Floor"), box("Roof"), box("FrontTop"), box("Apron")
	T.ok(wa and wb and wk and fl and rf and ft and ap, id .. ": the shell's parts are there")
	if wa and wb and wk and fl and rf and ft and ap then
		local U, D, outer = floor.U, floor.D, floor.outer
		T.ok(math.abs(wa[2] + U) < 1e-3 and math.abs(wb[1] - U) < 1e-3 and math.abs(wk[5] - D) < 1e-3 and math.abs(fl[4]) < 1e-3, id .. ": the room is the floor's (u +-" .. U .. ", to d " .. D .. "), the floor's top at 0")
		T.ok(math.abs(rf[3] - 16.5) < 1e-3 and math.abs(wa[4] - 16.5) < 1e-3, id .. ": the ceiling is 16.5 over the floor (it was 10)")
		T.ok(math.abs(ft[4] - 18.5) < 1e-3 and math.abs(wa[1] + outer) < 1e-3 and rf[1] <= -outer and rf[2] >= outer and rf[6] >= D + 1, id .. ": the front's top 18.5; the roof covers the walls")
		T.ok(ap[5] <= 0.21 and ap[6] >= 4 - 1e-3 and math.abs(ap[4]) < 1e-3, id .. ": the apron runs under the whole front, level with the floor")
		local foot = r.foot or -0.2
		T.ok(math.abs(wa[3] - (foot - 1.1)) < 1e-3 and math.abs(fl[3] - (foot - 1.1)) < 1e-3, id .. ": the undersides are the row's (" .. foot .. " at the datum)")
	end
	-- the lamps: where the floor says, cones inside the walls
	local lampN = 0
	for _, d in methods.GetDescendants(holder) do
		if d.__cls == "SpotLight" then
			lampN += 1
			local l = floor.lamps[lampN]
			T.ok(l ~= nil and d.Angle == l.angle and d.Range == l.range and d.Shadows == false, id .. ": lamp " .. lampN .. " is the floor's (a down cone, no shadows)")
		end
	end
	totals[id] = { parts = #parts, kit = kitParts, props = propParts, placed = placed, solid = #solid, lights = lights, boxes = nBox, spines = nSpine, windows = nW }
	-- apply: the laser store is kept, the new one stands
	local before = #waypoints
	local res = run(id, "apply")
	local stores = methods.FindFirstChild(Map, "Stores")
	local now = methods.FindFirstChild(stores, id)
	local keptF = methods.FindFirstChild(methods.FindFirstChild(SS, "MXRemoved") or new("Folder"), "Stores2")
	local kept = keptF and methods.FindFirstChild(keptF, id)
	T.ok(type(res) == "string" and res:find(" built: ", 1, true) ~= nil, id .. " apply: built" .. (if type(res) == "string" and not res:find(" built: ", 1, true) then ": " .. res:sub(1, 500) else ""))
	T.ok(now ~= nil and now:GetAttribute("BuiltBy") ~= OLD_BY and kept ~= nil and kept:GetAttribute("BuiltBy") == OLD_BY, id .. " apply: the laser store is kept in ServerStorage.MXRemoved.Stores2, the shop stands in Map.Stores")
	T.ok(#waypoints == before + 2, id .. " apply: two waypoints")
	if id == "summit1" then
		local lots = methods.FindFirstChild(SS.MXRemoved, "BankLots")
		local pine = lots and methods.FindFirstChild(lots, "Pine2")
		T.ok(pine ~= nil and pine:GetAttribute("Stores2Moved") == true and pine:GetAttribute("BankLotFor") == "summit1", "summit1 apply: the kerb pine is in ServerStorage.MXRemoved.BankLots, marked as this apply's")
	end
	-- apply again: replaced; the kept one stays
	res = run(id, "apply")
	T.ok(type(res) == "string" and res:find("was replaced", 1, true) ~= nil and methods.FindFirstChild(keptF, id) == kept, id .. " apply again: the Stores 2 build is replaced, the kept laser store untouched")
	local n2 = methods.FindFirstChild(stores, id)
	T.ok(n2 ~= nil and n2 ~= now and #stores.__children == #FL.stores, id .. " apply again: one store of that id in Map.Stores")
	-- undo: everything back
	res = run(id, "undo")
	local back = methods.FindFirstChild(stores, id)
	T.ok(type(res) == "string" and back == kept and methods.FindFirstChild(keptF, id) == nil, id .. " undo: the laser store is back in Map.Stores; nothing of it left in MXRemoved.Stores2 (" .. tostring(res):sub(1, 120) .. ")")
	if id == "summit1" then
		local pine = methods.FindFirstChild(Map.MXLand.PalmsEW, "Pine2")
		T.ok(pine ~= nil and pine:GetAttribute("Stores2Moved") == nil, "summit1 undo: the kerb pine is back where it stood")
	end
	res = run(id, "undo")
	T.ok(type(res) == "string" and res:find("left as it is", 1, true) ~= nil and methods.FindFirstChild(stores, id) == kept, id .. " undo again: the laser store is not this file's: left as it is")
	-- and built again for the next test of the place as a whole
	run(id, "apply")
end

-- a refused apply: something solid in the footprint
do
	local s = SITE.coral1
	run("coral1", "undo")
	local rock = part(folder(Map, "Props"), "Boulder", s.frame * CF.new(15, 3, -30), V3.new(4, 4, 4))
	local before = #waypoints
	local res = run("coral1", "apply")
	T.ok(type(res) == "string" and res:find("REFUSED, nothing changed", 1, true) ~= nil and res:find("Boulder", 1, true) ~= nil and #waypoints == before, "a boulder in the footprint: the apply refuses, names it, changes nothing")
	rock:Destroy()
	-- a prop missing from the place
	local shelf = methods.FindFirstChild(intake, "Shelf")
	shelf.Parent = nil
	res = run("coral1", "apply")
	T.ok(type(res) == "string" and res:find("REFUSED", 1, true) ~= nil and res:find("Shelf", 1, true) ~= nil, "a prop missing from ServerStorage: the apply refuses and names it")
	res = run("coral1", "dry")
	T.ok(type(res) == "string" and res:find("AN APPLY WOULD REFUSE", 1, true) ~= nil, "... and the dry run says so")
	shelf.Parent = intake
	res = run("coral1", "apply")
	T.ok(type(res) == "string" and res:find(" built: ", 1, true) ~= nil, "the prop back: built")
end
-- a lot built on for the first time (no store kept): the undo brings the lot's fill building back
do
	local s = SITE.neon1
	run("neon1", "undo") -- (the laser store is back)
	local stores = methods.FindFirstChild(Map, "Stores")
	methods.FindFirstChild(stores, "neon1"):Destroy()
	local fill = folder(folder(Map, "MXBuildings"), "FillNH")
	local b = new("Model")
	b.Name = "NH_208"
	part(b, "Block", s.frame * CF.new(0, 10, -30), V3.new(30, 20, 30))
	b.Parent = fill
	local res = run("neon1", "apply")
	local lots = methods.FindFirstChild(SS.MXRemoved, "BankLots")
	T.ok(type(res) == "string" and res:find(" built: ", 1, true) ~= nil and lots ~= nil and methods.FindFirstChild(lots, "NH_208") ~= nil, "a lot with its fill building still on it: the apply moves it to BankLots and builds")
	res = run("neon1", "undo")
	T.ok(methods.FindFirstChild(fill, "NH_208") ~= nil and methods.FindFirstChild(stores, "neon1") == nil, "... and with no store kept, the undo brings the fill building back and leaves no store")
end
local a2 = run(nil, "assets-undo")
T.ok(type(a2) == "string" and methods.FindFirstChild(RS.RoadsterAssets, "StoreProps") == nil, "assets-undo: the templates are gone")

print("  store        parts  kit  props(parts)  solid  boxes  spines  windows  lights   (stand-in kit and prop part counts)")
for _, r in FL.stores do
	local t = totals[r.id]
	if t then
		print(string.format("  %-12s %5d %4d  %3d (%3d)     %4d  %5d  %6d  %7d  %6d", r.id, t.parts, t.kit, t.placed, t.props, t.solid, t.boxes, t.spines, t.windows, t.lights))
	end
end
-- THE REAL API: every property name the two builders (and this test's stand-in place) wrote on a stand-in, and every
-- name read that the stand-in knew nothing of, against Roblox's own class list (tools/s1_fake.luau `api`)
do
	local badW, badR, readOnly = API.problems(API_ALLOW)
	local w, r, c = API.count()
	print(string.format("  the API (Roblox %s): %d names written, %d read unknown to the stand-in, on %d classes", API.version, w, r, c))
	T.ok(#badW == 0, "every property written exists on its class in Roblox (" .. table.concat(badW, ", ") .. ")")
	T.ok(#badR == 0, "every name read off an instance is a property of its class in Roblox (" .. table.concat(badR, ", ") .. ")")
	T.ok(#readOnly == 0, "no property written is one a script cannot write (" .. table.concat(readOnly, ", ") .. ")")
	local strangers = API.strangers()
	T.ok(#strangers == 0, "every class a stand-in was made of is a Roblox class (" .. table.concat(strangers, ", ") .. ")")
	if LIST_API then
		for _, line in API.list() do
			print("    " .. line)
		end
	end
end
local fails = T.done("s1_builder_test")
if fails > 0 then
	error("s1_builder_test failed")
end
