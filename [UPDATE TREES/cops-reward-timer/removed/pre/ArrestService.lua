--!strict
--[[
	ArrestService: the AI police catch you (2026-10-20, user: "Cops should be able to pull player
	out of car, stop them, and if caught depending on difficulty the player will lose money").
	2026-11-05 (user: "the pull out animation when arrested only makes sense when the player has been arrested. To keep it more clear, make it so
	the only way someone gets arrested is when the cuff bar fills up -> not by getting pulled out by police", "a lot of times too the bar is about
	to get filled up but then stops right at end"): the cuff bar filling up (ChaseService's pull-over: stopped, flipped or boxed in next to a cop,
	on foot near one, or in the air on 4 and 5 stars) IS the arrest. ChaseService calls ArrestService:begin(player) once it is full, and from then on
	it always ends in the cuffs; nothing calls it off:
	  1. the car stops dead where it is, upright, locked; in the air (4 and 5 stars' PullOver.AirFill) it is brought down onto the ground under it
	     first (DROP_SECONDS: only the cars fly). Someone on foot can't move. The cops round the scene wait (Chase.HoldNear), the rest keep coming.
	  2. an officer (a plain R15 body in a navy uniform and peaked cap, tag AIOfficer; ArrestPoseController animates his run; no animation assets)
	     gets out beside the car, on the ground at its level, RUN_FROM studs from the driver's door on the side of the nearest cop, and runs to the door
	     at the difficulty's PullOver.OfficerSpeed (2026-11-04, user: "for police it needs to have a set speed it can run at"). Not there after RUN_MAX s
	     (something in the way): he steps up to it. No officer could be made: straight to the cuffs.
	  3. at the door (Chase.DoorSeconds) it opens and he reaches in (model attribute Pose), then hauls the driver out over the sill onto the road in
	     front of him (PullSeconds; the car stays locked); hands up, then behind the back (attributes Cuffed / CuffedAt: ArrestPoseController), cuffed
	     (PoseSeconds). Someone on foot is cuffed where they stand.
	  4. ChaseService:caught settles the chase (earned - fine, never below $0, Busted event: the CAUGHT screen). After Chase.ReleaseDelay the cuffs
	     come off and the player is put straight back in the driver's seat; the officer walks back to the cruiser and every chase cop drives off
	     (PoliceService.release).
	Until 2026-11-05 a full bar only sent an officer, who could be driven away from (Chase.AbortSpeed), outrun, gave up after Chase.OfficerMaxRun s or
	off the player's level or under them in the air, and the bar (half pull-over, half officer) sat near full or vanished. Player attribute Arrest = 1
	from the first moment to the release (the HUD shows the bar full). A reset or death mid-arrest finishes it at once (no escaping by respawning);
	leaving the game mid-chase costs the fine (ChaseService).
	Safe zones (Shared/SafeZone): with SafeZone.Config.StopsPolice (off since 2026-11-01) begin refuses there.
	API: ArrestService:begin(player) ; ArrestService:isArresting(player) -> boolean ; ArrestService:airGap(pos) -> number
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ChaseConfig = require(Shared:WaitForChild("ChaseConfig"))
local SafeZone = require(Shared:WaitForChild("SafeZone"))
local DriveConfig = require(Shared:WaitForChild("DriveConfig"))

local K = ChaseConfig.Chase
local ArrestService = {}

local DROP_SECONDS = 0.5 -- a car caught in the air comes down onto the ground under it in this long (only the cars fly)
local RUN_FROM = 8 -- the officer gets out this far from the driver's door (or the player on foot)
local RUN_MAX = 2.5 -- s: not at the door by then (something in the way), he steps up to it

type Arrest = {
	cop: any?,
	officer: Model?,
	hum: Humanoid?,
	phase: string, -- "stop" | "run" | "door" | "pull" | "cuff" | "done"
	started: number,
	cuffAt: number,
	moveAt: number,
	d: any,
	runAt: number?,
	heldChassis: BasePart?,
	heldRoot: BasePart?,
	door: CFrame?,
	doorAt: number?,
	pullAt: number?,
}

local arrests: { [Player]: Arrest } = {}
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

local function groundParams(): RaycastParams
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
	return p
end

-- What a body can stand on from `up` over pos to `down` under it. -> the point, or nil.
local function standOn(pos: Vector3, up: number, down: number): Vector3?
	local hit = workspace:Raycast(pos + Vector3.new(0, up, 0), Vector3.new(0, -(up + down), 0), groundParams())
	return if hit then hit.Position else nil
end

-- A police officer: a plain R15 body in a navy uniform with a peaked cap.
-- (chaseOf: the arrested player's UserId, model attribute ChaseOf: only they, or a passenger in their
-- car, see the officer; Shared/CopView, 2026-10-29)
local function makeOfficer(at: CFrame, speed: number, chaseOf: number): (Model?, Humanoid?)
	local navy = Color3.fromRGB(table.unpack(K.OfficerColor))
	local desc = Instance.new("HumanoidDescription")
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
	if head then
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

-- What the arrest holds still.
local function letGo(a: Arrest)
	if a.heldChassis and a.heldChassis.Parent then
		a.heldChassis.Anchored = false
	end
	a.heldChassis = nil
	if a.heldRoot and a.heldRoot.Parent then
		a.heldRoot.Anchored = false
	end
	a.heldRoot = nil
end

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

-- Nobody walks off once the bar is full.
local function freeze(player: Player)
	local ph = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if ph then
		ph.WalkSpeed = 0
		ph.JumpPower = 0
		ph.JumpHeight = 0
	end
end

local function toCuffs(player: Player, a: Arrest, now: number)
	if a.officer then
		a.officer:SetAttribute("Pose", "hold")
	end
	a.phase = "cuff"
	a.cuffAt = now
	freeze(player)
	player:SetAttribute("Arrest", 1)
	player:SetAttribute("Cuffed", -1)
	player:SetAttribute("CuffedAt", workspace:GetServerTimeNow())
	local oroot = a.officer and a.officer:FindFirstChild("HumanoidRootPart") :: BasePart?
	if a.hum and oroot then
		a.hum:MoveTo(oroot.Position)
	end
end

function ArrestService:isArresting(player: Player): boolean
	return arrests[player] ~= nil
end

-- How much air is under this point (cars and people don't count as ground).
function ArrestService:airGap(pos: Vector3): number
	local hit = workspace:Raycast(pos, Vector3.new(0, -300, 0), groundParams())
	return if hit then pos.Y - hit.Position.Y else math.huge
end

-- Where the officer gets out: on the ground at the target's level, RUN_FROM studs from it toward `from` (the nearest cop), else behind the car; nowhere
-- to stand there: at the target itself.
local function officerStart(target: Vector3, from: Vector3?, back: Vector3): Vector3
	local dir = back
	if from then
		local d = Vector3.new(from.X - target.X, 0, from.Z - target.Z)
		if d.Magnitude > 1 then
			dir = d.Unit
		end
	end
	for _, r in { RUN_FROM, RUN_FROM * 0.6, 3 } do
		local p = target + dir * r
		local hit = standOn(Vector3.new(p.X, target.Y, p.Z), 6, K.ArrestLevel)
		if hit then
			return hit + Vector3.new(0, 3, 0)
		end
	end
	return target
end

function ArrestService:begin(player: Player)
	if arrests[player] then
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
		return -- (only while the safe zones stop the police: ChaseService doesn't fill the bar in one then)
	end
	local now = os.clock()
	-- from here it is an arrest, locked in before anything yields (ChaseService asks again every tick while the bar is full)
	local a: Arrest = { phase = "stop", started = now, cuffAt = 0, moveAt = 0, d = d }
	arrests[player] = a
	Chase:hold(player, true)
	player:SetAttribute("Arrest", 1)
	freeze(player)
	-- the car stops dead where it is, upright, locked; in the air it comes down onto the ground under it
	local car, seat = CS:rideOf(player)
	local ch = if car and seat == "DriverSeat" then car.PrimaryPart else nil
	local look = Vector3.new(0, 0, -1)
	if car and ch then
		ch.AssemblyLinearVelocity = Vector3.zero
		ch.AssemblyAngularVelocity = Vector3.zero
		ch.Anchored = true
		a.heldChassis = ch
		car:SetAttribute("LockedUntil", workspace:GetServerTimeNow() + 30)
		local lv = ch.CFrame.LookVector
		if Vector3.new(lv.X, 0, lv.Z).Magnitude > 1e-3 then
			look = Vector3.new(lv.X, 0, lv.Z).Unit
		end
		local pos = ch.Position
		local gap = self:airGap(pos)
		local y = pos.Y
		if gap > K.ArrestAirGap and gap < math.huge then
			y = pos.Y - gap + DriveConfig.RideHeight
		end
		local from = ch.CFrame
		local to = CFrame.lookAt(Vector3.new(pos.X, y, pos.Z), Vector3.new(pos.X, y, pos.Z) + look)
		task.spawn(function()
			local t0 = os.clock()
			while a.heldChassis == ch and ch.Parent do
				local k = math.clamp((os.clock() - t0) / DROP_SECONDS, 0, 1)
				ch.CFrame = from:Lerp(to, k * k * (3 - 2 * k))
				if k >= 1 then
					break
				end
				RunService.Heartbeat:Wait()
			end
		end)
	end
	-- the officer: from the side of the nearest cop of theirs, which waits there with its lights on
	local cop = PS.nearestCop and PS:nearestCop(body.Position, 200, player) or nil
	if cop then
		PS:holdCop(cop, true)
		a.cop = cop
	end
	task.spawn(function()
		if ch then
			task.wait(DROP_SECONDS) -- (the door is where the car ends up)
		end
		if arrests[player] ~= a or not player.Parent then
			return
		end
		local carNow, seatNow = CS:rideOf(player)
		local root = CS:root(player)
		local target: Vector3? = nil
		if carNow and seatNow == "DriverSeat" then
			target = CS:doorPoint(carNow).Position
		elseif root then
			target = root.Position
		end
		if not target then
			toCuffs(player, a, os.clock())
			return
		end
		local tgt = target :: Vector3
		local spot = officerStart(tgt, if cop and cop.chassis then cop.chassis.Position else nil, -look)
		local made, officer, hum = pcall(makeOfficer, CFrame.lookAt(spot, Vector3.new(tgt.X, spot.Y, tgt.Z)), d.PullOver.OfficerSpeed, player.UserId)
		if not made then
			warn("[ArrestService] officer:", officer)
			officer, hum = nil, nil
		end
		if arrests[player] ~= a or not player.Parent then
			if officer then
				officer:Destroy() -- (they left meanwhile)
			end
			return
		end
		if officer and hum then
			a.officer, a.hum = officer, hum
			a.phase = "run"
			a.runAt = os.clock()
		else
			-- no officer: pulled out and cuffed all the same
			if carNow and seatNow == "DriverSeat" then
				a.phase = "door"
				a.doorAt = os.clock() - K.DoorSeconds
				a.door = CS:doorPoint(carNow)
			else
				toCuffs(player, a, os.clock())
			end
		end
	end)
end

-- At the door he stands facing the car.
local function faceCar(a: Arrest, hum: Humanoid?, oroot: BasePart?)
	if a.heldChassis and hum and oroot then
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

local function finish(player: Player, a: Arrest)
	local Chase = svc("ChaseService")
	a.phase = "done"
	if a.officer then
		a.officer:SetAttribute("Pose", nil)
	end
	-- every other cop drives off now (lights off); the arresting cruiser waits for its officer (let go before caught(), which clears the cops'
	-- target)
	local PSv = svc("PoliceService")
	if PSv and PSv.holdTarget then
		pcall(PSv.holdTarget, PSv, player, false, a.cop)
	end
	if Chase then
		Chase:hold(player, false)
		Chase:caught(player)
	end
	-- the officer walks back to the cruiser and gets in (removed at its door, or after 5 s), then the cruiser is let go and drives off with the rest
	local cop, officer, hum = a.cop, a.officer, a.hum
	task.spawn(function()
		local t0 = os.clock()
		local oroot = officer and officer:FindFirstChild("HumanoidRootPart") :: BasePart?
		while officer and officer.Parent and hum and oroot and os.clock() - t0 < 5 do
			local chs = cop and cop.chassis
			-- (his cruiser hovering beside a small roof: he doesn't walk off the edge to it)
			if not chs or not chs.Parent or cop.air or cop.flying then
				break
			end
			local door = (chs.CFrame * CFrame.new(-4, 0, -1)).Position
			local here = oroot.Position
			if (Vector3.new(door.X, 0, door.Z) - Vector3.new(here.X, 0, here.Z)).Magnitude < 3.5 then
				break
			end
			hum.AutoRotate = true
			hum:MoveTo(door)
			task.wait(0.25)
		end
		if officer and officer.Parent then
			officer:Destroy()
		end
		local PS = svc("PoliceService")
		if cop and PS and PS.holdCop then
			pcall(PS.holdCop, PS, cop, false)
		end
	end)
	task.delay(K.ReleaseDelay, function()
		letGo(a)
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
				-- straight back into the car as the CAUGHT screen ends (2026-10-25, user: "player should go back in their car instantly after being
				-- caught")
				local CSv = svc("CharacterService")
				if CSv and CSv:rideOf(player) == nil then
					pcall(CSv.seat, CSv, player, car, "DriverSeat")
				end
			end
		end
	end)
end

local function stepOne(player: Player, a: Arrest, now: number)
	local CS = svc("CharacterService")
	local Police = svc("PoliceService")
	if not CS then
		return
	end
	local officer, hum = a.officer, a.hum
	local oroot = officer and officer:FindFirstChild("HumanoidRootPart") :: BasePart?
	if officer and (not officer.Parent or not hum or hum.Health <= 0 or not oroot) then
		-- (his body went: the arrest goes on without him)
		a.officer, a.hum, officer, hum, oroot = nil, nil, nil, nil, nil
	end
	local car, seat = CS:rideOf(player)
	local root = CS:root(player)
	local here = CS:bodyOf(player)
	-- the cops around the scene wait (lights and sirens stay on), the rest keep coming
	if here and Police and Police.holdAround then
		Police:holdAround(player, a.cop, here.Position)
	end
	if a.phase == "stop" then
		return -- (the car coming down, the officer being made)
	elseif a.phase == "run" then
		if not officer or not hum or not oroot then
			if car and seat == "DriverSeat" then
				a.phase, a.doorAt, a.door = "door", now - K.DoorSeconds, CS:doorPoint(car)
			else
				toCuffs(player, a, now)
			end
			return
		end
		local inCar = car ~= nil and seat == "DriverSeat"
		local target: Vector3
		if inCar then
			target = CS:doorPoint(car).Position
		elseif root then
			target = root.Position
		else
			return
		end
		local dist = (Vector3.new(target.X, 0, target.Z) - Vector3.new(oroot.Position.X, 0, oroot.Position.Z)).Magnitude
		if now >= a.moveAt then
			a.moveAt = now + 0.2
			hum:MoveTo(target)
		end
		-- not there yet after RUN_MAX s (a fence, a kerb, a car in the way): he steps up to it
		if dist > (if inCar then 5 else 4) and now - (a.runAt or now) > RUN_MAX then
			officer:PivotTo(if inCar and car then CS:doorPoint(car) else CFrame.lookAt(target + Vector3.new(0, 0, 3), target))
			oroot.AssemblyLinearVelocity = Vector3.zero
			dist = 0
		end
		if dist <= (if inCar then 5 else 4) then
			if inCar and car and car.PrimaryPart then
				-- the door opens, he reaches in
				CS:openDriverDoor(car, K.DoorSeconds + K.PullSeconds + 0.5)
				a.door = CS:doorPoint(car)
				local chp = car.PrimaryPart
				local door = a.door :: CFrame
				local out = Vector3.new(door.Position.X - chp.Position.X, 0, door.Position.Z - chp.Position.Z)
				out = if out.Magnitude > 1e-3 then out.Unit else Vector3.xAxis
				-- he stays where he got to, unless that's where the driver is about to land
				local gap = Vector3.new(oroot.Position.X - door.Position.X, 0, oroot.Position.Z - door.Position.Z).Magnitude
				hum:MoveTo(if gap < 2.2 then door.Position + out * 2.4 else oroot.Position)
				officer:SetAttribute("Pose", "reach")
				a.phase = "door"
				a.doorAt = now
			else
				toCuffs(player, a, now)
			end
		end
	elseif a.phase == "door" then
		faceCar(a, hum, oroot)
		if now - (a.doorAt or now) >= K.DoorSeconds then
			-- he hauls them out: off the seat, over the sill, onto the road in front of him
			if officer then
				officer:SetAttribute("Pose", "pull")
			end
			local r = CS:root(player)
			if r then
				r.Anchored = true
				a.heldRoot = r
			end
			if CS:rideOf(player) ~= nil then
				CS:unseat(player, nil, true)
			end
			a.phase = "pull"
			a.pullAt = now
			local from = r and r.CFrame
			local to = a.door or (car and CS:doorPoint(car))
			if r and from and to then
				local dest = to :: CFrame
				task.spawn(function()
					local t0 = os.clock()
					while a.heldRoot == r and r.Parent do
						local k = math.clamp((os.clock() - t0) / K.PullSeconds, 0, 1)
						local e = k * k * (3 - 2 * k)
						r.CFrame = from:Lerp(dest, e) + Vector3.new(0, math.sin(k * math.pi) * 1.1, 0)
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
		if now - (a.pullAt or now) >= K.PullSeconds then
			if a.heldRoot and a.heldRoot.Parent then
				a.heldRoot.Anchored = false
			end
			a.heldRoot = nil
			if hum then
				hum.AutoRotate = true
			end
			if root then
				root.AssemblyLinearVelocity = Vector3.zero
			end
			toCuffs(player, a, now)
		end
	elseif a.phase == "cuff" then
		if root and hum and oroot then
			-- the officer stands behind the player, facing them
			local flatLook = Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z)
			flatLook = if flatLook.Magnitude > 1e-3 then flatLook.Unit else Vector3.zAxis
			local spot = root.Position - flatLook * 2.6
			if (oroot.Position - spot).Magnitude > 1 then
				hum:MoveTo(spot)
			end
		end
		if now - a.cuffAt >= K.PoseSeconds then
			finish(player, a)
		end
	end
end

local function step()
	local now = os.clock()
	for player, a in arrests do
		if a.phase == "done" then
			continue
		end
		if not player.Parent then
			cleanup(player, a)
			continue
		end
		-- (one player's arrest can't stop the others')
		local ok, err = pcall(stepOne, player, a, now)
		if not ok then
			warn("[ArrestService]", err)
			-- whatever went wrong, it still ends in the cuffs, never in a chase that can't end (a few seconds on, straight to them)
			if now - a.started > K.DoorSeconds + K.PullSeconds + K.PoseSeconds + RUN_MAX + 6 and a.phase ~= "cuff" then
				pcall(toCuffs, player, a, now)
			end
		end
	end
end

function ArrestService:Init()
	Players.PlayerRemoving:Connect(function(p)
		local a = arrests[p]
		if a then
			local PS = svc("PoliceService")
			if PS and PS.holdTarget then
				pcall(PS.holdTarget, PS, p, false) -- (the cops round the scene, not only the arresting one)
			end
			cleanup(p, a)
		end
	end)
	Players.PlayerAdded:Connect(function(p)
		p.CharacterAdded:Connect(function()
			-- died or reset mid-arrest: it is finished at once (no escaping the bar by respawning); the CAUGHT screen and the release follow as usual
			local a = arrests[p]
			if a and a.phase ~= "done" then
				letGo(a)
				if a.phase ~= "cuff" then
					pcall(toCuffs, p, a, os.clock())
				end
				a.cuffAt = -math.huge
			end
			if not arrests[p] then
				restore(p)
			end
		end)
	end)
end

function ArrestService:Start()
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
