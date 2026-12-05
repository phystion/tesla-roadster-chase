--!strict
--[[
	KitService (RoadsterKit): what the game's menu, CharacterService, map and RoadNetwork did for the car, worked out
	for ANY map when the game starts. Nothing here is specific to one map.

	SPAWN (KitService.spawnFor): 1. parts named RoadsterSpawn anywhere in Workspace (or in the kit folder): the car on
	  the ground under each, nose along its LookVector; several = one per player in turn; hidden at run time.
	  2. else the map's SpawnLocation: clear ground at / near it, facing the longest clear way. 3. else drivable ground
	  found by rays outward from the middle of the map. Player attribute KitSpawn says which one was used.
	WORLD (KitService.world): the box of every collidable part (broken far-away parts skipped) + Margin to the sides =
	  the playable bounds; the floor Floor under the lowest collider; the jets' ceiling Ceiling over the highest. Kit
	  settings WorldMin / WorldMax / FloorY / CeilingY override each. Written on workspace.Map as the attributes
	  WorldMin / WorldMax the chassis and VehicleService read (a Folder named Map is made if the place has none).
	  Water: VehicleService's own rule (1.5 s in Terrain water) needs nothing: no Terrain water, never true.
	EVERY PLAYER spawns seated in their Roadster and is put back in the seat after any respawn.
	LAST SAFE GROUND: while the car drives on its four wheels a breadcrumb is dropped every Crumb.Step studs. Anything
	  that puts a car back (outside the bounds, under the floor, RESET with nothing under it, a destroyed chassis)
	  lands on the newest crumb, as it lands on the nearest road in the game; no crumb yet = the spawn.
	UNDER THE MAP (Fall): more than Fall.Below under the last safe ground, falling, not flying, and NO collider
	  anywhere below for Fall.Checks looks in a row = back on the newest crumb at once (maps of thin one-sided
	  colliders have nothing under them). Again within Fall.Again s: one crumb earlier each time.
	SPAWN GUARD: the game's own guard counts every VISIBLE part, so on a map of render meshes over an invisible
	  hitbox no spot is ever "clear". KitService.clearNear tests only what the car can actually hit (collidable parts,
	  real shapes); VehicleService's teleports and spawns go through it (VehicleService itself is the game's file,
	  untouched: its teleport / spawn / spawnPoint / lotPoint / returnToRoad are wrapped here at Init).
	RESPAWN (Net "KitRespawn"): the car back on its spawn, jets full.
	Settings (Shared/KitSettings): StockCar (also the Workspace attribute RoadsterKitStock, for a quick switch in a
	  running test), Fly (off = the car attribute RaceNoFly the game's own code obeys).
	Player attributes for checks: KitPutBacks (count), KitPutBackWhy, KitSpawn, KitCrumbs.
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Net"))
local KitSettings = require(Shared:WaitForChild("KitSettings"))
local Tune = require(Shared:WaitForChild("AChassis"):WaitForChild("Tune"))

local KitService = {}

KitService.SpawnName = "RoadsterSpawn"
KitService.World = { Margin = 300, Floor = 150, Ceiling = 400, Broken = 1e6, TerrainReach = 8192 }
KitService.Crumb = { Step = 15, Keep = 24, MaxTilt = 0.9, MaxVy = 12, Reach = 2.5, Level = 0.6 }
KitService.Fall = { Below = 40, Vy = -15, Look = 1500, Checks = 2, Again = 6 }
KitService.Tick = 0.25
KitService.Foot = { Size = Vector3.new(8, 5, 17), Lift = 0.8 } -- the car's footprint box, from Lift over the ground

local VehicleService: any = nil
local CharacterService: any = nil
local kitFolder: Instance? = nil
local world: { min: Vector3, max: Vector3, lo: Vector3, hi: Vector3, parts: number, broken: number, terrain: boolean }? = nil
local spawns: { { cf: CFrame, source: string } } = {}
local spawnIndex: { [Player]: number } = {}
local nextSpawn = 0
local crumbs: { [Player]: { CFrame } } = {}
local busy: { [Player]: boolean } = {}
local fallCount: { [Player]: number } = {}
local lastPut: { [Player]: { at: number, back: number } } = {}
local probe: Part? = nil

local function flat(v: Vector3): Vector3
	local f = Vector3.new(v.X, 0, v.Z)
	return if f.Magnitude < 1e-4 then Vector3.new(0, 0, -1) else f.Unit
end

local function ignoreList(extra: Instance?): { Instance }
	local list: { Instance } = {}
	for _, name in { "Cars", "RideAssist", "LocalTraffic", "LocalEffects" } do
		local f = workspace:FindFirstChild(name)
		if f then
			table.insert(list, f)
		end
	end
	for _, pl in Players:GetPlayers() do
		if pl.Character then
			table.insert(list, pl.Character)
		end
	end
	if probe then
		table.insert(list, probe)
	end
	if extra then
		table.insert(list, extra)
	end
	return list
end

local function groundParams(extra: Instance?): RaycastParams
	local p = RaycastParams.new()
	p.FilterType = Enum.RaycastFilterType.Exclude
	p.RespectCanCollide = true
	p.FilterDescendantsInstances = ignoreList(extra)
	return p
end

---------------------------------------------------------------------------------------------
-- The spawn guard: what the car can hit
---------------------------------------------------------------------------------------------
-- Ground-aligned CFrame at a point: on the floor under it, following its slope, facing `look`.
local function onFloor(pos: Vector3, look: Vector3, params: RaycastParams, reach: number?): (CFrame?, RaycastResult?)
	local res = workspace:Raycast(pos + Vector3.new(0, 4, 0), Vector3.new(0, -(reach or 30), 0), params)
	if not res or res.Normal.Y < 0.7 then
		return nil, res
	end
	local up = res.Normal
	local f = flat(look)
	f = f - up * f:Dot(up)
	f = if f.Magnitude > 1e-3 then f.Unit else flat(look)
	return CFrame.fromMatrix(res.Position, f:Cross(up), up), res
end

-- Is the car's footprint at a ground CFrame free of everything collidable (real shapes)? The floor itself is under the box.
function KitService.clearAt(ground: CFrame, ignore: Instance?): boolean
	local F = KitService.Foot
	if not probe then
		local p = Instance.new("Part")
		p.Name = "RoadsterKitProbe"
		p.Anchored = true
		p.CanCollide = false
		p.CanTouch = false
		p.CanQuery = false
		p.Transparency = 1
		p.CastShadow = false
		p.Size = F.Size
		p.Parent = workspace
		probe = p
	end
	local pr = probe :: Part
	pr.CFrame = ground * CFrame.new(0, F.Lift + F.Size.Y / 2, 0)
	local op = OverlapParams.new()
	op.FilterType = Enum.RaycastFilterType.Exclude
	op.RespectCanCollide = true
	op.MaxParts = 1
	op.FilterDescendantsInstances = ignoreList(ignore)
	return #workspace:GetPartsInPart(pr, op) == 0
end

-- A clear ground spot at or near `ground` (same heading, within ~50 studs, about the same level), or nil.
function KitService.clearNear(ground: CFrame, ignore: Instance?): CFrame?
	local params = groundParams(ignore)
	local look = flat(ground.LookVector)
	local right = look:Cross(Vector3.yAxis)
	local base = onFloor(ground.Position, look, params)
	if base and KitService.clearAt(base, ignore) then
		return base
	end
	for r = 1, 5 do
		for _, o in { look * 10 * r, -look * 10 * r, right * 10 * r, -right * 10 * r, (look + right) * 8 * r, (look - right) * 8 * r, (-look + right) * 8 * r, (-look - right) * 8 * r } do
			local g = onFloor(ground.Position + o, look, params)
			if g and math.abs(g.Position.Y - ground.Position.Y) < 6 and KitService.clearAt(g, ignore) then
				return g
			end
		end
	end
	return nil
end

-- How far a car could drive straight from a ground point along d (floor under it, nothing at bumper height), up to max.
local function clearRun(pos: Vector3, d: Vector3, params: RaycastParams, max: number): number
	local prev = pos
	local len = 0
	for s = 12, max, 12 do
		local q = Vector3.new(pos.X, prev.Y, pos.Z) + d * s
		local c = workspace:Raycast(q + Vector3.new(0, 6, 0), Vector3.new(0, -18, 0), params)
		if not c or c.Normal.Y < 0.9 or math.abs(c.Position.Y - prev.Y) > 1.6 then
			break
		end
		local a = prev + Vector3.new(0, 2, 0)
		if workspace:Raycast(a, (c.Position + Vector3.new(0, 2, 0)) - a, params) then
			break
		end
		prev = c.Position
		len = s
	end
	return len
end

-- The heading (of 16) with the longest clear run from a ground point; `prefer` wins a tie.
local function bestHeading(pos: Vector3, prefer: Vector3, params: RaycastParams): Vector3
	local best, bestLen = flat(prefer), -1
	local a0 = math.atan2(best.X, -best.Z)
	for k = 0, 15 do
		local a = a0 + k * math.pi / 8
		local d = Vector3.new(math.sin(a), 0, -math.cos(a))
		local len = clearRun(pos, d, params, 360)
		if len > bestLen then
			best, bestLen = d, len
		end
	end
	return best
end

---------------------------------------------------------------------------------------------
-- The world's rules, from the map
---------------------------------------------------------------------------------------------
local function scanWorld()
	local W = KitService.World
	local lo = Vector3.new(math.huge, math.huge, math.huge)
	local hi = Vector3.new(-math.huge, -math.huge, -math.huge)
	local n, broken = 0, 0
	local cars = workspace:FindFirstChild("Cars")
	for _, d in workspace:GetDescendants() do
		if d:IsA("BasePart") and d.CanCollide and not d:IsA("Terrain") and not (cars and d:IsDescendantOf(cars)) then
			local cf, s = d.CFrame, d.Size
			local p = cf.Position
			if p.X ~= p.X or math.abs(p.X) > W.Broken or math.abs(p.Y) > W.Broken or math.abs(p.Z) > W.Broken or s.Magnitude > W.Broken then
				broken += 1
			else
				local r, u, l = cf.RightVector, cf.UpVector, cf.LookVector
				local hx = (math.abs(r.X) * s.X + math.abs(u.X) * s.Y + math.abs(l.X) * s.Z) / 2
				local hy = (math.abs(r.Y) * s.X + math.abs(u.Y) * s.Y + math.abs(l.Y) * s.Z) / 2
				local hz = (math.abs(r.Z) * s.X + math.abs(u.Z) * s.Y + math.abs(l.Z) * s.Z) / 2
				lo = Vector3.new(math.min(lo.X, p.X - hx), math.min(lo.Y, p.Y - hy), math.min(lo.Z, p.Z - hz))
				hi = Vector3.new(math.max(hi.X, p.X + hx), math.max(hi.Y, p.Y + hy), math.max(hi.Z, p.Z + hz))
				n += 1
			end
		end
	end
	local terrain = false
	pcall(function()
		terrain = workspace.Terrain:CountCells() > 0
	end)
	if n == 0 then
		lo, hi = Vector3.new(-W.TerrainReach, -200, -W.TerrainReach), Vector3.new(W.TerrainReach, 400, W.TerrainReach)
	elseif terrain then
		-- Terrain can't be measured cheaply: at least TerrainReach round the parts' middle, and a deep floor
		local mid = (lo + hi) / 2
		lo = Vector3.new(math.min(lo.X, mid.X - W.TerrainReach), math.min(lo.Y, mid.Y - 600), math.min(lo.Z, mid.Z - W.TerrainReach))
		hi = Vector3.new(math.max(hi.X, mid.X + W.TerrainReach), hi.Y, math.max(hi.Z, mid.Z + W.TerrainReach))
	end
	local mn = Vector3.new(lo.X - W.Margin, lo.Y - W.Floor, lo.Z - W.Margin)
	local mx = Vector3.new(hi.X + W.Margin, hi.Y + W.Ceiling + 25, hi.Z + W.Margin)
	world = { min = mn, max = mx, lo = lo, hi = hi, parts = n, broken = broken, terrain = terrain }
end

-- The bounds in force: the scan, each part replaced by its override (kit settings).
local function applyWorld()
	local w = world
	if not w then
		return
	end
	local mn, mx = w.min, w.max
	local oMin, oMax = KitSettings.get("WorldMin"), KitSettings.get("WorldMax")
	if oMin then
		mn = oMin
	end
	if oMax then
		mx = oMax
	end
	local floorY, ceilY = KitSettings.get("FloorY"), KitSettings.get("CeilingY")
	if floorY then
		mn = Vector3.new(mn.X, floorY, mn.Z)
	end
	if ceilY then
		mx = Vector3.new(mx.X, ceilY + 25, mx.Z)
	end
	local map = workspace:FindFirstChild("Map")
	if not map then
		map = Instance.new("Folder")
		map.Name = "Map"
		map.Parent = workspace
	end
	map:SetAttribute("WorldMin", mn)
	map:SetAttribute("WorldMax", mx)
	Shared:SetAttribute("KitWorldMin", mn)
	Shared:SetAttribute("KitWorldMax", mx)
	Shared:SetAttribute("KitWorldAuto", ("parts %d (broken %d) box %s .. %s terrain %s"):format(w.parts, w.broken, tostring(w.lo), tostring(w.hi), tostring(w.terrain)))
end

function KitService.world(): any
	return world
end

---------------------------------------------------------------------------------------------
-- The spawn
---------------------------------------------------------------------------------------------
local function spawnParts(): { BasePart }
	local list: { BasePart } = {}
	local function collect(root: Instance?)
		if root then
			for _, d in root:GetDescendants() do
				if d:IsA("BasePart") and d.Name == KitService.SpawnName then
					table.insert(list, d)
				end
			end
		end
	end
	collect(workspace)
	collect(kitFolder)
	table.sort(list, function(a, b)
		local na, nb = tonumber(a:GetAttribute("Order")) or 0, tonumber(b:GetAttribute("Order")) or 0
		if na ~= nb then
			return na < nb
		end
		return a:GetFullName() < b:GetFullName()
	end)
	return list
end

local function resolveSpawns()
	spawns = {}
	local params = groundParams()
	-- 1. RoadsterSpawn parts
	local parts = spawnParts()
	for _, p in parts do
		p.Transparency = 1
		p.CanCollide = false
		p.CanTouch = false
		p.CanQuery = false
		p.CastShadow = false
		for _, d in p:GetDescendants() do
			if d:IsA("Decal") or d:IsA("Texture") then
				d.Transparency = 1
			elseif d:IsA("SurfaceGui") or d:IsA("BillboardGui") then
				d.Enabled = false
			end
		end
	end
	for _, p in parts do
		local look = flat(p.CFrame.LookVector)
		local top = p.Position + Vector3.new(0, p.Size.Y / 2 + 2, 0)
		local g = onFloor(top, look, params, 200)
		local cf = g or CFrame.lookAt(p.Position - Vector3.new(0, p.Size.Y / 2, 0), p.Position - Vector3.new(0, p.Size.Y / 2, 0) + look)
		table.insert(spawns, { cf = cf, source = "RoadsterSpawn part" .. (if g then "" else " (no ground under it)") })
	end
	if #spawns > 0 then
		return
	end
	-- 2. the map's SpawnLocation
	local loc = workspace:FindFirstChildWhichIsA("SpawnLocation", true)
	if loc then
		local p2 = groundParams(loc)
		local g = onFloor(loc.Position + Vector3.new(0, loc.Size.Y / 2, 0), loc.CFrame.LookVector, p2, 200)
		if g then
			local at = KitService.clearNear(g, loc) or g
			local look = bestHeading(at.Position, loc.CFrame.LookVector, groundParams())
			table.insert(spawns, { cf = onFloor(at.Position, look, groundParams()) or CFrame.lookAt(at.Position, at.Position + look), source = "the map's SpawnLocation" })
			return
		end
	end
	-- 3. drivable ground, outward from the middle of the map
	local w = world
	if w then
		local mid = (w.lo + w.hi) / 2
		local top, depth = w.hi.Y + 10, (w.hi.Y - w.lo.Y) + 30
		local reach = math.max(64, math.min(4096, math.max(w.hi.X - w.lo.X, w.hi.Z - w.lo.Z) / 2))
		local step = math.max(16, reach / 40)
		for r = 0, reach, step do
			local n = if r == 0 then 1 else math.max(8, math.floor(2 * math.pi * r / step))
			for i = 1, n do
				local a = (i / n) * 2 * math.pi
				local x, z = mid.X + math.cos(a) * r, mid.Z + math.sin(a) * r
				local res = workspace:Raycast(Vector3.new(x, top, z), Vector3.new(0, -depth, 0), params)
				if res and res.Normal.Y > 0.9 then
					local g = onFloor(res.Position, Vector3.new(0, 0, -1), params)
					if g and KitService.clearAt(g) then
						local look = bestHeading(g.Position, Vector3.new(0, 0, -1), params)
						table.insert(spawns, { cf = onFloor(g.Position, look, params) or g, source = "ground found by rays" })
						return
					end
				end
			end
		end
	end
	table.insert(spawns, { cf = CFrame.new(0, 5, 0), source = "nothing found: the origin" })
end

-- A player's spawn (ground-level CFrame): the RoadsterSpawn parts in turn; with one spawn, a clear spot near it when
-- another car stands there.
function KitService.spawnFor(player: Player): CFrame
	if #spawns == 0 then
		resolveSpawns()
	end
	local i = spawnIndex[player]
	if not i then
		nextSpawn += 1
		i = nextSpawn
		spawnIndex[player] = i
	end
	local s = spawns[(i - 1) % #spawns + 1]
	player:SetAttribute("KitSpawn", s.source)
	local cf = s.cf
	if not KitService.clearAt(cf, VehicleService and VehicleService:getCar(player)) then
		-- (only other cars and things that moved in count: the spot itself was chosen on the ground)
		local cars = workspace:FindFirstChild("Cars")
		if cars then
			for _, m in cars:GetChildren() do
				local pp = m:IsA("Model") and m.PrimaryPart
				if pp and m:GetAttribute("Owner") ~= player.UserId and (pp.Position - cf.Position).Magnitude < 20 then
					return KitService.clearNear(cf * CFrame.new(12, 0, 0), nil) or cf
				end
			end
		end
	end
	return cf
end

---------------------------------------------------------------------------------------------
-- Players, crumbs, put-backs
---------------------------------------------------------------------------------------------
local function lastCrumb(player: Player, back: number?): CFrame?
	local list = crumbs[player]
	return if list then list[#list - (back or 0)] else nil
end
KitService.lastCrumb = lastCrumb

local function carOf(player: Player): (Model?, BasePart?)
	local car = VehicleService:getCar(player)
	local ch = car and car.PrimaryPart
	if car and ch then
		return car, ch
	end
	return nil, nil
end

-- The car and its driver exist and belong together: a car on the spawn if there is none, the character in its seat.
local function ensure(player: Player)
	if busy[player] or not player.Parent then
		return
	end
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not char or not hum or hum.Health <= 0 or not root or not char:IsDescendantOf(workspace) then
		return
	end
	busy[player] = true
	local ok, err = pcall(function()
		local car = VehicleService:getCar(player)
		if not car then
			car = VehicleService:spawn(player, KitService.spawnFor(player), true, true)
		end
		if car and not (CharacterService:isDriving(player) and hum.SeatPart ~= nil) then
			CharacterService:seat(player, car, "DriverSeat")
		end
	end)
	busy[player] = nil
	if not ok then
		warn("[RoadsterKit] KitService ensure:", err)
	end
end

local function count(player: Player, why: string)
	player:SetAttribute("KitPutBacks", (tonumber(player:GetAttribute("KitPutBacks")) or 0) + 1)
	player:SetAttribute("KitPutBackWhy", why)
end

-- Back on the last safe ground (the newest crumb; one earlier each time it happens again within Fall.Again s), else
-- the spawn. Exact: a crumb is a place the car stood on its four wheels.
function KitService:putBack(player: Player, why: string)
	local now = os.clock()
	local rec = lastPut[player]
	local back = if rec and now - rec.at < KitService.Fall.Again then rec.back + 1 else 0
	lastPut[player] = { at = now, back = back }
	local cf = lastCrumb(player, back) or KitService.spawnFor(player)
	count(player, why)
	task.spawn(function()
		VehicleService:teleport(player, cf, true, { exact = true })
	end)
end

function KitService:respawn(player: Player)
	if not VehicleService:getCar(player) then
		ensure(player)
		return
	end
	crumbs[player] = nil
	lastPut[player] = nil
	count(player, "respawn")
	task.spawn(function()
		if VehicleService:teleport(player, KitService.spawnFor(player), true, { exact = true }) then
			VehicleService:refillJets(player)
		end
	end)
end

local WHEELS = { Vector3.new(-3.2, 0, -4.8), Vector3.new(3.2, 0, -4.8), Vector3.new(-3.2, 0, 5.0), Vector3.new(3.2, 0, 5.0) }

local function step(player: Player)
	local car, ch = carOf(player)
	if not car or not ch or not CharacterService:isDriving(player) then
		ensure(player)
		return
	end
	if ch.Anchored or not ch.Parent then
		return -- being moved by the server
	end
	local cf = ch.CFrame
	local pos = cf.Position
	local vel = ch.AssemblyLinearVelocity
	local flying = car:GetAttribute("Flying") == true
	local params = groundParams()
	local C, F = KitService.Crumb, KitService.Fall
	-- last safe ground: upright, not flying, all four wheels on ground that is level with the middle
	local last = lastCrumb(player)
	if cf.UpVector.Y > C.MaxTilt and not flying and math.abs(vel.Y) < C.MaxVy and (not last or (last.Position - pos).Magnitude >= C.Step) then
		local reach = (tonumber(car:GetAttribute("RideHeight")) or Tune.Rig.ChassisY) + C.Reach
		local mid = workspace:Raycast(pos, Vector3.new(0, -reach, 0), params)
		if mid and mid.Normal.Y > 0.85 then
			local ok = true
			for _, o in WHEELS do
				local w = workspace:Raycast(cf:PointToWorldSpace(o), Vector3.new(0, -reach, 0), params)
				if not w or w.Normal.Y < 0.8 or math.abs((w.Position.Y - mid.Position.Y) - (cf:PointToWorldSpace(o).Y - pos.Y)) > C.Level then
					ok = false
					break
				end
			end
			if ok then
				local list = crumbs[player]
				if not list then
					list = {}
					crumbs[player] = list
				end
				local ground = CFrame.lookAt(mid.Position, mid.Position + flat(cf.LookVector))
				table.insert(list, ground)
				while #list > C.Keep do
					table.remove(list, 1)
				end
				player:SetAttribute("KitCrumbs", (tonumber(player:GetAttribute("KitCrumbs")) or 0) + 1)
				last = ground
			end
		end
	end
	-- under the map: nothing below the car at all
	local refY = if last then last.Position.Y else KitService.spawnFor(player).Position.Y
	if pos.Y < refY - F.Below and vel.Y < F.Vy and not flying then
		if workspace:Raycast(pos, Vector3.new(0, -F.Look, 0), params) == nil then
			fallCount[player] = (fallCount[player] or 0) + 1
			if (fallCount[player] :: number) >= F.Checks then
				fallCount[player] = 0
				KitService:putBack(player, "fell")
			end
		else
			fallCount[player] = 0
		end
	else
		fallCount[player] = 0
	end
end

local function stock(): boolean
	local w = workspace:GetAttribute("RoadsterKitStock")
	if type(w) == "boolean" then
		return w
	end
	return KitSettings.get("StockCar") == true
end
KitService.stock = stock

function KitService:Init()
	kitFolder = script.Parent.Parent.Parent
	VehicleService = require(script.Parent:WaitForChild("VehicleService"))
	CharacterService = require(script.Parent:WaitForChild("CharacterService"))

	scanWorld()
	applyWorld()
	for _, name in { "WorldMin", "WorldMax", "FloorY", "CeilingY" } do
		KitSettings.changed(name, applyWorld)
	end
	resolveSpawns()
	Shared:SetAttribute("KitSpawnSource", spawns[1] and spawns[1].source or "?")
	Shared:SetAttribute("KitSpawnCount", #spawns)

	-- VehicleService's "Home stall", "nearest road" and spawn guard, for a map with none of ours
	VehicleService.spawnPoint = function(_self: any, _kind: string?): CFrame
		return spawns[1].cf
	end
	VehicleService.lotPoint = function(_self: any, player: Player): CFrame
		local cf = lastCrumb(player)
		if cf then
			count(player, "lot")
		end
		return cf or KitService.spawnFor(player)
	end
	VehicleService.returnToRoad = function(_self: any, player: Player, _from: Vector3?)
		KitService:putBack(player, "world")
	end
	local teleport = VehicleService.teleport
	VehicleService.teleport = function(self: any, player: Player, ground: CFrame, allowCovered: boolean?, opts: any?): boolean
		local o = if type(opts) == "table" then table.clone(opts) else {}
		if not o.exact then
			ground = KitService.clearNear(ground, VehicleService:getCar(player)) or lastCrumb(player) or KitService.spawnFor(player)
			o.exact = true
		end
		return teleport(self, player, ground, allowCovered, o)
	end
	local spawn = VehicleService.spawn
	VehicleService.spawn = function(self: any, player: Player, ground: CFrame?, _allowCovered: boolean?, exact: boolean?): Model
		local at = ground
		if not at or not exact then
			at = (at and KitService.clearNear(at, VehicleService:getCar(player))) or lastCrumb(player) or KitService.spawnFor(player)
		end
		return spawn(self, player, at, true, true)
	end
	VehicleService.CarSpawned:Connect(function(_player: Player, model: Model)
		if KitSettings.get("Fly") ~= true then
			model:SetAttribute("RaceNoFly", true) -- (the game's own "no FLY" switch: DriveController and VehicleService obey it)
		end
	end)
	KitSettings.changed("Fly", function()
		for _, p in Players:GetPlayers() do
			local car = VehicleService:getCar(p)
			if car then
				car:SetAttribute("RaceNoFly", if KitSettings.get("Fly") ~= true then true else nil)
			end
		end
	end)

	Net.on("KitRespawn", function(player: Player)
		KitService:respawn(player)
	end)
	local function relook()
		for _, p in Players:GetPlayers() do
			pcall(VehicleService.applyLook, VehicleService, p)
		end
	end
	workspace:GetAttributeChangedSignal("RoadsterKitStock"):Connect(relook)
	KitSettings.changed("StockCar", relook)
	Players.PlayerRemoving:Connect(function(p)
		busy[p], fallCount[p], lastPut[p], crumbs[p], spawnIndex[p] = nil, nil, nil, nil, nil
	end)
end

function KitService:Start()
	local function added(player: Player)
		player.CharacterAdded:Connect(function(char)
			task.spawn(function()
				char:WaitForChild("HumanoidRootPart", 10)
				char:WaitForChild("Humanoid", 10)
				if player.Character == char then
					ensure(player)
				end
			end)
		end)
		if player.Character then
			task.spawn(ensure, player)
		end
	end
	Players.PlayerAdded:Connect(added)
	for _, p in Players:GetPlayers() do
		added(p)
	end
	local acc = 0
	RunService.Heartbeat:Connect(function(dt)
		acc += dt
		if acc < KitService.Tick then
			return
		end
		acc = 0
		for _, p in Players:GetPlayers() do
			local ok, err = pcall(step, p)
			if not ok then
				warn("[RoadsterKit] KitService step:", err)
			end
		end
	end)
end

return KitService
