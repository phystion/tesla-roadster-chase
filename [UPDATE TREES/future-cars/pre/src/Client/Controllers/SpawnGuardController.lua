--!strict
-- SpawnGuardController (2026-11-03, user: "sometimes when player spawns in too they spawn in the ground fix that so they
-- never spawn in the ground"). The server places a character, but on a slow device the ground there may not have
-- streamed in yet: the character falls through where the part will be, and when the part arrives its feet are inside
-- it. So a character that has just appeared or been moved far is held still on this client until there is ground under
-- it, then stood on top. Never while seated; never lifted once it is standing or walking.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local player = Players.LocalPlayer

local HOLD = 6 -- s at most, then it's let go whatever has arrived
local JUMP = 30 -- studs in one frame: the server moved it, walking and falling never do this
local BELOW = 14 -- studs looked down for ground, from just over the head
local ABOVE = 30 -- after LATE s with nothing below: looked down from this high, it may already be under the ground
local LATE = 1

local SpawnGuardController = {}

local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Exclude
params.RespectCanCollide = true
params.IgnoreWater = true

local function ground(char: Model, root: BasePart, late: boolean): RaycastResult?
	local cars = workspace:FindFirstChild("Cars")
	params.FilterDescendantsInstances = if cars then { char, cars } else { char }
	local hit = workspace:Raycast(root.Position + Vector3.new(0, 4, 0), Vector3.new(0, -BELOW, 0), params)
	if not hit and late then
		hit = workspace:Raycast(root.Position + Vector3.new(0, ABOVE, 0), Vector3.new(0, -ABOVE, 0), params)
	end
	return hit
end

local function guard(char: Model)
	local root = char:WaitForChild("HumanoidRootPart", 10)
	local hum = char:WaitForChild("Humanoid", 10)
	if not root or not root:IsA("BasePart") or not hum or not hum:IsA("Humanoid") then
		return
	end
	local heldAt: number? = nil
	local last = root.Position
	local function hold()
		heldAt = os.clock()
		root.Anchored = true
	end
	hold()
	local conn: RBXScriptConnection
	conn = RunService.Heartbeat:Connect(function()
		if not char.Parent or not root.Parent then
			conn:Disconnect()
			return
		end
		local pos = root.Position
		local seated = hum.SeatPart ~= nil
		if not heldAt then
			if not seated and (pos - last).Magnitude > JUMP then
				hold()
			end
			last = pos
			return
		end
		last = pos
		local age = os.clock() - (heldAt :: number)
		local hit = if seated then nil else ground(char, root, age > LATE)
		if not seated and not hit and age < HOLD then
			return
		end
		heldAt = nil
		root.Anchored = false
		if hit then
			local stand = hit.Position.Y + hum.HipHeight + root.Size.Y / 2
			if pos.Y < stand then
				char:PivotTo(root.CFrame + Vector3.new(0, stand - pos.Y + 0.1, 0))
				last = root.Position
			end
		end
	end)
end

function SpawnGuardController:Init() end

function SpawnGuardController:Start()
	player.CharacterAdded:Connect(guard)
	if player.Character then
		task.spawn(guard, player.Character)
	end
end

return SpawnGuardController
