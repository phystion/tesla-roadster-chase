--!nonstrict
-- ContentBot (LocalScript, CONTENT PLACE ONLY: StarterPlayerScripts.ContentBot of Content_place.rbxl,
-- never src/ or the live game): starts the content bot's client side (Core) and its panel once the
-- game's own Bootstrap has its controllers running. Source: content\Client\ on disk.
local Players = game:GetService("Players")

local player = Players.LocalPlayer
local PS = player:WaitForChild("PlayerScripts")
local Controllers = PS:WaitForChild("Controllers")

-- MenuController publishes ClientMode once the game's controllers have started
while player:GetAttribute("ClientMode") == nil do
	task.wait(0.25)
end

local controllers = {
	Drive = require(Controllers:WaitForChild("DriveController")),
	Traffic = require(Controllers:WaitForChild("TrafficController")),
	Settings = require(Controllers:WaitForChild("SettingsController")),
	Tutorial = require(Controllers:WaitForChild("TutorialController")),
	EngineSound = require(Controllers:WaitForChild("EngineSoundController")),
}

local Core = require(script:WaitForChild("Core"))
Core.init(controllers)
local Takes = require(script:WaitForChild("Takes"))
Takes.init(controllers, Core)
local AutoWeave = require(script:WaitForChild("AutoWeave"))
AutoWeave.init(controllers, require(script:WaitForChild("LeadDrive")))
require(script:WaitForChild("Panel")).new(Core, controllers, Takes, AutoWeave)
