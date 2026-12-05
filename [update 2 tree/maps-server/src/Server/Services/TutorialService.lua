--!strict
-- TutorialService: the server side of the first-time tutorial (Client/Controllers/TutorialController).
--   profile.tutorial = { step = <STEPS id>, done = bool, f = last funnel step logged } (old
--   profiles may still carry gift / hint from the removed crate parts: dropped on load)
--   (own sanitizer via DataService:addSanitizer, no DataService edit). Who gets it:
--     * a stored profile that already has the field keeps it;
--     * a stored profile WITHOUT it (it predates the tutorial) gets done = true when it shows any
--       play: the intro seen (tutorialDone), cash, chases, upgrades, owned items, claimed starter
--       missions or lifetime totals. A blank one (a new player's first save) gets the tutorial;
--     * a profile that never came from the store (Studio without a DataStore; a live load that
--       failed into a temporary session) gets it only in Studio, so a DataStore outage never
--       shows it to an existing player.
--   Remote: the existing TutorialStep(string) (DataService handles "done" = the intro flag):
--     "t:<step>"        progress (forward only)
--     "t:done" / "t:skip"   finished for good
--     "t:play" (PLAY pressed in the lobby) / "t:cut" | "t:cutskip" (the intro ended, finished or
--                       skipped) / "t:entered" / "t:chase" / "t:busted" / "t:incar" / "t:claimed" (the
--                       quest claimed) / "t:shopopen" / "t:jets" (JETS level 1 bought)   funnel pings
--     "t:claim"         the quest step started: ProgressionService:tutorialCredit
-- ONBOARDING FUNNEL (user: "then add a funnel for tutorial"): AnalyticsService
--   :LogOnboardingFunnelStepEvent, only for players who get the tutorial, each step once per
--   profile and in order (profile.tutorial.f = last step logged; a later step implies the ones
--   between, as Roblox counts skipped steps as completed). The client can only move it forward
--   by at most MAX_JUMP steps at a time, and the steps the server can check are checked (seated
--   in the car, police mode on, a chase on record, back in the car). Skip = custom event "TutorialSkipped" (value =
--   last funnel step, CustomField01 = its name); a skipped intro also logs "IntroSkipped".
--   Steps: see TutorialService.FUNNEL. Creator Dashboard: Analytics > Funnels > Onboarding
--   (custom events: Analytics > Custom Events). Every funnel step and custom event here carries
--   IntroTest.fields(player) (CustomField03 = the player's join-flow arm, "Intro" | "Direct"; 2026-10-28):
--   a funnel is split by its first step's fields, so "Joined" waits for the arm. Direct players
--   have no menu and no premiere: their players go 1 -> 4 (GoToCar) and Roblox counts 2-3 as done.
--   2026-10-23: DRIVE MODES -> CHANGE VIEW BACK (step 9, was "DriveModes"); QUESTS, SHOP and the
--   ENGINE spotlight left the sequence; BACK TO CAR came in after the bust (the funnel went from
--   16 to 14 steps; the SHOP has no tutorial at all, user: "when player opens shop, dont have any
--   tutorial"). Profiles saved at "mode" resume at "back";
--   profiles saved at quests / shop / tour count as done. (Earlier that day a short "stop after the
--   drive" version shipped in v126 and was reverted; profiles it finished stay done.)
-- Player attribute TutorialActive (server-set, true while the profile's tutorial is not done):
--   Hud hides the CAR button's DESPAWN state and CharacterService refuses DespawnCar meanwhile
--   (coordinator 2026-10-23: a new player tapping DESPAWN mid GO TO CAR lost the car).
-- Player attribute TutorialFly (server-set, 2026-10-24, user: "fly shouldnt run out for the
--   tutorial only part of it"): on from the FLY step's "t:fly" until the next step (or done /
--   skip / declined), once per server session, at most FLY_CAP s; VehicleService and
--   DriveController skip the FLY meter's drain while it is set.
-- "t:declined" (user: "if player choses no poliece stop prompting them again ... dont say tutorial
--   complete"): NO POLICE picked in the police step = the tutorial ends quietly, done for good, no
--   Done funnel step; custom event "TutorialPoliceDeclined" (value = last funnel step).
-- API: TutorialService:state(player) -> the profile's tutorial table (tests)
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local AnalyticsService = game:GetService("AnalyticsService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared.Net)
local ChaseConfig = require(Shared.ChaseConfig)
local ProgressConfig = require(Shared.ProgressConfig)
local IntroTest = require(Shared.IntroTest)
local DataService = require(script.Parent.DataService)

local TutorialService = {}

-- 2026-10-31 (user: "when player gets caught it prompts them to claim a quest, then to shop, and then to
-- upgrades and makes them upgrade jets"): CLAIM (the QUESTS button, then the tutorial's starter mission,
-- ProgressConfig.tutorialStarter: the chase just played) and UPGRADE (SHOP, opened on UPGRADES, buy JETS
-- level 1) after BACK TO CAR
TutorialService.STEPS = { "car", "enter", "drive", "view", "fly", "back", "radio", "police", "incar", "claim", "upgrade" }
-- old step ids saved by earlier builds -> the step that took their place (2026-10-23: DRIVE MODES
-- became CHANGE VIEW BACK)
local ALIAS: { [string]: string } = { mode = "back" }
-- steps that left the sequence (2026-10-23): a profile saved there counts as done
local REMOVED: { [string]: boolean } = { quests = true, shop = true, tour = true }
local INDEX: { [string]: number } = {}
for i, s in TutorialService.STEPS do
	INDEX[s] = i
end

-- the onboarding funnel, in order (17 steps since 2026-10-31: QuestClaimed / ShopOpened / JetsUpgraded came
-- in before Done, which was step 14)
TutorialService.FUNNEL = {
	"Joined", "PressedPlay", "PassedCutscene", "GoToCar", "EnteredCar", "Drove", "ChangedView", "Flew",
	"ViewBack", "Radio", "PoliceStarted", "Busted", "BackInCar", "QuestClaimed", "ShopOpened", "JetsUpgraded", "Done",
}
local FUNNEL = TutorialService.FUNNEL
local MAX_JUMP = 3
-- client message -> funnel step (reaching a step id means the one before it is done)
local FROM_MSG: { [string]: number } = {
	play = 2, cut = 3, cutskip = 3, car = 4, entered = 5, view = 6, fly = 7, back = 8, radio = 9,
	police = 10, chase = 11, busted = 12, incar = 13, claim = 13, claimed = 14, upgrade = 14, shopopen = 15,
	jets = 16, done = 17,
}
TutorialService.log = {} -- Studio: { {userId, step, name} } of every funnel event sent

local function num(v: any): number
	return if type(v) == "number" and v == v and v > -math.huge and v < math.huge then v else 0
end

local function anyPositive(t: any): boolean
	if type(t) ~= "table" then
		return false
	end
	for _, v in t do
		if num(v) > 0 or v == true then
			return true
		end
	end
	return false
end

-- Did this stored profile (from before the tutorial existed) ever play?
local function played(raw: any): boolean
	if raw.tutorialDone == true or num(raw.cash) > 0 or num(raw.chases) > 0 or num(raw.bestChase) > 0 then
		return true
	end
	if anyPositive(raw.levels) or anyPositive(raw.life) then
		return true
	end
	if type(raw.starter) == "table" and anyPositive(raw.starter.claimed) then
		return true
	end
	if type(raw.owned) == "table" then
		-- more than the free defaults: any category with 2+ owned items
		for _, items in raw.owned do
			if type(items) == "table" then
				local n = 0
				for _, v in items do
					if v == true then
						n += 1
					end
				end
				if n > 1 then
					return true
				end
			end
		end
	end
	return false
end

-- Server checks for the funnel steps it can see for itself.
local function seatedInOwnCar(player: Player): boolean
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local seat = hum and hum.SeatPart
	local cars = workspace:FindFirstChild("Cars")
	local car = cars and cars:FindFirstChild("Roadster_" .. player.UserId)
	return seat ~= nil and car ~= nil and seat:IsDescendantOf(car)
end
local CHECK: { [number]: (Player, any) -> boolean } = {
	[5] = function(player)
		return seatedInOwnCar(player)
	end,
	[11] = function(player)
		local m = player:GetAttribute("PoliceMode")
		local d = if type(m) == "string" then ChaseConfig.Difficulty[m] else nil
		return (d ~= nil and not d.NoPolice) or num(player:GetAttribute("Heat")) > 0
	end,
	[12] = function(_, profile)
		return num(profile.chases) >= 1
	end,
	[13] = function(player)
		return seatedInOwnCar(player)
	end,
	[14] = function(_, profile)
		local _, def = ProgressConfig.tutorialStarter()
		return def ~= nil and type(profile.starter) == "table" and type(profile.starter.claimed) == "table" and profile.starter.claimed[def.id] == true
	end,
	[16] = function(_, profile)
		return type(profile.levels) == "table" and num(profile.levels.Boost) >= 1
	end,
}

local function funnel(player: Player, profile: any, n: number)
	local t = profile.tutorial
	if type(t) ~= "table" or not FUNNEL[n] then
		return
	end
	local f = num(t.f)
	if n <= f or n - f > MAX_JUMP then
		return -- repeats are ignored; a client can't jump ahead
	end
	-- every step the server can check, from the one after f up to n, must hold
	for i = f + 1, n do
		local check = CHECK[i]
		if check and not check(player, profile) then
			return
		end
	end
	t.f = n
	pcall(function()
		AnalyticsService:LogOnboardingFunnelStepEvent(player, n, FUNNEL[n], IntroTest.fields(player))
	end)
	if RunService:IsStudio() then
		table.insert(TutorialService.log, { player.UserId, n, FUNNEL[n] })
	end
end

function TutorialService:state(player: Player): any
	local profile = DataService:get(player)
	return profile and profile.tutorial
end

local FLY_CAP = 120
local flyUsed: { [Player]: boolean } = {}
local function setFly(player: Player, on: boolean)
	if not on then
		player:SetAttribute("TutorialFly", nil)
		return
	end
	if flyUsed[player] then
		return
	end
	flyUsed[player] = true
	player:SetAttribute("TutorialFly", true)
	task.delay(FLY_CAP, function()
		if player.Parent then
			player:SetAttribute("TutorialFly", nil)
		end
	end)
end

local function setActive(player: Player, profile: any)
	local t = type(profile) == "table" and profile.tutorial
	local active = type(t) == "table" and not t.done
	if require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("MapsServer")).off("tutorial") then
		active = false -- ([MAPS] Testing Server: no tutorial)
	end
	player:SetAttribute("TutorialActive", if active then true else nil)
	if not active then
		setFly(player, false)
	end
end

local function joined(player: Player, profile: any)
	local t = type(profile) == "table" and profile.tutorial
	if type(t) == "table" and not t.done then
		IntroTest.waitArm(player) -- step 1's fields decide the funnel's breakdown: tag it with the arm
		funnel(player, profile, 1)
	end
	setActive(player, profile)
end

function TutorialService:Init()
	DataService:addSanitizer(function(profile: any, raw: any)
		local t = type(raw) == "table" and raw.tutorial
		if type(t) == "table" then
			local step = if type(t.step) == "string" then ALIAS[t.step] or t.step else nil
			local removed = step ~= nil and REMOVED[step] == true
			if step == "police" and num(t.f) >= 12 then
				step = "incar" -- busted already: resume at BACK TO CAR
			end
			profile.tutorial = {
				step = if step and INDEX[step] then step elseif removed then "police" else "car",
				done = t.done == true or removed,
				f = math.clamp(math.floor(num(t.f)), 0, #FUNNEL),
			}
		elseif type(raw) == "table" and played(raw) then
			profile.tutorial = { step = "car", done = true, f = 0 }
		else
			profile.tutorial = { step = "car", done = false, f = 0 }
		end
	end)

	Net.on("TutorialStep", function(player: Player, msg: string)
		local profile = DataService:get(player)
		local t = profile and profile.tutorial
		if type(t) ~= "table" or type(msg) ~= "string" then
			return
		end
		if t.done then
			return
		end
		if msg == "done" then
			funnel(player, profile, 3) -- the intro ended (backup for "t:cut"; DataService saves its flag)
			return
		end
		if string.sub(msg, 1, 2) ~= "t:" then
			return
		end
		local what = string.sub(msg, 3)
		what = ALIAS[what] or what
		if what == "declined" then
			if (INDEX[t.step] or 0) < INDEX.police then
				return
			end
			t.done = true
			setActive(player, profile)
			pcall(function()
				AnalyticsService:LogCustomEvent(player, "TutorialPoliceDeclined", num(t.f), IntroTest.fields(player))
			end)
			if RunService:IsStudio() then
				table.insert(TutorialService.log, { player.UserId, -4, "TutorialPoliceDeclined" })
			end
			DataService:push(player)
			return
		end
		if what == "fly" then
			setFly(player, true)
		elseif INDEX[what] and INDEX[what] > INDEX.fly then
			setFly(player, false)
		end
		if what == "claim" then
			-- the quest step: the tutorial's starter mission counts the chase just played (a profile caught
			-- before the mission existed counted nothing; ProgressionService:tutorialCredit needs a catch)
			local m = script.Parent:FindFirstChild("ProgressionService")
			local okPS, PS = pcall(require, m :: any)
			if okPS and type(PS) == "table" and PS.tutorialCredit then
				pcall(PS.tutorialCredit, PS, player)
			end
		end
		if what == "skip" then
			t.done = true
			setActive(player, profile)
			pcall(function()
				local f = num(t.f)
				AnalyticsService:LogCustomEvent(player, "TutorialSkipped", f, IntroTest.fields(player, {
					[Enum.AnalyticsCustomFieldKeys.CustomField01.Name] = FUNNEL[f] or "None",
				}))
			end)
			if RunService:IsStudio() then
				table.insert(TutorialService.log, { player.UserId, -1, "TutorialSkipped@" .. tostring(FUNNEL[num(t.f)]) })
			end
			DataService:push(player)
			return
		end
		if FROM_MSG[what] then
			local before = num(t.f)
			funnel(player, profile, FROM_MSG[what])
			if what == "cutskip" and before < 3 and num(t.f) >= 3 then
				pcall(function()
					AnalyticsService:LogCustomEvent(player, "IntroSkipped", 1, IntroTest.fields(player))
				end)
				if RunService:IsStudio() then
					table.insert(TutorialService.log, { player.UserId, -2, "IntroSkipped" })
				end
			end
		end
		if what == "done" then
			t.done = true
			setActive(player, profile)
			DataService:push(player)
		elseif INDEX[what] and INDEX[what] > (INDEX[t.step] or 0) then
			t.step = what -- saved with the next autosave / release
		end
	end)
end

function TutorialService:Start()
	Players.PlayerRemoving:Connect(function(p)
		flyUsed[p] = nil
	end)
	DataService:OnProfileReady(function(player: Player, profile: any)
		if type(profile) ~= "table" then
			return
		end
		if type(profile.tutorial) ~= "table" then
			-- never went through the sanitizer (no DataStore in Studio, a failed live load)
			local fresh = RunService:IsStudio() or DataService:isPersistent(player)
			profile.tutorial = { step = "car", done = not fresh, f = 0 }
			DataService:push(player)
		end
		if require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("MapsServer")).off("tutorial") and type(profile.tutorial) == "table" and profile.tutorial.done ~= true then
			profile.tutorial.done = true -- ([MAPS] Testing Server: no tutorial)
			DataService:push(player)
		end
		joined(player, profile)
	end)
	for _, player in Players:GetPlayers() do
		local profile = DataService:get(player)
		if type(profile) == "table" then
			if type(profile.tutorial) ~= "table" then
				profile.tutorial = { step = "car", done = not RunService:IsStudio(), f = 0 }
				DataService:push(player)
			end
			task.spawn(joined, player, profile)
		end
	end
end

return TutorialService
