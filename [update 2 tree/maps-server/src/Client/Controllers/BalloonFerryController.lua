--!strict
-- BalloonFerryController (CITY 2, local copy only; made by [update 2 tree/city2/66_codequests.lua): THE SKY FERRY.
-- A hot air balloon with a landing deck that runs between two stops (Missions.Places.Ferry: a = low over the west
-- boulevard by the West Gate, b = beside the Spire's deck), waits `dwell` s at each and takes length / speed s between.
-- Every client draws it for itself from the server's clock (nothing is replicated, as the game's traffic), so it is in the
-- same place for everyone. Its deck is solid. The car's arcade physics knows nothing of moving ground, so each frame the
-- ferry moves, this player's own car (or character) resting on the deck is moved by the same step.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Places = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Missions"):WaitForChild("Places"))

local Ferry = {}
local F = (Places :: any).Ferry

-- Where the deck's top centre is at server time t, whether it is under way, and where in its cycle (0 .. 1) it is.
function Ferry.poseAt(t: number): (Vector3, boolean, number)
	local travel = (F.b - F.a).Magnitude / F.speed
	local cycle = 2 * (travel + F.dwell)
	local u = t % cycle
	local s, moving = 0, true
	if u < F.dwell then
		s, moving = 0, false
	elseif u < F.dwell + travel then
		s = (u - F.dwell) / travel
	elseif u < 2 * F.dwell + travel then
		s, moving = 1, false
	else
		s = 1 - (u - 2 * F.dwell - travel) / travel
	end
	local e = s * s * (3 - 2 * s) -- eased: it pulls away and arrives gently
	return F.a:Lerp(F.b, e), moving, u / cycle
end

-- Is a body at `p` riding the deck whose top centre is `deck`? (over it, from just under its top to 9 above)
function Ferry.onDeck(p: Vector3, deck: Vector3): boolean
	local dx, dz = p.X - deck.X, p.Z - deck.Z
	local dy = p.Y - deck.Y
	return dx * dx + dz * dz < (F.radius - 1.5) ^ 2 and dy > -1 and dy < 9
end

local function build(): (Model, BasePart)
	local m = Instance.new("Model")
	m.Name = "SkyFerry"
	local function part(props: { [string]: any }): BasePart
		local p = Instance.new("Part")
		p.Anchored = true
		p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
		p.Material = Enum.Material.SmoothPlastic
		p.CastShadow = false
		for k, v in props do
			(p :: any)[k] = v
		end
		p.Parent = m
		return p
	end
	local function cyl(name: string, y0: number, y1: number, radius: number, props: { [string]: any }): BasePart
		props.Name = name
		props.Shape = Enum.PartType.Cylinder
		props.Size = Vector3.new(y1 - y0, radius * 2, radius * 2)
		props.CFrame = CFrame.new(0, (y0 + y1) / 2, 0) * CFrame.Angles(0, 0, math.pi / 2)
		return part(props)
	end
	local BODY, TRIM, GLOW = Color3.fromRGB(244, 240, 232), Color3.fromRGB(70, 226, 255), Color3.fromRGB(70, 226, 255)
	local R = F.radius
	-- built round the origin with the deck's top at y 0, then moved as one
	local deck = cyl("Deck", -2.4, 0, R, { Material = Enum.Material.Concrete, Color = Color3.fromRGB(196, 196, 192) })
	cyl("DeckGlow", -1.6, -0.8, R + 0.6, { Material = Enum.Material.Neon, Color = GLOW, CanCollide = false, CanQuery = false })
	cyl("Skirt", 26, 32, 9, { Color = TRIM, CanQuery = false })
	cyl("Skirt", 32, 39, 15.5, { Color = BODY, CanQuery = false })
	cyl("Skirt", 39, 47, 22.5, { Color = TRIM, CanQuery = false })
	part({ Name = "Envelope", Shape = Enum.PartType.Ball, Size = Vector3.new(64, 64, 64), CFrame = CFrame.new(0, 73, 0), Color = BODY, CastShadow = true })
	cyl("Band", 70, 76, 32.5, { Material = Enum.Material.Neon, Color = GLOW, CanCollide = false, CanQuery = false })
	part({ Name = "Burner", Size = Vector3.new(4, 5, 4), CFrame = CFrame.new(0, 21, 0), Material = Enum.Material.Neon, Color = Color3.fromRGB(255, 190, 90), CanCollide = false, CanQuery = false })
	for i = 0, 3 do
		local a = math.pi / 4 + i * math.pi / 2
		local p0 = Vector3.new(math.cos(a) * 24, 0, math.sin(a) * 24)
		local p1 = Vector3.new(math.cos(a) * 8, 27, math.sin(a) * 8)
		part({ Name = "Cable", Size = Vector3.new(0.5, 0.5, (p1 - p0).Magnitude), CFrame = CFrame.lookAt((p0 + p1) / 2, p1), Material = Enum.Material.Metal, Color = Color3.fromRGB(24, 26, 30), CanCollide = false, CanQuery = false })
	end
	-- (no PrimaryPart: the model's pivot is its WorldPivot, the deck's top centre, so PivotTo never turns it)
	m.WorldPivot = CFrame.new(0, 0, 0)
	return m, deck
end

function Ferry:Start()
	local player = Players.LocalPlayer
	if not F or not player then
		return
	end
	local folder = Instance.new("Folder")
	folder.Name = "LocalFerry"
	folder.Parent = workspace
	local model = build()
	local last = Ferry.poseAt(workspace:GetServerTimeNow())
	model:PivotTo(CFrame.new(last))
	model.Parent = folder
	local driveModule = script.Parent:FindFirstChild("DriveController")
	local DC: any = nil
	RunService.PreSimulation:Connect(function()
		local pos = Ferry.poseAt(workspace:GetServerTimeNow())
		local step = pos - last
		if step.Magnitude < 1e-4 then
			return
		end
		-- who rides: this player's car when driving, else their character (a clock jump of 8+ studs carries nobody)
		if step.Magnitude < 8 then
			local rider: Model? = nil
			if player:GetAttribute("ClientMode") == "Driving" then
				if DC == nil and driveModule then
					local ok, mod = pcall(require, driveModule)
					DC = if ok then mod else false
				end
				local car = DC and DC.getCar and DC.getCar()
				if car and car.PrimaryPart then
					rider = car
				end
			elseif player.Character and player.Character:FindFirstChild("HumanoidRootPart") then
				rider = player.Character
			end
			if rider and Ferry.onDeck(rider:GetPivot().Position, last) then
				rider:PivotTo(rider:GetPivot() + step)
			end
		end
		model:PivotTo(CFrame.new(pos))
		last = pos
	end)
end

return Ferry
