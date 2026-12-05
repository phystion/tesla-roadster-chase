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
local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")

local SpinController = {}

local TAG = "MXSpin"
local REACH = 1400

local items: { [Instance]: { start: CFrame, speed: number, phase: number } } = {}

local function add(inst: Instance)
	if not inst:IsA("Model") or items[inst] then return end
	local start = inst:GetPivot()
	local p = start.Position
	local speed = inst:GetAttribute("SpinSpeed")
	local phase = inst:GetAttribute("SpinPhase")
	items[inst] = {
		start = start,
		speed = if typeof(speed) == "number" then speed else 1,
		phase = if typeof(phase) == "number" then phase else (p.X * 0.013 + p.Z * 0.007) % (2 * math.pi),
	}
end

local function remove(inst: Instance)
	items[inst] = nil
end

function SpinController.step()
	local cam = workspace.CurrentCamera
	if not cam or next(items) == nil then return end
	local at = cam.CFrame.Position
	local now = workspace:GetServerTimeNow()
	for inst, it in items do
		local m = inst :: Model
		if (it.start.Position - at).Magnitude <= REACH then
			m:PivotTo(it.start * CFrame.Angles(0, (now * it.speed + it.phase) % (2 * math.pi), 0))
		end
	end
end

function SpinController:Start()
	for _, inst in CollectionService:GetTagged(TAG) do add(inst) end
	CollectionService:GetInstanceAddedSignal(TAG):Connect(add)
	CollectionService:GetInstanceRemovedSignal(TAG):Connect(remove)
	RunService.RenderStepped:Connect(function()
		SpinController.step()
	end)
end

return SpinController
