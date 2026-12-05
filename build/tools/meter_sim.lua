-- build/tools/meter_sim.lua: the REAL stepMeters from Client/Controllers/DriveController, the REAL stepMeter + onAbility from
-- Server/Services/VehicleService and the real DriveConfig, read from disk, on fake services and a fake clock in edit mode (no play test,
-- changes nothing in the place). Usage (execute_luau):
-- return loadstring(game:GetService("HttpService"):GetAsync("http://127.0.0.1:58761/build/tools/meter_sim.lua", true))()()
return function()
	local HS = game:GetService("HttpService")
	local BASE = "http://127.0.0.1:58761/"
	local function get(url)
		return (string.gsub(HS:GetAsync(BASE .. url .. "?x=" .. os.clock(), true), "\r", ""))
	end
	local SRC = get("src/Client/Controllers/DriveController.lua")
	local SRV = get("src/Server/Services/VehicleService.lua")
	local CFG_SRC = get("src/Shared/DriveConfig.lua")
	-- (from DriveController.refillJets when it's there, 2026-11-07: stepMeters calls it on a landing)
	local a = string.find(SRC, "function DriveController.refillJets", 1, true) or string.find(SRC, "local function stepMeters", 1, true)
	local b = string.find(SRC, "-- tyre friction from the tune", a, true)
	assert(a and b, "stepMeters not found")
	local FN = string.sub(SRC, a, b - 1) .. "\nreturn stepMeters"
	local sa = string.find(SRV, "local ATTR = {", 1, true)
	local sb = string.find(SRV, "-- Speed / teleport sanity", sa, true)
	assert(sa and sb, "stepMeter not found")
	local SERVER_FN = string.sub(SRV, sa, sb - 1) .. "\nreturn stepMeter, onAbility"

	local DT = 1 / 60
	local CFG = assert(loadstring(CFG_SRC, "=DriveConfig"))().AChassis
	local FLY_FULL, BOOST_FULL = CFG.Fly.Recharge, CFG.Boost.Recharge

	-- one world: the clock, the car, the inputs, the server's mirror
	local function world(opts: any)
		local o = opts or {}
		local Cfg = assert(loadstring(CFG_SRC, "=DriveConfig"))()
		local JETS = Cfg.AChassis
		if o.rules then
			JETS.Refill = o.rules
		end
		local w: any = { t = 100, sent = {}, boost = false, power = nil, fly = false, minLead = math.huge }
		local meters = {
			Boost = { value = 1, active = false, lastActive = -math.huge, ui = false, pad = false },
			Fly = { value = 1, active = false, lastActive = -math.huge, ui = false, pad = false },
		}
		w.meters = meters
		-- (model: the races port's RaceNoFly check reads the car's attribute)
		w.car = { arcade = { airborne = false, airTime = 0 }, chassis = { Position = Vector3.zero }, model = { GetAttribute = function() return nil end } }
		w.keys = {}
		-- touch = a phone or tablet; setting = its FLY BOOST row (on by default)
		w.attrs = { TouchDevice = o.touch == true, FlyBoostTouch = o.touch == true and o.setting ~= false }
		local clock = { clock = function() return w.t end }

		-- the server: its own copy, told by the client's Ability calls, stepped at 4 Hz as sanity() does
		local attrs = {}
		local st: any = {
			model = {
				GetAttribute = function(_, k) return attrs[k] end,
				SetAttribute = function(_, k, v) attrs[k] = v end,
			},
			chassis = { Anchored = false },
			player = { GetAttribute = function(_, k) return if k == "JetRefill" then o.jetRefill else nil end },
			meters = {
				Boost = { value = 1, active = false, last = w.t },
				Fly = { value = 1, active = false, last = w.t },
			},
		}
		w.server = st
		w.serverAttrs = attrs
		local fakePlayer = {}
		-- (VehicleService / Net: the chunk defines VehicleService:stopAbilities and :refillJets, races port and 2026-11-07)
		local senv: any = setmetatable({ os = clock, DriveConfig = Cfg, cars = { [fakePlayer] = st }, VehicleService = {},
			Net = { fire = function() end } }, { __index = getfenv() })
		local sfn = assert(loadstring(SERVER_FN, "=stepMeter"))
		setfenv(sfn, senv)
		local stepMeter, onAbility = sfn()
		w.serverVS, w.fakePlayer = senv.VehicleService, fakePlayer

		local env: any = setmetatable({
			os = clock,
			DriveController = { debugInput = nil },
			player = { GetAttribute = function(_, k) return w.attrs[k] end },
			RunService = { IsStudio = function() return false end },
			UserInputService = {
				IsKeyDown = function(_, k) return w.keys[k] == true end,
				GetFocusedTextBox = function() return nil end,
			},
			meters = meters,
			JETS = JETS,
			Net = {
				send = function(kind, name, down)
					table.insert(w.sent, { kind, name, down })
					if kind == "Ability" then
						onAbility(fakePlayer, name, down)
					end
				end,
			},
			Arcade = {
				setBoost = function(_, on, power) w.boost, w.power = on, power end,
				setFly = function(_, on) w.fly = on end,
			},
			carAttr = function(_, default) return default end,
			padDown = function() return false end,
			PAD_KEY = { Boost = "padB", Fly = "padF" },
			HOLD_KEYS = { Boost = "shift", Fly = "space" },
			freeBoost = false,
		}, { __index = getfenv() })
		w.env = env
		local fn = assert(loadstring(FN, "=stepMeters"))
		setfenv(fn, env)
		local stepMeters = fn()
		local nextServer = w.t + 0.25
		-- runs for s seconds, f(w) each frame; noCar = on foot
		function w.run(s: number, f: any)
			local n = math.floor(s / DT + 0.5)
			for _ = 1, n do
				w.t += DT
				if f then
					f(w)
				end
				local arc = w.car.arcade
				arc.airTime = if arc.airborne then (arc.airTime or 0) + DT else 0 -- (as Arcade.step keeps it)
				stepMeters(DT, if w.noCar then nil else w.car, not w.noCar)
				if w.t >= nextServer then
					nextServer += 0.25
					for _, name in { "Boost", "Fly" } do
						stepMeter(st, name, w.t)
						w.minLead = math.min(w.minLead, st.meters[name].value - meters[name].value)
					end
				end
			end
		end
		-- first time the meter rises above where it is, up to s seconds on
		function w.riseAfter(name: string, s: number): number?
			local m, t0, v0 = meters[name], w.t, meters[name].value
			local n = math.floor(s / DT + 0.5)
			for _ = 1, n do
				w.run(DT)
				if m.value > v0 + 1e-9 then
					return w.t - t0
				end
			end
			return nil
		end
		-- time to full from now
		function w.fullAfter(name: string, s: number): number?
			local m, t0 = meters[name], w.t
			local n = math.floor(s / DT + 0.5)
			for _ = 1, n do
				if m.value >= 1 then
					return w.t - t0
				end
				w.run(DT)
			end
			return nil
		end
		return w
	end

	local rows: { string } = {}
	local fails = 0
	local function check(name: string, ok: boolean, detail: any)
		table.insert(rows, (if ok then "ok   " else "FAIL ") .. name .. "  " .. tostring(detail == nil and "" or detail))
		if not ok then
			fails += 1
		end
	end
	local function near(x: number?, y: number, tol: number?): boolean
		return x ~= nil and math.abs(x - y) <= (tol or 0.05)
	end
	-- one frame on from the let-go, one frame's rounding on top
	local function delayOf(x: number?, d: number): boolean
		return near(x, d, 0.06)
	end
	-- the server's copy never behind the client's (one burn frame + its 4 Hz step's rounding)
	local function ahead(name: string, w: any)
		check(name .. ": server's copy not behind", w.minLead > -0.03, w.minLead)
	end

	-- PC: FLY on the space key, let go in the air
	do
		local w = world({})
		w.keys.space = true
		w.run(0.1)
		w.car.arcade.airborne = true
		w.run(1.9)
		local v = w.meters.Fly.value
		check("PC FLY: burned 2 of 4 s", near(v, 0.5, 0.02), v)
		w.keys.space = false
		local r = w.riseAfter("Fly", 3)
		check("PC FLY: let go in the air: refill starts 0.8 s on, still in the air", delayOf(r, 0.8) and w.car.arcade.airborne, r)
		check("PC FLY: no boost from FLY", w.boost == false and w.env.freeBoost == false)
		local f = w.fullAfter("Fly", 8)
		check("PC FLY: half a meter in half its Recharge", near(f, FLY_FULL / 2, 0.05), f)
		ahead("PC FLY", w)
	end

	-- PC: FLY let go on the ground, the same
	do
		local w = world({})
		w.keys.space = true
		w.run(1)
		w.keys.space = false
		check("PC FLY: let go on the ground: 0.6 s, like BOOST there", delayOf(w.riseAfter("Fly", 3), 0.6))
	end

	-- PC: FLY let go in the air, landing during the wait
	do
		local w = world({})
		w.car.arcade.airborne = true
		w.keys.space = true
		w.run(1)
		w.keys.space = false
		w.run(0.3)
		local v = w.meters.Fly.value
		w.car.arcade.airborne = false
		local r = w.riseAfter("Fly", 2)
		check("PC FLY: landed 0.3 s after let-go: 0.6 s from the let-go", near(r, 0.3, 0.06) and near(v, 0.75, 0.01), r)
		local w2 = world({})
		w2.car.arcade.airborne = true
		w2.keys.space = true
		w2.run(1)
		w2.keys.space = false
		w2.run(0.7)
		local v2 = w2.meters.Fly.value
		w2.car.arcade.airborne = false
		local r2 = w2.riseAfter("Fly", 1)
		check("PC FLY: landed 0.7 s after let-go: on the landing frame", r2 ~= nil and r2 <= DT * 1.5 and near(v2, 0.75, 0.01), r2)
	end

	-- PC: BOOST on the road
	do
		local w = world({})
		w.keys.shift = true
		w.run(1)
		local v = w.meters.Boost.value
		check("PC BOOST road: 1 of 3 s burned", near(v, 2 / 3, 0.02), v)
		w.keys.shift = false
		local r = w.riseAfter("Boost", 2)
		check("PC BOOST road: refill starts 0.6 s after let-go", delayOf(r, 0.6), r)
		local f = w.fullAfter("Boost", 8)
		check("PC BOOST road: a third back in a third of its Recharge", near(f, BOOST_FULL / 3, 0.05), f)
		ahead("PC BOOST", w)
	end

	-- PC: BOOST in the air
	do
		local w = world({})
		w.car.arcade.airborne = true
		w.keys.shift = true
		w.run(1)
		w.keys.shift = false
		local r = w.riseAfter("Boost", 2)
		check("PC BOOST air: refill starts 0.6 s after let-go, still in the air", delayOf(r, 0.6) and w.car.arcade.airborne, r)
	end

	-- in the air the wait starts at let-go, not at running out; on the ground a held button refills
	do
		local w = world({})
		w.car.arcade.airborne = true
		w.keys.space = true
		w.run(4.2)
		check("FLY held past empty: off", w.meters.Fly.active == false and w.meters.Fly.value == 0)
		w.run(3)
		check("...finger still on, 3 s: stays empty and off", w.meters.Fly.active == false and w.meters.Fly.value == 0, w.meters.Fly.value)
		w.car.arcade.airborne = false
		check("...landed, finger still on: refill starts 0.6 s on", delayOf(w.riseAfter("Fly", 3), 0.6))
		w.run(CFG.Fly.MinStart * FLY_FULL + DT * 3)
		check("...finger still on: fires again at MinStart", w.meters.Fly.active == true, w.meters.Fly.value)
		w.keys.space = false
		w.run(0.1)
		check("...let go: off", w.meters.Fly.active == false)
		ahead("FLY held past empty", w)
	end
	do
		-- PC, FLY, on the ground the whole time: runs out under the finger
		local w = world({})
		w.keys.space = true
		w.run(4)
		while w.meters.Fly.active do
			w.run(DT)
		end
		check("PC FLY held past empty on the road: off", w.meters.Fly.value == 0, w.meters.Fly.value)
		check("...finger still on: refill starts 0.6 s after it ran out", delayOf(w.riseAfter("Fly", 3), 0.6))
		w.run(CFG.Fly.MinStart * FLY_FULL + DT * 3)
		check("...finger still on: fires again at MinStart", w.meters.Fly.active == true, w.meters.Fly.value)
		local burst = 0
		w.run(1, function(x)
			if x.meters.Fly.active then
				burst += DT
			end
		end)
		check("...a short burst: MinStart x Seconds", near(burst, CFG.Fly.MinStart * CFG.Fly.Seconds, 0.05), burst)
		ahead("PC FLY held on the road", w)
	end
	do
		local w = world({})
		w.keys.shift = true
		w.run(3)
		while w.meters.Boost.active do
			w.run(DT)
		end
		check("PC BOOST held past empty on the road: off", w.meters.Boost.value == 0, w.meters.Boost.value)
		check("...finger still on: refill starts 0.6 s after it ran out", delayOf(w.riseAfter("Boost", 3), 0.6))
		w.run(CFG.Boost.MinStart * BOOST_FULL + DT * 3)
		check("...finger still on: fires again at MinStart", w.meters.Boost.active == true, w.meters.Boost.value)
		-- many bursts, and it never sticks at empty
		local lights, was = 0, true
		w.run(10, function(x)
			if x.meters.Boost.active and not was then
				lights += 1
			end
			was = x.meters.Boost.active
		end)
		check("...10 s held: keeps refilling and firing", lights >= 5, lights)
		w.keys.shift = false
		w.run(0.7)
		local f = w.fullAfter("Boost", 8)
		check("...let go: fills up in about its Recharge", near(f, BOOST_FULL, 0.7), f)
		ahead("PC BOOST held on the road", w)
	end
	do
		-- PC: held past empty in the air, BOOST: stays empty; landed: 0.6 s
		local w = world({})
		w.car.arcade.airborne = true
		w.keys.shift = true
		w.run(3.1)
		w.run(2)
		check("PC BOOST held past empty in the air: stays empty", w.meters.Boost.value == 0, w.meters.Boost.value)
		w.car.arcade.airborne = false
		check("...landed, finger still on: refill starts 0.6 s on", delayOf(w.riseAfter("Boost", 3), 0.6))
	end
	do
		-- a press under MinStart on the road doesn't start the wait over
		local w = world({})
		w.keys.shift = true
		w.run(3)
		while w.meters.Boost.active do
			w.run(DT)
		end
		w.keys.shift = false
		w.run(0.3)
		w.keys.shift = true
		w.run(0.1)
		w.keys.shift = false
		check("PC BOOST tapped under MinStart on the road: 0.6 s from running out", near(w.riseAfter("Boost", 3), 0.2, 0.06))
	end

	-- a press during the wait starts it over
	do
		local w = world({})
		w.car.arcade.airborne = true
		w.meters.Fly.value = 0
		w.keys.space = true
		w.run(0.1)
		w.keys.space = false
		w.run(0.5)
		w.keys.space = true
		w.run(0.1)
		check("FLY pressed under MinStart in the air: doesn't light", w.meters.Fly.active == false and w.meters.Fly.value == 0)
		w.keys.space = false
		check("...let go again: 0.8 s from this let-go", delayOf(w.riseAfter("Fly", 3), 0.8))
	end

	-- FLY tapped can't keep itself going, then stopped it refills
	do
		local w = world({})
		w.car.arcade.airborne = true
		local burned = 0
		for _ = 1, 40 do
			w.keys.space = true
			w.run(0.25, function(x)
				if x.meters.Fly.active then
					burned += DT
				end
			end)
			w.keys.space = false
			w.run(0.25)
		end
		-- (3.5 s, not 4: a press under MinStart 0.12 doesn't light)
		check("tapping FLY faster than the delay: 3.5 s of burn in all, then nothing", near(burned, 3.52, 0.1) and w.meters.Fly.value < 0.13, burned)
		ahead("tapping FLY", w)
	end

	-- phone: BOOST goes by the wheels
	do
		local w = world({ touch = true })
		w.meters.Boost.ui = true
		w.run(1)
		w.meters.Boost.ui = false
		local v = w.meters.Boost.value
		check("phone BOOST road: 1 of 3 s burned", near(v, 2 / 3, 0.02), v)
		local r = w.riseAfter("Boost", 1)
		check("phone BOOST road: refill starts at once on let-go", r ~= nil and r <= DT * 1.5, r)
		local f = w.fullAfter("Boost", 8)
		check("phone BOOST road: a third back in a third of its Recharge", near(f, BOOST_FULL / 3, 0.05), f)
		ahead("phone BOOST", w)
	end
	do
		local w = world({ touch = true })
		w.car.arcade.airborne = true
		w.meters.Boost.ui = true
		w.run(1)
		w.meters.Boost.ui = false
		local v = w.meters.Boost.value
		w.run(3)
		check("phone BOOST air: no refill after let-go, 3 s", math.abs(w.meters.Boost.value - v) < 1e-6, w.meters.Boost.value)
		w.car.arcade.airborne = false
		local r = w.riseAfter("Boost", 1)
		check("phone BOOST air: refill on the landing frame", r ~= nil and r <= DT * 1.5, r)
	end
	do
		local w = world({ touch = true })
		w.meters.Boost.ui = true
		w.run(3.2)
		check("phone BOOST held past empty on the road: off", w.meters.Boost.active == false and w.meters.Boost.value < 0.1)
		w.run(0.8)
		check("...finger still on: refills and re-lights, as in the 10:34Z publish", w.meters.Boost.active == true, w.meters.Boost.value)
	end
	do
		-- tap BOOST on the road: the client refills at once between taps
		local w = world({ touch = true })
		for _ = 1, 20 do
			w.meters.Boost.ui = true
			w.run(0.2)
			w.meters.Boost.ui = false
			w.run(0.25)
		end
		check("phone BOOST tapped on the road: BoostActive not cut by the server", w.server.meters.Boost.value > 0, w.server.meters.Boost.value)
		ahead("phone BOOST tapped", w)
	end

	-- phone: FLY on the ground like BOOST there, in the air by its timer
	do
		local w = world({ touch = true })
		w.meters.Fly.ui = true
		w.run(1)
		w.meters.Fly.ui = false
		local r = w.riseAfter("Fly", 1)
		check("phone FLY road: refill starts at once on let-go, like BOOST", r ~= nil and r <= DT * 1.5, r)
		local f = w.fullAfter("Fly", 8)
		check("phone FLY road: a quarter back in a quarter of its Recharge", near(f, FLY_FULL / 4, 0.05), f)
		ahead("phone FLY road", w)
	end
	do
		local w = world({ touch = true })
		w.car.arcade.airborne = true
		w.meters.Fly.ui = true
		w.run(1)
		w.meters.Fly.ui = false
		w.run(0.3)
		local v = w.meters.Fly.value
		w.car.arcade.airborne = false
		local r = w.riseAfter("Fly", 1)
		check("phone FLY: landed 0.3 s after let-go: on the landing frame", r ~= nil and r <= DT * 1.5 and near(v, 0.75, 0.01), r)
	end
	do
		local w = world({ touch = true })
		w.car.arcade.airborne = true
		local burned = 0
		for _ = 1, 40 do
			w.meters.Fly.ui = true
			w.run(0.25, function(x)
				if x.meters.Fly.active then
					burned += DT
				end
			end)
			w.meters.Fly.ui = false
			w.run(0.25)
		end
		check("phone: tapping FLY in the air faster than the timer: 3.5 s of burn in all", near(burned, 3.52, 0.1) and w.meters.Fly.value < 0.13, burned)
		ahead("phone tapping FLY", w)
	end
	do
		local w = world({ touch = true })
		w.car.arcade.airborne = true
		w.meters.Fly.ui = true
		w.run(4.2)
		w.car.arcade.airborne = false
		check("phone FLY held past empty, just landed: still off", w.meters.Fly.active == false and w.meters.Fly.value == 0)
		w.run(0.7)
		check("...finger still on: refills and re-lights, like BOOST on the ground", w.meters.Fly.active == true, w.meters.Fly.value)
	end

	-- phone: FLY by time in the air, its weak boost, BOOST's meter
	do
		local w = world({ touch = true })
		w.meters.Boost.ui = true
		w.run(1)
		w.meters.Boost.ui = false
		local v = w.meters.Boost.value
		w.meters.Fly.ui = true
		w.run(0.1)
		w.car.arcade.airborne = true
		w.run(1.9)
		check("phone FLY: free boost on, weak", w.boost == true and w.power == 0.5 and w.env.freeBoost == true, w.power)
		check("phone FLY: BOOST's meter untouched", math.abs(w.meters.Boost.value - v) < 0.01, w.meters.Boost.value)
		check("phone FLY: BoostActive on the server", w.serverAttrs.BoostActive == true)
		w.meters.Boost.ui = true
		w.run(0.5)
		check("phone FLY + BOOST pressed: real boost, full strength, drains", w.power == 1 and w.env.freeBoost == false and w.meters.Boost.value < v - 0.1, w.meters.Boost.value)
		w.meters.Boost.ui = false
		w.run(0.1)
		check("phone: BOOST let go, FLY on: weak again", w.power == 0.5 and w.env.freeBoost == true)
		w.meters.Fly.ui = false
		local vb, vf = w.meters.Boost.value, w.meters.Fly.value
		w.run(0.7)
		check("phone: FLY let go in the air, 0.7 s: no boost, neither refills", w.boost == false and math.abs(w.meters.Boost.value - vb) < 1e-6 and math.abs(w.meters.Fly.value - vf) < 1e-6)
		w.run(0.2)
		check("phone: FLY refills in the air 0.8 s after let-go", w.meters.Fly.value > vf, w.meters.Fly.value)
		w.run(2)
		check("phone: BOOST still holds in the air", math.abs(w.meters.Boost.value - vb) < 1e-6, w.meters.Boost.value)
		w.car.arcade.airborne = false
		w.run(DT)
		check("phone: landed: BOOST refills at once", w.meters.Boost.value > vb)
		ahead("phone FLY", w)
	end
	do
		-- FLY on the road (the wheels down): BOOST's meter holds while the free burn runs
		local w = world({ touch = true })
		w.meters.Boost.ui = true
		w.run(1)
		w.meters.Boost.ui = false
		w.meters.Fly.ui = true
		w.run(0.05)
		local v = w.meters.Boost.value
		w.run(1)
		check("phone FLY, wheels down: BOOST's meter holds", math.abs(w.meters.Boost.value - v) < 1e-6, w.meters.Boost.value)
		w.meters.Fly.ui = false
		w.run(DT * 2)
		check("...FLY let go: BOOST refills at once", w.meters.Boost.value > v, w.meters.Boost.value)
	end
	do
		local w = world({ touch = true })
		w.car.arcade.airborne = true
		w.meters.Fly.ui = true
		w.run(4.2)
		check("phone FLY held past empty: off", w.meters.Fly.active == false and w.meters.Fly.value == 0)
		w.run(3)
		check("...finger still on: stays empty", w.meters.Fly.value == 0, w.meters.Fly.value)
		w.meters.Fly.ui = false
		check("...let go in the air: refill starts 0.8 s on", delayOf(w.riseAfter("Fly", 3), 0.8))
	end

	-- phone with the setting off: FLY alone, the same refills
	do
		local w = world({ touch = true, setting = false })
		w.meters.Fly.ui = true
		w.run(0.5)
		check("setting off: FLY alone", w.fly == true and w.boost == false and w.env.freeBoost == false)
		w.meters.Fly.ui = false
		w.car.arcade.airborne = true
		check("setting off: FLY refills in the air, 0.8 s", delayOf(w.riseAfter("Fly", 3), 0.8))
		w.meters.Boost.ui = true
		w.run(1)
		w.meters.Boost.ui = false
		local v = w.meters.Boost.value
		w.run(2)
		check("setting off: BOOST holds in the air", math.abs(w.meters.Boost.value - v) < 1e-6, w.meters.Boost.value)
		w.car.arcade.airborne = false
		check("setting off: BOOST refills on landing", (w.riseAfter("Boost", 1) or 9) <= DT * 1.5)
		local w2 = world({ touch = true, setting = false })
		w2.meters.Fly.ui = true
		w2.run(0.5)
		w2.meters.Fly.ui = false
		check("setting off: FLY on the ground: at once", (w2.riseAfter("Fly", 1) or 9) <= DT * 1.5)
	end

	-- on foot: refills, a key held doesn't stop it
	do
		local w = world({})
		w.meters.Boost.value = 0.5
		w.meters.Fly.value = 0.5
		w.noCar = true
		w.keys.space = true
		w.keys.shift = true
		check("on foot, PC, Space and Shift down: refills", (w.riseAfter("Fly", 1) or 9) <= DT * 1.5 and w.meters.Boost.value > 0.5)
		local w2 = world({ touch = true })
		w2.meters.Boost.value = 0.5
		w2.meters.Fly.value = 0.5
		w2.noCar = true
		check("on foot, phone: refills", (w2.riseAfter("Fly", 1) or 9) <= DT * 1.5 and w2.meters.Boost.value > 0.5)
	end

	-- the table does what it says
	do
		local rules = {
			Touch = { Boost = { Ground = 0, Air = 0.6 }, Fly = { Ground = 0, Air = false } },
			Other = { Boost = { Ground = 0.6, Air = 0.6 }, Fly = { Ground = false, Air = 0.8 } },
		}
		local w = world({ rules = rules })
		w.keys.space = true
		w.run(1)
		w.keys.space = false
		local v = w.meters.Fly.value
		w.run(2)
		check("table: Other.Fly.Ground false: no refill on the ground", math.abs(w.meters.Fly.value - v) < 1e-6, w.meters.Fly.value)
		w.car.arcade.airborne = true
		check("table: Other.Fly.Air 0.8: refills in the air", (w.riseAfter("Fly", 1) or 9) <= DT * 1.5)
		local w2 = world({ touch = true, rules = rules })
		w2.car.arcade.airborne = true
		w2.meters.Boost.ui = true
		w2.run(1)
		w2.meters.Boost.ui = false
		check("table: Touch.Boost.Air 0.6: by time in the air", delayOf(w2.riseAfter("Boost", 2), 0.6))
		w2.meters.Fly.ui = true
		w2.run(1)
		w2.meters.Fly.ui = false
		local v2 = w2.meters.Fly.value
		w2.run(2)
		check("table: Touch.Fly.Air false: no refill in the air", math.abs(w2.meters.Fly.value - v2) < 1e-6, w2.meters.Fly.value)
	end

	-- the jets refill (2026-11-07, user: "for platforms too when getting a quest to go up platforms, make it so the boost /fly
	-- resets instantly when landing. Same with when going through rings/flying quests"; Missions.Rules.JetRefill)
	do
		-- a quest's landing: both full the frame the wheels come down; the server's copy (JetRefill: pinned full) never behind
		local w = world({ jetRefill = true })
		local asked = {}
		w.env.DriveController.landingRefill = function(pos, air)
			table.insert(asked, air)
			return air >= 0.3
		end
		w.car.arcade.airborne = true
		w.keys.space = true
		w.keys.shift = true
		w.run(1.5)
		w.keys.space = false
		w.keys.shift = false
		w.run(0.2)
		local fly0, boost0 = w.meters.Fly.value, w.meters.Boost.value
		w.car.arcade.airborne = false
		w.run(DT)
		check("refill: a landing after 1.7 s in the air -> FLY and BOOST full that frame", fly0 < 0.7 and boost0 < 0.6
			and w.meters.Fly.value == 1 and w.meters.Boost.value == 1, string.format("%.2f %.2f -> %.2f %.2f", fly0, boost0, w.meters.Fly.value, w.meters.Boost.value))
		check("refill: asked once, with the time in the air", #asked == 1 and math.abs(asked[1] - 1.7) < 0.05, asked[1])
		check("refill: the server's copy stays full while JetRefill is set", w.server.meters.Fly.value == 1 and w.server.meters.Boost.value == 1)
		ahead("refill: landing", w)
		-- a bump (0.2 s in the air): no refill
		w.keys.space = true
		w.run(1)
		w.keys.space = false
		w.car.arcade.airborne = true
		w.run(0.2)
		local f1 = w.meters.Fly.value
		w.car.arcade.airborne = false
		w.run(DT)
		check("refill: a 0.2 s bump -> no refill", w.meters.Fly.value < 0.9 and math.abs(w.meters.Fly.value - f1) < 0.05, w.meters.Fly.value)
		-- a held FLY through the landing: full, and it burns on from full
		w.car.arcade.airborne = true
		w.keys.space = true
		w.run(1)
		w.car.arcade.airborne = false
		w.run(DT)
		check("refill: FLY held through the landing -> full, still burning", w.meters.Fly.value > 0.99 and w.meters.Fly.active == true, w.meters.Fly.value)
		w.keys.space = false
		w.run(0.1)
		-- landingRefill says no (off a pad): the device's own rule (PC: 0.6 s after let-go)
		local w2 = world({})
		w2.env.DriveController.landingRefill = function()
			return false
		end
		w2.car.arcade.airborne = true
		w2.keys.space = true
		w2.run(1)
		w2.keys.space = false
		w2.car.arcade.airborne = false
		check("refill: a landing it says no to -> the PC rule (0.6 s)", delayOf(w2.riseAfter("Fly", 2), 0.6))
		-- DriveController.refillJets (the server's JetsRefill): both full, no wait left after a let-go
		local w3 = world({})
		w3.keys.space = true
		w3.run(1)
		w3.keys.space = false
		w3.run(0.1)
		w3.env.DriveController.refillJets()
		check("refill: refillJets -> both full", w3.meters.Fly.value == 1 and w3.meters.Boost.value == 1)
		check("refill: refillJets drops the let-go wait", w3.meters.Fly.lastActive == -math.huge and w3.meters.Fly.heldAt == nil)
		-- VehicleService:refillJets: the server's copy full first (then the client is told)
		w3.server.meters.Fly.value, w3.server.meters.Boost.value = 0.2, 0.3
		w3.serverVS:refillJets(w3.fakePlayer)
		check("refill: VehicleService:refillJets -> the server's copy full", w3.server.meters.Fly.value == 1 and w3.server.meters.Boost.value == 1)
		-- without JetRefill the server's copy drains as before (not pinned)
		local w4 = world({})
		w4.keys.space = true
		w4.run(2)
		check("refill: no JetRefill -> the server's copy drains as before", w4.server.meters.Fly.value < 0.6, w4.server.meters.Fly.value)
		ahead("refill: no JetRefill", w4)
	end

	table.sort(rows)
	return ("%d checks, %d failed\n%s"):format(#rows, fails, table.concat(rows, "\n"))
end
