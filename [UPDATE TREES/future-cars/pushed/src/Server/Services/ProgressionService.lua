--!strict
-- ProgressionService: quests, the career chain and daily rewards (numbers in ProgressConfig).
-- Everything is counted here on the server from server-side facts only:
--   miles / flyMiles / mph / fly / height   sampled from each player's own car while they drive it
--                       (horizontal displacement capped at a plausible speed; teleports and resets
--                       ignored; FLY from the server-mirrored Flying attribute)
--   chase / chaseHard   the server's ChaseTime / ChaseDifficulty player attributes (longest chase)
--   chaseTime / chaseHardTime / chaseExtremeTime / chaseInsaneTime   seconds in a chase of that mode or
--                       harder, adding up over chases (same attributes)
--   stunts, loops, wallrides, nearMiss, takedowns   ChaseService's paid rewards (hook below)
--   props, trees, lamps PropService's accepted breaks (hook below)
--   crates              ShopService: a crate bought with cash (hook)
--   chases, fines       ChaseService:caught: a police chase played to the catch (chases: the tutorial's
--                       starter mission; TutorialService calls tutorialCredit at its quest step)
--   active              seconds of active play: your car or character moved 2+ studs in a
--                       half-second sample within the last 8 s (idling / AFK never counts)
--   bumps, flips, flipOvers   TrafficService: reported by the client (flipOvers: seen by the server), checked
--   coins               CoinService: a coin picked up, checked
--   climbs              here: their car arriving on a building's roof (a RideWall building) up its
--                       wall: upright on the roof, on lower ground ClimbHeight+ studs below within the
--                       last ClimbWithin s, the FLY jets off all that time
--   opens               ShopService: a crate opened (bought, or from the inventory)
-- Starter missions (ProgressConfig.Starter) and the career step have their own
-- counters from 0 (profile.starter.prog / profile.careerProg): nothing is ever pre-completed
-- from lifetime totals or earlier play (user: "new quests player gets should be reset").
-- The quests after the starter missions (one per tier) are stored in the profile, so rejoining never
-- rerolls them; a claimed one is replaced QuestRenew.AfterClaim s after its claim and any one
-- QuestRenew.Life s after it was given (2026-11-01; until then the day's three, from the user id + UTC
-- day). Claims are server checks.
-- Hooks (one-line calls from other services; they are pcall-safe no-ops if this is missing):
--   ProgressionService:onReward(player, kind, extra)   ChaseService:reward / :takedown
--   ProgressionService:onProp(player)                  PropService accepted a break
-- Studio: the attribute TimeOffset (seconds) on this module shifts "now" for tests.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CollectionService = game:GetService("CollectionService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local ProgressConfig = require(Shared.ProgressConfig)
local ChaseConfig = require(Shared.ChaseConfig)
local Net = require(Shared.Net)
local DataService = require(script.Parent.DataService)
local BOOST_BONUS = require(Shared.DriveConfig).AChassis.Boost.TopSpeedBonus

local ProgressionService = {}

local SAMPLE = 0.5 -- seconds between car samples
local PUSH_EVERY = 3 -- progress pushes to the client at most this often
local isStudio = RunService:IsStudio()

type Track = {
	pos: Vector3?, seq: number?, dirty: boolean, pushedAt: number, car: Model?, bodyPos: Vector3?, movedAt: number?,
	lowAt: number?, lowY: number?, onRoof: boolean?, flewAt: number?, climbAt: number?,
}
local ACTIVE_STEP = 2 -- studs per sample that count as moving
local ACTIVE_WINDOW = 8 -- seconds after the last movement that still count as playing
local ACTIVE_JUMP = 400 -- a bigger step in one sample is a teleport / respawn (not movement)
local STREET_Y = 2.7 -- the chassis' height on a street (road top 0.4 + ride height 2.3): height 0
local STUDS_PER_M = 2.5 -- the speedometer's scale (Config.MphPerStud 0.9: 1 stud/s = 0.4 m/s)
local tracks: { [Player]: Track } = {}

-- CLIMB (2026-11-01, user: "Climb x buildings"): the car arrives on a building's roof (a part of a RideWall
-- building, the ones a car can drive up: AChassis/WallRide) up its wall: upright on it, CLIMB_HEIGHT+
-- studs above the ground it was last on, that ground left at most CLIMB_WITHIN s before, the FLY jets
-- off since. Ground under the car = one ray down per sample; in the air or on a wall nothing changes.
local CLIMB_HEIGHT = 14
local CLIMB_WITHIN = 10
local CLIMB_GAP = 3 -- s between two climbs counted
local climbParams = RaycastParams.new()
climbParams.FilterType = Enum.RaycastFilterType.Exclude
climbParams.RespectCanCollide = true
local rideWallOf: { [Instance]: boolean } = {} -- map part -> inside a RideWall building (the map doesn't change)
local function onRideWall(part: Instance): boolean
	local v = rideWallOf[part]
	if v == nil then
		v = false
		local a: Instance? = part
		while a and a ~= workspace do
			if CollectionService:HasTag(a, "RideWall") then
				v = a:GetAttribute("RideDoors") ~= true -- (a place cars drive into: its upper deck is no roof)
				break
			end
			a = a.Parent
		end
		rideWallOf[part] = v
	end
	return v == true
end

local function climbCheck(player: Player, t: Track, car: Model, ch: BasePart, same: boolean)
	local now = os.clock()
	if not same then
		t.lowAt, t.lowY, t.onRoof = nil, nil, nil -- another car, or a teleport: start over
	end
	if car:GetAttribute("Flying") == true then
		t.flewAt = now
	end
	climbParams.FilterDescendantsInstances = { workspace:FindFirstChild("Cars") or car, player.Character :: any }
	local hit = workspace:Raycast(ch.Position, Vector3.new(0, -9, 0), climbParams)
	if not hit or hit.Normal.Y < 0.8 then
		return
	end
	local high = onRideWall(hit.Instance) and ch.CFrame.UpVector.Y > 0.8 and t.lowY ~= nil and hit.Position.Y - (t.lowY :: number) >= CLIMB_HEIGHT
	if not high then
		t.lowAt, t.lowY, t.onRoof = now, hit.Position.Y, false
	elseif not t.onRoof then
		t.onRoof = true
		if t.lowAt and now - t.lowAt <= CLIMB_WITHIN and (t.flewAt or -math.huge) < t.lowAt and now - (t.climbAt or -math.huge) >= CLIMB_GAP then
			t.climbAt = now
			ProgressionService:record(player, "climbs", 1)
		end
	end
end

local function lazy(name: string): any
	local m = script.Parent:FindFirstChild(name)
	if not m then
		return nil
	end
	local ok, mod = pcall(require, m)
	return if ok and type(mod) == "table" then mod else nil
end

function ProgressionService.now(): number
	local offset = if isStudio then (script:GetAttribute("TimeOffset") or 0) else 0
	return os.time() + offset
end

local function today(): number
	return ProgressConfig.dayOf(ProgressionService.now())
end

-- the clients' "today" (badges, calendars) is the server's day
local function publishDay(player: Player)
	local d = today()
	if player:GetAttribute("ProgressDay") ~= d then
		player:SetAttribute("ProgressDay", d)
	end
end

local function trackOf(player: Player): Track
	local t = tracks[player]
	if not t then
		t = { dirty = false, pushedAt = 0 }
		tracks[player] = t
	end
	return t
end

-- The quests after the starter missions (ProgressConfig.QuestRenew): one slot per tier, list[i] =
-- QuestTiers[i]. A slot gets a new quest when it has none (or one whose id is gone), AfterClaim s after its
-- quest was claimed, and Life s after it was given, claimed or not. True when anything changed.
local questRng = Random.new()
local function hasCrate(profile: any): boolean
	for _, n in (type(profile.crates) == "table" and profile.crates or {}) do
		if type(n) == "number" and n > 0 then
			return true
		end
	end
	return false
end
local function questAllowed(def: any, profile: any): boolean
	if def.needsCrate and not hasCrate(profile) then
		return false
	end
	if not def.mode then
		return true
	end
	local d = ChaseConfig.Difficulty[def.mode]
	return d ~= nil and not ChaseConfig.locked(d, profile.levels, profile.owned)
end
-- A new quest entry for slot i: no goal the other slots show (rollQuest).
local function newQuest(profile: any, list: any, i: number, tier: string, avoid: string?, now: number): any
	local taken = {}
	for j, o in list do
		if j ~= i then
			table.insert(taken, o)
		end
	end
	local nq = ProgressConfig.rollQuest(tier, questRng, avoid, taken, function(def)
		return questAllowed(def, profile)
	end)
	return { id = nq.id, tier = tier, metric = nq.metric, target = nq.target, progress = 0, claimed = false, at = now }
end
local function refreshQuests(_player: Player, profile: any): boolean
	local R = ProgressConfig.QuestRenew
	local now = ProgressionService.now()
	local list = profile.quests.list
	local changed = false
	for i, tier in ProgressConfig.QuestTiers do
		local e = list[i]
		local due = e == nil or ProgressConfig.questDef(e.id) == nil or e.tier ~= tier
			or now >= (tonumber(e.at) or 0) + R.Life
			or (e.claimed == true and now >= (tonumber(e.claimedAt) or now) + R.AfterClaim)
		if due then
			list[i] = newQuest(profile, list, i, tier, e and e.id, now)
			changed = true
		end
	end
	return changed
end
-- The starter list has just been finished: its slot gets ProgressConfig.AfterStarter, if that is on offer now.
local function afterStarter(profile: any)
	local def, tier = ProgressConfig.questDef(ProgressConfig.AfterStarter)
	local slot = if tier then table.find(ProgressConfig.QuestTiers, tier) else nil
	local cur = slot and profile.quests.list[slot]
	if def and slot and questAllowed(def, profile) and not (cur and cur.id == def.id) then
		profile.quests.list[slot] = { id = def.id, tier = tier, metric = def.metric, target = def.target, progress = 0, claimed = false, at = ProgressionService.now() }
	end
end

-- Adds to a count metric or raises a best metric, for the lifetime totals and the quests on show.
function ProgressionService:record(player: Player, metric: string, value: number)
	local def = ProgressConfig.Metrics[metric]
	local profile = DataService:get(player)
	if not def or not profile or type(value) ~= "number" or value ~= value or value <= 0 then
		return
	end
	local changed = refreshQuests(player, profile)
	local life = profile.life
	if def.kind == "best" then
		if value > (life[metric] or 0) then
			life[metric] = value
			changed = true
		end
	else
		life[metric] = (life[metric] or 0) + value
		changed = true
	end
	-- the starter missions on show, then the career step: their own counters
	local st = profile.starter
	for _, e in ProgressConfig.starterView(profile) do
		if e.def.metric == metric then
			local cur = st.prog[e.def.id] or 0
			local nv = if def.kind == "best" then math.max(cur, value) else cur + value
			if nv ~= cur then
				st.prog[e.def.id] = nv
				changed = true
			end
		end
	end
	local step = ProgressConfig.Career[profile.career]
	if step and step.metric == metric then
		local cur = profile.careerProg or 0
		local nv = if def.kind == "best" then math.max(cur, value) else cur + value
		if nv ~= cur then
			profile.careerProg = nv
			changed = true
		end
	end
	for _, q in profile.quests.list do
		if q.metric == metric and not q.claimed then
			if def.kind == "best" then
				if value > q.progress then
					q.progress = value
					changed = true
				end
			else
				q.progress += value
			end
		end
	end
	if changed then
		trackOf(player).dirty = true
	end
end

-- ChaseService hook: a paid trick / near miss / takedown.
local STUNT_METRIC = { ["LOOP"] = "loops", ["WALL RIDE"] = "wallrides" }
function ProgressionService:onReward(player: Player, kind: string, extra: any?)
	if kind == "Stunt" then
		local name = type(extra) == "table" and extra.name or ""
		if name ~= "AIR ROLL" and name ~= "RING" then -- (RING: the SKY PARK's air rings, RingService, 2026-11-07: a lap of 10 is no 10 stunts)
			self:record(player, "stunts", 1)
		end
		local m = STUNT_METRIC[name]
		if m then
			self:record(player, m, 1)
		end
	elseif kind == "NearMiss" then
		self:record(player, "nearMiss", 1)
	elseif kind == "Wrecked" or kind == "Takedown" then
		self:record(player, "takedowns", 1)
	end
end

-- PropService hook: the server accepted this player's break (kind = PropConfig.Kinds key).
function ProgressionService:onProp(player: Player, kind: string?)
	self:record(player, "props", 1)
	if kind == "Tree" then
		self:record(player, "trees", 1)
	elseif kind == "Lamp" then
		self:record(player, "lamps", 1)
	end
end

-- TutorialService hook (its quest step, 2026-10-31): the tutorial's starter mission (a police chase,
-- ProgressConfig.tutorialStarter) counts the tutorial's own chase. Only needed for a profile that was
-- caught before that mission existed (mid-tutorial at the update): it then counted nothing. Needs a
-- catch on record (profile.chases); the claim itself stays the usual server check.
function ProgressionService:tutorialCredit(player: Player)
	local profile = DataService:get(player)
	local _, def = ProgressConfig.tutorialStarter()
	if not profile or not def or (tonumber(profile.chases) or 0) < 1 then
		return
	end
	local st = profile.starter
	if st.claimed[def.id] or (st.prog[def.id] or 0) >= def.target then
		return
	end
	st.prog[def.id] = def.target
	DataService:push(player)
end

-- Grants a reward table { cash?, crate? }. The caller pushes.
local function grant(player: Player, profile: any, reward: any)
	if reward.cash then
		profile.cash = math.min(1e12, profile.cash + reward.cash)
	end
	if reward.crate then
		local Shop = lazy("ShopService")
		if Shop then
			Shop:giveCrate(player, reward.crate, 1)
		end
	end
end

local function claimQuest(player: Player, which: string)
	local profile = DataService:get(player)
	if not profile then
		return
	end
	refreshQuests(player, profile)
	local si = string.match(which, "^s(%d+)$")
	if si then
		local def = ProgressConfig.Starter[tonumber(si) or 0]
		local st = profile.starter
		if not def or st.claimed[def.id] or (st.prog[def.id] or 0) < def.target then
			return
		end
		st.claimed[def.id] = true
		st.prog[def.id] = nil
		grant(player, profile, def)
		if #ProgressConfig.starterAll(profile) == 0 then
			afterStarter(profile)
		end
		DataService:push(player)
		Net.fire(player, "Reward", { kind = "Starter", cash = def.cash, crate = def.crate })
		return
	end
	if which == "career" then
		local step = ProgressConfig.Career[profile.career]
		if not step or (profile.careerProg or 0) < step.target then
			return
		end
		grant(player, profile, step)
		-- the last step's prize (Career Yellow): owned and on at once
		local slot, id = step.item and step.item[1], step.item and step.item[2]
		if slot and type(profile.owned[slot]) == "table" then
			profile.owned[slot][id] = true
			profile.equipped[slot] = id
		end
		profile.career += 1
		profile.careerProg = 0 -- the next step starts from 0
		local nextStep = ProgressConfig.Career[profile.career]
		profile.careerMetric = nextStep and nextStep.metric or nil
		DataService:push(player)
		Net.fire(player, "Reward", { kind = "Career", cash = step.cash, crate = step.crate })
		if slot then
			Net.fire(player, "Reward", { kind = "Robux", career = true, slot = slot, item = id }) -- (the unlock screen)
		end
		return
	end
	if which == "invite" then
		local inv = profile.invite
		if type(inv) ~= "table" or inv.sent ~= true or inv.claimed == true then
			return
		end
		inv.claimed = true
		grant(player, profile, ProgressConfig.Invite)
		DataService:push(player)
		Net.fire(player, "Reward", { kind = "Quest", crate = ProgressConfig.Invite.crate })
		return
	end
	local q = profile.quests.list[tonumber(which) or 0]
	if not q or q.claimed or q.progress < q.target then
		return
	end
	q.claimed = true
	q.claimedAt = ProgressionService.now() -- (a new quest in this slot QuestRenew.AfterClaim s later)
	local reward = ProgressConfig.questDef(q.id) or {}
	grant(player, profile, reward)
	DataService:push(player)
	Net.fire(player, "Reward", { kind = "Quest", cash = reward.cash, crate = reward.crate })
end

local function claimDaily(player: Player)
	local profile = DataService:get(player)
	if not profile then
		return
	end
	local day = today()
	local idx, can, streak = ProgressConfig.dailyState(profile.daily, day)
	if not can then
		return
	end
	local reward = ProgressConfig.Daily[idx]
	profile.daily = { last = day, streak = streak }
	grant(player, profile, reward)
	DataService:push(player)
	Net.fire(player, "Reward", { kind = "Daily", day = idx, cash = reward.cash, crate = reward.crate })
end

-- Car samples: miles, top speed, FLY seconds; chase times from the server's attributes.
local function sample(player: Player, dt: number)
	local t = trackOf(player)
	local CS = lazy("CharacterService")
	local VS = lazy("VehicleService")
	local car = VS and VS:getCar(player)
	local ch = car and car.PrimaryPart
	local driving = ch ~= nil and CS ~= nil and CS:isDriving(player)
	if driving and car and ch then
		local seq = car:GetAttribute("TeleportSeq")
		local pos = ch.Position
		climbCheck(player, t, car, ch, t.car == car and t.seq == seq)
		if t.car == car and t.pos and t.seq == seq then
			local d = Vector3.new(pos.X - t.pos.X, 0, pos.Z - t.pos.Z).Magnitude
			local top = (car:GetAttribute("TopSpeed") or 120) :: number
			if d <= (top * 1.6 + 20) * dt then
				ProgressionService:record(player, "miles", d / ProgressConfig.StudsPerMile)
				if car:GetAttribute("Flying") == true then
					ProgressionService:record(player, "flyMiles", d / ProgressConfig.StudsPerMile)
				end
			end
		end
		t.pos, t.seq, t.car = pos, seq, car
		local v = ch.AssemblyLinearVelocity
		local speed = Vector3.new(v.X, 0, v.Z).Magnitude
		local top = (car:GetAttribute("TopSpeed") or 120) :: number
		-- (a body's bigger BOOST reaches past x1.5: Devlo X's x1.525; the margin over the boosted top kept, 1.5 exactly for a body without one)
		if speed <= top * (1.5 + BOOST_BONUS * ((car:GetAttribute("BoostScale") or 1) - 1)) then
			ProgressionService:record(player, "mph", math.floor(speed * Config.MphPerStud))
		end
		if car:GetAttribute("Flying") == true then
			ProgressionService:record(player, "fly", dt)
		end
		ProgressionService:record(player, "height", math.floor((pos.Y - STREET_Y) / STUDS_PER_M))
	else
		t.pos, t.car = nil, nil
	end
	-- active play: the car (driving) or the character moved this sample
	local body = if driving and ch then ch else (player.Character and player.Character:FindFirstChild("HumanoidRootPart")) :: BasePart?
	if body then
		local p = body.Position
		if t.bodyPos then
			local step = Vector3.new(p.X - t.bodyPos.X, 0, p.Z - t.bodyPos.Z).Magnitude
			if step >= ACTIVE_STEP and step <= ACTIVE_JUMP then
				t.movedAt = os.clock()
			end
		end
		t.bodyPos = p
	else
		t.bodyPos = nil
	end
	if t.movedAt and os.clock() - t.movedAt <= ACTIVE_WINDOW then
		ProgressionService:record(player, "active", dt)
	end
	if (player:GetAttribute("Heat") or 0) > 0 then
		local secs = player:GetAttribute("ChaseTime") or 0
		local diff = player:GetAttribute("ChaseDifficulty")
		local d = if type(diff) == "string" then ChaseConfig.Difficulty[diff] else nil
		local cuffed = player:GetAttribute("Cuffed") ~= nil
		if d and not d.NoPolice then
			ProgressionService:record(player, "chase", secs)
			if not cuffed then
				ProgressionService:record(player, "chaseTime", dt)
			end
		end
		local stars = if d then d.Stars or 0 else 0
		if stars >= 3 then
			ProgressionService:record(player, "chaseHard", secs) -- HARD or harder (EXTREME / INSANE count too)
		end
		if not cuffed then
			if stars >= 3 then
				ProgressionService:record(player, "chaseHardTime", dt)
			end
			if stars >= 4 then
				ProgressionService:record(player, "chaseExtremeTime", dt)
			end
			if stars >= 5 then
				ProgressionService:record(player, "chaseInsaneTime", dt)
			end
		end
	end
end

function ProgressionService:Init()
	DataService:addSanitizer(function(profile, raw)
		if type(raw.daily) == "table" then
			local last, streak = tonumber(raw.daily.last), tonumber(raw.daily.streak)
			profile.daily = { last = if last then math.floor(last) else -1, streak = if streak then math.clamp(math.floor(streak), 0, 1e6) else 0 }
		end
		if type(raw.life) == "table" then
			for metric in ProgressConfig.Metrics do
				local v = tonumber(raw.life[metric])
				if v and v == v and v > 0 then
					profile.life[metric] = math.min(v, 1e9)
				end
			end
		end
		profile.career = math.clamp(math.floor(tonumber(raw.career) or 1), 1, #ProgressConfig.Career + 1)
		-- starter: { claimed, prog }; the old flat form { [id] = true } keeps its claims and
		-- starts every open mission from 0
		profile.starter = { claimed = {}, prog = {} }
		local rs = raw.starter
		if type(rs) == "table" then
			local claimed = if type(rs.claimed) == "table" then rs.claimed else rs
			local prog = if type(rs.prog) == "table" then rs.prog else {}
			for _, def in ProgressConfig.Starter do
				if claimed[def.id] == true then
					profile.starter.claimed[def.id] = true
				else
					local v = tonumber(prog[def.id])
					if v and v == v and v > 0 then
						profile.starter.prog[def.id] = math.min(v, 1e9)
					end
				end
			end
		end
		local cp = tonumber(raw.careerProg)
		profile.careerProg = if cp and cp == cp and cp > 0 then math.min(cp, 1e9) else 0
		-- a career step whose goal changed (ProgressConfig.CareerWas: step 4 SMASH -> BUMP CARS on 2026-11-01)
		-- starts again from 0; careerMetric = the goal the saved progress belongs to
		local step = ProgressConfig.Career[profile.career]
		local was = if type(raw.careerMetric) == "string" then raw.careerMetric else ProgressConfig.CareerWas[profile.career]
		if step and was ~= step.metric then
			profile.careerProg = 0
		end
		profile.careerMetric = if step then step.metric else nil
		-- quests: list[i] = the QuestTiers[i] slot (QuestRenew). A quest whose id is gone (every daily quest from
		-- before 2026-11-01) leaves its slot empty and gets a new one right here.
		local q = raw.quests
		if type(q) == "table" and type(q.list) == "table" then
			local now = ProgressionService.now()
			local list = {}
			for _, e in q.list do
				local def, tier = ProgressConfig.questDef(type(e) == "table" and e.id or "")
				local slot = if tier then table.find(ProgressConfig.QuestTiers, tier) else nil
				if def and tier and slot and not list[slot] then
					local at = tonumber(e.at) or now
					local claimed = e.claimed == true
					list[slot] = {
						id = def.id, tier = tier, metric = def.metric, target = def.target,
						progress = math.max(0, tonumber(e.progress) or 0), claimed = claimed,
						at = if at == at then at else now, claimedAt = if claimed then (tonumber(e.claimedAt) or now) else nil,
					}
				end
			end
			for i, tier in ProgressConfig.QuestTiers do
				if not list[i] then
					list[i] = newQuest(profile, list, i, tier, nil, now)
				end
			end
			profile.quests = { v = 2, list = list }
		end
		local inv = raw.invite
		profile.invite = { sent = type(inv) == "table" and inv.sent == true, claimed = type(inv) == "table" and inv.claimed == true }
	end)
	Net.on("ClaimQuest", function(player, which)
		if #which <= 10 then
			claimQuest(player, which)
		end
	end)
	Net.on("ClaimDaily", function(player)
		claimDaily(player)
	end)
	-- Roblox's invite window closed (the Invite a friend quest; Roblox doesn't tell who was invited)
	Net.on("InviteSent", function(player)
		local profile = DataService:get(player)
		local inv = profile and profile.invite
		if type(inv) == "table" and inv.sent ~= true then
			inv.sent = true
			DataService:push(player)
		end
	end)
end

function ProgressionService:Start()
	DataService:OnProfileReady(function(player, profile)
		publishDay(player)
		if refreshQuests(player, profile) then
			DataService:push(player)
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		tracks[player] = nil
	end)
	local dayAt = 0
	while true do
		task.wait(SAMPLE)
		local now = os.clock()
		local newDay = now - dayAt > 10
		if newDay then
			dayAt = now
		end
		for _, player in Players:GetPlayers() do
			local profile = DataService:get(player)
			if profile then
				local ok, err = pcall(sample, player, SAMPLE)
				if not ok then
					warn("[ProgressionService]", err)
				end
				local t = trackOf(player)
				if newDay then
					publishDay(player)
				end
				-- every sample: a quest due for renewal (QuestRenew)
				if refreshQuests(player, profile) then
					t.dirty = true
				end
				if t.dirty and now - t.pushedAt >= PUSH_EVERY then
					t.dirty = false
					t.pushedAt = now
					DataService:push(player)
				end
			end
		end
	end
end

return ProgressionService
