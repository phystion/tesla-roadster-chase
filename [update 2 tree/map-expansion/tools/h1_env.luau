--!nocheck
-- tools/h1_env.luau (contract H1, offline, Lune): a FAKE ROBLOX WORLD in which 78_citykit.lua's real Kit.build runs:
-- Lune's own Vector3 / CFrame / Color3, and stand-ins written here for instances (Model, Folder, Part, WedgePart,
-- CornerWedgePart, MeshPart, Texture, SurfaceAppearance: properties, children, Clone, PivotTo, ScaleTo, attributes),
-- Enum (Material by name: an unknown name errors, as Roblox's does), game / workspace / ServerStorage, and
-- ServerStorage.MapProps.Buildings.Prefab rebuilt from tools/h1_data/kit_modules.json (the dump: every module the kit
-- uses, its parts at their sizes and CFrames). Each fake module is put in the Prefab TURNED AND MOVED, its WorldPivot
-- somewhere else again (opts.scramble), so the kit must find each module's convention by its reference part, as it must
-- in the place where some instances carry other pivots (design C's corner).
--   local E = require("h1_env")   (from a script in tools/: luau.load with this file)
local fs = require("@lune/fs")
local serde = require("@lune/serde")
local roblox = require("@lune/roblox")
local V3, CF, C3 = roblox.Vector3, roblox.CFrame, roblox.Color3
local E = {}
E.MX = "C:/Users/physt/Desktop/Roblox Games/Fast Games/Roadster Escape/[update 2 tree/map-expansion/"

local BASEPARTS = { Part = true, WedgePart = true, CornerWedgePart = true, MeshPart = true }
local MATERIALS = {}
for _, n in { "Plastic", "SmoothPlastic", "Neon", "Wood", "WoodPlanks", "Marble", "Slate", "Concrete", "Granite", "Brick", "Pebble", "Cobblestone",
	"CorrodedMetal", "DiamondPlate", "Foil", "Metal", "Grass", "LeafyGrass", "Sand", "Fabric", "Snow", "Mud", "Ground", "Asphalt", "Salt", "Basalt",
	"CrackedLava", "Glacier", "Ice", "Limestone", "Pavement", "Rock", "Sandstone", "Glass", "ForceField", "Cardboard", "Carpet", "CeramicTiles",
	"ClayRoofTiles", "Leather", "Plaster", "RoofShingles", "Rubber" } do
	MATERIALS[n] = { Name = n, EnumType = "Material" }
end
local Enum = {
	Material = setmetatable({}, { __index = function(_, k)
		local m = MATERIALS[k]
		if not m then error(tostring(k) .. " is not a valid member of \"Enum.Material\"") end
		return m
	end }),
	SurfaceType = { Smooth = { Name = "Smooth" } },
	PartType = { Cylinder = { Name = "Cylinder" }, Block = { Name = "Block" }, Ball = { Name = "Ball" } },
}
E.Enum = E

local Inst = {}
local methods = {}
local count = 0
local function new(cls)
	local o = { __cls = cls, __props = { Name = cls }, __children = {}, __attrs = {}, __parent = nil }
	if BASEPARTS[cls] then
		o.__props.CFrame = CF.new()
		o.__props.Size = V3.new(4, 1, 2)
		o.__props.Anchored = false
		o.__props.CanCollide = true
		o.__props.CanQuery = true
		o.__props.CanTouch = true
		o.__props.CastShadow = true
		o.__props.Transparency = 0
		o.__props.Material = MATERIALS.Plastic
		o.__props.Color = C3.new(0.6, 0.6, 0.6)
	elseif cls == "Model" then
		o.__props.WorldPivot = nil
	end
	count += 1
	return setmetatable(o, Inst)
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
				if c == o then
					table.remove(list, i)
					break
				end
			end
		end
		o.__parent = v
		if v then table.insert(v.__children, o) end
		return
	end
	if type(v) == "number" and v ~= v then error("NaN written to " .. tostring(k) .. " of " .. tostring(o.__props.Name)) end
	if typeof(v) == "Vector3" and (v.X ~= v.X or v.Y ~= v.Y or v.Z ~= v.Z) then error("NaN Vector3 written to " .. tostring(k) .. " of " .. tostring(o.__props.Name)) end
	if typeof(v) == "CFrame" then
		local p = v.Position
		if p.X ~= p.X or p.Y ~= p.Y or p.Z ~= p.Z then error("NaN CFrame written to " .. tostring(o.__props.Name)) end
	end
	if k == "Size" and BASEPARTS[o.__cls] and (v.X < 0 or v.Y < 0 or v.Z < 0) then error("negative Size on " .. tostring(o.__props.Name)) end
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
local ISA = {
	BasePart = function(c) return BASEPARTS[c] == true end,
	PVInstance = function(c) return BASEPARTS[c] == true or c == "Model" end,
	Instance = function() return true end,
}
function methods.IsA(o, cls)
	if o.__cls == cls then return true end
	local f = ISA[cls]
	return f ~= nil and f(o.__cls)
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
	while x do
		table.insert(names, 1, x.__props.Name)
		x = x.__parent
	end
	return table.concat(names, ".")
end
function methods.Clone(o)
	local c = new(o.__cls)
	for k, v in o.__props do c.__props[k] = v end
	for k, v in o.__attrs do c.__attrs[k] = v end
	for _, ch in o.__children do
		local cc = methods.Clone(ch)
		cc.__parent = c
		table.insert(c.__children, cc)
	end
	return c
end
function methods.GetPivot(o)
	if BASEPARTS[o.__cls] then return o.__props.CFrame end
	return o.WorldPivot
end
function methods.PivotTo(o, cf)
	if BASEPARTS[o.__cls] then
		o.__props.CFrame = cf
		return
	end
	local delta = cf * o.WorldPivot:Inverse()
	for _, d in methods.GetDescendants(o) do
		if BASEPARTS[d.__cls] then d.__props.CFrame = delta * d.__props.CFrame end
	end
	o.__props.WorldPivot = cf
end
function methods.ScaleTo(o, s)
	local pv = o.WorldPivot
	for _, d in methods.GetDescendants(o) do
		if BASEPARTS[d.__cls] then
			local rel = pv:Inverse() * d.__props.CFrame
			local rot = rel - rel.Position
			d.__props.CFrame = pv * (CF.new(rel.Position * s) * rot)
			d.__props.Size = d.__props.Size * s
		end
	end
	o.__attrs.__scale = s
end
function methods.GetScale(o) return o.__attrs.__scale or 1 end
function methods.GetBoundingBox(o)
	local lo, hi = V3.new(math.huge, math.huge, math.huge), V3.new(-math.huge, -math.huge, -math.huge)
	for _, d in methods.GetDescendants(o) do
		if BASEPARTS[d.__cls] then
			local cf, h = d.__props.CFrame, d.__props.Size / 2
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
	end
	return CF.new((lo + hi) / 2), hi - lo
end

local Instance = { new = function(cls, parent)
	local o = new(cls)
	if parent then o.Parent = parent end
	return o
end }
E.Instance = Instance
E.Enum = Enum
E.count = function() return count end

-- the fake place: game.ServerStorage.MapProps.Buildings.Prefab from the dump; workspace
function E.world(opts)
	opts = opts or {}
	local game = new("DataModel")
	game.__props.Name = "game"
	local SS = new("ServerStorage")
	SS.__props.Name = "ServerStorage"
	SS.Parent = game
	local ws = new("Workspace")
	ws.__props.Name = "Workspace"
	ws.Parent = game
	local function folder(parent, name)
		local f = methods.FindFirstChild(parent, name)
		if f then return f end
		f = new("Folder")
		f.Name = name
		f.Parent = parent
		return f
	end
	local prefab = folder(folder(folder(SS, "MapProps"), "Buildings"), "Prefab")
	local data = serde.decode("json", fs.readFile(E.MX .. "tools/h1_data/kit_modules.json"))
	local k = 0
	for name, m in data.modules do
		k += 1
		local design, fold = string.match(m.from, "^([^%.]+)%.(.+)$")
		local parent = folder(folder(prefab, design), fold)
		local holder
		if m.kind == "loose" then
			holder = nil
		else
			holder = new("Model")
			holder.Name = name
		end
		-- a scramble per module: where the fake instance stands in its design, and its own pivot
		local place = CF.new()
		local pivotOff = CF.new()
		if opts.scramble then
			place = CF.new(30 + k * 7.3, 2.5 * (k % 5), -40 + k * 3.1) * CF.Angles(0, math.rad((k * 37) % 360), 0)
			pivotOff = CF.new(1.7 * (k % 3), 0.9, -2.2) * CF.Angles(0, math.rad((k * 53) % 360), 0)
		end
		for _, p in m.partsList do
			local part = new(p.c)
			part.Name = p.n
			part.Size = V3.new(p.s[1], p.s[2], p.s[3])
			local cf = CF.new(p.cf[1], p.cf[2], p.cf[3]) * CF.fromOrientation(math.rad(p.cf[4]), math.rad(p.cf[5]), math.rad(p.cf[6]))
			part.CFrame = place * cf
			part.Material = MATERIALS[p.mat] or MATERIALS.Plastic
			part.Color = C3.fromRGB(p.col[1], p.col[2], p.col[3])
			part.CanCollide = p.coll ~= false
			part.Transparency = p.tr or 0
			for _, kid in p.kids do
				if kid == "Texture" or kid == "SurfaceAppearance" or kid == "Decal" then
					local t = new(kid)
					t.Name = kid
					t.Parent = part
				end
			end
			if holder then
				part.Parent = holder
			else
				part.Parent = parent
			end
		end
		if holder then
			holder.__props.WorldPivot = place * pivotOff
			holder.Parent = parent
		end
	end
	-- the comparison prefab M is not in the dump as a model: the sample mode is not run offline
	game.GetService = function(_, name)
		if name == "ServerStorage" then return SS end
		if name == "Workspace" then return ws end
		error("no service " .. tostring(name))
	end
	return { game = game, workspace = ws, ServerStorage = SS, prefab = prefab, modules = data.modules }
end

-- 78_citykit.lua loaded offline in mode "lib", in a fake world (or none: the planner alone)
function E.kit(world)
	local luau = require("@lune/luau")
	local env = setmetatable({
		Vector3 = V3, CFrame = CF, Color3 = C3, Instance = Instance, Enum = Enum, typeof = typeof,
		game = world and world.game, workspace = world and world.workspace,
	}, { __index = getfenv(1) })
	local src = fs.readFile(E.MX .. "78_citykit.lua")
	return luau.load(src, { debugName = "78_citykit.lua", environment = env })(nil, "lib")
end

E.V3, E.CF, E.C3 = V3, CF, C3
return E
