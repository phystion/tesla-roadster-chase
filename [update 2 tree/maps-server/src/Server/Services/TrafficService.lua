--!strict
--[[
	TrafficService (chase agent): builds the deterministic traffic plan (Shared/Traffic) at
	start, sends its wire form to every client (TrafficPlan remote), pays near misses and
	makes police suffer traffic. Traffic itself never exists on the server: every pose is
	Traffic.at(car, workspace:GetServerTimeNow()).

	API
	  TrafficService:plan() -> plan?                 (inflated, for other services)
	  TrafficService:query(pos, radius) -> { {car, cf, speed, dist} }   (now)
	  TrafficService:wrecksNear(pos, radius) -> { {cf, size} }   (reported traffic wrecks)
	Wrecks: traffic wrecks are client physics (TrafficController), so a client reports a resting
	wreck near police (Wreck remote; validated against the knocked car's lane pose at the knock
	time, size / count / range capped, 45 s life). The server keeps an anchored invisible box
	for it in collision group "WreckBlock", which collides with "Police" only (no invisible
	walls for players), and pursuing cops steer around it (PoliceService dodgeTraffic).
	Near miss: a player car at NearMissSpeed+ passes alongside a traffic car with a side gap
	of NearMissMin..NearMissMax studs (no contact) -> ChaseService:nearMiss(player) (since
	2026-10-23 no cash: it lifts the near-miss multiplier on driving income, ChaseConfig.Rewards
	.NearMulti), once per car per NearMissPerCarCooldown, token bucket per player.
	FLIP OVER (2026-10-26): a player car turning over (a flip) right above a traffic car, a cop or
	another player's car counts as a near miss too (ChaseConfig.Traffic.FlipOver*; popup word
	"FLIP OVER"), same cooldown and bucket, one per flip.
	Ground races (2026-11-07, ChaseConfig.Traffic.RaceOff, Traffic.raceOff): a player racing on a ground track sees no traffic, so
	none of it counts for them: no near miss, no FLIP OVER over a traffic car (over a cop or another player's car as before), no BUMP.
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Net"))
local ChaseConfig = require(Shared:WaitForChild("ChaseConfig"))
local Traffic = require(Shared:WaitForChild("Traffic"))

local TC = ChaseConfig.Traffic
local TrafficService = {}

local wire: any = nil
local plan: any = nil
local sent: { [Player]: boolean } = {}
local services: { [string]: any } = {}

type Track = { side: number, along: number, at: number }
local tracks: { [Player]: { [number]: Track } } = {}
local lastMiss: { [Player]: { [any]: number } } = {} -- traffic car id, or "cop:<name>" / "car:<userId>" (flip-overs)
local buckets: { [Player]: { tokens: number, at: number } } = {}
local flipSeen: { [Player]: number } = {} -- os.clock() a flip's spin was last seen
local spinLow: { [Player]: boolean } = {} -- the spin has slowed right down since (a new flip may start)
local flipDone: { [Player]: boolean } = {} -- this flip has had its FLIP OVER (one per flip)
local fastSeen: { [Player]: number } = {} -- os.clock() this player's car last did Traffic.Hits.Fly or so
local lastBump: { [Player]: { [number]: number } } = {} -- traffic car id -> os.clock() it last counted as a bump

-- reported wrecks: per player, car id -> block
type Wreck = { block: BasePart, expires: number }
local wrecks: { [Player]: { [number]: Wreck } } = {}
local WRECK_GROUP = "WreckBlock"
local WRECK_LIFE = 45
local WRECK_MAX = 8
local wreckFolder: Folder? = nil

local function wreckGroup()
	local PhysicsService = game:GetService("PhysicsService")
	pcall(function()
		if not PhysicsService:IsCollisionGroupRegistered(WRECK_GROUP) then
			PhysicsService:RegisterCollisionGroup(WRECK_GROUP)
		end
		-- groups may be registered after us: set every pair each time (cheap)
		for _, g in PhysicsService:GetRegisteredCollisionGroups() do
			PhysicsService:CollisionGroupSetCollidable(WRECK_GROUP, g.name, g.name == "Police")
		end
	end)
end

local function dropWreck(player: Player, id: number)
	local list = wrecks[player]
	local w = list and list[id]
	if w then
		list[id] = nil
		w.block:Destroy()
	end
end

local function onWreck(player: Player, id: number, t: number, cf: CFrame, size: Vector3)
	if not plan then
		return
	end
	local car = plan.cars[id]
	local now = workspace:GetServerTimeNow()
	if not car or t > now + 1 or now - t > 120 then
		return
	end
	if size.X ~= size.X or size.Magnitude > 30 or size.X < 1 or size.Y < 1 or size.Z < 1 then
		return
	end
	local pos = cf.Position
	if pos.X ~= pos.X or (Traffic.state(car, t).Position - pos).Magnitude > 150 then
		return
	end
	local csm = script.Parent:FindFirstChild("ChaseService") -- (svc is declared further down)
	local CS: any = if csm then require(csm :: ModuleScript) else nil
	local mine = CS and CS:carOf(player)
	if not mine or not mine.PrimaryPart or ((mine.PrimaryPart :: BasePart).Position - pos).Magnitude > 600 then
		return
	end
	local list = wrecks[player]
	if not list then
		list = {}
		wrecks[player] = list
	end
	local w = list[id]
	if not w then
		local n, oldest, oldestId = 0, math.huge, nil
		for wid, x in list do
			n += 1
			if x.expires < oldest then
				oldest, oldestId = x.expires, wid
			end
		end
		if n >= WRECK_MAX and oldestId then
			dropWreck(player, oldestId)
		end
		if not wreckFolder or not wreckFolder.Parent then
			local f = Instance.new("Folder")
			f.Name = "Wrecks"
			f.Parent = workspace
			wreckFolder = f
		end
		wreckGroup()
		local b = Instance.new("Part")
		b.Name = "WreckBlock"
		b.Anchored = true
		b.Transparency = 1
		b.CanQuery = false
		b.CanTouch = false
		b.CastShadow = false
		b.TopSurface = Enum.SurfaceType.Smooth
		b.BottomSurface = Enum.SurfaceType.Smooth
		b.CollisionGroup = WRECK_GROUP
		b.Parent = wreckFolder
		w = { block = b, expires = 0 }
		list[id] = w
	end
	local ww = w :: Wreck
	ww.block.Size = Vector3.new(math.min(size.X, 12), math.min(size.Y, 10), math.min(size.Z, 22))
	ww.block.CFrame = cf
	ww.expires = os.clock() + WRECK_LIFE
end

function TrafficService:wrecksNear(pos: Vector3, radius: number): { { cf: CFrame, size: Vector3 } }
	local out = {}
	for _, list in wrecks do
		for _, w in list do
			if (w.block.Position - pos).Magnitude <= radius then
				table.insert(out, { cf = w.block.CFrame, size = w.block.Size })
			end
		end
	end
	return out
end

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

function TrafficService:plan(): any
	return plan
end

function TrafficService:query(pos: Vector3, radius: number): { any }
	if not plan then
		return {}
	end
	return Traffic.query(plan, pos, radius, workspace:GetServerTimeNow())
end

local function sendTo(player: Player)
	if wire and player.Parent and not sent[player] then
		sent[player] = true
		Net.fire(player, "TrafficPlan", wire)
	end
end

local function takeToken(player: Player): boolean
	local b = buckets[player]
	local now = os.clock()
	if not b then
		b = { tokens = TC.NearMissBurst, at = now }
		buckets[player] = b
	end
	b.tokens = math.min(TC.NearMissBurst, b.tokens + (now - b.at) * TC.NearMissRate)
	b.at = now
	if b.tokens < 1 then
		return false
	end
	b.tokens -= 1
	return true
end

-- Near misses (20 Hz) -----------------------------------------------------------------------

-- FLIP OVER (2026-10-26, user: "flipping over a car should also be like a near miss to the x
-- multi"): my car's centre over another car's footprint (rel = my centre in that car's frame,
-- hw / hl its half size, ride = that frame's height over its ground) and FlipOverMinY..MaxY
-- above its ground, while my car turns over: a near miss (same per-car cooldown, token bucket).
-- The server sees my car a moment after my client had it there (and a cop / another player's car
-- a moment before my client drew it), so the other car also counts where it was lag[1]..lag[2] s
-- (+ ping) back: rel moves by vel (its velocity in its own frame) x that time, a straight sweep
-- tested against the footprint (slab test).
local function flipOver(player: Player, key: any, rel: Vector3, vel: Vector3, lag: { number }, hw: number, hl: number, ride: number)
	local h = rel.Y + ride
	if flipDone[player] or h < TC.FlipOverMinY or h > TC.FlipOverMaxY then
		return -- (one per flip, user: "over multiple cars theres many flip over it should just be 1")
	end
	local m = TC.FlipOverMargin
	local lo, hi = lag[1], lag[2] + math.clamp(player:GetNetworkPing(), 0, TC.FlipOverPingMax)
	for i = 1, 2 do
		local p = if i == 1 then rel.X else rel.Z
		local v = if i == 1 then vel.X else vel.Z
		local half = (if i == 1 then hw else hl) + m
		if math.abs(v) < 1e-3 then
			if math.abs(p) > half then
				return
			end
		else
			local a, b = (-half - p) / v, (half - p) / v
			lo, hi = math.max(lo, math.min(a, b)), math.min(hi, math.max(a, b))
		end
	end
	if lo > hi then
		return
	end
	local per = lastMiss[player] or {}
	lastMiss[player] = per
	local now = os.clock()
	if now - (per[key] or -math.huge) >= TC.NearMissPerCarCooldown and takeToken(player) then
		per[key] = now
		flipDone[player] = true
		local CS = svc("ChaseService")
		if CS then
			CS:nearMiss(player, "FLIP OVER")
		end
		local PG = svc("ProgressionService")
		if PG then
			pcall(PG.record, PG, player, "flipOvers", 1)
		end
	end
end

local function nearMisses()
	local CS = svc("ChaseService")
	if not CS or not plan then
		return
	end
	local t = workspace:GetServerTimeNow()
	local now = os.clock()
	for _, player in Players:GetPlayers() do
		local car = CS:carOf(player)
		local list = tracks[player]
		if not car then
			tracks[player] = nil
			continue
		end
		if not list then
			list = {}
			tracks[player] = list
		end
		local ch = car.PrimaryPart :: BasePart
		local pos = ch.Position
		local v = ch.AssemblyLinearVelocity
		local speed = Vector3.new(v.X, 0, v.Z).Magnitude
		if speed >= TC.Hits.Fly * 0.85 then
			fastSeen[player] = now -- (a BUMP report needs this: onBump)
		end
		-- turning over (a flip): spin about its pitch / roll axes, held FlipOverHold s after it was
		-- last seen (the turn slows as it ends, and a car is often passed over just then). A new
		-- flip = the spin rising past FlipOverSpin again after slowing under half of it: only then
		-- can another FLIP OVER count
		local w = ch.AssemblyAngularVelocity
		local up = ch.CFrame.UpVector
		local spin = (w - up * w:Dot(up)).Magnitude
		if spin > TC.FlipOverSpin then
			if spinLow[player] ~= false then
				flipDone[player] = nil
			end
			spinLow[player] = false
			flipSeen[player] = now
		elseif spin < TC.FlipOverSpin * 0.5 then
			spinLow[player] = true
		end
		local flipping = now - (flipSeen[player] or -math.huge) < TC.FlipOverHold
		local seen: { [number]: boolean } = {}
		-- (racing on a ground track their traffic is gone, Traffic.raceOff: none of it counts; cops / players' cars below as before)
		if (speed >= TC.NearMissSpeed * 0.8 or flipping) and not Traffic.raceOff(player) then
			-- (flipping: further out too, for where a car was a moment ago)
			for _, hit in Traffic.query(plan, pos, if flipping then TC.FlipOverQuery else 32, t) do
				local car2 = hit.car
				local cf: CFrame = hit.cf
				local rel = cf:PointToObjectSpace(pos)
				if flipping then
					-- (traffic poses sit on the road and drive along -Z)
					flipOver(player, car2.id, rel, Vector3.new(0, 0, -(hit.speed or 0)), TC.FlipOverLag, car2.width / 2, car2.length / 2, 0)
				end
				if hit.dist <= 32 and math.abs(rel.Y) < 8 then
					local along = rel.Z
					local side = math.abs(rel.X)
					local gap = side - car2.width / 2 - TC.PlayerHalfWidth
					local prev = list[car2.id]
					seen[car2.id] = true
					-- passing = the player's centre crosses the traffic car's middle (z sign flip)
					if prev and (prev.along > 0) ~= (along > 0) and now - prev.at < 0.5 then
						local minGap = math.min(gap, prev.side)
						if minGap >= TC.NearMissMin and minGap <= TC.NearMissMax and speed >= TC.NearMissSpeed then
							local per = lastMiss[player] or {}
							lastMiss[player] = per
							if now - (per[car2.id] or -math.huge) >= TC.NearMissPerCarCooldown and takeToken(player) then
								per[car2.id] = now
								-- the near-miss multiplier (ChaseService; x StuntMult in a chase via the pot)
								CS:nearMiss(player)
							end
						end
					end
					list[car2.id] = { side = gap, along = along, at = now }
				end
			end
		end
		if flipping then
			-- over a cop or another player's car too (their chassis sit at ride height)
			local PS = svc("PoliceService")
			if PS and PS.cops then
				for _, cop in PS:cops() do
					local cc = cop.chassis
					if cc and cc.Parent then
						local ccf = cc.CFrame
						flipOver(player, "cop:" .. cop.model.Name, ccf:PointToObjectSpace(pos), ccf:VectorToObjectSpace(cc.AssemblyLinearVelocity), TC.FlipOverLagRemote, 3.65, 7.75, cop.model:GetAttribute("RideHeight") or 2.6)
					end
				end
			end
			for _, other in Players:GetPlayers() do
				local oc = if other ~= player then CS:carOf(other) else nil
				local op = oc and oc.PrimaryPart
				if op then
					local ocf = op.CFrame
					flipOver(player, "car:" .. other.UserId, ocf:PointToObjectSpace(pos), ocf:VectorToObjectSpace(op.AssemblyLinearVelocity), TC.FlipOverLagRemote, 3.6, 8.5, 2.2)
				end
			end
		end
		for id in list do
			if not seen[id] then
				list[id] = nil
			end
		end
	end
end

-- Police vs traffic (10 Hz) -----------------------------------------------------------------

local function copsInTraffic()
	local PS = svc("PoliceService")
	if not PS or not plan then
		return
	end
	local t = workspace:GetServerTimeNow()
	for _, cop in PS:cops() do
		local ch = cop.chassis
		if ch.Parent then
			local cf = ch.CFrame
			for _, hit in Traffic.query(plan, cf.Position, 24, t) do
				local c = hit.car
				if Traffic.overlapCar(cf, Vector2.new(3.5, 7.3), hit.cf, c) then
					local v = ch.AssemblyLinearVelocity
					local rel = (v - hit.cf.LookVector * hit.speed).Magnitude
					PS:trafficHit(cop, rel)
					break
				end
			end
		end
	end
end

-- BUMP CARS (quests, 2026-11-01, user: "Bump Cars ... not slow speed bumps but enough speed to make a car fly
-- and despawn"): the client threw traffic car id at server time t (TrafficController, Traffic.Hits.Fly+). Checks:
-- this car was doing about that speed within the last 2 s (the crash itself slows it, and the server sees it
-- late), and the car's timetable puts it near this car then. A car counts once per BUMP_AGAIN s.
local BUMP_AGAIN = 20
local function onBump(player: Player, id: number, t: number)
	local tcar = plan and plan.cars[id]
	local clock = os.clock()
	-- (racing on a ground track their client draws no traffic, Traffic.raceOff: nothing to bump)
	if not tcar or math.abs(workspace:GetServerTimeNow() - t) > 3 or clock - (fastSeen[player] or -math.huge) > 2 or Traffic.raceOff(player) then
		return
	end
	local CS = svc("ChaseService")
	local mine = CS and CS:carOf(player)
	local body = mine and mine.PrimaryPart
	if not body then
		return
	end
	local reach = 40 + body.AssemblyLinearVelocity.Magnitude * 0.5
	if (Traffic.state(tcar, t).Position - body.Position).Magnitude > reach then
		return
	end
	local per = lastBump[player]
	if not per then
		per = {}
		lastBump[player] = per
	end
	if clock - (per[id] or -math.huge) < BUMP_AGAIN then
		return
	end
	per[id] = clock
	local PG = svc("ProgressionService")
	if PG then
		pcall(PG.record, PG, player, "bumps", 1)
	end
end

-- FLIP x TIMES (quests): the client started a flip (DriveController, a double tap of FLY); it counts if the
-- server sees the car turning over (nearMisses' spin, flipSeen) half a second later.
local function onFlip(player: Player)
	task.delay(0.5, function()
		if player.Parent and os.clock() - (flipSeen[player] or -math.huge) < 0.7 then
			local PG = svc("ProgressionService")
			if PG then
				pcall(PG.record, PG, player, "flips", 1)
			end
		end
	end)
end

function TrafficService:Init()
	Players.PlayerAdded:Connect(sendTo)
	Net.on("Bump", onBump)
	Net.on("Flip", onFlip)
	Net.on("Wreck", onWreck)
	Net.on("WreckGone", function(player: Player, id: number)
		dropWreck(player, id)
	end)
	task.spawn(function()
		while true do
			task.wait(2)
			local now = os.clock()
			for player, list in wrecks do
				for id, w in list do
					if now > w.expires then
						dropWreck(player, id)
					end
				end
			end
		end
	end)
	Players.PlayerRemoving:Connect(function(p)
		for id in wrecks[p] or {} do
			dropWreck(p, id)
		end
		wrecks[p] = nil
		sent[p] = nil
		tracks[p] = nil
		lastMiss[p] = nil
		buckets[p] = nil
		flipSeen[p] = nil
		spinLow[p] = nil
		flipDone[p] = nil
		fastSeen[p] = nil
		lastBump[p] = nil
	end)
end

function TrafficService:Start()
	if require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("MapsServer")).off("traffic") then
		return -- ([MAPS] Testing Server: Shared/MapsServer.Off)
	end
	local m = Shared:WaitForChild("RoadNetwork", 30)
	if not m then
		warn("[TrafficService] no RoadNetwork: traffic disabled")
		return
	end
	local RN = require(m :: ModuleScript) :: any
	local ok, w, info = pcall(Traffic.build, RN)
	if not ok then
		warn("[TrafficService] plan failed:", w)
		return
	end
	wire = w
	plan = Traffic.inflate(RN, wire)
	print(("[TrafficService] %d cars (%d express in %d tours), %d tours (%d empty), light cycle %.0fs, %d light stops, %d stop-sign stops, %.2fs CPU over %.2fs"):format(info.cars, info.expressCars, info.expressTours, info.tours, info.droppedTours, info.headway, info.stopsAtLights or 0, info.stopSigns or 0, info.seconds, info.wall or info.seconds))
	workspace:SetAttribute("TrafficCars", info.cars)
	for _, p in Players:GetPlayers() do
		sendTo(p)
	end
	local nmAcc, copAcc = 0, 0
	RunService.Heartbeat:Connect(function(dt)
		nmAcc += dt
		copAcc += dt
		if nmAcc >= 0.05 then
			nmAcc = 0
			local ok2, err = pcall(nearMisses)
			if not ok2 then
				warn("[TrafficService] near misses:", err)
			end
		end
		if copAcc >= 0.1 then
			copAcc = 0
			local ok3, err = pcall(copsInTraffic)
			if not ok3 then
				warn("[TrafficService] cops:", err)
			end
		end
	end)
end

return TrafficService
