-- races-ui (races local copy, 2026-11-06): checks CameraController.snapForward (the race start: "when starting a race player
-- should always be looking forward in car") on the REAL module from disk (src\...\Controllers\CameraController.lua), with a
-- stand-in car (unparented parts) and stand-in services: no camera of the place is moved, nothing is parented anywhere.
-- The stand-in DriveController behaves like the real one on the grid: the car is held (anchored) by the server, so
-- DriveController doesn't step and sim().heading is the heading from before the teleport.
-- Run with execute_luau on races.rbxl:
--   local HS = game:GetService("HttpService")
--   return loadstring(HS:GetAsync("http://127.0.0.1:58761/%5BUPDATE%20TREES/races/tools/ui3_camera_check.lua", true))()()
-- opts.base = "pushed" checks the last pushed copy, "pre" the original (no snapForward: shows the problem).
local HS = game:GetService("HttpService")
local RS = game:GetService("ReplicatedStorage")
local ROOT = "http://127.0.0.1:58761/%5BUPDATE%20TREES/races/"
local PATH = "StarterPlayer/StarterPlayerScripts/Controllers/CameraController.lua"

local function noop() end
local function signal()
	return { Connect = function() return { Disconnect = noop } end }
end

return function(opts: any?)
	opts = opts or {}
	local base = if opts.base == "pushed" then "pushed/" elseif opts.base == "pre" then "pre/" else "src/"
	local src = string.gsub(HS:GetAsync(ROOT .. base .. PATH, true), "\r", "")

	-- the stand-in car: a chassis part (anchored, as on the grid) in a model; ride height and top speed as a Roadster
	local car = Instance.new("Model")
	car.Name = "Roadster_Test"
	local ch = Instance.new("Part")
	ch.Name = "Chassis"
	ch.Size = Vector3.new(6, 1.6, 14)
	ch.Anchored = true
	ch.Parent = car
	car.PrimaryPart = ch
	car:SetAttribute("TopSpeed", 120)
	car:SetAttribute("RideHeight", 1.85)

	local state = { camera = "Third", speed = 0, forward = 0, boostActive = false, stick = false, flipping = false }
	local sim = { heading = Vector3.new(1, 0, 0) } -- (stale while held: never updated by the stand-in)
	local Drive = {
		getCar = function() return car end,
		state = function() return table.clone(state) end,
		sim = function() return sim end,
		action = noop,
	}

	local render = nil
	local cam = Instance.new("Camera") -- (unparented: never the edit view's camera)
	local fakeWorkspace = setmetatable({
		CurrentCamera = cam,
		FindFirstChild = function() return nil end,
		Raycast = function() return nil end,
	}, { __index = function(_, k) return (workspace :: any)[k] end })
	local playerAttrs = { ClientMode = "Driving" }
	local player = {
		Character = nil, UserId = 1,
		GetAttribute = function(_, k) return playerAttrs[k] end,
		GetAttributeChangedSignal = function() return signal() end,
	}
	local services = {
		Players = { LocalPlayer = player, GetPlayers = function() return {} end },
		RunService = { BindToRenderStep = function(_, _, _, fn) render = fn end },
		UserInputService = {
			InputBegan = signal(), InputChanged = signal(), InputEnded = signal(), WindowFocusReleased = signal(),
			MouseBehavior = Enum.MouseBehavior.Default,
		},
		ContextActionService = { BindActionAtPriority = noop },
		ReplicatedStorage = RS,
	}
	local fakeGame = { GetService = function(_, n) return services[n] or game:GetService(n) end }
	local driveToken = { __drive = true }
	local parent = {
		WaitForChild = function(_, n) return if n == "DriveController" then driveToken else nil end,
		FindFirstChild = function() return nil end,
	}
	local fakeTask = setmetatable({ spawn = noop, delay = noop, defer = noop }, { __index = task })
	-- a clock that moves 1/60 s a frame (frames() below): the snap window, the free look's spring-back and the follow rates
	-- run on it as they would at 60 fps
	local now = os.clock()
	local fakeOs = setmetatable({ clock = function() return now end }, { __index = os })
	local env = setmetatable({
		game = fakeGame, workspace = fakeWorkspace, script = { Parent = parent, Name = "CameraController" }, task = fakeTask, os = fakeOs,
		require = function(m)
			if m == driveToken then
				return Drive
			end
			return require(m)
		end,
	}, { __index = getfenv(0) })
	local chunk = assert(loadstring(src, "=CameraController"))
	setfenv(chunk, env)
	local CC = chunk()
	CC:Start()
	assert(render, "no render step bound")

	local out = { base = base, hasSnap = CC.snapForward ~= nil }
	local function flat(v: Vector3): Vector3
		local f = Vector3.new(v.X, 0, v.Z)
		return if f.Magnitude > 1e-6 then f.Unit else Vector3.zero
	end
	local function angleDeg(a: Vector3, b: Vector3): number
		return math.deg(math.acos(math.clamp(flat(a):Dot(flat(b)), -1, 1)))
	end
	-- where the camera sits against the car: its flat look vs the car's nose (deg), how far behind (studs, along the nose),
	-- how far to the side, its height over the chassis
	local function measure(tag: string)
		local look = ch.CFrame.LookVector
		local rel = cam.CFrame.Position - ch.Position
		local ds = CC.debugState()
		out[tag] = string.format(
			"view vs nose %.2f deg, behind %.2f, side %.2f, up %.2f, yaw %.3f, pitch %.3f, FOV %.1f%s",
			angleDeg(cam.CFrame.LookVector, look), -rel:Dot(flat(look)), rel:Dot(flat(look):Cross(Vector3.yAxis)), rel.Y,
			ds.yaw, ds.pitch, cam.FieldOfView, if ds.snapping then " (snapping " .. string.format("%.2f", ds.snapLeft or 0) .. " s)" else ""
		)
		return angleDeg(cam.CFrame.LookVector, look), ds
	end
	local function frames(n: number)
		for _ = 1, n do
			now += 1 / 60
			render(1 / 60)
		end
	end

	-- 1. driving east, settled behind the car
	ch.CFrame = CFrame.lookAt(Vector3.new(0, 2, 0), Vector3.new(10, 2, 0))
	frames(90)
	measure("a_settled_east")
	-- the player looks around (a right-mouse drag / the right stick): the free look is off the middle
	CC.debugState(0.9, 0.15)
	frames(1)
	measure("b_free_look")
	-- 2. the race start: the car is teleported onto a grid facing north and held there (anchored); sim().heading stays east
	ch.CFrame = CFrame.lookAt(Vector3.new(400, 30, -200), Vector3.new(400, 30, -300))
	if CC.snapForward then
		CC.snapForward(2.8) -- (RaceController at "grid": GO in 2.5 s + 0.3)
	end
	CC.debugState(0.9, 0.15) -- (still dragging as the grid comes)
	frames(1)
	local a1, ds1 = measure("c_grid_first_frame")
	frames(59)
	local a2, ds2 = measure("d_grid_after_1s")
	out.ok_grid = a1 < 0.5 and a2 < 0.5 and math.abs(ds1.yaw) < 1e-6 and math.abs(ds1.pitch) < 1e-6 and math.abs(ds2.yaw) < 1e-6
	-- 3. the same in first person
	state.camera = "First"
	ch.CFrame = CFrame.lookAt(Vector3.new(-300, 12, 80), Vector3.new(-380, 12, 80)) -- (west)
	if CC.snapForward then
		CC.snapForward(0.35) -- (RaceController at "go")
	end
	CC.debugState(-0.7, 0.2)
	frames(1)
	local a3, ds3 = measure("e_first_person_go")
	out.ok_first = a3 < 0.5 and math.abs(ds3.yaw) < 1e-6 and math.abs(ds3.pitch) < 1e-6
	-- 4. after the window (GO + 0.3 s = 2.8 s after the grid): the free look is the player's again (no snap outside the race
	-- start)
	state.camera = "Third"
	frames(110) -- (about 2.8 s after the grid now)
	local _, ds3b = measure("f_window_end")
	frames(10)
	CC.debugState(0.6, 0)
	frames(1)
	local _, ds4 = measure("f_after_window_free_look")
	out.ok_after = math.abs(ds4.yaw) > 0.3 and not ds4.snapping
	out.window_at_2_85s = string.format("snapping %s, left %.2f s", tostring(ds3b.snapping), ds3b.snapLeft or 0)
	-- 5. a held car facing a new way WITHOUT a snap (what happened before): the chase view keeps the stale heading
	ch.CFrame = CFrame.lookAt(Vector3.new(0, 2, 0), Vector3.new(0, 2, 10)) -- (south; sim().heading still east)
	CC.debugState(-0.6, 0)
	frames(150)
	local a5 = measure("g_no_snap_2.5s_held")
	out.no_snap_view_vs_nose_after_2_5s = string.format("%.1f deg", a5)
	car:Destroy()
	cam:Destroy()
	return out
end
