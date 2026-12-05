--!strict
-- HeliService (2026-11-14): the police helicopters of each chase (Shared/HeliConfig: the user's words, every number, the
-- flight rule). The server flies them as plain numbers (no parts): how many a chase has by its stars and time, where each is,
-- whether one "follows" the player, and the rappel. The chased player's client draws them (Controllers/HeliController) from a
-- report every HeliConfig.Sync s (Net "Heli") and the same flight rule in between.
--
--   * How many: HeliConfig.want(the difficulty row's Stars, ChaseService:elapsed). A new one flies in from Fly.Arrive studs
--     away; one too many (the chase over, an easier row) flies off for Fly.Leave s and is gone. Never teleported.
--   * following(player): one of theirs within Follow.Range (flat). PoliceService thins its teleports while none is
--     (thins(player); HeliConfig.Teleports). Player attribute HeliOn = true meanwhile (tests, HUD).
--   * Rappel (HeliConfig.Rappel): the player stopped for Wait s with none of their police cars within NoCop: the nearest
--     following helicopter comes down over a spot Side studs from them, an officer (ArrestService.makeOfficer) slides down the
--     rope and walks up to them. On the ground he counts as a cop at his place for the pull-over (PoliceService:observe ->
--     officerDist) and, when the bar is full with no police car near, ArrestService takes him as the arresting officer
--     (takeOfficer). Drive off and he gives up.
--   * No helicopters in the tutorial; none for a first-ever NORMAL chase's rappel.
-- Tests: HeliService.deps = { ChaseService =, PoliceService =, ArrestService =, CharacterService = } (stand-ins),
-- HeliService.step(dt), HeliService.state(player), HeliService.sent (the last report per player).
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local H = require(Shared:WaitForChild("HeliConfig"))
local ChaseConfig = require(Shared:WaitForChild("ChaseConfig"))
local SafeZone = require(Shared:WaitForChild("SafeZone"))
local Net = require(Shared:WaitForChild("Net"))
local K = ChaseConfig.Chase

local HeliService = {}
local HS: any = HeliService

type Heli = {
	slot: number,
	pos: Vector3,
	vel: Vector3,
	mode: string, -- "fly" | "rappel" | "leave"
	floor: number?,
	hover: Vector3?, -- rappel: where it hovers
	rope: Vector3?, -- the rope is out, down to here
	leaveAt: number?,
	leaveTo: Vector3?,
}
type Flight = { list: { Heli }, following: boolean, slowSince: number?, lastRappel: number, rappel: any, stars: number? }

local flights: { [Player]: Flight } = {}
local services: { [string]: any } = {}
local rng = Random.new()
HS.sent = {}

local function svc(name: string): any
	local d = HS.deps
	if d then
		return d[name]
	end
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

local function bodyOf(player: Player): BasePart?
	local CS = svc("CharacterService")
	return if CS and CS.bodyOf then CS:bodyOf(player) else nil
end

-- What is under a point from the sky (roofs, towers, the ground): its top, or nil. Cars, people, effects and the map's
-- unseen outer walls don't count.
local rayParams: RaycastParams? = nil
local rayAt = -math.huge
local function skyParams(): RaycastParams
	local now = os.clock()
	if rayParams and now - rayAt < 5 then
		return rayParams
	end
	local p = RaycastParams.new()
	p.FilterType = Enum.RaycastFilterType.Exclude
	p.RespectCanCollide = true
	local list: { Instance } = {}
	for _, name in { "Cars", "LocalTraffic", "LocalEffects", "ChaseFx", "PoliceCars", "Police" } do
		local f = workspace:FindFirstChild(name)
		if f then
			table.insert(list, f)
		end
	end
	local map = workspace:FindFirstChild("Map")
	if map then
		for _, name in { "Bounds", "EdgeBlock" } do
			local f = map:FindFirstChild(name)
			if f then
				table.insert(list, f)
			end
		end
	end
	for _, pl in Players:GetPlayers() do
		if pl.Character then
			table.insert(list, pl.Character)
		end
	end
	p.FilterDescendantsInstances = list
	rayParams, rayAt = p, now
	return p
end

local function topUnder(at: Vector3): number?
	local hit = workspace:Raycast(Vector3.new(at.X, 1600, at.Z), Vector3.new(0, -3200, 0), skyParams())
	return if hit then hit.Position.Y else nil
end

function HeliService:following(player: Player): boolean
	local f = flights[player]
	return f ~= nil and f.following
end

-- PoliceService: are this player's cop teleports thinned now (no helicopter over them)?
function HeliService:thins(player: Player): boolean
	return not self:following(player)
end

-- A rappelled officer on the ground at the player's level: his distance to pos (PoliceService:observe), else nil.
function HeliService:officerDist(player: Player, pos: Vector3, level: number): number?
	local f = flights[player]
	local r = f and f.rappel
	if not r or r.phase ~= "ground" or r.taken or not r.officer or not r.officer.Parent then
		return nil
	end
	local root = r.officer:FindFirstChild("HumanoidRootPart")
	if not root or math.abs(root.Position.Y - pos.Y) > level then
		return nil
	end
	return (root.Position - pos).Magnitude
end

-- ArrestService: the rappelled officer standing by within 80 studs on the player's level becomes the arresting officer.
-- -> { officer, hum, spot (the ground under him) } or nil. He is ArrestService's from here.
function HeliService:takeOfficer(player: Player, pos: Vector3): any
	local d = self:officerDist(player, pos, K.ArrestLevel)
	if not d or d > 80 then
		return nil
	end
	local r = flights[player].rappel
	local root = r.officer:FindFirstChild("HumanoidRootPart") :: BasePart
	r.taken = true
	return { officer = r.officer, hum = r.hum, spot = root.Position - Vector3.new(0, r.hip or 3, 0) }
end

function HeliService.state(player: Player): any
	return flights[player]
end

---------------------------------------------------------------------------------------------------------------------
-- Rappel
---------------------------------------------------------------------------------------------------------------------
-- Where he lands: Side studs from the player on their level, open to the sky up to the helicopter, toward it first.
local function landSpot(at: Vector3, heliPos: Vector3): Vector3?
	local R = H.Rappel
	local AS = svc("ArrestService")
	if not (AS and AS.standOn) then
		return nil
	end
	local to = flat(heliPos - at)
	local a0 = if to.Magnitude > 1 then math.atan2(to.Z, to.X) else 0
	for i = 0, 7 do
		local a = a0 + (if i % 2 == 0 then 1 else -1) * math.ceil(i / 2) * math.pi / 4
		local p = Vector3.new(at.X + math.cos(a) * R.Side, at.Y, at.Z + math.sin(a) * R.Side)
		local hit = AS.standOn(p, 8, K.ArrestLevel)
		if hit and not workspace:Raycast(hit + Vector3.new(0, R.Height, 0), Vector3.new(0, -(R.Height - 4), 0), skyParams()) then
			return hit
		end
	end
	return nil
end

local function runRappel(player: Player, f: Flight, r: any)
	local R = H.Rappel
	local h: Heli = r.heli
	local CS = svc("ChaseService")
	local function alive(): boolean
		return flights[player] == f and f.rappel == r and player.Parent ~= nil and h.mode == "rappel" and CS:isChased(player)
	end
	local function stop()
		if h.mode == "rappel" then
			h.mode = "fly"
		end
		h.hover, h.rope = nil, nil
		if r.officer and r.officer.Parent and not r.taken then
			r.officer:Destroy()
		end
		if f.rappel == r then
			f.rappel = nil
			f.lastRappel = os.clock()
		end
	end
	h.mode = "rappel"
	h.hover = r.spot + Vector3.new(0, R.Height, 0)
	-- 1. over the spot
	local t0 = os.clock()
	while true do
		task.wait(0.1)
		local body = bodyOf(player)
		if not alive() or not body or body.AssemblyLinearVelocity.Magnitude > R.Away or flat(body.Position - r.spot).Magnitude > R.GiveUp or os.clock() - t0 > R.Arrive then
			return stop()
		end
		local dh = (h.hover :: Vector3) - h.pos
		if flat(dh).Magnitude <= R.Close and math.abs(dh.Y) <= 8 then
			break
		end
	end
	-- 2. the rope, and the officer down it
	h.rope = r.spot
	local AS = svc("ArrestService")
	local body = bodyOf(player)
	local look = if body then flat(body.Position - r.spot) else Vector3.new(0, 0, -1)
	look = if look.Magnitude > 0.5 then look.Unit else Vector3.new(0, 0, -1)
	local top = h.pos + Vector3.new(0, -5, 0)
	local officer, hum = AS.makeOfficer(CFrame.lookAt(top, top + look), R.Walk, player.UserId)
	if not officer or not hum then
		return stop()
	end
	r.officer, r.hum = officer, hum
	local root = officer:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root or not alive() then
		return stop()
	end
	r.hip = hum.HipHeight + root.Size.Y / 2
	root.Anchored = true
	officer:SetAttribute("Rappel", true)
	r.phase = "slide"
	local s0 = os.clock()
	while true do
		local k = (os.clock() - s0) / R.Slide
		if k >= 1 then
			break
		end
		if not alive() or not officer.Parent then
			return stop()
		end
		local e = k * k * (3 - 2 * k)
		local from = h.pos + Vector3.new(0, -5, 0)
		local to = r.spot + Vector3.new(0, r.hip, 0)
		local p = from:Lerp(to, e)
		root.CFrame = CFrame.lookAt(p, p + look)
		RunService.Heartbeat:Wait()
	end
	local down = r.spot + Vector3.new(0, r.hip, 0)
	root.CFrame = CFrame.lookAt(down, down + look)
	root.AssemblyLinearVelocity = Vector3.zero
	root.Anchored = false
	pcall(function()
		root:SetNetworkOwner(nil)
	end)
	officer:SetAttribute("Rappel", nil)
	-- the helicopter goes back up; he is on his own
	h.mode = "fly"
	h.hover, h.rope = nil, nil
	r.phase = "ground"
	r.landed = os.clock()
	-- 3. on the ground: he walks up to them; the pull-over is ChaseService's and ArrestService's (officerDist, takeOfficer)
	while os.clock() - r.landed < R.Hold do
		task.wait(0.4)
		if r.taken then
			if f.rappel == r then
				f.rappel = nil
				f.lastRappel = os.clock()
			end
			return
		end
		local b = bodyOf(player)
		if flights[player] ~= f or f.rappel ~= r or not player.Parent or not officer.Parent or not b or not CS:isChased(player) then
			break
		end
		local to = flat(b.Position - root.Position)
		if to.Magnitude > R.GiveUp then
			break
		end
		if to.Magnitude > R.Near then
			hum:MoveTo(b.Position - to.Unit * (R.Near - 2))
		end
	end
	if r.taken then
		if f.rappel == r then
			f.rappel = nil
			f.lastRappel = os.clock()
		end
		return
	end
	stop()
end

local function rappelCheck(player: Player, f: Flight, live: { Heli }, body: BasePart, now: number)
	local R = H.Rappel
	if f.rappel then
		return
	end
	if body.AssemblyLinearVelocity.Magnitude > R.Speed then
		f.slowSince = nil
		return
	end
	f.slowSince = f.slowSince or now
	if now - (f.slowSince :: number) < R.Wait or now - f.lastRappel < R.Every then
		return
	end
	local CS, PS, AS = svc("ChaseService"), svc("PoliceService"), svc("ArrestService")
	if not (CS and PS and AS and AS.makeOfficer) or not CS:isChased(player) or AS:isArresting(player) then
		return
	end
	if (CS.isFirstChase and CS:isFirstChase(player)) or SafeZone.stopsPolice(body.Position) then
		return
	end
	if AS:airGap(body.Position) > K.ArrestAirGap or PS:nearestCop(body.Position, R.NoCop, player, K.ArrestLevel) then
		return
	end
	local best: Heli?, bestD = nil, R.Reach
	for _, h in live do
		local d = flat(h.pos - body.Position).Magnitude
		if h.mode == "fly" and d <= bestD then
			best, bestD = h, d
		end
	end
	if not best then
		return
	end
	local spot = landSpot(body.Position, best.pos)
	if not spot then
		f.slowSince = now -- (nowhere to land here: looked at again after Wait)
		return
	end
	f.rappel = { heli = best, spot = spot, phase = "go" }
	task.spawn(runRappel, player, f, f.rappel)
end

---------------------------------------------------------------------------------------------------------------------
-- Flying them
---------------------------------------------------------------------------------------------------------------------
local function manage(now: number, t: number)
	local F = H.Fly
	local CS = svc("ChaseService")
	if not CS then
		return
	end
	for _, player in (if HS.deps and HS.deps.players then HS.deps.players else Players:GetPlayers()) do
		local d = CS:difficultyOf(player)
		local want = 0
		if d and player:GetAttribute("TutorialActive") ~= true then
			want = H.want(d.Stars, if CS.elapsed then CS:elapsed(player) else 0)
		end
		local f = flights[player]
		if want > 0 and not f then
			f = { list = {}, following = false, slowSince = nil, lastRappel = -math.huge, rappel = nil }
			flights[player] = f
		end
		if not f then
			continue
		end
		if d then
			f.stars = d.Stars -- (how well its helicopters follow: HeliConfig.ByStars[stars].Fly)
		end
		local body = bodyOf(player)
		local tpos = body and body.Position
		local live: { Heli } = {}
		for _, h in f.list do
			if h.mode ~= "leave" then
				table.insert(live, h)
			end
		end
		-- more: they fly in
		while tpos and #live < want do
			local used = {}
			for _, h in live do
				used[h.slot] = true
			end
			local slot = 1
			while used[slot] do
				slot += 1
			end
			local a = rng:NextNumber(0, 2 * math.pi)
			local dir = Vector3.new(math.cos(a), 0, math.sin(a))
			local h: Heli = { slot = slot, pos = tpos + dir * F.Arrive + Vector3.new(0, F.ArriveUp, 0), vel = -dir * H.fly(f.stars).Top * 0.8, mode = "fly" }
			table.insert(f.list, h)
			table.insert(live, h)
		end
		-- fewer: they fly off
		while #live > want do
			local h = table.remove(live) :: Heli
			local away = if tpos then flat(h.pos - tpos) else Vector3.zero
			away = if away.Magnitude > 1 then away.Unit else Vector3.new(1, 0, 0)
			h.mode = "leave"
			h.hover, h.rope = nil, nil
			h.leaveAt = now + F.Leave
			h.leaveTo = h.pos + away * 2000 + Vector3.new(0, 250, 0)
		end
		for i = #f.list, 1, -1 do
			local h = f.list[i]
			if h.mode == "leave" and now >= (h.leaveAt or 0) then
				table.remove(f.list, i)
			end
		end
		-- what is under each, who follows
		local following = false
		for _, h in live do
			local top = topUnder(h.pos)
			local ahead = topUnder(h.pos + flat(h.vel))
			local m = math.max(top or -math.huge, ahead or -math.huge)
			h.floor = if m > -math.huge then m + F.Clear else nil
			if tpos and flat(h.pos - tpos).Magnitude <= (if f.following then H.Follow.Lose else H.Follow.Range) then
				following = true
			end
		end
		if following ~= f.following then
			f.following = following
			player:SetAttribute("HeliOn", if following then true else nil)
		end
		if body and want > 0 then
			local ok, err = pcall(rappelCheck, player, f, live, body, now)
			if not ok then
				warn("[HeliService] rappel:", err)
			end
		end
		-- the report
		local rows = {}
		for _, h in f.list do
			table.insert(rows, { h.slot, h.mode, h.pos, h.vel, h.floor or false, h.hover or false, h.rope or false, h.leaveTo or false })
		end
		HS.sent[player] = { t = t, rows = rows, count = #live, stars = f.stars }
		if not HS.deps then
			Net.fire(player, "Heli", t, #live, rows, f.stars)
		end
		if #f.list == 0 and want == 0 then
			flights[player] = nil -- (the empty report just sent tells the client they are gone)
		end
	end
end

local acc = 0
function HeliService.step(dt: number)
	dt = math.min(dt, 0.1) -- (a hitch: no long leap; the flight just runs a moment late)
	local t = workspace:GetServerTimeNow()
	for player, f in flights do
		local body = bodyOf(player)
		local n = 0
		for _, h in f.list do
			if h.mode ~= "leave" then
				n += 1
			end
		end
		for _, h in f.list do
			if h.mode == "leave" then
				H.step(h, h.leaveTo or h.pos, Vector3.zero, nil, dt, f.stars)
			elseif h.mode == "rappel" and h.hover then
				H.step(h, h.hover, Vector3.zero, nil, dt, H.Rappel.Fly)
			elseif body then
				H.step(h, H.goal(body.Position, h.slot, n, t), body.AssemblyLinearVelocity, h.floor, dt, f.stars)
			end
		end
	end
	acc += dt
	if acc >= H.Sync then
		acc = 0
		manage(os.clock(), t)
	end
end

function HeliService:Init() end

function HeliService:Start()
	RunService.Heartbeat:Connect(function(dt: number)
		local ok, err = pcall(HeliService.step, dt)
		if not ok then
			warn("[HeliService]", err)
		end
	end)
	Players.PlayerRemoving:Connect(function(player: Player)
		local f = flights[player]
		flights[player] = nil
		HS.sent[player] = nil
		local r = f and f.rappel
		if r and r.officer and r.officer.Parent and not r.taken then
			r.officer:Destroy()
		end
	end)
end

return HeliService
