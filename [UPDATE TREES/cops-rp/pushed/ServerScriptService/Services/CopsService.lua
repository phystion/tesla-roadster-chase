--!strict
--[[
	CopsService (COPS RP, local copy `[UPDATE TREES\COPS RP.rbxl` only, 2026-11-06; never in the live game until the user says so):
	players play as COPS or THIEVES. The design: `[UPDATE TREES\cops-rp\SPEC.md`; every number: Shared/CopsConfig.
	  Roles: remote PickRole("Cop" | "Thief") after PLAY (UI/RolePick) -> player attribute Role and the team (Police / Thieves, made here,
	  AutoAssignable off). Refused while chased, cuffed or being arrested. COP is bought once first (remote CopUpgrade("Role"): the cash
	  CopsConfig.Unlock.Price, then the role; profile.cop.owned). A cop's car gets attribute CopCar: every client draws it as the police
	  car (CarVisualController, Shared/CopCarBody).
	  Cops get no AI police (allowMode: NO POLICE only; ChaseService asks). Workspace attributes CopsOnline and PlayerChases.
	  PLAYER CHASE (ChaseService mode "Player", ChaseConfig.Difficulty.Player): a thief picks it (cops online or not) and ChaseService runs
	  the chase (pot, timer; no fine) with the AI police after them while no player cop is near (2026-11-06: their phases NORMAL, HARD from
	  3:00, EXTREME from 7:00, INSANE from 10:00; a player cop within CopsConfig.PlayerChase.Takeover studs sends them away, they come back
	  Return s after the last one went: ChaseService). Here: every cop gets the CALL (remote Cops { type = "call" }) and then
	  a PING every Ping.Every s (or as soon as the thief leaves the circle): a yellow circle of Ping.Radius studs with the thief somewhere
	  inside it. The arrest bar (CopsConfig.PlayerChase.Arrest; attribute CopBar on the thief and on the cop filling it, CopTarget on that
	  cop): every cop within Range fills it by how close they are x their Arrest Speed (profile.cop.arrest); no cop in range: it drains.
	  Full: ARRESTED (arrest()): the car stops (lowered to the ground if in the air), the thief is pulled out by their door and cuffed
	  (Cuffed / CuffedAt: ArrestPoseController), the cops who filled it share the bounty (Bounty), then ChaseService:caught settles it
	  (the pot, no fine; the BUSTED screen) and after Chase.ReleaseDelay they're back in their car. (No escape timer any more: like any chase
	  it runs until caught or NO POLICE.)
	  The police outfit (2026-11-06, user: "make player if they are cop wear a police outfit"): a cop's character wears the AI officers' look
	  (ArrestService makeOfficer: navy shirt and arms, dark trousers, the "Checkered Cop" cap; their own head, face and hair), put on with
	  Humanoid:ApplyDescription while they're out of a seat (seated bodies aren't drawn from outside, and CharacterService fits seated avatars
	  by scale), and their own look back when they stop being a cop. Character attribute CopOutfit.
	  Practice thief, Studio only (2026-11-06, user: "let me also see what its like taking a person down as a cop it might be too hard"): with
	  the Workspace attribute TestThiefBot = true, in a 2-player local test (Test > Clients and Servers) every player but the first is a bot
	  thief: attribute ThiefBot, role THIEF, tutorial done, seated in their car, PLAYER CHASE again a few seconds after each catch; their client
	  drives itself (Controllers/ThiefBotController). The first player can pick COP without buying it (that test's profile only).
	  Cop shop: remote CopUpgrade("Arrest") buys the next Arrest Speed level (CopsConfig.Upgrade.Arrest; GarageService.spend keeps the
	  chase-fine reserve); saved in profile.cop = { arrest } (this module's sanitizer; DataService FIELD_OWNERS cop = "CopsService").
	API: CopsService:roleOf(player) -> "Cop" | "Thief" | nil ; :isCop(player) ; :copCount() ; :allowMode(player, mode) -> boolean ;
	     :copNear(thief, pos, range) -> boolean ; :chases() -> { [Player]: table } (tests) ; :setRole(player, role) -> ok, why
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Teams = game:GetService("Teams")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Net"))
local ChaseConfig = require(Shared:WaitForChild("ChaseConfig"))
local CopsConfig = require(Shared:WaitForChild("CopsConfig"))
local DriveConfig = require(Shared:WaitForChild("DriveConfig"))
local DataService = require(script.Parent:WaitForChild("DataService"))

local PC = CopsConfig.PlayerChase
local A = PC.Arrest
local U = CopsConfig.Upgrade.Arrest
local K = ChaseConfig.Chase

local CopsService = {}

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

type Chase = {
	thief: Player,
	startedAt: number, -- os.clock()
	bar: number, -- 0..1
	shown: number?, -- the CopBar value last written
	pingAt: number, -- os.clock() of the last ping
	centre: Vector3?,
	contrib: { [Player]: number }, -- os.clock() each cop last added to the bar
	arresting: boolean,
}

local roles: { [Player]: string } = {}
local teams: { [string]: Team } = {}
local chases: { [Player]: Chase } = {}
local copShown: { [Player]: { bar: number?, target: number? } } = {}
local rng = Random.new()

local function now(): number
	return workspace:GetServerTimeNow()
end

function CopsService:roleOf(player: Player): string?
	return roles[player]
end

function CopsService:isCop(player: Player): boolean
	return roles[player] == "Cop"
end

local function cops(): { Player }
	local out = {}
	for p, r in roles do
		if r == "Cop" and p.Parent then
			table.insert(out, p)
		end
	end
	return out
end

function CopsService:copCount(): number
	return #cops()
end

function CopsService:chases(): { [Player]: any }
	return chases
end

-- ChaseService asks before a mode is set and before a chase starts: cops only ever NO POLICE (no AI police chase a cop). (PLAYER CHASE
-- needed a cop online until 2026-11-06; its AI police chase it with none.)
function CopsService:allowMode(player: Player, mode: string): boolean
	if roles[player] == "Cop" then
		return mode == "None"
	end
	return true
end

local function bodyOf(player: Player): BasePart?
	local CS = svc("CharacterService")
	if CS and CS.bodyOf then
		local ok, b = pcall(CS.bodyOf, CS, player)
		if ok and b then
			return b
		end
	end
	return nil
end

-- A cop riding along in the thief's own car doesn't count (they'd be on top of them).
local function inThiefsCar(cop: Player, thief: Player): boolean
	local CS = svc("CharacterService")
	if not CS or not CS.rideOf then
		return false
	end
	local car = CS:rideOf(cop)
	return car ~= nil and car:GetAttribute("Owner") == thief.UserId
end

-- Is any cop within `range` studs of `pos` (the pot of a PLAYER CHASE grows only then; ChaseService)?
function CopsService:copNear(thief: Player, pos: Vector3, range: number): boolean
	for _, cop in cops() do
		if cop ~= thief and not inThiefsCar(cop, thief) then
			local b = bodyOf(cop)
			if b and (b.Position - pos).Magnitude <= range then
				return true
			end
		end
	end
	return false
end

local function passMulti(player: Player): number
	local m = player:GetAttribute("CashMulti")
	return if type(m) == "number" and m == m and m >= 1 and m <= 10 then m else 1
end

-- Roles ---------------------------------------------------------------------------------

local function ensureTeams()
	for role, t in CopsConfig.Teams do
		local team = Teams:FindFirstChild(t.name)
		if not (team and team:IsA("Team")) then
			local nt = Instance.new("Team")
			nt.Name = t.name
			nt.TeamColor = BrickColor.new(t.color)
			nt.AutoAssignable = false
			nt.Parent = Teams
			team = nt
		end
		teams[role] = team :: Team
	end
end

local function updateCounts()
	workspace:SetAttribute("CopsOnline", #cops())
	local n = 0
	for _ in chases do
		n += 1
	end
	workspace:SetAttribute("PlayerChases", n)
end

local function refreshCar(player: Player)
	local VS = svc("VehicleService")
	local car = VS and VS.getCar and VS:getCar(player)
	if car then
		local want = if roles[player] == "Cop" then true else nil
		if car:GetAttribute("CopCar") ~= want then
			car:SetAttribute("CopCar", want)
		end
	end
end

local function callMsg(c: Chase, kind: string, quiet: boolean?): any
	return {
		type = kind, thief = c.thief.UserId, name = c.thief.DisplayName, centre = c.centre, radius = PC.Ping.Radius,
		at = now(), quiet = quiet,
	}
end

-- A cop that just came on duty hears about every chase already running (no siren for those).
local function sendActiveCalls(cop: Player)
	for _, c in chases do
		if c.centre and not c.arresting then
			Net.fire(cop, "Cops", callMsg(c, "call", true))
		end
	end
end

-- Why a player can't switch roles right now (nil = they can): cuffed / being arrested, or mid-chase (it would dodge the fine).
local function switchBlocked(player: Player): string?
	if player:GetAttribute("Cuffed") ~= nil or player:GetAttribute("Arrest") ~= nil then
		return "cuffed"
	end
	local Chase = svc("ChaseService")
	if Chase and Chase.heatOf and Chase:heatOf(player) > 0 then
		return "chase"
	end
	return nil
end

local function setRole(player: Player, role: string): (boolean, string?)
	if role ~= "Cop" and role ~= "Thief" then
		return false, "bad"
	end
	if role == "Cop" and not CopsConfig.ownsCop(DataService:get(player)) then
		return false, "locked" -- (bought once first: CopUpgrade("Role"))
	end
	local blocked = switchBlocked(player)
	if blocked then
		return false, blocked
	end
	local Chase = svc("ChaseService")
	local was = roles[player]
	roles[player] = role
	player:SetAttribute("Role", role)
	local team = teams[role]
	if team then
		player.Team = team
	end
	if role == "Cop" and Chase and Chase.setMode then
		pcall(Chase.setMode, Chase, player, "None") -- (a mode picked but not started yet goes too)
	end
	refreshCar(player)
	updateCounts()
	if role == "Cop" and was ~= "Cop" then
		sendActiveCalls(player)
	end
	return true, nil
end

-- (the shop's ROLE tab and the pick screen go through the remotes; tests and the practice thief call it here)
function CopsService:setRole(player: Player, role: string): (boolean, string?)
	return setRole(player, role)
end

-- The arrest -----------------------------------------------------------------------------

local function groundUnder(pos: Vector3, ignore: { Instance }): Vector3?
	local p = RaycastParams.new()
	p.FilterType = Enum.RaycastFilterType.Exclude
	p.RespectCanCollide = true
	local list = table.clone(ignore)
	for _, name in { "Cars", "LocalTraffic", "LocalEffects", "ChaseFx", "CopsFx" } do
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
	p.FilterDescendantsInstances = list
	local hit = workspace:Raycast(pos, Vector3.new(0, -600, 0), p)
	return if hit then hit.Position else nil
end

local function restore(player: Player)
	player:SetAttribute("Cuffed", nil)
	player:SetAttribute("CuffedAt", nil)
	local c = player.Character
	local hum = c and c:FindFirstChildOfClass("Humanoid")
	if hum then
		hum.WalkSpeed = StarterPlayer.CharacterWalkSpeed
		hum.JumpPower = StarterPlayer.CharacterJumpPower
		hum.JumpHeight = StarterPlayer.CharacterJumpHeight
	end
end

local endChase: (Player, string) -> ()

local function arrest(c: Chase)
	local thief = c.thief
	local Chase = svc("ChaseService")
	local CS = svc("CharacterService")
	if not Chase or not CS then
		return
	end
	c.arresting = true
	c.bar = 1
	thief:SetAttribute("CopBar", 1)
	Chase:hold(thief, true) -- the pot and the meters stop; isChased goes false
	-- who filled it: every cop that added to it in the last AssistWindow s
	local t = os.clock()
	local by: { Player } = {}
	for cop, at in c.contrib do
		if cop.Parent and roles[cop] == "Cop" and t - at <= A.AssistWindow then
			table.insert(by, cop)
		end
	end
	-- the bounty, split between them (x each one's cash passes)
	local pot = tonumber(thief:GetAttribute("ChaseEarned")) or 0
	local total = math.floor(PC.Bounty.Base + PC.Bounty.PotShare * math.max(0, pot))
	local share = if #by > 0 then total / #by else 0
	local PG = svc("ProgressionService")
	for _, cop in by do
		local cash = math.floor(share * passMulti(cop) + 0.5)
		if cash > 0 then
			pcall(DataService.addCash, DataService, cop, cash, "Arrest")
		end
		if PG and PG.record then
			pcall(PG.record, PG, cop, "chases", 1) -- (quests: a police chase played to the end, the cop's side)
		end
		Net.fire(cop, "Cops", { type = "arrest", thief = thief.UserId, name = thief.DisplayName, cash = cash })
	end
	for _, cop in cops() do
		if not table.find(by, cop) then
			Net.fire(cop, "Cops", { type = "arrest", thief = thief.UserId, name = thief.DisplayName, cash = 0, other = true })
		end
	end
	-- the car stops dead where it is; in the air it is lowered onto the ground under it over Drop s
	local car, seat = CS:rideOf(thief)
	local ch = if car and seat == "DriverSeat" then car.PrimaryPart else nil
	local held: BasePart? = nil
	if car and ch then
		ch.AssemblyLinearVelocity = Vector3.zero
		ch.AssemblyAngularVelocity = Vector3.zero
		ch.Anchored = true
		held = ch
		car:SetAttribute("LockedUntil", now() + 30)
		local ground = groundUnder(ch.Position, { car })
		local ride = tonumber(car:GetAttribute("RideHeight")) or DriveConfig.RideHeight or 2
		if ground and ch.Position.Y - ground.Y > ride + 1.5 then
			local look = Vector3.new(ch.CFrame.LookVector.X, 0, ch.CFrame.LookVector.Z)
			look = if look.Magnitude > 1e-3 then look.Unit else Vector3.zAxis
			local from = ch.CFrame
			local to = CFrame.lookAt(ground + Vector3.new(0, ride, 0), ground + Vector3.new(0, ride, 0) + look)
			task.spawn(function()
				local t0 = os.clock()
				while ch.Parent and held == ch do
					local k = math.clamp((os.clock() - t0) / A.Drop, 0, 1)
					local e = k * k * (3 - 2 * k)
					ch.CFrame = from:Lerp(to, e)
					if k >= 1 then
						break
					end
					RunService.Heartbeat:Wait()
				end
			end)
		end
	end
	task.delay(A.Drop, function()
		if not thief.Parent then
			if held and held.Parent then
				held.Anchored = false
			end
			endChase(thief, "left")
			return
		end
		-- out of the car by the door, hands up, cuffed (ArrestPoseController poses it from CuffedAt)
		if CS:rideOf(thief) then
			CS:unseat(thief)
		end
		thief:SetAttribute("Cuffed", -1)
		thief:SetAttribute("CuffedAt", now())
		local hum = thief.Character and thief.Character:FindFirstChildOfClass("Humanoid")
		if hum then
			hum.WalkSpeed = 0
			hum.JumpPower = 0
			hum.JumpHeight = 0
		end
		task.delay(K.PoseSeconds, function()
			if thief.Parent then
				Chase:hold(thief, false)
				pcall(Chase.caught, Chase, thief) -- pot - fine, the BUSTED screen, back to NO POLICE
			end
			endChase(thief, "arrested")
			task.delay(K.ReleaseDelay, function()
				if held and held.Parent then
					held.Anchored = false
				end
				if not thief.Parent then
					return
				end
				restore(thief)
				thief:SetAttribute("CopBar", nil)
				local VS = svc("VehicleService")
				local mine = VS and VS:getCar(thief)
				if mine then
					mine:SetAttribute("LockedUntil", 0)
					if CS:rideOf(thief) == nil then
						pcall(CS.seat, CS, thief, mine, "DriverSeat") -- back in the car as the BUSTED screen ends
					end
				end
			end)
		end)
	end)
end

-- Chases ---------------------------------------------------------------------------------

local function ping(c: Chase, kind: string)
	local b = bodyOf(c.thief)
	if not b then
		return
	end
	local pos = b.Position
	local r = PC.Ping.Radius
	local ang = rng:NextNumber() * 2 * math.pi
	local dist = math.sqrt(rng:NextNumber()) * PC.Ping.Offset * r
	c.centre = Vector3.new(pos.X + math.cos(ang) * dist, pos.Y, pos.Z + math.sin(ang) * dist)
	c.pingAt = os.clock()
	local list = cops()
	if #list > 0 then
		Net.fireList(list, "Cops", callMsg(c, kind))
	end
end

local function startChase(thief: Player)
	local c: Chase = {
		thief = thief,
		startedAt = os.clock(),
		bar = 0,
		shown = nil,
		pingAt = -math.huge,
		centre = nil,
		contrib = {},
		arresting = false,
	}
	chases[thief] = c
	ping(c, "call")
	updateCounts()
end

function endChase(thief: Player, reason: string)
	if not chases[thief] then
		return
	end
	chases[thief] = nil
	if thief.Parent then
		if reason ~= "arrested" then
			thief:SetAttribute("CopBar", nil) -- (an arrest keeps it full until the release)
		end
	end
	local list = cops()
	if #list > 0 then
		Net.fireList(list, "Cops", { type = "end", thief = thief.UserId, reason = reason })
	end
	updateCounts()
end

local function step(dt: number)
	local Chase = svc("ChaseService")
	if not Chase then
		return
	end
	-- new PLAYER CHASEs, and ones ChaseService ended (NO POLICE picked, left)
	for _, p in Players:GetPlayers() do
		local d = Chase:difficultyOf(p)
		if d and d.PlayerChase and Chase:heatOf(p) > 0 and not chases[p] then
			startChase(p)
		end
	end
	for p, c in chases do
		if not p.Parent then
			endChase(p, "left")
		elseif not c.arresting then
			local d = Chase:difficultyOf(p)
			if not (d and d.PlayerChase) or Chase:heatOf(p) <= 0 then
				endChase(p, "off")
			end
		end
	end
	local t = os.clock()
	local list = cops()
	local best: { [Player]: { rate: number, thief: Player, c: Chase } } = {}
	for thief, c in chases do
		if c.arresting then
			continue
		end
		local body = bodyOf(thief)
		if not body then
			continue -- respawning: the bar waits
		end
		local pos = body.Position
		-- the ping: every Ping.Every s, or as soon as they leave the circle (at most every 2 s)
		local away = if c.centre then Vector3.new(pos.X - c.centre.X, 0, pos.Z - c.centre.Z).Magnitude else math.huge
		if t - c.pingAt >= PC.Ping.Every or (away > PC.Ping.Radius and t - c.pingAt >= 2) then
			ping(c, "ping")
		end
		-- the bar
		local rate = 0
		for _, cop in list do
			if cop == thief or inThiefsCar(cop, thief) then
				continue
			end
			local b = bodyOf(cop)
			if not b then
				continue
			end
			local dist = (b.Position - pos).Magnitude
			if dist <= A.Range then
				local profile = DataService:get(cop)
				local r = CopsConfig.closeness(dist) * CopsConfig.arrestMult(CopsConfig.arrestLevel(profile)) / A.FillTime
				rate += r
				c.contrib[cop] = t
				local was = best[cop]
				if not was or r > was.rate then
					best[cop] = { rate = r, thief = thief, c = c }
				end
			end
		end
		if rate > 0 then
			c.bar = math.min(1, c.bar + rate * dt)
		else
			c.bar = math.max(0, c.bar - A.Drain * dt)
		end
		local shown = if c.bar > 0 then math.max(0.02, math.floor(c.bar * 50) / 50) else nil
		if shown ~= c.shown then
			c.shown = shown
			thief:SetAttribute("CopBar", shown)
		end
		if c.bar >= 1 then
			arrest(c)
		end
	end
	-- each cop's own view of the bar they fill the most
	for _, cop in list do
		local b = best[cop]
		local bar = if b then (if b.c.arresting then 1 else b.c.shown) else nil
		local target = if b then b.thief.UserId else nil
		local s = copShown[cop]
		if not s then
			s = {}
			copShown[cop] = s
		end
		if s.bar ~= bar then
			s.bar = bar
			cop:SetAttribute("CopBar", bar)
		end
		if s.target ~= target then
			s.target = target
			cop:SetAttribute("CopTarget", target)
		end
	end
end

-- The police outfit ---------------------------------------------------------------------
-- (user, 2026-11-06: "make player if they are cop wear a police outfit"): the AI officers' look (ArrestService makeOfficer), their own head,
-- face, skin and hair kept: no shirt / trousers / t-shirt / layered clothing, navy torso and arms (gloved hands), dark legs, the officers'
-- cap instead of their hats, no back / front / waist / shoulder / neck accessories. Put on (and taken off) only while out of a seat:
-- seated bodies aren't drawn from outside (DriverPoseController), CharacterService fits a seated avatar by scale and makes it massless,
-- and a part added mid-ride would miss both. A respawned cop is dressed again; a cop who switches back gets their own look again.
local OUTFIT = {
	Hat = 22588878, -- "Checkered Cop" (made by Roblox, 2010), the AI officers' cap (ArrestService HAT_ID)
	Shirt = Color3.fromRGB(table.unpack(K.OfficerColor)), -- navy: ChaseConfig.Chase.OfficerColor
	Legs = Color3.fromRGB(24, 26, 32), -- the officers' trousers
	Every = 0.5, -- s between checks
	Tries = 3, -- failed applies before giving up on that character
}
local ownLook: { [Player]: HumanoidDescription } = {} -- each cop's own look while they wear the uniform
local dressing: { [Player]: boolean } = {}
local dressFails: { [Model]: number } = {}

local function appliedDesc(hum: Humanoid): HumanoidDescription?
	local ok, d = pcall(function()
		return (hum :: any):GetAppliedDescription()
	end)
	return if ok and typeof(d) == "Instance" and d:IsA("HumanoidDescription") then d else nil
end

local function applyDesc(hum: Humanoid, d: HumanoidDescription): boolean
	-- (ApplyDescriptionAsync where the engine has it, else ApplyDescription; asking for a member it doesn't have throws, so asked in a pcall)
	local hasAsync = select(2, pcall(function()
		return (hum :: any).ApplyDescriptionAsync ~= nil
	end)) == true
	local ok, err = pcall(function()
		local h = hum :: any
		if hasAsync then
			h:ApplyDescriptionAsync(d)
		else
			h:ApplyDescription(d)
		end
	end)
	if not ok then
		warn("[CopsService] outfit:", err)
	end
	return ok
end

local function uniformOf(own: HumanoidDescription): HumanoidDescription
	local d = own:Clone()
	d.Shirt, d.Pants, d.GraphicTShirt = 0, 0, 0
	d.HatAccessory = tostring(OUTFIT.Hat)
	d.BackAccessory, d.FrontAccessory, d.WaistAccessory, d.ShouldersAccessory, d.NeckAccessory = "", "", "", "", ""
	pcall(function()
		(d :: any):SetAccessories({}, false) -- layered clothing (3D shirts, jackets) off; the rigid ones are set above
	end)
	d.TorsoColor = OUTFIT.Shirt
	d.LeftArmColor, d.RightArmColor = OUTFIT.Shirt, OUTFIT.Shirt
	d.LeftLegColor, d.RightLegColor = OUTFIT.Legs, OUTFIT.Legs
	return d
end

-- an accessory the description added: nothing touches, hits or sees it and it weighs nothing (as the officers' cap)
local function quietAccessories(char: Model)
	for _, a in char:GetChildren() do
		local h = if a:IsA("Accessory") then a:FindFirstChild("Handle") else nil
		if h and h:IsA("BasePart") then
			h.CanCollide, h.CanTouch, h.CanQuery, h.Massless = false, false, false, true
		end
	end
end

local function dressStep()
	for _, player in Players:GetPlayers() do
		if dressing[player] then
			continue
		end
		local char = player.Character
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		if not (char and hum) or hum.Health <= 0 or hum.SeatPart ~= nil then
			continue
		end
		if player:GetAttribute("Cuffed") ~= nil or player:GetAttribute("Arrest") ~= nil or char:GetAttribute("Ragdoll") ~= nil then
			continue -- (cuffed / being pulled out / ragdolled: the pose code owns the joints)
		end
		local want = roles[player] == "Cop"
		if want == (char:GetAttribute("CopOutfit") == true) or (dressFails[char] or 0) >= OUTFIT.Tries then
			continue
		end
		dressing[player] = true
		task.spawn(function()
			local ok = false
			if want then
				local own = appliedDesc(hum)
				if own then
					ownLook[player] = own
					ok = applyDesc(hum, uniformOf(own))
				end
			else
				local own = ownLook[player]
				ok = own == nil or applyDesc(hum, own) -- (nothing kept: their next spawn is their own look anyway)
				if ok then
					ownLook[player] = nil
				end
			end
			if player.Character == char and char.Parent then
				if ok then
					char:SetAttribute("CopOutfit", if want then true else nil)
					quietAccessories(char)
				else
					dressFails[char] = (dressFails[char] or 0) + 1
				end
			end
			dressing[player] = nil
		end)
	end
	for char in dressFails do
		if not char.Parent then
			dressFails[char] = nil
		end
	end
end

-- Practice thief (Studio only) ------------------------------------------------------------
-- (user, 2026-11-06: "let me also see what its like taking a person down as a cop it might be too hard"): Workspace attribute TestThiefBot
-- = true before a 2-player local test (Test > Clients and Servers). The first player to join is the human (COP without buying it, this
-- test's profile only); every other one is a bot thief: player attribute ThiefBot, the tutorial done, THIEF, seated in their car, PLAYER
-- CHASE (again Again s after a chase ends). Their client drives itself (Controllers/ThiefBotController). Never in a live game.
local BOT = { Again = 6, Every = 1 }
local botFirst: number? = nil
local botDue: { [Player]: number } = {}

local function botOn(): boolean
	if not RunService:IsStudio() then
		return false
	end
	local ok, v = pcall(function()
		return workspace:GetAttribute("TestThiefBot")
	end)
	return ok and v == true
end

local function botAdded(player: Player)
	if not botOn() then
		return
	end
	if botFirst == nil then
		botFirst = player.UserId
	elseif player.UserId ~= botFirst then
		player:SetAttribute("ThiefBot", true)
	end
end

local function botProfile(player: Player, profile: any)
	if not botOn() or type(profile) ~= "table" then
		return
	end
	if player:GetAttribute("ThiefBot") == true then
		if type(profile.tutorial) ~= "table" then
			profile.tutorial = { step = "car", f = 0 }
		end
		profile.tutorial.done = true
		for _, after in { 0, 1, 3 } do
			task.delay(after, function()
				if player.Parent then
					player:SetAttribute("TutorialActive", nil)
				end
			end)
		end
		DataService:push(player)
	elseif player.UserId == botFirst then
		if type(profile.cop) ~= "table" then
			profile.cop = {}
		end
		profile.cop.owned = true
		DataService:push(player)
	end
end

local function botStep()
	if not botOn() then
		return
	end
	local Chase = svc("ChaseService")
	local CS = svc("CharacterService")
	local VS = svc("VehicleService")
	for _, p in Players:GetPlayers() do
		if p:GetAttribute("ThiefBot") ~= true or not DataService:get(p) then
			continue
		end
		if roles[p] ~= "Thief" then
			setRole(p, "Thief")
		end
		if p:GetAttribute("Cuffed") ~= nil or p:GetAttribute("Arrest") ~= nil then
			botDue[p] = nil
			continue
		end
		-- in their car
		local hum = p.Character and p.Character:FindFirstChildOfClass("Humanoid")
		local car = VS and VS.getCar and VS:getCar(p)
		local away = VS and VS.isAway and VS:isAway(p)
		if hum and hum.Health > 0 and car and not away and CS and CS.rideOf and CS:rideOf(p) == nil and CS.seat then
			pcall(CS.seat, CS, p, car, "DriverSeat")
		end
		-- PLAYER CHASE, again Again s after one ends
		if Chase and Chase.modeOf and Chase.setMode and Chase:heatOf(p) <= 0 and Chase:modeOf(p) == "None" then
			local due = botDue[p]
			if not due then
				botDue[p] = os.clock() + BOT.Again
			elseif os.clock() >= due then
				botDue[p] = nil
				pcall(Chase.setMode, Chase, p, "Player")
			end
		else
			botDue[p] = nil
		end
	end
end

-- Becoming a cop (remote CopUpgrade("Role"), the pick screen's COP while it shows its price; user, 2026-11-06: "also i think we need
-- to make it so being a police officer you have to purchase for $"): CopsConfig.Unlock.Price once (GarageService.spend keeps a running
-- chase's fine), saved in profile.cop.owned, then the role at once. The answer is the pick's own (Cops { type = "role" }).
local function buyRole(player: Player)
	local profile = DataService:get(player)
	if not profile then
		Net.fire(player, "Cops", { type = "role", ok = false, role = roles[player], why = "bad" })
		return
	end
	local blocked = switchBlocked(player) -- (asked before any cash goes: mid-chase or cuffed, nothing is bought)
	if blocked then
		Net.fire(player, "Cops", { type = "role", ok = false, role = roles[player], why = blocked })
		return
	end
	if not CopsConfig.ownsCop(profile) then
		local price = CopsConfig.Unlock.Price
		local GS = svc("GarageService")
		local paid = false
		if GS and GS.spend then
			paid = GS.spend(player, profile, price)
		else
			paid = DataService:spendCash(player, price)
		end
		if not paid then
			Net.fire(player, "Cops", { type = "role", ok = false, role = roles[player], why = "cash" })
			return
		end
		if type(profile.cop) ~= "table" then
			profile.cop = {}
		end
		profile.cop.owned = true
		DataService:push(player)
		if DataService.saveNow then
			task.spawn(pcall, DataService.saveNow, DataService, player) -- (a purchase: saved now, not at the next autosave)
		end
		Net.fire(player, "Notify", "COP UNLOCKED")
	end
	local ok, why = setRole(player, "Cop")
	Net.fire(player, "Cops", { type = "role", ok = ok, role = roles[player], why = why })
end

-- The cop shop's ARREST SPEED (remote CopUpgrade).
local function buyUpgrade(player: Player, kind: string)
	if kind == "Role" then
		buyRole(player)
		return
	end
	if kind ~= "Arrest" then
		return
	end
	if roles[player] ~= "Cop" then
		Net.fire(player, "Notify", "Cops only.")
		return
	end
	local profile = DataService:get(player)
	if not profile then
		return
	end
	local lv = CopsConfig.arrestLevel(profile)
	local price = U.Prices[lv + 1]
	if not price then
		Net.fire(player, "Notify", "Already at maximum.")
		return
	end
	local GS = svc("GarageService")
	if GS and GS.spend then
		if not GS.spend(player, profile, price) then
			return
		end
	elseif not DataService:spendCash(player, price) then
		Net.fire(player, "Notify", "Not enough cash yet.")
		return
	end
	if type(profile.cop) ~= "table" then
		profile.cop = {}
	end
	profile.cop.arrest = lv + 1
	DataService:push(player)
	Net.fire(player, "Notify", U.Label .. " LEVEL " .. (lv + 1))
end

function CopsService:Init()
	ensureTeams()
	-- profile.cop = { arrest = 0..#Prices, owned = bool (the cop role bought) } (FIELD_OWNERS cop = "CopsService")
	DataService:addSanitizer(function(profile: any, raw: any)
		local lv, owned = 0, false
		if type(raw.cop) == "table" then
			lv = math.clamp(math.floor(tonumber(raw.cop.arrest) or 0), 0, #U.Prices)
			owned = raw.cop.owned == true
		end
		profile.cop = { arrest = lv, owned = owned }
	end, "CopsService")
	Net.on("PickRole", function(player, role)
		local ok, why = setRole(player, role)
		Net.fire(player, "Cops", { type = "role", ok = ok, role = roles[player], why = why })
	end)
	Net.on("CopUpgrade", function(player, kind)
		buyUpgrade(player, kind)
	end)
	Players.PlayerAdded:Connect(botAdded)
	for _, p in Players:GetPlayers() do
		botAdded(p)
	end
	Players.PlayerRemoving:Connect(function(p)
		local c = chases[p]
		if c then
			endChase(p, "left")
		end
		roles[p] = nil
		copShown[p] = nil
		ownLook[p] = nil
		dressing[p] = nil
		botDue[p] = nil
		for _, ch in chases do
			ch.contrib[p] = nil
		end
		updateCounts()
	end)
	updateCounts()
end

function CopsService:Start()
	local VS = svc("VehicleService")
	if VS and VS.CarSpawned then
		VS.CarSpawned:Connect(function(player: Player, _model: Model)
			task.defer(refreshCar, player)
		end)
	end
	if DataService.OnProfileReady then
		DataService:OnProfileReady(botProfile) -- (Studio's practice thief only: nothing otherwise)
	end
	local acc, carAcc, dressAcc, botAcc = 0, 0, 0, 0
	RunService.Heartbeat:Connect(function(dt)
		acc += dt
		carAcc += dt
		dressAcc += dt
		botAcc += dt
		if dressAcc >= OUTFIT.Every then
			dressAcc = 0
			local ok, err = pcall(dressStep)
			if not ok then
				warn("[CopsService] outfit:", err)
			end
		end
		if botAcc >= BOT.Every then
			botAcc = 0
			local ok, err = pcall(botStep)
			if not ok then
				warn("[CopsService] practice thief:", err)
			end
		end
		if acc >= 0.1 then
			local s = math.min(acc, 0.5)
			acc = 0
			local ok, err = pcall(step, s)
			if not ok then
				warn("[CopsService]", err)
			end
		end
		if carAcc >= 1 then
			carAcc = 0
			for p in roles do
				refreshCar(p) -- (a new car, a called car)
			end
		end
	end)
end

return CopsService
