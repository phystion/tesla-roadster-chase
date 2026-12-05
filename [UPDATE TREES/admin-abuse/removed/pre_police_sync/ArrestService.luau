--!strict
--[[
	ArrestService: the AI police catch you (2026-10-20, user: "Cops should be able to pull player
	out of car, stop them, and if caught depending on difficulty the player will lose money").
	ChaseService calls ArrestService:begin(player) once the pull-over condition holds (car
	stopped / boxed in / flipped next to a cop, or the player on foot near one). Then:
	  1. the nearest AI police car on the player's level stops (PoliceService:holdCop) and an officer gets out
	     (an R15 character built from a plain HumanoidDescription, navy uniform + cap, tag
	     AIOfficer; ArrestPoseController animates its run; no animation assets)
	  2. the officer runs to the player's driver door (or straight at a player on foot) at
	     the difficulty's PullOver.OfficerSpeed, sprinting if that wouldn't make it by Reach. Nobody is arrested
	     from another level or (NORMAL, HARD) in the air (Chase.ArrestLevel, ArrestAirGap): an officer stays
	     on the ground and gives up. Driving off (faster than Chase.AbortSpeed
	     with the officer still out of reach) or getting AbortDistance away cancels it: the
	     chase carries on. A police car shoving the car is not driving off: for Chase.BumpGrace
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
	API: ArrestService:begin(player) ; ArrestService:isArresting(player) -> boolean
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
}

local arrests: { [Player]: Arrest } = {}
local retryAt: { [Player]: number } = {}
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

local function groundAt(pos: Vector3): Vector3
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
	local hit = workspace:Raycast(pos + Vector3.new(0, 8, 0), Vector3.new(0, -40, 0), p)
	return if hit then hit.Position else pos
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

-- What the door and pull phases hold still.
local function letGo(a: any)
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

local function abort(player: Player, a: Arrest)
	local PS = svc("PoliceService")
	if PS and PS.holdTarget then
		pcall(PS.holdTarget, PS, player, false)
	end
	cleanup(player, a)
	retryAt[player] = os.clock() + 3
	local Chase = svc("ChaseService")
	if Chase then
		Chase:hold(player, false)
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

function ArrestService:isArresting(player: Player): boolean
	return arrests[player] ~= nil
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

function ArrestService:begin(player: Player)
	if arrests[player] or os.clock() < (retryAt[player] or 0) then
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
	local car = CS:rideOf(player)
	local cch = car and car.PrimaryPart
	-- (PullOver.AbortSpeed: a difficulty's own drive-off speed, HARD's weak-car arrest; 2026-10-29)
	if cch and cch.AssemblyLinearVelocity.Magnitude > (d.PullOver.AbortSpeed or K.AbortSpeed) - 2 then
		return
	end
	if not d.PullOver.InAir and self:airGap(body.Position) > K.ArrestAirGap then
		return -- in the air: nobody is pulled out of the sky
	end
	-- an officer only ever comes from a police car on the player's level (their own cops: Shared/CopView); none: no arrest
	local cop = PS.nearestCop and PS:nearestCop(body.Position, 80, player, K.ArrestLevel) or nil
	if not cop then
		return
	end
	PS:holdCop(cop, true)
	local ccf = cop.chassis.CFrame
	local door = groundAt((ccf * CFrame.new(-5, 0, -1)).Position) + Vector3.new(0, 3, 0)
	local from = CFrame.lookAt(door, Vector3.new(body.Position.X, door.Y, body.Position.Z))
	-- the officer runs faster as the chase goes on (Difficulty.Ramp; ChaseService:ramp)
	local speed = d.PullOver.OfficerSpeed * (1 + (if Chase.ramp then Chase:ramp(player) else 0))
	local officer, hum = makeOfficer(from, speed, player.UserId)
	if not officer then
		PS:holdCop(cop, false)
		retryAt[player] = os.clock() + 1 -- (ChaseService asks again every tick while the bar is full)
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
	;(a :: any).speed = speed
	arrests[player] = a
	Chase:hold(player, true)
	-- the other cops stop around the scene (lights and sirens stay on) until the player is caught
	if PS.holdTarget then
		pcall(PS.holdTarget, PS, player, true, cop)
	end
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
		if a.phase == "run" then
			local here = CS:bodyOf(player)
			if here and SafeZone.stopsPolice(here.Position) and not (Chase.isFirstChase and Chase:isFirstChase(player)) then
				abort(player, a) -- made it into a safe zone that stops the police before the officer got there
				continue
			end
			local target: Vector3
			local rolling = false
			if car and seat == "DriverSeat" then
				target = CS:doorPoint(car).Position
				local ch = car.PrimaryPart
				rolling = ch ~= nil and ch.AssemblyLinearVelocity.Magnitude > (a.d.PullOver.AbortSpeed or K.AbortSpeed)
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
			if dist > K.AbortDistance then
				abort(player, a)
				continue
			end
			local P = a.d.PullOver
			-- up in the air, or on another level than the officer (a bridge, a roof): he can't get to them
			local body = here or root
			if not P.InAir and body and ArrestService:airGap(body.Position) > K.ArrestAirGap then
				abort(player, a)
				continue
			end
			local dy = math.abs(target.Y - oroot.Position.Y)
			local sameLevel = P.InAir or dy <= K.ArrestLevel
			if sameLevel then
				a.offLevelAt = nil
			else
				a.offLevelAt = a.offLevelAt or now
				if now - a.offLevelAt >= K.ArrestLevelGrace then
					abort(player, a)
					continue
				end
			end
			-- the bar: how far the officer has come, or, at a driver's door, how long until he steps up to it
			-- (Reach), whichever is further, so it is full as the cuffs go on (2026-10-29, user: "the arrest
			-- doesnt align with the slow bar fill": it read the distance only, then he stepped up at Reach).
			-- Someone on foot is never stepped up to on a timer (user: "the normal mode is too hard for
			-- player on ground"): only an officer stuck for 2 s does that, so they can run for it.
			local reach = a.d.PullOver.Reach or K.OfficerReach
			local timed = car ~= nil and seat == "DriverSeat"
			local byTime = if timed then (now - a.started) / reach else 0
			player:SetAttribute("Arrest", math.floor(math.clamp(math.max(1 - (dist - 4) / (a.startDist - 4), byTime), 0, 0.95) * 20) / 20)
			if now >= a.moveAt then
				a.moveAt = now + 0.2
				hum:MoveTo(target)
			end
			-- at a door he sprints as fast as it takes to be there by Reach, so the bar fills as he arrives
			if timed then
				hum.WalkSpeed = math.clamp(dist / math.max(0.4, reach - (now - a.started)), a.speed, K.OfficerSprint)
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
			local carSpeed = if car and car.PrimaryPart then car.PrimaryPart.AssemblyLinearVelocity.Magnitude else 0
			if dist <= (if car then 5 else 4) and sameLevel and carSpeed <= K.DoorSlow then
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
						if not ch or not ch.Parent then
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

function ArrestService:Init()
	Players.PlayerRemoving:Connect(function(p)
		local a = arrests[p]
		if a then
			cleanup(p, a)
		end
		retryAt[p] = nil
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
