--!strict
-- AdminAbuseController: the client side of Admin Abuse. Listens to the server (ReplicatedStorage.AdminAbuseState attributes, the
-- AdminAbuse remote) and hands out the work: announcements, the countdown and the $ timer (UI/AdminBanner), Roblox's RSVP
-- window for a prompted event, the admin's panel (UI/AdminAbusePanel), the film (Shared/AdminAbuse/CineDirector), the run (UI/AdminRunBar).
--
-- The run (server: Lib/AdminRun): while this player is in it (attribute AdminRun) and in the world (not the film, the tutorial, the garage or a menu)
-- it tells the server it's ready to be chased, turns night on (a DayNightConfig override; a film's end clears it, so it's put back), hides the HUD but
-- what you drive with, the x multiplier and the $ popups (attribute AdminRunHud, read by UI/Hud), shows the bar and plays the film's music with the car
-- radios quiet under it (Shared/AdminAbuse/RunMusic; user: "play that audio using in the animation in game until the player gets caught"). Out of it, all of that back. One
-- go: caught, the run's over for good (the server's RunOver). The last mark: the bar stays up a few seconds, full, then goes. Nothing shows before or
-- during the film: the server puts a player in only as their film ends.
--
-- Who gets the film: whoever pressed PLAY, always (user: "cinematic not starting after pressing start cinematic": they pressed it
-- during the tutorial, and were skipped). Everyone else in the world (Driving, OnFoot) as it starts. Another player in the menu, the
-- garage or still in the tutorial isn't pulled out of it (told to the server at once, so they're never held still). It starts the moment
-- this client hears; a player being arrested right then finishes that first.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SocialService = game:GetService("SocialService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Net"))
local AA = Shared:WaitForChild("AdminAbuse")
local Config = require(AA:WaitForChild("Config"))
local State = require(AA:WaitForChild("State"))
local RunMusic = require(AA:WaitForChild("RunMusic"))

local Controller = {}

local player = Players.LocalPlayer
local Banner: any = nil
local Panel: any = nil
local RunBar: any = nil
local runOn = false
local runDoneAt: number? = nil
local RUN_DONE_HOLD = 5 -- s the full bar stays up after the last mark
local sawRun = false -- this player was in the run on this visit (so a run that ended on an earlier visit shows no results)
local RESULTS_WAIT = 20 -- s at most the results wait for the busted screen and the arrest to be over
local musicWarned = false
local director: any = nil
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

-- Why this client sits this film out (nil = it plays): one line in the console, so "it didn't start" can be read from a log.
local function whySkip(): string?
	if State.get("CineBy") == player.UserId then
		return nil
	end
	if not inWorld() then
		return "in " .. tostring(player:GetAttribute("ClientMode"))
	end
	if player:GetAttribute("TutorialActive") == true then
		return "in the tutorial"
	end
	return nil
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
	local why = whySkip()
	if why then
		Controller.last.cineSkipped = why
		print("[AdminAbuse] film skipped here: " .. why)
		Net.send("AdminCine", "skip", id)
		return
	end
	local previous = director
	if previous then
		previous:stop() -- (a film at its very end when the next one starts)
	end
	local Director = require(AA:WaitForChild("CineDirector"))
	local d = Director.new({
		id = id,
		onDone = function()
			if director and director.id == id then
				director = nil
			end
		end,
	})
	director = d
	Controller.director = d
	task.spawn(function()
		-- the last film's put back first: they share one render step
		while previous and previous.entered ~= nil and not previous.restored do
			task.wait()
		end
		-- being arrested right now: that ends first (no new one can start, the server holds the chase), and it isn't long
		local t0 = os.clock()
		while (player:GetAttribute("Arrest") ~= nil or player:GetAttribute("Cuffed") ~= nil) and os.clock() - t0 < Config.Cine.ArrestWait do
			task.wait(0.1)
		end
		local ok, err = pcall(d.run, d)
		if not ok then
			warn("[AdminAbuse] film:", err)
			pcall(d.restore, d)
		end
	end)
end

---------------------------------------------------------------------------------------------
-- The run
---------------------------------------------------------------------------------------------
local function carLook(): { [string]: any }?
	local cars = workspace:FindFirstChild("Cars")
	local car = cars and cars:FindFirstChild("Roadster_" .. player.UserId)
	return if car then car:GetAttributes() else nil
end

