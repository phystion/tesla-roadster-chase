--!strict
-- IntroTestService: each joining player's arm of the join-flow test (Shared/IntroTest), from the
-- experience config key IntroTest.ConfigKey and the Creator Hub Experiment running on it (2026-10-28;
-- it replaced a per-server JobId split the same day).
--   PlayerAdded: ConfigService:GetConfigForPlayerAsync(player):GetValue(ConfigKey) (the GetValue call
--   enrolls the player in a running experiment) -> player attribute IntroArm = "Intro" | "Direct".
--   No key yet, the config down, or slower than IntroTest.Wait s: "Intro" (the old flow), and GetValue
--   is never called after that deadline, so a player whose client already chose the menu is not
--   enrolled in the variant they did not see.
--   Studio: this module's attribute ForceArm ("Direct" | "Intro", set in edit mode before Play) =
--   ConfigService:SetTestingValue(ConfigKey, ForceArm == "Intro") for the session (also used directly
--   if the config can't load in Studio).
--   Custom events (CustomField03 = the arm): "IntroArmJoin" once the profile loads (value 1,
--   CustomField02 = "New" while the tutorial is still to do, else "Returning") and "IntroArmMinutes" on
--   leaving (value = minutes in this server). TutorialService tags the onboarding funnel and its
--   events; ShopService logs "IntroArmRobux" per purchase.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local AnalyticsService = game:GetService("AnalyticsService")
local ConfigService = game:GetService("ConfigService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local IntroTest = require(Shared.IntroTest)
local DataService = require(script.Parent.DataService)

local IntroTestService = {}
IntroTestService.log = {} -- Studio: { {userId, event, value, arm} } of every event sent; and arms
IntroTestService.arms = {} -- Studio: { [userId] = { arm, source, seconds } }

local joinedAt: { [Player]: number } = {}

local function logEvent(player: Player, name: string, value: number, fields: { [string]: any })
	pcall(function()
		AnalyticsService:LogCustomEvent(player, name, value, fields)
	end)
	if RunService:IsStudio() then
		table.insert(IntroTestService.log, { player.UserId, name, value, fields[IntroTest.Field] })
	end
end

local function forced(): string?
	if not RunService:IsStudio() then
		return nil
	end
	local f = script:GetAttribute("ForceArm")
	return if f == "Direct" or f == "Intro" then f else nil
end

-- The player's arm from their config snapshot, within IntroTest.Wait s.
local function assign(player: Player)
	local t0 = os.clock()
	local arm, source = "Intro", "default"
	local settled = false
	task.spawn(function()
		local ok, snap = pcall(function()
			return ConfigService:GetConfigForPlayerAsync(player)
		end)
		if settled then
			return -- past the deadline: keep the default, never enroll
		end
		if ok and snap then
			local okV, v = pcall(function()
				return (snap :: any):GetValue(IntroTest.ConfigKey)
			end)
			if okV then
				arm, source = IntroTest.armOf(v), if v == nil then "no key" else "config"
			end
		elseif forced() then
			arm, source = forced() :: string, "ForceArm"
		end
		settled = true
	end)
	while not settled and os.clock() - t0 < IntroTest.Wait do
		task.wait(0.05)
	end
	if not settled then
		settled = true
		source = "timeout"
	end
	if player.Parent == Players then
		player:SetAttribute(IntroTest.Attribute, arm)
	end
	if RunService:IsStudio() then
		IntroTestService.arms[player.UserId] = { arm, source, math.floor((os.clock() - t0) * 100) / 100 }
	end
end

function IntroTestService:Init()
	local f = forced()
	if f then
		pcall(function()
			ConfigService:SetTestingValue(IntroTest.ConfigKey, f == "Intro")
		end)
	end
end

function IntroTestService:Start()
	Players.PlayerAdded:Connect(function(player)
		task.spawn(assign, player)
	end)
	for _, player in Players:GetPlayers() do
		if not IntroTest.arm(player) then
			task.spawn(assign, player)
		end
	end
	DataService:OnProfileReady(function(player: Player, profile: any)
		joinedAt[player] = os.clock()
		local t = type(profile) == "table" and profile.tutorial
		local fresh = type(t) == "table" and t.done ~= true
		IntroTest.waitArm(player)
		logEvent(player, "IntroArmJoin", 1, IntroTest.fields(player, {
			[Enum.AnalyticsCustomFieldKeys.CustomField02.Name] = if fresh then "New" else "Returning",
		}))
	end)
	Players.PlayerRemoving:Connect(function(player)
		local t0 = joinedAt[player]
		joinedAt[player] = nil
		if t0 then
			logEvent(player, "IntroArmMinutes", math.floor((os.clock() - t0) / 6 + 0.5) / 10, IntroTest.fields(player))
		end
	end)
end

return IntroTestService
