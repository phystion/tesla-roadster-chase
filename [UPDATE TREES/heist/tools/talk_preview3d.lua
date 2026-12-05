-- TALK preview (edit mode): the cast in the real world, posed by their real idles, and the talk camera's real shots.
-- Uses the shared view lock (workspace attribute HeistView = "TALK|<until>"), saves / restores the edit camera, keeps
-- every preview object in workspace.TALK_preview, wraps everything in undo waypoints, and "cleanup" removes it all.
--   preview("lineup")            all 15 people in two rows on the Home lot, idles posed, camera on them
--   preview("shot", { kind = "close" | "medium" | "two" | "player", npc = "rosa" })
--                                that person at their real spot (+ a stand-in player 5 studs in front), idle + a talking
--                                face, the camera = TalkController.planShots' pose for the viewport's aspect
--   preview("cleanup")           everything gone, camera back, lock cleared
local function lockFree(): boolean
	local v = workspace:GetAttribute("HeistView")
	if type(v) == "string" then
		local who, untilT = string.match(v, "^(%w+)|(%d+)$")
		if who and who ~= "TALK" and tonumber(untilT) and (tonumber(untilT) :: number) > os.time() then
			return false
		end
	end
	return true
end

local SCALE = 1
local function rig(model: Model)
	for _, d in model:GetDescendants() do
		if d:IsA("LuaSourceContainer") or d:IsA("BallSocketConstraint") or d:IsA("Sound") then
			d:Destroy()
		end
	end
	for _, d in model:GetDescendants() do
		if d:IsA("AnimationConstraint") then
			local a0, a1 = d.Attachment0, d.Attachment1
			local m = Instance.new("Motor6D")
			m.Name = d.Name
			m.Part0 = a0.Parent :: BasePart
			m.Part1 = a1.Parent :: BasePart
			m.C0 = a0.CFrame
			m.C1 = a1.CFrame
			m.Parent = a1.Parent
			d:Destroy()
		end
	end
	if SCALE ~= 1 then
		model:ScaleTo(SCALE) -- (NpcController does the same: Cast.Npc.Scale)
	end
	local root = model:FindFirstChild("HumanoidRootPart") :: BasePart
	local lowest = math.huge
	for _, n in { "LeftFoot", "RightFoot" } do
		local f = model:FindFirstChild(n) :: BasePart
		lowest = math.min(lowest, f.Position.Y - f.Size.Y / 2)
	end
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = d == root
			d.CanCollide, d.CanQuery, d.CanTouch = false, false, false
		end
	end
	local hum = model:FindFirstChildOfClass("Humanoid") :: Humanoid
	hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	pcall(function()
		hum.EvaluateStateMachine = false
	end)
	return root, root.Position.Y - lowest, hum
end

local function pose(model: Model, hum: Humanoid, animId: number, t: number)
	local animator = hum:FindFirstChildOfClass("Animator") or Instance.new("Animator")
	animator.Parent = hum
	local a = Instance.new("Animation")
	a.AnimationId = "rbxassetid://" .. animId
	local tr = animator:LoadAnimation(a)
	local t0 = os.clock()
	while tr.Length <= 0 and os.clock() - t0 < 4 do
		task.wait(0.05)
	end
	tr:Play(0)
	animator:StepAnimations(t % math.max(tr.Length, 0.1))
	return animator
end

return function(mode: string, opts: any?)
	assert(game.Name == "heist.rbxl", "heist only")
	local o = opts or {}
	local CHS = game:GetService("ChangeHistoryService")
	local Players = game:GetService("Players")
	local cam = workspace.CurrentCamera
	if mode == "cleanup" then
		local f = workspace:FindFirstChild("TALK_preview")
		if f then
			f:Destroy()
		end
		local saved = _G.TalkPreviewCam
		if saved then
			cam.CFrame, cam.Focus, cam.FieldOfView, cam.CameraType = saved.cf, saved.focus, saved.fov, saved.kind
			_G.TalkPreviewCam = nil
		end
		local v = workspace:GetAttribute("HeistView")
		if type(v) == "string" and string.sub(v, 1, 5) == "TALK|" then
			workspace:SetAttribute("HeistView", nil)
		end
		CHS:SetWaypoint("TALK preview removed")
		return "cleaned"
	end
	if not lockFree() then
		return "HELD " .. tostring(workspace:GetAttribute("HeistView"))
	end
	if not workspace:FindFirstChild("TALK_preview") then
		CHS:SetWaypoint("Before TALK preview")
	end
	workspace:SetAttribute("HeistView", "TALK|" .. (os.time() + 150))
	if not _G.TalkPreviewCam then
		_G.TalkPreviewCam = { cf = cam.CFrame, focus = cam.Focus, fov = cam.FieldOfView, kind = cam.CameraType }
	end
	local folder = workspace:FindFirstChild("TALK_preview")
	if folder then
		folder:ClearAllChildren()
	else
		folder = Instance.new("Folder")
		folder.Name = "TALK_preview"
		folder.Parent = workspace
	end
	local ms = game.ReplicatedStorage.Shared.Missions:Clone()
	ms.Parent = game:GetService("ServerStorage")
	local Cast, Config, Places = require(ms.Cast), require(ms.Config), require(ms.Places)
	-- a person as NpcController builds them (Cast.describe, then Cast.dress: tinted layered pieces)
	local function personModel(id: string): Model
		local m = Players:CreateHumanoidModelFromDescription(Cast.describe(id), Enum.HumanoidRigType.R15)
		if Cast.dress then
			Cast.dress(id, m)
		end
		return m
	end
	ms:Destroy()
	SCALE = Cast.Npc.Scale or 1
	cam.CameraType = Enum.CameraType.Scriptable
	if mode == "lineup" then
		local ids = {}
		for id in Cast.People do
			table.insert(ids, id)
		end
		table.sort(ids)
		local base = CFrame.new(-80, 0.6, 520) -- the Home lot (flat, open)
		local rayP = RaycastParams.new()
		rayP.FilterType = Enum.RaycastFilterType.Include
		rayP.FilterDescendantsInstances = { workspace:FindFirstChild("Map") }
		local hit = workspace:Raycast(base.Position + Vector3.new(0, 30, 0), Vector3.new(0, -60, 0), rayP)
		local floorY = if hit then hit.Position.Y else 0.6
		local pending = #ids
		local info = {}
		for i, id in ids do
			task.spawn(function()
				local m = personModel(id)
				local root, stand, hum = rig(m)
				local col, row = (i - 1) % 8, (i - 1) // 8
				local x = (col - 3.5) * 3.2 + (if row == 1 then 1.6 else 0)
				local z = row * 4.2
				root.CFrame = CFrame.new(base.X + x, floorY + stand, base.Z + z) -- (facing -Z: toward the camera)
				m.Name = id
				m.Parent = folder
				local look = Cast.People[id]
				local idle = Cast.Idles[look.idle or "default"] or Cast.Idles.default
				pose(m, hum, idle.main, i * 0.37)
				info[id] = string.format("%s stand %.2f", id, stand)
				pending -= 1
			end)
		end
		local t0 = os.clock()
		while pending > 0 and os.clock() - t0 < 20 do
			task.wait(0.05)
		end
		local center = Vector3.new(base.X, floorY + 2.8, base.Z + 2.1)
		cam.FieldOfView = 40
		cam.CFrame = CFrame.lookAt(center + Vector3.new(0, 4, -42), center)
		cam.Focus = CFrame.new(center)
		local lines = {}
		for _, id in ids do
			table.insert(lines, info[id] or (id .. " ?"))
		end
		return "lineup " .. (#ids - pending) .. "/" .. #ids .. " floor " .. string.format("%.2f", floorY) .. "\n" .. table.concat(lines, ", ")
	elseif mode == "shot" then
		local npc = o.npc or "rosa"
		local person = Config.People[npc]
		local spot = Places.Spots[person.spot].cf
		local m = personModel(npc)
		local root, stand, hum = rig(m)
		local look = spot.LookVector
		local yaw = math.atan2(-look.X, -look.Z)
		root.CFrame = CFrame.new(spot.Position + Vector3.new(0, stand, 0)) * CFrame.Angles(0, yaw, 0)
		m.Name = npc
		m.Parent = folder
		local idle = Cast.Idles[Cast.People[npc].idle or "default"] or Cast.Idles.default
		pose(m, hum, idle.main, 1.3)
		-- a talking face: a soft smile, the mouth half open, eyes on the player
		local fc = (m:FindFirstChild("Head") :: BasePart):FindFirstChildOfClass("FaceControls")
		if fc then
			fc.LeftLipCornerPuller, fc.RightLipCornerPuller = 0.35, 0.35
			fc.JawDrop = o.jaw or 0.45
		end
		-- a stand-in player 5 studs in front (Kenji's look, so the over-the-shoulder shots have a shoulder)
		local pm = personModel(o.player or "kenji")
		local proot, pstand, phum = rig(pm)
		local ppos = spot.Position + look * 5
		proot.CFrame = CFrame.lookAt(ppos + Vector3.new(0, pstand, 0), spot.Position + Vector3.new(0, pstand, 0))
		pm.Name = "StandInPlayer"
		pm.Parent = folder
		pose(pm, phum, Cast.Idles.default.main, 0.6)
		-- the talk camera's own maths (a clone of the real TalkController)
		local tc = game.StarterPlayer.StarterPlayerScripts.Controllers.TalkController:Clone()
		tc.Parent = game:GetService("ServerStorage")
		local TC = require(tc)
		tc:Destroy()
		local vp = cam.ViewportSize
		local head = m:FindFirstChild("Head") :: BasePart
		local plan = TC.planShots(spot, { npc = npc, dist = 5, aspect = vp.X / vp.Y, faceUp = head.Position.Y - spot.Position.Y, top = o.top or 0.72 })
		local s = plan.shots[o.kind or "close"]
		cam.FieldOfView = s.fov
		cam.CFrame = s.cf
		cam.Focus = CFrame.new(s.aim)
		-- the talk's key light, as TalkController places it (a SpotLight just above the lens, on the subject)
		local eye = s.cf.Position
		local lp = Instance.new("Part")
		lp.Name = "HeistTalkLight"
		lp.Anchored = true
		lp.CanCollide, lp.CanQuery, lp.CanTouch = false, false, false
		lp.Transparency = 1
		lp.Size = Vector3.new(0.2, 0.2, 0.2)
		lp.CFrame = CFrame.lookAt(eye + (s.aim - eye) * 0.15 + Vector3.new(0, 0.9, 0), s.aim)
		local sp = Instance.new("SpotLight")
		sp.Face = Enum.NormalId.Front
		sp.Angle = TC.Timing.LightAngle
		sp.Range = TC.Timing.LightRange
		sp.Color = Color3.fromRGB(255, 242, 228)
		sp.Shadows = false
		sp.Brightness = TC.Timing.Light
		sp.Parent = lp
		lp.Parent = folder
		return string.format("%s at %s: side %+d, keep %.2f, fov %d, face on screen (%.2f, %.2f), lens %.1f studs from it; stand %.2f, head %.2f over the floor", o.kind or "close", person.spot, plan.side, s.keep, s.fov, s.faceX, s.faceY, s.depth, stand, head.Position.Y - spot.Position.Y)
	elseif mode == "car" then
		-- a talk from the car: the person at their spot, a Roadster pulled up `dist` in front of them (its driver's side to
		-- them), the stand-in player seated in it the way the game seats a driver (Shared.DriverPose: the seat of the pants
		-- on the cushion, reclined, the joints' driving pose), the glass in its see-through talk look
		-- (Visuals.setInteriorView), the camera on the talk's `kind` shot ("player" = over the person's shoulder on you,
		-- "two" = over your shoulder on them) from TalkController.planShots with the car as the lens's wall
		local npc = o.npc or "rosa"
		local person = Config.People[npc]
		local spot = Places.Spots[person.spot].cf
		local m = personModel(npc)
		local root, stand, hum = rig(m)
		local look = Vector3.new(spot.LookVector.X, 0, spot.LookVector.Z).Unit
		local dist = o.dist or 9
		local carPos = spot.Position + look * dist
		local fwd = -look:Cross(Vector3.yAxis) -- (the car's left, the driver's side, faces the person)
		local ground = CFrame.lookAt(carPos, carPos + fwd)
		-- the person turned to the driver's head (as setTalking turns them)
		local DP = require(game.ReplicatedStorage.Shared.DriverPose)
		local headGuess = ground * Vector3.new(DP.HIP.X, 3.2, DP.HIP.Z)
		local toward = Vector3.new(headGuess.X - spot.X, 0, headGuess.Z - spot.Z).Unit
		root.CFrame = CFrame.new(spot.Position + Vector3.new(0, stand, 0)) * CFrame.Angles(0, math.atan2(-toward.X, -toward.Z), 0)
		m.Name = npc
		m.Parent = folder
		pose(m, hum, (Cast.Idles[Cast.People[npc].idle or "default"] or Cast.Idles.default).main, 1.3)
		-- the car (the game's own Visuals build)
		local Visuals = require(game.ReplicatedStorage.Shared.Visuals)
		local GameConfig = require(game.ReplicatedStorage.Shared.Config)
		local okV, car = pcall(Visuals.createRoadster, nil, nil, GameConfig)
		if not okV or not car then
			return "car build failed: " .. tostring(car)
		end
		car.Name = "PreviewRoadster"
		local croot = car.PrimaryPart :: BasePart
		croot.Anchored = true
		for _, d in car:GetDescendants() do
			if d:IsA("BasePart") and string.sub(d.Name, 1, 6) == "Driver" then
				d:Destroy() -- (the player's own character sits in the seat, as CarVisualController does)
			end
		end
		car:PivotTo(ground)
		car.Parent = folder
		pcall(Visuals.setInteriorView, car, true)
		-- the stand-in player in the driver's seat, posed like the game does it
		local pm = personModel(o.player or "kenji")
		local proot, _, phum = rig(pm)
		pm.Parent = folder
		local mesure = DP.measure(pm)
		local k = DP.fitScale(mesure)
		if k < 1 then
			pm:ScaleTo(pm:GetScale() * k)
		end
		proot.CFrame = ground * DP.rootIn(mesure, k)
		DP.applyJoints(DP.joints(pm, DP.RECLINE))
		pm.Name = "StandInDriver"
		-- the talk camera (a clone of the real TalkController), the car as the lens's wall
		local tc = game.StarterPlayer.StarterPlayerScripts.Controllers.TalkController:Clone()
		tc.Parent = game:GetService("ServerStorage")
		local TC = require(tc)
		tc:Destroy()
		local vp = cam.ViewportSize
		local head = m:FindFirstChild("Head") :: BasePart
		local phead = pm:FindFirstChild("Head") :: BasePart
		task.wait(0.1)
		local plan = TC.planShots(spot, { npc = npc, car = true, dist = dist, aspect = vp.X / vp.Y, faceUp = head.Position.Y - spot.Position.Y, top = o.top or 0.72, carModel = car })
		local s = plan.shots[o.kind or "player"]
		cam.FieldOfView = s.fov
		cam.CFrame = s.cf
		cam.Focus = CFrame.new(s.aim)
		return string.format("car talk at %s, %s shot: keep %.2f, fov %d; driver head %.2f over the ground (planShots assumes 3.2), fit scale %.2f; person face %.2f up",
			person.spot, o.kind or "player", s.keep, s.fov, phead.Position.Y - carPos.Y, k, head.Position.Y - spot.Position.Y)
	end
	return "unknown mode"
end
