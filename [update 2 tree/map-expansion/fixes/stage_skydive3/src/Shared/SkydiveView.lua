--!strict
-- SkydiveView (SKYDIVE 2 2026-11-23, contract V2 items 10 and 11: [update 2 tree/map-expansion/contracts/V2_skydive_overhaul.md):
-- what a skydive LOOKS like, as pure functions over Shared/SkydiveConfig: the skydive camera's place each frame and the
-- body's joint angles. No Instances, no clock of its own: Controllers/SkydiveCamController and Controllers/SkydiveController
-- feed it and write the results; tools/v2_skydive_sim.luau runs it on fakes (the camera's phases and exits).
--
-- THE CAMERA: one orbit camera round a subject (the body: SKYDIVE 3 2026-11-26 took the car's ascent out). Its yaw is a base
-- (Follow phases: the subject's heading; the fall: where it was when the fall began) plus the player's own turn; its pitch
-- the phase's resting look plus the player's. It only ever keeps the subject framed: nothing here knows where a ring or
-- the islet is.
--   SkydiveView.newCam() -> cam
--   SkydiveView.camStep(cam, info, dt) -> (cf: CFrame, fov: number, focus: Vector3)?   nil = not ours (info.phase == nil
--     or not one of the three below)
--     info = { phase = "fall" | "canopy" | "land", pos = the subject, heading = its flat way, speed = studs/s,
--              dYaw, dPitch = the player's turn this frame (radians), input = the player is turning now, now = s }
--   SkydiveView.camReset(cam)        (the camera is the game's again: the next camStep starts fresh)
-- THE BODY: SkydiveView.pose(phase, s, out) fills out[joint] = { x, y, z } (degrees about the joint's own axes; R15 names;
-- written to Motor6D / AnimationConstraint .Transform by the controller). s = { t = s (any clock), sink = studs/s down,
-- lean = -1 .. 1 (fall: flare .. dive; canopy: brake .. speed), bank = -1 .. 1 (fall: the track's side), turn = -1 .. 1
-- (canopy), open = s since the canopy opened, flare = 0 .. 1, tumble = 0 .. 1 (how far through the tumble out of the car;
-- nil = none), seed = a number per diver }.
local SkydiveConfig = require(script.Parent:WaitForChild("SkydiveConfig"))

local SkydiveView = {}
local K = SkydiveConfig
local V3 = Vector3.new

local function smooth(u: number): number
	local x = math.clamp(u, 0, 1)
	return x * x * (3 - 2 * x)
end
SkydiveView.smooth = smooth

-- the yaw (radians) of CFrame.Angles(0, yaw, 0) whose LookVector is the flat unit h
local function yawOf(h: Vector3): number
	return math.atan2(-h.X, -h.Z)
end
SkydiveView.yawOf = yawOf

local function wrap(a: number): number
	return (a + math.pi) % (2 * math.pi) - math.pi
end

-- (SKYDIVE 3 2026-11-26, contract V3: no "ascent" any more: the car never flies, the climb is a film)
local PHASE = { fall = "Fall", canopy = "Canopy", land = "Land" }

export type Cam = {
	phase: string?, yawBase: number, yawTurn: number, pitchTurn: number, dist: number, pitch: number, fov: number, up: number,
	offset: Vector3, last: Vector3?, lastInput: number, t: number,
}

function SkydiveView.newCam(): Cam
	return { phase = nil, yawBase = 0, yawTurn = 0, pitchTurn = 0, dist = 20, pitch = 0, fov = 70, up = 2, offset = Vector3.zero, last = nil, lastInput = -math.huge, t = 0 }
end

function SkydiveView.camReset(cam: Cam)
	cam.phase = nil
	cam.last = nil
	cam.offset = Vector3.zero
	cam.yawTurn, cam.pitchTurn = 0, 0
end

function SkydiveView.camStep(cam: Cam, info: any, dt: number): (CFrame?, number?, Vector3?)
	local name = info.phase and PHASE[info.phase]
	if not name then
		SkydiveView.camReset(cam)
		return nil, nil, nil
	end
	local C = K.Camera
	local P = C[name]
	local h: Vector3 = if typeof(info.heading) == "Vector3" and (info.heading :: Vector3).Magnitude > 1e-4 then info.heading else V3(0, 0, -1)
	local headYaw = yawOf(h)
	if cam.phase == nil then
		-- taking over: at the phase's own numbers, behind the subject
		cam.dist, cam.pitch, cam.fov, cam.up = P.Dist, math.rad(P.Pitch), P.Fov, P.Up
		cam.yawBase, cam.yawTurn, cam.pitchTurn = headYaw, 0, 0
		cam.offset = Vector3.zero
	elseif cam.phase ~= info.phase then
		-- a new phase: the view stays exactly where it is this frame (the yaw's total is kept, the subject's jump from the
		-- car to the body is taken up by an offset that dies away), then eases to the new numbers: no cut
		local total = cam.yawBase + cam.yawTurn
		cam.yawBase = if P.Follow then headYaw else total
		cam.yawTurn = wrap(total - cam.yawBase)
		if cam.last then
			cam.offset = (cam.last :: Vector3) - info.pos
		end
	end
	cam.phase = info.phase
	cam.t += dt
	-- the player's turn
	if info.dYaw or info.dPitch then
		cam.yawTurn = wrap(cam.yawTurn + (info.dYaw or 0))
		cam.pitchTurn += (info.dPitch or 0)
	end
	if info.input then
		cam.lastInput = info.now
	end
	if P.Follow then
		cam.yawBase = headYaw
		if info.now - cam.lastInput > C.Return then
			local k = math.exp(-C.ReturnRate * dt)
			cam.yawTurn *= k
			cam.pitchTurn *= k
		end
	end
	-- ease to the phase's numbers
	local k = 1 - math.exp(-dt * 3 / C.Blend)
	cam.dist += (P.Dist - cam.dist) * k
	cam.pitch += (math.rad(P.Pitch) - cam.pitch) * k
	cam.up += (P.Up - cam.up) * k
	cam.offset *= math.exp(-dt * 3 / C.Blend)
	local top = K.Fall.Down * K.Fall.DiveMul
	local share = math.clamp((tonumber(info.speed) or 0) / top, 0, 1)
	local fovWant = P.Fov + (if info.phase == "fall" then C.FovSpeed * share else 0)
	cam.fov += (fovWant - cam.fov) * k
	local pitch = math.clamp(cam.pitch + cam.pitchTurn, math.rad(C.PitchMin), math.rad(C.PitchMax))
	cam.pitchTurn = pitch - cam.pitch -- (the turn never winds up past a limit)
	local rot = CFrame.Angles(0, cam.yawBase + cam.yawTurn, 0) * CFrame.Angles(pitch, 0, 0)
	local sub = info.pos + cam.offset
	cam.last = sub
	local focus = sub + V3(0, cam.up, 0)
	local at = focus - rot.LookVector * cam.dist
	-- wind shake near the top speed (the fall only): a few tenths of a stud, two sines out of step
	if info.phase == "fall" then
		local amp = C.Shake * math.clamp((share - C.ShakeFrom) / (1 - C.ShakeFrom), 0, 1)
		if amp > 0 then
			local w = cam.t * C.ShakeHz * 2 * math.pi
			at += rot.RightVector * (math.sin(w) * amp) + rot.UpVector * (math.sin(w * 1.37 + 1.1) * amp)
		end
	end
	return CFrame.new(at) * rot, cam.fov, focus
end

---------------------------------------------------------------------------------------------------------------------
-- THE BODY
---------------------------------------------------------------------------------------------------------------------
SkydiveView.Joints = { "LeftShoulder", "RightShoulder", "LeftElbow", "RightElbow", "LeftHip", "RightHip", "LeftKnee", "RightKnee", "Neck", "Waist" }

local function put(out: any, name: string, x: number, y: number, z: number)
	local a = out[name]
	if not a then
		a = { 0, 0, 0 }
		out[name] = a
	end
	a[1], a[2], a[3] = x, y, z
end

function SkydiveView.pose(phase: string, s: any, out: any): any
	local t = s.t or 0
	local seed = s.seed or 0
	local lean = math.clamp(s.lean or 0, -1, 1)
	if phase == "canopy" then
		-- a hanging seat: arms up on the toggles, legs forward; the toggle on the turn's side pulled down; both down on the
		-- brake; legs up for the flare; a swing as it opens
		local turn = math.clamp(s.turn or 0, -1, 1)
		local brake = math.max(0, -lean)
		local speed = math.max(0, lean)
		local fl = math.clamp(s.flare or 0, 0, 1)
		local snap = if s.open and s.open < 1.2 then math.exp(-4 * s.open) else 0
		local sway = math.sin(t * 1.3 + seed) * 3
		local armL = 150 + 15 * speed - 70 * brake - 55 * math.max(0, -turn)
		local armR = 150 + 15 * speed - 70 * brake - 55 * math.max(0, turn)
		put(out, "LeftShoulder", 0, 0, -armL)
		put(out, "RightShoulder", 0, 0, armR)
		put(out, "LeftElbow", 20 + 35 * brake, 0, 0)
		put(out, "RightElbow", 20 + 35 * brake, 0, 0)
		local hip = 28 + 45 * fl + 35 * snap - 10 * speed
		put(out, "LeftHip", hip, 0, -4 + sway)
		put(out, "RightHip", hip, 0, 4 + sway)
		local knee = -38 + 30 * fl - 22 * speed + 20 * snap
		put(out, "LeftKnee", knee, 0, 0)
		put(out, "RightKnee", knee, 0, 0)
		put(out, "Neck", -15 * snap + 8 * fl, 0, 0)
		put(out, "Waist", 6 * fl, 0, 6 * turn)
		return out
	end
	-- free fall: an arch, limbs fluttering with the speed; arms back and head down in a dive; spread in a flare; one side
	-- dropped into a track; a tuck while tumbling out of the car
	local bank = math.clamp(s.bank or 0, -1, 1)
	local dive, flare = math.max(0, lean), math.max(0, -lean)
	local wind = math.clamp((s.sink or 0) / (K.Fall.Down * K.Fall.DiveMul), 0.25, 1.2)
	local f1 = math.sin(t * 9.1 + seed) * 4 * wind
	local f2 = math.sin(t * 11.3 + seed * 1.7 + 1) * 6 * wind
	local f3 = math.sin(t * 13.7 + seed * 2.3 + 2) * 5 * wind
	local tuck = if s.tumble ~= nil then 1 - smooth(s.tumble) else 0
	local arm = 105 - 70 * dive + 15 * flare
	put(out, "LeftShoulder", 20 * dive, 0, -(arm + f1 - 25 * math.max(0, -bank)) * (1 - 0.6 * tuck))
	put(out, "RightShoulder", 20 * dive, 0, (arm - f1 - 25 * math.max(0, bank)) * (1 - 0.6 * tuck))
	put(out, "LeftElbow", 25 - 15 * dive + f3 + 45 * tuck, 0, 0)
	put(out, "RightElbow", 25 - 15 * dive - f3 + 45 * tuck, 0, 0)
	local hipZ = 22 - 14 * dive + 18 * flare
	put(out, "LeftHip", 60 * tuck, 0, -hipZ)
	put(out, "RightHip", 60 * tuck, 0, hipZ)
	local knee = -45 + 35 * dive - 15 * flare - 50 * tuck
	put(out, "LeftKnee", knee + f2, 0, 0)
	put(out, "RightKnee", knee - f2, 0, 0)
	put(out, "Neck", 35 - 25 * dive + 5 * flare, 0, 0)
	put(out, "Waist", 12 + 10 * flare - 6 * dive, 0, 8 * bank)
	return out
end

-- What another client can tell of a diver from its replicated body (its phase attribute, its root's velocity and frame):
-- the `s` of SkydiveView.pose. (The diver's own client has the dive itself: exact.)
function SkydiveView.guess(phase: string, vel: Vector3, cf: CFrame, t: number, openAge: number?, seed: number?): any
	local sink = -vel.Y
	local F, C = K.Fall, K.Canopy
	local s: any = { t = t, sink = sink, seed = seed or 0, open = openAge }
	if phase == "canopy" then
		s.lean = if sink > C.Down then math.clamp((sink - C.Down) / (C.SpeedDown - C.Down), 0, 1) else math.clamp((sink - C.Down) / (C.Down - C.FlareDown), -1, 0)
		s.turn = 0
		s.flare = if sink < C.BrakeDown - 1 then math.clamp((C.BrakeDown - sink) / (C.BrakeDown - C.FlareDown), 0, 1) else 0
	else
		s.lean = if sink > F.Down then math.clamp((sink / F.Down - 1) / (F.DiveMul - 1), 0, 1) else math.clamp((sink / F.Down - 1) / (1 - F.FlareMul), -1, 0)
		-- (a belly-down body's "right" over the ground: its frame's right vector, flattened)
		local r = cf.RightVector
		local flatR = V3(r.X, 0, r.Z)
		s.bank = if flatR.Magnitude > 0.2 then math.clamp(V3(vel.X, 0, vel.Z):Dot(flatR.Unit) / F.Track, -1, 1) else 0
	end
	return s
end

return SkydiveView