-- The night is the run's own DayNightConfig override: when the run ends (caught, the last mark, the event's end) it's dropped, which is the
-- clock as it was before the run: day, or night for a player whose night setting is on (DayNightController: SettingNight).
local function night(on: boolean)
	local ok, DNC = pcall(function()
		return require(player.PlayerScripts:WaitForChild("Controllers"):WaitForChild("DayNightController")) :: any
	end)
	if not ok or type(DNC) ~= "table" or not DNC.override then
		return
	end
	if on then
		local DayNightConfig = require(Shared:WaitForChild("DayNightConfig")) :: any
		DayNightConfig.Overrides = DayNightConfig.Overrides or {}
		if not DayNightConfig.Overrides.AdminRun then
			-- (the game's own night: its clock, sky and look)
			DayNightConfig.Overrides.AdminRun = { Clock = DayNightConfig.NightClock or 23.5, Sky = "Night", Look = "Night" }
		end
		if DNC.override() ~= "AdminRun" then
			pcall(DNC.setOverride, "AdminRun")
		end
	elseif DNC.override() == "AdminRun" then
		pcall(DNC.setOverride, nil)
	end
end

local function runWanted(): boolean
	if runDoneAt and os.clock() - runDoneAt < RUN_DONE_HOLD then
		return true
	end
	-- (never while a film is still to finish here: the server only puts us in once ours is over, and this makes sure of it)
	local filmOn = director ~= nil and not director.restored
	return player:GetAttribute("AdminRun") == true and not filmOn and inWorld() and player:GetAttribute("TutorialActive") ~= true and player:GetAttribute("AdminCine") == nil
end

local function stepRun()
	local want = runWanted()
	if want ~= runOn then
		runOn = want
		if not runDoneAt then
			Net.send("AdminCine", "run", if want then "on" else "off")
		end
		player:SetAttribute("AdminRunHud", if want then true else nil)
		night(want)
		if want then
			RunBar.show(carLook())
			RunMusic.start()
		else
			RunBar.hide()
			RunMusic.stop()
			runDoneAt = nil
		end
	end
	if runOn then
		night(true)
		RunBar.set(tonumber(player:GetAttribute("RunTime")) or (if runDoneAt then Config.Run.Total else 0), tonumber(player:GetAttribute("RunPaid")) or 0)
	end
end
Controller.stepRun = stepRun

-- The results (UI/AdminRunResults, user: "Have a screen after getting caught that tells them what items they got"): once their run is over, after
-- the busted screen (caught) or the full bar's hold (the 30 minutes), back in the world. Loaded when needed.
local function results(): any
	local ui = player:FindFirstChild("PlayerScripts") and player.PlayerScripts:FindFirstChild("UI")
	local m = ui and ui:FindFirstChild("AdminRunResults")
	if not m then
		return nil
	end
	local ok, R = pcall(require, m)
	return if ok then R else nil
end

local function showResults(why: string)
	local paid = tonumber(player:GetAttribute("RunPaid")) or 0
	-- (the last mark ends it before its second is written: the whole run)
	local seconds = if why == "done" then Config.Run.Total else (tonumber(player:GetAttribute("RunTime")) or 0)
	Controller.last.results = { why = why, paid = paid, seconds = seconds }
	task.spawn(function()
		task.wait(if why == "done" then RUN_DONE_HOLD + 0.3 else 0.6)
		local t0 = os.clock()
		while os.clock() - t0 < RESULTS_WAIT do
			local pg = player:FindFirstChildOfClass("PlayerGui")
			local busted = pg ~= nil and pg:FindFirstChild("RoadsterBusted") ~= nil
			local held = player:GetAttribute("Cuffed") ~= nil or player:GetAttribute("Arrest") ~= nil
			if not busted and not held and inWorld() then
				break
			end
			task.wait(0.2)
		end
		local R = results()
		if R then
			local ok, err = pcall(R.show, { why = why, seconds = seconds, paid = paid })
			if not ok then
				warn("[AdminAbuse] results:", err)
			end
		end
	end)
end
Controller.showResults = showResults

function Controller:Init() end

function Controller:Start()
	Banner = require(player.PlayerScripts:WaitForChild("UI"):WaitForChild("AdminBanner"))
	Panel = require(player.PlayerScripts.UI:WaitForChild("AdminAbusePanel"))
	RunBar = require(player.PlayerScripts.UI:WaitForChild("AdminRunBar"))
	Controller.Banner, Controller.Panel, Controller.RunBar = Banner, Panel, RunBar
	Net.listen("AdminAbuse", function(kind: any, data: any)
		if kind == "message" and type(data) == "table" then
			Banner.announce(data.byId, data.by, data.text, data.verified)
		elseif kind == "rsvp" and type(data) == "string" and data:match("^%d+$") then
			promptRsvp(data)
		elseif kind == "runPaid" and type(data) == "table" then
			-- a mark paid: what it gave, by the bar; the last one keeps the full bar up a moment
			local words = {}
			if type(data.cash) == "number" and data.cash > 0 then
				table.insert(words, "+$" .. tostring(data.cash):reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", ""))
			end
			if type(data.crate) == "string" then
				table.insert(words, string.upper(data.crate) .. " CRATE")
			end
			if data.paint then
				table.insert(words, "EXCLUSIVE PAINT")
				runDoneAt = os.clock()
			end
			RunBar.toast(table.concat(words, "  "))
		end
	end)
	local folder = ReplicatedStorage:WaitForChild(State.FolderName, 30)
	if not folder then
		warn("[AdminAbuse] no state folder")
		return
	end
	folder:GetAttributeChangedSignal("CineId"):Connect(onCine)
	local function maybeAdmin()
		if player:GetAttribute("AdminAbuseAdmin") == true then
			Panel.mount()
		end
	end
	player:GetAttributeChangedSignal("AdminAbuseAdmin"):Connect(maybeAdmin)
	maybeAdmin()
	local function noteRun()
		if player:GetAttribute("AdminRun") == true then
			sawRun = true
		end
	end
	player:GetAttributeChangedSignal("AdminRun"):Connect(noteRun)
	noteRun()
	player:GetAttributeChangedSignal("RunOver"):Connect(function()
		local why = player:GetAttribute("RunOver")
		if sawRun and (why == "caught" or why == "done") then
			sawRun = false
			showResults(why)
		end
	end)
	local acc = 0
	RunService.Heartbeat:Connect(function(dt)
		acc += dt
		if acc >= 0.25 then
			acc = 0
			local ok, err = pcall(Banner.step)
			if not ok then
				warn("[AdminAbuse] banner:", err)
			end
			local ok2, err2 = pcall(stepRun)
			if not ok2 then
				warn("[AdminAbuse] run:", err2)
			end
		end
		if runOn then
			local ok3, err3 = pcall(RunBar.step, dt)
			if not ok3 then
				warn("[AdminAbuse] run bar:", err3)
			end
		end
		-- every frame, so it also fades out after the run
		local ok4, err4 = pcall(RunMusic.step, dt)
		if not ok4 and not musicWarned then
			musicWarned = true
			warn("[AdminAbuse] run music:", err4)
		end
	end)
end

return Controller
