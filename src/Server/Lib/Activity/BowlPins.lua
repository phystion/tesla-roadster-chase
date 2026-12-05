--!strict
-- Lib/Activity/BowlPins (REAL PINS 2026-11-28, contract B3: [update 2 tree\map-expansion\contracts\B3_bowling_real_pins.md,
-- reports\B3.md): THE BOWLING PINS ARE THE SERVER'S. Every row of kind "bowl" (Shared/Activities) gets ten real pins a lane
-- (Shared/ActivityKinds/Bowl.build: one Model a pin, body + band, streamed together), made here at start-up into ONE folder
-- workspace.ActivityPins.<row id>: unanchored, colliding, seen by everyone, knocked about by any car or body at any time.
--   BowlPins.init(ctx)                      makes the pins (stood, loose 0.15 s later) and starts ONE loop; idempotent.
--                                           ctx = ActivityService's (runOf(player) -> the player's run).
--   BowlPins.claim(row, k, run) -> bool     false while another run holds lane k (its phase "rolling" / "deck"); else
--                                           every pin of the lane is stood again (a gone one made again), the lane's
--                                           owner = run.player (the network owner of its pins)
--   BowlPins.count(row, k) -> number        the lane's pins down now (Bowl.isDown; a gone pin is down)
--   BowlPins.release(run)                   the lane that run holds is free again
-- The loop (every Bowl.Pins.Tick s; no per-frame work, no Touched, no remote, no attribute):
--   a. a claim whose run is no longer its player's run, or whose phase is not "rolling" / "deck", is released;
--   b. NETWORK OWNERSHIP (a client-simulated car hits parts its own client simulates crisply): a claimed lane -> its
--      bowler; a free lane -> the nearest player (car chassis when riding, else HumanoidRootPart) within Own of its
--      deck's middle, kept until beyond OwnKeep or another is nearer by Swap; nobody -> SetNetworkOwnershipAuto. The engine
--      is called only for a pin whose wanted owner changed, never on an anchored pin, always in a pcall;
--   c. FREE PLAY RESTAND: a free lane with a pin down or gone is dirty since t; after Restand s dirty with nobody within
--      Clear of its deck all ten stand again (so pins never pop up into a car sitting among them);
--   d. pins are read only for lanes with a player within Look studs, or already dirty.
-- STANDING A PIN: anchored, its standing frame, no speed (anchoring takes it back from an owning client: a bare CFrame
-- write on a client-owned part can be overwritten by that client); Loose s later unanchored and given its owner by b.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Activities = require(Shared:WaitForChild("Activities"))
local Rules = require(Shared:WaitForChild("ActivityRules"))
local Bowl = require(Shared:WaitForChild("ActivityKinds"):WaitForChild("Bowl") :: any)

