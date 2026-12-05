--!strict
--[[
	PropService (props agent): breakable roadside props (trees, lamp posts, power poles,
	benches, fences, crates, barrels, gate arms), server side. The map pass
	build/map/breakables.lua tags them "Breakable" with hit attributes; numbers live in
	Shared/PropConfig, the grid and hit test in Shared/PropIndex.

	Who detects a hit
	  Player cars are client-owned A-Chassis rigs: the driver's PropController sees the hit
	  first, drops the prop locally (so the car never touches it), slows the car a little and
	  sends BreakProp(prop, velocity). Here the report is checked (prop standing, car near
	  it and fast enough by the server's own view of the car, any speed while its BoostActive
	  is on (PropConfig.Boost), a per-player budget; a tree's crown counts out to its widest
	  ring and up to its top, 2026-11-07) and the prop is broken for everyone; a
	  rejected report gets PropDenied back (the client puts the prop back up).
	  Server-owned cars (the AI police on CarPhysics) are checked here every Heartbeat
	  against the same grid, and lose the same little speed.

	Breaking (everyone sees the same fall)
	  1. a pristine Clone of the prop is kept (the respawn copy), then every part of the
	     original stops colliding (police and other drivers pass at once)
	  2. PropFall(prop, velocity) to every client: each one hides the original locally and
	     animates its own falling copy (same direction and speed for all)
	  3. 0.35 s later the original is destroyed (after the event has reached the clients)
	Respawn: RespawnAfter seconds after the hit, once no car or character is within
	RespawnClear studs, the kept copy is parented back where the prop stood. It arrives on
	the clients as a new Breakable (and NightLight lamps light up through DayNightController).
	Power-line wires from the neighbouring pole that pointed at the old pole are re-aimed at
	the new one.

	API
	  PropService:breakAt(inst, velocity) -> boolean   (tests / other services)
	  PropService:stats() -> { props, down, broken, denied }
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CollectionService = game:GetService("CollectionService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Net"))
local PropConfig = require(Shared:WaitForChild("PropConfig"))
local PropIndex = require(Shared:WaitForChild("PropIndex"))

local S = PropConfig.Server
local PropService = {}

type Entry = PropIndex.Entry
type Down = { e: Entry, at: number, copy: Instance, parent: Instance }
type WireRef = { beam: Beam, field: string, path: { string } }

local index = PropIndex.new()
local downs: { Down } = {}
local wires: { [Instance]: { WireRef } } = {} -- prop -> beams elsewhere that end on it
local budgets: { [Player]: { number } } = {}
local ownerCache: { [BasePart]: { server: boolean, at: number } } = {}
local footprints: { [Model]: { number } } = {}
local services: { [string]: any } = {}
local counters = { broken = 0, denied = 0 }

local function svc(name: string): any
	local s = services[name]
	if s then
		return s
	end
	local m = script.Parent:FindFirstChild(name)
	if not m then
		return nil
	end
	local ok, mod = pcall(require, m)
	if ok and type(mod) == "table" then
		services[name] = mod
		return mod
	end
	return nil
end

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

-- The breakable unit an instance belongs to (itself or a tagged ancestor).
local function unitOf(inst: Instance): Instance?
	local cur: Instance? = inst
	while cur and cur ~= workspace do
		if index:get(cur) then
			return cur
		end
		cur = cur.Parent
	end
	return nil
end

local function pathFrom(root: Instance, inst: Instance): { string }
	local names = {}
	local cur: Instance? = inst
	while cur and cur ~= root do
		table.insert(names, 1, cur.Name)
		cur = cur.Parent
	end
	return names
end

local function follow(root: Instance, path: { string }): Instance?
	local cur: Instance? = root
	for _, n in path do
		cur = cur and cur:FindFirstChild(n)
	end
	return cur
end

-- Beams in other props (or plain map parts) that end on an attachment inside a prop.
local function indexWires(map: Instance)
	for _, b in map:GetDescendants() do
		if b:IsA("Beam") then
			local own = unitOf(b)
			for _, field in { "Attachment0", "Attachment1" } do
				local att = (b :: any)[field] :: Attachment?
				local unit = att and unitOf(att)
				if att and unit and unit ~= own then
					local list = wires[unit] or {}
					wires[unit] = list
					table.insert(list, { beam = b, field = field, path = pathFrom(unit, att) })
				end
			end
		end
	end
end

local function carOf(player: Player): Model?
	local VS = svc("VehicleService")
	local car = VS and VS.getCar and VS:getCar(player)
	if car then
		return car
	end
	local cars = workspace:FindFirstChild("Cars")
	if cars then
		for _, m in cars:GetChildren() do
			if m:IsA("Model") and m:GetAttribute("Owner") == player.UserId and m.PrimaryPart then
				return m
			end
		end
	end
	return nil
end

local function overBudget(player: Player): boolean
	local now = os.clock()
	local list = budgets[player] or {}
	budgets[player] = list
	while list[1] and now - list[1] > S.BudgetWindow do
		table.remove(list, 1)
	end
	if #list >= S.Budget then
		return true
	end
	table.insert(list, now)
	return false
end

local function breakEntry(e: Entry, vel: Vector3): boolean
	if e.down or not e.inst.Parent then
		return false
	end
	e.down = true
	local inst = e.inst
	local parent = inst.Parent :: Instance
	local copy = inst:Clone()
	for _, d in inst:GetDescendants() do
		if d:IsA("BasePart") then
			d.CanCollide = false
			d.CanTouch = false
		end
	end
	if inst:IsA("BasePart") then
		inst.CanCollide = false
		inst.CanTouch = false
	end
	Net.fireAll("PropFall", inst, vel)
	task.delay(0.35, function()
		if inst.Parent then
			inst:Destroy()
		end
	end)
	table.insert(downs, { e = e, at = os.clock(), copy = copy, parent = parent })
	counters.broken += 1
	return true
end

function PropService:breakAt(inst: Instance, vel: Vector3): boolean
	local e = index:get(inst)
	return e ~= nil and breakEntry(e, vel)
end

function PropService:stats()
	return { props = index.count, down = #downs, broken = counters.broken, denied = counters.denied }
end

-- A driver's report: is it plausible from the server's own view of their car?
local function onBreak(player: Player, inst: Instance, vel: Vector3)
	local e = index:get(inst)
	if not e or e.down then
		return -- not a prop, or already falling for everyone
	end
	local ok = false
	local car = carOf(player)
	local ch = car and car.PrimaryPart
	if ch and vel.Magnitude < 2000 and not overBudget(player) then
		local v = flat(ch.AssemblyLinearVelocity)
		local speed = v.Magnitude
		local boost = (car :: Model):GetAttribute("BoostActive") == true -- BOOST breaks at any speed
		local need = if boost then 0 else (if e.fling then PropConfig.FlingMinSpeed else PropConfig.MinSpeed) * S.SpeedFactor
		local _, halfL = PropIndex.footprint(car :: Model)
		-- a tree is also hit in its crown (PropIndex: its branches, or its leaves from the air), out to its widest ring
		-- and up to its top
		local crown = e.crown
		local reach = math.max(e.radius, if crown then crown.rmax else 0) + halfL + S.Reach + speed * S.ReachPerSpeed
		local d = flat(ch.Position - e.base).Magnitude
		local y = ch.Position.Y - e.base.Y
		ok = speed >= need and d <= reach and y > -8 and y < math.max(e.coreTop, if crown then crown.top else 0) + 8
		if ok then
			-- the driver's fall direction, at no more than the speed the server sees
			local dir = flat(vel)
			dir = if dir.Magnitude > 0.1 then dir.Unit else v.Unit
			vel = dir * math.min(flat(vel).Magnitude, math.max(speed * 1.5 + 20, if boost then PropConfig.Boost.Speed else 0))
		end
	end
	if ok then
		if breakEntry(e, vel) then
			local PG = svc("ProgressionService") -- quests count props you broke
			if PG and PG.onProp then
				pcall(PG.onProp, PG, player, e.kind)
			end
		end
	else
		counters.denied += 1
		Net.fire(player, "PropDenied", inst)
	end
end

-- Server-owned cars (AI police): same grid, same hit test, same small speed loss.
local function serverOwned(ch: BasePart): boolean
	local now = os.clock()
	local c = ownerCache[ch]
	if c and now - c.at < 1 then
		return c.server
	end
	local okCall, owner = pcall(function()
		return ch:GetNetworkOwner()
	end)
	local server = okCall and owner == nil and not ch.Anchored
	ownerCache[ch] = { server = server, at = now }
	return server
end

local function stepServerCars()
	local cars = workspace:FindFirstChild("Cars")
	if not cars then
		return
	end
	local look = PropConfig.Lookahead * 1.5
	for _, m in cars:GetChildren() do
		local ch = m:IsA("Model") and m.PrimaryPart
		if ch and serverOwned(ch) then
			local vel = ch.AssemblyLinearVelocity
			local fp = footprints[m :: Model]
			if not fp then
				local hw, hl = PropIndex.footprint(m :: Model)
				fp = { hw, hl }
				footprints[m :: Model] = fp
			end
			local hits = index:query(ch.CFrame, vel, fp[1], fp[2], look, PropConfig.MinSpeed, PropConfig.FlingMinSpeed)
			for _, e in hits do
				local v = flat(vel)
				if breakEntry(e, v) then
					PropIndex.slow(m :: Model, v.Unit, v.Magnitude, e.spec)
				end
			end
		end
	end
end

local function clearOf(pos: Vector3, radius: number): boolean
	local cars = workspace:FindFirstChild("Cars")
	if cars then
		for _, m in cars:GetChildren() do
			local ch = m:IsA("Model") and m.PrimaryPart
			if ch and flat(ch.Position - pos).Magnitude < radius then
				return false
			end
		end
	end
	for _, p in Players:GetPlayers() do
		local root = p.Character and p.Character:FindFirstChild("HumanoidRootPart")
		if root and root:IsA("BasePart") and flat(root.Position - pos).Magnitude < radius then
			return false
		end
	end
	return true
end

local function respawnDue()
	local now = os.clock()
	for i = #downs, 1, -1 do
		local d = downs[i]
		if now - d.at >= PropConfig.RespawnAfter and d.parent.Parent and clearOf(d.e.base, PropConfig.RespawnClear) then
			table.remove(downs, i)
			local old = d.e.inst
			index:replace(d.e, d.copy)
			d.copy.Parent = d.parent
			-- wires from neighbours that ended on the old prop end on the new one
			local list = wires[old]
			if list then
				wires[old] = nil
				wires[d.copy] = list
				for _, w in list do
					local att = follow(d.copy, w.path)
					if att and att:IsA("Attachment") and w.beam.Parent then
						(w.beam :: any)[w.field] = att
					end
				end
			end
		end
	end
end

function PropService:Init()
	Net.on("BreakProp", onBreak)
	Players.PlayerRemoving:Connect(function(p)
		budgets[p] = nil
	end)
end

function PropService:Start()
	local map = workspace:WaitForChild("Map", 60)
	for _, inst in CollectionService:GetTagged(PropConfig.Tag) do
		if not map or inst:IsDescendantOf(map) then
			index:add(inst)
		end
	end
	if map then
		indexWires(map)
	end
	-- respawned copies are added by index:replace; anything tagged later (builders) joins too
	CollectionService:GetInstanceAddedSignal(PropConfig.Tag):Connect(function(inst)
		if not index:get(inst) then
			index:add(inst)
		end
	end)
	CollectionService:GetInstanceRemovedSignal(PropConfig.Tag):Connect(function(inst)
		local e = index:get(inst)
		if e and not e.down then
			index:remove(inst) -- removed by something else (a builder), not a break
		end
	end)
	RunService.Heartbeat:Connect(function()
		local ok, err = pcall(stepServerCars)
		if not ok then
			warn("[PropService]", err)
		end
	end)
	task.spawn(function()
		while true do
			task.wait(2)
			local ok, err = pcall(respawnDue)
			if not ok then
				warn("[PropService] respawn", err)
			end
			for ch in ownerCache do
				if not ch.Parent then
					ownerCache[ch] = nil
				end
			end
			for m in footprints do
				if not m.Parent then
					footprints[m] = nil
				end
			end
		end
	end)
end

return PropService
