-- build/tools/road_button_sim.lua: the REAL Client/UI/RoadButton and the REAL CarPhysics.inWater from disk, the first on fake services and a fake clock, the
-- second on the real terrain, in edit mode (no play test, changes nothing in the place). Usage (execute_luau):
-- return loadstring(game:GetService("HttpService"):GetAsync("http://127.0.0.1:58761/build/tools/road_button_sim.lua", true))()()
return function()
	local HS = game:GetService("HttpService")
	local BASE = "http://127.0.0.1:58761/"
	local function get(url)
		return (string.gsub(HS:GetAsync(BASE .. url .. "?x=" .. os.clock(), true), "\r", ""))
	end
	local SRC = get("src/Client/UI/RoadButton.lua")
	local CP = get("src/Shared/CarPhysics.lua")
	local ca = string.find(CP, "function CarPhysics.inWater", 1, true)
	local cb = string.find(CP, "function CarPhysics.refreshFilter", ca, true)
	assert(ca and cb, "inWater not found")
	local realWater = assert(loadstring("local CarPhysics = {}\n" .. string.sub(CP, ca, cb - 1) .. "\nreturn CarPhysics.inWater", "=inWater"))()

	local rows: { string } = {}
	local fails = 0
	local function check(name: string, ok: boolean, detail: any)
		table.insert(rows, (if ok then "ok   " else "FAIL ") .. name .. "  " .. tostring(detail == nil and "" or detail))
		if not ok then
			fails += 1
		end
	end

	local DT = 0.1

	local function world(input: string?)
		local w: any = { t = 100, wet = false, sent = {}, bound = false, attrs = { ClientMode = "Driving" }, cars = {} }
		w.sim = {
			chassis = { Parent = true, Anchored = false, Position = Vector3.new(0, -20, 0), AssemblyLinearVelocity = Vector3.zero },
			arcade = { flying = false, flipping = false },
			drive = { pedal = 0, IBrake = 0 },
		}
		local noop = function() end
		local function holder(parent, props)
			local f: any = { Parent = parent, Visible = false, AbsolutePosition = Vector2.zero, AbsoluteSize = Vector2.zero }
			for k, v in props or {} do
				f[k] = v
			end
			function f:Destroy()
				self.Parent = nil
			end
			function f:SetAttribute() end
			w.lastHolder = w.lastHolder or f
			return f
		end
		local ring = { width = 60 }
		w.hud = { ui = { input = input or "Keyboard", _glyphSlot = noop }, driveLayer = {}, root = { Parent = {} }, m = 20, gauges = { boost = ring }, speedPill = nil }
		local UI = { hud = w.hud }
		function UI:_drive(_: string)
			return w.sim
		end
		local mods: any = {
			UIKit = {
				Shared = { WaitForChild = function(_, n) return n end },
				C = { charcoal = Color3.new() },
				frame = holder,
				corner = noop,
				pad = noop,
				list = noop,
				X = Enum.AutomaticSize.X,
				sound = noop,
			},
			RoundButton = {
				new = function()
					return { button = holder({}, {}), setDown = noop }
				end,
				hold = noop,
				tap = noop,
				wordSize = function() return 10 end,
			},
			Net = { send = function(kind) table.insert(w.sent, kind) end },
			CopView = { shows = function() return true end },
			CarPhysics = { inWater = function() return w.wet end },
			UIController = UI,
		}
		local services: any = {
			Players = { LocalPlayer = { GetAttribute = function(_, k) return w.attrs[k] end } },
			RunService = {
				IsStudio = function() return true end,
				Heartbeat = { Connect = function(_, f) w.hb = f end },
			},
			ContextActionService = {
				BindActionAtPriority = function() w.bound = true end,
				UnbindAction = function() w.bound = false end,
			},
		}
		local env: any = setmetatable({
			game = { GetService = function(_, n) return services[n] end },
			script = { Parent = { WaitForChild = function(_, n) return n end } },
			require = function(x) return mods[x] end,
			os = { clock = function() return w.t end },
			workspace = {
				FindFirstChild = function(_, n)
					if n == "Cars" then
						return { GetChildren = function() return w.cars end }
					end
					return nil
				end,
			},
		}, { __index = getfenv() })
		local fn = assert(loadstring(SRC, "=RoadButton"))
		setfenv(fn, env)
		local RB = fn()
		w.RB = RB
		RB:Start()
		function w.run(s: number, f: any)
			for _ = 1, math.floor(s / DT + 0.5) do
				w.t += DT
				if f then
					f(w)
				end
				w.hb(DT)
			end
		end
		function w.copNear()
			w.cars = { {
				IsA = function() return true end,
				GetAttribute = function(_, k) return k == "Police" end,
				PrimaryPart = { Position = w.sim.chassis.Position + Vector3.new(10, 0, 0) },
			} }
		end
		return w
	end

	-- the water
	do
		local w = world()
		w.wet = true
		w.run(1.8)
		check("in the water, 1.8 s, no pedal: not yet", w.RB.state().shown == false, w.RB.state().wetFor)
		w.run(0.4)
		check("in the water, 2.2 s: shows, no pedal pressed", w.RB.state().shown == true and w.RB.state().why == "water", w.RB.state().why)
		check("...T / Y bound", w.bound == true)
		w.sim.chassis.AssemblyLinearVelocity = Vector3.new(60, 0, 0)
		w.sim.chassis.Position += Vector3.new(50, 0, 0)
		w.run(0.3)
		check("...driving along the sea bed at 60: stays", w.RB.state().shown == true)
		w.sim.arcade.flying = true
		w.run(0.3)
		check("...FLY on, still under water: stays", w.RB.state().shown == true)
		w.sim.arcade.flying = false
		w.copNear()
		w.run(0.3)
		check("...a cop 10 away: stays", w.RB.state().shown == true)
		w.cars = {}
		w.wet = false
		w.sim.chassis.AssemblyLinearVelocity = Vector3.new(60, 0, 0)
		w.run(0.3)
		check("out of the water: gone", w.RB.state().shown == false and w.bound == false, w.RB.state().why)
		w.wet = true
		w.run(1)
		w.wet = false
		w.run(0.1)
		w.wet = true
		w.run(1.5)
		check("in and out: the count starts over", w.RB.state().shown == false, w.RB.state().wetFor)
	end
	-- pressing
	do
		local w = world()
		w.wet = true
		w.run(2.2)
		w.RB.press()
		check("press: sends ToRoad", w.sent[1] == "ToRoad" and #w.sent == 1)
		check("press: gone", w.RB.state().shown == false)
		w.run(4)
		check("still under water (refused) 4 s on: not yet", w.RB.state().shown == false)
		w.run(2.2)
		check("...after the 6 s cooldown: back", w.RB.state().shown == true)
		w.sim.chassis.Anchored = true -- the server moving the car
		w.wet = false
		w.run(0.3)
		check("server moves the car: gone", w.RB.state().shown == false, w.RB.state().why)
	end
	-- what still blocks it in the water
	do
		local w = world()
		w.wet = true
		w.run(2.2)
		w.attrs.Arrest = 0.2
		w.run(0.2)
		check("arrest: gone", w.RB.state().shown == false and w.RB.state().why == "arrest", w.RB.state().why)
		w.attrs.Arrest = nil
		w.run(0.2)
		check("arrest called off, still under water: back", w.RB.state().shown == true)
		w.attrs.ClientMode = "OnFoot"
		w.run(0.2)
		check("out of the car: gone", w.RB.state().shown == false and w.RB.state().why == "notDriving", w.RB.state().why)
	end
	-- the old rule, dry: unchanged
	do
		local w = world()
		w.sim.drive.pedal = 1
		w.run(2.8)
		check("dry, stuck with the gas, 2.8 s: not yet", w.RB.state().shown == false, w.RB.state().stuckFor)
		w.run(0.5)
		check("dry, stuck with the gas, 3.3 s: shows", w.RB.state().shown == true and w.RB.state().why == "stuck", w.RB.state().why)
		w.sim.chassis.AssemblyLinearVelocity = Vector3.new(20, 0, 0)
		w.run(0.2)
		check("dry: moving off: gone", w.RB.state().shown == false, w.RB.state().why)
		local w2 = world()
		w2.run(5)
		check("dry, standing with no pedal, 5 s: nothing", w2.RB.state().shown == false)
		local w3 = world()
		w3.copNear()
		w3.sim.drive.pedal = 1
		w3.run(5)
		check("dry, stuck with a cop 10 away: nothing", w3.RB.state().shown == false and w3.RB.state().why == "cop", w3.RB.state().why)
		local w4 = world()
		w4.sim.arcade.flying = true
		w4.sim.drive.pedal = 1
		w4.run(5)
		check("dry, flying: nothing", w4.RB.state().shown == false and w4.RB.state().why == "flying", w4.RB.state().why)
		local w5 = world("Touch")
		w5.wet = true
		w5.run(2.2)
		check("touch layout: shows in the water", w5.RB.state().shown == true and w5.RB.state().mounted == true)
	end

	-- CarPhysics.inWater on the real terrain: the middle of the sea, depth by depth
	do
		local at = Vector3.new(-2798, 0, 3282)
		for _, c in { { 6, false }, { 2, false }, { -2, false }, { -3.9, false }, { -4.1, true }, { -5.4, true }, { -8, true }, { -12, true }, { -18, true }, { -20.5, true }, { -22, true } } do
			local got = realWater(Vector3.new(at.X, c[1], at.Z))
			check(("sea, y %.1f: %s"):format(c[1], tostring(c[2])), got == c[2], got)
		end
		local Home = Vector3.new(-82, 2.6, 491)
		check("Home lot: dry", realWater(Home) == false)
		check("street (90, 133): dry", realWater(Vector3.new(90, 2.6, 133)) == false)
		check("Coast road (3266, 3.8, 232): dry", realWater(Vector3.new(3266, 3.8, 232)) == false)
		check("deep under the map: dry", realWater(Vector3.new(0, -400, 0)) == false)
		check("out past the terrain: no error", realWater(Vector3.new(1e6, 0, 1e6)) == false)
	end

	table.sort(rows)
	return ("%d checks, %d failed\n%s"):format(#rows, fails, table.concat(rows, "\n"))
end
