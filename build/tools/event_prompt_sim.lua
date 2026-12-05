-- build/tools/event_prompt_sim.lua: the REAL Client/Controllers/EventPromptController, read from disk, on fake services in
-- edit mode (no play test needed; changes nothing in the place). A spy stands in for SocialService, the real delays run.
-- Usage (execute_luau): return loadstring(HS:GetAsync("http://127.0.0.1:58761/build/tools/event_prompt_sim.lua", true))()()
return function()
	local HS = game:GetService("HttpService")
	local BASE = "http://127.0.0.1:58761/"
	local function get(url)
		return (string.gsub(HS:GetAsync(BASE .. url, true), "\r", ""))
	end
	local SRC = get("src/Client/Controllers/EventPromptController.lua")
	local CFG_SRC = get("src/Shared/ProgressConfig.lua")

	local function config(strip: boolean?)
		-- ProgressConfig's last lines read Config.MoneyScale from its sibling: here a stand-in, money isn't what's tested
		local fnCfg = assert(loadstring(CFG_SRC, "=ProgressConfig"))
		setfenv(fnCfg, setmetatable({
			script = { Parent = { WaitForChild = function() return "CONFIG" end } },
			require = function() return { MoneyScale = 1 } end,
		}, { __index = getfenv() }))
		local pc = fnCfg()
		if strip then
			pc.EventRsvp = nil
		end
		return pc
	end

	-- one fake client: attributes, Net, UIController, TutorialController, the module on top
	local function client(o: any)
		local w: any = { calls = {}, warns = {}, statusAsked = 0, t0 = os.clock() }
		local attrs: any = { ClientMode = o.mode or "Menu", MenuReady = if o.ready == false then nil else true }
		local signals: any = {}
		local player = {
			GetAttribute = function(_, k)
				return attrs[k]
			end,
			GetAttributeChangedSignal = function(_, k)
				return {
					Connect = function(_, fn)
						signals[k] = signals[k] or {}
						table.insert(signals[k], fn)
					end,
				}
			end,
		}
		function w.attr(k, v)
			attrs[k] = v
			for _, fn in signals[k] or {} do
				fn()
			end
		end
		local listeners: any = {}
		local Net = {
			listen = function(name, fn)
				listeners[name] = fn
				return {}
			end,
		}
		function w.push(p)
			for _, fn in { listeners.Profile } do
				fn(p)
			end
		end
		w.tutorial = { running = false }
		local Tutorial = {
			state = function()
				return w.tutorial
			end,
		}
		local UI = { gotProfile = o.uiProfile ~= nil, profile = o.uiProfile }
		local scriptTree = {
			Parent = {
				FindFirstChild = function(_, n)
					return if n == "TutorialController" then "TUTORIAL" else nil
				end,
				Parent = {
					WaitForChild = function()
						return {
							WaitForChild = function()
								return "UIMODULE"
							end,
						}
					end,
				},
			},
		}
		local Shared = {
			Net = "NET",
			WaitForChild = function()
				return "PC"
			end,
		}
		local PC = config(o.noConfig)
		local env = setmetatable({
			game = {
				GetService = function(_, n)
					if n == "Players" then
						return { LocalPlayer = player }
					elseif n == "ReplicatedStorage" then
						return {
							WaitForChild = function()
								return Shared
							end,
						}
					end
					return {}
				end,
			},
			script = scriptTree,
			require = function(m)
				return if m == "NET"
					then Net
					elseif m == "PC" then PC
					elseif m == "TUTORIAL" then Tutorial
					elseif m == "UIMODULE" then UI
					else error("require " .. tostring(m))
			end,
			warn = function(...)
				table.insert(w.warns, table.concat({ tostring((...)), tostring((select(2, ...))) }, " "))
			end,
		}, { __index = getfenv() })
		local fn = assert(loadstring(SRC, "=EventPromptController"))
		setfenv(fn, env)
		local mod = fn()
		w.mod = mod
		mod.api.status = function(id)
			w.statusAsked += 1
			w.statusId = id
			if o.statusWait then
				task.wait(o.statusWait)
			end
			if o.statusError then
				error(o.statusError)
			end
			return o.status or Enum.RsvpStatus.None
		end
		mod.api.prompt = function(id)
			table.insert(w.calls, os.clock())
			w.promptId = id
			if o.promptError then
				error(o.promptError)
			end
			return Enum.RsvpStatus.None
		end
		mod:Init()
		mod:Start()
		return w
	end

	local function profile(p: any)
		return {
			starter = { claimed = p.claimed or {}, prog = {} },
			life = p.life or {},
			tutorial = if p.tutorial == nil then { step = "car", done = true, f = 17 } else p.tutorial,
		}
	end
	local DONE_NOT = { step = "drive", done = false, f = 4 }

	local rows: { string } = {}
	local fails = 0
	local function check(name: string, ok: boolean, detail: any)
		table.insert(rows, (if ok then "ok   " else "FAIL ") .. name .. "  " .. tostring(detail or ""))
		if not ok then
			fails += 1
		end
	end
	local function near(a: number?, b: number, tol: number?): boolean
		return a ~= nil and math.abs(a - b) <= (tol or 0.1)
	end

	local scenarios: { [string]: () -> () } = {}

	scenarios["returning: claimed, PLAY, then MENU -> PLAY"] = function()
		local w = client({ uiProfile = profile({ claimed = { s1 = true } }) })
		task.wait(0.4)
		check("returning: nothing on the title screen", #w.calls == 0 and w.statusAsked == 0)
		local t = os.clock()
		w.attr("ClientMode", "OnFoot")
		task.wait(1)
		check("returning: 1 call", #w.calls == 1, #w.calls)
		check("returning: AfterPlay after the world opens", near(w.calls[1] and w.calls[1] - t, 0.5), w.calls[1] and w.calls[1] - t)
		check("returning: the event's id, a string", w.promptId == "7977781329217585726" and w.statusId == w.promptId, w.promptId)
		w.attr("ClientMode", "Menu")
		task.wait(0.2)
		w.attr("ClientMode", "OnFoot")
		w.push(profile({ claimed = { s1 = true } }))
		task.wait(1)
		check("returning: MENU -> PLAY asks nothing more", #w.calls == 1 and w.statusAsked == 1, #w.calls)
	end

	scenarios["first time: PLAY, premiere, tutorial, its claim, then the mission's"] = function()
		local w = client({ uiProfile = profile({ tutorial = DONE_NOT }) })
		w.attr("ClientMode", "Intro")
		task.wait(0.4)
		w.attr("ClientMode", "OnFoot")
		task.wait(1)
		check("first time: nothing at PLAY", #w.calls == 0 and w.statusAsked == 0, #w.calls)
		w.push(profile({ tutorial = DONE_NOT, claimed = { s7 = true } }))
		task.wait(0.6)
		check("first time: the tutorial's own claim (s7) asks nothing", #w.calls == 0 and w.statusAsked == 0, #w.calls)
		w.push(profile({ claimed = { s7 = true } }))
		w.push(profile({ claimed = { s7 = true }, life = { active = 700 } }))
		task.wait(0.6)
		check("first time: past 10 minutes but no claim: nothing", #w.calls == 0 and w.statusAsked == 0, #w.calls)
		local t = os.clock()
		w.push(profile({ claimed = { s7 = true, s1 = true }, life = { active = 700 } }))
		task.wait(1.25)
		check("first time: nothing 1.25 s after the claim", #w.calls == 0, #w.calls)
		task.wait(0.6)
		check("first time: 1 call", #w.calls == 1, #w.calls)
		check("first time: AfterClaim after the claim", near(w.calls[1] and w.calls[1] - t, 1.5), w.calls[1] and w.calls[1] - t)
		w.attr("ClientMode", "Menu")
		w.attr("ClientMode", "Driving")
		task.wait(0.8)
		check("first time: MENU -> PLAY asks nothing more", #w.calls == 1 and w.statusAsked == 1, #w.calls)
	end

	scenarios["veteran: 10+ minutes on life, never claimed"] = function()
		local w = client({ uiProfile = profile({ life = { active = 5000 } }) })
		local t = os.clock()
		w.attr("ClientMode", "OnFoot")
		task.wait(0.9)
		check("veteran: prompted at PLAY", #w.calls == 1 and near(w.calls[1] - t, 0.5), #w.calls)
		w.push(profile({ life = { active = 5000 }, claimed = { s1 = true } }))
		task.wait(1.8)
		check("veteran: the later claim asks nothing more", #w.calls == 1 and w.statusAsked == 1, #w.calls)
	end

	scenarios["second visit: 3 minutes played"] = function()
		local w = client({ uiProfile = profile({ life = { active = 180 } }) })
		local t = os.clock()
		w.attr("ClientMode", "OnFoot")
		task.wait(0.9)
		check("second visit: prompted at PLAY", #w.calls == 1 and near(w.calls[1] - t, 0.5), #w.calls)
		w.push(profile({ life = { active = 650 }, claimed = { s1 = true } }))
		task.wait(1.8)
		check("second visit: the later claim asks nothing more", #w.calls == 1 and w.statusAsked == 1, #w.calls)
	end

	scenarios["first visit's own first seconds"] = function()
		local w = client({ uiProfile = profile({ life = { active = 3 } }) })
		w.attr("ClientMode", "OnFoot")
		task.wait(0.9)
		check("under PlayedBefore: nothing at PLAY", #w.calls == 0 and w.statusAsked == 0, #w.calls)
		w.push(profile({ life = { active = 700 } }))
		w.attr("ClientMode", "Menu")
		w.attr("ClientMode", "OnFoot")
		task.wait(0.8)
		check("first visit: played past it this join, MENU -> PLAY: still waits for the claim", #w.calls == 0, #w.calls)
		local t = os.clock()
		w.push(profile({ life = { active = 700 }, claimed = { s1 = true } }))
		task.wait(1.8)
		check("first visit: at the claim", #w.calls == 1 and near(w.calls[1] - t, 1.5), #w.calls)
	end

	scenarios["the test account of 2026-11-04"] = function()
		local w = client({ uiProfile = profile({ life = { active = 167 } }) })
		local t = os.clock()
		w.attr("ClientMode", "Driving")
		task.wait(0.9)
		check("tutorial done, 167 s, nothing claimed: prompted", #w.calls == 1 and near(w.calls[1] - t, 0.5), #w.calls)
	end

	scenarios["the mission claimed during the tutorial"] = function()
		local w = client({ uiProfile = profile({ tutorial = DONE_NOT }), mode = "OnFoot" })
		task.wait(0.2)
		w.push(profile({ tutorial = DONE_NOT, claimed = { s1 = true } }))
		task.wait(2)
		check("in tutorial: held past AfterClaim", #w.calls == 0 and w.statusAsked == 1, #w.calls)
		w.tutorial.running = true
		w.push(profile({ claimed = { s1 = true } }))
		task.wait(0.6)
		check("in tutorial: held while You're ready! is up", #w.calls == 0, #w.calls)
		local t = os.clock()
		w.tutorial.running = false
		task.wait(0.5)
		check("in tutorial: shows once it has ended", #w.calls == 1 and w.calls[1] - t <= 0.3, #w.calls)
	end

	scenarios["returning, a rejoin resumes the tutorial"] = function()
		local w = client({ uiProfile = profile({ tutorial = DONE_NOT, claimed = { s1 = true } }) })
		w.attr("ClientMode", "OnFoot")
		task.wait(1.2)
		check("resumed tutorial: nothing at PLAY", #w.calls == 0, #w.calls)
		w.push(profile({ claimed = { s1 = true } }))
		task.wait(0.5)
		check("resumed tutorial: shows when it ends", #w.calls == 1, #w.calls)
	end

	scenarios["premiere and garage hold it"] = function()
		local w = client({ uiProfile = profile({ claimed = { s1 = true } }) })
		w.attr("ClientMode", "Intro")
		task.wait(1)
		check("premiere: nothing during it", #w.calls == 0 and w.statusAsked == 0, #w.calls)
		local t = os.clock()
		w.attr("ClientMode", "OnFoot")
		task.wait(0.2)
		w.attr("ClientMode", "Garage")
		task.wait(0.8)
		check("garage: held", #w.calls == 0, #w.calls)
		w.attr("ClientMode", "Driving")
		task.wait(0.35)
		check("garage: shows on the way out", #w.calls == 1, { #w.calls, os.clock() - t })
	end

	scenarios["Direct arm: no PLAY"] = function()
		local w = client({ uiProfile = profile({ claimed = { s1 = true } }), mode = "OnFoot", ready = false })
		task.wait(0.8)
		check("Direct: nothing under the loading screen", #w.calls == 0 and w.statusAsked == 0, #w.calls)
		local t = os.clock()
		w.attr("MenuReady", true)
		task.wait(0.8)
		check("Direct: as the world opens", #w.calls == 1 and near(w.calls[1] - t, 0.5), #w.calls)
	end

	scenarios["profile late"] = function()
		local w = client({})
		w.attr("ClientMode", "OnFoot")
		task.wait(0.8)
		check("late profile: nothing before it", #w.calls == 0 and w.statusAsked == 0, #w.calls)
		local t = os.clock()
		w.push(profile({ claimed = { s1 = true } }))
		task.wait(0.8)
		check("late profile: judged when it comes, as PLAY", #w.calls == 1 and near(w.calls[1] - t, 0.5) and w.mod.state().armed == "play", #w.calls)
	end

	scenarios["already answered"] = function()
		for name, status in { Going = Enum.RsvpStatus.Going, NotGoing = Enum.RsvpStatus.NotGoing } do
			local w = client({ uiProfile = profile({ claimed = { s1 = true } }), status = status })
			w.attr("ClientMode", "OnFoot")
			task.wait(0.9)
			check(name .. ": asked once, never prompted", #w.calls == 0 and w.statusAsked == 1 and #w.warns == 0, #w.calls)
		end
	end

	scenarios["errors"] = function()
		local w = client({ uiProfile = profile({ claimed = { s1 = true } }), statusError = "event has started" })
		w.attr("ClientMode", "OnFoot")
		task.wait(0.9)
		check("status error: no prompt, one warning", #w.calls == 0 and #w.warns == 1, #w.warns)
		local w2 = client({ uiProfile = profile({ claimed = { s1 = true } }), promptError = "nope" })
		w2.attr("ClientMode", "OnFoot")
		task.wait(0.9)
		check("prompt error: one try, one warning", #w2.calls == 1 and #w2.warns == 1, #w2.warns)
	end

	scenarios["slow status"] = function()
		local w = client({ uiProfile = profile({ claimed = { s1 = true } }), statusWait = 0.3 })
		local t = os.clock()
		w.attr("ClientMode", "OnFoot")
		task.wait(0.7)
		check("status 0.3 s: still AfterPlay", #w.calls == 1 and near(w.calls[1] - t, 0.5), w.calls[1] and w.calls[1] - t)
		local w2 = client({ uiProfile = profile({ claimed = { s1 = true } }), statusWait = 0.9 })
		local t2 = os.clock()
		w2.attr("ClientMode", "OnFoot")
		task.wait(1.1)
		check("status 0.9 s: when it answers", #w2.calls == 1 and near(w2.calls[1] - t2, 0.9), w2.calls[1] and w2.calls[1] - t2)
	end

	scenarios["switched off"] = function()
		local w = client({ uiProfile = profile({ claimed = { s1 = true } }), noConfig = true })
		w.attr("ClientMode", "OnFoot")
		task.wait(0.8)
		check("EventRsvp nil: nothing", #w.calls == 0 and w.statusAsked == 0, #w.calls)
	end

	local left = 0
	for name, run in scenarios do
		left += 1
		task.spawn(function()
			local ok, err = pcall(run)
			if not ok then
				check("scenario errored: " .. name, false, err)
			end
			left -= 1
		end)
	end
	local t0 = os.clock()
	while left > 0 and os.clock() - t0 < 30 do
		task.wait(0.1)
	end
	table.sort(rows)
	return ("%d checks, %d failed, %d scenarios unfinished\n%s"):format(#rows, fails, left, table.concat(rows, "\n"))
end
