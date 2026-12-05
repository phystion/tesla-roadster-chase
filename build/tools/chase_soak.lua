-- build/tools/chase_soak.lua: a long chase on the REAL map with the REAL police code, in a running solo test, server side (2026-11-05, user: "theres
-- absolutely no bug if a player spends a really long time on a chase, and cops always will follow them and not randomly stop").
-- The car is anchored and moved along the real road network at a set speed, so nothing a driver does can end the run, and the cops (real CarPhysics, real
-- PoliceOffroad, PoliceRoof, traffic, roads) have to keep up. Each second it logs every cop of the player. Then the car stops: do they come, and is the pot paid?
-- It only reads the game's state, plus the test's own profile (a mock or session one, never the live store).
-- Start (eval_server_runtime, after the test is tagged): return loadstring(<this file>)()({ segs = { ... } })   Results: _G.__soak
return function(opts: any)
	local Players = game:GetService("Players")
	local SSS = game:GetService("ServerScriptService")
	local RS = game:GetService("ReplicatedStorage")
	local Stats = game:GetService("Stats")
	local LogService = game:GetService("LogService")
	local RunService = game:GetService("RunService")
	local PS = require(SSS.Services.PoliceService)
	local CS = require(SSS.Services.ChaseService)
	local AS = require(SSS.Services.ArrestService)
	local DS = require(SSS.Services.DataService)
	local CharS = require(SSS.Services.CharacterService)
	local VS = require(SSS.Services.VehicleService)
	local Traffic = require(RS.Shared.Traffic)
	local RN = require(RS.Shared.RoadNetwork)
	local g = Traffic.graph(RN)

	local player = Players:GetPlayers()[1]
	assert(player, "no player")
	local S: any = { segs = {}, warns = {}, warnCount = 0, running = true, stop = false, started = os.clock(), phase = "setup", checks = {} }
	_G.__soak = S

	LogService.MessageOut:Connect(function(msg, kind)
		if kind == Enum.MessageType.MessageWarning or kind == Enum.MessageType.MessageError then
			S.warnCount += 1
			if #S.warns < 80 then
				table.insert(S.warns, string.format("%.0f %s", os.clock() - S.started, string.sub(msg, 1, 220)))
			end
		end
	end)

	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.RespectCanCollide = true
	local function filter()
		local list = {}
		for _, name in { "Cars", "LocalTraffic", "LocalEffects", "ChaseFx" } do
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
		params.FilterDescendantsInstances = list
	end

	-- the walk along the roads
	local M: any = { speed = 0, on = false }
	local function nearestNode(pos: Vector3): string
		local best, bd = nil, math.huge
		for name, p in g.nodes do
			if g.adj[name] and #g.adj[name] > 0 then
				local d = (p - pos).Magnitude
				if d < bd then
					best, bd = name, d
				end
			end
		end
		return best
	end
	local rng = Random.new(opts.seed or 20261105)
	local function pickNext(at: string, from: string?): string
		local links = g.adj[at]
		local list = {}
		for _, l in links do
			if l.other ~= from then
				table.insert(list, l)
			end
		end
		if #list == 0 then
			return links[1].other
		end
		-- mostly straight on: a person doesn't turn at every junction
		local dir = if from then (g.nodes[at] - g.nodes[from]) else nil
		if dir and rng:NextNumber() < 0.7 then
			local best, bd = list[1], -2
			for _, l in list do
				local v = g.nodes[l.other] - g.nodes[at]
				local c = Vector3.new(v.X, 0, v.Z).Unit:Dot(Vector3.new(dir.X, 0, dir.Z).Unit)
				if c > bd then
					best, bd = l, c
				end
			end
			return best.other
		end
		return list[rng:NextInteger(1, #list)].other
	end
	local function startWalk(ch: BasePart)
		M.a = nearestNode(ch.Position)
		M.b = pickNext(M.a, nil)
		M.s = 0
		M.clock = 0
	end
	local filterAt = 0
	RunService.Heartbeat:Connect(function(dt)
		if not M.on or S.stop then
			return
		end
		local car = VS:getCar(player)
		local ch = car and car.PrimaryPart
		if not ch then
			return
		end
		ch.Anchored = true
		M.clock += dt
		local v = M.speed
		if M.corners and M.clock % 12 < 2.5 then
			v = math.min(v, 75) -- slowing for a turn, still over any drive-off speed
		end
		if os.clock() - filterAt > 2 then
			filterAt = os.clock()
			filter()
		end
		if M.circle then
			-- off the road: round a circle over open ground, at the ground's height
			M.angle = (M.angle or 0) + v / M.circle.radius * dt
			local a = M.angle
			local x, z = M.circle.x + math.cos(a) * M.circle.radius, M.circle.z + math.sin(a) * M.circle.radius
			local down = workspace:Raycast(Vector3.new(x, 400, z), Vector3.new(0, -600, 0), params)
			local at = Vector3.new(x, (if down then down.Position.Y else 2) + 2.2, z)
			local dir = Vector3.new(-math.sin(a), 0, math.cos(a))
			ch.CFrame = CFrame.lookAt(at, at + dir)
			ch.AssemblyLinearVelocity = dir * v
			ch.AssemblyAngularVelocity = Vector3.zero
			return
		end
		M.s += v * dt
		local pa, pb = g.nodes[M.a], g.nodes[M.b]
		local len = (pb - pa).Magnitude
		while M.s >= len do
			M.s -= len
			local nextB = pickNext(M.b, M.a)
			M.a, M.b = M.b, nextB
			pa, pb = g.nodes[M.a], g.nodes[M.b]
			len = (pb - pa).Magnitude
		end
		local k = M.s / math.max(1, len)
		local base = pa:Lerp(pb, k) + Vector3.new(0, g.top, 0)
		local hit = workspace:Raycast(base + Vector3.new(0, 8, 0), Vector3.new(0, -24, 0), params)
		local y = (if hit then hit.Position.Y else base.Y) + 2.2
		local p = Vector3.new(base.X, y, base.Z)
		local d = pb - pa
		local flat = Vector3.new(d.X, 0, d.Z)
		flat = if flat.Magnitude > 0.1 then flat.Unit else Vector3.new(0, 0, -1)
		ch.CFrame = CFrame.lookAt(p, p + flat)
		ch.AssemblyLinearVelocity = flat * v
		ch.AssemblyAngularVelocity = Vector3.zero
	end)

	local function copsNow(body: BasePart?): any
		local r: any = { n = 0, moving = 0, hold = 0, fly = 0, air = 0, roof = 0, trapped = 0, oncoming = 0, near = math.huge, list = {} }
		local now = os.clock()
		for _, c in PS:cops() do
			if c.target == player and c.chassis and c.chassis.Parent then
				r.n += 1
				local sp = c.chassis.AssemblyLinearVelocity.Magnitude
				if sp > 8 then
					r.moving += 1
				end
				if c.holding then r.hold += 1 end
				if c.flying then r.fly += 1 end
				if c.air then r.air += 1 end
				if c.onRoof then r.roof += 1 end
				if c.trapped then r.trapped += 1 end
				if c.oncoming then r.oncoming += 1 end
				local d = if body then (c.chassis.Position - body.Position).Magnitude else math.huge
				if d < r.near then
					r.near = d
				end
				table.insert(r.list, { c = c, d = d, sp = sp, stale = now - (c.progressAt or now) })
			end
		end
		return r
	end

	local function describe(r: any): string
		local parts = {}
		table.sort(r.list, function(a, b) return a.d < b.d end)
		for i = 1, math.min(6, #r.list) do
			local e = r.list[i]
			local c = e.c
			table.insert(parts, string.format("%.0f@%.0f %s%s%s%s%s%s stale %.0f", e.d, e.sp, tostring(c.mode), if c.useRoute then " route" else "", if c.holding then " HOLD" else "", if c.flying then " fly" else "", if c.air then " air" else "", if c.onRoof then " roof" else "", e.stale))
		end
		return table.concat(parts, "; ")
	end

	local function waitSeated(limit: number): boolean
		local t0 = os.clock()
		while os.clock() - t0 < limit and not S.stop do
			local car = VS:getCar(player)
			if car and CharS:rideOf(player) == car then
				return true
			end
			if car and player:GetAttribute("Cuffed") == nil and not AS:isArresting(player) then
				pcall(CharS.seat, CharS, player, car, "DriverSeat")
			end
			task.wait(0.5)
		end
		return false
	end

	local function setCar(seg: any)
		local p = DS:get(player)
		local L = seg.level or 0
		p.levels = { Boost = L, Speed = L, Handling = L }
		p.equipped = p.equipped or {}
		p.equipped.Engine = seg.engine
		p.owned = p.owned or {}
		p.owned.Engine = p.owned.Engine or {}
		p.owned.Engine.Hyper = true
		p.chases = math.max(p.chases or 0, 3)
	end

	task.spawn(function()
		for index, seg in opts.segs do
			if S.stop or not player.Parent then
				break
			end
			local R: any = {
				name = string.format("%s car %d%s", seg.d, seg.speed, if seg.corners then " corners" else ""),
				seconds = 0, noCops = 0, noCopsMost = 0, still = 0, stillMost = 0, far = 0, farMost = 0, unpaid = 0, unpaidMost = 0, nears = {}, copsSum = 0,
				staleNearMost = 0, stillNotes = {}, timeline = {},
			}
			table.insert(S.segs, R)
			S.phase = R.name .. ": starting"
			waitSeated(25)
			setCar(seg)
			local car = VS:getCar(player)
			local ch = car and car.PrimaryPart
			if car then
				car:SetAttribute("TopSpeed", seg.speed)
			end
			if ch then
				startWalk(ch)
			end
			M.circle = seg.circle
			M.speed, M.corners, M.on = seg.speed, seg.corners == true, true
			CS:setMode(player, seg.d)
			local t0 = os.clock()
			while (player:GetAttribute("Heat") or 0) <= 0 and os.clock() - t0 < 25 and not S.stop do
				task.wait(0.25)
			end
			R.startedAfter = os.clock() - t0
			local cash0 = DS:get(player).cash
			local rem0 = table.clone(PS.debugRemovals or {})
			local warp0 = table.clone(PS.debugWarps or {})
			local mem0 = Stats:GetTotalMemoryUsageMb()
			local lastEarned, s, curNone, curStill, curFar, curUnpaid = 0, 0, 0, 0, 0, 0
			local jumped = false
			while s < seg.seconds and not S.stop and player.Parent do
				task.wait(1)
				s += 1
				S.phase = string.format("%s: %d of %d s", R.name, s, seg.seconds)
				if seg.jumpAt and s == seg.jumpAt and not jumped then
					jumped = true
					CS:addProgress(player, seg.jump or 3600) -- as if the chase had already run this long
				end
				if (player:GetAttribute("Heat") or 0) <= 0 then
					R.ended = string.format("the chase ended at %d s: Cuffed %s, mode %s", s, tostring(player:GetAttribute("Cuffed")), tostring(player:GetAttribute("PoliceMode")))
					break
				end
				local body = CS:bodyOf(player)
				local r = copsNow(body)
				local earned = player:GetAttribute("ChaseEarned") or 0
				R.seconds += 1
				R.copsSum += r.n
				table.insert(R.nears, r.near)
				curNone = if r.n == 0 then curNone + 1 else 0
				if r.n == 0 then
					R.noCops += 1
				end
				R.noCopsMost = math.max(R.noCopsMost, curNone)
				curStill = if r.moving == 0 then curStill + 1 else 0
				if r.moving == 0 then
					R.still += 1
				end
				R.stillMost = math.max(R.stillMost, curStill)
				if curStill == 5 and #R.stillNotes < 12 then
					table.insert(R.stillNotes, string.format("%d s: %d cops none moving: %s", s, r.n, describe(r)))
				end
				curFar = if r.near > 600 then curFar + 1 else 0
				if r.near > 600 then
					R.far += 1
				end
				R.farMost = math.max(R.farMost, curFar)
				curUnpaid = if earned <= lastEarned then curUnpaid + 1 else 0
				if earned <= lastEarned then
					R.unpaid += 1
				end
				R.unpaidMost = math.max(R.unpaidMost, curUnpaid)
				lastEarned = earned
				for _, e in r.list do
					if e.d <= 200 and e.stale > R.staleNearMost then
						R.staleNearMost = e.stale
					end
				end
				if s % 60 == 0 then
					table.insert(R.timeline, string.format("%ds time %s level %s pot %d cops %d moving %d near %.0f hb %.1f mem %.0f cars %d", s, tostring(player:GetAttribute("ChaseTime")), tostring(player:GetAttribute("Heat")), earned, r.n, r.moving, r.near, Stats.HeartbeatTimeMs or 0, Stats:GetTotalMemoryUsageMb(), #workspace.Cars:GetChildren()))
				end
			end
			R.memFrom, R.memTo = mem0, Stats:GetTotalMemoryUsageMb()
			local function diff(now: any, was: any): any
				local out = {}
				for k, v in now do
					local d = v - (was[k] or 0)
					if d ~= 0 then
						out[k] = d
					end
				end
				return out
			end
			R.removed = diff(PS.debugRemovals or {}, rem0)
			R.warps = diff(PS.debugWarps or {}, warp0)
			table.sort(R.nears)
			local function pick(q: number): number
				return if #R.nears > 0 then R.nears[math.clamp(math.ceil(#R.nears * q), 1, #R.nears)] else -1
			end
			R.nearMedian, R.near90, R.near99, R.nearWorst = pick(0.5), pick(0.9), pick(0.99), pick(1)
			R.nears = nil
			R.copsAverage = R.copsSum / math.max(1, R.seconds)
			-- now it stops: do they come, and is it paid?
			if (player:GetAttribute("Heat") or 0) > 0 and not S.stop then
				S.phase = R.name .. ": stopped, waiting for the arrest"
				local pot = player:GetAttribute("ChaseEarned") or 0
				R.potAtStop = pot
				M.on = false
				if ch and ch.Parent then
					ch.AssemblyLinearVelocity = Vector3.zero
					ch.Anchored = false
				end
				local t1 = os.clock()
				while (player:GetAttribute("Heat") or 0) > 0 and os.clock() - t1 < 60 and not S.stop do
					task.wait(0.25)
				end
				R.caughtAfter = if (player:GetAttribute("Heat") or 0) <= 0 then os.clock() - t1 else nil
				R.finalMode = player:GetAttribute("PoliceMode")
				R.cashDelta = DS:get(player).cash - cash0
				if not R.caughtAfter then
					local body = CS:bodyOf(player)
					local r = copsNow(body)
					R.notCaught = string.format("not caught in 60 s, %d cops: %s; arresting %s", r.n, describe(r), tostring(AS:isArresting(player)))
					CS:setMode(player, "None")
				end
				task.wait(5) -- the CAUGHT screen and the release
				local t2 = os.clock()
				R.seatedAgain = waitSeated(20)
				R.seatedAfter = os.clock() - t2
				R.copsLeft = copsNow(CS:bodyOf(player)).n
			end
			M.on = false
			task.wait(3)
		end
		-- a very long chase's pay isn't capped
		pcall(function()
			local before = DS:get(player).cash
			DS:addCash(player, 2500000, "soak")
			S.checks.bigCredit = DS:get(player).cash - before
		end)
		S.total = os.clock() - S.started
		S.phase = "done"
		S.running = false
	end)
	return "started"
end
