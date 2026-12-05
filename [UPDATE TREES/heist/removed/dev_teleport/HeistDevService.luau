--!strict
-- HeistDevService (heist copy, coordinator, 2026-11-06): STUDIO ONLY. A teleport for the user's play tests: the
-- client's UI/HeistDevPanel asks to be put on foot next to a person (a Missions.Config.People id), facing them, so the
-- user can look at each person who stands inside a building and decide who stays inside (user: "teleport me to each
-- person and ill tell you"). Outside Studio it does nothing: no remote is made.
-- The car stays where it was (C / CALL CAR brings it). A driver is taken out through CharacterService:unseat.
local HeistDevService = {}

local GAPS = { 6, 8, 5, 10, 4 } -- studs from the person, tried in this order
local TURNS = { 0, 35, -35, 70, -70, 110, -110 } -- degrees off where they look, tried in this order
local EYE = 4 -- studs over the floor for the line-of-sight test
local LEVEL = 1.5 -- the stand point's floor at most this far above / below their feet (one level, not a counter top)

local function world(): { Instance }
	local list: { Instance } = { workspace.Terrain }
	local map = workspace:FindFirstChild("Map")
	if map then
		table.insert(list, map)
	end
	return list
end

-- A floor point near the person (spot cf: feet + look) on their own level, with room to stand (nothing solid in a
-- 2.2 x 5 x 2.2 box) and a clear line of sight to them. nil: none of the tries works. Also used by edit-mode checks.
function HeistDevService.standPoint(spot: CFrame): Vector3?
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = world()
	local overlap = OverlapParams.new()
	overlap.FilterType = Enum.RaycastFilterType.Include
	overlap.FilterDescendantsInstances = world()
	local feet = spot.Position
	local look = Vector3.new(spot.LookVector.X, 0, spot.LookVector.Z)
	look = if look.Magnitude > 0.01 then look.Unit else Vector3.new(0, 0, -1)
	for _, turn in TURNS do -- (the front first, at any of the gaps: past a counter beats beside them)
		for _, gap in GAPS do
			local dir = CFrame.Angles(0, math.rad(turn), 0):VectorToWorldSpace(look)
			local p = feet + dir * gap
			local down = workspace:Raycast(p + Vector3.new(0, 3, 0), Vector3.new(0, -6, 0), params)
			if down and math.abs(down.Position.Y - feet.Y) <= LEVEL then
				local room = true
				for _, part in workspace:GetPartBoundsInBox(CFrame.new(down.Position + Vector3.new(0, 3.2, 0)), Vector3.new(2.2, 5, 2.2), overlap) do
					if part.CanCollide then
						room = false
						break
					end
				end
				if room then
					local a = feet + Vector3.new(0, EYE, 0)
					local b = down.Position + Vector3.new(0, EYE, 0)
					if not workspace:Raycast(a, b - a, params) then
						return down.Position
					end
				end
			end
		end
	end
	return nil
end

function HeistDevService:Start()
	local RunService = game:GetService("RunService")
	if not RunService:IsStudio() then
		return
	end
	local ReplicatedStorage = game:GetService("ReplicatedStorage")
	local ServerScriptService = game:GetService("ServerScriptService")
	local missions = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Missions")
	local Config = require(missions:WaitForChild("Config") :: ModuleScript) :: any
	local Places = require(missions:WaitForChild("Places") :: ModuleScript) :: any
	local okCS, CharacterService = pcall(function()
		return require(ServerScriptService:WaitForChild("Services"):WaitForChild("CharacterService") :: ModuleScript) :: any
	end)

	local remote = Instance.new("RemoteEvent")
	remote.Name = "HeistDevTeleport"
	remote.Parent = ReplicatedStorage

	remote.OnServerEvent:Connect(function(player: Player, id: any)
		if type(id) ~= "string" then
			return
		end
		local person = Config.People[id]
		local spot = person and Places.Spots[person.spot]
		if not spot then
			return
		end
		local char = player.Character
		local root = char and char:FindFirstChild("HumanoidRootPart")
		if not (char and root) then
			return
		end
		local cf = spot.cf :: CFrame
		local feet = cf.Position
		local fallback = feet + Vector3.new(cf.LookVector.X, 0, cf.LookVector.Z).Unit * 5
		local stand = HeistDevService.standPoint(cf) or fallback
		local at = CFrame.lookAt(stand + Vector3.new(0, 3, 0), Vector3.new(feet.X, stand.Y + 3, feet.Z))
		local hum = char:FindFirstChildOfClass("Humanoid")
		if hum and hum.SeatPart and okCS and CharacterService and CharacterService.unseat then
			CharacterService:unseat(player, at)
			return
		end
		char:PivotTo(at)
		if root:IsA("BasePart") then
			root.AssemblyLinearVelocity = Vector3.zero
		end
	end)
end

return HeistDevService
