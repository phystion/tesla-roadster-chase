--!strict
--[[
	ArrestService: the AI police catch you (2026-10-20, user: "Cops should be able to pull player
	out of car, stop them, and if caught depending on difficulty the player will lose money").
	ChaseService calls ArrestService:begin(player) once the pull-over condition holds (car
	stopped / boxed in / flipped next to a cop, or the player on foot near one). Then:
	  1. the nearest AI police car on the player's level stops (PoliceService:holdCop) and an officer gets out, onto
	     ground at the player's level, never into the air (officerSpot; 2026-11-04, user: "the cop itself can not fly only
	     cars") (an R15 character built from a plain HumanoidDescription, navy uniform + cap, tag
	     AIOfficer; ArrestPoseController animates its run; no animation assets). The cops around the scene wait
	     (Chase.HoldNear), the rest keep coming.
	  2. the officer runs to the player's driver door (or straight at a player on foot) at
	     the difficulty's PullOver.OfficerSpeed, one set speed (2026-11-04, user: "for police it needs to have a set speed it
	     can run at -> running animation too"; he sprinted up to 60 studs/s until then). Nobody is arrested
	     from another level or in the air, on any difficulty (Chase.ArrestLevel, ArrestAirGap): an officer stays
	     on the ground and gives up. Driving off (faster than Chase.AbortSpeed
	     with the officer still out of reach), getting AbortDistance away or Chase.OfficerMaxRun s going by cancels it:
	     the chase carries on. A police car shoving the car is not driving off: for Chase.BumpGrace
	     after a cop's hit (ChaseService:shoved) the officer keeps coming (2026-10-29). Player
	     attribute Arrest = 0..1 shows the HUD's "being caught" bar.
	  3. at the car (2026-11-03): the car stops dead, the door opens and he reaches in (Chase.DoorSeconds, model attribute
	     Pose), then hauls the driver out over the sill onto the road in front of him (PullSeconds; the car
	     is locked), who then plays the arrest pose (attributes Cuffed / CuffedAt:
	     ArrestPoseController, hands up then behind the back) and is cuffed. The tutorial's first
	     catch too (2026-10-28, user: "make it so initial cops can pull you out of car"; from
	     2026-10-25 a catch during the tutorial had left the player in the car, uncuffed)
	  4. ChaseService:caught settles the chase (earned - fine, never below $0, Busted event:
	     the CAUGHT screen). After Chase.ReleaseDelay the cuffs come off and the player is put
	     straight back in the driver's seat of their car (2026-10-25; before, they stood next to
	     it); the officer walks back to the cruiser and every chase cop drives off
	     (PoliceService.release).
	Safe zones (Shared/SafeZone, the Home spawn lot): arrests happen there like anywhere else since
	2026-11-01 (user: "make the safe zone not disable police"). With SafeZone.Config.StopsPolice (as
	until then) begin refuses there, and an officer still running is called off once the player is
	inside one (nobody is cuffed in a safe zone).
	The tutorial's capture (2026-11-06, ChaseConfig.TutorialChase): begin(player, true) catches them at any speed: the car stops dead and is held
	(letGo lets it go after the pull, or if the arrest is called off), on foot they stand still for him; the rest as above. A held car counts as
	standing still (heldStill), whatever speed the server still reads on it (settle).
	API: ArrestService:begin(player, force?) ; ArrestService:isArresting(player) -> boolean
		 ArrestService:phase(player) -> "run" | "door" | "pull" | "cuff" | "done" | nil ; ArrestService:cancel(player) -> boolean
		 (2026-11-07, chase quests: MissionService fails a quest only once the arrest is past "run", and calls off one still in
		 it when the quest is over)
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ChaseConfig = require(Shared:WaitForChild("ChaseConfig"))
local SafeZone = require(Shared:WaitForChild("SafeZone"))

local K = ChaseConfig.Chase
local ArrestService = {}

type Arrest = {
	cop: any?,
	officer: Model?,
	hum: Humanoid?,
	phase: string, -- "run" | "door" | "pull" | "cuff" | "done"
	started: number,
	startDist: number,
	cuffAt: number,
	moveAt: number,
	d: any,
	waitAt: number?, -- the officer at the door since (PullOver.DoorWait, 2026-11-06)
}

local arrests: { [Player]: Arrest } = {}
local retryAt: { [Player]: number } = {}
local starting: { [Player]: boolean } = {} -- an officer is being made for them (makeOfficer yields)
local services: { [string]: any } = {}
local folder: Folder? = nil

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

local function officerFolder(): Folder
	if folder and folder.Parent then
		return folder
	end
	local fx = workspace:FindFirstChild("ChaseFx")
	if not fx then
		fx = Instance.new("Folder")
		fx.Name = "ChaseFx"
		fx.Parent = workspace
	end
	local f = fx:FindFirstChild("Officers")
	if not f then
		f = Instance.new("Folder")
		f.Name = "Officers"
		f.Parent = fx
	end
	folder = f :: Folder
	return f :: Folder
end

-- What a body can stand on from `up` over pos to `down` under it. -> the point, or nil.
local function standOn(pos: Vector3, up: number, down: number): Vector3?
	local p = RaycastParams.new()
	p.FilterType = Enum.RaycastFilterType.Exclude
	p.RespectCanCollide = true
	local list: { Instance } = { officerFolder() }
	for _, name in { "Cars", "LocalTraffic", "LocalEffects" } do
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
	local hit = workspace:Raycast(pos + Vector3.new(0, up, 0), Vector3.new(0, -(up + down), 0), p)
	return if hit then hit.Position else nil
end

-- Where the officer gets out: on the ground by his car at the player's level (`at`). A cop hovering beside a small roof (Lib/PoliceRoof): at
-- the roof's edge, on the way to the player. Nowhere to stand: no officer (only the cars fly).
local function officerSpot(cop: any, at: Vector3, runFrom: number?): Vector3?
	local door = (cop.chassis.CFrame * CFrame.new(-5, 0, -1)).Position
	local to = Vector3.new(at.X - door.X, 0, at.Z - door.Z)
	local len = to.Magnitude
	local dir = if len > 1 then to.Unit else Vector3.zero
	-- (runFrom: PullOver.RunTime x his speed, 2026-11-06: he gets out that far from them on his cop's side, at most at its door, so his run is
	-- about RunTime s every time; from the cop's door up to 80 studs away it was up to 5 s on NORMAL, and the bar's fill with it)
	for d = if runFrom then math.max(0, len - runFrom) else 0, len, 4 do
		local p = door + dir * d
		local hit = standOn(Vector3.new(p.X, at.Y, p.Z), 8, K.ArrestLevel)
		if hit then
			return hit
		end
	end
	return nil
end

-- The officer's hat (2026-11-06, user: "as for police hat make the police actually have a hat"): the catalog's "Checkered Cop" (made by Roblox, 2010:
-- navy crown, silver badge, checkered band, black visor), measured on this rig: 1.42 wide, sitting 0.26 down over the top of the head. Until then two
-- navy boxes welded on the head, which is still the fallback if it doesn't load (a hat that can't load just leaves the officer bare, no error).
-- Backups that fit too: 20721308 "Traffic Cop" (Roblox), 10715773961 "Police Officer Cap" (user-made)
local HAT_ID = 22588878

