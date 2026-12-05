--!nocheck
-- checks/F5_tube_check.luau (contract F5 phase 2, 2026-11-24). Run:
--   lune run "checks/F5_tube_check.luau" "<MX folder with forward slashes>"
-- 1. PROOF THAT ONLY "tube" PARTS CHANGE: the staged AChassis/Arcade.lua minus its three TUBE 2026-11-24 hunks is the
--    pre copy byte for byte (CRLF / LF as they are); the new guide is chosen only where a part's StickGuide == "tube";
--    tubeAxis is called only from that branch; the staged file compiles.
-- 2. THE NEW HEADING RULE, the hunk's own text (loaded from the staged file), stepped over the tube's REAL panel frames
--    from the dump (stage_readback/F5_stunts.lua: StuntBaysmain/tunnel_06 and tunnel_05): a car entering at the near
--    mouth on the floor at 80 / 100 / 150 / 200 / 310 studs/s, straight and 20 degrees off, hands off; and steering held.
--    The car on the tube: Stick holds it to the panel (pull >= 0.3 g at any angle above 16 studs/s: Arcade 704-728,
--    1039-1061), surface gravity 0.35 g downhill along the surface, the engine keeps the entry speed (40 studs/s^2), the
--    guide turns the heading about the panel's normal at min(rate x angle, angle / dt) (Arcade 869-881). The tyres
--    hold the sideways share (a car rolling straight follows the tube's geodesic). The tube is treated as round
--    (radius 34) for the motion and as its 20 flat panels for the normals the guide reads.
-- Prints every result; exits with an error if a check fails.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local serde = require("@lune/serde")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local Vector3, CFrame = roblox.Vector3, roblox.CFrame

local MX = process.args[1] or "."
local fails, passes = 0, 0
local function ok(cond: boolean, what: string)
	if cond then
		passes += 1
	else
		fails += 1
		print("FAIL: " .. what)
	end
end

-- ---------------------------------------------------------------------------------------------------- 1. the diff
local pre = fs.readFile(MX .. "/fixes/stage_jumps/pre/src/Shared/AChassis/Arcade.lua")
local stg = fs.readFile(MX .. "/fixes/stage_jumps/src/Shared/AChassis/Arcade.lua")
local nl = if string.find(stg, "\r\n") then "\r\n" else "\n"
local lines = string.split(stg, nl)
local keep, i, removed = {}, 1, 0
while i <= #lines do
	local l = lines[i]
	if string.find(l, "TUBE 2026-11-24 BEGIN", 1, true) then
		-- the constant + function block up to its END marker and the blank line after it
		while not string.find(lines[i], "TUBE 2026-11-24 END", 1, true) do
			i += 1
			removed += 1
		end
		i += 1
		removed += 1
		if lines[i] == "" then
			i += 1
			removed += 1
		end
	elseif string.find(l, 'elseif tag == "tube" then -- TUBE 2026-11-24', 1, true) then
		i += 2 -- that line and `guide = "tube"`
		removed += 2
	elseif string.find(l, 'if guide == "tube" then -- TUBE 2026-11-24', 1, true) then
		-- the block to its own `end` (same indentation)
		local indent = string.match(l, "^(%s*)")
		i += 1
		removed += 1
		while not (lines[i] == indent .. "end") do
			i += 1
			removed += 1
		end
		i += 1
		removed += 1
	else
		table.insert(keep, l)
		i += 1
	end
end
ok(table.concat(keep, nl) == pre, "the staged Arcade minus its TUBE hunks equals the pre copy")
print(("1. Arcade: %d lines in the hunks; the rest equals the pre copy: %s"):format(removed, tostring(table.concat(keep, nl) == pre)))
local c1 = select(2, string.gsub(stg, 'guide = "tube"', ""))
local c2 = select(2, string.gsub(stg, "tubeAxis%(", ""))
ok(c1 == 1 and string.find(stg, 'guide, climbAxis, climbRate, climbMax = "tube", ax,', 1, true) ~= nil, 'guide = "tube" is set only by the tag branch; the hunk turns it into the climb axis')
ok(string.find(stg, 'elseif tag == "tube" then -- TUBE 2026-11-24\n\t\t\tguide = "tube"', 1, true) ~= nil
	or string.find(stg, 'elseif tag == "tube" then -- TUBE 2026-11-24\r\n\t\t\tguide = "tube"', 1, true) ~= nil, 'the tag branch is `tag == "tube"`')
ok(c2 == 2, "tubeAxis is defined once and called once")
local okc, errc = pcall(luau.compile, stg)
ok(okc, "the staged Arcade compiles: " .. tostring(errc))
print(("   guide = \"tube\" x%d, tubeAxis( x%d, compiles %s"):format(c1, c2, tostring(okc)))

-- ---------------------------------------------------------------------------------------------------- 2. the rule
local hunk = string.match(stg, "%-%- TUBE 2026%-11%-24 BEGIN.-%-%- TUBE 2026%-11%-24 END")
assert(hunk, "the TUBE hunk")
hunk = string.gsub(hunk, ": BasePart", ""):gsub(": Vector3%?", ""):gsub(": Vector3", "")
local env = { Vector3 = Vector3, CFrame = CFrame, math = math, type = type }
local fn = luau.load(luau.compile(hunk .. "\nreturn tubeAxis, TUBE"), { environment = env })
local tubeAxis, TUBE = fn()

local function units(path: string)
	local out = {}
	for _, line in string.split(fs.readFile(path), "\n") do
		line = string.gsub(line, "\r", "")
		if #line > 2 then
			local u = serde.decode("json", line)
			out[u.name] = u
		end
	end
	return out
end
local U = units(MX .. "/stage_readback/F5_stunts.lua")
for k, v in units(MX .. "/stage_readback/F5_stunts_2.lua") do
	U[k] = v
end

local G, SG, ACC, R, CH = 90, 0.35, 40, 34, 1.85
local A_LAT, WB = 150, 9.8
local function panelsOf(name: string)
	local list = {}
	for _, p in U[name].parts do
		if p.n == "TunnelPanel" then
			local c = p.cf
			local cf = CFrame.new(c[1], c[2], c[3], c[4], c[5], c[6], c[7], c[8], c[9], c[10], c[11], c[12])
			local attrs = { StickGuide = "tube" }
			table.insert(list, { CFrame = cf, Position = cf.Position, Size = Vector3.new(p.s[1], p.s[2], p.s[3]), Name = p.n,
				GetAttribute = function(_, k) return attrs[k] end })
		end
	end
	return list
end

local function simulate(panels, v0: number, psi0: number, steer: boolean)
	-- the tube's axis from its panels
	local sum = Vector3.zero
	for _, p in panels do
		sum += p.Position
	end
	local A = sum / #panels
	local T = panels[1].CFrame.LookVector -- the travel: the panels' +LookVector (the traffic's way in both bays)
	local Y = Vector3.yAxis
	local S = T:Cross(Y).Unit -- the right of a car going along T on the floor
	local function radial(phi: number): Vector3
		return -Y * math.cos(phi) + S * math.sin(phi)
	end
	local function panelAt(phi: number)
		local r = radial(phi)
		local best, bd = nil, -2
		for _, p in panels do
			local d = (p.Position - A).Unit:Dot(r)
			if d > bd then
				best, bd = p, d
			end
		end
		return best
	end
	local half = panels[1].Size.Z / 2
	local s = -half + 0.5 -- the near mouth (along T from the middle)
	local phi, v, t, dt = 0, v0, 0, 1 / 120
	local nC = -radial(phi)
	local hd = (T * math.cos(psi0) + T:Cross(nC) * math.sin(psi0)).Unit
	local maxH, slow, fell = 0, 0, false
	local track = {}
	while s >= -half and s <= half and t < 15 do
		nC = -radial(phi)
		local P = panelAt(phi)
		local nP = P.CFrame.UpVector
		local pos = A + T * s + radial(phi) * (R - CH) -- the chassis
		-- the heading in this panel's plane (what the game's stickNormal sees)
		local hdP = (hd - nP * hd:Dot(nP)).Unit
		local yaw = 0
		if steer then
			local delta = math.rad(2.4 * 180 / 14) * (1 - math.min(v / 300, 0.8))
			yaw = -math.min(v * math.tan(delta) / WB, A_LAT / math.max(v, 1)) -- (minus: about n toward the right)
		else
			local ax = tubeAxis(P, nP, hdP, pos, hdP * v)
			if ax then
				local ang = math.acos(math.clamp(ax:Dot(hdP), -1, 1))
				if ang > 1e-3 and ang < math.pi then
					local sgn = if hdP:Cross(ax):Dot(nP) >= 0 then 1 else -1
					yaw = sgn * math.min(ang * TUBE.Rate, ang / dt)
				end
			end
		end
		hd = CFrame.fromAxisAngle(nC, yaw * dt):VectorToWorldSpace(hd)
		hd = (hd - nC * hd:Dot(nC)).Unit
		-- along the heading: surface gravity (downhill share) and the engine
		local down = (nC * nC.Y - Y) * (G * SG)
		v += down:Dot(hd) * dt
		if v < v0 then
			v = math.min(v0, v + ACC * dt)
		end
		if nC.Y < 0.2 and v < 16 then
			slow += dt
			if slow > 0.8 then
				fell = true
				break
			end
		else
			slow = 0
		end
		-- move on the cylinder (the heading's angle to the axis is kept: a geodesic)
		local tr = T:Cross(nC)
		local du, dz = v * hd:Dot(tr) * dt, v * hd:Dot(T) * dt
		local psi = math.atan2(hd:Dot(tr), hd:Dot(T))
		phi += du / R
		s += dz
		nC = -radial(phi)
		hd = (T * math.cos(psi) + T:Cross(nC) * math.sin(psi)).Unit
		local h = R - R * math.cos(phi)
		maxH = math.max(maxH, h)
		t += dt
		if #track == 0 or t - track[#track].t >= 0.05 then
			table.insert(track, { t = t, s = s + half, deg = math.deg(phi), h = h })
		end
	end
	local h = R - R * math.cos(phi)
	return { turns = phi / (2 * math.pi), maxH = maxH, exitH = h, out = if fell then "falls (stalled overhead)" elseif s > half then "far mouth" elseif s < -half then "back out the near mouth" else "inside", t = t, track = track }
end

local report = {}
for _, bay in { "StuntBaysmain/tunnel_06", "StuntBaysmain/tunnel_05" } do
	local panels = panelsOf(bay)
	ok(#panels == 20, bay .. ": 20 panels")
	print(("2. %s: %d panels, length %.0f"):format(bay, #panels, panels[1].Size.Z))
	report[bay] = {}
	for _, v in { 80, 100, 150, 200, 240, 310 } do
		for _, p in { 0, 20 } do
			local r = simulate(panels, v, math.rad(p), false)
			table.insert(report[bay], { v = v, psi = p, steer = false, turns = r.turns, maxH = r.maxH, exitH = r.exitH, out = r.out, t = r.t, track = r.track })
			print(("   hands off, in at %3d, %2d deg: %.2f turns round, highest %.1f, leaves by the %s %.1f up after %.2f s"):format(v, p, r.turns, r.maxH, r.out, r.exitH, r.t))
			ok(r.out == "far mouth", ("%s %d/%d: leaves by the far mouth"):format(bay, v, p))
			ok(r.exitH <= 6, ("%s %d/%d: on the floor (<= 6 up) at the far mouth (%.1f)"):format(bay, v, p, r.exitH))
			if v <= 200 then
				ok(r.turns >= 0.95, ("%s %d/%d: a full turn round (%.2f)"):format(bay, v, p, r.turns))
			end
		end
		local r = simulate(panels, v, 0, true)
		table.insert(report[bay], { v = v, psi = 0, steer = true, turns = r.turns, maxH = r.maxH, exitH = r.exitH, out = r.out, t = r.t, track = r.track })
		print(("   steering held (no guide, as today), in at %3d: %.2f turns, leaves by the %s %.1f up after %.2f s"):format(v, r.turns, r.out, r.exitH, r.t))
	end
	-- under the minimum: the rule returns nothing (the car just rides as today)
	local P = panels[1]
	ok(tubeAxis(P, P.CFrame.UpVector, P.CFrame.LookVector, P.Position, P.CFrame.LookVector * 79) == nil, bay .. ": nothing under 80 studs/s")
end
fs.writeFile(MX .. "/reports/F5_tube_check_data.json", serde.encode("json", report))
print(("RESULT: %d passed, %d failed"):format(passes, fails))
if fails > 0 then
	error("F5_tube_check: " .. fails .. " failed")
end
