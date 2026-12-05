--!strict
--[[
	SkydiveService (SKYDIVE 2026-11-22, contract V; REWORKED: SKYDIVE 2 2026-11-23, contract V2: [update 2 tree/map-expansion/
	contracts/V2_skydive_overhaul.md): CLOUD NINE's parachute and skydive on the server. Numbers: Shared/SkydiveConfig; rules:
	Shared/Skydive (pure).

	  * THE PARACHUTE: bought once for cash (SkydiveConfig.Shop.Price): from JETT's talk card (MissionService takes the card's
	    ACCEPT and calls SkydiveService:buy), or (SKYDIVE 2) on a launch pad (below). Saved in the profile: profile.skydive =
	    { chute, dives, best, hint } (owner "SkydiveService" in DataService's FIELD_OWNERS; the sanitizer below).
	  * SKYDIVE 2, THE LAUNCH: Judge.Hz times a second every driver's car is looked at against the two pads
	    (SkydiveConfig.Launch.Pads, Skydive.padAt). On a pad and slow for Launch.Arm.Time s (player attributes SkyPad = the pad,
	    SkyArm = the server time it began: the client draws the ring from them) the launch is tried once (canLaunch: the
	    bail-out's refusals + no other quest under way; a refusal = its Notice). With no parachute: Net "Skydive" "offer"
	    { price, pad } (the pad's card); the client's "buy" (still on the pad) = SkydiveService:buy, then the launch; not enough
	    cash = the game's own notice. THE ASCENT: player attributes SkyRide (the pad), SkyT0 (the server time it began), SkyOff
	    (where the car stood on the pad); the driver's own client flies its car up Skydive.ascent's timetable
	    (Controllers/SkydiveController; Controllers/DriveController holds the driving off and the jets on; VehicleService's
	    sanity leaves that car alone); here the car is judged against the timetable (Skydive.rideOk; Launch.Strikes off it in a
	    row, the driver out of the seat, the car gone, or Launch.Late past the time = the put-back). At Launch.Time, near the
	    apex: the bail (below) BY ITSELF: the driver is taken out over the car's roof, the car flies on for Launch.Linger s and
	    is taken away.
	  * THE BAIL-OUT (the old way in, kept): CharacterService's EXIT asks SkydiveService:canBail(player, car) first; yes =
	    SkydiveService:bail: out where the car is, at its speed, the car taken away, player attribute Skydive = "Fall", Net
	    "Skydive" "start".
	  * THE DIVE, judged here (client-flown, server-judged): Judge.Hz samples a second of the character's root: the rings passed
	    on the swept path (Net "Skydive" "ring": the client boosts on it; MissionService hears each for JETT's quest; a ring
	    pays nothing), the flight's plausibility (Skydive.plausibleStep / sinking, with room for a ring's boost and a
	    cut-away's carry), the dive area, the time cap, the canopy opening by itself at Canopy.AutoOpenY, and what it came down
	    on (Skydive.classify): the islet = done (the bull's-eye score, the car put on the islet facing its pad, Net "Skydive"
	    "end"); the sea or anything else = put back (the game's own fade; the car at the runway's head, the player in it).
	    Net "Skydive" ToServer: "open" / "cut" (THE SWITCH: the canopy opened / cut away; the cooldown and the cut-away's floor
	    are checked here too), "land" (the client touched something: judged at once), "buy" (the pad's card).
	  * THE RADIO goes with the diver (RadioService:carry at the bail; the next car takes it back).
	  * STREAMING: while a ride or a dive is above Stream.FocusBelow the player's ReplicationFocus is an unseen part at
	    Stream.Focus, so the ground far below is on their client (SkydiveConfig.Stream).
	  * No fall damage, no ragdoll. Leaving (or the character's death) mid-ride or mid-dive: dropped; nothing is left.
	API
	  SkydiveService:owns(player) -> boolean
	  SkydiveService:buy(player) -> (ok, why?)         why = "profile" | "owned" | "cash" | "off"
	  SkydiveService:canBail(player, car) -> (ok, why?)
	  SkydiveService:bail(player, car, auto?) -> boolean
	  SkydiveService:canLaunch(player, car) -> (ok, why?)
	  SkydiveService:isDiving(player) -> boolean       (a ride, a dive or a put-back under way)
	  SkydiveService.tick(now)                         one pass: the pads, the rides, the dives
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
	carry: number, -- the flat speed the body last took with it (the car's at the bail; Skydive.cutCarry at a cut-away)
	carryT: number, -- os.clock of that
	launch: number, -- the car's speed at the bail
	prev: Vector3?, -- the last sample
	prevT: number,
	samples: { { t: number, y: number } }, -- the last Judge.Window s of heights
	got: { [number]: boolean },
	count: number,
	strikes: number,
	switchT: number, -- os.clock of the last switch (open / cut away)
	ringT: number?, -- os.clock of the last ring counted (the boost's room in the speed rules)
	claimed: number?, -- os.clock the client said it touched down (nothing under it yet)
	leaving: Model?, -- the car flying on after an automatic bail (taken away Launch.Linger s later)
	over: boolean,
}
type RideState = { pad: number, t0: number, car: Model, strikes: number }
type ArmState = { pad: number, t0: number, done: boolean, offered: boolean }

local dives: { [Player]: DiveState } = {}
local rides: { [Player]: RideState } = {} -- SKYDIVE 2: an ascent under way
local arms: { [Player]: ArmState } = {} -- SKYDIVE 2: a car standing on a pad
local placing: { [Player]: boolean } = {} -- a put-back under way (no new bail, no CALL CAR: the attribute stays)
local focused: { [Player]: boolean } = {} -- SKYDIVE 2: ReplicationFocus is ours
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
	return dives[player] ~= nil or placing[player] == true or rides[player] ~= nil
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
-- SKYDIVE 2: streaming (the ground far below a ride or a high dive)
---------------------------------------------------------------------------------------------------------------------
local focusPart: BasePart? = nil
local function focus(player: Player, on: boolean)
	if not K.Stream.Enabled or (focused[player] == true) == on then
		return
	end
	focused[player] = if on then true else nil
	pcall(function()
		if on then
			local p = focusPart
			if not p or not p.Parent then
				local part = Instance.new("Part")
				part.Name = "SkydiveFocus"
				part.Anchored = true
				part.CanCollide, part.CanQuery, part.CanTouch = false, false, false
				part.Transparency = 1
				part.Size = Vector3.new(1, 1, 1)
				part.CFrame = CFrame.new(K.Stream.Focus)
				part.Parent = workspace
				focusPart = part
				p = part
			end
			player.ReplicationFocus = p
		elseif player.ReplicationFocus == focusPart then
			player.ReplicationFocus = nil
		end
	end)
end

---------------------------------------------------------------------------------------------------------------------
-- The bail-out (the old way in) and what every start shares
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

-- what stops a dive from starting whatever the way in: (nil) or why = "off" | "busy" | "car" | "chase" | "race" |
-- "tutorial" | "arrest" | "passenger"
local function blockedStart(player: Player, car: Model?): string?
	if not K.Enabled then
		return "off"
	end
	if dives[player] or placing[player] or rides[player] then
		return "busy"
	end
	local CS = svc("CharacterService")
	if not car or not car.Parent or not car.PrimaryPart or car:GetAttribute("Owner") ~= player.UserId then
		return "car"
	end
	if not (CS and CS.isDriving and CS:isDriving(player)) then
		return "car"
	end
	if (tonumber(player:GetAttribute("Heat")) or 0) > 0 then
		return "chase"
	end
	local Chase = svc("ChaseService")
	if Chase and Chase.isChased then
		local ok, r = pcall(Chase.isChased, Chase, player)
		if ok and r == true then
			return "chase"
		end
	end
	if player:GetAttribute("RaceState") ~= nil then
		return "race"
	end
	if player:GetAttribute("TutorialActive") == true then
		return "tutorial"
	end
	if player:GetAttribute("Cuffed") ~= nil or player:GetAttribute("Arrest") ~= nil then
		return "arrest"
	end
	local AS = svc("ArrestService")
	if AS and AS.isArresting then
		local ok, r = pcall(AS.isArresting, AS, player)
		if ok and r == true then
			return "arrest"
		end
	end
	local seat = car:FindFirstChild("PassengerSeat")
	if seat and seat:IsA("Seat") and seat.Occupant ~= nil then
		return "passenger"
	end
	return nil
end

-- (ok, why): why = blockedStart's | "zone" | "chute" | "ground"
function SkydiveService:canBail(player: Player, car: Model?): (boolean, string?)
	if not K.Enabled then
		return false, "off"
	end
	if dives[player] or placing[player] or rides[player] then
		return false, "busy"
	end
	-- SKYDIVE review: the zone before everything that reads the profile, so an EXIT anywhere else never reads (or makes)
	-- profile.skydive
	local ch = car and car.PrimaryPart
	if not car or not ch or not car.Parent or car:GetAttribute("Owner") ~= player.UserId then
		return false, "car"
	end
	local CS = svc("CharacterService")
	if not (CS and CS.isDriving and CS:isDriving(player)) then
		return false, "car"
	end
	if not Skydive.inJumpZone(ch.Position) then
		return false, "zone"
	end
	if not SkydiveService:owns(player) then
		return false, "chute"
	end
	local why = blockedStart(player, car)
	if why then
		return false, why
	end
	if not airborne(ch) then
		return false, "ground"
	end
	return true, nil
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

local function clearRide(player: Player)
	rides[player] = nil
	setAttr(player, "SkyRide", nil)
	setAttr(player, "SkyT0", nil)
	setAttr(player, "SkyOff", nil)
end

local function clearArm(player: Player)
	arms[player] = nil
	setAttr(player, "SkyArm", nil)
	setAttr(player, "SkyPad", nil)
end

-- Out of the car, where it is, at its speed; the dive begins. auto (SKYDIVE 2: the ascent's end, called by this service):
-- no zone / parachute / air test (the launch made them), the driver put over the roof and tumbling, the car left flying
-- for Launch.Linger s; else (EXIT in the jump zone) the car is taken away at once. true = done.
function SkydiveService:bail(player: Player, car: Model, auto: boolean?): boolean
	if auto ~= true then
		local ok = SkydiveService:canBail(player, car)
		if not ok then
			return false
		end
	elseif dives[player] or placing[player] or not car.Parent or not car.PrimaryPart then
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
	-- SKYDIVE 2: the radio goes with the diver (before the seat is left: the Sound moves from the car to the body)
	local RS = svc("RadioService")
	if RS and RS.carry then
		pcall(RS.carry, RS, player)
	end
	CS:unseat(player, nil, true) -- (out of the seat, not placed by a door: the car is about to go)
	local h = Skydive.flat(look) or Skydive.flat(vel) or Vector3.new(0, 0, 1)
	local at = if auto == true then ch.CFrame:PointToWorldSpace(K.Launch.Out) else pos + Vector3.new(0, 1.5, 0)
	char:PivotTo(CFrame.lookAt(at, at + h))
	pcall(function()
		root.AssemblyLinearVelocity = vel
	end)
	local now = os.clock()
	local st: DiveState = {
		phase = "fall", bailT = now, carry = Vector3.new(vel.X, 0, vel.Z).Magnitude, carryT = now, launch = vel.Magnitude, prev = at, prevT = now,
		samples = { { t = now, y = at.Y } }, got = {}, count = 0, strikes = 0, switchT = -math.huge, ringT = nil, claimed = nil,
		leaving = nil, over = false,
	}
	if auto == true then
		st.leaving = car
		task.delay(K.Launch.Linger, function()
			if VS and VS.getCar and VS:getCar(player) == car and car.Parent then
				VS:despawn(player)
			end
		end)
	elseif VS and VS.despawn then
		VS:despawn(player)
	end
	dives[player] = st
	setAttr(player, "SkyPaint", if type(paint) == "string" then paint else nil)
	setAttr(player, "Skydive", "Fall")
	clearRide(player) -- (after Skydive is set: no moment with neither)
	clearArm(player)
	focus(player, at.Y > K.Stream.FocusBelow)
	local r = record(player)
	local hint = false
	if r then
		r.dives = (r.dives or 0) + 1
		if not r.hint then
			r.hint = true
			hint = true
		end
	end
	Net.fire(player, "Skydive", "start", { pos = at, vel = vel, look = h, hint = hint, total = #Skydive.rings(), auto = auto == true })
	missionEvent(player, "bail")
	return true
end

---------------------------------------------------------------------------------------------------------------------
-- SKYDIVE 2: the launch pads and the ascent
---------------------------------------------------------------------------------------------------------------------
local NOTICE = { chase = "chase", race = "racing", tutorial = "tutorial", arrest = "arrest", quest = "quest", busy = "busy", passenger = "busy" }

-- (ok, why): why = blockedStart's | "pad" | "quest" (another quest under way: its car is not taken)
function SkydiveService:canLaunch(player: Player, car: Model?): (boolean, string?)
	local why = blockedStart(player, car)
	if why then
		return false, why
	end
	local ch = (car :: Model).PrimaryPart :: BasePart
	if not Skydive.padAt(ch.Position) then
		return false, "pad"
	end
	local mid = player:GetAttribute("MissionId")
	if mid ~= nil and mid ~= K.Mission.Id then
		return false, "quest"
	end
	return true, nil
end

local function launch(player: Player, car: Model, pad: number)
	local ch = car.PrimaryPart :: BasePart
	local off = ch.Position - K.Launch.Pads[pad].pos
	clearArm(player)
	rides[player] = { pad = pad, t0 = os.clock(), car = car, strikes = 0 }
	local t0 = workspace:GetServerTimeNow()
	setAttr(player, "SkyOff", off)
	setAttr(player, "SkyT0", t0)
	setAttr(player, "SkyRide", pad) -- (last: the client starts on it)
	focus(player, true)
	local r = record(player)
	Net.fire(player, "Skydive", "launch", { pad = pad, t0 = t0, off = off, time = K.Launch.Time, hint = r ~= nil and r.hint ~= true })
end

-- the arming is over: launch, offer the parachute, or say why not (once per stop on the pad)
local function tryLaunch(player: Player, car: Model, arm: ArmState)
	local ok, why = SkydiveService:canLaunch(player, car)
	if not ok then
		local key = why and NOTICE[why]
		if key then
			tell(player, key)
		end
		return
	end
	if not SkydiveService:owns(player) then
		arm.offered = true
		Net.fire(player, "Skydive", "offer", { price = K.Shop.Price, pad = arm.pad })
		return
	end
	launch(player, car, arm.pad)
end

-- the pad's card: BUY pressed (still standing on the pad the offer was made on)
local function onBuy(player: Player)
	local arm = arms[player]
	local VS = svc("VehicleService")
	local car = VS and VS.getCar and VS:getCar(player)
	if not arm or not arm.offered or not car then
		return
	end
	local ok, why = SkydiveService:canLaunch(player, car)
	if not ok then
		local key = why and NOTICE[why]
		if key then
			tell(player, key)
		end
		return
	end
	local bought, whyNot = SkydiveService:buy(player)
	if not bought and whyNot ~= "owned" then
		if whyNot == "cash" then
			tell(player, "cash")
		end
		return
	end
	launch(player, car, arm.pad)
end

-- every driver's car against the pads
local function scanPads(now: number)
	local VS = svc("VehicleService")
	local CS = svc("CharacterService")
	if not K.Enabled or not VS or not VS.getCar then
		return
	end
	local A = K.Launch.Arm
	for _, player in Players:GetPlayers() do
		if dives[player] or rides[player] or placing[player] then
			continue
		end
		local car = VS:getCar(player)
		local ch = car and car.PrimaryPart
		local pad = if ch and CS and CS.isDriving and CS:isDriving(player) then Skydive.padAt(ch.Position) else nil
		local arm = arms[player]
		if not pad or not ch then
			if arm then
				clearArm(player)
			end
			continue
		end
		local still = ch.AssemblyLinearVelocity.Magnitude <= A.Still
		if arm and arm.pad ~= pad then
			clearArm(player)
			arm = nil
		end
		if not arm then
			if still then
				arms[player] = { pad = pad, t0 = now, done = false, offered = false }
				setAttr(player, "SkyPad", pad)
				setAttr(player, "SkyArm", workspace:GetServerTimeNow())
			end
		elseif not arm.done then
			if not still then
				clearArm(player) -- (rolled on: the ring starts again at the next stop)
			elseif now - arm.t0 >= A.Time then
				arm.done = true
				tryLaunch(player, car :: Model, arm)
			end
		end
		-- (arm.done: nothing more until the car has left the pad: no notice or offer twice for one stop)
	end
end

-- SKYDIVE 2b 2026-11-23, THE EDGE: a driver whose car has left the runway's end and is falling (the jump zone, sinking at
-- least JumpZone.AutoSink) dives BY ITSELF: SkydiveService:bail with every check of the EXIT way (a parachute owned, off the
-- ground, no chase / race / arrest / passenger). No parachute or any other refusal: nothing, the car falls as before.
local function scanEdge()
	local sink = (K.JumpZone :: any).AutoSink
	local VS = svc("VehicleService")
	if not K.Enabled or type(sink) ~= "number" or not VS or not VS.getCar then
		return
	end
	for _, player in Players:GetPlayers() do
		if dives[player] or rides[player] or placing[player] then
			continue
		end
		local car = VS:getCar(player)
		local ch = car and car.PrimaryPart
		if car and ch and Skydive.inJumpZone(ch.Position) and ch.AssemblyLinearVelocity.Y <= -sink then
			SkydiveService:bail(player, car)
		end
	end
end

---------------------------------------------------------------------------------------------------------------------
-- The dive's end
---------------------------------------------------------------------------------------------------------------------
local function clearAttrs(player: Player)
	setAttr(player, "Skydive", nil)
	setAttr(player, "SkyPaint", nil)
end

-- SKYDIVE chase-hole 2026-11-22: the safety net. ChaseService starts no chase while the attribute Skydive (SKYDIVE 2: or
-- SkyRide) is set; if a diver has Heat > 0 anyway when they or their car are about to be placed, the chase ends first by
-- ChaseService's own no-pay, no-fine path (setMode "None" as from the profile), then the placing goes on as before. Under
-- a pcall: an error here never stops the put-back or the islet car.
local function endChaseFirst(player: Player)
	local ok, err = pcall(function()
		local Chase = svc("ChaseService")
		local heat = tonumber(player:GetAttribute("Heat")) or 0
		if heat <= 0 and Chase and Chase.heatOf then
			heat = tonumber(Chase:heatOf(player)) or 0
		end
		if heat > 0 and Chase and Chase.setMode then
			Chase:setMode(player, "None", true)
		end
	end)
	if not ok then
		warn("[SkydiveService] chase end:", err)
	end
end
SkydiveService.endChaseFirst = endChaseFirst -- (checks)

-- Landed on the islet: the score (SKYDIVE 2: the bull's-eye alone), the car beside the target, the quest told.
local function landIslet(player: Player, st: DiveState, pos: Vector3)
	st.over = true
	dives[player] = nil
	clearAttrs(player)
	focus(player, false)
	local dist = Skydive.bullDist(pos)
	local score = Skydive.score(st.count, dist)
	local r = record(player)
	local newBest = false
	if r and score > (r.best or 0) then
		r.best = score
		newBest = true
	end
	endChaseFirst(player)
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

-- The sea, anything else, the judge or the clock (SKYDIVE 2: or an ascent gone wrong): the game's own fade, the car at the
-- runway's head, the player in it.
local function putBack(player: Player, st: DiveState?, why: string)
	if st then
		st.over = true
	end
	dives[player] = nil
	placing[player] = true
	setAttr(player, "SkyPaint", nil)
	setAttr(player, "Skydive", "Back") -- (until the car is down: the client tears its rig down; no CALL CAR meanwhile)
	clearRide(player)
	clearArm(player)
	focus(player, false)
	Net.fire(player, "Mission", "fall", { id = "skydive", phase = "out" })
	Net.fire(player, "Skydive", "end", { result = why, rings = st and st.count or 0, total = #Skydive.rings() })
	missionEvent(player, "putback", { why = why })
	local function place(tries: number)
		if not player.Parent then
			placing[player] = nil
			return
		end
		endChaseFirst(player)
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

-- The dive or the ride just stops (the character died or went, another system took the player): nothing placed
-- (CharacterService puts a new character by a new car). The radio that went with the diver stops with it.
local function drop(player: Player, why: string)
	local st = dives[player]
	local ride = rides[player]
	if not st and not ride then
		return
	end
	if st then
		st.over = true
	end
	dives[player] = nil
	clearRide(player)
	clearAttrs(player)
	focus(player, false)
	local RS = svc("RadioService")
	if st and RS and RS.uncarry then
		pcall(RS.uncarry, RS, player)
	end
	if st then
		missionEvent(player, "putback", { why = why })
	end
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

local function open(player: Player, st: DiveState, now: number)
	if st.phase ~= "fall" then
		return
	end
	st.phase = "canopy"
	st.switchT = now
	setAttr(player, "Skydive", "Canopy")
end

-- SKYDIVE 2: one ride's look: the car against the timetable; at the top, the bail by itself
local function judgeRide(player: Player, r: RideState, now: number)
	local car = r.car
	local ch = car.PrimaryPart
	if not rootOf(player) then
		drop(player, "gone")
		return
	end
	local CS = svc("CharacterService")
	if not car.Parent or not ch or not (CS and CS.isDriving and CS:isDriving(player)) or player:GetAttribute("RaceState") ~= nil then
		putBack(player, nil, "ride")
		return
	end
	local t = now - r.t0
	local pos = ch.Position
	if Skydive.rideOk(r.pad, t, pos) then
		r.strikes = 0
	else
		r.strikes += 1
		if r.strikes >= K.Launch.Strikes then
			putBack(player, nil, "ride")
			return
		end
	end
	if t >= K.Launch.Time then
		if r.strikes == 0 and SkydiveService:bail(player, car, true) then
			return
		end
		if t >= K.Launch.Time + K.Launch.Late then
			putBack(player, nil, "ride")
		end
	end
end

local function judge(player: Player, st: DiveState, now: number)
	local root = rootOf(player)
	if not root then
		drop(player, "gone")
		return
	end
	-- SKYDIVE review: a diver has no car (the bail took it; SKYDIVE 2: but for the one flying on after an automatic bail);
	-- one that has a car again, or is in a race or its lobby, was taken over by another system: the dive just stops
	local VS = svc("VehicleService")
	local has = VS and VS.getCar and VS:getCar(player)
	if (has ~= nil and has ~= st.leaving) or player:GetAttribute("RaceState") ~= nil then
		drop(player, "taken")
		return
	end
	local pos = root.Position
	local prev, dt = st.prev, now - st.prevT
	if prev and dt > 0 and dt <= K.Judge.MaxGap then
		-- a flight a real dive could make
		local ok = Skydive.plausibleStep(prev, pos, dt, now - st.bailT, st.carry, st.launch, if st.ringT then now - st.ringT else nil, now - st.carryT)
		-- the rings on the swept path (only on a plausible one: never through a teleport). SKYDIVE 2: a ring pays nothing; the
		-- word to the client is its boost, and from now the speed rules leave room for it
		if ok then
			for _, i in Skydive.crossed(prev, pos, st.got) do
				st.got[i] = true
				st.count += 1
				st.ringT = now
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
	if pos.Y <= K.Stream.FocusBelow then
		focus(player, false)
	end
	if st.phase == "fall" and pos.Y <= K.Canopy.AutoOpenY then
		open(player, st, now)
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

-- One pass (the loop in Start; the sim calls it with its own clock): the pads, the rides, the dives.
function SkydiveService.tick(now: number?)
	local t = now or os.clock()
	local okP, errP = pcall(scanPads, t)
	if not okP then
		warn("[SkydiveService] pads:", errP)
	end
	local okE, errE = pcall(scanEdge) -- SKYDIVE 2b 2026-11-23
	if not okE then
		warn("[SkydiveService] edge:", errE)
	end
	for player, r in rides do
		local ok, err = pcall(judgeRide, player, r, t)
		if not ok then
			warn("[SkydiveService] ride:", err)
		end
	end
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
	if action == "buy" then
		onBuy(player)
		return
	end
	local st = dives[player]
	if not st or st.over then
		return
	end
	local now = os.clock()
	local SLACK = 0.4 -- s of the cooldown a message may be early by (the client counts from its own switch)
	if action == "open" then
		if now - st.switchT >= K.Canopy.Cooldown - SLACK then
			open(player, st, now)
		end
	elseif action == "cut" then
		-- THE SWITCH back: the canopy cut away (not under the floor, not inside the cooldown): free fall again, carrying the
		-- canopy's speed
		local root = rootOf(player)
		if st.phase == "canopy" and root and root.Position.Y >= K.Canopy.CutMinY - 25 and now - st.switchT >= K.Canopy.Cooldown - SLACK then
			st.phase = "fall"
			st.switchT = now
			st.carry, st.carryT = Skydive.cutCarry(), now
			setAttr(player, "Skydive", "Fall")
		end
	elseif action == "land" then
		st.claimed = st.claimed or now
		local ok, err = pcall(judge, player, st, now)
		if not ok then
			warn("[SkydiveService] land:", err)
		end
	end
end
SkydiveService.onRemote = onSkydive -- (checks)

local function onLeave(player: Player)
	dives[player] = nil
	rides[player] = nil
	arms[player] = nil
	placing[player] = nil
	focused[player] = nil
end
SkydiveService.onLeave = onLeave -- (checks)

-- (checks) a dive's / a ride's state
function SkydiveService.debug(player: Player): any
	local st = dives[player]
	if st then
		return { phase = st.phase, count = st.count, got = table.clone(st.got), strikes = st.strikes, over = st.over, launchH = st.carry, carry = st.carry }
	end
	local r = rides[player]
	if r then
		return { ride = true, pad = r.pad, strikes = r.strikes, t0 = r.t0 }
	end
	local a = arms[player]
	if a then
		return { arm = true, pad = a.pad, done = a.done, offered = a.offered }
	end
	return if placing[player] then { placing = true } else nil
end
function SkydiveService.debugCount(): number
	local n = 0
	for _, t in { dives, rides, arms, placing, focused } :: { any } do
		for _ in t do
			n += 1
		end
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
	-- a character that dies or goes mid-ride or mid-dive: dropped (the next pass would too; this is at once)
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
