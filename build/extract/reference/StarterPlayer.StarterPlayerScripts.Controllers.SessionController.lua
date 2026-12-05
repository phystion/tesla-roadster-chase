--!strict
-- SessionController: turns what the server says into Store state. Every
-- remote the UI depends on lands here once, so screens never listen to Net
-- themselves for state (only for one-off effects).
--
-- Store keys: profile, crew, lobby, invite, match, arrival, show, showActive,
-- tutorial, car, role, titleOpen

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CollectionService = game:GetService("CollectionService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared.Net)

local Store = require(script.Parent.Parent.UI.Store)

local player = Players.LocalPlayer

local SessionController = {}

local function findMyCar(): (Model?, string?)
	for _, m in CollectionService:GetTagged("GlamCar") do
		if m:IsA("Model") and m:IsDescendantOf(workspace) then
			if m:GetAttribute("DriverUserId") == player.UserId then
				return m, "Driver"
			elseif m:GetAttribute("ArtistUserId") == player.UserId then
				return m, "Artist"
			end
		end
	end
	return nil, nil
end

function SessionController:Init()
	Store.set("titleOpen", false)
	Store.set("showActive", false)
end

function SessionController:Start()
	Net.listen("ProfileUpdate", function(snap)
		Store.set("profile", snap)
	end)
	Net.listen("CrewUpdate", function(snap)
		Store.set("crew", snap)
	end)
	Net.listen("LobbyState", function(state)
		Store.set("lobby", state)
	end)
	Net.listen("InviteReceived", function(info)
		Store.set("invite", info)
	end)
	Net.listen("MatchEvent", function(kind, data)
		Store.set("match", { kind = kind, data = data, at = os.clock() })
		if kind == "Ended" then
			Store.set("titleOpen", true)
		end
	end)
	Net.listen("Arrival", function(info)
		Store.set("arrival", info)
	end)
	Net.listen("ShowEvent", function(kind, data)
		if kind == "Begin" then
			Store.set("showActive", true)
		elseif kind == "End" then
			Store.set("showActive", false)
		end
		Store.set("show", { kind = kind, data = data, at = os.clock() })
	end)
	Net.listen("TutorialEvent", function(step, data)
		Store.set("tutorial", { step = step, data = data, at = os.clock() })
		if step == "done" then
			Store.set("titleOpen", true)
		end
	end)

	task.spawn(function()
		local snap = Net.invoke("GetProfile")
		if snap and not Store.get("profile") then
			Store.set("profile", snap)
		end
	end)

	-- returning players open on the title screen; new players start in the tutorial
	task.spawn(function()
		while player:GetAttribute("TutorialDone") == nil do
			player:GetAttributeChangedSignal("TutorialDone"):Wait()
		end
		if player:GetAttribute("TutorialDone") == true and not player:GetAttribute("InTutorial") then
			Store.set("titleOpen", true)
		end
	end)

	local acc = 0
	RunService.Heartbeat:Connect(function(dt)
		acc += dt
		if acc < 0.1 then
			return
		end
		acc = 0
		local car, role = findMyCar()
		Store.set("car", car)
		Store.set("role", role)
	end)
end

return SessionController
