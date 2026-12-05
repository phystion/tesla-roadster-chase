--!strict
--[[
	CopCarBody (COPS RP, local copy `[UPDATE TREES\COPS RP.rbxl` only, 2026-11-06; never in the live game until the user says so): the
	police car a cop player drives (user: "cop is not a tesla roadster its a cop car", then picked "Drive the police car" and, for the cop
	shop, "Upgrades and effects"). It is Shared/PoliceCar's body (the AI police's model, asset 9462704594 via build/tools/police_model.lua)
	with no siren of its own, plus what the Roadster's effect controllers look for on a car visual:
	  * Attachments Exhaust1 / Exhaust2 and Thruster1 / Thruster2 on the root at the two exhaust tips under the rear bumper, X axis out
	    the back (ExhaustFxController: exhaust pops and the BOOST afterburner, tinted by the JETS item)
	  * model attribute CopBody = true; CopCarBody.NOZZLES (the FLY jets under the sills, Visuals.nozzleOffsets' format), SIDE (the side
	    jets' spot), KIT (CosmeticTiers.Kit's format: the underglow strips, the road glow's outline, the trail), EYE / PASSENGER_EYE
	    (first person), CABIN (the camera-inside box)
	Every number here was measured on the asset (2026-11-06, rays at a copy in edit mode, root space: the root is the ground point under
	the car's centre, nose toward -Z): body sides x +-2.85..2.95 (7.31 with the mirrors), underside 0.84-0.90 up at x +-2.6 between the
	wheels, bumpers z -7.15 / +7.6, hood 3.45, roof 5.10 (inside 4.86), wheels FL (-2.38, 1.22, -4.74), FR (2.44, 1.22, -4.74), RL / RR
	(+-2.44, 1.22, 4.15), radius 1.2; steering wheel (-1.24, 3.30, -1.77), driver's cushion 2.82 up at z 0.3.
	API: CopCarBody.create(parent?) -> Model?   (nil until ReplicatedStorage.RoadsterAssets.PoliceCar exists)
	     CopCarBody.is(model?) -> boolean
	     CopCarBody.kitOf(model?, default) -> kit     (KIT for a cop body, else default)
	     CopCarBody.cameraInside(model?) -> boolean   (the current camera inside its cabin)
	     CopCarBody.steer(model, steer -1..1, dt)    turns its steering wheel (+ = right: clockwise as the driver sees it)
	     PoliceCar.place / animate drive it (CarVisualController places it on the chassis every frame).
	The steering wheel turns (user, 2026-11-06: "make it so you can turn the wheel in first person as a cop"): the police model's
	Misc/Wheel/Parts (rim, spokes with their buttons, the badge, the small trim piece: 4 meshes) are welded to an invisible hub at the
	wheel's centre, and the hub to the root by one Weld whose C0 turns about the steering column (WHEEL: the source model's own steering
	pivot "W", measured 2026-11-06: centre (-1.236, 3.302, -1.766), the column 20 degrees up from level toward the driver). Up to WHEEL_TURN
	either way at full lock, eased; written only when it moved (a weld write goes through the whole ~216-part body).
]]
local PoliceCar = require(script.Parent:WaitForChild("PoliceCar"))

local CopCarBody = {}

local V3 = Vector3.new

