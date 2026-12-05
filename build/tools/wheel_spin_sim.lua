-- build/tools/wheel_spin_sim.lua: runs CarVisualController's real spinWheel (cut out of src over the
-- local file server) on fake wheels, edit mode, through execute_luau. The logic only: rates and steps,
-- no physics. Real numbers come from a play test.
--   return loadstring(game:GetService("HttpService"):GetAsync("http://127.0.0.1:58761/build/tools/wheel_spin_sim.lua", true))()
local HS = game:GetService("HttpService")
local src = string.gsub(HS:GetAsync("http://127.0.0.1:58761/src/Client/Controllers/CarVisualController.lua", true), "\r", "")
local a = string.find(src, "local WHEEL_SPIN = {", 1, true)
local b = string.find(src, "local player = Players.LocalPlayer", a, true)
local c = string.find(src, "local function spinWheel(", 1, true)
local e = string.find(src, "local function remoteRoll(", c, true)
local chunk = string.sub(src, a, b - 1) .. string.sub(src, c, e - 1) .. "\nreturn spinWheel, WHEEL_SPIN\n"
-- strip the Luau type annotations loadstring is happy with anyway; the fake WheelRay comes in as a global
local ground = true
local WheelRay = { reuse = function()
	return true, if ground then {} else nil
end }
local fn = assert(loadstring(chunk, "=spinWheel"))
setfenv(fn, setmetatable({ WheelRay = WheelRay }, { __index = getfenv(0) }))
local spinWheel, S = fn()

local function wheel(flip)
	local x = if flip then Vector3.new(-1, 0, 0) else Vector3.new(1, 0, 0) -- the arm's X points inboard
	return {
		flip = flip, r = 1.3, rate = 0, angle = 0, ground = true,
		wheel = { AssemblyAngularVelocity = Vector3.zero },
		arm = { AssemblyAngularVelocity = Vector3.zero, CFrame = { XVector = x } },
	}
end

-- physical spin for a forward roll at v studs/s, about the arm's X
local function roll(w, v)
	local rate = -v / w.r -- knuckle frame
	w.wheel.AssemblyAngularVelocity = w.arm.CFrame.XVector * (if w.flip then -rate else rate)
end

local up = Vector3.yAxis
local function run(w, secs, dt, fwd, flat, brake)
	local maxStep, sumStep, n = 0, 0, 0
	local t = 0
	while t < secs do
		local before = w.angle
		spinWheel(w, dt, up, fwd, flat, brake)
		local step = (w.angle - before + math.pi) % (2 * math.pi) - math.pi
		maxStep = math.max(maxStep, math.abs(step))
		sumStep += step
		n += 1
		t += dt
	end
	return { rate = math.floor(w.rate * 100) / 100, degPerFrame = math.floor(math.deg(sumStep / n) * 100) / 100, maxDeg = math.floor(math.deg(maxStep) * 100) / 100 }
end

local out = {}
for _, flip in ipairs({ false, true }) do
	local key = if flip then "right" else "left"
	local w = wheel(flip)
	local dt = 1 / 60
	ground = true
	roll(w, 20)
	out[key .. "_ground_20"] = run(w, 1, dt, 20, 20, false)
	roll(w, 100)
	out[key .. "_ground_100"] = run(w, 1, dt, 100, 100, false)
	-- off a ramp at 100: physics stops the wheel, the car keeps going
	ground = false
	roll(w, 0)
	out[key .. "_air_0.5s"] = run(w, 0.5, dt, 100, 100, false)
	out[key .. "_air_3s_more"] = run(w, 3, dt, 100, 100, false)
	-- it slows to a hover
	out[key .. "_hover_3s"] = run(w, 3, dt, 0, 0, false)
	-- gas held at a hover: the physics wheel spins up
	roll(w, 60)
	out[key .. "_hover_gas_1s"] = run(w, 1, dt, 0, 0, false)
	roll(w, 0)
	-- own brake
	out[key .. "_air_brake_0.5s"] = run(w, 0.5, dt, 80, 80, true)
	-- landing at 80: the physics wheel comes back up
	ground = true
	roll(w, 80)
	out[key .. "_landed_0.25s"] = run(w, 0.25, dt, 80, 80, false)
	-- a parked wheel holds a tiny rate of either sign: FLY from a standstill still spins it forwards
	for _, tiny in ipairs({ 0.01, -0.01 }) do
		local p = wheel(flip)
		p.rate = tiny
		ground = false
		out[key .. "_from_rest_" .. tiny] = run(p, 1, dt, 20, 20, false)
	end
	ground = true
	-- reversing
	roll(w, -15)
	out[key .. "_reverse_15"] = run(w, 1, dt, -15, 15, false)
	-- parked
	roll(w, 0)
	out[key .. "_parked"] = run(w, 1, dt, 0, 0, false)
end
-- 20 fps, fast: never past the limit, still forwards
local w = wheel(false)
ground = true
roll(w, 150)
out.left_ground_150_at_20fps = run(w, 1, 1 / 20, 150, 150, false)
out.maxStepDeg = math.deg(S.MaxStep)
return out
