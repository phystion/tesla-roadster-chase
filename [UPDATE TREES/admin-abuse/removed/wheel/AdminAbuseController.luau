--!strict
-- AdminAbuseController: the client side of Admin Abuse. Listens to the server (ReplicatedStorage.AdminAbuseState attributes, the
-- AdminAbuse remote) and hands out the work: announcements, the countdown and the $ timer (UI/AdminBanner), the wheel
-- (UI/AdminWheel), Roblox's RSVP window for a prompted event, the admin's panel (UI/AdminAbusePanel), the film
-- (Shared/AdminAbuse/CineDirector). Tests: AdminAbuseController.debug*.
--
-- Who gets the film: anyone in the world (Driving, OnFoot) as it starts. A player in the menu, the garage or still in the tutorial
-- isn't pulled out of it (told to the server at once, so they're never held still) and still gets the wheel's rewards.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SocialService = game:GetService("SocialService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Net"))
local AA = Shared:WaitForChild("AdminAbuse")
local Config = require(AA:WaitForChild("Config"))
local State = require(AA:WaitForChild("State"))

local Controller = {}

local player = Players.LocalPlayer
local Banner: any = nil
local Wheel: any = nil
local Panel: any = nil
local director: any = nil
local shownWheel = ""
local shownCine = ""

-- The two SocialService calls (tests put a spy here; the real window is on the real account: never click it).
Controller.api = {
	status = function(id: string): any
		return SocialService:GetEventRsvpStatusAsync(id)
	end,
	prompt = function(id: string): any
		return SocialService:PromptRsvpToEventAsync(id)
	end,
}
Controller.last = {} :: { [string]: any }

local function inWorld(): boolean
	local mode = player:GetAttribute("ClientMode")
	return mode == "Driving" or mode == "OnFoot"
end

-- Nobody who already answered is asked again; held while the film's on (Roblox's window would sit over it).
local function promptRsvp(id: string)
	task.spawn(function()
		local ok, status = pcall(Controller.api.status, id)
		Controller.last.rsvpStatus = tostring(status)
		if ok and status ~= Enum.RsvpStatus.None then
			return
		end
		if not ok then
			warn("[AdminAbuse] event status:", status)
			return
		end
		while player:GetAttribute("ClientMode") == "AdminCine" do
			task.wait(0.25)
		end
		local okP, err = pcall(Controller.api.prompt, id)
		Controller.last.rsvpPrompted = true
		if not okP then
			warn("[AdminAbuse] event prompt:", err)
		end
	end)
end

local function onWheel()
	local id, slice, start = State.get("WheelId"), State.get("WheelSlice"), State.get("WheelStart")
	if type(id) ~= "string" or id == "" or id == shownWheel or type(slice) ~= "string" or type(start) ~= "number" then
		return
	end
	shownWheel = id
	Controller.last.wheel = { id = id, slice = slice, start = start }
	Wheel.play(slice, start)
end

local function onCine()
	local id, start = State.get("CineId"), State.get("CineStart")
	if type(id) ~= "string" then
		return
	end
	if id == "" then
		if director then
			director:stop()
		end
		shownCine = ""
		return
	end
	if id == shownCine or type(start) ~= "number" then
		return
	end
	shownCine = id
	Controller.last.cine = { id = id, start = start }
	-- a late joiner or someone in a menu: not this time
	if not inWorld() or player:GetAttribute("TutorialActive") == true or start - workspace:GetServerTimeNow() < 0.5 then
		Controller.last.cineSkipped = player:GetAttribute("ClientMode")
		Net.send("AdminCine", "skip", id)
		return
	end
	local Director = require(AA:WaitForChild("CineDirector"))
	local d = Director.new({
		id = id, start = start,
		onDone = function()
			if director and director.id == id then
				director = nil
			end
		end,
	})
	director = d
	Controller.director = d
	task.spawn(function()
		local ok, err = pcall(d.run, d)
		if not ok then
			warn("[AdminAbuse] film:", err)
			pcall(d.restore, d)
		end
	end)
end

function Controller:Init() end

function Controller:Start()
	Banner = require(player.PlayerScripts:WaitForChild("UI"):WaitForChild("AdminBanner"))
	Wheel = require(player.PlayerScripts.UI:WaitForChild("AdminWheel"))
	Panel = require(player.PlayerScripts.UI:WaitForChild("AdminAbusePanel"))
	Controller.Banner, Controller.Wheel, Controller.Panel = Banner, Wheel, Panel
	Wheel.preload()
	Net.listen("AdminAbuse", function(kind: any, data: any)
		if kind == "message" and type(data) == "table" then
			Banner.announce(data.byId, data.by, data.text)
		elseif kind == "rsvp" and type(data) == "string" and data:match("^%d+$") then
			promptRsvp(data)
		elseif kind == "paid" and type(data) == "table" then
			Controller.last.paid = data
		end
	end)
	local folder = ReplicatedStorage:WaitForChild(State.FolderName, 30)
	if not folder then
		warn("[AdminAbuse] no state folder")
		return
	end
	folder:GetAttributeChangedSignal("WheelId"):Connect(onWheel)
	folder:GetAttributeChangedSignal("CineId"):Connect(onCine)
	local function maybeAdmin()
		if player:GetAttribute("AdminAbuseAdmin") == true then
			Panel.mount()
		end
	end
	player:GetAttributeChangedSignal("AdminAbuseAdmin"):Connect(maybeAdmin)
	maybeAdmin()
	-- a wheel already running as I joined
	onWheel()
	local acc = 0
	RunService.Heartbeat:Connect(function(dt)
		acc += dt
		if acc >= 0.25 then
			acc = 0
			local ok, err = pcall(Banner.step)
			if not ok then
				warn("[AdminAbuse] banner:", err)
			end
		end
	end)
end

return Controller
