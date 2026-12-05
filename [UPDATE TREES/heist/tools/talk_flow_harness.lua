-- TALK check (edit mode): runs the REAL TalkController's conversation flow (run -> lines -> shots -> offer -> accept ->
-- out -> finish) with the REAL TalkPanel (built into a folder in CoreGui: never drawn, nothing in the place or the
-- undo list), a fake person and fake MissionTalk / MissionAccept remotes; the camera step and the input binding aren't
-- run. Then a CALL on the real call card (TalkController.call). Catches runtime errors and checks:
--   * every line types out BY ITSELF (no click): letters appear within a frame or two of the line starting, at CPS,
--     the newest letters fading in (<font transparency>), the line done without any input (the 2026-11-06 bug: nothing
--     ever stepped the panel, so a line sat invisible until a click finished it);
--   * a click mid-line shows the whole line at once; the next click moves on;
--   * the voice (muted here: its group at volume 0; TalkPanel.debugVoice: every sound's start, length and end): the
--     sounds played whole one after another while a line reveals (user, 2026-11-06: "just use a reverb, higher pitched,
--     faster sfx of the 4 sounds i gave you"), every one at its voice's pitch (user, then: "slightly higher pitch use for
--     girls and slightly lower pitch use for guys", then "make girl npcs pitched higher then they are now and guy npcs
--     should be pitched like the girl ones are": VOICE.pitch by the speaker's Cast gender, the men where the women were
--     (x1.1), the women higher, under the old x1.3; the same for everyone in a group) x its file's own factor: the talk
--     (rosa) at the women's, the call (THE BOSS) at the men's; every person of Config.People has a Cast gender (the
--     coordinator's list); a file switched off (`off`) never plays; each
--     levelled (its Volume x its RMS = VOICE.level), each next one starting before the last one ends (no gap; also
--     frame by frame: no frame with nothing sounding once the voice began, mid-reveal; a gap or a frame of silence
--     while Studio's edit view itself stopped drawing (a render frame over 2.5 x the run's median: the voice and the
--     typing run on RenderStepped, this reader on task.wait) is told apart and not the engine's), each line opening
--     on a different sound than the line before and than the last sound heard, and silence within the voice's fade
--     once the line is fully shown, by itself or by a click; then nothing left playing and the voice's RenderStepped
--     gone;
--   * "player" lines are skipped (a fake convo with one);
--   * one talk for a quest's end and the next (user, 2026-11-06: "if lets say you talk to someone + get a quest form
--     them, dont make it so players have to talk twice, just do it all in 1 convo"): a reply with `next` (MISSION: that
--     person's quest that can start now) goes straight on in the same talk, never closing or ending in between: the
--     reward chip shows on the arrive lines and shrinks away as the next quest's lines start (never on its card), the
--     card is next.offer's with next.reward / next.time, it ignores an ACCEPT the moment it shows (TalkController.Timing
--     .NextArm; LATER always goes), ACCEPT sends MissionAccept(next.offer) once with a nod, LATER plays "back". Cases:
--     arrive + next (ACCEPT), arrive alone, the giver's thanks + a repeat's next, next picked LATER, an `offer` reply
--     (today's card: an ACCEPT taken at once), a leave during the arrive lines, a next with no lines of its own; their
--     sounds are checked at their own speakers' voices;
--   * the call: lines move on by themselves after their read time, TalkActive is never touched, a second call replaces
--     the first, the card closes at the end.
-- Run:  local HS = game:GetService("HttpService")
--       return loadstring(HS:GetAsync("http://127.0.0.1:58761/%5BUPDATE%20TREES/heist/tools/talk_flow_harness.lua", true))()()
-- opts: { disk = true (the files on disk instead of Studio's scripts), reply = {...}, pick = "accept" | "later",
--         call = false (skip the call part), callConvo = "boss_done",
--         slow = 15 (every frame held to at least 1 / 15 s by a busy RenderStepped: a slow phone's frame rate; it lets go
--         by itself after slowFor = 45 s whatever happens: a play test stops the edit view's frames, which would hold a run),
--         tpUrl = "http://..." (TalkPanel's source from there instead: e.g. an older copy, to compare) }
return function(opts)
	opts = opts or {}
	assert(game.Name == "heist.rbxl", "heist only")
	local SES = game:GetService("ScriptEditorService")
	local HS = game:GetService("HttpService")
	local CoreGui = game:GetService("CoreGui")
	local BASE = "http://127.0.0.1:58761/%5BUPDATE%20TREES/heist/src/"
	local UIF = game.StarterPlayer.StarterPlayerScripts.UI
	local CTL = game.StarterPlayer.StarterPlayerScripts.Controllers
	local function source(inst: Instance, file: string): string
		if opts.disk then
			return (string.gsub(HS:GetAsync(BASE .. file, true), "\r", ""))
		end
		return SES:GetEditorSource(inst :: any)
	end
	local log = {}
	local fails = 0
	local function L(s)
		table.insert(log, s)
	end
	local function check(ok, what)
		if not ok then
			fails += 1
		end
		L((if ok then "  ok   " else "  FAIL ") .. what)
	end

	-- the fake player (in the car: the camera restore is skipped)
	local attrs = { ClientMode = "Driving", TalkActive = true }
	local attrWrites = {}
	local folder = Instance.new("Folder")
	folder.Name = "TALK_flow_harness"
	folder.Parent = CoreGui
	local pg = Instance.new("Folder")
	pg.Name = "PlayerGui"
	pg.Parent = folder
	local fakePlayer = {
		Name = "Harness", DisplayName = "Harness", Character = nil, UserId = 1, PlayerGui = pg,
		GetAttribute = function(_, k)
			return attrs[k]
		end,
		SetAttribute = function(_, k, v)
			attrs[k] = v
			table.insert(attrWrites, k)
		end,
		CharacterRemoving = { Connect = function() end },
	}

	-- the REAL TalkPanel, its blip Sounds in our folder
	local tpInst = UIF.TalkPanel
	local tpSrc = if opts.tpUrl then (string.gsub(HS:GetAsync(opts.tpUrl, true), "\r", "")) else source(tpInst, "StarterPlayer/StarterPlayerScripts/UI/TalkPanel.luau")
	local tpFn = assert(loadstring(tpSrc, "=TalkPanel(harness)"))
	setfenv(tpFn, setmetatable({ script = tpInst }, { __index = getfenv(0) }))
	local TP = tpFn()
	local sounds = Instance.new("Folder")
	sounds.Name = "Sounds"
	sounds.Parent = folder
	TP.soundParent = sounds
	TP.mute = true
	TP.debugVoice = {} -- (every sound's record: its start, length, when its fade-out began and how long it was)
	-- (opts.slow) a slow device: every frame held to at least 1 / opts.slow s; never longer than opts.slowFor s
	-- every render frame's time (os.clock): the voice and the typing run on RenderStepped, this harness's reader on
	-- task.wait, so a stretch with no render frames (Studio's edit view not drawing) shows as silence the engine had no
	-- frame to fill; those are told apart (stallAt)
	local frameT: { number } = {}
	local frameConn = game:GetService("RunService").RenderStepped:Connect(function()
		table.insert(frameT, os.clock())
	end)
	local function medianFrame(): number
		local d = {}
		for k = 2, #frameT do
			table.insert(d, frameT[k] - frameT[k - 1])
		end
		table.sort(d)
		return if #d > 0 then d[math.ceil(#d / 2)] else 1 / 60
	end
	-- the longest render frame overlapping [t0, t1] (a frame = the interval between two RenderStepped)
	local function longestFrameIn(t0: number, t1: number): number
		local worst = 0
		for k = 2, #frameT do
			local fa, fb = frameT[k - 1], frameT[k]
			if fa > t1 then
				break
			end
			if fb >= t0 then
				worst = math.max(worst, fb - fa)
			end
		end
		-- the frame still open at t1 (no render frame since)
		local last = frameT[#frameT]
		if last and last < t1 then
			worst = math.max(worst, t1 - last)
		end
		return worst
	end
	local slowConn: RBXScriptConnection? = nil
	local slowFrames, slowT0 = 0, os.clock()
	if opts.slow then
		local step = 1 / opts.slow
		local last = os.clock()
		local cap = opts.slowFor or 45
		slowConn = game:GetService("RunService").RenderStepped:Connect(function()
			if os.clock() - slowT0 > cap then
				if slowConn then
					slowConn:Disconnect()
				end
				return
			end
			while os.clock() - last < step do
			end
			last = os.clock()
			slowFrames += 1
		end)
	end
	local fakeUI = {
		phone = false, scale = 1, input = "Keyboard", tabletK = 1, player = fakePlayer,
		_t = function(_, v)
			return v
		end,
	}

	-- the REAL TalkController, its internals exposed
	local tcInst = CTL.TalkController
	local src = source(tcInst, "StarterPlayer/StarterPlayerScripts/Controllers/TalkController.luau")
	local a = string.find(src, "\nreturn TalkController%s*$")
	assert(a, "no final return")
	src = string.sub(src, 1, a) .. [[
return TalkController, {
	run = run, finish = function(s) finish(s, nil) end, pickSide = pickSide, chooseShot = chooseShot,
	setup = function(cfg, cast, npc, pan, tpm, u) Config, Cast, NpcController, panel = cfg, cast, npc, pan; TalkPanel = tpm; UIC = u; UIKit = { sound = function() end } end,
	setSession = function(s) session = s end,
	setSound = function(f) UIKit = { sound = f } end,
	callState = function() return callState end,
	callCard = function() return callCard end,
	callTick = callTick,
	pending = function() return pendingCall end,
}
]]
	local fn, err = loadstring(src, "=TalkController(harness)")
	assert(fn, err)
	-- fake remotes
	local reply = opts.reply or { ok = true, npc = "rosa", convo = "rosa_offer", offer = "firstflight", reward = 1000, first = true }
	local accepted = nil
	local acceptCalls = 0
	local remotes = {
		FindFirstChild = function(_, name)
			if name == "MissionTalk" then
				return { InvokeServer = function(_, npc)
					L("MissionTalk(" .. tostring(npc) .. ")")
					return reply
				end }
			elseif name == "MissionAccept" then
				return { FireServer = function(_, id)
					accepted = id
					acceptCalls += 1
					L("MissionAccept(" .. tostring(id) .. ")")
				end }
			end
			return nil
		end,
	}
	local RS = game:GetService("ReplicatedStorage")
	local fakeRS = setmetatable({}, {
		__index = function(_, k)
			if k == "FindFirstChild" then
				return function(_, name)
					if name == "Remotes" then
						return remotes
					end
					return RS:FindFirstChild(name)
				end
			end
			local v = (RS :: any)[k]
			if type(v) == "function" then
				return function(_, ...)
					return v(RS, ...)
				end
			end
			return v
		end,
	})
	local fakePlayers = setmetatable({ LocalPlayer = fakePlayer }, { __index = function(_, k)
		return (game:GetService("Players") :: any)[k]
	end })
	-- (the call's key binding is real ContextActionService: harmless in edit mode, unbound at the end)
	local fakeGame = setmetatable({}, {
		__index = function(_, k)
			if k == "GetService" then
				return function(_, name)
					if name == "Players" then
						return fakePlayers
					elseif name == "ReplicatedStorage" then
						return fakeRS
					end
					return game:GetService(name)
				end
			end
			local v = (game :: any)[k]
			if type(v) == "function" then
				return function(_, ...)
					return v(game, ...)
				end
			end
			return v
		end,
	})
	setfenv(fn, setmetatable({ game = fakeGame, script = tcInst }, { __index = getfenv(0) }))
	local TC, I = fn()
	-- data (from disk with opts.disk, else Studio's)
	local Config, Cast, Places
	if opts.disk then
		local function mod(file)
			local f = assert(loadstring((string.gsub(HS:GetAsync(BASE .. "ReplicatedStorage/Shared/Missions/" .. file .. ".luau", true), "\r", "")), "=" .. file))
			return f()
		end
		Config, Cast, Places = mod("Config"), mod("Cast"), mod("Places")
	else
		local m = game.ReplicatedStorage.Shared.Missions:Clone()
		m.Parent = CoreGui -- (not the place: nothing in the undo list)
		Config, Cast, Places = require(m.Config), require(m.Cast), require(m.Places)
		m:Destroy()
	end
	local npcId = reply.npc or "rosa"
	local spot = Places.Spots[Config.People[npcId].spot].cf
	local mouths = 0
	local talkingLog, emotes = {}, {}
	local fakeNpc = {
		facePos = function()
			return spot.Position + Vector3.new(0, 4.6, 0)
		end,
		setTalking = function(id, on)
			L("setTalking " .. id .. " " .. tostring(on))
			table.insert(talkingLog, id .. " " .. tostring(on))
		end,
		setLook = function() end,
		mouth = function()
			mouths += 1
		end,
		emote = function(id, name)
			L("emote " .. id .. " " .. tostring(name))
			table.insert(emotes, id .. " " .. tostring(name))
			return true
		end,
		shownNpc = function()
			return nil
		end,
	}
	local panel = TP.new(fakeUI)
	I.setup(Config, Cast, fakeNpc, panel, TP, fakeUI)
	panel.onAdvance = TC.advance
	panel.onLeave = TC.leave
	panel:open()
	local head = spot.Position + spot.LookVector * 5 + Vector3.new(0, 4.6, 0)
	local F = ((head - spot.Position) * Vector3.new(1, 0, 1)).Unit
	local s: any = {
		npc = npcId, alive = true, phase = "talk", t0 = os.clock() - 1, car = true, F = F, R = Vector3.yAxis:Cross(F), side = 1,
		H = spot.Position + Vector3.new(0, 4.6, 0), P = head, spot = spot.Position, shot = nil, shotT0 = os.clock(), keep = 1,
		from = nil, fromT0 = 0, outFrom = nil, outT0 = 0, outLen = 0.85,
		saved = { cf = CFrame.new(), focus = CFrame.new(), fov = 70, rootPos = nil, kind = Enum.CameraType.Custom },
		speaker = "npc", advance = false, leaving = false, resp = nil, lastPose = nil, autoRotate = nil, turnFrom = nil, turnTo = nil,
		playerJaw = 0, playerJawAt = 0, playerJawT = 0, dof = nil, dofW = 0, modalWas = nil, lettered = false, lastShots = {},
		npcLines = 0, solo = false, glass = nil,
	}
	I.setSession(s)
	s.side = I.pickSide(s)

	local logging = true

	-- the reader: watches each line type out by itself; on line 2 clicks after a few letters (the whole line shows),
	-- otherwise waits until it is out, then clicks to go on
	L("== talk (" .. tostring(reply.convo) .. ")")
	local lineN, lastText, reading = 0, nil, true
	local seen = {}
	task.spawn(function()
		local cur: any = nil
		while reading do
			if panel.offerOn then
				task.wait(0.2)
				L("  offer card up: picks " .. (if opts.pick == "later" then "LATER" else "ACCEPT"))
				panel:pick(if opts.pick == "later" then 2 else 1)
			end
			local chars = panel.typer and panel.typer.chars
			local text = chars and table.concat(chars) or ""
			if s.alive and s.resp and text ~= "" and text ~= lastText and panel.typing then
				lastText = text
				lineN += 1
				cur = { n = lineN, text = text, t0 = os.clock(), played0 = TP.played, firstAt = nil, fadeSeen = false, tailSeen = false, clicked = false, frames = 0, voiced = 0, speaker = panel.plateText.Text }
				table.insert(seen, cur)
			end
			if cur and not cur.done then
				local typed = panel.typer.typed
				if typed > 0 and not cur.firstAt then
					cur.firstAt = os.clock() - cur.t0
				end
				cur.frames += 1
				if TP.voicePlaying() > 0 then
					cur.voiced += 1
					cur.heardYet = true
				elseif cur.heardYet and panel.typing then
					-- a frame with nothing sounding after the voice began, mid-reveal: the engine's only if the edit view
					-- drew normally since the last look (stallFrames otherwise: no frame for the engine to start in)
					local nowT = os.clock()
					local med = medianFrame()
					local worst = longestFrameIn(cur.lastLook or nowT, nowT)
					if worst > 2.5 * med and worst > med + TP.VOICE.join then
						cur.stallFrames = (cur.stallFrames or 0) + 1
					else
						cur.holes = (cur.holes or 0) + 1
					end
				end
				cur.lastLook = os.clock()
				local shown = panel.text.Text
				if string.find(shown, '<font transparency="0.', 1, true) then
					cur.fadeSeen = true
				end
				if string.find(shown, '<font transparency="1">', 1, true) then
					cur.tailSeen = true
				end
				if cur.n == 2 and not cur.clicked and typed >= 5 and panel.typing then
					cur.clicked = true
					cur.clickTyped = typed
					TC.advance() -- (a click while it types)
					cur.afterClick = { typing = panel.typing, typed = panel.typer.typed, of = #panel.typer.chars, plain = not string.find(panel.text.Text, "<font", 1, true) }
				end
				if not panel.typing then
					cur.done = true
					cur.doneAt = os.clock() - cur.t0
					cur.played = TP.played - cur.played0
					cur.typedOut = panel.typer.typed == #panel.typer.chars
					cur.gender = panel.gender
					task.wait(TP.VOICE.fade + 0.05)
					cur.afterFade = TP.voicePlaying()
					task.wait(0.15) -- (reads it)
					TC.advance()
				end
			end
			task.wait()
		end
	end)
	local okRun, errRun = pcall(I.run, s)
	reading = false
	L("run " .. (if okRun then "ok" else "ERROR " .. tostring(errRun)) .. "; phase " .. tostring(s.phase))
	for _, c in seen do
		L(string.format("  line %d %s (%d letters): first letter after %s s, done after %s s with no click%s; fade-in %s, hidden tail %s; voice: %d sounds (gender %s), sounding %d%% of the reveal's frames (%d of %d), frames with nothing sounding once it began: %d, sounds still audible %.2f s after it was shown: %d",
			c.n, c.speaker or "?", #c.text, if c.firstAt then string.format("%.3f", c.firstAt) else "never", if c.doneAt then string.format("%.2f", c.doneAt) else "never",
			if c.clicked then string.format(" (CLICKED at letter %d)", c.clickTyped) else "", tostring(c.fadeSeen), tostring(c.tailSeen),
			c.played or -1, tostring(c.gender), if c.frames > 0 then math.floor(c.voiced / c.frames * 100 + 0.5) else -1, c.voiced, c.frames, c.holes or 0, TP.VOICE.fade + 0.05, c.afterFade or -1))
		if c.clicked and c.afterClick then
			L(string.format("    after the click: typing %s, typed %d / %d, plain text (no fade / hidden tail) %s", tostring(c.afterClick.typing), c.afterClick.typed, c.afterClick.of, tostring(c.afterClick.plain)))
		end
	end
	local convo = Config.Convos[reply.convo] or {}
	check(#seen == #convo, string.format("every line was shown (%d of %d)", #seen, #convo))
	local firstOk, doneOk = true, true
	for _, c in seen do
		if not c.firstAt or c.firstAt > 0.2 then
			firstOk = false
		end
		if not c.clicked and not c.typedOut then
			doneOk = false
		end
	end
	check(firstOk, "each line's first letter showed within 0.2 s by itself")
	check(doneOk, "each unclicked line typed out completely with no input")
	check(seen[1] ~= nil and seen[1].fadeSeen and seen[1].tailSeen, "the newest letters fade in and the rest is hidden while typing")
	check(seen[2] == nil or (seen[2].afterClick ~= nil and seen[2].afterClick.typing == false and seen[2].afterClick.plain), "a click mid-line shows the whole line at once")
	local voiceOk, stopOk, coverOk, holes, stallFrames = true, true, true, 0, 0
	for _, c in seen do
		if (c.played or 0) < 1 then
			voiceOk = false
		end
		holes += c.holes or 0
		stallFrames += c.stallFrames or 0
		if (c.afterFade or 0) > 0 then
			stopOk = false
		end
		if not c.clicked and c.frames > 0 and c.voiced / c.frames < 0.6 then
			coverOk = false
		end
	end
	check(voiceOk, "every line's reveal played the voice")
	check(coverOk, "the voice sounds through most of each reveal (>= 60 % of its frames)")
	check(holes == 0, string.format("once the voice begins it never drops out while the line reveals (%d frames with nothing sounding; %d more while the edit view itself wasn't drawing)", holes, stallFrames))
	check(stopOk, "the voice is silent once a line is fully shown (by itself or by a click)")
	check(mouths > 0, string.format("the mouth moved with the letters (%d calls)", mouths))
	local okF, errF = pcall(I.finish, s)
	L("finish " .. (if okF then "ok" else "ERROR " .. tostring(errF)) .. "; alive " .. tostring(s.alive))
	L("accepted " .. tostring(accepted) .. "; TalkActive now " .. tostring(attrs.TalkActive))
	check(attrs.TalkActive == nil, "TalkActive cleared after the talk")
	-- a stray "player" line is never shown
	do
		Config.Convos.__harness_mixed = {
			{ who = "npc", text = "First." }, { who = "player", text = "PLAYER LINE" }, { who = "npc", text = "Second." },
		}
		reply = { ok = true, npc = npcId, convo = "__harness_mixed" }
		local s2 = table.clone(s)
		s2.alive, s2.phase, s2.leaving, s2.advance, s2.resp, s2.shot, s2.npcLines, s2.t0 = true, "talk", false, false, nil, nil, 0, os.clock() - 1
		I.setSession(s2)
		attrs.TalkActive = true
		panel:open()
		local shownTexts = {}
		local watching = true
		task.spawn(function()
			local last = nil
			while watching do
				local text = table.concat(panel.typer.chars)
				if text ~= "" and text ~= last then
					last = text
					table.insert(shownTexts, text)
				end
				if not panel.typing and s2.resp and text ~= "" then
					TC.advance()
				end
				task.wait()
			end
		end)
		pcall(I.run, s2)
		watching = false
		pcall(I.finish, s2)
		check(#shownTexts == 2 and not table.find(shownTexts, "PLAYER LINE"), "a who = \"player\" line is skipped (shown: " .. table.concat(shownTexts, " / ") .. ")")
		Config.Convos.__harness_mixed = nil
	end

	-- one talk for a quest's end and the person's next quest (header): each case runs the real run() on a reply, a reader
	-- clicking through every line (a click to show it whole, a click to go on) and, on the card, an ACCEPT the moment it
	-- shows (a press meant for the line before), then its pick
	local voiceExpect: { [number]: string } = {} -- (debugVoice index -> the Cast gender of that case's speaker)
	do
		L("== one talk: a quest's end, then the person's next quest (replies with `next`)")
		local uiSounds: { string } = {}
		I.setSound(function(kind)
			table.insert(uiSounds, kind)
		end)
		local ARM = TC.Timing.NextArm
		local function texts(root: Instance): string
			local out = {}
			for _, d in root:GetDescendants() do
				if d:IsA("TextLabel") and d.Text ~= "" then
					table.insert(out, d.Text)
				end
			end
			return table.concat(out, " ")
		end
		local function convoTexts(...): { string }
			local out = {}
			for _, key in { ... } do
				for _, ln in Config.Convos[key] or {} do
					if (ln.who or "npc") ~= "player" then
						table.insert(out, ln.text)
					end
				end
			end
			return out
		end
		local function lineTexts(r: any): { string }
			local out = {}
			for _, ln in r.lines do
				table.insert(out, ln.text)
			end
			return out
		end
		local function same(a: { string }, b: { string }): boolean
			if #a ~= #b then
				return false
			end
			for k = 1, #a do
				if a[k] ~= b[k] then
					return false
				end
			end
			return true
		end
		local function has(list: { string }, v: string): boolean
			return table.find(list, v) ~= nil
		end
		local function talkCase(name: string, rep: any, o: any): any
			reply = rep
			accepted, acceptCalls = nil, 0
			table.clear(uiSounds)
			table.clear(emotes)
			local vFrom = #(TP.debugVoice or {}) + 1
			local st = table.clone(s)
			st.npc = rep.npc
			st.alive, st.phase, st.leaving, st.advance, st.resp, st.shot, st.npcLines, st.t0 = true, "talk", false, false, nil, nil, 0, os.clock() - 1
			I.setSession(st)
			attrs.TalkActive = true
			panel:chip(nil)
			panel:open()
			local r: any = { lines = {}, card = nil, closes = 0, talking0 = #talkingLog, chipHiddenAt = nil }
			panel.close = function(self, ...)
				r.closes += 1
				return TP.close(self, ...)
			end
			local chipConn = panel.chipF:GetPropertyChangedSignal("Visible"):Connect(function()
				if #r.lines > 0 and not panel.chipF.Visible and not r.chipHiddenAt then
					r.chipHiddenAt = os.clock()
				end
			end)
			local watching = true
			task.spawn(function()
				local lastT = nil
				while watching do
					if panel.offerOn and not r.card then
						local c: any = {
							at = os.clock(), title = panel.offerTitle.Text, info = texts(panel.offerInfo), chip = panel.chipF.Visible,
							closes = r.closes, phase = st.phase, talking = #talkingLog - r.talking0, active = attrs.TalkActive,
						}
						r.card = c
						panel:pick(1) -- (an ACCEPT the moment it shows)
						c.earlyTaken = not panel.offerOn
						if panel.offerOn then
							if o.pick == "later" then
								panel:pick(2) -- (LATER at once: it always goes)
							else
								task.wait(ARM + 0.05)
								panel:pick(1)
							end
							c.pickedAfter = os.clock() - c.at
						end
					end
					local text = table.concat(panel.typer.chars)
					if st.resp and panel.isOpen and not panel.offerOn and text ~= "" and text ~= lastT then
						lastT = text
						table.insert(r.lines, { text = text, at = os.clock(), speaker = panel.plateText.Text, chip = panel.chipF.Visible, chipText = texts(panel.chipF) })
						if o.leaveAt == #r.lines then
							task.wait(0.05)
							TC.leave()
						else
							task.wait(0.1)
							TC.advance() -- (the whole line)
							task.wait(0.05)
							TC.advance() -- (on)
						end
					end
					task.wait()
				end
			end)
			local okR, errR = pcall(I.run, st)
			watching = false
			chipConn:Disconnect()
			r.ok, r.err = okR, errR
			r.phase = st.phase
			r.last = TC.state().last or {}
			r.accepted, r.acceptCalls = accepted, acceptCalls
			r.heard = table.clone(uiSounds)
			r.emotes = table.clone(emotes)
			panel.close = nil
			pcall(I.finish, st)
			r.activeAfter = attrs.TalkActive
			local g = Cast.People[rep.npc] and Cast.People[rep.npc].gender
			for k = vFrom, #(TP.debugVoice or {}) do
				voiceExpect[k] = g
			end
			local shown = {}
			for _, ln in r.lines do
				table.insert(shown, ln.speaker .. (if ln.chip then " [chip " .. ln.chipText .. "]" else ""))
			end
			local card = "none"
			if r.card then
				card = string.format("%s [%s], chip %s%s%s", r.card.title, r.card.info, if r.card.chip then "ON" else "off",
					if r.card.earlyTaken then ", an ACCEPT the moment it showed: taken" else ", an ACCEPT the moment it showed: ignored",
					if r.card.pickedAfter then string.format(", picked %.2f s after it showed", r.card.pickedAfter) else "")
			end
			L(string.format("  %s: run %s; %d lines (%s); card %s; MissionAccept %s x%d; sounds %s; emotes %s; panel closed %d time(s); phase %s",
				name, if okR then "ok" else "ERROR " .. tostring(errR), #r.lines, table.concat(shown, ", "), card,
				tostring(r.accepted), r.acceptCalls, table.concat(r.heard, " "), table.concat(r.emotes, " "), r.closes, tostring(r.phase)))
			if r.chipHiddenAt and r.lines[1] then
				L(string.format("    chip gone %.2f s after the first line", r.chipHiddenAt - r.lines[1].at))
			end
			return r
		end

		-- (a) arrive at a talk target (VIX's THE ENGINEER, at NOVA) + NOVA's CLOUD RINGS, ACCEPT
		local cA = talkCase("arrive + next (meetnova -> CLOUD RINGS), ACCEPT", {
			ok = true, npc = "nova", convo = "nova_meet", done = true, mission = "meetnova", reward = 600, first = true,
			next = { convo = "nova_offer", offer = "cloudring", reward = 3000, time = 120, first = true },
		}, {})
		local wantA = convoTexts("nova_meet", "nova_offer")
		local arriveN = #convoTexts("nova_meet")
		check(cA.ok and same(lineTexts(cA), wantA), string.format("arrive + next: the arrive lines, then the next quest's, in one talk (%d of %d lines, in order)", #cA.lines, #wantA))
		local plateOk = #cA.lines > 0
		for _, ln in cA.lines do
			if ln.speaker ~= "NOVA" then
				plateOk = false
			end
		end
		check(plateOk, "arrive + next: every line is NOVA's (one person, one talk)")
		local chipOn = cA.lines[1] ~= nil and string.find(cA.lines[1].chipText, "600", 1, true) ~= nil
		for k = 1, arriveN do
			chipOn = chipOn and cA.lines[k] ~= nil and cA.lines[k].chip == true
		end
		check(chipOn, "arrive + next: the reward just paid (+600) shows on the arrive lines")
		local nextAt = cA.lines[arriveN + 1] and cA.lines[arriveN + 1].at
		local gone = if cA.chipHiddenAt and nextAt then cA.chipHiddenAt - nextAt else nil
		check(gone ~= nil and gone >= -0.05 and gone <= 0.35 and cA.card ~= nil and cA.card.chip == false,
			string.format("arrive + next: the chip shrinks away as the next quest's lines start (gone %s s after their first line) and is not on the card", if gone then string.format("%.2f", gone) else "never"))
		check(cA.card ~= nil and cA.card.closes == 0 and cA.card.phase == "talk" and cA.card.talking == 0 and cA.card.active == true,
			"arrive + next: one talk: up to the card the panel never closed and the talk never ended or restarted (TalkActive kept)")
		check(cA.card ~= nil and cA.card.title == "CLOUD RINGS" and string.find(cA.card.info, "3,000", 1, true) ~= nil and string.find(cA.card.info, "2:00", 1, true) ~= nil,
			"arrive + next: the card is next.offer's with next.reward / next.time (CLOUD RINGS, 3,000, 2:00)")
		check(cA.card ~= nil and cA.card.earlyTaken == false and (cA.card.pickedAfter or 0) >= ARM,
			string.format("arrive + next: an ACCEPT the moment the card shows is ignored, one after NextArm (%s s) is taken", tostring(ARM)))
		check(cA.accepted == "cloudring" and cA.acceptCalls == 1 and has(cA.heard, "confirm") and not has(cA.heard, "back") and has(cA.emotes, "nova nod")
			and cA.last.accepted == "cloudring" and cA.last.next == "cloudring",
			"arrive + next: ACCEPT sends MissionAccept(cloudring) once, the confirm sound, NOVA nods")
		check(cA.phase == "out" and cA.closes == 1 and cA.activeAfter == nil, "arrive + next: then out (the panel closed once, at the end), TalkActive cleared")

		-- (b) arrive alone: no `next` (nothing of that person's can start now)
		local cB = talkCase("arrive alone (meetnova, no next)", {
			ok = true, npc = "nova", convo = "nova_meet", done = true, mission = "meetnova", reward = 600, first = true,
		}, {})
		check(cB.ok and same(lineTexts(cB), convoTexts("nova_meet")) and cB.card == nil and cB.acceptCalls == 0 and cB.last.next == nil and cB.phase == "out",
			"arrive alone (no next): its lines, no card, nothing accepted, out")

		-- (c) the giver's thanks on return (RAY after CRUSHER) + a REPEAT of his LOSE THEM (first = false, the repeat's pay)
		local cC = talkCase("thanks + a repeat's next (yard -> LOSE THEM again)", {
			ok = true, npc = "ray", convo = "ray_done", cleared = "yard",
			next = { convo = "ray_escape_offer", offer = "losethem", reward = 500, first = false, repeatShare = 0.25 },
		}, {})
		local chipNever = #cC.lines > 0
		for _, ln in cC.lines do
			if ln.chip then
				chipNever = false
			end
		end
		check(cC.ok and same(lineTexts(cC), convoTexts("ray_done", "ray_escape_offer")) and chipNever,
			"thanks + next: RAY's thanks, then his next quest's lines, one talk (no reward chip: the thanks pays nothing)")
		check(cC.card ~= nil and cC.card.title == "LOSE THEM" and string.find(cC.card.info, "500", 1, true) ~= nil and not string.find(cC.card.info, ":", 1, true),
			"thanks + a repeat's next: the card shows the repeat's reward (500) and no time limit (LOSE THEM has none)")
		check(cC.accepted == "losethem" and cC.acceptCalls == 1 and has(cC.emotes, "ray nod"), "thanks + next: ACCEPT sends MissionAccept(losethem), RAY nods")

		-- (d) arrive at KENJI (DEX's SPARE KEY) + his KEY RUN, picked LATER
		local cD = talkCase("arrive + next, LATER (vip -> KEY RUN)", {
			ok = true, npc = "kenji", convo = "kenji_vip", done = true, mission = "vip", reward = 800, first = true,
			next = { convo = "kenji_offer", offer = "keyrun", reward = 1500, time = 120, first = true },
		}, { pick = "later" })
		check(cD.ok and same(lineTexts(cD), convoTexts("kenji_vip", "kenji_offer")) and cD.card ~= nil and cD.card.title == "KEY RUN"
			and string.find(cD.card.info, "1,500", 1, true) ~= nil and string.find(cD.card.info, "2:00", 1, true) ~= nil,
			"next, LATER: KENJI's lines, then the KEY RUN card (1,500, 2:00)")
		check(cD.card ~= nil and cD.card.earlyTaken == false and cD.card.pickedAfter ~= nil and cD.card.pickedAfter < ARM,
			"next, LATER: LATER goes at once (inside NextArm)")
		check(cD.accepted == nil and cD.acceptCalls == 0 and has(cD.heard, "back") and not has(cD.heard, "confirm") and cD.last.later == "keyrun"
			and not has(cD.emotes, "kenji nod") and cD.phase == "out",
			"next, LATER: nothing accepted, the back sound, no nod, out")

		-- (e) an `offer` reply (today's path): unchanged, its card takes an ACCEPT at once
		local cE = talkCase("an offer reply (today's card)", {
			ok = true, npc = "rosa", convo = "rosa_offer", offer = "firstflight", reward = 1000, first = true,
		}, {})
		check(cE.ok and same(lineTexts(cE), convoTexts("rosa_offer")) and cE.card ~= nil and cE.card.title == "FIRST FLIGHT" and cE.card.earlyTaken == true
			and cE.accepted == "firstflight" and cE.acceptCalls == 1 and cE.last.next == nil,
			"an offer reply plays as before: its lines, its card, an ACCEPT taken at once")

		-- (f) a leave (Esc / B / the X) during the arrive lines: the talk ends there
		local cF = talkCase("a leave during the arrive lines", {
			ok = true, npc = "nova", convo = "nova_meet", done = true, mission = "meetnova", reward = 600, first = true,
			next = { convo = "nova_offer", offer = "cloudring", reward = 3000, time = 120, first = true },
		}, { leaveAt = 1 })
		check(cF.ok and #cF.lines == 1 and cF.card == nil and cF.acceptCalls == 0 and cF.last.next == nil and cF.phase == "out",
			"a leave during the arrive lines ends the talk: no next lines, no card, nothing accepted")

		-- (g) a next whose convo has no lines: its card straight after the arrive lines
		local cG = talkCase("next with no lines of its own", {
			ok = true, npc = "nova", convo = "nova_meet", done = true, mission = "meetnova", reward = 600, first = true,
			next = { convo = "__harness_none", offer = "cloudring", reward = 3000, time = 120, first = true },
		}, {})
		check(cG.ok and same(lineTexts(cG), convoTexts("nova_meet")) and cG.card ~= nil and cG.card.title == "CLOUD RINGS" and cG.card.chip == false
			and cG.accepted == "cloudring",
			"next with no lines of its own: its card right after the arrive lines, the chip already gone")

		I.setSound(function() end)
		attrs.TalkActive = nil
	end
	panel:destroy()

	-- the call
	local callFrom: number? = nil
	if opts.call ~= false then
		local convoKey = opts.callConvo or "boss_done"
		local cLines = Config.Convos[convoKey]
		L("== call (" .. convoKey .. ", " .. tostring(cLines and #cLines) .. " lines) from boss")
		attrs = { ClientMode = "Driving" }
		table.clear(attrWrites)
		I.setSession(nil)
		callFrom = #(TP.debugVoice or {}) -- (the voice's records from here on are the call's: THE BOSS's)
		local played0 = TP.played
		local t0 = os.clock()
		local okC = TC.call("boss", convoKey)
		check(okC == true, "TalkController.call started")
		local card = I.callCard()
		local lineTimes = {}
		local lastLine = 0
		local speeds = {}
		local guard = os.clock()
		while os.clock() - guard < 25 do
			local st = I.callState()
			if st.line ~= lastLine then
				lastLine = st.line
				table.insert(lineTimes, string.format("%d@%.2f", st.line, os.clock() - t0))
			end
			for _, d in sounds:GetDescendants() do
				if d:IsA("Sound") and d.IsPlaying and d.Volume > 0.001 then
					speeds[string.format("%s@%.2f", string.match(d.Name, "^Voice(%d+)") or "?", d.PlaybackSpeed)] = true
				end
			end
			if not st.open then
				break
			end
			task.wait()
		end
		local total = os.clock() - t0
		local spd = {}
		for k in speeds do
			table.insert(spd, k)
		end
		table.sort(spd)
		local npcLines = 0
		for _, ln in cLines do
			if (ln.who or "npc") ~= "player" then
				npcLines += 1
			end
		end
		L(string.format("  lines started at %s; closed after %.2f s with no input; sounds %d; speeds seen (file@speed) %s", table.concat(lineTimes, " "), total, TP.played - played0, table.concat(spd, " ")))
		check(#lineTimes == npcLines and not I.callState().open, "the call played every (person's) line by itself and closed")
		check(#attrWrites == 0 and attrs.TalkActive == nil, "the call never touched TalkActive (or any player attribute)")
		check(card ~= nil and card.gui.Enabled == false or (card and not card.isOpen), "the card is closed")
		-- click through: a click while it types finishes the line, the next goes on
		local okC2 = TC.call("boss", convoKey)
		task.wait(0.15)
		local typingBefore = card.typing
		card.onAdvance() -- (a tap on the card)
		local afterTap = { typing = card.typing, plain = not string.find(card.text.Text, "<font", 1, true), line = I.callState().line }
		card.onAdvance()
		task.wait(0.1)
		local lineAfter = I.callState().line
		L(string.format("  tap while typing (typing %s): typing %s, plain %s, line %d; second tap: line %d", tostring(typingBefore), tostring(afterTap.typing), tostring(afterTap.plain), afterTap.line, lineAfter))
		check(okC2 and typingBefore and not afterTap.typing and afterTap.plain and lineAfter == afterTap.line + 1, "tap = whole line, tap again = next line")
		-- a second call replaces the first
		local okC3 = TC.call("boss", "boss_hello")
		task.wait(0.1)
		local st3 = I.callState()
		check(okC3 and st3.convo == "boss_hello" and st3.line == 1, "a new call replaces the one on the card (now " .. tostring(st3.convo) .. " line " .. tostring(st3.line) .. ")")
		-- a talk starting ends it (TalkController.endCall, as start() does)
		TC.endCall(true)
		task.wait(0.05)
		check(not I.callState().open and not card.isOpen and card.gui.Enabled == false, "endCall(true) closes it at once")
		-- the event path: a "complete" with an ending queues the call
		TC._onMissionEvent("complete", { id = "getaway", ending = "boss_done", reward = 4000 })
		local pend = I.pending()
		check(pend ~= nil and pend.npc == "boss" and pend.convo == "boss_done", "a complete event with ending queues boss_done from boss")
		pcall(I.callTick) -- (too soon: stays queued)
		check(I.pending() ~= nil, "not before MinDelay (the banner first)")
		TC.endCall(true)
		card:destroy()
	end
	pcall(function()
		game:GetService("ContextActionService"):UnbindAction("HeistCallInput")
	end)
	-- the voice: the sounds whole one after another at their voice's pitch, levelled, no gap, rotating openings, then silence
	logging = false
	frameConn:Disconnect()
	if slowConn then
		slowConn:Disconnect()
		L(string.format("== slow: every frame held to at least 1 / %d s; %.1f frames a second over the run", opts.slow, slowFrames / math.max(1e-3, os.clock() - slowT0)))
	end
	if opts.tpUrl then
		L("== TalkPanel from " .. opts.tpUrl)
	end
	do
		local V = TP.VOICE
		local recs = TP.debugVoice or {}
		TP.debugVoice = nil
		L(string.format("== voice: %d sounds played (talk + call)", #recs))
		check(#recs > 0, "the voice played (TalkPanel.debugVoice has records: this TalkPanel predates it otherwise)")
		if #recs > 0 then
			-- the talk's sounds are the person's (reply.npc), the call's THE BOSS's: each expects that one's Cast gender
			local talkGender = Cast.People[npcId] and Cast.People[npcId].gender
			local callGender = Cast.People.boss and Cast.People.boss.gender
			local cut = callFrom or #recs
			local wrongGender = 0
			local byVoice: { [string]: { [number]: { lo: number, hi: number, len: number, n: number } } } = {}
			local lo, hi = math.huge, -math.huge
			local perFile, levelOk, levels = {}, true, {}
			local files: { [number]: any } = {}
			for _, f in V.files do
				files[f.id] = f
			end
			-- a line's sounds: its opening one (the record's `first`), then each next one, due VOICE.join s before the one
			-- before it ends
			local pairs_, gaps, overlaps = 0, 0, {}
			local gapNotes, stallGaps = {}, 0
			local med = medianFrame()
			local openings, repeats, sameAsLast = {}, 0, 0
			local maxDev = 0 -- (the most a sound's speed is off its voice's pitch x its file's own factor)
			for i, r in recs do
				lo, hi = math.min(lo, r.speed), math.max(hi, r.speed)
				local f = files[r.file]
				local expect = voiceExpect[i] or (if i <= cut then talkGender else callGender)
				if r.gender ~= expect then
					wrongGender += 1
				end
				local p = (if r.gender then (V.pitch :: any)[r.gender] else nil) or 1
				if f then
					maxDev = math.max(maxDev, math.abs(r.speed - p * (f.factor or 1)))
				end
				local g = tostring(r.gender)
				byVoice[g] = byVoice[g] or {}
				local e = byVoice[g][r.file] or { lo = math.huge, hi = -math.huge, len = 0, n = 0 }
				e.lo, e.hi, e.len, e.n = math.min(e.lo, r.speed), math.max(e.hi, r.speed), e.len + r.len, e.n + 1
				byVoice[g][r.file] = e
				perFile[r.file] = (perFile[r.file] or 0) + 1
				if f then
					local lv = r.vol * f.rms
					table.insert(levels, lv)
					if math.abs(lv - V.level) > 1e-3 and r.vol < 10 then
						levelOk = false
					end
				end
				local prev = recs[i - 1]
				if prev and not r.first then
					pairs_ += 1
					local ov = prev.t0 + prev.len - r.t0
					table.insert(overlaps, ov)
					if ov <= 0 then
						-- from when it was due (VOICE.join before the last one's end, less a frame) to when it started
						local worst = longestFrameIn(prev.t0 + prev.len - V.join - med, r.t0 + 0.002)
						local stall = worst > 2.5 * med and worst > med + V.join
						if stall then
							stallGaps += 1
						else
							gaps += 1
						end
						table.insert(gapNotes, string.format("%d -> %d (%s): a %.0f ms gap, the longest render frame around it %.0f ms (median %.0f ms, VOICE.join %.0f ms)%s",
							prev.file, r.file, tostring(r.gender), -ov * 1000, worst * 1000, med * 1000, V.join * 1000, if stall then ": the edit view wasn't drawing, not the engine's" else ""))
					end
				else
					-- a line's opening sound
					table.insert(openings, r.fi)
					if prev and prev.fi == r.fi then
						sameAsLast += 1
					end
					local o = #openings
					if o > 1 and openings[o - 1] == r.fi then
						repeats += 1
					end
				end
			end
			table.sort(overlaps)
			local parts = {}
			for id, n in perFile do
				table.insert(parts, string.format("%d x%d", id, n))
			end
			table.sort(parts)
			L(string.format("  speed %.3f .. %.3f (VOICE.pitch f %s, m %s); per sound: %s; levelled %.4f .. %.4f (VOICE.level %s)",
				lo, hi, tostring(V.pitch.f), tostring(V.pitch.m), table.concat(parts, ", "), math.min(table.unpack(levels)), math.max(table.unpack(levels)), tostring(V.level)))
			for _, g in { "f", "m", "nil" } do
				local per = byVoice[g]
				if per then
					local bits = {}
					for _, f in V.files do
						local e = per[f.id]
						if e then
							table.insert(bits, string.format("%d x%.3f%s (%.2f s, %d)", f.id, e.lo, if e.hi - e.lo > 1e-6 then string.format("..%.3f", e.hi) else "", e.len / e.n, e.n))
						end
					end
					L(string.format("  %s's voice (VOICE.pitch %s): %s", if g == "f" then "women" elseif g == "m" then "men" else "no gender", tostring((V.pitch :: any)[g]), table.concat(bits, "; ")))
				end
			end
			L(string.format("  %d sounds followed one before them in a line, each starting %.3f .. %.3f s before the last one ended (VOICE.join %s); %d with a gap (+ %d during the edit view's own render stalls); line openings (sound index) %s",
				pairs_, overlaps[1] or 0, overlaps[#overlaps] or 0, tostring(V.join), gaps, stallGaps, table.concat(openings, " ")))
			check(maxDev < 1e-6,
				string.format("every sound at its voice's pitch (VOICE.pitch by the speaker's Cast gender) x its file's own factor (5646714647's is 1.94; it is switched off): x%.3f .. x%.3f, off by at most %.5f", lo, hi, maxDev))
			local called = callFrom ~= nil and cut < #recs
			check(wrongGender == 0 and talkGender ~= nil and (opts.call == false or (called and callGender ~= nil)),
				string.format("every sound of the talk at %s's voice (Cast gender %s), of the one-talk cases at their speakers' and of the call at THE BOSS's (%s): %d sounds with another voice", npcId, tostring(talkGender), tostring(callGender), wrongGender))
			if opts.call ~= false and talkGender ~= callGender then
				local heard = {}
				for _, r in recs do
					heard[tostring(r.gender)] = true
				end
				check(heard.f == true and heard.m == true, "both voices were heard in the run (the women's and the men's)")
			end
			-- (user, 2026-11-06: "make girl npcs pitched higher then they are now and guy npcs should be pitched like the girl
			-- ones are": the men where the women were, x1.1; the women higher, under the x1.3 the user called "super higher
			-- pitched")
			check(type(V.pitch) == "table" and math.abs(V.pitch.m - 1.1) < 1e-9 and V.pitch.f > V.pitch.m and V.pitch.f < 1.3,
				string.format("men where the women were (x1.1), women higher than that and under the old x1.3 (VOICE.pitch f %s, m %s)", tostring(V.pitch.f), tostring(V.pitch.m)))
			-- every person who can speak has a gender, the coordinator's list
			local WANT = {
				rosa = "f", iris = "f", margo = "f", juno = "f", vix = "f", vale = "f", skye = "f", nova = "f",
				theo = "m", marv = "m", dex = "m", kenji = "m", sal = "m", ray = "m", hank = "m", boss = "m",
			}
			local off = {}
			for id in Config.People do
				local g = Cast.People[id] and Cast.People[id].gender
				if g ~= WANT[id] or (g ~= "f" and g ~= "m") then
					table.insert(off, id .. "=" .. tostring(g))
				end
			end
			table.sort(off)
			check(#off == 0, string.format("every person in Config.People has their Cast gender (women: rosa iris margo juno vix vale skye nova; men: theo marv dex kenji sal ray hank boss)%s", if #off > 0 then ": OFF " .. table.concat(off, " ") else ""))
			check(levelOk, "every sound levelled: Volume x its RMS = VOICE.level")
			-- a file switched off (`off`: 5646714647, the bright one) never plays
			local offIds, offPlayed = {}, 0
			for _, f in V.files do
				if f.off then
					table.insert(offIds, tostring(f.id))
				end
			end
			for _, r in recs do
				local f = files[r.file]
				if f and f.off then
					offPlayed += 1
				end
			end
			check(offPlayed == 0, string.format("no file switched off played (off: %s; %d of its sounds played)", if #offIds > 0 then table.concat(offIds, ", ") else "none", offPlayed))
			for _, g in gapNotes do
				L("  gap: " .. g)
			end
			local frames = {}
			for k = 2, #frameT do
				table.insert(frames, frameT[k] - frameT[k - 1])
			end
			table.sort(frames)
			if #frames > 0 then
				L(string.format("  render frames over the run: %d, median %.1f ms, longest %.0f ms, %d stalls (over 2.5 x the median and the median + VOICE.join)",
					#frames, frames[math.ceil(#frames / 2)] * 1000, frames[#frames] * 1000,
					(function()
						local c = 0
						local m = frames[math.ceil(#frames / 2)]
						for _, d in frames do
							if d > 2.5 * m and d > m + V.join then
								c += 1
							end
						end
						return c
					end)()))
			end
			check(pairs_ > 0 and gaps == 0, string.format("each next sound starts before the last one ends (%d of %d with a gap; %d more during the edit view's own render stalls)", gaps, pairs_, stallGaps))
			check(#openings > 1 and repeats == 0 and sameAsLast == 0,
				string.format("each line opens on a different sound than the line before (%d repeats) and than the last sound heard (%d)", repeats, sameAsLast))
			local open = 0
			for _, r in recs do
				if r.outAt == nil then
					open += 1
				end
			end
			check(open == 0, string.format("every sound ended by the end of the run, played out or faded (%d still going)", open))
			-- the last fades and the silent Sounds' stops run out, then the voice lets go of its RenderStepped
			local w0 = os.clock()
			local st = TP.voiceState()
			while (st.sounding > 0 or st.tails > 0 or st.stepping) and os.clock() - w0 < 0.6 do
				task.wait()
				st = TP.voiceState()
			end
			check(st.sounding == 0 and not st.on and st.tails == 0 and not st.stepping,
				string.format("%.2f s later nothing sounds, every Sound is stopped and the voice's RenderStepped is gone (sounding %s, stream %s, silent tails %s, stepping %s)",
					os.clock() - w0, tostring(st.sounding), tostring(st.on), tostring(st.tails), tostring(st.stepping)))
		end
	end
	folder:Destroy()
	table.insert(log, 1, string.format("TALK flow harness (%s): %d failed", if opts.disk then "disk files" else "Studio's scripts", fails))
	return table.concat(log, "\n")
end
