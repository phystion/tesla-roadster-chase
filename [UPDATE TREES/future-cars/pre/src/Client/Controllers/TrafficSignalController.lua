--!strict
--[[
	TrafficSignalController (props agent): cycles the traffic lights that
	build/map/streetfurniture.lua places (Map.StreetFurniture.Signals). AI traffic obeys them
	(2026-10-27): Shared/Traffic stops cars at the line in red with the same timing
	(ChaseConfig.Traffic.Signal) and the same phases / offsets (RoadNetwork.signalPhase /
	signalOffset, equal to the poles' attributes).

	Each signal pole is a Model tagged "TrafficSignal" with attributes SignalJunction (node
	name), SignalPhase (0 / 1: opposing approaches share a phase, the crossing street gets the
	other) and SignalOffset (seconds, so junctions don't all switch together). Its heads carry
	a SurfaceGui "Lenses" (LightInfluence 0, no Neon, no lights) with Frames Red / Amber / Green.

	One shared timer on server time, so every client shows the same colours: green -> amber ->
	red with an all-red gap between phases (numbers in CYCLE). A single loop sleeps until the
	next colour change of any nearby junction (and at most RECHECK s, to refresh which poles are
	within NEAR studs of the camera); it writes a colour only when the state changes, and only
	for poles near the camera. Poles stream in / out (and respawn after a hit) through the
	CollectionService tag. A knocked-down pole's falling copy (PropController, workspace.
	LocalProps) goes dark.
]]

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ChaseConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("ChaseConfig"))

local TrafficSignalController = {}

local TAG = "TrafficSignal"
local SIGNAL = ChaseConfig.Traffic.Signal -- (the timing AI traffic obeys too)
local GREEN, AMBER, ALL_RED = SIGNAL.Green, SIGNAL.Amber, SIGNAL.AllRed
local HALF = GREEN + AMBER + ALL_RED
local CYCLE = HALF * 2
local NEAR = 750 -- studs from the camera
local RECHECK = 1 -- seconds between proximity refreshes

local LIT = {
	Red = Color3.fromRGB(255, 52, 40),
	Amber = Color3.fromRGB(255, 176, 34),
	Green = Color3.fromRGB(46, 240, 150),
}
local DARK = {
	Red = Color3.fromRGB(52, 14, 12),
	Amber = Color3.fromRGB(56, 38, 10),
	Green = Color3.fromRGB(10, 44, 30),
}

type Lens = { Red: Frame?, Amber: Frame?, Green: Frame? }
type Unit = { model: Model, pos: Vector3, phase: number, offset: number, lenses: { Lens }, state: string?, near: boolean }

local units: { [Model]: Unit } = {}

-- the colour at server time t and the seconds until it changes
local function stateAt(t: number, phase: number, offset: number): (string, number)
	local u = (t + offset - phase * HALF) % CYCLE
	if u < GREEN then
		return "Green", GREEN - u
	elseif u < GREEN + AMBER then
		return "Amber", GREEN + AMBER - u
	end
	return "Red", CYCLE - u
end

local function lensesOf(m: Instance): { Lens }
	local list = {}
	for _, g in m:GetDescendants() do
		if g:IsA("SurfaceGui") and g.Name == "Lenses" then
			table.insert(list, {
				Red = g:FindFirstChild("Red") :: Frame?,
				Amber = g:FindFirstChild("Amber") :: Frame?,
				Green = g:FindFirstChild("Green") :: Frame?,
			})
		end
	end
	return list
end

local function paint(lenses: { Lens }, on: string?)
	for _, l in lenses do
		for name, f in l :: any do
			(f :: Frame).BackgroundColor3 = if name == on then LIT[name] else DARK[name]
		end
	end
end

local function camPos(): Vector3?
	local cam = workspace.CurrentCamera
	return if cam then cam.CFrame.Position else nil
end

local function isNear(u: Unit, cam: Vector3?): boolean
	if not cam then
		return false
	end
	local d = u.pos - cam
	return d.X * d.X + d.Z * d.Z < NEAR * NEAR
end

local function add(inst: Instance)
	if not inst:IsA("Model") or units[inst] then
		return
	end
	local base = inst:GetAttribute("Base")
	local u: Unit = {
		model = inst,
		pos = if typeof(base) == "Vector3" then base else inst:GetPivot().Position,
		phase = tonumber(inst:GetAttribute("SignalPhase")) or 0,
		offset = tonumber(inst:GetAttribute("SignalOffset")) or 0,
		lenses = lensesOf(inst),
		state = nil,
		near = false,
	}
	units[inst] = u
	if isNear(u, camPos()) then
		u.near = true
		local s = stateAt(workspace:GetServerTimeNow(), u.phase, u.offset)
		u.state = s
		paint(u.lenses, s)
	end
end

local function remove(inst: Instance)
	units[inst :: Model] = nil
end

local function loop()
	local nextCheck = 0
	while true do
		local now = workspace:GetServerTimeNow()
		local clock = os.clock()
		if clock >= nextCheck then
			nextCheck = clock + RECHECK
			local cam = camPos()
			for _, u in units do
				local near = isNear(u, cam)
				if not near and u.near then
					u.state = nil -- repainted when it comes near again
				end
				u.near = near
			end
		end
		local sleep = math.max(nextCheck - clock, 0.05)
		for _, u in units do
			if u.near then
				local s, left = stateAt(now, u.phase, u.offset)
				if s ~= u.state then
					u.state = s
					paint(u.lenses, s)
				end
				sleep = math.min(sleep, left + 0.02)
			end
		end
		task.wait(math.max(sleep, 0.05))
	end
end

-- falling copies (PropController strips their tags into workspace.LocalProps): lenses go dark
local function watchFalls()
	local folder = workspace:WaitForChild("LocalProps", 60)
	if not folder then
		return
	end
	folder.ChildAdded:Connect(function(child)
		if child:GetAttribute("SignalJunction") ~= nil then
			paint(lensesOf(child), nil)
		end
	end)
end

function TrafficSignalController.stateAt(t: number, phase: number, offset: number): (string, number)
	return stateAt(t, phase, offset)
end

function TrafficSignalController.stats(): { [string]: number }
	local n, near = 0, 0
	for _, u in units do
		n += 1
		if u.near then
			near += 1
		end
	end
	return { poles = n, near = near }
end

function TrafficSignalController:Start()
	for _, inst in CollectionService:GetTagged(TAG) do
		add(inst)
	end
	CollectionService:GetInstanceAddedSignal(TAG):Connect(add)
	CollectionService:GetInstanceRemovedSignal(TAG):Connect(remove)
	task.spawn(watchFalls)
	task.spawn(loop)
end

return TrafficSignalController