-- A FLY nozzle: at the exit, LookVector straight down (Visuals' st.nozzles format)
local function nozzle(x: number, y: number, z: number): CFrame
	return CFrame.fromMatrix(V3(x, y, z), Vector3.xAxis, V3(0, 0, -1), Vector3.yAxis)
end

-- the FLY jets: under the sills, just behind the front wheels and just ahead of the rear ones (front-left, front-right, rear-left,
-- rear-right, like the Roadster's)
CopCarBody.NOZZLES = {
	nozzle(-2.3, 0.75, -3.2), nozzle(2.3, 0.75, -3.2), nozzle(-2.3, 0.75, 2.75), nozzle(2.3, 0.75, 2.75),
}
-- the side jets (CarFeelConfig.Fly.Side's X / Y / Z for this body): on the front fenders over the front wheels
CopCarBody.SIDE = { X = 3.0, Y = 1.9, Z = -4.3 }
-- the exhaust tips under the rear bumper (the AI police's BOOST smoke comes from just behind them)
CopCarBody.TIPS = { V3(-1.5, 0.95, 6.75), V3(1.5, 0.95, 6.75) }

-- The LED kit and the trail, CosmeticTiers.Kit's format (CosmeticFxController and the shop's 3D preview read it for a cop body)
local SIDE_Z0, SIDE_Z1 = -3.35, 2.75
local SIDE_LEN = SIDE_Z1 - SIDE_Z0
local TAIL_W, NOSE_W = 4.6, 4.4
CopCarBody.KIT = {
	strips = {
		{ pos = V3(-2.8, 0.74, (SIDE_Z0 + SIDE_Z1) / 2), size = V3(0.1, 0.1, SIDE_LEN), face = Enum.NormalId.Left, from = 0, len = SIDE_LEN },
		{ pos = V3(0, 0.82, 6.9), size = V3(TAIL_W, 0.1, 0.1), face = Enum.NormalId.Back, from = SIDE_LEN, len = TAIL_W },
		{ pos = V3(2.8, 0.74, (SIDE_Z0 + SIDE_Z1) / 2), size = V3(0.1, 0.1, SIDE_LEN), face = Enum.NormalId.Right, from = SIDE_LEN + TAIL_W, len = SIDE_LEN },
		{ pos = V3(0, 0.78, -6.75), size = V3(NOSE_W, 0.1, 0.1), face = Enum.NormalId.Front, from = 2 * SIDE_LEN + TAIL_W, len = NOSE_W },
	},
	lap = 2 * SIDE_LEN + TAIL_W + NOSE_W,
	outline = { halfX = 2.95, front = -7.15, back = 7.6, corner = 1.4 },
	glow = { Margin = 3.4, Fall = 0.45, Halo = 1.6, Core = 0.62, Peak = 0.85, Hot = 0.28 }, -- (the Roadster's profile: the same LEDs)
	trail = { X = 2.44, Z = 4.15 + 0.55, CoreY = 0.13, GlowY = 0.08 },
}

-- first person: the driver's eye behind the steering wheel, under the roof; the passenger's the same on the right
CopCarBody.EYE = V3(-1.24, 4.0, 0.1)
CopCarBody.PASSENGER_EYE = V3(1.24, 4.0, 0.1)
-- the cabin (root space): the camera inside it = "in the car" (effect lights off, like Visuals.cameraInside)
CopCarBody.CABIN = { x = 2.6, y0 = 1.0, y1 = 4.9, z0 = -2.7, z1 = 2.9 }

-- the steering wheel: its centre and the column (Z axis, toward the driver), root space; how far it turns at full lock; how fast it
-- follows the steering (1/s); how little a change is still written (rad)
CopCarBody.WHEEL = CFrame.new(-1.2361, 3.3018, -1.7655) * CFrame.Angles(math.rad(-20), 0, 0)
CopCarBody.WHEEL_TURN = math.rad(120)
local WHEEL_EASE = 14
local WHEEL_STEP = math.rad(0.4)

type Wheel = { weld: Weld, base: CFrame, angle: number, shown: number }
local wheels: { [Model]: Wheel } = {}

function CopCarBody.is(model: Instance?): boolean
	return model ~= nil and model:IsA("Model") and model:GetAttribute("CopBody") == true
end

function CopCarBody.kitOf(model: Instance?, default: any): any
	return if CopCarBody.is(model) then CopCarBody.KIT else default
end

function CopCarBody.cameraInside(model: Instance?): boolean
	if not CopCarBody.is(model) then
		return false
	end
	local root = (model :: Model).PrimaryPart
	local cam = workspace.CurrentCamera
	if not root or not cam then
		return false
	end
	local p = root.CFrame:PointToObjectSpace(cam.CFrame.Position)
	local B = CopCarBody.CABIN
	return math.abs(p.X) <= B.x and p.Y >= B.y0 and p.Y <= B.y1 and p.Z >= B.z0 and p.Z <= B.z1
end

-- The steering wheel's meshes onto a hub of their own (see the header). Nothing changes on screen until steer() turns it.
local function rigWheel(model: Model, root: BasePart)
	local misc = model:FindFirstChild("Misc")
	local holder = misc and misc:FindFirstChild("Wheel")
	local partsF = holder and holder:FindFirstChild("Parts")
	if not partsF then
		return
	end
	local meshes: { [BasePart]: boolean } = {}
	for _, d in partsF:GetDescendants() do
		if d:IsA("BasePart") then
			meshes[d] = true
		end
	end
	if next(meshes) == nil then
		return
	end
	local hub = Instance.new("Part")
	hub.Name = "SteeringHub"
	hub.Size = Vector3.new(0.2, 0.2, 0.2)
	hub.Transparency = 1
	hub.CanCollide, hub.CanQuery, hub.CanTouch, hub.CastShadow, hub.Massless, hub.Anchored = false, false, false, false, true, false
	hub.CFrame = root.CFrame * CopCarBody.WHEEL
	-- each mesh's weld to the root now holds it to the hub (the same place: C0 from where it is now)
	for _, j in model:GetDescendants() do
		if j:IsA("Weld") then
			local a, b = j.Part0, j.Part1
			if a == root and b and meshes[b] then
				j.C0 = hub.CFrame:Inverse() * b.CFrame * j.C1
				j.Part0 = hub
			elseif b == root and a and meshes[a] then
				j.C1 = hub.CFrame:Inverse() * a.CFrame * j.C0
				j.Part1 = hub
			end
		end
	end
	local w = Instance.new("Weld")
	w.Name = "SteeringWheel"
	w.Part0 = root
	w.Part1 = hub
	w.C0 = CopCarBody.WHEEL
	w.Parent = hub
	hub.Parent = holder
	wheels[model] = { weld = w, base = CopCarBody.WHEEL, angle = 0, shown = 0 }
	model.Destroying:Connect(function()
		wheels[model] = nil
	end)
end

-- Turn the steering wheel toward the steering (-1..1, + = right): clockwise as the driver sees it for a right turn (about the column,
-- which points at the driver, like the Roadster's yoke in Visuals.animate).
function CopCarBody.steer(model: Model, steer: number, dt: number)
	local s = wheels[model]
	if not s then
		return
	end
	local target = -math.clamp(tonumber(steer) or 0, -1, 1) * CopCarBody.WHEEL_TURN
	s.angle += (target - s.angle) * math.min(1, math.max(0, dt) * WHEEL_EASE)
	if math.abs(target - s.angle) < 1e-3 then
		s.angle = target
	end
	if math.abs(s.angle - s.shown) >= WHEEL_STEP or (s.angle == target and s.shown ~= target) then
		s.shown = s.angle
		s.weld.C0 = s.base * CFrame.Angles(0, 0, s.angle)
	end
end

-- The steering wheel's angle now (rad, + = left; tests).
function CopCarBody.wheelAngle(model: Model): number?
	local s = wheels[model]
	return if s then s.shown else nil
end

-- The body: PoliceCar's full body (no siren: a cop player's car is quiet), the effect anchors and the attribute.
function CopCarBody.create(parent: Instance?): Model?
	local model = PoliceCar.create(nil, { siren = false })
	if not model then
		return nil
	end
	local root = model.PrimaryPart :: BasePart
	rigWheel(model, root)
	for i, tip in CopCarBody.TIPS do
		-- X axis out the back (+Z in root space), Y up
		local cf = CFrame.fromMatrix(tip, Vector3.zAxis, Vector3.yAxis)
		for _, kind in { "Exhaust", "Thruster" } do
			local a = Instance.new("Attachment")
			a.Name = kind .. i
			a.CFrame = cf
			a.Parent = root
		end
	end
	model.Name = "CopCarBody"
	model:SetAttribute("CopBody", true)
	model.Parent = parent
	return model
end

return CopCarBody
