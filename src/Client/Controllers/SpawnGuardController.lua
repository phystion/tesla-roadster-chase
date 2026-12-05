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
local AFTER_SEAT = 2 -- s after leaving a seat in which a far move is never held (EXIT IN THE AIR 2 2026-11-28)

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
	local seatedAt = -math.huge -- (EXIT IN THE AIR 2: os.clock of the last frame it sat in a seat)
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
		-- SKYDIVE 3 2026-11-26: a diver is put 2,800 studs up with nothing under them on purpose (SkydiveService: attribute
		-- Skydive "Fall" / "Canopy"). A hold here froze the dive at the top for HOLD s and the server's judge called it off (seen
		-- in the coordinator's test): never held while diving, and a hold already on is let go without the stand-up.
		local sky = player:GetAttribute("Skydive")
		if sky == "Fall" or sky == "Canopy" then
			if heldAt then
				heldAt = nil
				root.Anchored = false
			end
			last = pos
			return
		end
		if seated then
			seatedAt = os.clock()
		end
		if not heldAt then
			-- EXIT IN THE AIR 2 2026-11-28 (user: "leaving car i still get stuck in the air for a period of time ... thats when
			-- getting chased"): leaving a car is not a far move onto ground that may not be there yet. At a chase's speed the
			-- server's door point is a long way behind where this client has its car (speed x the lag: 30+ studs), so the exit
			-- looked like a far move and the body was held still in the air until ground showed under it, up to HOLD s. A body
			-- that sat in a car within the last AFTER_SEAT s is never held: the place round it is loaded, it was just there.
			if not seated and (pos - last).Magnitude > JUMP and os.clock() - seatedAt > AFTER_SEAT then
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
