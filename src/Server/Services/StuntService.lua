--!strict
--[[
	StuntService (chase agent): server-validated stunt cash.
	  Gate stunts   parts tagged StuntGate (attributes Stunt, Order 1..n, Reward, Window): the
	                car must pass gates 1..n in order within Window seconds of gate 1. Gates are
	                grouped by their parent and Stunt name. Pays Reward (or the
	                ChaseConfig.Rewards.Stunts value for the stunt).
	  Air multi     airtime measured by the server (a downward raycast from the chassis finds
	                nothing within reach) grows the player attribute AirMulti (ChaseConfig
	                Rewards.AirMulti) that ChaseService multiplies the driving income by while
	                airborne; cleared on landing. Powered FLY grows it at FlyGain (slower); back-to-back jumps or flights
	                start lower (repeat decay). No BIG AIR payout any more.
	  Air roll      the car's Rolling attribute (set by VehicleService after validating Roll)
	                turning on while the server sees the car airborne: Cash, MaxPerJump per jump.
	Anti-farm is per FEATURE, not per gate sequence: gates may carry Feature (shared by both
	directions and both walls of one wall ride, tunnel or alley) and Cooldown (seconds);
	without them the feature is the sequence with trailing digits stripped (StuntGates.WallRide
	and .WallRide2 are one feature). A feature pays at most once per Cooldown (default
	StuntCooldown) and its repeats within StuntRepeat seconds pay StuntRepeatFactor^n (floor
	StuntMinFactor): back and forth through a two-way wall decays instead of paying each
	direction in full. ChaseService:reward applies heat rules (at risk in a chase, half in free
	roam) and a per-player cash bucket. Teleports reset airtime.
	STUNT register 2026-11-23 (contract F1, [update 2 tree\map-expansion\reports\F1.md; the user: "most of the time stunts
	don't register", "all the new stunts including the half pipes, loops, and jumps(roof gaps) have not worked"):
	  Counted when capped  a stunt the cash bucket refuses (Rewards.CashBucket) still counts for the quests and shows its
	                name on the stunt popup, with no cash (before: nothing at all; only the any-surface wall ride counted).
	  Shapes        stunts recognised by the piece's own shape anywhere under Workspace.Map, no gate needed (every copy
	                and new piece: the map's new pieces have no gates). All from the server's own view of the car:
	    LOOP        the car upside down (UpVector.Y < -0.5) on a LoopSegment (tag Stick) of one loop Model, then upright
	                again on it (or within Lose s of leaving it) moving the way it came in. Stunts.Loop; a gated loop
	                and this rule never both pay one loop (GateGap).
	    JUMP        off a Ramp-tagged part, Jump.MinAir+ s in the air (not flying), Jump.MinRun+ studs, landed upright.
	    ROOF GAP    off one building's roof (a RideWall-tagged Model, MinHeight+ over its foot) onto another's.
	                JUMP / ROOF GAP pay a gate-like Reward x GateScale (the game's own jump gates' numbers: CreekJump
	                100, RoofGap 80) and never where a jump gate stands within GateNear (those gates are the rule
	                there, NoPayStunts included).
	                Per piece Cooldown + the usual repeat decay and cash bucket. Numbers: SHAPES below, overridden by
	                ChaseConfig.Rewards.Shapes when it exists.
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CollectionService = game:GetService("CollectionService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ChaseConfig = require(Shared:WaitForChild("ChaseConfig"))
local Net = require(Shared:WaitForChild("Net")) -- STUNT register 2026-11-23: the popup of a stunt the bucket refused
local AnyWall = require(script.Parent.Parent:WaitForChild("Lib"):WaitForChild("AnyWall"))

local R = ChaseConfig.Rewards
local StuntService = {}

-- STUNT register 2026-11-23: the shape rules' numbers (the planning session's; the pay numbers are copies of the game's
-- own gates for the same kind of stunt: a proposal for the user, see reports/F1.md)
local SHAPES: { [string]: any } = {
	Upright = 0.6, -- a landing / loop exit counts with the car's roof axis this far up (Y)
	Loop = { Cooldown = 12, GateGap = 10, Lose = 0.5, MaxTime = 20, MinSpeed = 10, Reach = 6 },
	-- (MinAir: SAMPLED air time, every corner more than ride height + 3.5 over anything, so shorter than the flight at
	-- both ends: a 20 degree kicker 14 high at 110 studs/s measures 1.0, the bays' kicker (15.5 degrees, 10 high) at 70
	-- 0.5, a 5 degree hop at 60 0.1)
	Jump = { Reward = 100, MinAir = 0.4, MinRun = 30, GateNear = 80, GateGap = 3, Cooldown = 12 },
	-- (MinAir 0.2 = two airborne samples: a car is only airborne at all over a gap longer than itself, 15 studs)
	RoofGap = { Reward = 80, MinAir = 0.2, MinRun = 20, MinHeight = 10, GateNear = 80, GateGap = 3, Cooldown = 12 },
}
do
	local over = (R :: any).Shapes
	if type(over) == "table" then
		for k, v in over do
			if type(v) == "table" and type(SHAPES[k]) == "table" then
				for k2, v2 in v do
					SHAPES[k][k2] = v2
				end
			else
				SHAPES[k] = v
			end
		end
	end
end

type Seq = { gates: { [number]: { BasePart } }, count: number, name: string, key: string, window: number, reward: number?, feature: string, cooldown: number? }
type PState = {
	prev: Vector3?,
	air: boolean,
	airStart: number,
	groundCount: number,
	rolls: number,
	lastRoll: number,
	airT: number, -- effective airtime this jump (powered flight counts x FlyGain)
	airF: number, -- repeat factor of this jump
	flew: boolean, -- used FLY during this jump
	multi: number,
	progress: { [string]: { next: number, started: number } },
	history: { [string]: { number } },
	lastPaid: { [string]: number },
	teleportSeq: number,
	wall: any, -- Lib/AnyWall's state: a wall ride on any surface
	wallAt: number, -- when one last counted
	-- STUNT register 2026-11-23: the shape rules' state
	loop: any, -- { model, entry, inverted, lastOn, began } while on a loop's segments
	loopAt: number, -- a LOOP by shape last counted
	gateLoopAt: number, -- a gated loop last paid
	gateJumpAt: number, -- a jump-like gate (no canonical stunt: CreekJump, RoofGap, GapJump, ...) last completed
	support: any, -- { inst, pos, at }: what was under the car at its last grounded sample
	launch: any, -- the support it left the ground from (this jump)
}

local seqs: { [string]: Seq } = {}
local seqDirty = true
local jumpGates: { Vector3 } = {} -- STUNT register 2026-11-23: where jump-like gates stand (the shapes leave those places to them)
local states: { [Player]: PState } = {}
local services: { [string]: any } = {}
local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude
rayParams.RespectCanCollide = true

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
		st = {
			prev = nil,
			air = false,
			airStart = 0,
			groundCount = 0,
			rolls = 0,
			lastRoll = -math.huge,
			airT = 0,
			airF = 1,
			flew = false,
			multi = 1,
			progress = {},
			history = {},
			lastPaid = {},
			teleportSeq = 0,
			wall = AnyWall.new(),
			wallAt = -math.huge,
			loop = nil, -- STUNT register 2026-11-23
			loopAt = -math.huge, -- STUNT register 2026-11-23
			gateLoopAt = -math.huge, -- STUNT register 2026-11-23
			gateJumpAt = -math.huge, -- STUNT register 2026-11-23
			support = nil, -- STUNT register 2026-11-23
			launch = nil, -- STUNT register 2026-11-23
		}
		states[player] = st
	end
	return st
end

local function rebuildSeqs()
	seqDirty = false
	table.clear(seqs)
	for _, inst in CollectionService:GetTagged("StuntGate") do
		if inst:IsA("BasePart") then
			local raw = inst:GetAttribute("Stunt")
			local name = if type(raw) == "string" then raw else "Stunt"
			local key = (if inst.Parent then inst.Parent:GetFullName() else "?") .. "|" .. name
			local seq = seqs[key]
			if not seq then
				local parentName = if inst.Parent then inst.Parent:GetFullName() else "?"
				local feature = (string.gsub(parentName, "%d+$", "")) .. "|" .. (string.gsub(name, "%d+$", ""))
				seq = { gates = {}, count = 0, name = name, key = key, window = 8, reward = nil, feature = feature, cooldown = nil }
				seqs[key] = seq
			end
			local ft = inst:GetAttribute("Feature")
			if type(ft) == "string" and ft ~= "" then
				seq.feature = "F|" .. ft
			end
			local cd = tonumber(inst:GetAttribute("Cooldown"))
			if cd and cd > 0 then
				seq.cooldown = cd
			end
			local order = math.max(1, math.floor(tonumber(inst:GetAttribute("Order")) or 1))
			seq.gates[order] = seq.gates[order] or {}
			table.insert(seq.gates[order], inst)
			seq.count = math.max(seq.count, order)
			local w = tonumber(inst:GetAttribute("Window"))
			if w and w > 0 then
				seq.window = w
			end
			local rw = tonumber(inst:GetAttribute("Reward"))
			if rw and rw > 0 then
				seq.reward = rw
			end
		end
	end
	-- STUNT register 2026-11-23: the jump-like gates (no canonical stunt: CreekJump, RoofGap, GapJump, Glide, CanyonJump ...)
	table.clear(jumpGates)
	for _, seq in seqs do
		if ChaseConfig.stuntName(seq.name) == nil then
			for _, list in seq.gates do
				for _, g in list do
					table.insert(jumpGates, g.Position)
				end
			end
		end
	end
end

local function segHits(a: Vector3, b: Vector3, part: BasePart): boolean
	local cf = part.CFrame
	local h = part.Size / 2 + Vector3.new(3, 4, 3)
	local la, lb = cf:PointToObjectSpace(a), cf:PointToObjectSpace(b)
	local steps = math.max(1, math.ceil((lb - la).Magnitude / 2))
	for i = 0, steps do
		local q = la:Lerp(lb, i / steps)
		if math.abs(q.X) <= h.X and math.abs(q.Y) <= h.Y and math.abs(q.Z) <= h.Z then
			return true
		end
	end
	return false
end

-- repeat decay: factor^n for n payouts of this stunt within the window
local function repeatFactor(st: PState, key: string, window: number, factor: number, floorF: number): number
	local now = os.clock()
	local list = st.history[key] or {}
	local kept = {}
	for _, t in list do
		if now - t < window then
			table.insert(kept, t)
		end
	end
	st.history[key] = kept
	local f = math.max(floorF, factor ^ #kept)
	table.insert(kept, now)
	return f
end

-- the factor the next repeat would get, without recording it
local function peekRepeat(st: PState, key: string, window: number, factor: number, floorF: number): number
	local now = os.clock()
	local n = 0
	for _, t in st.history[key] or {} do
		if now - t < window then
			n += 1
		end
	end
	return math.max(floorF, factor ^ n)
end

local function setMulti(player: Player, st: PState, m: number)
	if m ~= st.multi then
		st.multi = m
		player:SetAttribute("AirMulti", if m > 1 then m else nil)
	end
end

-- STUNT register 2026-11-23: a stunt the cash bucket refused (ChaseService:reward gave 0: it then fires no event and counts
-- nothing) still counts for the quests and shows its name on the stunt popup, with no cash. AIR ROLL and RING are no
-- counted stunts (ProgressionService) and stay silent as before.
local function counted(player: Player, name: string)
	if not player.Parent or name == "AIR ROLL" or name == "RING" then
		return
	end
	pcall(Net.fire, player, "Event", { type = "Stunt", name = name, cash = 0, base = 0, mult = 1, capped = true })
	local PG = svc("ProgressionService")
	if PG and PG.onReward then
		pcall(PG.onReward, PG, player, "Stunt", { name = name })
	end
end

local function pay(player: Player, name: string, cash: number)
	local CS = svc("ChaseService")
	cash = math.floor(cash + 0.5)
	if CS and cash > 0 then
		local paid = CS:reward(player, "Stunt", cash, { name = name })
		if not (type(paid) == "number" and paid > 0) then -- STUNT register 2026-11-23
			counted(player, name) -- STUNT register 2026-11-23
		end
	end
end

local function completeGate(player: Player, st: PState, seq: Seq, ch: BasePart?, car: Instance?)
	local now = os.clock()
	-- a wall ride on any surface (Rewards.AnyWall) has already counted this ride: its gates don't pay it a second time
	local W = R.AnyWall
	local wallGate = W ~= nil and W.Enabled == true and ChaseConfig.stuntName(seq.name) == "WallRide"
	if wallGate and now - st.wallAt < W.GateGap then
		st.lastPaid[seq.feature] = now
		return
	end
	-- STUNT register 2026-11-23: a loop the shape rule has just counted: its gates don't pay it a second time
	local canonical = ChaseConfig.stuntName(seq.name)
	if canonical == "Loop" and now - st.loopAt < SHAPES.Loop.GateGap then
		st.lastPaid[seq.feature] = now
		return
	end
	-- per feature: both directions / both walls share the cooldown and the repeat decay
	if now - (st.lastPaid[seq.feature] or -math.huge) < (seq.cooldown or R.StuntCooldown) then
		return
	end
	st.lastPaid[seq.feature] = now
	if canonical == nil then -- STUNT register 2026-11-23: a jump-like gate: the JUMP / ROOF GAP shapes stay out of it
		st.gateJumpAt = now
	elseif canonical == "Loop" then -- STUNT register 2026-11-23
		st.gateLoopAt = now
	end
	-- no cash and no popup for these (Rewards.NoPayStunts: the canyon / bridge jump)
	if R.NoPayStunts and R.NoPayStunts[(string.gsub(seq.name, "%d+$", ""))] then
		return
	end
	-- a gate's own Reward x GateScale (the income cut's third), else the cut Stunts value
	local base = (if seq.reward then seq.reward * (R.GateScale or 1) else nil) or (canonical and R.Stunts[canonical]) or 50
	local f = repeatFactor(st, seq.feature, R.StuntRepeat, R.StuntRepeatFactor, R.StuntMinFactor)
	-- display name: "WallRide2" -> "WALL RIDE"
	local shown = canonical or seq.name
	shown = string.gsub(string.gsub(shown, "%d+$", ""), "(%l)(%u)", "%1 %2")
	pay(player, string.upper(shown), base * f)
	if wallGate and ch and car then
		-- ... and the wall under the car is counted for the any-surface rule too
		st.wallAt = now
		pcall(AnyWall.note, st.wall, W, ch, car, now, rayParams, nil, workspace:FindFirstChild("Map"))
	end
end

-- A wall ride on any surface (Lib/AnyWall): Stunts.WallRide through the stunt bucket; with the bucket empty (or nothing to pay) it
-- still counts for the quests, with no cash (and, since STUNT register 2026-11-23, its name on the popup).
local function anyWall(player: Player, st: PState, CS: any)
	st.wallAt = os.clock()
	local paid = CS:reward(player, "Stunt", R.Stunts.WallRide, { name = "WALL RIDE" })
	if not (type(paid) == "number" and paid > 0) then
		counted(player, "WALL RIDE") -- STUNT register 2026-11-23 (was: the quest count alone)
	end
end

-- Genuinely airborne: nothing under the centre or any corner of the car (a car resting on a
-- lamp pole, a fence or a wreck under one corner is not in the air).
-- STUNT register 2026-11-23: groundHit = the same rays in the same order, returning the first hit (what the car stands
-- on: the JUMP / ROOF GAP shapes' take-off and landing); airborne = no hit, exactly as before.
local CORNERS = { Vector3.zero, Vector3.new(3.6, 0, 7.5), Vector3.new(-3.6, 0, 7.5), Vector3.new(3.6, 0, -7.5), Vector3.new(-3.6, 0, -7.5) }
local function groundHit(ch: BasePart): RaycastResult?
	local ride = (ch.Parent and (ch.Parent :: Instance):GetAttribute("RideHeight")) or 2.2
	local reach = (ride :: number) + 3.5
	local cf = ch.CFrame
	for _, o in CORNERS do
		local hit = workspace:Raycast(cf:PointToWorldSpace(o), Vector3.new(0, -reach, 0), rayParams)
		if hit then
			return hit
		end
	end
	-- glued to a loop or wall: a Stick surface under the car's own floor
	return workspace:Raycast(ch.Position, -ch.CFrame.UpVector * reach, rayParams)
end

-- STUNT register 2026-11-23: THE SHAPE RULES ---------------------------------------------------------------------------

local function flatUnit(v: Vector3): Vector3?
	local f = Vector3.new(v.X, 0, v.Z)
	return if f.Magnitude > 1e-3 then f.Unit else nil
end

local function underMap(inst: Instance?, map: Instance?): boolean
	return inst ~= nil and map ~= nil and inst:IsDescendantOf(map)
end

-- a payout of a shape: per piece once per cooldown, the usual repeat decay, through pay (bucket, popup, quests)
local function shapePay(player: Player, st: PState, name: string, key: string, cash: number, cooldown: number)
	local now = os.clock()
	if now - (st.lastPaid[key] or -math.huge) < cooldown then
		return
	end
	st.lastPaid[key] = now
	local f = repeatFactor(st, key, R.StuntRepeat, R.StuntRepeatFactor, R.StuntMinFactor)
	pay(player, name, cash * f)
end

-- LOOP: the loop segment under the car's own floor (a Stick part named LoopSegment under the map), or nil
local function loopUnder(ch: BasePart, car: Instance, map: Instance?): BasePart?
	local ride = tonumber(car:GetAttribute("RideHeight")) or 2.2
	local hit = workspace:Raycast(ch.Position, -ch.CFrame.UpVector * (ride + SHAPES.Loop.Reach), rayParams)
	local p = hit and hit.Instance
	if p and p:IsA("BasePart") and p.Name == "LoopSegment" and CollectionService:HasTag(p, "Stick") and p.Parent and underMap(p, map) then
		return p :: BasePart
	end
	return nil
end

local function loopStep(player: Player, st: PState, ch: BasePart, car: Instance, now: number, map: Instance?)
	local LP = SHAPES.Loop
	local v = ch.AssemblyLinearVelocity
	local up = ch.CFrame.UpVector
	local seg = if v.Magnitude >= LP.MinSpeed then loopUnder(ch, car, map) else nil
	local L = st.loop
	if seg then
		local m = seg.Parent :: Instance
		if not L or L.model ~= m or now - L.lastOn > LP.Lose or now - L.began > LP.MaxTime then
			L = { model = m, entry = flatUnit(v) or flatUnit(ch.CFrame.LookVector) or Vector3.zAxis, inverted = false, lastOn = now, began = now }
			st.loop = L
		end
		L.lastOn = now
		if up.Y < -0.5 then
			L.inverted = true
		end
	end
	if not L then
		return
	end
	if now - L.lastOn > LP.Lose or now - L.began > LP.MaxTime then
		st.loop = nil
		return
	end
	-- over the top and upright again, still going the way it came in (a car sliding back down, or dropping off the top
	-- onto the loop's foot, moves the other way)
	local d = flatUnit(v)
	if L.inverted and up.Y > SHAPES.Upright and d and d:Dot(L.entry) > 0.3 then
		st.loop = nil
		if now - st.gateLoopAt < LP.GateGap then
			return -- its gates have just paid this loop
		end
		st.loopAt = now
		shapePay(player, st, "LOOP", "LOOP|" .. L.model:GetFullName(), R.Stunts.Loop, LP.Cooldown)
	end
end

-- a building's roof: the nearest RideWall-tagged Model above the part, the hit MinHeight+ over the model's foot
local footOf: { [Instance]: number } = {}
local function roofOf(inst: Instance, pos: Vector3, map: Instance?): Instance?
	local a: Instance? = inst.Parent
	while a and a ~= map and a ~= workspace do
		if a:IsA("Model") and CollectionService:HasTag(a, "RideWall") then
			local foot = footOf[a]
			if foot == nil then
				local cf, size = (a :: Model):GetBoundingBox()
				foot = cf.Position.Y - size.Y / 2
				footOf[a] = foot
			end
			return if pos.Y >= (foot :: number) + SHAPES.RoofGap.MinHeight then a else nil
		end
		a = a.Parent
	end
	return nil
end

local function isRamp(inst: Instance): boolean
	if CollectionService:HasTag(inst, "Ramp") then
		return true
	end
	local p = inst.Parent
	return p ~= nil and p ~= workspace and CollectionService:HasTag(p, "Ramp")
end

local function nearJumpGate(a: Vector3, b: Vector3, d: number): boolean
	for _, g in jumpGates do
		if (g - a).Magnitude < d or (g - b).Magnitude < d then
			return true
		end
	end
	return false
end

-- landed (the second grounded sample): a JUMP off a ramp or a ROOF GAP between two buildings
local function landed(player: Player, st: PState, ch: BasePart, air: number, now: number, map: Instance?)
	local L, land = st.launch, st.support
	st.launch = nil
	if not L or not land or land.at < st.airStart or st.flew or ch.CFrame.UpVector.Y < SHAPES.Upright then
		return
	end
	if not (L.inst.Parent and land.inst.Parent and underMap(L.inst, map)) then
		return
	end
	local run = Vector3.new(land.pos.X - L.pos.X, 0, land.pos.Z - L.pos.Z).Magnitude
	local RG, J = SHAPES.RoofGap, SHAPES.Jump
	local a, b = roofOf(L.inst, L.pos, map), roofOf(land.inst, land.pos, map)
	if a and b and a ~= b and air >= RG.MinAir and run >= RG.MinRun then
		if now - st.gateJumpAt >= RG.GateGap and not nearJumpGate(L.pos, land.pos, RG.GateNear) then
			shapePay(player, st, "ROOF GAP", "ROOF|" .. a:GetFullName(), RG.Reward * (R.GateScale or 1), RG.Cooldown)
		end
		return
	end
	if isRamp(L.inst) and air >= J.MinAir and run >= J.MinRun then
		if now - st.gateJumpAt >= J.GateGap and not nearJumpGate(L.pos, land.pos, J.GateNear) then
			local piece = L.inst.Parent
			local key = if piece and piece:IsA("Model") then piece:GetFullName() else L.inst:GetFullName()
			shapePay(player, st, "JUMP", "JUMP|" .. key, J.Reward * (R.GateScale or 1), J.Cooldown)
		end
	end
end

local function step(dt: number)
	if seqDirty then
		rebuildSeqs()
	end
	local CS = svc("ChaseService")
	if not CS then
		return
	end
	local list: { Instance } = {}
	for _, name in { "Cars", "LocalTraffic", "LocalEffects", "ChaseFx" } do
		local f = workspace:FindFirstChild(name)
		if f then
			table.insert(list, f)
		end
	end
	rayParams.FilterDescendantsInstances = list
	local now = os.clock()
	for _, player in Players:GetPlayers() do
		local car = CS:carOf(player)
		local st = stateOf(player)
		if not car then
			st.prev = nil
			st.air = false
			st.loop, st.support, st.launch = nil, nil, nil -- STUNT register 2026-11-23
			AnyWall.reset(st.wall)
			setMulti(player, st, 1)
			continue
		end
		local ch = car.PrimaryPart :: BasePart
		local pos = ch.Position
		local seqNo = car:GetAttribute("TeleportSeq")
		local tp = type(seqNo) == "number" and seqNo ~= st.teleportSeq
		if tp then
			st.teleportSeq = seqNo :: number
		end
		if tp or (st.prev and (pos - st.prev).Magnitude > 150) or car:GetAttribute("Frozen") == true then
			st.prev = pos
			st.air = false
			st.groundCount = 0
			st.progress = {}
			st.loop, st.support, st.launch = nil, nil, nil -- STUNT register 2026-11-23
			AnyWall.reset(st.wall)
			setMulti(player, st, 1)
			continue
		end
		local prev = st.prev or pos
		st.prev = pos
		-- gate sequences
		for key, seq in seqs do
			local prog = st.progress[key]
			if prog and now - prog.started > seq.window then
				st.progress[key] = nil
				prog = nil
			end
			local wantOrder = if prog then prog.next else 1
			local hitNext = false
			for _, gate in seq.gates[wantOrder] or {} do
				if gate.Parent and segHits(prev, pos, gate) then
					hitNext = true
					break
				end
			end
			if hitNext then
				if wantOrder >= seq.count then
					st.progress[key] = nil
					completeGate(player, st, seq, ch, car)
				elseif prog then
					prog.next += 1
				else
					st.progress[key] = { next = 2, started = now }
				end
			end
		end
		-- airtime -> AirMulti: only while I drive my own car and it is really flying through the
		-- air (moving or falling, nothing under any corner); never parked, on foot or perched
		local A = R.AirMulti
		local CharS = svc("CharacterService")
		local driving = CharS == nil or not CharS.isDriving or CharS:isDriving(player)
		-- a wall ride on any surface: stuck to a wall / building that hasn't counted lately
		local W = R.AnyWall
		if W and W.Enabled then
			if not driving then
				AnyWall.reset(st.wall)
			elseif AnyWall.step(st.wall, W, ch, car, now, rayParams, nil, workspace:FindFirstChild("Map")) then
				anyWall(player, st, CS)
			end
		end
		-- STUNT register 2026-11-23: the same rays as airborne(ch) was; their first hit is what the car stands on
		local map = workspace:FindFirstChild("Map")
		local moving = driving and ch.AssemblyLinearVelocity.Magnitude > 3
		local hit = if moving then groundHit(ch) else nil
		local inAir = moving and hit == nil
		if hit then
			st.support = { inst = hit.Instance, pos = hit.Position, at = now }
		end
		if driving then
			loopStep(player, st, ch, car, now, map)
		else
			st.loop = nil
		end
		if inAir then
			st.groundCount = 0
			if not st.air then
				st.air = true
				st.launch = if st.support and now - st.support.at <= 0.35 then st.support else nil -- STUNT register 2026-11-23
				st.airStart = now
				st.rolls = 0
				st.airT = 0
				st.flew = false
				st.airF = peekRepeat(st, "Air", A.Repeat, A.RepeatFactor, A.MinFactor)
			else
				if car:GetAttribute("Flying") == true then
					st.flew = true
				end
				-- a car turning over (a FLIP, double-tapped FLY, 2026-10-26, or a crash tumble) earns no
				-- air time: flip after flip (each hop shorter than MinAir, so never a repeat) would
				-- otherwise hold the multiplier up
				local w = ch.AssemblyAngularVelocity
				local up = ch.CFrame.UpVector
				local over = (w - up * w:Dot(up)).Magnitude > (A.TurnOver or math.huge)
				st.airT += dt * (if over then 0 elseif st.flew then A.FlyGain else 1)
			end
			local grow = (1 - math.exp(-math.max(0, st.airT - A.Delay) / A.Tau)) * st.airF
			local m = math.floor((1 + (A.Max - 1) * grow) / A.Step + 1e-6) / (1 / A.Step)
			setMulti(player, st, math.clamp(m, 1, A.Max))
		elseif st.air then
			st.groundCount += 1
			if st.groundCount >= 2 then
				st.air = false
				if now - st.airStart - dt >= A.MinAir then -- flights count as repeats too
					repeatFactor(st, "Air", A.Repeat, A.RepeatFactor, A.MinFactor)
				end
				setMulti(player, st, 1)
				landed(player, st, ch, now - st.airStart - dt, now, map) -- STUNT register 2026-11-23
			end
		end
	end
end

local function watchCar(player: Player, model: Model)
	model:GetAttributeChangedSignal("Rolling"):Connect(function()
		if model:GetAttribute("Rolling") ~= true then
			return
		end
		local st = stateOf(player)
		local now = os.clock()
		local A = R.AirRoll
		if st.air and st.rolls < A.MaxPerJump and now - st.lastRoll >= A.MinGap then
			st.rolls += 1
			st.lastRoll = now
			pay(player, "AIR ROLL", A.Cash)
		end
	end)
end

function StuntService:Init()
	CollectionService:GetInstanceAddedSignal("StuntGate"):Connect(function()
		seqDirty = true
	end)
	CollectionService:GetInstanceRemovedSignal("StuntGate"):Connect(function()
		seqDirty = true
	end)
	Players.PlayerRemoving:Connect(function(p)
		states[p] = nil
	end)
end

function StuntService:Start()
	local VS = svc("VehicleService")
	if VS and VS.CarSpawned then
		VS.CarSpawned:Connect(watchCar)
		if VS.getCar then
			for _, p in Players:GetPlayers() do
				local car = VS:getCar(p)
				if car then
					watchCar(p, car)
				end
			end
		end
	end
	local acc = 0
	RunService.Heartbeat:Connect(function(dt)
		acc += dt
		if acc >= 0.1 then
			local d = acc
			acc = 0
			local ok, err = pcall(step, d)
			if not ok then
				warn("[StuntService] step:", err)
			end
		end
	end)
end

return StuntService
