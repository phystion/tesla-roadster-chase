--!strict
-- AdminRun: Admin Abuse's run on this server (Config.Run, "RUN FOR REWARDS"). A player is in it from when the run starts (or they join while it's on)
-- until it ends or they've reached the last mark. Their chase runs once their client says it's ready (in the world: the film over, not in the
-- tutorial, the garage or a menu): the server starts one whenever they have none, whatever police mode they picked. The cops play by the run's own
-- table (RunRules.difficulty: the stage and their car) through ChaseService.override (hooks.lua).
-- The bar counts the seconds they're chased, driving MinSpeed+ over the ground, not cuffed, not on a stunt piece the cops don't follow onto. ONE GO
-- (user: "once the run for rewards is done its done"): their chase ending (caught, mostly) ends their run: what the marks paid stays theirs, nothing
-- starts again, saved (profile.adminRun = { id, paid, done }), so rejoining or another server doesn't start it again either. The last mark gives the
-- exclusive paint and ends it the same way. When the run ends (its hour, or the panel's STOP) every chase it started ends: no fine, no pot.
-- A server playing the film puts its players in only as their film ends (Run.start's later = true, then Run.join on their client's "done" / "skip",
-- or everyone left as the film's time is over), so nothing of the run shows before or during the film.
-- The client reads player attributes: AdminRun (true while in it), RunTime (whole seconds), RunPaid (marks paid), RunStage, RunOver ("caught" |
-- "done" as it ends).
--   Run.bind({ chase =, data =, shop =, police =, net = })
--   Run.start(id, untilT, later?) / Run.stop() / Run.active() -> boolean / Run.id() -> string? / Run.joinAll()
--   Run.join(player) / Run.leave(player) / Run.ready(player, on)
--   Run.difficultyFor(player) -> (d, name)?      (ChaseService.override)
--   Run.state(player) -> any                      (tests)

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local AA = Shared:WaitForChild("AdminAbuse")
local Config = require(AA:WaitForChild("Config"))
local RunRules = require(AA:WaitForChild("RunRules"))
local CC = require(Shared:WaitForChild("ChaseConfig"))

local R = Config.Run
local Run = {}

type Runner = {
	time: number, -- s counted in this go
	stage: number,
	paid: number,
	ready: boolean,
	done: boolean,
	power: number,
	powerAt: number,
	hadChase: boolean,
	lastPos: Vector3?,
	lastAt: number,
	speed: number,
	slowAt: number?,
	written: { [string]: any },
}

local S: any = {}
local current: { id: string, untilT: number }? = nil
local runners: { [Player]: Runner } = {}
local conn: RBXScriptConnection? = nil
local acc = 0

Run.now = function(): number
	return workspace:GetServerTimeNow()
end
Run.clock = os.clock -- (tests put fakes here)

local function put(player: Player, r: Runner, name: string, value: any)
	if r.written[name] ~= value then
		r.written[name] = value
		player:SetAttribute(name, value)
	end
end

local function clear(player: Player, r: Runner?)
	for _, name in { "AdminRun", "RunTime", "RunPaid", "RunStage", "RunOver" } do
		if r then
			r.written[name] = nil
		end
		if player.Parent then
			player:SetAttribute(name, nil)
		end
	end
end

local function profileOf(player: Player): any
	local D = S.data
	local ok, p = pcall(function()
		return D and D:get(player)
	end)
	return if ok and type(p) == "table" then p else nil
end

local function powerOf(player: Player): number
	local D = S.data
	local ok, stats = pcall(function()
		return D and D.stats and D:stats(player)
	end)
	return if ok then RunRules.power(stats) else 0
end

-- the chase this run started, ended (no fine, no pot: its table has neither); never one of the player's own
local function endChase(player: Player)
	local C = S.chase
	if not C then
		return
	end
	local d = C:difficultyOf(player)
	if d and d.AdminRun then
		pcall(C.setMode, C, player, "None", true)
	end
end

local function save(player: Player, r: Runner)
	local profile = profileOf(player)
	if profile and current then
		profile.adminRun = { id = current.id, paid = r.paid, done = r.done or nil }
	end
end

local function pay(player: Player, r: Runner, i: number)
	local m = R.Marks[i]
	r.paid = i
	save(player, r)
	local profile = profileOf(player)
	if m.paint and profile then
		-- (R.PaintId: "AdminPurple" since 2026-11-28; "AdminGreen" 11-21 .. 11-28 (still the Money Run's own-ladder paint), "Blaze" (Admin Blue)
		-- before: owners keep both. Granted whatever else the profile owns.
		-- A record's `paid` / `done` belong to one run id, so a player who took Admin Blue in an earlier run starts a new run at 0 and can earn this.)
		profile.owned = if type(profile.owned) == "table" then profile.owned else {}
		profile.owned.Paint = if type(profile.owned.Paint) == "table" then profile.owned.Paint else {}
		profile.owned.Paint[R.PaintId] = true
	end
	if m.crate and S.shop and S.shop.giveCrate then
		pcall(S.shop.giveCrate, S.shop, player, m.crate, 1)
	end
	if m.cash and m.cash > 0 and S.data then
		pcall(S.data.addCash, S.data, player, m.cash, "AdminRun") -- (it pushes the profile)
	end
	if S.data then
		pcall(S.data.push, S.data, player)
	end
	if S.net then
		pcall(S.net.fire, player, "AdminAbuse", "runPaid", { i = i, cash = m.cash, crate = m.crate, paint = m.paint and R.PaintId or nil })
	end
end

-- Their run is over: the last mark, or caught. What it paid stays; it doesn't start again.
local function finish(player: Player, r: Runner, why: string)
	r.done = true
	save(player, r)
	if S.data then
		pcall(S.data.push, S.data, player)
	end
	endChase(player)
	put(player, r, "RunPaid", r.paid)
	put(player, r, "RunOver", why)
	put(player, r, "AdminRun", nil)
end

local function step(dt: number)
	local cur = current
	if not cur then
		return
	end
	if Run.now() >= cur.untilT then
		Run.stop()
		return
	end
	local C = S.chase
	local P = S.police
	if not C then
		return
	end
	local t = Run.clock()
	for player, r in runners do
		if not player.Parent then
			runners[player] = nil
			continue
		end
		if r.done then
			continue
		end
		-- how fast they're really going over the ground (not the physics velocity a wedged car can shake up)
		local body = C:bodyOf(player)
		if body then
			if not r.lastPos then
				r.lastPos, r.lastAt = body.Position, t
			elseif t - r.lastAt >= 0.5 then
				local d = body.Position - (r.lastPos :: Vector3)
				r.speed = Vector3.new(d.X, 0, d.Z).Magnitude / (t - r.lastAt)
				r.lastPos, r.lastAt = body.Position, t
			end
		else
			r.lastPos, r.speed = nil, 0
		end
		local cuffed = player:GetAttribute("Cuffed") ~= nil or player:GetAttribute("Arrest") ~= nil
		local heat = C:heatOf(player)
		if heat <= 0 then
			if r.hadChase then
				-- their chase is over (caught, mostly): so is their run
				finish(player, r, "caught")
				continue
			end
			if r.ready and not cuffed then
				if t - r.powerAt > 5 then
					r.power, r.powerAt = powerOf(player), t
				end
				local ok, started = pcall(C.startChase, C, player, "Normal")
				if ok and started then
					r.hadChase = true
				end
			end
		else
			r.hadChase = true
			local onStunt = body ~= nil and P ~= nil and P.isStuntAt ~= nil and P:isStuntAt(body.Position)
			-- (11-06, user: "For the top bar timer run from cia its not counting properly": it stopped at every corner, bump or knock-down under
			-- 20 studs/s. Now it counts at MinSpeed and up, and through any slow moment shorter than SlowGrace s; only a real stop stops it.)
			local moving = r.speed >= R.MinSpeed
			if moving then
				r.slowAt = nil
			elseif not r.slowAt then
				r.slowAt = t
			end
			moving = moving or (r.slowAt ~= nil and t - (r.slowAt :: number) < (R.SlowGrace or 0))
			if r.ready and C:isChased(player) and not cuffed and moving and not onStunt then
				r.time += dt
				r.stage = math.max(r.stage, math.min(RunRules.marksPassed(r.time), #R.Stages - 1))
				local passed = RunRules.marksPassed(r.time)
				while r.paid < passed and not r.done do
					pay(player, r, r.paid + 1)
					if r.paid >= #R.Marks then
						finish(player, r, "done")
					end
				end
			end
		end
		if not r.done then
			put(player, r, "RunTime", math.floor(r.time))
			put(player, r, "RunPaid", r.paid)
			put(player, r, "RunStage", r.stage)
		end
	end
end

local function ensureLoop()
	if conn then
		return
	end
	acc = 0
	conn = RunService.Heartbeat:Connect(function(dt)
		acc += dt
		if acc >= R.Tick then
			local d = acc
			acc = 0
			local ok, err = pcall(step, d)
			if not ok then
				warn("[AdminRun] " .. tostring(err))
			end
		end
	end)
end

function Run.bind(services: any)
	S = services
	if S.chase then
		-- chained (the heist port, 2026-11-06): MissionService's chase quests set a ChaseService.override too, and the
		-- services start in parallel; whichever binds last asks its own first, then the one that was there before
		local prev = S.chase.override
		S.chase.override = function(player: Player)
			local d, name = Run.difficultyFor(player)
			if d then
				return d, name
			end
			if type(prev) == "function" then
				return prev(player)
			end
			return nil, nil
		end
	end
end

function Run.active(): boolean
	return current ~= nil and Run.now() < current.untilT
end

function Run.id(): string?
	return if current then current.id else nil
end

function Run.join(player: Player)
	local cur = current
	if not cur or runners[player] then
		return
	end
	local paid, over = 0, false
	local profile = profileOf(player)
	local saved = profile and profile.adminRun
	if type(saved) == "table" and saved.id == cur.id then
		paid = math.clamp(math.floor(tonumber(saved.paid) or 0), 0, #R.Marks)
		over = saved.done == true
	end
	local r: Runner = {
		time = 0, stage = 0, paid = paid, ready = false, done = over or paid >= #R.Marks, power = powerOf(player), powerAt = Run.clock(),
		hadChase = false, lastPos = nil, lastAt = 0, speed = 0, written = {},
	}
	runners[player] = r
	if not r.done then
		put(player, r, "AdminRun", true)
		put(player, r, "RunTime", 0)
		put(player, r, "RunPaid", paid)
		put(player, r, "RunStage", 0)
	end
	ensureLoop()
end

function Run.leave(player: Player)
	local r = runners[player]
	if not r then
		return
	end
	runners[player] = nil
	endChase(player)
	clear(player, r)
end

-- The client: in the world and free to be chased (on), or not (the garage, a menu, a film).
function Run.ready(player: Player, on: boolean)
	local r = runners[player]
	if r then
		r.ready = on
	end
end

-- later: a film is playing here; its players come in one by one as it ends for them (Run.join), or all at once (Run.joinAll)
function Run.start(id: string, untilT: number, later: boolean?)
	if current and current.id == id then
		return
	end
	-- (an hour that's over never stops the run on now: 11-07, an old row read again used to end it here first)
	if untilT <= Run.now() then
		return
	end
	if current then
		Run.stop()
	end
	current = { id = id, untilT = untilT }
	if not later then
		Run.joinAll()
	end
	ensureLoop()
end

function Run.joinAll()
	for _, player in Players:GetPlayers() do
		Run.join(player)
	end
end

function Run.stop()
	current = nil
	for player in runners do
		Run.leave(player)
	end
	if conn then
		conn:Disconnect()
		conn = nil
	end
end

function Run.difficultyFor(player: Player): (any, string?)
	local r = runners[player]
	if not r or r.done or not current then
		return nil, nil
	end
	return RunRules.difficulty(CC, r.stage, r.power, r.time) -- (the run's seconds: the first minute's part, Config.Run.Opening)
end

function Run.state(player: Player): any
	local r = runners[player]
	if not r then
		return nil
	end
	return { time = r.time, stage = r.stage, paid = r.paid, ready = r.ready, done = r.done, power = r.power, speed = r.speed, hadChase = r.hadChase }
end

Run.step = step -- (tests drive it by hand)

return Run
