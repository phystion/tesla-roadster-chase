--!strict
--[[
	BankHeistController: the bank job on this client (2026-11-20, user: "bank also needs a system where players have to go
	through a lazer obvstical course, take a diamond , escape the building and escape police for x amount of time"). The
	course, the numbers and the beams' motion are Shared/BankHeist's; the rules are in its header and BankHeistService's.

	Drawn here, for this player only (nothing of it is in the place or replicated):
	  * the beams of the laser hall (thin Neon rods, moved on the shared server clock, so every client shows the same ones),
	    on while the job is ready for me: not on its cooldown, not carrying the diamond, not in the getaway;
	  * the diamond over its podium in the vault (eight CornerWedgeParts: a cut stone, turning), there while the beams are on;
	    while the job is on its cooldown the time left stands over the podium instead (m:ss, the only text);
	  * a red lamp pulsing in the hall while I carry the diamond.
	Judged here: my own body against the beams (BankHeist.touched) -> a white flash and back to the lobby door; standing at the
	diamond -> remote BankDiamond (the server decides). Nothing runs further than BankHeist.Near from the bank.
	The getaway after it is the chase quest `bankjob` (MissionController / UI/MissionChaseBar draw it).
	API (tests): BankHeistController.debug() -> { ready, holding, beams, shown }.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Net"))
local BankHeist = require(Shared:WaitForChild("BankHeist"))

local player = Players.LocalPlayer
local BankHeistController = {}

local origin: CFrame? = nil
local fx: Folder? = nil
local rods: { { part: BasePart, on: boolean } } = {}
local gemParts: { BasePart } = {}
local gemOffsets: { CFrame } = {}
local gemLight: PointLight? = nil
local clockGui: BillboardGui? = nil
local clockText: TextLabel? = nil
local alarm: PointLight? = nil
local shown = false
local gemShown = false
local safeUntil = 0
local flashUntil = 0
local flashing = false
local askedAt = 0
local lastClock = ""
local state = { ready = false, holding = false, beams = 0 }

local function rod(parent: Instance): BasePart
	local p = Instance.new("Part")
	p.Name = "Beam"
	p.Shape = Enum.PartType.Cylinder
	p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = true, false, false, false, false
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	p.Material = Enum.Material.Neon
	p.Color = BankHeist.Beam.color
	p.Transparency = 1
	p.Parent = parent
	return p
end

local function build(o: CFrame)
	local folder = Instance.new("Folder")
	folder.Name = "BankHeistFx"
	folder.Parent = workspace
	fx = folder
	local n = 0
	for _, l in BankHeist.Lasers do
		n += if l.kind == "blink" then #l.ys else 1
	end
	for i = 1, n do
		rods[i] = { part = rod(folder), on = false }
	end
	-- the diamond: a crown of four corner wedges over a longer point of four (a CornerWedgePart's peak is its +X, +Y, -Z corner)
	local D = BankHeist.Diamond
	local w, up, down = D.size * 0.62, D.size * 0.4, D.size * 0.95
	for k = 0, 3 do
		local turn = CFrame.Angles(0, k * math.pi / 2, 0)
		for _, top in { true, false } do
			local p = Instance.new("CornerWedgePart")
			p.Name = "Diamond"
			p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = true, false, false, false, false
			p.Material = Enum.Material.Glass
			p.Color = Color3.fromRGB(150, 235, 255)
			p.Reflectance = 0.25
			p.Transparency = 1
			p.Size = Vector3.new(w, if top then up else down, w)
			p.Parent = folder
			gemParts[#gemParts + 1] = p
			gemOffsets[#gemOffsets + 1] = if top
				then turn * CFrame.new(-w / 2, up / 2, w / 2)
				else turn * CFrame.new(-w / 2, -down / 2, -w / 2) * CFrame.Angles(math.pi, 0, 0)
		end
	end
	local gl = Instance.new("PointLight")
	gl.Color = Color3.fromRGB(150, 235, 255)
	gl.Range, gl.Brightness, gl.Shadows, gl.Enabled = 12, 2, false, false
	gl.Parent = gemParts[1]
	gemLight = gl
	-- the time left, over the podium (studs-sized: it keeps its size in the world)
	local anchor = Instance.new("Part")
	anchor.Name = "Podium"
	anchor.Anchored, anchor.CanCollide, anchor.CanTouch, anchor.CanQuery, anchor.CastShadow = true, false, false, false, false
	anchor.Transparency = 1
	anchor.Size = Vector3.new(0.2, 0.2, 0.2)
	anchor.CFrame = CFrame.new(BankHeist.toWorld(o, D.u, D.y + 0.4, D.d))
	anchor.Parent = folder
	local bb = Instance.new("BillboardGui")
	bb.Name = "ReadyIn"
	bb.Size = UDim2.fromScale(5, 1.8)
	bb.LightInfluence = 0
	bb.MaxDistance = 90
	bb.Enabled = false
	bb.Parent = anchor
	local t = Instance.new("TextLabel")
	t.Size = UDim2.fromScale(1, 1)
	t.BackgroundTransparency = 1
	t.Font = Enum.Font.GothamBold
	t.TextScaled = true
	t.TextColor3 = Color3.fromRGB(255, 255, 255)
	t.TextStrokeColor3 = Color3.fromRGB(20, 24, 30)
	t.TextStrokeTransparency = 0
	t.Text = ""
	t.Parent = bb
	clockGui, clockText = bb, t
	-- the alarm's lamp, in the middle of the hall
	local h = BankHeist.Hall
	local lampAt = Instance.new("Attachment")
	lampAt.Name = "Alarm"
	lampAt.Parent = anchor
	lampAt.WorldPosition = BankHeist.toWorld(o, (h.u0 + h.u1) / 2, 9, (h.d0 + h.d1) / 2)
	local al = Instance.new("PointLight")
	al.Color = Color3.fromRGB(255, 40, 30)
	al.Range, al.Brightness, al.Shadows, al.Enabled = 60, 0, false, false
	al.Parent = lampAt
	alarm = al
end

local function hideRods()
	for _, r in rods do
		if r.on then
			r.on = false
			r.part.Transparency = 1
		end
	end
	state.beams = 0
end

local function showGem(on: boolean)
	if gemShown ~= on then
		gemShown = on
		for _, p in gemParts do
			p.Transparency = if on then 0.12 else 1
		end
		if gemLight then
			gemLight.Enabled = on
		end
	end
end

-- my feet on foot: (root, feet y in the world), nil in a seat or without a body
local function myBody(): (BasePart?, number)
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not hum or hum.Health <= 0 or hum.SeatPart or not root or not root:IsA("BasePart") then
		return nil, 0
	end
	return root, root.Position.Y - root.Size.Y / 2 - hum.HipHeight
end

local function step()
	local o = origin
	if not o then
		return
	end
	local cam = workspace.CurrentCamera
	local near = cam ~= nil and (cam.CFrame.Position - o.Position).Magnitude < BankHeist.Near
	if not near then
		if shown then
			shown = false
			hideRods()
			showGem(false)
			if clockGui then
				clockGui.Enabled = false
			end
			if alarm then
				alarm.Enabled = false
			end
		end
		return
	end
	shown = true
	local now = workspace:GetServerTimeNow()
	local readyAt = player:GetAttribute("BankReadyAt")
	local holding = player:GetAttribute("BankDiamond") == true
	local getaway = player:GetAttribute("MissionId") == BankHeist.MissionId
	local left = if type(readyAt) == "number" then readyAt - now else 0
	local ready = left <= 0 and not holding and not getaway
	state.ready, state.holding = ready, holding

	-- the beams
	local rot = o - o.Position
	local upright = rot * CFrame.Angles(0, 0, math.pi / 2)
	local wide = BankHeist.Beam.radius * 2
	local clock = os.clock()
	local wantFlash = clock < flashUntil
	if wantFlash ~= flashing then
		flashing = wantFlash
		local c = if wantFlash then BankHeist.Beam.hitColor else BankHeist.Beam.color
		for _, r in rods do
			r.part.Color = c
		end
	end
	if ready then
		local i = 0
		local lit = 0
		for _, l in BankHeist.Lasers do
			local beams = BankHeist.beams(l, now)
			local slots = if l.kind == "blink" then #l.ys else 1
			for k = 1, slots do
				i += 1
				local r = rods[i]
				local b = beams[k]
				if b then
					local a, c = BankHeist.toWorld(o, b.a.X, b.a.Y, b.a.Z), BankHeist.toWorld(o, b.b.X, b.b.Y, b.b.Z)
					local len = (c - a).Magnitude
					local size = Vector3.new(len, wide, wide)
					if r.part.Size ~= size then
						r.part.Size = size
					end
					local cf = CFrame.new((a + c) / 2) * (if b.post then upright else rot)
					if r.part.CFrame ~= cf then
						r.part.CFrame = cf
					end
					if not r.on then
						r.on = true
						r.part.Transparency = 0
					end
					lit += 1
				elseif r.on then
					r.on = false
					r.part.Transparency = 1
				end
			end
		end
		state.beams = lit
	else
		hideRods()
	end

	-- the diamond, or the time left
	showGem(ready)
	local D = BankHeist.Diamond
	local gemAt = BankHeist.toWorld(o, D.u, D.y, D.d)
	if ready and #gemParts > 0 then
		local spin = CFrame.new(gemAt + Vector3.new(0, math.sin(now * 1.6) * 0.12, 0)) * CFrame.Angles(0, now * 0.9 % (2 * math.pi), 0)
		local cfs = table.create(#gemParts)
		for k, off in gemOffsets do
			cfs[k] = spin * off
		end
		workspace:BulkMoveTo(gemParts, cfs, Enum.BulkMoveMode.FireCFrameChanged)
	end
	if clockGui and clockText then
		local showClock = left > 0 and not holding and not getaway
		if clockGui.Enabled ~= showClock then
			clockGui.Enabled = showClock
		end
		if showClock then
			local s = math.max(0, math.ceil(left))
			local text = string.format("%d:%02d", s // 60, s % 60)
			if text ~= lastClock then
				lastClock = text
				clockText.Text = text
			end
		end
	end
	if alarm then
		if alarm.Enabled ~= holding then
			alarm.Enabled = holding
		end
		if holding then
			alarm.Brightness = 1.5 + 1.5 * math.sin(now * 7)
		end
	end

	-- me against the beams, and at the diamond
	if not ready then
		return
	end
	local root, feetY = myBody()
	if not root then
		return
	end
	local u, _, d = BankHeist.toLocal(o, root.Position)
	local feet = feetY - o.Position.Y
	if clock >= safeUntil and BankHeist.touched(now, u, feet, d) then
		safeUntil = clock + 0.9
		flashUntil = clock + 0.25
		local S = BankHeist.Start
		local char = player.Character
		if char then
			local at = BankHeist.toWorld(o, S.u, 0, S.d) + Vector3.new(0, root.Position.Y - feetY, 0)
			char:PivotTo(CFrame.new(at) * rot)
			root.AssemblyLinearVelocity = Vector3.zero
		end
		return
	end
	if (root.Position - gemAt).Magnitude < D.reach and clock - askedAt > 0.6 then
		askedAt = clock
		Net.send("BankDiamond")
	end
end

function BankHeistController.debug(): any
	return { ready = state.ready, holding = state.holding, beams = state.beams, shown = shown }
end

function BankHeistController:Init() end

function BankHeistController:Start()
	task.spawn(function()
		while not origin do
			origin = BankHeist.origin()
			if not origin then
				task.wait(1)
			end
		end
		build(origin :: CFrame)
		RunService.RenderStepped:Connect(step)
	end)
end

return BankHeistController
