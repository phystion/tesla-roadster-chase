--!strict
-- RoadsterKit Loader: the Tesla Roadster as one drop-in folder. Put the RoadsterKit folder into ServerScriptService
-- and press Play: every player spawns seated in the Roadster and drives it as in Tesla Roadster Chase.
-- Nothing else needs to be installed: when the game starts this script puts the kit's pieces where they must be
-- (all of it at run time only; the saved place holds nothing of the kit but this folder):
--   RoadsterKit.Shared     -> a copy at ReplicatedStorage.Shared            (the chassis, configs, remotes' names)
--   RoadsterKit.Client     -> a copy at ReplicatedStorage.RoadsterKitClient (its Bootstrap runs on every client)
--   RoadsterKit.Materials  -> copies in MaterialService.RoadsterCar         (the car's three paint / carbon / chrome variants)
--   RoadsterKit.Server.Bootstrap switched on (the car's server: spawning, seating, world rules)
-- Settings: attributes on this folder (see Shared/KitSettings). Spawn: a part named RoadsterSpawn in Workspace.
-- It refuses to run in the real game (it IS that game's car), and where the place already uses one of the names the
-- chassis needs; the reason is printed in the Output.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local MaterialService = game:GetService("MaterialService")
local RunService = game:GetService("RunService")

local kit = script.Parent :: Instance
local REAL_GAME = 122379697375766

local function refuse(why: string)
	warn("[RoadsterKit] not started: " .. why)
	kit:SetAttribute("KitState", "refused: " .. why)
end

if not RunService:IsRunning() then
	return
end
if kit:GetAttribute("KitState") == "running" then
	return
end

-- 1. never inside Tesla Roadster Chase itself
local services = ServerScriptService:FindFirstChild("Services")
if game.PlaceId == REAL_GAME or ReplicatedStorage:FindFirstChild("RoadsterEscape")
	or (services and services:FindFirstChild("VehicleService") and not services:IsDescendantOf(kit)) then
	refuse("this place is Tesla Roadster Chase itself (or a copy of it); the kit is for other maps")
	return
end

-- 2. names the chassis' own modules look up by name: the place must not already use them
local clashes = {}
for _, spec in { { ReplicatedStorage, "Shared" }, { ReplicatedStorage, "Remotes" }, { ReplicatedStorage, "RoadsterKitClient" }, { workspace, "Cars" }, { workspace, "RideAssist" } } do
	local parent, name = spec[1] :: Instance, spec[2] :: string
	if parent:FindFirstChild(name) then
		table.insert(clashes, parent.Name .. "." .. name)
	end
end
if #clashes > 0 then
	refuse("this place already has " .. table.concat(clashes, ", ") .. " (the car's modules use those names: rename the place's own)")
	return
end
for _, name in { "Shared", "Client", "Server" } do
	if not kit:FindFirstChild(name) then
		refuse("the RoadsterKit folder is incomplete (no " .. name .. ")")
		return
	end
end

-- 3. deploy
local shared = (kit :: any).Shared:Clone()
shared.Name = "Shared"
shared:SetAttribute("RoadsterKit", true)
shared:SetAttribute("KitInstances", #shared:GetDescendants()) -- (the client Bootstrap waits for all of them)
shared.Parent = ReplicatedStorage
local KitSettings = require(shared:WaitForChild("KitSettings")) :: any
KitSettings.publish(kit)
-- (a setting changed on the kit folder while the game runs is passed on)
kit.AttributeChanged:Connect(function(name: string)
	if KitSettings.Defaults[name] ~= nil or KitSettings.Overrides[name] ~= nil then
		KitSettings.publish(kit)
	end
end)

local mats = kit:FindFirstChild("Materials")
if mats then
	local folder = MaterialService:FindFirstChild("RoadsterCar")
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = "RoadsterCar"
		folder.Parent = MaterialService
	end
	for _, v in mats:GetChildren() do
		if not MaterialService:FindFirstChild(v.Name, true) then
			v:Clone().Parent = folder
		end
	end
end

local client = (kit :: any).Client:Clone()
client.Name = "RoadsterKitClient"
client:SetAttribute("RoadsterKit", true)
client:SetAttribute("KitInstances", #client:GetDescendants())
local clientBoot = client:FindFirstChild("Bootstrap")
client.Parent = ReplicatedStorage
if clientBoot and clientBoot:IsA("BaseScript") then
	clientBoot.Enabled = true -- (Script, RunContext Client: runs on every client, also ones already in)
end

kit:SetAttribute("KitState", "running")
local serverBoot = (kit :: any).Server:FindFirstChild("Bootstrap")
if serverBoot and serverBoot:IsA("BaseScript") then
	serverBoot.Enabled = true
end
