--!strict
-- SpinController (2026-11-21, the map-expansion session): THINGS THAT TURN IN THE WORLD, drawn by each client. The user:
-- "add windmills ... make them spin -> it has scripts make sure not harmful": the Creator Store model's own script is
-- gone (it turned a weld on the server every Heartbeat); this is ours.
--   * A Model tagged "MXSpin" turns about its own pivot's Y axis (the builder sets the pivot on the hub, Y along the
--     shaft): PivotTo(start * CFrame.Angles(0, angle, 0)), where `start` is the pivot it had when first seen.
--   * Attributes on the model: SpinSpeed (radians a second, default 1), SpinPhase (radians, default from its place, so
--     a row of them is out of step).
--   * Only models within Reach studs of the camera turn (the map is streamed: far ones are not there anyway); every
--     part is anchored, nothing is replicated, no physics. The angle is a function of the server's clock, so every
--     player sees the same turn.
--   * One RenderStepped step; with nothing tagged it does nothing.
--   * ACTIVITIES 2 2026-11-23 (contract G2b: the updrafts' fans and turbines spin up while a car is in the column):
--     attributes SpinNear (studs, flat, from the model's pivot, or from SpinAt, a world Vector3: a turbine standing
--     beside its fan watches the fan) and SpinFast (radians a second): while any car's chassis (workspace.Cars) is
--     within SpinNear, the model turns at SpinFast instead of SpinSpeed, eased over about half a second
--     (the extra turn is added up here, so nothing jumps when it speeds up or slows down). Cars are looked at 5 times a
--     second. A model without SpinNear turns exactly as before.
local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")

local SpinController = {}

local TAG = "MXSpin"
local REACH = 1400

local items: { [Instance]: { start: CFrame, speed: number, phase: number, near: number?, at: Vector3, fast: number, extra: number, rate: number, busy: boolean } } = {}
local carsAt = -math.huge

local function add(inst: Instance)
	if not inst:IsA("Model") or items[inst] then return end
	local start = inst:GetPivot()
	local p = start.Position
	local speed = inst:GetAttribute("SpinSpeed")
	local phase = inst:GetAttribute("SpinPhase")
	local near = inst:GetAttribute("SpinNear")
	local fast = inst:GetAttribute("SpinFast")
	local spinAt = inst:GetAttribute("SpinAt")
	local base = if typeof(speed) == "number" then speed else 1
	items[inst] = {
		start = start,
		speed = base,
		phase = if typeof(phase) == "number" then phase else (p.X * 0.013 + p.Z * 0.007) % (2 * math.pi),
		near = if typeof(near) == "number" and near > 0 then near else nil, -- (G2b)
		at = if typeof(spinAt) == "Vector3" then spinAt else p,
		fast = if typeof(fast) == "number" then fast else base,
		extra = 0,
		rate = 0,
		busy = false,
	}
end

local function remove(inst: Instance)
	items[inst] = nil
end

function SpinController.step(dt: number?)
	local cam = workspace.CurrentCamera
	if not cam or next(items) == nil then return end
	local at = cam.CFrame.Position
	local now = workspace:GetServerTimeNow()
	-- (G2b) which SpinNear models have a car close by (5 times a second)
	local clk = os.clock()
	if clk - carsAt >= 0.2 then
		carsAt = clk
		local cars = workspace:FindFirstChild("Cars")
		for _, it in items do
			if it.near then
				it.busy = false
				local c = it.at
				for _, car in (if cars then cars:GetChildren() else {}) do
					local pp = car:IsA("Model") and car.PrimaryPart
					if pp then
						local dx, dz = pp.Position.X - c.X, pp.Position.Z - c.Z
						if dx * dx + dz * dz <= it.near * it.near then
							it.busy = true
							break
						end
					end
				end
			end
		end
	end
	local step = math.clamp(dt or 0, 0, 0.1)
	for inst, it in items do
		local m = inst :: Model
		if (it.start.Position - at).Magnitude <= REACH then
			if it.near then
				local want = if it.busy then it.fast - it.speed else 0
				it.rate += (want - it.rate) * math.clamp(step * 4, 0, 1)
				it.extra = (it.extra + it.rate * step) % (2 * math.pi)
			end
			m:PivotTo(it.start * CFrame.Angles(0, (now * it.speed + it.phase + it.extra) % (2 * math.pi), 0))
		end
	end
end

function SpinController:Start()
	for _, inst in CollectionService:GetTagged(TAG) do add(inst) end
	CollectionService:GetInstanceAddedSignal(TAG):Connect(add)
	CollectionService:GetInstanceRemovedSignal(TAG):Connect(remove)
	RunService.RenderStepped:Connect(function(dt: number)
		SpinController.step(dt)
	end)
end

return SpinController
