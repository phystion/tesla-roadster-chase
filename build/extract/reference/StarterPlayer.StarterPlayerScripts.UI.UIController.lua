--!strict
-- UIController: the only thing that decides which screen is up. It works out a
-- phase from Store state every frame (title menu, walking the lobby, driving,
-- doing makeup, at the show) and opens that phase's screens, closing the rest.
-- Overlays (toasts, tutorial bubbles, ride banners, menu panels) manage
-- themselves on top of whatever phase is showing.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local GuiService = game:GetService("GuiService")

local Store = require(script.Parent.Store)

local player = Players.LocalPlayer

local UIController = {}

local PHASE_SCREENS: { [string]: { string } } = {
	loading = {},
	tutorial = {},
	title = { "TitleScreen" },
	lobby = { "LobbyHud" },
	drive = { "DriveHud" },
	makeup = { "MakeupScreen" },
	show = { "ShowScreen" },
}

local screens: { [string]: any } = {}
local phase = ""

local function computePhase(): string
	if Store.get("showActive") then
		return "show"
	end
	local role = Store.get("role")
	if role == "Driver" then
		return "drive"
	elseif role == "Artist" then
		return "makeup"
	end
	if player:GetAttribute("InTutorial") then
		return "tutorial"
	end
	if player:GetAttribute("TutorialDone") ~= true then
		return "loading"
	end
	if Store.get("titleOpen") then
		return "title"
	end
	return "lobby"
end

local NO_WALK = { title = true, makeup = true, show = true, loading = true }
-- Roblox's thumbstick + jump button only while you can actually walk; anywhere else
-- they sit on top of the pedals, the mirror or the menus and swallow touches.
local TOUCH_CONTROLS = { lobby = true, tutorial = true }

-- walking on/off: menus, makeup and the show keep your character from wandering
-- off. The client owns its character, so zeroing its own walk speed and jump is
-- enough (and allowed); the server can still walk you down the runway.
local walking = true
local saved = { speed = 16, jump = 7.2, power = 50 }

local function applyWalk(hum: Humanoid)
	if walking then
		hum.WalkSpeed = saved.speed
		hum.JumpHeight = saved.jump
		hum.JumpPower = saved.power
	else
		if hum.WalkSpeed > 0 then
			saved.speed = hum.WalkSpeed
		end
		if hum.JumpHeight > 0 then
			saved.jump = hum.JumpHeight
		end
		if hum.JumpPower > 0 then
			saved.power = hum.JumpPower
		end
		hum.WalkSpeed = 0
		hum.JumpHeight = 0
		hum.JumpPower = 0
	end
end

local function setControls(on: boolean)
	walking = on
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if hum then
		applyWalk(hum)
	end
end

local function apply(newPhase: string)
	local old = phase
	phase = newPhase
	local keep: { [string]: boolean } = {}
	for _, name in PHASE_SCREENS[newPhase] or {} do
		keep[name] = true
	end
	for _, name in PHASE_SCREENS[old] or {} do
		if not keep[name] and screens[name] then
			screens[name]:Close()
		end
	end
	for name in keep do
		if screens[name] then
			screens[name]:Open()
		end
	end
	setControls(not NO_WALK[newPhase])
	pcall(function()
		GuiService.TouchControlsEnabled = TOUCH_CONTROLS[newPhase] == true
	end)
	Store.set("phase", newPhase)
end

function UIController:Init() end

function UIController:Start()
	for _, list in PHASE_SCREENS do
		for _, name in list do
			if not screens[name] then
				local m = script.Parent:FindFirstChild(name)
				if m then
					screens[name] = require(m :: ModuleScript)
				end
			end
		end
	end
	player.CharacterAdded:Connect(function(char)
		local hum = char:WaitForChild("Humanoid", 10) :: Humanoid?
		if hum and not walking then
			applyWalk(hum)
		end
	end)
	RunService.Heartbeat:Connect(function()
		local p = computePhase()
		if p ~= phase then
			apply(p)
		end
	end)
end

function UIController:Phase(): string
	return phase
end

return UIController
