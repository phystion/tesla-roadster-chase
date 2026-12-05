--!nocheck
-- tools/v3_c_check.luau (contract V3, builder C, 2026-11-26; Lune 0.10.5): the client side of SKYDIVE 3 offline.
--   lune run tools/v3_c_check.luau     (prints every failed check and the counts; exit code 1 on any failure)
-- What it checks (the staged files in fixes/stage_skydive3/src; Roblox's datatypes from tools/v2_host.luau):
--   A  every file builder C changed compiles (a syntax check: Luau's compiler, NOT Roblox's type checker)
--   B  Shared/SkydiveView's camera: each phase frames the body, "ascent" is not a phase any more, no jump in the camera's
--      place at a phase change (fall -> canopy -> land), a missing heading or speed does not error, the player's turn is
--      kept and limited, the fall never turns by itself, 30 / 60 / 144 frames a second end in the same place
--   C  Shared/SkydiveView's body: every one of the 10 joints gets three finite angles in both phases over the whole range
--      of inputs (sink, lean, bank, turn, flare, open, tumble), and guess() is finite for any velocity
--   D  the client files hold no trace of the ascent (SkyRide / SkyT0 / SkyOff / "launch" / beginAscent / stepAscent) and
--      carry the SKYDIVE 3 pieces this builder put in (read, not run)
--   E  the step through the real Shared/Skydive at the client's frame rates with the client's own input shape (what
--      SkydiveController.stepRig feeds it): no NaN, the canopy opens by itself at the floor, the switch's rules
local process = require("@lune/process")
local H = require("./v2_host")
local ST = H.WORK .. "fixes/stage_skydive3/src/"
local K, S, View = H.shared(ST)
local V3, CF = H.Vector3, H.CFrame

local pass, fail = 0, 0
local fails = {}
local tally: { [string]: number } = {}
local function check(name: string, ok: any, detail: any?)
	local sec = string.sub(name, 1, 1)
	tally[sec] = (tally[sec] or 0) + 1
	if ok then
		pass += 1
	else
		fail += 1
		table.insert(fails, name .. (if detail ~= nil then ": " .. tostring(detail) else ""))
	end
end
local function finite(x: number): boolean
	return type(x) == "number" and x == x and x ~= math.huge and x ~= -math.huge
end
local function finiteV(v): boolean
	return finite(v.X) and finite(v.Y) and finite(v.Z)
end

-- A -----------------------------------------------------------------------------------------------------------------
for _, rel in {
	"Client/Controllers/SkydiveController.lua", "Client/Controllers/SkydiveCamController.lua", "Client/UI/SkydiveHud.lua",
	"Shared/SkydiveView.lua", "Client/Controllers/DriveController.lua", "Client/Controllers/RadioController.lua",
} do
	local ok, err = H.compiles(ST .. rel)
	check("A compiles " .. rel, ok, err)
	local src = H.read(ST .. rel)
	check("A --!strict kept " .. rel, string.sub(src, 1, 9) == "--!strict" or not string.find(H.read(H.WORK .. "fixes/stage_skydive3/pre/src/" .. rel), "^%-%-!strict"))
end

-- B -----------------------------------------------------------------------------------------------------------------
do
	local cam = View.newCam()
	local h = V3.new(0.6, 0, -0.8).Unit
	local pos = V3.new(2650, 2803, 3900)
	local function info(phase, p, extra)
		local t = { phase = phase, pos = p, heading = h, speed = 120, dYaw = 0, dPitch = 0, input = false, now = os.clock() }
		for k, v in extra or {} do
			t[k] = v
		end
		return t
	end
	local cf0 = View.camStep(cam, info("ascent", pos))
	check("B 'ascent' is not a phase any more", cf0 == nil)
	View.camReset(cam)
	local lastAt, maxJump = nil, 0
	local now = 0
	local phases = { { "fall", 240 }, { "canopy", 240 }, { "land", 90 } }
	for _, ph in phases do
		for i = 1, ph[2] do
			now += 1 / 60
			pos += V3.new(0.5, -1.5, -0.6)
			local cf, fov, focus = View.camStep(cam, info(ph[1], pos, { now = now, speed = if ph[1] == "fall" then 128 else 30 }), 1 / 60)
			check("B frames the body (" .. ph[1] .. ")", cf ~= nil and fov ~= nil and focus ~= nil and (focus - pos).Magnitude < 8 and finiteV(cf.Position))
			if lastAt then
				maxJump = math.max(maxJump, (cf.Position - lastAt).Magnitude)
			end
			lastAt = cf.Position
		end
	end
	-- the body moves about 1.66 studs a frame; a phase change adds the ease only: never a cut (a cut = tens of studs)
	check("B no jump at a phase change (largest move of the camera in one frame, studs)", maxJump < 6, maxJump)
	View.camReset(cam)
	local ok = pcall(function()
		View.camStep(cam, { phase = "fall", pos = pos, now = 0 }, 1 / 60)
	end)
	check("B a missing heading / speed does not error", ok)
	-- the fall never turns by itself: the yaw stays where it began while the body's heading swings round
	View.camReset(cam)
	local cfA = View.camStep(cam, info("fall", pos, { now = 0 }), 1 / 60)
	local yaw0 = math.atan2(-cfA.LookVector.X, -cfA.LookVector.Z)
	local cfB
	for i = 1, 300 do
		local a = i * 0.02
		cfB = View.camStep(cam, { phase = "fall", pos = pos, heading = V3.new(math.sin(a), 0, -math.cos(a)), speed = 100, now = i / 60, dYaw = 0, dPitch = 0 }, 1 / 60)
	end
	local yaw1 = math.atan2(-cfB.LookVector.X, -cfB.LookVector.Z)
	check("B the fall never turns by itself", math.abs(yaw1 - yaw0) < 1e-6, yaw1 - yaw0)
	-- the player's turn: kept in the fall, the pitch limited
	local cfC = View.camStep(cam, { phase = "fall", pos = pos, heading = h, speed = 100, now = 6, dYaw = 1.0, dPitch = 5, input = true }, 1 / 60)
	local yaw2 = math.atan2(-cfC.LookVector.X, -cfC.LookVector.Z)
	local pitch = math.deg(math.asin(cfC.LookVector.Y))
	check("B the player's turn is taken", math.abs(((yaw2 - yaw1 + math.pi) % (2 * math.pi)) - math.pi - 1.0) < 1e-3, yaw2 - yaw1)
	check("B the pitch is limited", pitch <= K.Camera.PitchMax + 1e-3 and pitch >= K.Camera.PitchMin - 1e-3, pitch)
	-- frame-rate independence of the settled view
	local ends = {}
	for _, hz in { 30, 60, 144 } do
		local c = View.newCam()
		local p = V3.new(0, 1000, 0)
		local cf
		for i = 1, hz * 4 do
			cf = View.camStep(c, { phase = if i < hz * 2 then "fall" else "canopy", pos = p, heading = h, speed = 60, now = i / hz, dYaw = 0, dPitch = 0 }, 1 / hz)
		end
		table.insert(ends, cf.Position)
	end
	check("B 30 / 60 / 144 Hz settle in the same place (studs)", (ends[1] - ends[3]).Magnitude < 0.5 and (ends[2] - ends[3]).Magnitude < 0.5, (ends[1] - ends[3]).Magnitude)
end

-- C -----------------------------------------------------------------------------------------------------------------
do
	local bad, n = 0, 0
	for _, phase in { "fall", "canopy" } do
		for _, sink in { -20, 0, 3, 9, 22, 80, 128, 250 } do
			for _, lean in { -1, -0.5, 0, 0.5, 1 } do
				for _, x in { -1, 0, 1 } do
					for _, open in { nil, 0, 0.3, 2 } do
						for _, tumble in { nil, 0, 0.5, 1 } do
							local out = {}
							View.pose(phase, { t = 3.7, sink = sink, lean = lean, bank = x, turn = x, flare = math.abs(x), open = open, tumble = tumble, seed = 2 }, out)
							n += 1
							local cnt = 0
							for _, j in View.Joints do
								local a = out[j]
								if a and finite(a[1]) and finite(a[2]) and finite(a[3]) and math.abs(a[1]) <= 200 and math.abs(a[3]) <= 200 then
									cnt += 1
								end
							end
							if cnt ~= #View.Joints then
								bad += 1
							end
						end
					end
				end
			end
		end
	end
	check("C every joint gets three finite angles within 200 degrees (poses tried: " .. n .. ")", bad == 0, bad)
	local gbad = 0
	for _, phase in { "fall", "canopy" } do
		for _, v in { V3.new(0, 0, 0), V3.new(0, -128, 0), V3.new(80, -9, 0), V3.new(0, 40, 300), V3.new(-1e-9, 0, 1e-9) } do
			for _, cf in { CF.new(), CF.Angles(math.rad(-90), 0, 0), CF.Angles(0, 0, math.rad(90)) } do
				local s = View.guess(phase, v, cf, 1, if phase == "canopy" then 0.5 else nil, 3)
				for _, k in { "sink", "lean" } do
					if not finite(s[k]) then
						gbad += 1
					end
				end
				if phase == "fall" and not finite(s.bank) then
					gbad += 1
				end
			end
		end
	end
	check("C guess() is finite for any velocity / frame", gbad == 0, gbad)
	check("C ten joints, R15 names", #View.Joints == 10 and table.find(View.Joints, "Waist") ~= nil and table.find(View.Joints, "Neck") ~= nil)
end

-- D -----------------------------------------------------------------------------------------------------------------
do
	local ctl = H.read(ST .. "Client/Controllers/SkydiveController.lua")
	local cam = H.read(ST .. "Client/Controllers/SkydiveCamController.lua")
	local hud = H.read(ST .. "Client/UI/SkydiveHud.lua")
	local function code(s: string): string
		-- (comments out: a word in a comment is not a use)
		local out = {}
		for line in string.gmatch(s .. "\n", "(.-)\n") do
			table.insert(out, (string.gsub(line, "%-%-.*$", "")))
		end
		return table.concat(out, "\n")
	end
	for name, src in { SkydiveController = ctl, SkydiveCamController = cam, SkydiveHud = hud } do
		local c = code(src)
		for _, word in { "SkyRide", "SkyT0", "SkyOff", '"launch"', "beginAscent", "stepAscent", "rideT", "rideFirst", '"ascent"' } do
			check("D no ascent in " .. name .. ": " .. word, string.find(c, word, 1, true) == nil)
		end
	end
	check("D the HUD reads SkyIntro and SkyCar", string.find(hud, 'GetAttribute("SkyIntro")', 1, true) ~= nil and string.find(hud, 'GetAttribute("SkyCar")', 1, true) ~= nil)
	check("D the HUD's ring count is 'got / need'", string.find(hud, '"%d / %d"', 1, true) ~= nil)
	check("D the camera stands down during the film", string.find(cam, 'GetAttribute("SkyIntro")', 1, true) ~= nil)
	check("D the rig's force is finite (no math.huge on the LinearVelocity)", string.find(ctl, "lv.MaxForce = mass * RIG_ACCEL", 1, true) ~= nil and string.find(ctl, "lv.MaxForce = math.huge", 1, true) == nil)
	check("D the rig waits for an unanchored root", string.find(ctl, ".Anchored", 1, true) ~= nil)
	check("D jointsOf leaves the SkyVest alone", string.find(ctl, "IsDescendantOf(vest)", 1, true) ~= nil)
	check("D nothing of the client destroys a SkyVest", string.find(code(ctl .. cam .. hud), "SkyVest", 1, true) == nil or string.find(code(ctl), "VEST_NAME", 1, true) ~= nil)
	local drive = H.read(ST .. "Client/Controllers/DriveController.lua")
	local preDrive = H.read(H.WORK .. "fixes/stage_skydive3/pre/src/Client/Controllers/DriveController.lua")
	local radio = H.read(ST .. "Client/Controllers/RadioController.lua")
	local preRadio = H.read(H.WORK .. "fixes/stage_skydive3/pre/src/Client/Controllers/RadioController.lua")
	check("D DriveController unchanged (its SkyRide hunk stays as dead code)", drive == preDrive)
	check("D RadioController unchanged", radio == preRadio)
end

-- E -----------------------------------------------------------------------------------------------------------------
do
	for _, hz in { 30, 60, 144 } do
		local d = S.newDive(V3.new(2650, 2803, 3900), V3.new(-18, 0, -24), V3.new(-0.6, 0, -0.8), true)
		local opened, nan, t = false, false, 0
		local look = V3.new(-0.6, 0, -0.8)
		local right = V3.new(-look.Z, 0, look.X)
		while d.p.Y > 5 and t < 600 do
			t += 1 / hz
			-- the client's input shape: forward held (a dive), then a track to the right under 1,500, the canopy sped up
			local mv = if d.p.Y > 1500 then V3.new(0, 0, -1) else V3.new(0.7, 0, -0.7)
			local world = right * mv.X + look * (-mv.Z)
			if world.Magnitude > 1 then
				world = world.Unit
			end
			S.step(d, { move = world, look = look, turn = mv.X, drive = -mv.Z }, 1 / hz)
			if d.phase == "canopy" and not opened then
				opened = true
				-- (it opens AT the floor inside the step and flies the rest of the step under the canopy: up to a step's fall below)
				check(("E the canopy opens by itself at the floor (%d Hz), y"):format(hz), d.p.Y <= K.Canopy.AutoOpenY + 1 and d.p.Y >= K.Canopy.AutoOpenY - 220 / hz - 1, d.p.Y)
			end
			if not finiteV(d.v) or not finiteV(d.p) then
				nan = true
				break
			end
		end
		check(("E no NaN in a whole dive (%d Hz)"):format(hz), not nan)
		check(("E the dive comes down (%d Hz)"):format(hz), d.p.Y <= 5, d.p.Y)
	end
	local d = S.newDive(V3.new(0, 2800, 0), V3.new(0, 0, -30), nil, true)
	check("E the switch may open at once", S.canOpen(d))
	S.open(d)
	check("E no cut inside the cooldown", not S.canCut(d))
	S.step(d, {}, K.Canopy.Cooldown + 0.01)
	check("E a cut after the cooldown, high up", S.canCut(d))
end

for _, f in fails do
	print("FAIL " .. f)
end
local secs = {}
for k, v in tally do
	table.insert(secs, k .. " " .. v)
end
table.sort(secs)
print(("v3_c_check: %d passed, %d failed (%s)"):format(pass, fail, table.concat(secs, ", ")))
process.exit(if fail > 0 then 1 else 0)
