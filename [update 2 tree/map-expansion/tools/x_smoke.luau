--!nocheck
-- Contract X (side roads), offline (Lune): A STAND-IN RUN of 68_rural_roads.lua and 68_rural_places.lua, every mode, in
-- a fake place: the real rural layout (layouts/rural.lua), the real ground (the dump's 32-stud grids of the four layouts'
-- terrain: tools/x_dump.luau), the trial road data (tools/x_net.luau's), and stand-ins for what Studio gives (instances,
-- rays at that ground, voxels of it, no parts in the way). It proves the code runs every path without an error and gives
-- the real counts (parts, lights, per kind) the builders' own "dry" prints in Studio, but for what only Studio knows
-- (what stands in the way; the house's real part count is set to 268, the towns' house's). Writes nothing in the project.
--   lune run x_smoke.luau <dump folder>
local fs = require("@lune/fs")
local process = require("@lune/process")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")
local M = require("./x_lib")
local V3, CF = roblox.Vector3, roblox.CFrame
local dump = process.args[1]

-- THE GROUND: the dump's grids (x_coverage.py's layout: X0 -19200, Z0 -10304, STEP 32, NX 1357, NZ 658)
local X0, Z0, STEP, NX, NZ = -19200, -10304, 32, 1357, 658
local hb = buffer.fromstring(fs.readFile(dump .. "/height32.f32"))
local lb = buffer.fromstring(fs.readFile(dump .. "/land32.f32"))
local function grid(b: buffer, x: number, z: number): number
	local fx, fz = (x - X0) / STEP, (z - Z0) / STEP
	local i0 = math.clamp(math.floor(fx), 0, NX - 2)
	local k0 = math.clamp(math.floor(fz), 0, NZ - 2)
	local u, v = fx - i0, fz - k0
	local function at(i: number, k: number): number return buffer.readf32(b, 4 * (k * NX + i)) end
	return (at(i0, k0) * (1 - u) + at(i0 + 1, k0) * u) * (1 - v) + (at(i0, k0 + 1) * (1 - u) + at(i0 + 1, k0 + 1) * u) * v
end
-- "bumps" (an argument): a rolling field over the whole ground, 6 up and down every 75 studs (slopes up to 25 %), so
-- every place, fence, rock and tree off the levelled yards stands on sloping ground
local BUMPS = table.find(process.args, "bumps") ~= nil
local function base(x: number, z: number): number
	local g = grid(hb, x, z)
	if BUMPS then g += 6 * math.sin(x / 24) * math.sin(z / 24) end
	return g
end
-- (the columns the builders wrote: their new top, 4-stud column by column; a paste back takes a box's out again). The
-- surface between column centres is the bilinear blend of the four columns round it (smooth terrain, as Studio draws
-- and collides it; a column's own height = its top cell's centre + 4 x its occupancy). AS IN STUDIO, a ray does not
-- see terrain written since the last frame: the voxels (`written`, what ReadVoxelChannels reads) change at once, what
-- rays hit only at the next task.wait() (`stale`: the columns written since, each with what a ray still sees there)
local written, stale = {}, {}
local NONE = {}
local function voxelH(i: number, k: number): number
	local w = written[i * 65536 + k]
	if w then return w end
	return base(i * 4 + 2, k * 4 + 2)
end
local function rayH(i: number, k: number): number
	local s = stale[i * 65536 + k]
	if s ~= nil then return if s == NONE then base(i * 4 + 2, k * 4 + 2) else s end
	return voxelH(i, k)
end
local function setColumn(key: number, h: number?)
	if stale[key] == nil then stale[key] = written[key] or NONE end
	written[key] = h
end
local function topAt(colH: any, x: number, z: number): number
	local fx, fz = (x - 2) / 4, (z - 2) / 4
	local i0, k0 = math.floor(fx), math.floor(fz)
	local u, v = fx - i0, fz - k0
	return (colH(i0, k0) * (1 - u) + colH(i0 + 1, k0) * u) * (1 - v) + (colH(i0, k0 + 1) * (1 - u) + colH(i0 + 1, k0 + 1) * u) * v
end
local function groundAt(x: number, z: number): number return topAt(voxelH, x, z) end -- (the voxels: the truth)
local function rayGroundAt(x: number, z: number): number return topAt(rayH, x, z) end -- (what a ray hits)
local function nextFrame()
	table.clear(stale)
end
local SEA = -3

-- A STAND-IN INSTANCE: names, parents, children, properties, attributes, tags, the methods the builders call
local Methods = {}
local Class = {}
local IS = { Part = { BasePart = true, Part = true }, WedgePart = { BasePart = true, WedgePart = true }, MeshPart = { BasePart = true }, Model = { Model = true, PVInstance = true },
	Folder = { Folder = true }, PointLight = { Light = true }, SpotLight = { Light = true }, TerrainRegion = { TerrainRegion = true }, Terrain = { Terrain = true, BasePart = true } }
local function new(className: string, name: string?): any
	local o = { __props = { ClassName = className, Name = name or className }, __children = {}, __attrs = {}, __tags = {} }
	return setmetatable(o, Class)
end
Class.__index = function(o: any, k: string): any
	local m = Methods[k]
	if m then return m end
	local v = rawget(o, "__props")[k]
	if v ~= nil then return v end
	if k == "Position" then
		local cf = rawget(o, "__props").CFrame
		return if cf then cf.Position else V3.zero
	end
	for _, c in rawget(o, "__children") do
		if c.Name == k then return c end
	end
	return nil
end
Class.__newindex = function(o: any, k: string, v: any)
	local props = rawget(o, "__props")
	if k == "Parent" then
		local old = props.Parent
		if old then
			local list = rawget(old, "__children")
			for i, c in list do
				if c == o then
					table.remove(list, i)
					break
				end
			end
		end
		props.Parent = v
		if v then table.insert(rawget(v, "__children"), o) end
	else
		props[k] = v
	end
end
Class.__tostring = function(o: any): string return o:GetFullName() end
function Methods.GetChildren(o: any): { any } return table.clone(rawget(o, "__children")) end
function Methods.GetDescendants(o: any): { any }
	local out = {}
	local function walk(x: any)
		for _, c in rawget(x, "__children") do
			table.insert(out, c)
			walk(c)
		end
	end
	walk(o)
	return out
end
function Methods.FindFirstChild(o: any, name: string): any
	for _, c in rawget(o, "__children") do
		if c.Name == name then return c end
	end
	return nil
end
function Methods.FindFirstAncestor(o: any, name: string): any
	local p = o.Parent
	while p do
		if p.Name == name then return p end
		p = p.Parent
	end
	return nil
end
function Methods.FindFirstAncestorOfClass(o: any, cls: string): any
	local p = o.Parent
	while p do
		if p.ClassName == cls then return p end
		p = p.Parent
	end
	return nil
end
function Methods.IsA(o: any, cls: string): boolean
	local s = IS[o.ClassName]
	return o.ClassName == cls or (s ~= nil and s[cls] == true) or cls == "Instance"
end
function Methods.IsDescendantOf(o: any, x: any): boolean
	local p = o.Parent
	while p do
		if p == x then return true end
		p = p.Parent
	end
	return false
end
function Methods.GetFullName(o: any): string
	local names = {}
	local p = o
	while p do
		table.insert(names, 1, p.Name)
		p = p.Parent
	end
	return table.concat(names, ".")
end
function Methods.SetAttribute(o: any, k: string, v: any) rawget(o, "__attrs")[k] = v end
function Methods.GetAttribute(o: any, k: string): any return rawget(o, "__attrs")[k] end
function Methods.AddTag(o: any, t: string) rawget(o, "__tags")[t] = true end
function Methods.HasTag(o: any, t: string): boolean return rawget(o, "__tags")[t] == true end
function Methods.Destroy(o: any) o.Parent = nil end
function Methods.Clone(o: any): any
	local c = new(o.ClassName, o.Name)
	for k, v in rawget(o, "__props") do
		if k ~= "Parent" then rawget(c, "__props")[k] = v end
	end
	for k, v in rawget(o, "__attrs") do rawget(c, "__attrs")[k] = v end
	for k, v in rawget(o, "__tags") do rawget(c, "__tags")[k] = v end
	rawset(c, "__pivot", rawget(o, "__pivot"))
	for _, ch in rawget(o, "__children") do ch:Clone().Parent = c end
	return c
end
function Methods.GetPivot(o: any): any
	local p = rawget(o, "__pivot") or rawget(o, "__props").WorldPivot
	if p then return p end
	-- (as in Studio: a model whose pivot was never set pivots on its bounding box's middle)
	if o.ClassName == "Model" then return (o:GetBoundingBox()) end
	return CF.new()
end
function Methods.PivotTo(o: any, cf: any)
	local old = o:GetPivot()
	local delta = cf * old:Inverse()
	for _, d in o:GetDescendants() do
		local p = rawget(d, "__props")
		if p.CFrame then p.CFrame = delta * p.CFrame end
	end
	rawset(o, "__pivot", cf)
end
function Methods.ScaleTo(o: any, s: number)
	local pv = o:GetPivot()
	for _, d in o:GetDescendants() do
		local p = rawget(d, "__props")
		if p.Size then p.Size = p.Size * s end
		if p.CFrame then
			local rel = pv:ToObjectSpace(p.CFrame)
			p.CFrame = pv * (CF.new(rel.Position * s) * rel.Rotation)
		end
	end
end
function Methods.GetBoundingBox(o: any): (any, any)
	local lo, hi = V3.new(math.huge, math.huge, math.huge), V3.new(-math.huge, -math.huge, -math.huge)
	for _, d in o:GetDescendants() do
		local p = rawget(d, "__props")
		if p.CFrame and p.Size then
			local h = p.Size / 2
			lo = lo:Min(p.CFrame.Position - V3.new(h.Magnitude, h.Magnitude, h.Magnitude) * 0.6)
			hi = hi:Max(p.CFrame.Position + V3.new(h.Magnitude, h.Magnitude, h.Magnitude) * 0.6)
		end
	end
	if lo.X == math.huge then return CF.new(), V3.zero end
	return CF.new((lo + hi) / 2), hi - lo
end
local function vmin(a: any, b: any): any return V3.new(math.min(a.X, b.X), math.min(a.Y, b.Y), math.min(a.Z, b.Z)) end
local function vmax(a: any, b: any): any return V3.new(math.max(a.X, b.X), math.max(a.Y, b.Y), math.max(a.Z, b.Z)) end
function Methods.GetBoundingBox(o: any): (any, any)
	local lo, hi = V3.new(math.huge, math.huge, math.huge), V3.new(-math.huge, -math.huge, -math.huge)
	for _, d in o:GetDescendants() do
		local p = rawget(d, "__props")
		if p.CFrame and p.Size then
			local h = p.Size / 2
			for _, s in { V3.new(1, 1, 1), V3.new(-1, 1, 1), V3.new(1, -1, 1), V3.new(1, 1, -1), V3.new(-1, -1, 1), V3.new(-1, 1, -1), V3.new(1, -1, -1), V3.new(-1, -1, -1) } do
				local w = p.CFrame:PointToWorldSpace(h * s)
				lo = vmin(lo, w)
				hi = vmax(hi, w)
			end
		end
	end
	if lo.X == math.huge then return CF.new(), V3.zero end
	return CF.new((lo + hi) / 2), hi - lo
end

-- THE FAKE PLACE
local game = new("DataModel", "game")
local workspace = new("Workspace", "Workspace")
workspace.Parent = game
local Terrain = new("Terrain", "Terrain")
Terrain.Parent = workspace
local map = new("Folder", "Map")
map.Parent = workspace
for _, n in { "Roads", "MXLand", "MXBuildings" } do new("Folder", n).Parent = map end
local roads = map.Roads
new("Folder", "MXRural").Parent = roads
-- (the game's own pad, as TrackKit's Pieces.boost lays it for build/map/loopboosts.lua: a Model, its plate BoostPad
-- 20 x 0.12 x 26 0.01 over the surface (tag RaceBoost, MaxAngle 60), six Chevron parts 1.3 x 0.1 x 10.7 over it; here
-- standing at (1990, 0.4, -185) looking -x, as CoastNorthStrip's does)
local lb2 = new("Folder", "LoopBoosts")
lb2.Parent = map
do
	local m = new("Model", "CoastNorthStrip")
	m:SetAttribute("Loop", "Workspace.Map.CityStunts.CoastNorthStrip.Loop")
	local surf = CF.fromMatrix(V3.new(1990, 0.4, -185), V3.new(0, 0, -1), V3.new(0, 1, 0), V3.new(1, 0, 0)) -- (LookVector -x)
	local plate = new("Part", "BoostPad")
	plate.Size, plate.CFrame = V3.new(20, 0.12, 26), surf * CF.new(0, 0.07, 0)
	plate.Anchored, plate.CanCollide, plate.CanTouch = true, false, false
	plate:SetAttribute("MaxAngle", 60)
	plate:AddTag("RaceBoost")
	plate.Parent = m
	for k = 0, 2 do
		for _, sx in { -1, 1 } do
			local c = new("Part", "Chevron")
			local tipZ = -13 + 3 + k * 20 / 3
			c.Size = V3.new(1.3, 0.1, 10.7)
			c.CFrame = surf * CF.new(sx * 3.6, 0.16, tipZ + 3) * CF.Angles(0, sx * 0.55, 0)
			c.Anchored = true
			c.Parent = m
		end
	end
	m.Parent = lb2
end
local coast = new("Folder", "Coast")
coast.Parent = map
local umb = new("Model", "BeachUmbrella")
umb.Parent = coast
local up = new("Part", "UmbrellaPole")
up.Size, up.CFrame = V3.new(0.4, 8, 0.4), CF.new(0, 4, 0)
up.Parent = umb
local SS = new("Folder", "ServerStorage")
SS.Parent = game
local RS = new("Folder", "ReplicatedStorage")
RS.Parent = game
local shared = new("Folder", "Shared")
shared.Parent = RS
new("ModuleScript", "RoadNetwork").Parent = shared
local kit = new("Folder", "MXKit")
kit.Parent = SS
local house = new("Model", "House")
house.Parent = kit
rawset(house, "__pivot", CF.new())
house:SetAttribute("Width", 62.5)
house:SetAttribute("Depth", 73.75)
house:SetAttribute("Height", 36)
local siding = new("Folder", "Color")
siding.Parent = house
for i = 1, 268 do
	local p = new("Part", "P" .. i)
	p.Size, p.CFrame = V3.new(4, 4, 4), CF.new(0, 2, 0)
	p.Parent = if i <= 40 then siding else house
end
local props = new("Folder", "MapProps")
props.Parent = SS
local fall = new("Folder", "Fall")
fall.Parent = props
local np = new("Folder", "NorthPole")
np.Parent = props
for _, nm in { "Tree1", "Tree3", "Palm", "Pine1", "Pine2" } do
	local m = new("Model", nm)
	m.Parent = if string.sub(nm, 1, 4) == "Pine" then np else fall
	rawset(m, "__pivot", CF.new())
	for _, pn in { "Trunk", "Foliage" } do
		local p = new("Part", pn)
		p.Size, p.CFrame = V3.new(4, 30, 4), CF.new(0, 15, 0)
		p.Parent = m
	end
end
local services = { ServerStorage = SS, CollectionService = {}, HttpService = {}, ReplicatedStorage = RS }
function services.CollectionService.AddTag(_, o, t) o:AddTag(t) end
function services.CollectionService.HasTag(_, o, t) return o:HasTag(t) end
function services.HttpService.JSONEncode(_, v)
	local n = 0
	for _, list in v do n += #list end
	return ("<json of %d samples>"):format(n)
end
function Methods.GetService(o: any, name: string): any return services[name] end
rawset(game, "__props", rawget(game, "__props"))

-- rays at the ground (the terrain only, as the builders' rays are: Include Terrain); the water when asked
local rays = 0
function Methods.Raycast(o: any, origin: any, dir: any, params: any): any
	rays += 1
	local x, z = origin.X, origin.Z
	local g = rayGroundAt(x, z) -- (what a ray hits: last frame's terrain)
	if params and params.IgnoreWater == false and grid(lb, x, z) > 0 and SEA > g then
		return { Position = V3.new(x, SEA, z), Material = roblox.Enum.Material.Water, Instance = Terrain }
	end
	if origin.Y < g then return nil end
	return { Position = V3.new(x, g, z), Material = roblox.Enum.Material.Grass, Instance = Terrain }
end
function Methods.GetPartBoundsInBox(o: any, cf: any, size: any, params: any): { any } return {} end
-- voxels of that ground (occupancy = clamp((h - centre) / 4, 0, 1))
local voxelsRead, voxelsWritten, copies = 0, 0, 0
function Methods.ReadVoxelChannels(o: any, region: any, res: number, channels: any): any
	local corner = region.CFrame.Position - region.Size / 2
	local sx, sy, sz = region.Size.X // 4, region.Size.Y // 4, region.Size.Z // 4
	local out = { SolidMaterial = {}, SolidOccupancy = {}, LiquidOccupancy = {} }
	for ix = 1, sx do
		out.SolidMaterial[ix], out.SolidOccupancy[ix], out.LiquidOccupancy[ix] = {}, {}, {}
		local x = corner.X + 4 * ix - 2
		for iy = 1, sy do
			out.SolidMaterial[ix][iy], out.SolidOccupancy[ix][iy], out.LiquidOccupancy[ix][iy] = {}, {}, {}
		end
		for iz = 1, sz do
			local z = corner.Z + 4 * iz - 2
			local h = groundAt(x, z)
			for iy = 1, sy do
				local y = corner.Y + 4 * iy - 2
				local occ = math.clamp((h - y) / 4, 0, 1)
				out.SolidOccupancy[ix][iy][iz] = occ
				out.SolidMaterial[ix][iy][iz] = if occ > 0 then roblox.Enum.Material.Grass else roblox.Enum.Material.Air
				out.LiquidOccupancy[ix][iy][iz] = 0
			end
		end
	end
	voxelsRead += sx * sy * sz
	return out
end
-- (the materials terrain takes: a part's material in a voxel is an error in Studio)
local TERRAIN_OK = {}
for _, n in { "Air", "Asphalt", "Basalt", "Brick", "Cobblestone", "Concrete", "CrackedLava", "Glacier", "Grass", "Ground", "Ice", "LeafyGrass", "Limestone", "Mud", "Pavement",
	"Rock", "Salt", "Sand", "Sandstone", "Slate", "Snow", "WoodPlanks", "Water" } do
	TERRAIN_OK[n] = true -- (by name: an enum item is not one value each time it is read)
end
-- ("watch=x,z": every read and write of that column printed)
local WATCH
for _, a in process.args do
	local wx, wz = string.match(a, "^watch=([%-%d%.]+),([%-%d%.]+)$")
	if wx then WATCH = math.floor(tonumber(wx) / 4) * 65536 + math.floor(tonumber(wz) / 4) end
end
local writes = 0
function Methods.WriteVoxelChannels(o: any, region: any, res: number, v: any)
	writes += 1
	local sx, sy, sz = region.Size.X // 4, region.Size.Y // 4, region.Size.Z // 4
	if WATCH then
		local corner = region.CFrame.Position - region.Size / 2
		local wi, wk = WATCH // 65536, WATCH % 65536
		if wk >= 32768 then wk -= 65536; wi += 1 end
		local ix, iz = (wi * 4 + 2 - corner.X + 2) / 4, (wk * 4 + 2 - corner.Z + 2) / 4
		if ix >= 1 and ix <= sx and iz >= 1 and iz <= sz then
			local top = "none"
			for iy = sy, 1, -1 do
				local occ = v.SolidOccupancy[ix][iy][iz]
				if occ > 0 then
					top = ("%.2f"):format(corner.Y + 4 * iy - 2 + 4 * occ)
					break
				end
			end
			print(("  [watch] write #%d: region y %.0f .. %.0f, x %.0f .. %.0f, z %.0f .. %.0f; the column's top %s (it stood %s)"):format(writes, corner.Y, corner.Y + region.Size.Y,
				corner.X, corner.X + region.Size.X, corner.Z, corner.Z + region.Size.Z, top, tostring(written[WATCH])))
		end
	end
	assert(#v.SolidOccupancy == sx and #v.SolidOccupancy[1] == sy and #v.SolidOccupancy[1][1] == sz, "the voxels' shape")
	local corner = region.CFrame.Position - region.Size / 2
	for ix = 1, sx do
		for iy = 1, sy do
			for iz = 1, sz do
				local m = v.SolidMaterial[ix][iy][iz]
				assert(TERRAIN_OK[m.Name], "a material terrain does not take: " .. tostring(m))
			end
		end
	end
	for ix = 1, sx do
		for iz = 1, sz do
			for iy = sy, 1, -1 do
				local occ = v.SolidOccupancy[ix][iy][iz]
				if occ > 0 then
					local x, z = corner.X + 4 * ix - 2, corner.Z + 4 * iz - 2
					setColumn(math.floor(x / 4) * 65536 + math.floor(z / 4), corner.Y + 4 * iy - 2 + 4 * occ)
					break
				end
			end
		end
	end
	voxelsWritten += 1
end
-- (a copy keeps every column of its box as it stands: its top, or none written; pasted back, each column is set to
-- that again: copies pasted newest first restore the ground before the first)
function Methods.CopyRegion(o: any, r: any): any
	copies += 1
	local tr = new("TerrainRegion", "Copy")
	local snap = {}
	for cx = r.Min.X, r.Max.X do
		for cz = r.Min.Z, r.Max.Z do
			local key = cx * 65536 + cz
			snap[key] = written[key] or NONE
		end
	end
	rawset(tr, "__snap", snap)
	tr.SizeInCells = roblox.Vector3int16.new(r.Max.X - r.Min.X + 1, r.Max.Y - r.Min.Y + 1, r.Max.Z - r.Min.Z + 1)
	return tr
end
function Methods.PasteRegion(o: any, tr: any, corner: any, empty: boolean)
	local snap = rawget(tr, "__snap")
	if not snap then return end
	for key, v in snap do
		local want = if v == NONE then nil else v
		if written[key] ~= want then setColumn(key, want) end
	end
end

-- the environment's types
local Region3 = {}
function Region3.new(a: any, b: any): any
	local r = { CFrame = CF.new((a + b) / 2), Size = b - a }
	function r.ExpandToGrid(self: any, res: number): any
		local lo = self.CFrame.Position - self.Size / 2
		local hi = self.CFrame.Position + self.Size / 2
		local l2 = V3.new(math.floor(lo.X / res) * res, math.floor(lo.Y / res) * res, math.floor(lo.Z / res) * res)
		local h2 = V3.new(math.ceil(hi.X / res) * res, math.ceil(hi.Y / res) * res, math.ceil(hi.Z / res) * res)
		return Region3.new(l2, h2)
	end
	return r
end
local function params(): any return { FilterDescendantsInstances = {} } end
local Random = {}
function Random.new(seed: number): any
	local s = (seed or 1) % 2147483647
	local r = {}
	local function nxt(): number
		s = (s * 48271) % 2147483647
		return s / 2147483647
	end
	function r.NextNumber(_, a: number?, b: number?): number
		local u = nxt()
		if a == nil then return u end
		return a + (b - a) * u
	end
	function r.NextInteger(_, a: number, b: number): number return a + math.floor(nxt() * (b - a + 1) - 1e-9) end
	return r
end
-- (this Lune's CFrame.lookAt and CFrame.new(at, to) return the rotation transposed: a panel looked along its fence
-- line comes out turned off it and level, 2026-11-22. Studio's follow the rule Look = (to - at).Unit, Right = Look x
-- up, Up = Right x Look: so the builders here get that rule, built on CFrame.fromMatrix, which this Lune has right)
local function lookAt(at: any, to: any, up: any?): any
	local look = (to - at).Unit
	local right = look:Cross(up or V3.new(0, 1, 0))
	if right.Magnitude < 1e-6 then right = look:Cross(V3.new(0, 0, -1)) end
	right = right.Unit
	return CF.fromMatrix(at, right, right:Cross(look), -look)
end
local CFrameFixed = setmetatable({
	lookAt = lookAt,
	new = function(...)
		local a, b = ...
		if select("#", ...) == 2 and typeof(a) == "Vector3" and typeof(b) == "Vector3" then return lookAt(a, b) end
		return CF.new(...)
	end,
}, { __index = CF })
do
	local c = CFrameFixed.lookAt(V3.new(0, 0, 0), V3.new(6, 0.25, 2))
	assert((c.LookVector - V3.new(6, 0.25, 2).Unit).Magnitude < 1e-5 and math.abs(c.RightVector.Y) < 1e-6, "the stand-in's lookAt")
end
local function env(): any
	local G = { MX_WATCH = WATCH }
	local e = setmetatable({
		game = game, workspace = workspace, Instance = { new = function(cls: string) return new(cls) end }, Vector3 = V3, CFrame = CFrameFixed, Color3 = roblox.Color3, Enum = roblox.Enum,
		Region3 = Region3, Region3int16 = roblox.Region3int16, Vector3int16 = roblox.Vector3int16, RaycastParams = { new = params }, OverlapParams = { new = params }, Random = Random,
		task = { spawn = function(f, ...) f(...) end, wait = function() nextFrame() end }, _G = G,
		require = function(_) return M.roads(dump .. "/RoadNetwork_rural_trial.lua") end,
		typeof = function(v: any): string
			if type(v) == "table" and getmetatable(v) == Class then return "Instance" end
			return typeof(v)
		end,
	}, { __index = _G })
	return e, G
end

-- THE FAKE C and L (city2/common.lua's and build/map/lib.lua's, what the two builders call)
local W = M.load("rural")
local L = {}
local DEFAULTS = { Anchored = true, CanTouch = false }
function L.part(p: any, cls: string?): any
	local o = new(cls or "Part")
	for k, v in DEFAULTS do o[k] = v end
	for k, v in p do
		if k ~= "Parent" and k ~= "Tags" then o[k] = v end
	end
	for _, t in p.Tags or {} do o:AddTag(t) end
	assert(p.Size and p.CFrame, "a part with no size or place: " .. tostring(p.Name))
	assert(p.Material, "a part with no material (an Enum.Material that does not exist?): " .. tostring(p.Name))
	o.Parent = p.Parent
	return o
end
function L.deco(p: any, cls: string?): any
	p.CanCollide, p.CanQuery = false, false
	return L.part(p, cls)
end
function L.folder(parent: any, name: string, clear: boolean?): any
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
function L.model(parent: any, name: string): any
	local m = new("Model", name)
	m.Parent = parent
	return m
end
function L.place(proto: any, pos: any, yaw: number, scale: number?, parent: any): any
	local m = proto:Clone()
	if scale and scale ~= 1 then m:ScaleTo(scale) end
	m:PivotTo(CF.new(pos) * CF.Angles(0, yaw, 0))
	m.Parent = parent
	return m
end
L.EMBED = { Tree1 = 0.5, Tree3 = 0.5, Palm = 0.4, Pine1 = 0.5, Pine2 = 0.5 }
L.C = { Fall = { roblox.Color3.new(0.8, 0.4, 0.1), roblox.Color3.new(0.7, 0.5, 0.1) }, DarkMetal = roblox.Color3.new(0.2, 0.2, 0.2), Lamp = roblox.Color3.new(1, 0.9, 0.7) }
local C = { map = map, rootName = "MXRural", tag = "rural", label = "MX Rural", region = "rural" }
function C.world(): any return W end
function C.lib(): any return L end
function C.waypoint(_) end
function C.groundY(x: number, z: number, _from: number?): number? return rayGroundAt(x, z) end -- (city2/common.lua's is a ray)
function C.removed(name: string): any return L.folder(L.folder(SS, "MXRemoved"), name) end
function C.takeOut(inst: any, name: string)
	inst:SetAttribute("MXParent", inst.Parent:GetFullName())
	inst.Parent = C.removed(name)
end
function C.putBack(inst: any) inst.Parent = map end
function C.city2(path: string, o: any): string return "(stand-in: city2/" .. path .. " not run)" end
function C.lamp(parent: any, gnd: any, inward: any, o: any): any
	local m = new("Model", (o and o.name) or "HighwayLamp")
	-- (the pole as city2/common.lua's: a cylinder h + sink long, its foot `sink` under gnd)
	local h, sink = (o and o.height) or 30, (o and o.sink) or 1
	L.part({ Name = "Pole", Shape = roblox.Enum.PartType.Cylinder, Size = V3.new(h + sink, 0.9, 0.9), CFrame = CF.new(gnd + V3.new(0, (h - sink) / 2, 0)) * CF.Angles(0, 0, math.pi / 2),
		Material = roblox.Enum.Material.Metal, Parent = m })
	for _, n in { "Head", "Glow" } do
		L.part({ Name = n, Size = V3.new(1, 1, 1), CFrame = CF.new(gnd + V3.new(0, h, 0)), Material = roblox.Enum.Material.Metal, Parent = m })
	end
	new("SpotLight").Parent = m.Glow
	m.Parent = parent
	return m
end
local function count(x: any): (number, number)
	local p, l = 0, 0
	for _, d in x:GetDescendants() do
		if d:IsA("BasePart") then p += 1 elseif d:IsA("Light") then l += 1 end
	end
	return p, l
end

local function run(file: string, mode: string): any
	local src = string.gsub(fs.readFile(M.WORK .. file), "\r", "")
	local e, G = env()
	local fn = luau.load(src, { debugName = file, environment = e })
	local t0 = os.clock()
	local res = table.pack(fn(C, mode))
	return res, G, os.clock() - t0
end
local fails = 0
local function try(file: string, mode: string, stateKey: string?)
	local ok, res, G, secs = pcall(function()
		local r, g, s = run(file, mode)
		return r, g, s
	end)
	if not ok then
		fails += 1
		print(("FAIL %s %s: %s"):format(file, mode, tostring(res)))
		return
	end
	local st = stateKey and G[stateKey]
	if st and st.err then
		fails += 1
		print(("FAIL %s %s: %s"):format(file, mode, st.err))
	end
	local text = if st and st.report then st.report else tostring(res[1])
	print(("%s %s (%.1f s): %s"):format(file, mode, secs, string.sub(text, 1, 1400)))
	return st
end
-- THE END PADS ("pads"): each end road's pad laid as city2/40_roads.lua lays it (level, its top 0.03 under the deck at
-- the end), then tilted by "pads"; its top's height against the deck's at 0, 4, 8, 12 studs back from the end, before
-- and after (want -0.03 after), and "pads-undo" puts them back level
do
	local root = map.Roads.MXRural
	local THICK = 2
	for _, r in W.Roads do
		if r.finish[1] == "end" then
			local f = new("Folder", r.name)
			f.Parent = root
			local e = r.pts[#r.pts] + V3.new(0, W.TOP, 0)
			L.part({ Name = "EndPad", Shape = roblox.Enum.PartType.Cylinder, Size = V3.new(THICK, 28, 28),
				CFrame = CF.new(e.X, e.Y - THICK / 2 - 0.03, e.Z) * CF.Angles(0, 0, math.pi / 2), Material = roblox.Enum.Material.Concrete, Parent = f })
		end
	end
	-- (per pad: the highest and lowest of its top's height against the deck's, 0 .. 12 back from the end; whether its
	-- last piece climbs to the end)
	local function measure(): { any }
		local out = {}
		for _, r in W.Roads do
			if r.finish[1] ~= "end" then continue end
			local pad = root[r.name].EndPad
			local m = #r.pts
			local a, b = r.pts[m - 1] + V3.new(0, W.TOP, 0), r.pts[m] + V3.new(0, W.TOP, 0)
			local d = (b - a).Unit
			local U = pad.CFrame.RightVector
			if U.Y < 0 then U = -U end
			local Q = pad.CFrame.Position + U * (pad.Size.X / 2)
			local hi, lo = -math.huge, math.huge
			for _, back in { 0, 4, 8, 12 } do
				local P = b - d * back
				local y = Q.Y - (U.X * (P.X - Q.X) + U.Z * (P.Z - Q.Z)) / U.Y
				hi, lo = math.max(hi, y - P.Y), math.min(lo, y - P.Y)
			end
			table.insert(out, { name = r.name, climbs = d.Y > 0.0005, hi = hi, lo = lo, cf = pad.CFrame })
		end
		return out
	end
	local before = measure()
	try("68_rural_roads.lua", "pads")
	local after = measure()
	local nUp, nLevel, stepWas, worstUp, worstLevel = 0, 0, -math.huge, 0, -math.huge
	for i, p in after do
		local p0 = before[i]
		if p.climbs then
			nUp += 1
			stepWas = math.max(stepWas, p0.hi + 0.03)
			worstUp = math.max(worstUp, math.abs(p.hi + 0.03), math.abs(p.lo + 0.03))
		else
			nLevel += 1
			worstLevel = math.max(worstLevel, p.hi)
			if p.cf ~= p0.cf then
				fails += 1
				print(("FAIL: %s's pad was turned, its deck does not climb to the end"):format(p.name))
			end
		end
	end
	print(("end pads: %d on a deck climbing to the end (the level pad stood up to %.3f over the deck behind it; tilted: %.4f off -0.03 at most), %d level or falling (stay level, their top at most %.3f against the deck behind)"):format(
		nUp, stepWas, worstUp, nLevel, worstLevel))
	if worstUp > 0.005 then
		fails += 1
		print("FAIL: a tilted end pad's top is not 0.03 under its deck")
	end
	if worstLevel > -0.025 then
		fails += 1
		print("FAIL: a level end pad stands over its deck")
	end
	try("68_rural_roads.lua", "pads-undo")
	for i, p in measure() do
		if p.cf ~= before[i].cf then
			fails += 1
			print(("FAIL: pads-undo did not put %s's pad back"):format(p.name))
		end
	end
	for _, f in root:GetChildren() do f:Destroy() end
end
try("68_rural_roads.lua", "heights")
try("68_rural_roads.lua", "dry")
-- ("quick": the roads' ground left as it is, the places built on it: a faster try of the places alone)
local QUICK = table.find(process.args, "quick") ~= nil
if table.find(process.args, "all") then try("68_rural_roads.lua", "grade-dry", "MX_RuralRoads") end
if not QUICK then try("68_rural_roads.lua", "grade", "MX_RuralRoads") end
nextFrame()

-- GROUND OVER THIS REGION'S DECKS (68_rural_roads.lua "check"'s test on the stand-in's ground: along every piece every 8
-- studs, at its middle and 13 each side, the ground at or over the deck's top - 0.05)
local function overDecks(): (number, string)
	local cnt, first = 0, ""
	for _, ch in W.Chains do
		local pts = ch.pts
		local arc = { 0 }
		for i = 2, #pts do arc[i] = arc[i - 1] + (V3.new(pts[i].X, 0, pts[i].Z) - V3.new(pts[i - 1].X, 0, pts[i - 1].Z)).Magnitude end
		local lo, hi = ch.trim0 or 0, arc[#pts] - (ch.trim1 or 0)
		for i = 1, #pts - 1 do
			local a, b = pts[i], pts[i + 1]
			local len = arc[i + 1] - arc[i]
			if len < 0.01 then continue end
			local u = V3.new(b.X - a.X, 0, b.Z - a.Z).Unit
			local r = V3.new(-u.Z, 0, u.X)
			for s = 4, len - 4, 8 do
				if arc[i] + s < lo + 2 or arc[i] + s > hi - 2 then continue end
				local p = a:Lerp(b, s / len)
				local top = p.Y + W.TOP
				for _, side in { 0, W.HALF - 1, -(W.HALF - 1) } do
					local q = p + r * side
					local g = groundAt(q.X, q.Z)
					if g >= top - 0.05 then
						cnt += 1
						if first == "" then first = (" (the first: %s at (%.0f, %.0f), %.2f over its top)"):format(ch.name, q.X, q.Z, g - top) end
					end
				end
			end
		end
	end
	return cnt, first
end
-- (the coordinator's two spots over MillRoad's deck, (5127, -1972) and (5130, -1964): set up again here, 0.3 over the
-- deck, before the places are built, as the ground stood when their boxes were first kept. `overBase`: the samples
-- over a deck before them, the stand-in's own grading's (outside every place's box): the places may add none and must
-- take the two spots away)
local overBase = overDecks()
local injected = {}
do
	for _, ch in W.Chains do
		if ch.name ~= "MillRoad" then continue end
		for _, spot in { V3.new(5127, 0, -1972), V3.new(5130, 0, -1964) } do
			local best, top = math.huge, nil
			for i = 1, #ch.pts - 1 do
				local a, b = ch.pts[i], ch.pts[i + 1]
				local ab = V3.new(b.X - a.X, 0, b.Z - a.Z)
				local f = math.clamp(V3.new(spot.X - a.X, 0, spot.Z - a.Z):Dot(ab) / math.max(ab:Dot(ab), 1e-6), 0, 1)
				local q = a:Lerp(b, f)
				local d = (V3.new(q.X, 0, q.Z) - spot).Magnitude
				if d < best then best, top = d, q.Y + W.TOP end
			end
			if top and best < W.HALF then
				for i = math.floor(spot.X / 4) - 1, math.floor(spot.X / 4) + 1 do
					for k = math.floor(spot.Z / 4) - 1, math.floor(spot.Z / 4) + 1 do
						setColumn(i * 65536 + k, top + 0.3)
						injected[i * 65536 + k] = true
					end
				end
			end
		end
	end
	nextFrame()
end
local over0, first0 = overDecks()
local nInj = 0
for _ in injected do nInj += 1 end
print(("ground over the decks before the places: %d samples%s (%d of them before the %d columns set up over MillRoad's deck)"):format(over0, first0, overBase, nInj))
local dry = try("68_rural_places.lua", "dry", "MX_RuralPlaces")
local built = try("68_rural_places.lua", "apply", "MX_RuralPlaces")
-- (where the builder's own ground and the voxels part: the columns it says it wrote against the voxels' tops)
do
	local bw = built and built.written or {}
	local nDiff, worst, wkey = 0, 0, nil
	for key, h in bw do
		local v = written[key]
		local d = if v then math.abs(v - h) else math.huge
		if d > 0.01 then
			nDiff += 1
			if d > worst then worst, wkey = d, key end
		end
	end
	local nB = 0
	for _ in bw do nB += 1 end
	local wi, wk = 0, 0
	if wkey then
		wk = wkey % 65536
		if wk >= 32768 then wk -= 65536 end
		wi = (wkey - wk) // 65536
	end
	print(("the builder's record: %d columns written; %d of them differ from the voxels' top by over 0.01 (most %s at column (%d, %d): builder %.2f, voxels %s, as dumped %.2f)"):format(
		nB, nDiff, if worst == math.huge then "none in the voxels" else ("%.2f"):format(worst), wi * 4 + 2, wk * 4 + 2, if wkey then bw[wkey] else 0,
		if wkey and written[wkey] then ("%.2f"):format(written[wkey]) else "-", base(wi * 4 + 2, wk * 4 + 2)))
end
local bp, bl = count(map.MXBuildings)
local lp, ll = count(map.MXLand)
print(("after apply: Map.MXBuildings %d parts, %d lights (%d buildings); Map.MXLand %d parts, %d lights"):format(bp, bl, #map.MXBuildings.Rural:GetChildren(), lp, ll))
-- (the place's terrain as rays see it later, when "check" runs in Studio)
nextFrame()
do
	local over1, first1 = overDecks()
	print(("ground over the decks after the places' \"apply\": %d samples%s"):format(over1, first1))
	if over1 > overBase and not QUICK then
		fails += 1
		print(("FAIL: ground stands over a deck after the places were built (%d samples, %d before them)"):format(over1, overBase))
	end
end
-- THE HOUSES PER PLACE (the hamlets and farms: how many stand, of them the towns' house; as asked for)
do
	local per = {}
	for _, m in map.MXBuildings.Rural:GetChildren() do
		local id = m:GetAttribute("Place")
		if not id then continue end
		local nParts = 0
		for _, d in m:GetDescendants() do
			if d:IsA("BasePart") then nParts += 1 end
		end
		local e = per[id] or { n = 0, big = 0 }
		e.n += 1
		if nParts >= 200 then e.big += 1 end
		per[id] = e
	end
	local lines = {}
	for _, pl in W.Places do
		if pl.kind == "hamlet" then
			local e = per[pl.id] or { n = 0, big = 0 }
			table.insert(lines, ("%s %d/%d (%d big)"):format(pl.id, e.n, pl.opts.houses or 4, e.big))
		end
	end
	print("hamlets, houses standing / asked (the towns' house): " .. table.concat(lines, ", "))
end
-- THE BOOST PADS: per W.Boosts row the game's pad Model (its plate tagged RaceBoost, MaxAngle 60, six chevrons, no
-- link to a loop), its plate's middle on the row's point (the road's middle line) within 0.05, its arrow along the
-- road, its top 0.07 over the deck (0.03 .. 0.1)
do
	local folder = map.MXLand.Rural:FindFirstChild("Boosts")
	local good, badN, worstTop, worstOff = 0, 0, 0, 0
	for i, b in W.Boosts do
		local m = folder and folder:FindFirstChild(("Boost%02d"):format(i))
		local plate = m and m:FindFirstChild("BoostPad")
		local chev = 0
		for _, q in (if m then m:GetChildren() else {}) do
			if q.Name == "Chevron" then chev += 1 end
		end
		if not plate then
			badN += 1
			continue
		end
		local dir = V3.new(b.dx, b.dy, b.dz).Unit
		local topC = plate.CFrame:PointToWorldSpace(V3.new(0, plate.Size.Y / 2, 0))
		local off = (V3.new(topC.X - b.x, 0, topC.Z - b.z)).Magnitude
		local over = topC.Y - (b.y + W.TOP)
		worstTop, worstOff = math.max(worstTop, math.abs(over - 0.07)), math.max(worstOff, off)
		if chev == 6 and plate:HasTag("RaceBoost") and plate:GetAttribute("MaxAngle") == 60 and m:GetAttribute("Loop") == nil and off <= 0.05 and over >= 0.03 and over <= 0.1
			and plate.CFrame.LookVector:Dot(dir) > 0.999 then
			good += 1
		else
			badN += 1
		end
	end
	print(("boost pads: %d of %d the game's pad, centred on the road, its top 0.03 .. 0.1 over the deck (its top off 0.07 by %.3f at most, its middle off the road's by %.3f)"):format(good, #W.Boosts, worstTop, worstOff))
	if badN > 0 then
		fails += 1
		print(("FAIL: %d boost pads not as the game's own"):format(badN))
	end
end

-- AN AUDIT OF THE BUILT PLACES, independent of 68's own check (its own sampling, denser), against the TRUE ground (the
-- voxels, smooth between column centres) under each point: a block's lowest face on a 5 x 5 grid, a standing cylinder's
-- lower disc (its middle and 8 points round the rim), a lying one's lowest line (9 points), a ball's lowest point; a
-- fence panel's bottom edge every 0.5 stud; a lamp's / umbrella's pole and a bench's legs the same way; a tree's trunk
-- by its lowest point at its spot; a building's lowest point (any part's turned box) over a 7 x 7 grid of its footprint
-- (a gap under it) and how far it stands into the ground there. Over 0.3 or sunk over 0.6 fails (a building: a gap
-- over 0.3, or 3 under).
local function isShape(p: any, n: string): boolean return p.Shape ~= nil and p.Shape.Name == n end
local function auditFoot(p: any): { any }
	local cf, h = p.CFrame, p.Size / 2
	local pts = {}
	if isShape(p, "Ball") then return { cf.Position - V3.new(0, math.min(h.X, h.Y, h.Z), 0) } end
	if isShape(p, "Cylinder") then
		local ax, r = cf.RightVector, math.min(h.Y, h.Z)
		if math.abs(ax.Y) >= 0.7071 then
			local c = cf.Position + (if ax.Y > 0 then -ax else ax) * h.X
			table.insert(pts, c)
			for k = 0, 7 do
				local a = k * math.pi / 4
				table.insert(pts, c + (cf.UpVector * math.cos(a) + cf.LookVector * math.sin(a)) * r)
			end
			return pts
		end
		local c = cf.Position + (V3.new(0, -1, 0) + ax * ax.Y).Unit * r
		for k = 0, 8 do table.insert(pts, c + ax * (h.X * (k / 4 - 1))) end
		return pts
	end
	-- the box's lowest face
	local best, face = math.huge, nil
	for _, a in { { cf.RightVector, h.X, cf.UpVector, h.Y, cf.LookVector, h.Z }, { cf.UpVector, h.Y, cf.RightVector, h.X, cf.LookVector, h.Z },
		{ cf.LookVector, h.Z, cf.RightVector, h.X, cf.UpVector, h.Y } } do
		for _, s in { 1, -1 } do
			if a[1].Y * s < best then best, face = a[1].Y * s, { a[1] * s * a[2], a[3] * a[4], a[5] * a[6] } end
		end
	end
	for i = -2, 2 do
		for j = -2, 2 do table.insert(pts, cf.Position + face[1] + face[2] * (i / 2) + face[3] * (j / 2)) end
	end
	return pts
end
local function lowestCorner(parts: { any }): any
	local best
	for _, p in parts do
		local h = p.Size / 2
		for _, s in { V3.new(1, 1, 1), V3.new(-1, 1, 1), V3.new(1, -1, 1), V3.new(1, 1, -1), V3.new(-1, -1, 1), V3.new(-1, 1, -1), V3.new(1, -1, -1), V3.new(-1, -1, -1) } do
			local w = p.CFrame:PointToWorldSpace(h * s)
			if not best or w.Y < best.Y then best = w end
		end
	end
	return best
end
local function audit(label: string): number
	local kinds, order, bad, worst = {}, {}, 0, {}
	local function note(kind: string, what: string, pts: { any }, atX: number?, atZ: number?)
		local k = kinds[kind]
		if not k then
			k = { n = 0, over = -math.huge, sunk = -math.huge, nOver = 0, nSunk = 0 }
			kinds[kind] = k
			table.insert(order, kind)
		end
		local over, sunkBy = -math.huge, -math.huge
		for _, q in pts do
			local g = groundAt(atX or q.X, atZ or q.Z)
			over, sunkBy = math.max(over, q.Y - g), math.max(sunkBy, g - q.Y)
		end
		k.n += 1
		k.over, k.sunk = math.max(k.over, over), math.max(k.sunk, sunkBy)
		local isB = kind == "building"
		local p1 = pts[1]
		local function where(): string
			local bg = built and built.ground and built.ground(p1.X, p1.Z)
			return ("at (%.1f, %.1f): its foot %.2f, the builder's ground %s, the voxels' %.2f"):format(p1.X, p1.Z, p1.Y, if bg then ("%.2f"):format(bg) else "-", groundAt(p1.X, p1.Z))
		end
		if over > 0.3 then
			k.nOver += 1
			bad += 1
			if #worst < 16 then table.insert(worst, ("  over %.2f: %s %s"):format(over, what, where())) end
		end
		if sunkBy > (if isB then 3 else 0.6) then
			k.nSunk += 1
			bad += 1
			if #worst < 16 then table.insert(worst, ("  sunk %.2f: %s %s"):format(sunkBy, what, where())) end
		end
	end
	local FOOTS = { StreetLamp = "Pole", BeachUmbrella = "UmbrellaPole", Bench = "Legs" }
	for _, d in map.MXLand.Rural:GetDescendants() do
		if d:FindFirstAncestor("Structure") or d:FindFirstAncestor("Boosts") then continue end
		if d:IsA("BasePart") and d:HasTag("Breakable") then
			if d.Name == "Rail" or string.find(d.Name, "Stacked$") then continue end
			if d.Name == "Fence" then
				local h = d.Size / 2
				local pts = {}
				local k = math.max(2, math.ceil(2 * h.Z / 0.5))
				for i = 0, k do table.insert(pts, d.CFrame:PointToWorldSpace(V3.new(0, -h.Y, -h.Z + 2 * h.Z * i / k))) end
				note("Fence", d:GetFullName(), pts)
			else
				note(d.Name, d:GetFullName(), auditFoot(d))
			end
		elseif d.ClassName == "Model" and FOOTS[d.Name] then
			local pts = {}
			for _, p in d:GetDescendants() do
				if p:IsA("BasePart") and p.Name == FOOTS[d.Name] then
					for _, q in auditFoot(p) do table.insert(pts, q) end
				end
			end
			if #pts > 0 then note(d.Name, d:GetFullName(), pts) end
		elseif d.ClassName == "Model" and (d.Name == "Tree1" or d.Name == "Tree3" or d.Name == "Palm" or d.Name == "Pine1" or d.Name == "Pine2") then
			local trunk = d:FindFirstChild("Trunk")
			if trunk then
				local at = d:GetPivot().Position
				note("tree", d:GetFullName(), { lowestCorner({ trunk }) }, at.X, at.Z)
			end
		end
	end
	for _, m in map.MXBuildings.Rural:GetChildren() do
		local f = string.split(tostring(m:GetAttribute("C2Rect") or ""), ",")
		local cx, cz, ux, uz, hw, hd = tonumber(f[1]), tonumber(f[2]), tonumber(f[3]), tonumber(f[4]), tonumber(f[5]), tonumber(f[6])
		local parts = {}
		for _, p in m:GetDescendants() do
			if p:IsA("BasePart") then table.insert(parts, p) end
		end
		local low = lowestCorner(parts)
		if not (low and cx) then continue end
		local pts = {}
		for a = -3, 3 do
			for b = -3, 3 do
				local x = cx + ux * (a / 3) * hw - uz * (b / 3) * hd
				local z = cz + uz * (a / 3) * hw + ux * (b / 3) * hd
				table.insert(pts, V3.new(x, low.Y, z))
			end
		end
		note("building", m.Name, pts)
	end
	print(("audit %s (the true ground under every point of each foot):"):format(label))
	table.sort(order)
	for _, kind in order do
		local k = kinds[kind]
		print(("  %-14s %5d: highest %+.2f over, deepest %.2f under; %d over 0.3, %d too deep"):format(kind, k.n, k.over, k.sunk, k.nOver, k.nSunk))
	end
	for _, w in worst do print(w) end
	return bad
end
local auditBad = audit("as built")
if auditBad > 0 then
	fails += 1
	print(("FAIL: the audit found %d props or buildings off the ground"):format(auditBad))
end

local function checkCounts(label: string): (number, number, number)
	local ok, res = pcall(function() return run("68_rural_places.lua", "check") end)
	if not ok then
		fails += 1
		print("FAIL check " .. label .. ": " .. tostring(res))
		return -1, -1, -1
	end
	local text = tostring(res[1])
	local fl, sk, pr = string.match(text, "(%d+) floating.-(%d+) sunk.-; (%d+) problems")
	local ov = tonumber(string.match(text, "(%d+) overlapping")) or 0
	if ov > 0 then
		fails += 1
		print(("FAIL: %d things stand in a building (check %s)"):format(ov, label))
	end
	-- (the head line and every problem it lists; the spot counts only the first time)
	local shown = {}
	for line in string.gmatch(text, "[^\n]+") do
		if label == "(as built)" or not string.find(line, "within 1,024", 1, true) then table.insert(shown, line) end
	end
	print(("check %s: %s"):format(label, string.sub(table.concat(shown, "\n"), 1, 4000)))
	return tonumber(fl) or -1, tonumber(sk) or -1, tonumber(pr) or -1
end
local fl, sk, pr = checkCounts("(as built)")
if fl ~= 0 or sk ~= 0 then
	fails += 1
	print(("FAIL: the built places have %d floating and %d sunk props"):format(fl, sk))
end
-- AN UPRIGHT CYLINDER IS NOT A FLOATER: a silo-like building (a drum standing, 30 tall, 10 across, its foot 0.5 into the
-- ground; its model's pivot = the drum's own turned frame, whose box would read its foot 15 up) and a standing barrel
-- 0.3 in must pass the check; lifted 1.0, both must fail it
do
	local gx, gz = 0, 0
	for _, m in map.MXBuildings.Rural:GetChildren() do
		local f = string.split(tostring(m:GetAttribute("C2Rect") or ""), ",")
		gx, gz = tonumber(f[1]) + 400, tonumber(f[2]) + 400
		break
	end
	-- (a spot on land nobody built on: no column written within 40)
	local function free(x: number, z: number): boolean
		if base(x, z) < SEA + 2 then return false end
		for i = math.floor((x - 40) / 4), math.floor((x + 60) / 4) do
			for k = math.floor((z - 40) / 4), math.floor((z + 40) / 4) do
				if written[i * 65536 + k] then return false end
			end
		end
		return true
	end
	for _ = 1, 200 do
		if free(gx, gz) then break end
		gx += 160
	end
	local g = groundAt(gx, gz)
	local silo = new("Model", "TestSilo")
	silo:SetAttribute("C2Rect", ("%.1f,%.1f,1.0000,0.0000,5.0,5.0"):format(gx, gz))
	local drum = L.part({ Name = "Drum", Shape = roblox.Enum.PartType.Cylinder, Size = V3.new(30, 10, 10), CFrame = CF.new(gx, g - 0.5 + 15, gz) * CF.Angles(0, 0, math.pi / 2),
		Material = roblox.Enum.Material.Metal, Parent = silo })
	rawset(silo, "__pivot", drum.CFrame)
	silo.Parent = map.MXBuildings.Rural
	local bx, bz = gx + 20, gz
	local bg = groundAt(bx, bz)
	local brl = L.part({ Name = "Barrel", Shape = roblox.Enum.PartType.Cylinder, Size = V3.new(3.4, 2.4, 2.4), CFrame = CF.new(bx, bg - 0.3 + 1.7, bz) * CF.Angles(0, 0, math.pi / 2),
		Material = roblox.Enum.Material.Metal, Parent = map.MXLand.Rural })
	brl:AddTag("Breakable")
	-- (the ground there: flattened under both, as a place's yard is)
	for i = math.floor((gx - 12) / 4), math.floor((bx + 6) / 4) do
		for k = math.floor((gz - 12) / 4), math.floor((gz + 12) / 4) do setColumn(i * 65536 + k, g) end
	end
	brl.CFrame = CF.new(bx, g - 0.3 + 1.7, bz) * CF.Angles(0, 0, math.pi / 2)
	nextFrame()
	local f0, s0 = checkCounts("(+ an upright silo 0.5 in, a standing barrel 0.3 in)")
	silo:PivotTo(silo:GetPivot() + V3.new(0, 1.0, 0))
	brl.CFrame += V3.new(0, 1.0, 0)
	local f1, s1 = checkCounts("(the silo and the barrel lifted 1.0)")
	if f0 ~= fl or s0 ~= sk then
		fails += 1
		print(("FAIL: an upright silo or barrel standing on the ground was flagged (%d floating, %d sunk; %d, %d before)"):format(f0, s0, fl, sk))
	elseif f1 ~= fl + 2 then
		fails += 1
		print(("FAIL: the lifted silo and barrel were not both flagged (%d floating; %d before)"):format(f1, fl))
	else
		print("upright cylinders: standing ones pass, lifted ones are flagged (2)")
	end
	silo:Destroy()
	brl:Destroy()
	for i = math.floor((gx - 12) / 4), math.floor((bx + 6) / 4) do
		for k = math.floor((gz - 12) / 4), math.floor((gz + 12) / 4) do setColumn(i * 65536 + k, nil) end
	end
	nextFrame()
end
-- the check must catch a floater and a sunk prop: one fence panel lifted 1.0, one crate sunk 1.0, one tree lifted 0.8
local fenceP, crateP, treeM
for _, d in map.MXLand.Rural:GetDescendants() do
	if not fenceP and d.Name == "Fence" then fenceP = d end
	if not crateP and d.Name == "Crate" then crateP = d end
	if not treeM and d.ClassName == "Model" and (d.Name == "Tree1" or d.Name == "Tree3") then treeM = d end
end
fenceP.CFrame += V3.new(0, 1.0, 0)
crateP.CFrame -= V3.new(0, 1.0, 0)
treeM:PivotTo(treeM:GetPivot() + V3.new(0, 0.8, 0))
local fl2, sk2 = checkCounts("(a fence lifted 1.0, a crate sunk 1.0, a tree lifted 0.8)")
if fl2 < fl + 2 or sk2 < sk + 1 then
	fails += 1
	print(("FAIL: the check missed the faults (%d floating, %d sunk; %d, %d before)"):format(fl2, sk2, fl, sk))
else
	print(("the check caught them: %d floating, %d sunk (%d, %d before)"):format(fl2, sk2, fl, sk))
end
fenceP.CFrame -= V3.new(0, 1.0, 0)
crateP.CFrame += V3.new(0, 1.0, 0)
treeM:PivotTo(treeM:GetPivot() - V3.new(0, 0.8, 0))
try("68_rural_places.lua", "undo")
nextFrame()
do
	-- (the places' undo pastes back the ground as it stood before them, the two MillRoad spots with it, then cuts
	-- whatever stands over a deck in what it pasted)
	local overU, firstU = overDecks()
	print(("ground over the decks after the places' \"undo\": %d samples%s (was %d before the places)"):format(overU, firstU, over0))
	if overU > overBase and not QUICK then
		fails += 1
		print(("FAIL: the places' undo left ground over a deck (%d samples, %d before them)"):format(overU, overBase))
	end
end
if not QUICK then try("68_rural_roads.lua", "grade-undo") end
local left = 0
for _ in written do left += 1 end
-- (quick: nothing graded to undo, so the deck strips the places cut on the ungraded ground stay cut)
print(("ground columns still changed after both undos: %d%s"):format(left, if QUICK then " (quick: the deck strips' cuts on ungraded ground stay)" else ""))
if left > 0 and not QUICK then
	fails += 1
	print("FAIL: ground columns left changed after both undos")
end
print(("stand-in: %d rays, %d voxels read, %d boxes written, %d copies; %d failed"):format(rays, voxelsRead, voxelsWritten, copies, fails))
process.exit(if fails == 0 then 0 else 1)
