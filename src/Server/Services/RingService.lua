--!strict
--[[
	RingService (stunt park 2, 2026-11-07): the air rings over the SKY PARK north of Uptown (build/map/skypark.lua). User:
	"add rings in the air players can fly though for a bonus", then "Same with when going through rings" (BOOST and FLY
	refill to full).
	  A ring    a Model (or part) tagged StuntRing under workspace: its pivot is the ring's centre, its LookVector goes
	            through it; attribute Radius (inner, studs); optional Reward (base cash, else Rewards.Ring.Cash).
	  A pass    checked here every 0.1 s (StuntService's pace) on the server's own view: the chassis of the player's OWN car
	            (ChaseService:carOf) with them in its driver's seat (CharacterService:isDriving) went from one side of the
	            ring's plane to the other since the last sample, crossing it within Radius + Margin of the centre. Either
	            way through counts. A teleport (the car's TeleportSeq), a frozen car, a new car or a step faster than
	            MaxSpeed studs/s counts nothing.
	  Pays      ChaseService:reward(player, "Stunt", cash, { name = "RING" }) like every stunt: the HUD's stunt popup,
	            CashMulti x Config.MoneyScale, the chase pot in a chase, the shared stunt cash bucket (Rewards.CashBucket /
	            CashRefill). Per ring and player once per Cooldown s; that ring's repeats within Repeat s pay
	            RepeatFactor^n (floor MinFactor). ProgressionService doesn't count RING as a stunt (like AIR ROLL).
	  Refills   BOOST and FLY to full on every pass (VehicleService:refillJets, when the server has it), at most once per
	            RefillCooldown s per ring, cash or not.
	Numbers: ChaseConfig.Rewards.Ring (DEFAULTS below only fill a missing key).
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CollectionService = game:GetService("CollectionService")

local ChaseConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("ChaseConfig"))

local TAG = "StuntRing"
local STEP = 0.1
local DEFAULTS = { Cash = 8, Margin = 2, Cooldown = 20, Repeat = 60, RepeatFactor = 0.5, MinFactor = 0.125, RefillCooldown = 2, MaxSpeed = 450 }
local K: { [string]: number } = table.clone(DEFAULTS)
do
	local R = ChaseConfig.Rewards and (ChaseConfig.Rewards :: any).Ring
	if type(R) == "table" then
		for k, v in R do
			if type(v) == "number" then
				K[k] = v
			end
		end
	end
end

local RingService = {}

type Ring = { id: string, cf: CFrame, reach: number, reward: number? }
type PState = {
	car: Model?,
	seq: number,
	prev: Vector3?,
	prevT: number,
	paid: { [string]: number },
	history: { [string]: { number } },
	refilled: { [string]: number },
}

local rings: { Ring } = {}
local dirty = true
local states: { [Player]: PState } = {}
local services: { [string]: any } = {}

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

local function stateOf(player: Player): PState
	local st = states[player]
	if not st then
		st = { car = nil, seq = 0, prev = nil, prevT = 0, paid = {}, history = {}, refilled = {} }
		states[player] = st
	end
	return st
end

local function rebuild()
	dirty = false
	table.clear(rings)
	for _, inst in CollectionService:GetTagged(TAG) do
		local cf: CFrame? = nil
		if inst:IsA("Model") then
			cf = inst:GetPivot()
		elseif inst:IsA("BasePart") then
			cf = inst.CFrame
		end
		local r = inst:GetAttribute("Radius")
		if cf and type(r) == "number" and r > 0 and inst:IsDescendantOf(workspace) then
			local reward = inst:GetAttribute("Reward")
			table.insert(rings, {
				id = inst:GetFullName(),
				cf = cf,
				reach = r + K.Margin,
				reward = if type(reward) == "number" and reward > 0 then reward else nil,
			})
		end
	end
end

-- a's -> b's step crosses the ring's plane within its reach (exactly on the plane counts once: arriving, not leaving)
local function crosses(ring: Ring, a: Vector3, b: Vector3): boolean
	local c = ring.cf.Position
	local n = ring.cf.LookVector
	local s0, s1 = (a - c):Dot(n), (b - c):Dot(n)
	if not ((s0 < 0 and s1 >= 0) or (s0 > 0 and s1 <= 0)) then
		return false
	end
	local q = a + (b - a) * (s0 / (s0 - s1))
	return (q - c).Magnitude <= ring.reach
end

-- repeat decay of one ring's pay: factor^n for n payouts of it within Repeat s (StuntService's rule)
local function repeatFactor(st: PState, id: string, now: number): number
	local kept = {}
	for _, t in st.history[id] or {} do
		if now - t < K.Repeat then
			table.insert(kept, t)
		end
	end
	local f = math.max(K.MinFactor, K.RepeatFactor ^ #kept)
	table.insert(kept, now)
	st.history[id] = kept
	return f
end

local function passed(player: Player, st: PState, ring: Ring, now: number)
	if now - (st.refilled[ring.id] or -math.huge) >= K.RefillCooldown then
		st.refilled[ring.id] = now
		local VS = svc("VehicleService")
		if VS and VS.refillJets then
			local ok, err = pcall(VS.refillJets, VS, player)
			if not ok then
				warn("[RingService] refillJets:", err)
			end
		end
	end
	if now - (st.paid[ring.id] or -math.huge) < K.Cooldown then
		return
	end
	st.paid[ring.id] = now
	local cash = math.floor((ring.reward or K.Cash) * repeatFactor(st, ring.id, now) + 0.5)
	local CS = svc("ChaseService")
	if CS and CS.reward and cash > 0 then
		local ok, err = pcall(CS.reward, CS, player, "Stunt", cash, { name = "RING" })
		if not ok then
			warn("[RingService] reward:", err)
		end
	end
end

local function step(now: number)
	if dirty then
		rebuild()
	end
	if #rings == 0 then
		return
	end
	local CS = svc("ChaseService")
	if not CS or not CS.carOf then
		return
	end
	local CharS = svc("CharacterService")
	for _, player in Players:GetPlayers() do
		local st = stateOf(player)
		local car = CS:carOf(player)
		local driving = car ~= nil and (CharS == nil or not CharS.isDriving or CharS:isDriving(player))
		local ch = car and car.PrimaryPart
		if not car or not ch or not driving or car:GetAttribute("Frozen") == true then
			st.prev = nil
			continue
		end
		local pos = ch.Position
		local seqV = car:GetAttribute("TeleportSeq")
		local seq = if type(seqV) == "number" then seqV else 0
		local prev, prevT = st.prev, st.prevT
		st.prev, st.prevT = pos, now
		if prev == nil or st.car ~= car or st.seq ~= seq then
			st.car, st.seq = car, seq
			continue
		end
		local len = (pos - prev).Magnitude
		if len < 0.01 or len > K.MaxSpeed * math.max(now - prevT, STEP / 2) then
			continue -- standing still, or a jump no car drives (a teleport, a respawn, a cheat)
		end
		local mid = (prev + pos) / 2
		for _, ring in rings do
			if (ring.cf.Position - mid).Magnitude <= ring.reach + len / 2 and crosses(ring, prev, pos) then
				passed(player, st, ring, now)
			end
		end
	end
end

function RingService:Init()
	CollectionService:GetInstanceAddedSignal(TAG):Connect(function()
		dirty = true
	end)
	CollectionService:GetInstanceRemovedSignal(TAG):Connect(function()
		dirty = true
	end)
	Players.PlayerRemoving:Connect(function(p)
		states[p] = nil
	end)
end

function RingService:Start()
	local acc = 0
	RunService.Heartbeat:Connect(function(dt)
		acc += dt
		if acc >= STEP then
			acc = 0
			local ok, err = pcall(step, os.clock())
			if not ok then
				warn("[RingService] step:", err)
			end
		end
	end)
end

return RingService
