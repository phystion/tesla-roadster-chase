-- TALK check (edit mode, nothing in the place): the player's look-back (TalkController.lookBackOffset) on real R15 rigs
-- built in CoreGui: the new neck offset (Motor6D C0 / AnimationConstraint Attachment0) must turn the head toward the
-- person by LookBack.Share of the turn, inside its limits, about the neck (the head stays on the neck), whether the
-- joint's own Transform is still (on foot, idle) or the seated pose's (DriverPose: torso reclined, head levelled).
-- Run:  local HS = game:GetService("HttpService")
--       return loadstring(HS:GetAsync("http://127.0.0.1:58761/%5BUPDATE%20TREES/heist/tools/talk_lookback_check.lua", true))()({ disk = true })
return function(opts)
	opts = opts or {}
	assert(game.Name == "heist.rbxl", "heist only")
	local HS = game:GetService("HttpService")
	local SES = game:GetService("ScriptEditorService")
	local inst = game.StarterPlayer.StarterPlayerScripts.Controllers.TalkController
	local src = if opts.disk
		then (string.gsub(HS:GetAsync("http://127.0.0.1:58761/%5BUPDATE%20TREES/heist/src/StarterPlayer/StarterPlayerScripts/Controllers/TalkController.luau", true), "\r", ""))
		else SES:GetEditorSource(inst)
	local fn = assert(loadstring(src, "=TalkController(lookback check)"))
	setfenv(fn, setmetatable({ script = inst }, { __index = getfenv(0) }))
	local TC = fn()
	local LB = TC.LookBack
	local out = {}
	local fails = 0
	local folder = Instance.new("Folder")
	folder.Name = "TALK_lookback_check"
	folder.Parent = game:GetService("CoreGui")
	local function deg(x)
		return math.deg(x)
	end
	-- yaw / pitch of a direction in a level frame facing `look`
	local function angles(look: Vector3, dir: Vector3)
		local f = Vector3.new(look.X, 0, look.Z).Unit
		local level = CFrame.lookAt(Vector3.zero, f)
		local d = level:VectorToObjectSpace(dir)
		return math.atan2(-d.X, -d.Z), math.atan2(d.Y, math.sqrt(d.X * d.X + d.Z * d.Z))
	end
	local desc = Instance.new("HumanoidDescription")
	for _, rig in { "constraint", "motor" } do
		local m = game:GetService("Players"):CreateHumanoidModelFromDescription(desc, Enum.HumanoidRigType.R15)
		m.Parent = folder
		local head = m:FindFirstChild("Head") :: BasePart
		local root = m:FindFirstChild("HumanoidRootPart") :: BasePart
		local upper = m:FindFirstChild("UpperTorso") :: BasePart
		local neck = head:FindFirstChild("Neck") or upper:FindFirstChild("Neck")
		if rig == "motor" then
			-- the classic rig: a Motor6D from the constraint's attachments
			local c = neck :: AnimationConstraint
			local mo = Instance.new("Motor6D")
			mo.Name = "Neck"
			mo.Part0 = (c.Attachment0 :: Attachment).Parent :: BasePart
			mo.Part1 = (c.Attachment1 :: Attachment).Parent :: BasePart
			mo.C0 = (c.Attachment0 :: Attachment).CFrame
			mo.C1 = (c.Attachment1 :: Attachment).CFrame
			mo.Parent = head
			c:Destroy()
			neck = mo
		end
		local function frames(): (CFrame, CFrame, BasePart)
			if neck:IsA("Motor6D") then
				return neck.C0, neck.C1, neck.Part0 :: BasePart
			end
			local c = neck :: AnimationConstraint
			return (c.Attachment0 :: Attachment).CFrame, (c.Attachment1 :: Attachment).CFrame, (c.Attachment0 :: Attachment).Parent :: BasePart
		end
		for _, case in { { "left 40, up 8", 40, 8 }, { "right 70 (past the limit), down 15", -70, -15 }, { "behind-ish 120", 120, 0 }, { "ahead", 0, 0 } } do
			local base, c1, part0 = frames()
			-- the head where it is now (the joint's Transform still)
			local pivot = part0.CFrame * base
			local headCF = pivot * c1:Inverse()
			local yawT, pitchT = math.rad(case[2]), math.rad(case[3])
			local level = CFrame.lookAt(Vector3.zero, Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z).Unit)
			local dirLocal = Vector3.new(-math.sin(yawT) * math.cos(pitchT), math.sin(pitchT), -math.cos(yawT) * math.cos(pitchT))
			local face = headCF.Position + level:VectorToWorldSpace(dirLocal) * 6
			local new = TC.lookBackOffset(base, part0, root, headCF.Position, face, 1)
			local headNew = part0.CFrame * new * c1:Inverse()
			local y0, p0 = angles(root.CFrame.LookVector, headCF.LookVector)
			local y1, p1 = angles(root.CFrame.LookVector, headNew.LookVector)
			local wantY = math.clamp(yawT, -LB.YawMax, LB.YawMax) * LB.Share
			local wantP = math.clamp(pitchT, -LB.PitchDown, LB.PitchUp) * LB.Share
			local pivotMoved = ((part0.CFrame * new).Position - pivot.Position).Magnitude
			local ok = math.abs((y1 - y0) - wantY) < math.rad(1.5) and math.abs((p1 - p0) - wantP) < math.rad(1.5) and pivotMoved < 1e-3
			if not ok then
				fails += 1
			end
			table.insert(out, string.format("%s %-34s head turned yaw %+.1f pitch %+.1f (want %+.1f %+.1f), neck pivot moved %.4f  %s",
				rig, case[1], deg(y1 - y0), deg(p1 - p0), deg(wantY), deg(wantP), pivotMoved, if ok then "ok" else "FAIL"))
		end
		m:Destroy()
	end
	folder:Destroy()
	table.insert(out, 1, string.format("look-back check: %d failed (limits yaw %.0f, pitch +%.0f / -%.0f, share %.2f)", fails, deg(LB.YawMax), deg(LB.PitchUp), deg(LB.PitchDown), LB.Share))
	return table.concat(out, "\n")
end
