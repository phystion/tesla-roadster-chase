local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")

local UI = script.Parent
local VehiclesFrame = UI.VehiclesFrame
local VehiclesScroller = VehiclesFrame.Vehicles

local player = Players.LocalPlayer

local vehicleConfig = {
	{Button = VehiclesScroller["S14"], 	   Vehicle = "S14"},
	{Button = VehiclesScroller["Skyline"], Vehicle = "Skyline"},
	{Button = VehiclesScroller["240SX"],   Vehicle = "240SX"},
}

for _, config in ipairs(vehicleConfig) do
	config.Button.MouseButton1Click:Connect(function()
		Remotes.SpawnVehicle:FireServer(config.Vehicle)
		VehiclesFrame.Visible = false
	end)
end