local N = Bowl.Pins
local AUTO = "auto" -- (a pin's owner: a Player, AUTO, or nil = not known: just loosened)

local BowlPins = {}

-- what this module asks of the world (tests replace it: BowlPins._setDeps)
local CS: any = nil
local function defaultBody(p: Player): BasePart?
	if not CS then
		local services = ServerScriptService:FindFirstChild("Services")
		local m = services and services:FindFirstChild("CharacterService")
		if m then
			local ok, mod = pcall(require, m :: any)
			if ok and type(mod) == "table" then
				CS = mod
			end
		end
	end
	if CS and CS.bodyOf then
		local ok, b = pcall(CS.bodyOf, CS, p)
		if ok and typeof(b) == "Instance" and b:IsA("BasePart") then
			return b
		end
	end
	local ch = p.Character
	local r = ch and ch:FindFirstChild("HumanoidRootPart")
	return if r and r:IsA("BasePart") then r else nil
end
local deps: any = {
	players = function(): { Player }
		return Players:GetPlayers()
	end,
	bodyOf = defaultBody,
	now = os.clock,
	delay = task.delay,
	spawn = task.spawn,
	wait = task.wait,
	world = workspace,
}
function BowlPins._setDeps(t: any)
	for k, v in t do
		deps[k] = v
	end
end

local ctxRef: any = nil
local started = false
local rows: { [string]: { any } } = {} -- [row id] = its lanes: { row, k, pins, folder, centre, claim?, free?, dirtyT?, gen }
local all: { any } = {} -- every lane

local function lanesOf(row: any): { any }?
	return rows[row.id]
end
BowlPins._lanes = function()
	return all
end

local function alive(p: any): boolean
	if not p or not p.Parent then
		return false
	end
	for _, q in deps.players() do
		if q == p then
			return true
		end
	end
	return false
end

local function claimLive(lane: any): boolean
	local c = lane.claim
	if not c then
		return false
	end
	local run = c.run
	if not alive(c.player) then
		return false
	end
	if ctxRef and ctxRef.runOf and ctxRef.runOf(c.player) ~= run then
		return false
	end
	return run.phase == "rolling" or run.phase == "deck"
end

-- the owner this lane's pins should have now (a player who left is never one)
local function wanted(lane: any): any
	if lane.claim and alive(lane.claim.player) then
		return lane.claim.player
	end
	if lane.free and alive(lane.free) then
		return lane.free
	end
	return AUTO
end

local function setOwner(pin: any, who: any)
	local body = pin.body
	if body.Anchored or Bowl.gone(pin) then
		return
	end
	pin.owner = who
	if who == AUTO then
		pcall(function()
			body:SetNetworkOwnershipAuto()
		end)
	else
		pcall(function()
			body:SetNetworkOwner(who)
		end)
	end
end

local function ownLane(lane: any)
	local who = wanted(lane)
	for _, pin in lane.pins.list do
		if pin.owner ~= who and not pin.anchored then
			setOwner(pin, who)
		end
	end
end

-- every pin of the lane on its spot again: anchored now, loose Loose s later
local function stand(lane: any)
	lane.gen += 1
	local gen = lane.gen
	local pins = lane.pins
	for i, pin in pins.list do
		if Bowl.gone(pin) then
			pcall(function()
				pin.model:Destroy()
			end)
			local fresh: any = Bowl.makePin(lane.folder, "Lane" .. lane.k .. "Pin" .. i, pin.spot, pins.h, pins.d)
			pins.list[i] = fresh
			pin = fresh
		end
		local cf = Bowl.standing(pin.spot, pins.h)
		pin.body.Anchored = true
		pin.band.Anchored = true
		pin.anchored = true
		pin.owner = nil -- (anchoring takes the pin back from whoever simulated it)
		pin.body.CFrame = cf
		pin.band.CFrame = cf * pin.offset
		pin.body.AssemblyLinearVelocity = Vector3.zero
		pin.body.AssemblyAngularVelocity = Vector3.zero
	end
	lane.dirtyT = nil
	deps.delay(N.Loose, function()
		if lane.gen ~= gen then
			return -- (stood again meanwhile: that stand lets them go)
		end
		for _, pin in lane.pins.list do
			if not Bowl.gone(pin) then
				pin.body.Anchored = false
				pin.band.Anchored = false
			end
			pin.anchored = false
		end
		ownLane(lane)
	end)
end
BowlPins._stand = stand

local function laneOf(row: any, k: number): any?
	local list = lanesOf(row)
	return list and list[k]
end

function BowlPins.claim(row: any, k: number, run: any): boolean
	local lane = laneOf(row, k)
	if not lane or not run or not run.player then
		return false
	end
	if lane.claim and lane.claim.run ~= run and claimLive(lane) then
		return false
	end
	-- (one lane a run)
	for _, other in all do
		if other ~= lane and other.claim and other.claim.run == run then
			other.claim = nil
		end
	end
	lane.claim = { run = run, player = run.player }
	stand(lane)
	return true
end

function BowlPins.count(row: any, k: number): number
	local lane = laneOf(row, k)
	if not lane then
		return 0
	end
	return Bowl.count(lane.pins)
end

function BowlPins.release(run: any)
	for _, lane in all do
		if lane.claim and lane.claim.run == run then
			lane.claim = nil
			ownLane(lane)
		end
	end
end

-- one look at every lane (the loop's body; the tests call it directly)
local function tick()
	local now = deps.now()
	-- where every player is (one body a player)
	local here: { { p: any, pos: Vector3 } } = {}
	for _, p in deps.players() do
		local b = deps.bodyOf(p)
		if b then
			table.insert(here, { p = p, pos = b.Position })
		end
	end
	for _, lane in all do
		-- a. a claim that outlived its run
		if lane.claim and not claimLive(lane) then
			lane.claim = nil
		end
		local nearest, nd, curD = nil, math.huge, nil
		for _, h in here do
			local d = (h.pos - lane.centre).Magnitude
			if d < nd then
				nearest, nd = h.p, d
			end
			if h.p == lane.free then
				curD = d
			end
		end
		-- b. who simulates a free lane
		if not lane.claim then
			local cur = lane.free
			if cur and (curD == nil or curD > N.OwnKeep or not alive(cur)) then
				cur = nil
			end
			if cur then
				if nearest ~= cur and nd < (curD :: number) - N.Swap then
					cur = nearest
				end
			elseif nearest and nd <= N.Own then
				cur = nearest
			end
			lane.free = cur
		end
		ownLane(lane)
		-- c / d. free play: stood up again once dirty long enough and the deck is clear
		if not lane.claim and (nd <= N.Look or lane.dirtyT) then
			local anyAnchored = false
			for _, pin in lane.pins.list do
				if pin.anchored then
					anyAnchored = true
					break
				end
			end
			if not anyAnchored then
				local down = Bowl.count(lane.pins) > 0
				if not down then
					lane.dirtyT = nil
				else
					lane.dirtyT = lane.dirtyT or now
					if now - lane.dirtyT >= N.Restand and nd > N.Clear then
						stand(lane)
					end
				end
			end
		elseif lane.claim then
			lane.dirtyT = nil
		end
	end
end
BowlPins._tick = tick

local warnedAt = -math.huge
function BowlPins.init(ctx: any)
	if started then
		return
	end
	started = true
	ctxRef = ctx
	local world = deps.world
	local top = world:FindFirstChild("ActivityPins")
	if not top then
		top = Instance.new("Folder")
		top.Name = "ActivityPins"
		top.Parent = world
	end
	for _, row in Activities.Places do
		if row.kind ~= "bowl" or not row.lanes or not row.pin then
			continue
		end
		local f = top:FindFirstChild(row.id)
		if f then
			f:ClearAllChildren()
		else
			f = Instance.new("Folder")
			f.Name = row.id
			f.Parent = top
		end
		local list = {}
		for k, lane in row.lanes do
			local L = {
				row = row,
				k = k,
				folder = f,
				pins = Bowl.build(f, row, lane, k),
				centre = Rules.v3(lane.deck.box.p),
				claim = nil,
				free = nil,
				dirtyT = nil,
				gen = 0,
			}
			for _, pin in L.pins.list do
				(pin :: any).anchored = true
			end
			list[k] = L
			table.insert(all, L)
			stand(L)
		end
		rows[row.id] = list
	end
	deps.spawn(function()
		while true do
			deps.wait(N.Tick)
			local ok, err = pcall(tick)
			if not ok and os.clock() - warnedAt > 30 then
				warnedAt = os.clock()
				warn("[BowlPins] " .. tostring(err))
			end
		end
	end)
end

return BowlPins
