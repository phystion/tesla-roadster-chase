local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local Players = game:GetService("Players")
local PhysicsService = game:GetService("PhysicsService")

local playerCollisionGroupName = "P&V"
PhysicsService:RegisterCollisionGroup(playerCollisionGroupName)
PhysicsService:CollisionGroupSetCollidable(playerCollisionGroupName, playerCollisionGroupName, false)

local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local Modules = ReplicatedStorage:WaitForChild("Modules")
local vehicles = ServerStorage:WaitForChild("Vehicles")

Players.PlayerAdded:Connect(function(plr)
	plr.CharacterAdded:Connect(function(character)
		if character then
			for _, part in pairs(character:GetChildren()) do
				if part:IsA("BasePart") then
					part.CollisionGroup = playerCollisionGroupName
				end
			end
			character.Humanoid.Died:Connect(function()
				if workspace.Spawned:FindFirstChild(plr.Name.."'s Vehicle") then
					workspace.Spawned:FindFirstChild(plr.Name.."'s Vehicle"):Destroy()
				end
			end)
		end
	end)
end)

Players.PlayerRemoving:Connect(function(plr)
	if workspace.Spawned:FindFirstChild(plr.Name.."'s Vehicle") then
		workspace.Spawned:FindFirstChild(plr.Name.."'s Vehicle"):Destroy()
	end
end)

Remotes.SpawnVehicle.OnServerEvent:Connect(function(plr, vehicleName)
	local vehicle = vehicles:FindFirstChild(vehicleName)
	if not vehicle then return end
	
	if workspace.Spawned:FindFirstChild(plr.Name.."'s Vehicle") then
		workspace.Spawned:FindFirstChild(plr.Name.."'s Vehicle"):Destroy()
	end
	local hrp = plr.Character.HumanoidRootPart
	
	local clone = vehicle:Clone()
	local rightDir = hrp.CFrame.RightVector
	local offsetPosition = hrp.Position + rightDir * (2 + 2)
	clone.Parent = workspace.Spawned
	clone:MoveTo(offsetPosition)
	
	for _, part in pairs(clone:GetDescendants()) do
		if part:IsA("BasePart") then
			part.CollisionGroup = playerCollisionGroupName
		end
	end
	
	clone:SetAttribute("CarRealName", clone.Name)
	clone.Name = plr.Name.."'s Vehicle"
end)