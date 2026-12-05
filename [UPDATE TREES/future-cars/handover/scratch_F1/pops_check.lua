-- Run F1: the pops trigger as written in the STAGED ExhaustFxController (its block cut out of the file's text and run on stand-ins, with
-- the staged BodyKits / CarFeelConfig): speed sweeps for a Cyclone (own car and another player's) and a Roadster; counts burst calls.
assert(game.PlaceId == 0 and game.Name == "carsmodels.rbxl", "wrong place")
local HS = game:GetService("HttpService")
local BASE = "http://127.0.0.1:58761/%5BUPDATE%20TREES/future-cars/stage/src/"
local function get(p) return HS:GetAsync(BASE .. p .. "?t=" .. os.clock(), true) end
local fx = get("Client/Controllers/ExhaustFxController.lua")
local a = string.find(fx, "%-%- a `pops` body's pretend up%-shifts")
local b = string.find(fx, "%-%- queued pops", a)
assert(a and b, "block not found")
local block = string.sub(fx, a, b - 1)
local BodyKits = assert(loadstring(get("Shared/BodyKits.lua")))()
local CarFeelConfig = assert(loadstring(get("Shared/CarFeelConfig.lua")))()
local wrap = assert(loadstring("local shown, visual, car, ch, own, ownState, r, BodyKits, EX, CarFeelConfig, burst, rng = ...\n" .. block))
local out = {}
local function run(body, own, profile, label)
	local attrs = { TopSpeed = 160, EngineLoad = 0, Engine = "Stock" }
	local visual = { GetAttribute = function(_, k) return if k == "Body" then body else nil end, GetPivot = function() return CFrame.identity end }
	local car = { GetAttribute = function(_, k) return attrs[k] end }
	local ch = { AssemblyLinearVelocity = Vector3.zero }
	local st = { pedal = 0 }
	local r = {}
	local bursts = {}
	local function burst(_, n, power, flames) bursts[#bursts + 1] = string.format("%d pops (power %.1f, flames %.2f) at %.1f", n, power, flames, -ch.AssemblyLinearVelocity.Z) end
	local function at(speed, gas)
		ch.AssemblyLinearVelocity = Vector3.new(0, 0, -speed)
		st.pedal = if gas then 1 else 0
		attrs.EngineLoad = if gas then 1 else 0
		wrap(false, visual, car, ch, own, if own then st else nil, r, BodyKits, CarFeelConfig.Exhaust, CarFeelConfig, burst, Random.new(1))
	end
	for _, step in profile do
		if step[1] == "ramp" then
			for s = step[2], step[3], (if step[3] >= step[2] then 1 else -1) do at(s, step[4]) end
		else
			for _ = 1, step[2] do for _, s in step[3] do at(s, step[4]) end end
		end
	end
	out[#out + 1] = string.format("%s: %d bursts %s", label, #bursts, table.concat(bursts, "; "))
end
local P = CarFeelConfig.Exhaust.PopShifts
out[#out + 1] = string.format("shift points at top 160: %.2f %.2f %.2f, re-arm under %.2f %.2f %.2f", P[1] * 160, P[2] * 160, P[3] * 160,
	(P[1] - 0.05) * 160, (P[2] - 0.05) * 160, (P[3] - 0.05) * 160)
-- 0 -> 170 on the gas, then hovering 125 .. 131 x 50, then down to 110 and up again; then down to 0, up to 170 OFF the gas, then back on
local profile = {
	{ "ramp", 0, 170, true },
	{ "osc", 50, { 125, 127, 129, 131, 129, 127 }, true },
	{ "ramp", 170, 110, true },
	{ "ramp", 110, 170, true },
	{ "ramp", 170, 0, false },
	{ "ramp", 0, 170, false },
}
run("Cyclone", true, profile, "Cyclone, my own car (DriveController pedal)")
run("Cyclone", false, profile, "Cyclone, another player's (EngineLoad attribute)")
run(nil, true, profile, "Roadster (no row pops)")
run("Devlo", true, profile, "Devlo (no pops)")
-- reversing fast: forward speed negative, never a pop
run("Cyclone", true, { { "ramp", 0, -170, true } }, "Cyclone reversing")
return table.concat(out, "\n")