-- A police officer: a plain R15 body in a navy uniform with a peaked cap.
-- (chaseOf: the arrested player's UserId, model attribute ChaseOf: only they, or a passenger in their
-- car, see the officer; Shared/CopView, 2026-10-29)
local function makeOfficer(at: CFrame, speed: number, chaseOf: number): (Model?, Humanoid?)
	local navy = Color3.fromRGB(table.unpack(K.OfficerColor))
	local desc = Instance.new("HumanoidDescription")
	desc.HatAccessory = tostring(HAT_ID)
	desc.HeadColor = Color3.fromRGB(214, 168, 132)
	desc.TorsoColor = navy
	desc.LeftArmColor = navy
	desc.RightArmColor = navy
	desc.LeftLegColor = Color3.fromRGB(24, 26, 32)
	desc.RightLegColor = Color3.fromRGB(24, 26, 32)
	local ok, model = pcall(function()
		return Players:CreateHumanoidModelFromDescription(desc, Enum.HumanoidRigType.R15)
	end)
	if not ok or not model then
		warn("[ArrestService] officer failed:", model)
		return nil, nil
	end
	local m = model :: Model
	m.Name = "Officer"
	local hum = m:FindFirstChildOfClass("Humanoid") :: Humanoid
	hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	hum.WalkSpeed = speed
	hum.UseJumpPower = true
	hum.JumpPower = 0
	local head = m:FindFirstChild("Head") :: BasePart?
	-- the hat (HAT_ID): as the old cap parts, nothing touches, hits or sees it, it weighs nothing and, small, casts no shadow
	local hat = m:FindFirstChildOfClass("Accessory")
	local handle = hat and hat:FindFirstChild("Handle")
	if handle and handle:IsA("BasePart") then
		handle.CanCollide = false
		handle.CanTouch = false
		handle.CanQuery = false
		handle.Massless = true
		handle.CastShadow = false
	elseif head then
		-- (it didn't load: the navy box cap, as before 2026-11-06)
		local function capPart(name: string, size: Vector3, offset: CFrame)
			local p = Instance.new("Part")
			p.Name = name
			p.Size = size
			p.Color = navy
			p.Material = Enum.Material.SmoothPlastic
			p.TopSurface = Enum.SurfaceType.Smooth
			p.BottomSurface = Enum.SurfaceType.Smooth
			p.CanCollide = false
			p.CanQuery = false
			p.CanTouch = false
			p.Massless = true
			p.CFrame = head.CFrame * offset
			local w = Instance.new("Weld")
			w.Part0 = head
			w.Part1 = p
			w.C0 = offset
			w.Parent = p
			p.Parent = m
		end
		local top = head.Size.Y / 2
		capPart("Cap", Vector3.new(1.25, 0.42, 1.25), CFrame.new(0, top + 0.05, 0.05))
		capPart("CapBrim", Vector3.new(1.05, 0.08, 0.55), CFrame.new(0, top - 0.12, -0.6))
	end
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			d.CollisionGroup = "Characters"
		end
	end
	CollectionService:AddTag(m, "AIOfficer")
	m:SetAttribute("ChaseOf", chaseOf)
	m.ModelStreamingMode = Enum.ModelStreamingMode.Atomic -- (he reaches a client whole: ArrestPoseController animates his joints)
	m:PivotTo(at)
	m.Parent = officerFolder()
	local root = m:FindFirstChild("HumanoidRootPart") :: BasePart?
	if root then
		pcall(function()
			root:SetNetworkOwner(nil)
		end)
	end
	return m, hum
end

-- A car held for the arrest is anchored where it was caught, but the server can keep reading the speed it had then: the driver's client owns it
-- and its last physics updates still land after the anchor (2026-11-06, a phone landing from FLY into the tutorial's capture: 19 studs/s on the
-- anchored chassis for good, over Chase.DoorSlow, so the officer stood at the door until OfficerMaxRun let the car go and the capture took it
-- again 3 s later: "my car is stuck it wont move"). So the run phase takes a held car as standing still (heldStill), and settle clears that
-- stale speed each step and before the car is let go (it rolled off with it, or flew off with FLY held).
local function settle(part: BasePart)
	if part.AssemblyLinearVelocity ~= Vector3.zero then
		part.AssemblyLinearVelocity = Vector3.zero
	end
	if part.AssemblyAngularVelocity ~= Vector3.zero then
		part.AssemblyAngularVelocity = Vector3.zero
	end
end

local function heldStill(a: any, ch: BasePart?): boolean
	return ch ~= nil and a.heldChassis == ch and ch.Anchored
end

-- What the door and pull phases hold still.
local function letGo(a: any)
	if a.heldChassis and a.heldChassis.Parent then
		settle(a.heldChassis)
		a.heldChassis.Anchored = false
	end
	a.heldChassis = nil
	if a.heldRoot and a.heldRoot.Parent then
		a.heldRoot.Anchored = false
	end
	a.heldRoot = nil
end

local restore: (Player) -> ()
local function cleanup(player: Player, a: Arrest)
	letGo(a)
	if arrests[player] == a then
		arrests[player] = nil
	end
	if a.officer then
		a.officer:Destroy()
	end
	local PS = svc("PoliceService")
	if a.cop and PS and PS.holdCop then
		pcall(PS.holdCop, PS, a.cop, false)
	end
	if player.Parent then
		player:SetAttribute("Arrest", nil)
	end
end

local function abort(player: Player, a: Arrest)
	local PS = svc("PoliceService")
	if PS and PS.holdTarget then
		pcall(PS.holdTarget, PS, player, false)
	end
	cleanup(player, a)
	if (a :: any).frozeFoot and player.Parent then
		restore(player) -- (the tutorial's capture stood them still on foot)
	end
	retryAt[player] = os.clock() + 3
	local Chase = svc("ChaseService")
	if Chase then
		Chase:hold(player, false)
	end
end

function restore(player: Player)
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

function ArrestService:isArresting(player: Player): boolean
	return arrests[player] ~= nil
end

-- (2026-11-07, chase quests) How far their arrest has got: nil = none; "run" = the officer on his way, or at the door before he opens
-- it (driving off still escapes him); "door" / "pull" / "cuff" / "done" = locked in (the car held, the driver pulled out, cuffed).
function ArrestService:phase(player: Player): string?
	local a = arrests[player]
	return if a then a.phase else nil
end

-- (2026-11-07, chase quests: MissionService, a quest that is over) Calls off an arrest still in its "run" phase, as driving off would
-- (the officer gone, his cruiser and the cops round the scene let go, the bar cleared, a new one not before 3 s). true = no arrest
-- left; false = it is locked in (it goes on: its catch ends the chase).
function ArrestService:cancel(player: Player): boolean
	local a = arrests[player]
	if not a then
		return true
	end
	if a.phase ~= "run" then
		return false
	end
	abort(player, a)
	return true
end

-- How much air is under this point (cars and people don't count as ground).
function ArrestService:airGap(pos: Vector3): number
	local p = RaycastParams.new()
	p.FilterType = Enum.RaycastFilterType.Exclude
	p.RespectCanCollide = true
	local list: { Instance } = { officerFolder() }
	for _, name in { "Cars", "LocalTraffic", "LocalEffects" } do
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
	local hit = workspace:Raycast(pos, Vector3.new(0, -300, 0), p)
	return if hit then pos.Y - hit.Position.Y else math.huge
end

function ArrestService:begin(player: Player, force: boolean?)
	if arrests[player] or starting[player] or os.clock() < (retryAt[player] or 0) then
		return
	end
	local Chase = svc("ChaseService")
	local PS = svc("PoliceService")
	local CS = svc("CharacterService")
	if not Chase or not PS or not CS or not Chase:isChased(player) then
		return
	end
	local d = Chase:difficultyOf(player)
	local body = CS:bodyOf(player)
	if not d or not body then
		return
	end
	if SafeZone.stopsPolice(body.Position) and not (Chase.isFirstChase and Chase:isFirstChase(player)) then
		return -- nobody is pulled over or cuffed in a safe zone that stops the police (not in the first NORMAL chase)
	end
	-- still rolling faster than the drive-off speed: no officer yet (they would only pop out
	-- and give up at once); ChaseService keeps the pull-over bar full and asks again
	local car, seat = CS:rideOf(player)
	local cch = car and car.PrimaryPart
	-- (PullOver.AbortSpeed: a difficulty's own drive-off speed, HARD's weak-car arrest; 2026-10-29. Not for the tutorial's capture: force)
	if not force and cch and cch.AssemblyLinearVelocity.Magnitude > (d.PullOver.AbortSpeed or K.AbortSpeed) - 2 then
		return
	end
	if self:airGap(body.Position) > K.ArrestAirGap then
		return -- in the air: nobody is pulled out of the sky
	end
	-- an officer only ever comes from a police car on the player's level (their own cops: Shared/CopView); none: no arrest
	local cop = PS.nearestCop and PS:nearestCop(body.Position, 80, player, K.ArrestLevel) or nil
	-- (2026-11-14: or the officer who came down a police helicopter's rope and stands by, HeliService:takeOfficer: then no police car,
	-- `dropped` = { officer, hum, spot })
	local dropped: any = nil
	if not cop then
		local HS = svc("HeliService")
		dropped = HS and HS.takeOfficer and HS:takeOfficer(player, body.Position) or nil
		if not dropped then
			return
		end
	end
	local P = d.PullOver
	local spot: Vector3? = nil
	if cop then
		spot = officerSpot(cop, body.Position, if P.RunTime and P.OfficerSpeed then P.RunTime * P.OfficerSpeed else nil)
	else
		spot = dropped.spot
	end
	if not spot then
		return
	end
	-- force (the tutorial's capture, ChaseConfig.TutorialChase): caught at once at any speed: their car stops dead here and stays held until the pull
	-- (letGo), a driver only; on foot they stand still for him (restore puts their walk back if it is called off)
	local held: BasePart? = nil
	local froze = false
	if force then
		if cch and car and seat == "DriverSeat" then
			cch.AssemblyLinearVelocity = Vector3.zero
			cch.AssemblyAngularVelocity = Vector3.zero
			cch.Anchored = true
			held = cch
			car:SetAttribute("LockedUntil", workspace:GetServerTimeNow() + 30)
		elseif not car then
			local ph = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
			if ph then
				ph.WalkSpeed = 0
				ph.JumpPower = 0
				ph.JumpHeight = 0
				froze = true
			end
		end
	end
	local function unhold()
		if held and held.Parent then
			settle(held)
			held.Anchored = false
		end
		if froze and player.Parent then
			restore(player)
		end
	end
	if cop then
		PS:holdCop(cop, true)
	end
	local door = spot + Vector3.new(0, 3, 0)
	local from = CFrame.lookAt(door, Vector3.new(body.Position.X, door.Y, body.Position.Z))
	-- (this yields, and ChaseService asks again every tick while the bar is full: until 2026-11-04 each ask made another officer, and all but
	-- the last stayed standing in the world)
	local officer: Model?, hum: Humanoid? = nil, nil
	if dropped then
		officer, hum = dropped.officer, dropped.hum
		if hum then
			hum.WalkSpeed = d.PullOver.OfficerSpeed
		end
	else
		starting[player] = true
		officer, hum = makeOfficer(from, d.PullOver.OfficerSpeed, player.UserId)
		starting[player] = nil
	end
	if not officer then
		unhold()
		if cop then
			PS:holdCop(cop, false)
		end
		retryAt[player] = os.clock() + 1 -- (ChaseService asks again every tick while the bar is full)
		return
	end
	if not player.Parent or not Chase:isChased(player) then
		officer:Destroy() -- (the chase ended meanwhile)
		unhold()
		if cop then
			PS:holdCop(cop, false)
		end
		return
	end
	local a: Arrest = {
		cop = cop,
		officer = officer,
		hum = hum,
		phase = "run",
		started = os.clock(),
		startDist = math.max(8, (from.Position - body.Position).Magnitude),
		cuffAt = 0,
		moveAt = 0,
		d = d,
	}
	local ax: any = a
	ax.heldChassis = held -- (the tutorial's capture: letGo lets it go after the pull, or cleanup if it is called off)
	ax.frozeFoot = froze
	arrests[player] = a
	Chase:hold(player, true)
	player:SetAttribute("Arrest", 0)
end

-- At the door he stands facing the car.
local function faceCar(a: any, hum: Humanoid, oroot: BasePart)
	if a.heldChassis then
		hum.AutoRotate = false
		local p, c = oroot.Position, a.heldChassis.Position
		local look = oroot.CFrame.LookVector
		local have = math.atan2(-look.X, -look.Z)
		local want = math.atan2(-(c.X - p.X), -(c.Z - p.Z))
		local turn = (want - have + math.pi) % (2 * math.pi) - math.pi
		oroot.CFrame = CFrame.new(p) * CFrame.Angles(0, have + math.clamp(turn, -1.2, 1.2), 0)
		oroot.AssemblyAngularVelocity = Vector3.zero
	end
end

local function step()
	local CS = svc("CharacterService")
	local Chase = svc("ChaseService")
	local Police = svc("PoliceService")
	if not CS or not Chase then
		return
	end
	local now = os.clock()
	for player, a in arrests do
		if a.phase == "done" then
			continue
		end
		local officer, hum = a.officer, a.hum
		local oroot = officer and officer:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not player.Parent or not officer or not officer.Parent or not hum or hum.Health <= 0 or not oroot then
			if player.Parent then
				abort(player, a)
			else
				cleanup(player, a)
			end
			continue
		end
		local car, seat = CS:rideOf(player)
		local root = CS:root(player)
		local here = CS:bodyOf(player)
		-- a held car keeps no speed (settle)
		local hc = (a :: any).heldChassis
		if hc and hc.Parent and hc.Anchored then
			settle(hc)
		end
		-- the cops around the scene wait (lights and sirens stay on), the rest keep coming
		if here and Police and Police.holdAround then
			Police:holdAround(player, a.cop, here.Position)
		end
		if a.phase == "run" then
			if here and SafeZone.stopsPolice(here.Position) and not (Chase.isFirstChase and Chase:isFirstChase(player)) then
				abort(player, a) -- made it into a safe zone that stops the police before the officer got there
				continue
			end
			local target: Vector3
			local rolling = false
			if car and seat == "DriverSeat" then
				target = CS:doorPoint(car).Position
				local ch = car.PrimaryPart
				-- (a car the capture holds can't roll: heldStill)
				rolling = ch ~= nil and not heldStill(a, ch) and ch.AssemblyLinearVelocity.Magnitude > (a.d.PullOver.AbortSpeed or K.AbortSpeed)
				-- (not while a police car's shove is what moves it: Chase.BumpGrace after a cop's hit; user
				-- 2026-10-29: "getting bumped so hard it was resetting the arrest bar")
				if rolling and (oroot.Position - ch.Position).Magnitude > 10 and not (Chase.shoved and Chase:shoved(player)) then
					abort(player, a) -- drove off before the officer got there
					continue
				end
			elseif root then
				target = root.Position
			else
				continue
			end
			local dist = (Vector3.new(target.X, 0, target.Z) - Vector3.new(oroot.Position.X, 0, oroot.Position.Z)).Magnitude
			if dist > K.AbortDistance or now - a.started > K.OfficerMaxRun + (a.d.PullOver.DoorWait or 0) then
				abort(player, a)
				continue
			end
			-- up in the air, or on another level than the officer (a bridge, a roof): he can't get to them
			local body = here or root
			if body and ArrestService:airGap(body.Position) > K.ArrestAirGap then
				abort(player, a)
				continue
			end
			local dy = math.abs(target.Y - oroot.Position.Y)
			local sameLevel = dy <= K.ArrestLevel
			if sameLevel then
				a.offLevelAt = nil
			else
				a.offLevelAt = a.offLevelAt or now
				if now - a.offLevelAt >= K.ArrestLevelGrace then
					abort(player, a)
					continue
				end
			end
			-- the bar: how far the officer has come, so it is full as the cuffs go on (2026-10-29, user: "the arrest
			-- doesnt align with the slow bar fill"). Only an officer stuck for 2 s steps up, so someone on foot can run for it
			-- (user: "the normal mode is too hard for player on ground").
			-- the bar while he comes: by time over RunTime s (quicker as the chase goes on: / (1 + Ramp)), not by how far he still has to run, so
			-- it rises evenly (2026-11-06, user: "make it fill up the caught bar consistent dont make it jump up"); to 0.8, the rest is his wait
			-- (his run and his wait: ChaseService:pullTimes, with the time Ramp and a stock car's steps in them, 2026-11-06)
			local _, runFor, waitFor = Chase:pullTimes(player)
			local runBar = math.floor(math.clamp((now - a.started) / runFor, 0, 1) * 0.8 * 20) / 20
			if now >= a.moveAt then
				a.moveAt = now + 0.2
				hum:MoveTo(target)
			end
			-- an officer stuck on something on the same level (a tunnel tube, a fence, a flyover edge) steps up after a few
			-- seconds (user: "i was in a tunnel ... the handcuffs didnt work"); never up or down to another level, and
			-- never onto a car still rolling from a shove (it steps up once the car has settled)
			if now - (a.checkAt or a.started) >= 1 then
				local moved = (oroot.Position - (a.lastPos or oroot.Position)).Magnitude
				a.stuck = if moved < 1.5 and a.lastPos then (a.stuck or 0) + 1 else 0
				a.lastPos, a.checkAt = oroot.Position, now
			end
			if dist > (if car then 5 else 4) and not rolling and sameLevel and (a.stuck or 0) >= 2 then
				local spot = if car then CS:doorPoint(car) else CFrame.lookAt(target + Vector3.new(0, 0, 3), target)
				officer:PivotTo(spot)
				oroot.AssemblyLinearVelocity = Vector3.zero
				dist = 0
			end
			-- (a held car stands still, whatever speed is left on it: heldStill)
			local carSpeed = if car and car.PrimaryPart and not heldStill(a, car.PrimaryPart) then car.PrimaryPart.AssemblyLinearVelocity.Magnitude else 0
			local atDoor = dist <= (if car then 5 else 4) and sameLevel and carSpeed <= K.DoorSlow and now - a.started >= runFor
			a.waitAt = if atDoor then (a.waitAt or now) else nil
			if not atDoor then
				player:SetAttribute("Arrest", runBar)
			elseif now - (a.waitAt :: number) < waitFor then
				-- at the door with the bar near full, he waits PullOver.DoorWait s before opening it (2026-11-06, user: "it should almost fill the
				-- bar but not. fully do it have a delay before it fully fills up thats bigger in easier modes"): driving off (over AbortSpeed, more
				-- than 10 studs from him: above) or running off now and he gives up, the bar drains
				player:SetAttribute("Arrest", math.floor((0.8 + 0.15 * (now - (a.waitAt :: number)) / waitFor) * 20) / 20)
			else
				local ph = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
				if ph then
					ph.WalkSpeed = 0
					ph.JumpPower = 0
					ph.JumpHeight = 0
				end
				player:SetAttribute("Arrest", 0.95)
				if car and car.PrimaryPart then
					-- the car stops dead, the door opens, he reaches in
					local ch = car.PrimaryPart
					ch.AssemblyLinearVelocity = Vector3.zero
					ch.AssemblyAngularVelocity = Vector3.zero
					ch.Anchored = true
					a.heldChassis = ch
					car:SetAttribute("LockedUntil", workspace:GetServerTimeNow() + 30)
					CS:openDriverDoor(car, K.DoorSeconds + K.PullSeconds + 0.5)
					a.door = CS:doorPoint(car)
					local out = Vector3.new(a.door.Position.X - ch.Position.X, 0, a.door.Position.Z - ch.Position.Z)
					out = if out.Magnitude > 1e-3 then out.Unit else Vector3.xAxis
					-- he stays where he got to, unless that's where the driver is about to land
					local gap = Vector3.new(oroot.Position.X - a.door.Position.X, 0, oroot.Position.Z - a.door.Position.Z).Magnitude
					hum:MoveTo(if gap < 2.2 then a.door.Position + out * 2.4 else oroot.Position)
					officer:SetAttribute("Pose", "reach")
					a.phase = "door"
					a.doorAt = now
				else
					-- on foot: straight to the cuffs
					officer:SetAttribute("Pose", "hold")
					a.phase = "cuff"
					a.cuffAt = now
					player:SetAttribute("Arrest", 1)
					player:SetAttribute("Cuffed", -1)
					player:SetAttribute("CuffedAt", workspace:GetServerTimeNow())
					hum:MoveTo(oroot.Position)
				end
			end
		elseif a.phase == "door" then
			faceCar(a, hum, oroot)
			if now - a.doorAt >= K.DoorSeconds then
				-- he hauls them out: off the seat, over the sill, onto the road in front of him
				officer:SetAttribute("Pose", "pull")
				local r = CS:root(player)
				if r then
					r.Anchored = true
					a.heldRoot = r
				end
				CS:unseat(player, nil, true)
				a.phase = "pull"
				a.pullAt = now
				local from = r and r.CFrame
				local to = a.door
				if r and from and to then
					task.spawn(function()
						local t0 = os.clock()
						while a.heldRoot == r and r.Parent do
							local k = math.clamp((os.clock() - t0) / K.PullSeconds, 0, 1)
							local e = k * k * (3 - 2 * k)
							r.CFrame = from:Lerp(to, e) + Vector3.new(0, math.sin(k * math.pi) * 1.1, 0)
							if k >= 1 then
								break
							end
							RunService.Heartbeat:Wait()
						end
					end)
				end
			end
		elseif a.phase == "pull" then
			faceCar(a, hum, oroot)
			if now - a.pullAt >= K.PullSeconds then
				letGo(a)
				hum.AutoRotate = true
				if root then
					root.AssemblyLinearVelocity = Vector3.zero
				end
				officer:SetAttribute("Pose", "hold")
				a.phase = "cuff"
				a.cuffAt = now
				player:SetAttribute("Arrest", 1)
				player:SetAttribute("Cuffed", -1)
				player:SetAttribute("CuffedAt", workspace:GetServerTimeNow())
				hum:MoveTo(oroot.Position)
			end
		elseif a.phase == "cuff" then
			if root then
				-- the officer stands behind the player, facing them
				local flatLook = Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z)
				flatLook = if flatLook.Magnitude > 1e-3 then flatLook.Unit else Vector3.zAxis
				local spot = root.Position - flatLook * 2.6
				if (oroot.Position - spot).Magnitude > 1 then
					hum:MoveTo(spot)
				end
			end
			if now - a.cuffAt >= K.PoseSeconds then
				a.phase = "done"
				officer:SetAttribute("Pose", nil)
				-- every other cop drives off now (lights off); the arresting cruiser waits for its
				-- officer (let go before caught(), which clears the cops' target)
				local PSv = svc("PoliceService")
				if PSv and PSv.holdTarget then
					pcall(PSv.holdTarget, PSv, player, false, a.cop)
				end
				Chase:hold(player, false)
				Chase:caught(player)
				-- the officer walks back to the cruiser and gets in (removed at its door, or after
				-- 5 s), then the cruiser is let go and drives off with the rest
				local cop = a.cop
				task.spawn(function()
					local t0 = os.clock()
					while officer.Parent and os.clock() - t0 < 5 do
						local ch = cop and cop.chassis
						-- (his cruiser hovering beside a small roof: he doesn't walk off the edge to it)
						if not ch or not ch.Parent or cop.air or cop.flying then
							break
						end
						local door = (ch.CFrame * CFrame.new(-4, 0, -1)).Position
						local here = oroot.Position
						if (Vector3.new(door.X, 0, door.Z) - Vector3.new(here.X, 0, here.Z)).Magnitude < 3.5 then
							break
						end
						hum:MoveTo(door)
						task.wait(0.25)
					end
					if officer.Parent then
						officer:Destroy()
					end
					local PS = svc("PoliceService")
					if cop and PS and PS.holdCop then
						pcall(PS.holdCop, PS, cop, false)
					end
				end)
				task.delay(K.ReleaseDelay, function()
					if arrests[player] == a then
						arrests[player] = nil
					end
					if player.Parent then
						player:SetAttribute("Arrest", nil)
						restore(player)
						local VS = svc("VehicleService")
						local car = VS and VS:getCar(player)
						if car then
							car:SetAttribute("LockedUntil", 0)
							-- straight back into the car as the CAUGHT screen ends (2026-10-25, user:
							-- "player should go back in their car instantly after being caught")
							local CSv = svc("CharacterService")
							if CSv and CSv:rideOf(player) == nil then
								pcall(CSv.seat, CSv, player, car, "DriverSeat")
							end
						end
					end
				end)
			end
		end
	end
end

-- HeliService (2026-11-14): the rappelling officer is made and placed with these
ArrestService.makeOfficer = makeOfficer
ArrestService.standOn = standOn

function ArrestService:Init()
	Players.PlayerRemoving:Connect(function(p)
		local a = arrests[p]
		if a then
			cleanup(p, a)
		end
		retryAt[p] = nil
		starting[p] = nil
	end)
	Players.PlayerAdded:Connect(function(p)
		p.CharacterAdded:Connect(function()
			-- died mid-arrest: no cuffs on the new character
			local a = arrests[p]
			if a and a.phase ~= "done" then
				abort(p, a)
			end
			if not arrests[p] then
				restore(p)
			end
		end)
	end)
end

function ArrestService:Start()
	-- the hat's asset loaded once at the start on a live server, so the first officer isn't slower for it (a throwaway body with it)
	if not RunService:IsStudio() then
		task.spawn(function()
			local desc = Instance.new("HumanoidDescription")
			desc.HatAccessory = tostring(HAT_ID)
			local ok, m = pcall(function()
				return Players:CreateHumanoidModelFromDescription(desc, Enum.HumanoidRigType.R15)
			end)
			if ok and m then
				m:Destroy()
			end
		end)
	end
	local acc = 0
	RunService.Heartbeat:Connect(function(dt)
		acc += dt
		if acc >= 0.1 then
			acc = 0
			local ok, err = pcall(step)
			if not ok then
				warn("[ArrestService]", err)
			end
		end
	end)
end

return ArrestService
