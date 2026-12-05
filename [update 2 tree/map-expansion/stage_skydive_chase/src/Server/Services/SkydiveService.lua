--!strict
--[[
	SkydiveService (SKYDIVE 2026-11-22, contract V: [update 2 tree/map-expansion/contracts/V_parachute_skydive.md): CLOUD
	NINE's parachute and skydive on the server. Numbers: Shared/SkydiveConfig; rules: Shared/Skydive (pure).

	  * THE PARACHUTE: bought once for cash (SkydiveConfig.Shop.Price) from JETT's talk card (MissionService takes the card's
	    ACCEPT and calls SkydiveService:buy). Saved in the profile: profile.skydive = { chute, dives, best, hint } (owner
	    "SkydiveService" in DataService's FIELD_OWNERS; this service's sanitizer below; made here when missing, as
	    MissionService makes profile.missions: sanitizers run only on stored profiles).
	  * THE BAIL-OUT: CharacterService's EXIT asks SkydiveService:canBail(player, car) first; yes = SkydiveService:bail: the
	    driver is taken out where the car is (its position, its velocity), the car is taken away (VehicleService:despawn),
	    player attribute Skydive = "Fall" (the client flies: Controllers/SkydiveController), Net "Skydive" "start". No =
	    EXIT exactly as before (outside the jump zone, on the ground, no parachute, a chase, a race or its lobby, the
	    tutorial, cuffed or being arrested, someone riding along).
	  * THE DIVE, judged here (client-predicted, server-checked): Judge.Hz samples a second of the character's root (it is the
	    player's own physics, replicated): the rings passed on the swept path (Net "Skydive" "ring"; MissionService hears
	    each), the flight's plausibility (Skydive.plausibleStep / sinking: too fast, climbing, hovering = strikes), the dive
	    area, the time cap, the canopy opening by itself at Canopy.AutoOpenY, and what it came down on
	    (Skydive.classify): the islet = done (the score, the car put on the islet beside the target, Net "Skydive" "end");
	    the sea or anything else = put back (Net "Mission" "fall" out: the game's own fade; the car at the runway's head,
	    the player in it; "fall" in). Net "Skydive" ToServer: "open" (JUMP: the canopy) and "land" (the client touched
	    something: judged at once; nothing under it a second later = put back too).
	  * No fall damage, no ragdoll: the character never falls on its own while the dive runs (the client holds its velocity),
	    and nothing here hurts it.
	  * Leaving (or the character's death) mid-dive: the dive is dropped; the car was already gone, so nothing is left.
	API
	  SkydiveService:owns(player) -> boolean
	  SkydiveService:buy(player) -> (ok, why?)         why = "profile" | "owned" | "cash" | "off"
	  SkydiveService:canBail(player, car) -> (ok, why?)
	  SkydiveService:bail(player, car) -> boolean
	  SkydiveService:isDiving(player) -> boolean
	  SkydiveService.tick(now)                         one judge pass (the loop calls it Judge.Hz times a second)
	  SkydiveService.debug(player) -> table?           (checks)
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Net"))
local SkydiveConfig = require(Shared:WaitForChild("SkydiveConfig"))
local Skydive = require(Shared:WaitForChild("Skydive"))

local K = SkydiveConfig
local SkydiveService = {}

-- the put-back's fade: MissionHud draws it from Net "Mission" "fall" by Missions.Rules.Fall's own times (FadeOut 0.25); the
-- car goes down just after the screen is black
local FADE_OUT = 0.25

type DiveState = {
	phase: string, -- "fall" | "canopy"
	bailT: number, -- os.clock of the bail
	launchH: number, -- the car's flat speed at the bail
	launch: number, -- the car's speed at the bail
	prev: Vector3?, -- the last sample
	prevT: number,
	samples: { { t: number, y: number } }, -- the last Judge.Window s of heights
	got: { [number]: boolean },
	count: number,
	strikes: number,
	claimed: number?, -- os.clock the client said it touched down (nothing under it yet)
	over: boolean,
}

local dives: { [Player]: DiveState } = {}
local placing: { [Player]: boolean } = {} -- a put-back under way (no new bail, no CALL CAR: the attribute stays)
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

local function tell(player: Player, key: string)
	pcall(function()
		local lib = (script.Parent.Parent :: any):FindFirstChild("Lib")
		local n = lib and lib:FindFirstChild("Notices")
		if n then
			require(n).tell(player, key)
		end
	end)
end

local function setAttr(player: Player, name: string, v: any)
	if player:GetAttribute(name) ~= v then
		player:SetAttribute(name, v)
	end
end

---------------------------------------------------------------------------------------------------------------------
-- The profile's record
---------------------------------------------------------------------------------------------------------------------
local function sanitize(raw: any): any
	local out = { chute = false, dives = 0, best = 0, hint = false }
	if type(raw) ~= "table" then
		return out
	end
	out.chute = raw.chute == true
	out.hint = raw.hint == true
	local function num(v: any, hi: number): number
		if type(v) ~= "number" or v ~= v or v < 0 then
			return 0
		end
		return math.floor(math.min(v, hi))
	end
	out.dives = num(raw.dives, 1e7)
	out.best = num(raw.best, 1e6)
	return out
end
SkydiveService.sanitize = sanitize -- (checks)

local function record(player: Player): any
	local DS = svc("DataService")
	local profile = DS and DS.get and DS:get(player)
	if not profile then
		return nil
	end
	local r = profile.skydive
	if type(r) ~= "table" then
		r = sanitize(nil)
		profile.skydive = r
	end
	return r
end

function SkydiveService:owns(player: Player): boolean
	local r = record(player)
	return r ~= nil and r.chute == true
end

function SkydiveService:isDiving(player: Player): boolean
	return dives[player] ~= nil or placing[player] == true
end

-- Buy the parachute: the profile in, not owned yet, the cash there. The flag is set before the cash goes (spendCash pushes
-- the profile, flag and all, to the client) and taken back if the spend fails.
function SkydiveService:buy(player: Player): (boolean, string?)
	if not K.Enabled then
		return false, "off"
	end
	local DS = svc("DataService")
	local profile = DS and DS.get and DS:get(player)
	local r = record(player)
	if not profile or not r then
		return false, "profile"
	end
	if r.chute then
		return false, "owned"
	end
	local price = K.Shop.Price
	if type(profile.cash) ~= "number" or profile.cash < price then
		return false, "cash"
	end
	r.chute = true
	if not DS:spendCash(player, price) then
		r.chute = false
		return false, "cash"
	end
	return true, nil
end

---------------------------------------------------------------------------------------------------------------------
-- The bail-out
---------------------------------------------------------------------------------------------------------------------
local function rayParams(player: Player?): RaycastParams
	local p = RaycastParams.new()
	p.FilterType = Enum.RaycastFilterType.Exclude
	p.RespectCanCollide = true
	p.IgnoreWater = false
	local list: { Instance } = {}
	for _, name in { "Cars", "LocalTraffic", "LocalEffects", "ChaseFx", "MissionSpots", "MissionLocal" } do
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
	if player and player.Character and not table.find(list, player.Character) then
		table.insert(list, player.Character)
	end
	p.FilterDescendantsInstances = list
	return p
end

-- nothing solid (water counts as nothing: the car is over the sea) within JumpZone.AirProbe under the car's centre
local function airborne(ch: BasePart): boolean
	local params = rayParams(nil)
	params.IgnoreWater = true
	local res = workspace:Raycast(ch.Position, Vector3.new(0, -K.JumpZone.AirProbe, 0), params)
	return res == nil
end

-- (ok, why): why = "off" | "chute" | "zone" | "ground" | "chase" | "race" | "tutorial" | "arrest" | "busy" | "passenger" | "car"
function SkydiveService:canBail(player: Player, car: Model?): (boolean, string?)
	if not K.Enabled then
		return false, "off"
	end
	if dives[player] or placing[player] then
		return false, "busy"
	end
	local CS = svc("CharacterService")
	if not car or not car.Parent or not car.PrimaryPart or car:GetAttribute("Owner") ~= player.UserId then
		return false, "car"
	end
	if not (CS and CS.isDriving and CS:isDriving(player)) then
		return false, "car"
	end
	-- SKYDIVE review: the zone before the parachute, so an EXIT anywhere else never reads (or makes) profile.skydive
	local ch = car.PrimaryPart :: BasePart
	if not Skydive.inJumpZone(ch.Position) then
		return false, "zone"
	end
	if not SkydiveService:owns(player) then
		return false, "chute"
	end
	if (tonumber(player:GetAttribute("Heat")) or 0) > 0 then
		return false, "chase"
	end
	local Chase = svc("ChaseService")
	if Chase and Chase.isChased then
		local ok, r = pcall(Chase.isChased, Chase, player)
		if ok and r == true then
			return false, "chase"
		end
	end
	if player:GetAttribute("RaceState") ~= nil then
		return false, "race"
	end
	if player:GetAttribute("TutorialActive") == true then
		return false, "tutorial"
	end
	if player:GetAttribute("Cuffed") ~= nil or player:GetAttribute("Arrest") ~= nil then
		return false, "arrest"
	end
	local AS = svc("ArrestService")
	if AS and AS.isArresting then
		local ok, r = pcall(AS.isArresting, AS, player)
		if ok and r == true then
			return false, "arrest"
		end
	end
	local seat = car:FindFirstChild("PassengerSeat")
	if seat and seat:IsA("Seat") and seat.Occupant ~= nil then
		return false, "passenger"
	end
	if not airborne(ch) then
		return false, "ground"
	end
	return true, nil
end

-- Out of the car, where it is, at its speed; the car taken away; the dive begins. true = done.
function SkydiveService:bail(player: Player, car: Model): boolean
	local ok = SkydiveService:canBail(player, car)
	if not ok then
		return false
	end
	local CS = svc("CharacterService")
	local VS = svc("VehicleService")
	local ch = car.PrimaryPart :: BasePart
	local pos = ch.Position
	local vel = ch.AssemblyLinearVelocity
	local look = ch.CFrame.LookVector
	local paint = car:GetAttribute("Paint")
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not char or not root or not root:IsA("BasePart") then
		return false
	end
	CS:unseat(player, nil, true) -- (out of the seat, not placed by a door: the car is about to go)
	local h = Skydive.flat(look) or Vector3.new(0, 0, 1)
	local at = pos + Vector3.new(0, 1.5, 0)
	char:PivotTo(CFrame.lookAt(at, at + h))
	pcall(function()
		root.AssemblyLinearVelocity = vel
	end)
	if VS and VS.despawn then
		VS:despawn(player)
	end
	local now = os.clock()
	dives[player] = {
		phase = "fall", bailT = now, launchH = Vector3.new(vel.X, 0, vel.Z).Magnitude, launch = vel.Magnitude, prev = at, prevT = now,
		samples = { { t = now, y = at.Y } }, got = {}, count = 0, strikes = 0, claimed = nil, over = false,
	}
	setAttr(player, "SkyPaint", if type(paint) == "string" then paint else nil)
	setAttr(player, "Skydive", "Fall")
	local r = record(player)
	local hint = false
	if r then
		r.dives = (r.dives or 0) + 1
		if not r.hint then
			r.hint = true
			hint = true
		end
	end
	Net.fire(player, "Skydive", "start", { pos = at, vel = vel, look = h, hint = hint, total = #Skydive.rings() })
	local MS = svc("MissionService")
	if MS and MS.skydiveEvent then
		pcall(MS.skydiveEvent, player, "bail")
	end
	return true
end

---------------------------------------------------------------------------------------------------------------------
-- The dive's end
---------------------------------------------------------------------------------------------------------------------
local function clearAttrs(player: Player)
	setAttr(player, "Skydive", nil)
	setAttr(player, "SkyPaint", nil)
end

local function missionEvent(player: Player, kind: string, data: any?)
	local MS = svc("MissionService")
	if MS and MS.skydiveEvent then
		local ok, err = pcall(MS.skydiveEvent, player, kind, data)
		if not ok then
			warn("[SkydiveService] mission", kind, err)
		end
	end
end

-- SKYDIVE chase-hole 2026-11-22: the safety net. ChaseService starts no chase while the attribute Skydive is set; if a diver has
-- SKYDIVE chase-hole 2026-11-22: Heat > 0 anyway when they or their car are about to be placed, the chase ends first by ChaseService's
-- SKYDIVE chase-hole 2026-11-22: own no-pay, no-fine path (setMode "None" as from the profile: MissionService's before a quest's chase;
-- SKYDIVE chase-hole 2026-11-22: the pot dropped, the police called off), then the placing goes on as before. Under a pcall: an error
-- SKYDIVE chase-hole 2026-11-22: here never stops the put-back or the islet car.
local function endChaseFirst(player: Player) -- SKYDIVE chase-hole 2026-11-22
	local ok, err = pcall(function() -- SKYDIVE chase-hole 2026-11-22
		local Chase = svc("ChaseService") -- SKYDIVE chase-hole 2026-11-22
		local heat = tonumber(player:GetAttribute("Heat")) or 0 -- SKYDIVE chase-hole 2026-11-22
		if heat <= 0 and Chase and Chase.heatOf then -- SKYDIVE chase-hole 2026-11-22
			heat = tonumber(Chase:heatOf(player)) or 0 -- SKYDIVE chase-hole 2026-11-22
		end -- SKYDIVE chase-hole 2026-11-22
		if heat > 0 and Chase and Chase.setMode then -- SKYDIVE chase-hole 2026-11-22
			Chase:setMode(player, "None", true) -- SKYDIVE chase-hole 2026-11-22
		end -- SKYDIVE chase-hole 2026-11-22
	end) -- SKYDIVE chase-hole 2026-11-22
	if not ok then -- SKYDIVE chase-hole 2026-11-22
		warn("[SkydiveService] chase end:", err) -- SKYDIVE chase-hole 2026-11-22
	end -- SKYDIVE chase-hole 2026-11-22
end -- SKYDIVE chase-hole 2026-11-22
SkydiveService.endChaseFirst = endChaseFirst -- SKYDIVE chase-hole 2026-11-22 (checks)

-- Landed on the islet: the score, the car beside the target, the quest told.
local function landIslet(player: Player, st: DiveState, pos: Vector3)
	st.over = true
	dives[player] = nil
	clearAttrs(player)
	local dist = Skydive.bullDist(pos)
	local score = Skydive.score(st.count, dist)
	local r = record(player)
	local newBest = false
	if r and score > (r.best or 0) then
		r.best = score
		newBest = true
	end
	endChaseFirst(player) -- SKYDIVE chase-hole 2026-11-22
	local VS = svc("VehicleService")
	if VS and VS.spawn then
		local okS, err = pcall(VS.spawn, VS, player, Skydive.carGround("islet"))
		if not okS then
			warn("[SkydiveService] islet car:", err)
		end
	end
	Net.fire(player, "Skydive", "end", {
		result = "islet", rings = st.count, total = #Skydive.rings(), dist = math.floor(dist / K.Hud.StudsPerM + 0.5),
		score = score, best = r and r.best or score, newBest = newBest,
	})
	missionEvent(player, "land", { rings = st.count, score = score })
end

-- The sea, anything else, the judge or the clock: the game's own fade, the car at the runway's head, the player in it.
local function putBack(player: Player, st: DiveState?, why: string)
	if st then
		st.over = true
	end
	dives[player] = nil
	placing[player] = true
	setAttr(player, "SkyPaint", nil)
	setAttr(player, "Skydive", "Back") -- (until the car is down: the client tears its rig down; no CALL CAR meanwhile)
	Net.fire(player, "Mission", "fall", { id = "skydive", phase = "out" })
	Net.fire(player, "Skydive", "end", { result = why, rings = st and st.count or 0, total = #Skydive.rings() })
	missionEvent(player, "putback", { why = why })
	local function place(tries: number)
		if not player.Parent then
			placing[player] = nil
			return
		end
		endChaseFirst(player) -- SKYDIVE chase-hole 2026-11-22
		local VS = svc("VehicleService")
		local CS = svc("CharacterService")
		local car: Model? = nil
		if VS and VS.spawn then
			local ok, res = pcall(VS.spawn, VS, player, Skydive.carGround("runway"))
			car = if ok then res else nil
		end
		local seated = false
		if car and CS and CS.root and CS:root(player) then
			local ok, res = pcall(CS.seat, CS, player, car, "DriverSeat")
			seated = ok and res == true
		end
		if not seated and tries > 0 and car and CS and CS.root and CS:root(player) then
			task.delay(K.PutBack.Retry, place, tries - 1)
			return
		end
		if not seated and car and CS and CS.placeBeside then
			pcall(CS.placeBeside, CS, player, car)
		end
		placing[player] = nil
		clearAttrs(player)
		Net.fire(player, "Mission", "fall", { id = "skydive", phase = "in", placed = car ~= nil })
	end
	task.delay(FADE_OUT + 0.05, place, K.PutBack.Tries)
end
SkydiveService.putBack = function(player: Player, why: string) -- (checks)
	putBack(player, dives[player], why)
end

-- The dive just stops (the character died or went): nothing placed (CharacterService puts a new character by a new car).
local function drop(player: Player, why: string)
	local st = dives[player]
	if not st then
		return
	end
	st.over = true
	dives[player] = nil
	clearAttrs(player)
	missionEvent(player, "putback", { why = why })
end

---------------------------------------------------------------------------------------------------------------------
-- The judge
---------------------------------------------------------------------------------------------------------------------
local function rootOf(player: Player): BasePart?
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if hum and hum.Health > 0 and root and root:IsA("BasePart") then
		return root
	end
	return nil
end

-- what a ray straight down from p finds within Land.Probe: nil | { water = true } | { y }
local function below(player: Player, p: Vector3): any?
	local res = workspace:Raycast(p, Vector3.new(0, -K.Land.Probe, 0), rayParams(player))
	if not res then
		return nil
	end
	if res.Material == Enum.Material.Water then
		return { water = true }
	end
	return { y = res.Position.Y }
end

local function open(player: Player, st: DiveState)
	if st.phase ~= "fall" then
		return
	end
	st.phase = "canopy"
	setAttr(player, "Skydive", "Canopy")
end

local function judge(player: Player, st: DiveState, now: number)
	local root = rootOf(player)
	if not root then
		drop(player, "gone")
		return
	end
	-- SKYDIVE review: a diver has no car (the bail took it); one that has a car again, or is in a race or its lobby, was
	-- taken over by another system (a scheduled race's grid, an admin move): the dive just stops, no put-back (which would
	-- spawn a car on the runway and seat them, out of the race)
	local VS = svc("VehicleService")
	if (VS and VS.getCar and VS:getCar(player) ~= nil) or player:GetAttribute("RaceState") ~= nil then
		drop(player, "taken")
		return
	end
	local pos = root.Position
	local prev, dt = st.prev, now - st.prevT
	if prev and dt > 0 and dt <= K.Judge.MaxGap then
		-- a flight a real dive could make
		local ok = Skydive.plausibleStep(prev, pos, dt, now - st.bailT, st.launchH, st.launch)
		-- the rings on the swept path (only on a plausible one: never through a teleport)
		if ok then
			for _, i in Skydive.crossed(prev, pos, st.got) do
				st.got[i] = true
				st.count += 1
				Net.fire(player, "Skydive", "ring", { index = i, got = st.count, total = #Skydive.rings() })
				missionEvent(player, "ring", { index = i, got = st.count })
			end
		end
		table.insert(st.samples, { t = now, y = pos.Y })
		while #st.samples > 2 and now - st.samples[1].t > K.Judge.Window + 0.5 do
			table.remove(st.samples, 1)
		end
		if not ok or not Skydive.sinking(st.samples, now, st.bailT) then
			st.strikes += 1
		else
			st.strikes = 0
		end
	end
	st.prev, st.prevT = pos, now
	if st.strikes >= K.Judge.Strikes then
		putBack(player, st, "judge")
		return
	end
	if not Skydive.inArea(pos) then
		putBack(player, st, "area")
		return
	end
	if now - st.bailT > K.Judge.MaxTime then
		putBack(player, st, "time")
		return
	end
	if st.phase == "fall" and pos.Y <= K.Canopy.AutoOpenY then
		open(player, st)
	end
	local where = Skydive.classify(pos, below(player, pos))
	if where == "islet" then
		landIslet(player, st, pos)
	elseif where == "sea" or where == "ground" then
		putBack(player, st, where :: string)
	elseif st.claimed and now - st.claimed > 1 then
		putBack(player, st, "stuck") -- (the client stopped on something no ray under it finds: a cliff face)
	end
end

-- One judge pass over every diver (the loop in Start; the sim calls it with its own clock).
function SkydiveService.tick(now: number?)
	local t = now or os.clock()
	for player, st in dives do
		if not st.over then
			local ok, err = pcall(judge, player, st, t)
			if not ok then
				warn("[SkydiveService] judge:", err)
			end
		end
	end
end

local function onSkydive(player: Player, action: string)
	local st = dives[player]
	if not st or st.over then
		return
	end
	if action == "open" then
		open(player, st)
	elseif action == "land" then
		st.claimed = st.claimed or os.clock()
		local ok, err = pcall(judge, player, st, os.clock())
		if not ok then
			warn("[SkydiveService] land:", err)
		end
	end
end
SkydiveService.onRemote = onSkydive -- (checks)

local function onLeave(player: Player)
	dives[player] = nil
	placing[player] = nil
end
SkydiveService.onLeave = onLeave -- (checks)

-- (checks) a dive's state
function SkydiveService.debug(player: Player): any
	local st = dives[player]
	if not st then
		return if placing[player] then { placing = true } else nil
	end
	return { phase = st.phase, count = st.count, got = table.clone(st.got), strikes = st.strikes, over = st.over, launchH = st.launchH }
end
function SkydiveService.debugCount(): number
	local n = 0
	for _ in dives do
		n += 1
	end
	for _ in placing do
		n += 1
	end
	return n
end

function SkydiveService:Init()
	Net.on("Skydive", onSkydive)
	local DS = svc("DataService")
	if DS and DS.addSanitizer then
		DS:addSanitizer(function(profile: any, raw: any)
			profile.skydive = sanitize(type(raw) == "table" and raw.skydive or nil)
		end, "SkydiveService")
	end
	Players.PlayerRemoving:Connect(onLeave)
end

function SkydiveService:Start()
	local acc = 0
	local step = 1 / K.Judge.Hz
	RunService.Heartbeat:Connect(function(dt: number)
		acc += dt
		if acc >= step then
			acc = 0
			SkydiveService.tick(os.clock())
		end
	end)
	-- a character that dies or goes mid-dive: dropped (the next judge pass would too; this is at once)
	local function watch(player: Player)
		player.CharacterRemoving:Connect(function()
			drop(player, "gone")
		end)
	end
	Players.PlayerAdded:Connect(watch)
	for _, p in Players:GetPlayers() do
		watch(p)
	end
end

return SkydiveService
