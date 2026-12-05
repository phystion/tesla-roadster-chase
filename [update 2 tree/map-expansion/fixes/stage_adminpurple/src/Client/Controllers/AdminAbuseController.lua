--!strict
-- AdminAbuseController: the client side of Admin Abuse. Listens to the server (ReplicatedStorage.AdminAbuseState attributes, the
-- AdminAbuse remote) and hands out the work: announcements, the countdown and the $ timer (UI/AdminBanner), Roblox's RSVP
-- window for a prompted event, the admin's panel (UI/AdminAbusePanel), the film (Shared/AdminAbuse/CineDirector; which one: the state's CineFilm,
-- a Shared/AdminAbuse/CineFilms name, 2026-11-13), the run (UI/AdminRunBar).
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
--
-- THE MONEY RUN (2026-11-13; server: Lib/AdminEvent, numbers: Shared/AdminAbuse/EventConfig), beside the last event's run:
--   * while an event is on or coming (state EventId) this client tells the server whether it is in the world and free (EventReady:
--     Driving or OnFoot, no film, not in the tutorial, a race lobby or a race), on every change and again every ReadyEvery s;
--   * its own late film: the server's order is the player attribute EventCine = the event's id (a player who came into the world
--     after PLAY and has not seen the film): the state's EventFilm is played once, by the same code as a PLAY's film; the order
--     withdrawn (a film STOP, the event's end) stops it; a client that can't play it says "skip";
--   * while the event is on for this player (attribute AdminEvent) and it is in the world: the last event's HUD treatment (AdminRunHud:
--     only what you drive with; the bags' "+$" popups still show: they aren't cash-in-play popups) and the bar (UI/AdminEventBar): the
--     game-wide clock, the shared bar and count, their own timer. Since 2026-11-14 (user: "add music to the chase, make it at
--     night") the last run's night and music too: night (the same DayNightConfig override, EventConfig.Night) from the moment they
--     are in the event to the moment they are out of it or it ends; the score (RunMusic by EventConfig.Music) while a go of theirs
--     is on (attribute EventGo), fading out at a catch, out of the event or the world. Neither during a film: this client is in the
--     event only once its film has put its own look back (worldFree: the film restored, attribute AdminCine gone), so the film's
--     light is dropped first and the night comes after it;
--   * "eventPaid": a mark's reward as a line under the bar; "eventOver": the results (UI/AdminRunResults.showEvent), once back in
--     the world after a busted screen; "eventLate": shared marks reached after the end, the same popup.
--
-- RING RUN 2026-11-27 (the third event; server: Lib/AdminSky, numbers: Shared/AdminAbuse/SkyConfig; contract A2b "C", design
-- reports/A2_design.md 1.3 .. 1.5, report reports/A2b_C.md), beside the MONEY RUN and on its code:
--   * while a RING RUN is on or coming (state SkyId) the same word EventReady: in the world and free and in no skydive film
--     (attribute SkyIntro); while a MONEY RUN is announced the word is the MONEY RUN's, exactly as before (the two never run
--     together);
--   * the bar (UI/AdminEventBar with SkyConfig.barSpec()): while SkyId is set and this player is in it (attribute SkyEvent), no
--     film owns the screen (SkyIntro, AdminCine, a CineDirector film), and they are in the world or in a dive (never the garage,
--     a menu, a race or the tutorial): their rings (SkyRings) against the server's X (SkyGoal), ten rewards, ENDS IN. The HUD
--     stays as it is (no AdminRunHud, no night, no music: between dives the player needs the map and the pads);
--   * "skyPaid" { from, to }: what the marks gave, as a line under the bar; "skyOver" { id, why, rings, paid, best, dives,
--     goal }: the results (UI/AdminRunResults.showSky) once the player is on the ground and free (no Skydive / SkyIntro /
--     SkyCar, no busted screen), SkyConfig.ResultsWait s at most.
-- V5 2026-11-28 (reports/V5_design.md G6 / R8 / section 7):
--   * the RING RUN's bar spec gets the client's layout (SKY_LAYOUT: at most 560 HUD units wide, 92 % of a phone's width, under
--     Roblox's top bar, inside a TV's title-safe 5 %) and its prize glider (`prizeGlider`, default "Admin") before it is shown;
--   * "skyGlider" { id, why = "event" } (SkydiveService:give: RING RUN gave CLASSIC for good): THE POP, once per id: held while a
--     film owns the screen (SkyIntro, AdminCine, a skydive film; looked at after a short grace, the film's order comes with it),
--     then the bar's line with the glider's swatch disc and "<NAME>" (e.g. CLASSIC GLIDER), or with no bar a small cyan pill at
--     the top centre (the notice pill's look), 2.4 s;
--   * a mark with `glider` (the landing's) says the glider's name in the bar's line, with its swatch disc.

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
local EventConfig = require(AA:WaitForChild("EventConfig"))

local Controller = {}

local player = Players.LocalPlayer
local Banner: any = nil
local Panel: any = nil
local RunBar: any = nil
local EventBar: any = nil
local eventOn = false -- the MONEY RUN's bar is up
local eventMusic = false -- its chase's music is wanted: a go of mine is on
local eventRow: any = nil -- the RunMusic row it plays by now (the film's, then the chase's)
local filmMusicUntil = 0 -- os.clock() until which the drop film's music stays on for the chase's first go (EventConfig.FilmMusic.bridge)
local filmMusicAt: number? = nil -- s into its film the music comes in (the shot `from`), worked out once
-- (2026-11-14, user: "it should turn night as soon as the animation starts") a film whose own look is night: the game's night from the
-- moment it is called here (before its bars close; then the film's own look), and held after it for NIGHT_HOLD s so the chase that
-- follows takes it over with no daylight in between
local NIGHT_HOLD = 20
local nightHoldUntil = 0
local nightHeld = false
local nightNow: any = nil -- night(on), defined below
local function nightFilm(film: any): boolean
	return type(film) == "table" and type(film.Look) == "table" and film.Look.Sky == "Night"
end
local readySaid: boolean? = nil -- my last word to the server (EventReady)
local readyAt = 0
local lateCine = "" -- the late film (the event's id) this client was last ordered
local runOn = false
local runDoneAt: number? = nil
local RUN_DONE_HOLD = 5 -- s the full bar stays up after the last mark
local sawRun = false -- this player was in the run on this visit (so a run that ended on an earlier visit shows no results)
local RESULTS_WAIT = 20 -- s at most the results wait for the busted screen and the arrest to be over
local musicWarned = false
local director: any = nil
local shownCine = ""
local skyOn = false -- RING RUN 2026-11-27: the RING RUN's bar is up
local skyMod: any = nil -- Shared/AdminAbuse/SkyConfig (loaded when first needed; false = not there)
local function skyConfig(): any
	if skyMod == nil then
		local ok, mod = pcall(function(): any
			local m = AA:FindFirstChild("SkyConfig") or AA:WaitForChild("SkyConfig", 2)
			return if m then require(m :: ModuleScript) else nil
		end)
		skyMod = if ok and type(mod) == "table" then mod else false
		if not skyMod then
			warn("[AdminAbuse] no SkyConfig: the RING RUN's bar is not drawn", if ok then "" else mod)
		end
	end
	return skyMod or nil
end
local SKY_RESULTS_WAIT = 150 -- s at most the results wait for the ground (SkyConfig.ResultsWait when it has one)
-- V5 2026-11-28: the RING RUN bar's layout (UI/AdminEventBar spec.layout; design section 7) and the pop's numbers
local SKY_LAYOUT = { maxUnits = 560, phoneShare = 0.92, safeTop = true, titleSafe = 0.05 }
local GIFT_GRACE = 1.5 -- s before the pop looks for a film (the film's order comes right after the gift)
local GIFT_WAIT = 180 -- s at most it waits for a film to end
local GIFT_HOLD = 2.4 -- s the pill shows
local giftShown: { [string]: boolean } = {}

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

-- A film on this client, from now: the server-wide PLAY's (onCine) or this player's own late one of the MONEY RUN (onEventCine,
-- late = true). One at a time: the one before is stopped and put back first.
local function playFilm(id: string, film: any, late: boolean?)
	local previous = director
	if previous then
		previous:stop() -- (a film at its very end when the next one starts)
	end
	local Director = require(AA:WaitForChild("CineDirector"))
	local d = Director.new({
		id = id,
		film = film,
		onDone = function()
			if director and director.id == id then
				director = nil
			end
		end,
	})
	d.late = late == true
	director = d
	Controller.director = d
	if nightFilm(film) and nightNow then
		nightHoldUntil = os.clock() + 600
		pcall(nightNow, true) -- (night at once: the bars close over a night street)
	end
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

local function onCine()
	local id, start = State.get("CineId"), State.get("CineStart")
	if type(id) ~= "string" then
		return
	end
	if id == "" then
		-- (2026-11-13: not a player's own late film of the MONEY RUN: the server-wide film's time running out, 35 s past its end, isn't
		-- that film's end; its own order withdrawn is, onEventCine)
		if director and not director.late then
			director:stop()
		end
		shownCine = ""
		return
	end
	if id == shownCine or type(start) ~= "number" then
		return
	end
	shownCine = id
	-- which film (2026-11-13): the state's CineFilm, a Shared/AdminAbuse/CineFilms name ("" or none = the chase, as before it had a name). A name
	-- this client has no film for is sat out like any other skip: the server is told at once, so nobody is held for a film they can't play
	local filmName = State.get("CineFilm")
	local Films = require(AA:WaitForChild("CineFilms"))
	local film = Films.get(if type(filmName) == "string" and filmName ~= "" then filmName else nil)
	Controller.last.cine = { id = id, start = start, film = film and film.name }
	local why = if film then whySkip() else "no film called " .. tostring(filmName)
	if why then
		Controller.last.cineSkipped = why
		print("[AdminAbuse] film skipped here: " .. why)
		Net.send("AdminCine", "skip", id)
		return
	end
	playFilm(id, film)
end

-- THE MONEY RUN: this player's own late film. The server's order is the player attribute EventCine = the event's id; the film is
-- the state's EventFilm. Withdrawn (the attribute gone: the admin's film STOP, the event's end): a late film still showing stops.
-- The presser is treated like everyone else here (the server decides who has seen it).
local function onEventCine()
	local id = player:GetAttribute("EventCine")
	if type(id) ~= "string" or id == "" then
		local d = director
		if d and d.late and not d.restored then
			d:stop()
		end
		lateCine = ""
		return
	end
	if id == lateCine then
		return
	end
	lateCine = id
	if director and not director.restored and director.id == id then
		-- (that very film is showing here already, the server-wide one: it is this order's film, and it says done by itself)
		Net.send("AdminCine", "freeze", id)
		return
	end
	local filmName = State.get("EventFilm")
	local Films = require(AA:WaitForChild("CineFilms"))
	local film = Films.get(if type(filmName) == "string" and filmName ~= "" then filmName else EventConfig.Film.Name)
	local why = if not film then "no film called " .. tostring(filmName)
		elseif not inWorld() then "in " .. tostring(player:GetAttribute("ClientMode"))
		elseif player:GetAttribute("TutorialActive") == true then "in the tutorial"
		else nil
	Controller.last.lateCine = { id = id, film = film and film.name, skipped = why }
	if why then
		print("[AdminAbuse] late film skipped here: " .. why)
		Net.send("AdminCine", "skip", id)
		return
	end
	playFilm(id, film, true)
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

nightNow = night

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
		-- (2026-11-14: the MONEY RUN has the same night and music; the two are never on together, and if they ever were the run's end
		-- must not take the event's away)
		night(want or (eventOn and EventConfig.Night == true))
		if want then
			RunBar.show(carLook())
			RunMusic.start()
		else
			RunBar.hide()
			if not eventMusic then
				RunMusic.stop()
			end
			runDoneAt = nil
		end
	end
	if runOn then
		night(true)
		RunBar.set(tonumber(player:GetAttribute("RunTime")) or (if runDoneAt then Config.Run.Total else 0), tonumber(player:GetAttribute("RunPaid")) or 0)
	end
end
Controller.stepRun = stepRun

---------------------------------------------------------------------------------------------
-- The MONEY RUN (2026-11-13)
---------------------------------------------------------------------------------------------
-- In the world and free: what the server is told (EventReady) and what the event's bar needs.
local function worldFree(): boolean
	local filmOn = director ~= nil and not director.restored
	return inWorld() and not filmOn and player:GetAttribute("TutorialActive") ~= true and player:GetAttribute("RaceState") == nil
		and player:GetAttribute("AdminCine") == nil
end

local function stepEvent()
	local id = State.get("EventId")
	local announced = type(id) == "string" and id ~= ""
	local free = announced and worldFree()
	-- RING RUN 2026-11-27: a RING RUN on or coming: the same word, in the world and free and in no skydive film (a MONEY RUN
	-- announced keeps its own word, as before: the two never run together)
	local skyId = State.get("SkyId")
	local skyAnnounced = type(skyId) == "string" and skyId ~= ""
	local word = if announced then free else (skyAnnounced and worldFree() and player:GetAttribute("SkyIntro") == nil)
	-- my word to the server while an event is on or coming: on every change, and again every ReadyEvery s
	if announced or skyAnnounced then
		local t = os.clock()
		if word ~= readySaid or t - readyAt >= EventConfig.ReadyEvery then
			readySaid, readyAt = word, t
			Net.send("EventReady", word)
		end
	else
		readySaid = nil
	end
	local want = free and player:GetAttribute("AdminEvent") == true
	local dark = EventConfig.Night == true
	-- a night film's night, before it has its own look on and after it has put it back (above: nightHoldUntil)
	do
		local dn = director
		if dn and nightFilm(dn.film) then
			nightHoldUntil = os.clock() + NIGHT_HOLD
			if not dn.entered or dn.restored then
				night(true)
				nightHeld = true
			end
		elseif os.clock() < nightHoldUntil then
			night(true)
			nightHeld = true
		elseif nightHeld then
			nightHeld = false
			if not eventOn and not runOn then
				night(false)
			end
		end
	end
	if want ~= eventOn then
		eventOn = want
		-- (the last event's HUD treatment: only what you drive with; and its night, 2026-11-14: on as I come into the event, my own
		-- time of day back as I go out of it or it ends. `free` is false while a film is on here or has not put its look back yet)
		player:SetAttribute("AdminRunHud", if want or runOn then true else nil)
		if dark then
			night(want or runOn)
		end
		if want then
			EventBar.show()
		else
			EventBar.hide()
		end
	end
	-- the chase's music (2026-11-14; the run's score by the event's own row): while a go of mine is on. It fades out at a catch (the
	-- busted screen, as the run's did), when I am out of the event or the world, and with the event; never in a film (eventOn is
	-- false there)
	local go = eventOn and EventConfig.Music ~= nil and player:GetAttribute("EventGo") ~= nil
	-- (2026-11-14: and in the drop film from its first shot in the car, EventConfig.FilmMusic: the same song, on through the film's end
	-- until the first go takes it over)
	local FM = EventConfig.FilmMusic
	local inFilm = false
	if FM and not go then
		local d = director
		if d and not d.restored and d.filmStartedMs then
			local film = d.film
			-- (the film's shots are Shots.List: Shots itself also holds functions, which the first version of this walked into)
			if type(film) == "table" and film.name == FM.film and type(film.Shots) == "table" and type(film.Shots.List) == "table" then
				if not filmMusicAt then
					local at = 0
					for _, shot in film.Shots.List do
						if type(shot) == "table" then
							if shot.id == FM.from then
								break
							end
							at += tonumber(shot.len) or 0
						end
					end
					filmMusicAt = at
				end
				local t = Config.cineFilmAt((DateTime.now().UnixTimestampMillis - d.filmStartedMs) / 1000, film)
				if t >= (filmMusicAt :: number) then
					inFilm = true
					filmMusicUntil = os.clock() + (FM.bridge or 10)
				end
			end
		elseif os.clock() < filmMusicUntil and player:GetAttribute("AdminEvent") ~= false then
			inFilm = true -- (the film is over, the first go hasn't begun: it plays on)
		end
	end
	if go then
		filmMusicUntil = 0
	end
	local music = go or inFilm
	local row = if go then EventConfig.Music else FM
	if music ~= eventMusic or (music and row ~= eventRow) then
		eventMusic = music
		eventRow = if music then row else nil
		if music then
			RunMusic.start(row)
		elseif not runOn then
			RunMusic.stop()
		end
	end
	if eventOn then
		if dark then
			night(true) -- (put back whenever something else cleared it, as the run's)
		end
		EventBar.set({
			untilT = State.get("EventUntil"), total = State.get("EventTotal"), goal = EventConfig.goal(),
			go = player:GetAttribute("EventGo"), own = player:GetAttribute("EventOwn"), shared = player:GetAttribute("EventShared"),
		})
	end
end
Controller.stepEvent = stepEvent

---------------------------------------------------------------------------------------------
-- RING RUN 2026-11-27
---------------------------------------------------------------------------------------------
-- a skydive film owns the screen (Controllers/SkydiveIntroController), found once
local introCtl: any = nil
local function skyFilmOn(): boolean
	if player:GetAttribute("SkyIntro") ~= nil then
		return true
	end
	if introCtl == nil then
		local ok, mod = pcall(function(): any
			local f = player.PlayerScripts:FindFirstChild("Controllers")
			local m = f and f:FindFirstChild("SkydiveIntroController")
			return if m then require(m :: ModuleScript) else nil
		end)
		introCtl = if ok and type(mod) == "table" then mod else false
	end
	return introCtl ~= false and introCtl.active ~= nil and introCtl.active() == true
end

-- the bar is wanted: the event on, this player in it, no film over the screen, in the world or in a dive
local function skyWanted(): boolean
	local id = State.get("SkyId")
	if type(id) ~= "string" or id == "" or player:GetAttribute("SkyEvent") ~= true or eventOn then
		return false
	end
	local untilT = State.get("SkyUntil")
	if type(untilT) == "number" and untilT > 0 and workspace:GetServerTimeNow() >= untilT then
		return false
	end
	local filmOn = director ~= nil and not director.restored
	if filmOn or player:GetAttribute("AdminCine") ~= nil or skyFilmOn() then
		return false
	end
	if player:GetAttribute("TutorialActive") == true or player:GetAttribute("RaceState") ~= nil then
		return false
	end
	return inWorld() or player:GetAttribute("Skydive") ~= nil
end

local function stepSky()
	local want = skyWanted()
	local K = if want or skyOn then skyConfig() else nil
	if want and not K then
		want = false
	end
	if want ~= skyOn then
		skyOn = want
		if want then
			local ok, spec = pcall(K.barSpec)
			if ok and type(spec) == "table" then
				-- V5 2026-11-28: the client's layout and the landing's glider (the MONEY RUN's spec is never touched)
				spec.layout = spec.layout or SKY_LAYOUT
				spec.prizeGlider = spec.prizeGlider or "Admin"
			end
			EventBar.show(if ok and type(spec) == "table" then spec else nil)
			if not ok then
				warn("[AdminAbuse] RING RUN bar spec:", spec)
			end
		else
			EventBar.hide()
		end
	end
	if skyOn and K then
		local goal = tonumber(State.get("SkyGoal"))
		EventBar.set({
			untilT = State.get("SkyUntil"), total = tonumber(player:GetAttribute("SkyRings")) or 0,
			goal = if goal and goal > 0 then goal else K.goal(), go = nil, own = 0, shared = tonumber(player:GetAttribute("SkyPaid")) or 0,
		})
	end
end
Controller.stepSky = stepSky
Controller.skyOn = function(): boolean
	return skyOn
end

-- The RING RUN's results: once the player is on the ground and free (no dive, film or car owed, no busted screen), back in
-- the world; SkyConfig.ResultsWait s at most.
local function showSky(data: any)
	Controller.last.skyResults = data
	task.spawn(function()
		task.wait(0.6)
		local K = skyConfig()
		local wait = (K and tonumber(K.ResultsWait)) or SKY_RESULTS_WAIT
		local t0 = os.clock()
		while os.clock() - t0 < wait do
			local pg = player:FindFirstChildOfClass("PlayerGui")
			local busted = pg ~= nil and pg:FindFirstChild("RoadsterBusted") ~= nil
			local held = player:GetAttribute("Cuffed") ~= nil or player:GetAttribute("Arrest") ~= nil
			local up = player:GetAttribute("Skydive") ~= nil or player:GetAttribute("SkyIntro") ~= nil or player:GetAttribute("SkyCar") ~= nil
			if not busted and not held and not up and inWorld() then
				break
			end
			task.wait(0.25)
		end
		local ui = player:FindFirstChild("PlayerScripts") and player.PlayerScripts:FindFirstChild("UI")
		local m = ui and ui:FindFirstChild("AdminRunResults")
		local ok, R = pcall(function(): any
			return if m then require(m :: ModuleScript) else nil
		end)
		if ok and type(R) == "table" and type(R.showSky) == "function" then
			local okS, err = pcall(R.showSky, data)
			if not okS then
				warn("[AdminAbuse] RING RUN results:", err)
			end
		end
	end)
end
Controller.showSky = showSky

-- V5 2026-11-28: a glider's name as said (its Config.Cosmetics.Glider row's: "ADMIN GLIDER"; the word GLIDER added when the name
-- lacks it: "CLASSIC GLIDER")
local GameConfig: any = nil
local function gliderName(id: any): string
	local gid = if type(id) == "string" then id else "Admin"
	if GameConfig == nil then
		local ok, m = pcall(function(): any
			return require(Shared:WaitForChild("Config") :: ModuleScript)
		end)
		GameConfig = if ok and type(m) == "table" then m else false
	end
	local row = GameConfig and GameConfig.findCosmetic and GameConfig.findCosmetic("Glider", gid)
	local name = string.upper(if row and type(row.name) == "string" then row.name else gid)
	if not string.find(name, "GLIDER", 1, true) then
		name ..= " GLIDER"
	end
	return name
end

-- the marks from..to's glider (the landing's), for the line's swatch disc
local function markGlider(marks: { any }, from: number, to: number): string?
	for i = math.max(1, from), math.min(#marks, to) do
		local g = marks[i] and marks[i].glider
		if g then
			return if type(g) == "string" then g else "Admin"
		end
	end
	return nil
end

-- V5 2026-11-28: THE POP for a glider given by the event (Net "AdminAbuse" "skyGlider" { id, why }): once per id, after any film
-- that owns the screen, on the bar's line (with the glider's swatch disc) or, with no bar up, a small cyan pill at the top centre.
local function giftPill(text: string, id: string)
	local ok, err = pcall(function()
		local UI = player.PlayerScripts:WaitForChild("UI")
		local UIKit = require(UI:WaitForChild("UIKit") :: ModuleScript) :: any
		local RaceKit = require(UI:WaitForChild("RaceKit") :: ModuleScript) :: any
		local P = RaceKit.phone()
		local root = RaceKit.layer("RoadsterSkyGift", 72)
		local old = root:FindFirstChild("SkyGift")
		if old then
			old:Destroy()
		end
		local tint = Color3.fromRGB(90, 220, 255) -- cyan (the SKY DIVE family's)
		local h = if P then 32 else 40
		local holder = UIKit.frame(root, {
			Name = "SkyGift", AnchorPoint = Vector2.new(0.5, 0), AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, h), ZIndex = 10,
		})
		local hud = RaceKit.hud()
		local y = if hud and tonumber(hud.centreTop) then tonumber(hud.centreTop) :: number else (if P then 64 else 14)
		holder.Position = UDim2.new(0.5, 0, 0, y)
		local pill = UIKit.frame(holder, {
			Name = "Pill", AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, h), BackgroundTransparency = 0.06,
			BackgroundColor3 = tint:Lerp(Color3.new(0, 0, 0), 0.78), ZIndex = 10,
		})
		UIKit.corner(pill, "full")
		local stroke = RaceKit.stroke(pill, tint:Lerp(Color3.new(0, 0, 0), 0.88), 1.5)
		UIKit.pad(pill, if P then 8 else 10, if P then 14 else 18, 0, 0)
		UIKit.list(pill, "x", if P then 6 else 8, Enum.HorizontalAlignment.Center, Enum.VerticalAlignment.Center)
		local iconS = if P then 20 else 25
		local box = UIKit.frame(pill, { Name = "Glider", Size = UDim2.fromOffset(iconS, iconS), LayoutOrder = 1, ZIndex = 11 })
		pcall(function()
			local CA = require(UI:WaitForChild("CardArt") :: ModuleScript) :: any
			local disc = CA.gliderDisc(box, id, iconS)
			disc.ZIndex = 11
		end)
		local word = RaceKit.caps(pill, text, if P then 13 else 16, tint, {
			Name = "Word", AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromScale(0, 1), LayoutOrder = 2, ZIndex = 11,
		})
		local pop = Instance.new("UIScale")
		pop.Scale = 0.85
		pop.Parent = holder
		UIKit.tween(pop, 0.22, { Scale = 1 }, Enum.EasingStyle.Back)
		task.delay(GIFT_HOLD, function()
			if not holder.Parent then
				return
			end
			UIKit.tween(pill, 0.3, { BackgroundTransparency = 1 })
			UIKit.tween(stroke, 0.3, { Transparency = 1 })
			UIKit.tween(word, 0.3, { TextTransparency = 1 })
			task.delay(0.32, function()
				holder:Destroy()
			end)
		end)
		Controller.last.skyGiftPill = { text = text, id = id }
	end)
	if not ok then
		warn("[AdminAbuse] glider pop:", err)
	end
end

local function showGift(data: any)
	local id = data.id
	if type(id) ~= "string" or id == "" or giftShown[id] then
		return
	end
	giftShown[id] = true
	Controller.last.skyGift = { id = id, why = data.why }
	task.spawn(function()
		task.wait(GIFT_GRACE)
		local t0 = os.clock()
		while os.clock() - t0 < GIFT_WAIT do
			local filmOn = director ~= nil and not director.restored
			if not filmOn and player:GetAttribute("AdminCine") == nil and not skyFilmOn() then
				break
			end
			task.wait(0.25)
		end
		local text = gliderName(id)
		if skyOn and EventBar and EventBar.shown() then
			EventBar.toast(text, id)
			Controller.last.skyGiftToast = { text = text, id = id }
		else
			giftPill(text, id)
		end
	end)
end
Controller.showGift = showGift

-- What marks from..to of a ladder gave, in a line: "+$1,000", "STREET CRATE", "EXCLUSIVE PAINT" / "EXCLUSIVE WING" / "EXCLUSIVE BOOST" /
-- "EXCLUSIVE TRAIL" (ADMIN RED 2026-11-28).
local function markWords(marks: { any }, from: number, to: number): string
	local cash = 0
	local words = {}
	for i = math.max(1, from), math.min(#marks, to) do
		local m = marks[i]
		cash += m.cash or 0
		if m.crate then
			table.insert(words, string.upper(m.crate) .. " CRATE")
		end
		if m.paint then
			table.insert(words, EventConfig.PrizeLabel .. " PAINT")
		end
		if m.wing then
			table.insert(words, EventConfig.PrizeLabel .. " WING")
		end
		if m.boost then
			table.insert(words, EventConfig.PrizeLabel .. " BOOST")
		end
		if m.trail then
			table.insert(words, EventConfig.PrizeLabel .. " TRAIL") -- ADMIN RED 2026-11-28: the Admin Red trail
		end
		if m.glider then
			table.insert(words, gliderName(m.glider)) -- V5 2026-11-28: the landing's glider (ADMIN GLIDER)
		end
		if m.rims then
			table.insert(words, EventConfig.PrizeLabel .. " RIMS") -- RING RUN 2026-11-27: the SKY RING rims
		end
	end
	if cash > 0 then
		table.insert(words, 1, "+$" .. tostring(cash):reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", ""))
	end
	return table.concat(words, "  ")
end

-- The results (UI/AdminRunResults): once the event is over, after a busted screen or an arrest still running, back in the world.
local function showEvent(fn: string, data: any)
	Controller.last.eventResults = { fn = fn, data = data }
	task.spawn(function()
		task.wait(0.6)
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
		local ui = player:FindFirstChild("PlayerScripts") and player.PlayerScripts:FindFirstChild("UI")
		local m = ui and ui:FindFirstChild("AdminRunResults")
		local ok, R = pcall(function(): any
			return if m then require(m :: ModuleScript) else nil
		end)
		if ok and type(R) == "table" and type(R[fn]) == "function" then
			local okS, err = pcall(R[fn], data)
			if not okS then
				warn("[AdminAbuse] event results:", err)
			end
		end
	end)
end
Controller.showEvent = showEvent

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
	EventBar = require(player.PlayerScripts.UI:WaitForChild("AdminEventBar"))
	Controller.Banner, Controller.Panel, Controller.RunBar, Controller.EventBar = Banner, Panel, RunBar, EventBar
	Net.listen("AdminAbuse", function(kind: any, data: any)
		if kind == "message" and type(data) == "table" then
			Banner.announce(data.byId, data.by, data.text, data.verified)
		elseif kind == "rsvp" and type(data) == "string" and data:match("^%d+$") then
			promptRsvp(data)
		elseif kind == "eventPaid" and type(data) == "table" then
			-- the MONEY RUN: marks just paid to me, as a line under the bar (a shared one: EVERYONE and what it gave)
			local shared = data.kind == "shared"
			local words = markWords(if shared then EventConfig.Shared.Marks else EventConfig.Own.Marks, tonumber(data.from) or 1, tonumber(data.to) or 0)
			Controller.last.eventPaid = { kind = data.kind, from = data.from, to = data.to, words = words }
			if words ~= "" then
				EventBar.toast(if shared then "EVERYONE  " .. words else words)
			end
		elseif kind == "skyPaid" and type(data) == "table" then
			-- RING RUN 2026-11-27: marks just paid to me, as a line under the bar
			local K = skyConfig()
			local words = if K then markWords(K.Marks, tonumber(data.from) or 1, tonumber(data.to) or 0) else ""
			Controller.last.skyPaid = { from = data.from, to = data.to, words = words }
			if words ~= "" and skyOn then
				-- (V5 2026-11-28: the landing's glider with its swatch disc)
				EventBar.toast(words, if K then markGlider(K.Marks, tonumber(data.from) or 1, tonumber(data.to) or 0) else nil)
			end
		elseif kind == "skyGlider" and type(data) == "table" then
			showGift(data) -- V5 2026-11-28
		elseif kind == "skyOver" and type(data) == "table" then
			showSky(data) -- RING RUN 2026-11-27
		elseif kind == "eventOver" and type(data) == "table" then
			showEvent("showEvent", data)
		elseif kind == "eventLate" and type(data) == "table" then
			showEvent("showEventMarks", data)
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
	-- (the MONEY RUN: my own late film, ordered by the server; an order given before this client was up is taken now)
	player:GetAttributeChangedSignal("EventCine"):Connect(onEventCine)
	onEventCine()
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
			local ok5, err5 = pcall(stepEvent)
			if not ok5 then
				warn("[AdminAbuse] event:", err5)
			end
			local ok7, err7 = pcall(stepSky) -- RING RUN 2026-11-27
			if not ok7 then
				warn("[AdminAbuse] ring run:", err7)
			end
		end
		if runOn then
			local ok3, err3 = pcall(RunBar.step, dt)
			if not ok3 then
				warn("[AdminAbuse] run bar:", err3)
			end
		end
		if eventOn or skyOn then -- (RING RUN 2026-11-27: one bar, either event's)
			local ok6, err6 = pcall(EventBar.step, dt)
			if not ok6 then
				warn("[AdminAbuse] event bar:", err6)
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
