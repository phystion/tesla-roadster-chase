--!strict
-- EventPromptController (2026-11-03, user: "in game when someone re-joins the game, prompt them with
-- "7977781329217585726" event, thats after they click play into game. For first time players dont prompt them until
-- 1.5s after they claim the play 10 minutes quest."). Roblox's own RSVP window for ProgressConfig.EventRsvp, at most once
-- per join:
--   * A player who has played before this join (the mission claimed, or EventRsvp.PlayedBefore s of play on this join's
--     first profile; a return visit short of 10 minutes counts since 2026-11-04): AfterPlay s after the world opens on
--     PLAY. After the premiere if one plays; the Direct arm has no PLAY, so as its world opens.
--   * A first visit: nothing at PLAY, AfterClaim s after the mission's claim.
--   * Never over the tutorial: while the profile's tutorial is unfinished (a rejoin resumes it) or its last card is up,
--     and while the menu, the garage or the premiere is up, the prompt waits, then shows.
--   * Only to a player who hasn't answered (RsvpStatus None): Going / NotGoing are never asked again. Closing the window
--     leaves None, so the next join asks again.
--   * Both calls error once the event has started: nothing shows, one line in the console.
-- No server part: the claim is read from the Profile push (the same one the QUESTS panel's check comes from).
-- Tests: EventPromptController.state(); .api holds the two SocialService calls, for a spy.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SocialService = game:GetService("SocialService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared.Net)
local ProgressConfig = require(Shared:WaitForChild("ProgressConfig"))

local player = Players.LocalPlayer
local CFG: any = ProgressConfig.EventRsvp

local EventPromptController = {}

EventPromptController.api = {
	status = function(id: string): any
		return SocialService:GetEventRsvpStatusAsync(id)
	end,
	prompt = function(id: string): any
		return SocialService:PromptRsvpToEventAsync(id)
	end,
}

local UI: any = nil
local profile: any = nil
local wasClaimed: boolean? = nil -- nil until the first profile: only a change seen after it is a claim
local playSeen = false -- this join's first time in the world has been judged
local returning: boolean? = nil -- nil until this join's first profile: what that has was played before this join
local report: any = { calls = 0 } -- armed = "play" | "claim", armedAt, status, promptedAt, result (os.clock times)

local function missionDef(): any
	for _, def in ProgressConfig.Starter do
		if CFG and def.id == CFG.mission then
			return def
		end
	end
	return nil
end
local MISSION = missionDef()

local function claimed(p: any): boolean
	local st = p.starter
	return type(st) == "table" and type(st.claimed) == "table" and st.claimed[MISSION.id] == true
end

local function playedBefore(p: any): boolean
	if claimed(p) then
		return true
	end
	local seconds = if type(p.life) == "table" then tonumber(p.life[MISSION.metric]) else nil
	return seconds ~= nil and seconds >= CFG.PlayedBefore
end

local function inWorld(): boolean
	local mode = player:GetAttribute("ClientMode")
	return player:GetAttribute("MenuReady") == true and (mode == "OnFoot" or mode == "Driving")
end

local function tutorialOn(): boolean
	local t = type(profile) == "table" and profile.tutorial
	if type(t) == "table" and t.done ~= true then
		return true
	end
	-- done is sent as "You're ready!" goes up: the card stays 3 s more
	local ok, state = pcall(function()
		return require(script.Parent:FindFirstChild("TutorialController") :: any).state()
	end)
	return ok and type(state) == "table" and state.running == true
end

-- Once per join: the status is asked at once, so its wait doesn't push the window past the delay.
local function arm(delay: number, why: string)
	if report.armed then
		return
	end
	report.armed = why
	local t0 = os.clock()
	report.armedAt = t0
	task.spawn(function()
		local ok, status = pcall(EventPromptController.api.status, CFG.id)
		report.status = tostring(status)
		local left = t0 + delay - os.clock()
		if left > 0 then
			task.wait(left)
		end
		if not ok then
			warn("[EventPromptController] status:", status)
			return
		end
		if status ~= Enum.RsvpStatus.None then
			return
		end
		while not inWorld() or tutorialOn() do
			task.wait(0.25)
		end
		report.calls += 1
		report.promptedAt = os.clock()
		local okP, result = pcall(EventPromptController.api.prompt, CFG.id)
		report.result = tostring(result)
		if not okP then
			warn("[EventPromptController] prompt:", result)
		end
	end)
end

local function look()
	if not profile and UI and UI.gotProfile then
		profile = UI.profile -- it came before the listener below
	end
	if not profile then
		return
	end
	if returning == nil then
		returning = playedBefore(profile)
	end
	local now = claimed(profile)
	if wasClaimed == false and now then
		arm(CFG.AfterClaim, "claim")
	end
	wasClaimed = now
	if not playSeen and inWorld() then
		playSeen = true
		if returning then
			arm(CFG.AfterPlay, "play")
		end
	end
end

function EventPromptController.state(): any
	return report
end

function EventPromptController:Init() end

function EventPromptController:Start()
	if not CFG or not MISSION then
		return
	end
	local ok, mod = pcall(function()
		return require(script.Parent.Parent:WaitForChild("UI"):WaitForChild("UIController") :: any)
	end)
	UI = if ok then mod else nil
	Net.listen("Profile", function(data)
		if type(data) == "table" then
			profile = data
			look()
		end
	end)
	player:GetAttributeChangedSignal("ClientMode"):Connect(look)
	player:GetAttributeChangedSignal("MenuReady"):Connect(look)
	look()
end

return EventPromptController
