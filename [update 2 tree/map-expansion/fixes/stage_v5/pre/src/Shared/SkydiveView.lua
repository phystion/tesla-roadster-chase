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
-- THE SKY STAGE (SKYDIVE 4 2026-11-27, contract V4: [update 2 tree/map-expansion/contracts/V4_skydive_high_varied.md, report
-- reports/V4_C.md): the maths of what the diver's own client draws above the cloud deck (Controllers/SkydiveSkyController),
-- the HUD's next-ring marker (UI/SkydiveHud) and the client-drawn rings. Pure: Vector3 / CFrame in, numbers / tables out.
--   SkydiveView.sky() -> S                   SkydiveConfig.Sky with every field defaulted (the ones this builder added too)
--   SkydiveView.whiteness(y, S) -> 0 .. 1    the white-out through Sky.Band (1 at the deck, 0 at the band's ends)
--   SkydiveView.mist(d, radius, S) -> 0 .. 1 the white a cloud gives a camera d studs from its middle
--   SkydiveView.deckLayout(x, z, S) -> (key, { Vector3 }, tile)   the deck's tiles' centres round the camera (whole tiles)
--   SkydiveView.ringList(Skydive) -> { Row } every ring of Skydive.rings() in one shape (old shape or SKYDIVE 4's)
--   SkydiveView.ringCF(row, t, Skydive) -> CFrame              where a ring is at server time t (Skydive.ringCF when it exists)
--   SkydiveView.ringPlan(rows, refY, passed, cap, ahead) -> { Row }   the sky rings to draw now
--   SkydiveView.nextRing(rows, pos, passed) -> Row?             the ring the diver goes for next (the HUD's edge marker)
--   SkydiveView.skyPath(rows, apex, S) -> { { a, b } }          the lines kept clear of clouds (the course, the film's climb)
--   SkydiveView.airClouds(cam, S, rows, path, cap) -> (key, { Cloud })   the clouds round the camera (seeded cells)
--   SkydiveView.deckPuffs(cam, S, cap) -> (key, { Cloud })                the puffs lying on the deck round the camera
--   SkydiveView.edgeMark(x, y, depth, w, h, pad, bottomPad) -> (inside, x, y, rotDeg)   a marker at the screen's edge
--   SkydiveView.kindColor(kind) -> Color3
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

---------------------------------------------------------------------------------------------------------------------
-- THE SKY STAGE (SKYDIVE 4 2026-11-27, contract V4 section 6 "C")
---------------------------------------------------------------------------------------------------------------------
local KA: any = SkydiveConfig -- (blocks another builder is reshaping: every read with a default)

-- the defaults of every Sky field read on the client. The contract's (S writes them): DeckY, Band, Top, DeckSize,
-- DeckTile, Clouds, CloudReach. The rest are this builder's (reports/V4_C.md section 4 asks S to add them):
--   DeckGrid  tiles a side (odd): the camera is always over the middle tile, so the edge is at least (DeckGrid - 1) / 2
--             tiles away
--   DeckFar   the deck reaches at least DeckFar x (Top - DeckY) across: from the stage's top its edge lies a few degrees
--             under the horizon, in the Atmosphere's haze (each tile is a DeckTile part drawn bigger by a SpecialMesh)
--   CloudCell / CloudShare / CloudSize: the clouds in the air: one seeded cell per CloudCell cube, a cloud in a share of
--             them, CloudSize studs across; PuffShare / PuffCell / PuffReach / PuffSize: the puffs lying on the deck (the
--             share of Clouds they take, their cells, how far round the camera, their size); CloudClear: studs kept clear
--             of the course line and the film's climb past each cloud's own radius; RingClear: past a ring's reach
--   Mist      the white a cloud gives at its heart; Budget: parts at most in the sky stage (the rings drawn are cut to fit)
local SKY_DEFAULT = {
	DeckY = 3400, Band = { top = 3620, bottom = 3220 }, Top = 10400, DeckSize = 16000, DeckTile = 2000, Clouds = 36, CloudReach = 900,
	DeckGrid = 3, DeckFar = 30, DeckThick = 8,
	CloudCell = 380, CloudShare = 0.34, CloudSize = { 140, 420 }, CloudFloor = 260,
	PuffShare = 1 / 3, PuffCell = 650, PuffReach = 2600, PuffSize = { 320, 900 }, PuffChance = 0.5,
	CloudClear = 140, RingClear = 60, Mist = 0.85, Budget = 160, Seed = 20261127,
}
local skyCache: any = nil
function SkydiveView.sky(): any
	if skyCache then
		return skyCache
	end
	local src = (type(KA.Sky) == "table" and KA.Sky) or {}
	local S: any = {}
	for k, v in SKY_DEFAULT do
		local got = src[k]
		S[k] = if got ~= nil and type(got) == type(v) then got else v
	end
	local band = if type(src.Band) == "table" then src.Band else SKY_DEFAULT.Band
	S.Band = { top = tonumber(band.top) or S.DeckY + 220, bottom = tonumber(band.bottom) or S.DeckY - 180 }
	S.DeckGrid = math.max(1, math.floor(S.DeckGrid / 2) * 2 + 1) -- (odd)
	S.DeckTile = math.clamp(S.DeckTile, 64, 2048) -- (a part's largest side)
	-- the deck's whole width: never less than DeckFar x the stage's height (S's DeckSize alone may be too small for the top)
	S.DeckWide = math.max(S.DeckSize, S.DeckFar * math.max(0, S.Top - S.DeckY))
	S.TileWide = S.DeckWide / S.DeckGrid -- one tile as drawn (the step the deck follows the camera by)
	S.PuffCap = math.floor(S.Clouds * S.PuffShare + 0.5)
	S.AirCap = math.max(0, S.Clouds - S.PuffCap)
	skyCache = S
	return S
end
-- (the checks re-read a changed config)
function SkydiveView._resetSky()
	skyCache = nil
end

-- the white-out: 0 outside the band, 1 at the deck, eased both ways (the same going up through it in the film)
function SkydiveView.whiteness(y: number, S: any): number
	local top, bot, deck = S.Band.top, S.Band.bottom, S.DeckY
	if y >= top or y <= bot then
		return 0
	end
	if y >= deck then
		return smooth((top - y) / math.max(1, (top - deck) * 0.85))
	end
	return smooth((y - bot) / math.max(1, (deck - bot) * 0.85))
end

-- a cloud's white on a camera d studs from its middle (radius = half its width): none outside it, Mist at its heart
function SkydiveView.mist(d: number, radius: number, S: any): number
	return S.Mist * smooth((radius * 0.95 - d) / math.max(1, radius * 0.55))
end

-- the cells the camera is in (integers: what a caller compares each frame before it reads a list again)
function SkydiveView.deckCell(x: number, z: number, S: any): (number, number)
	local T = S.TileWide
	return math.floor(x / T + 0.5), math.floor(z / T + 0.5)
end
function SkydiveView.airCell(p: Vector3, S: any): (number, number, number)
	local c = S.CloudCell
	return math.floor(p.X / c), math.floor(p.Y / c), math.floor(p.Z / c)
end
function SkydiveView.puffCell(p: Vector3, S: any): (number, number)
	local c = S.PuffCell
	return math.floor(p.X / c), math.floor(p.Z / c)
end

-- the deck's tiles round the camera: DeckGrid x DeckGrid tiles TileWide across, the camera always over the middle one
-- (whole-tile steps: the key changes only when it crosses into the next tile)
function SkydiveView.deckLayout(x: number, z: number, S: any): (string, { Vector3 }, number)
	local T = S.TileWide
	local ci, ck = math.floor(x / T + 0.5), math.floor(z / T + 0.5)
	local half = (S.DeckGrid - 1) / 2
	local out = {}
	for a = -half, half do
		for b = -half, half do
			table.insert(out, V3((ci + a) * T, S.DeckY - S.DeckThick / 2, (ck + b) * T))
		end
	end
	return ci .. "," .. ck, out, T
end

-- THE RINGS ----------------------------------------------------------------------------------------------------------
-- one shape for both Skydive.rings() shapes: SKYDIVE 3's { pos, cf, radius, stack } (all in the map: "ground") and
-- SKYDIVE 4's { index, cf, r, kind, stage, section, branch, move }
export type Row = {
	index: number, cf: CFrame, pos: Vector3, r: number, reach: number, kind: string?, stage: string, section: string?,
	branch: string?, move: any?, raw: any,
}
local rowsFrom: any, rowsCache: { Row }? = nil, nil
function SkydiveView.ringList(Skydive: any): { Row }
	local ok, list = pcall(function()
		return Skydive.rings()
	end)
	if not ok or type(list) ~= "table" then
		return {}
	end
	if rowsFrom == list and rowsCache then
		return rowsCache
	end
	local out: { Row } = {}
	local slack = (type(KA.Rings) == "table" and tonumber(KA.Rings.Slack)) or 2
	for i, ring in list do
		local cf: CFrame = if typeof(ring.cf) == "CFrame" then ring.cf elseif typeof(ring.pos) == "Vector3" then CFrame.new(ring.pos) else CFrame.new()
		local r = tonumber(ring.r) or tonumber(ring.radius) or 32
		local okR, reach = pcall(Skydive.ringReach, ring)
		-- (the stage is S's word; a SKYDIVE 4 row without one (it has a kind or a section) is "sky" over the deck; SKYDIVE 3's
		-- old rows are all the map's)
		local stage = if ring.stage == "sky" or ring.stage == "ground" then ring.stage
			elseif ring.kind ~= nil or ring.section ~= nil then (if cf.Position.Y > SkydiveView.sky().DeckY then "sky" else "ground")
			else "ground"
		table.insert(out, {
			index = tonumber(ring.index) or i, cf = cf, pos = cf.Position, r = r,
			reach = if okR and type(reach) == "number" then reach else r + slack,
			kind = if type(ring.kind) == "string" then ring.kind else nil, stage = stage,
			section = ring.section, branch = ring.branch, move = if type(ring.move) == "table" then ring.move else nil, raw = ring,
		})
	end
	rowsFrom, rowsCache = list, out
	return out
end

-- where a ring is at server time t: S's Skydive.ringCF (the server judges by it) when it exists; the same idea here
-- otherwise (a slide along move.axis, or a circle about the rest place: amp, period, phase)
local warnedMove = false
function SkydiveView.ringCF(row: Row, t: number, Skydive: any): CFrame
	local m = row.move
	if not m then
		return row.cf
	end
	local f = Skydive and Skydive.ringCF
	if type(f) == "function" then
		local ok, cf = pcall(f, row.raw, t)
		if ok and typeof(cf) == "CFrame" then
			return cf
		end
	end
	if not warnedMove then
		warnedMove = true
		warn("[SkydiveView] Skydive.ringCF is missing or failed: a moving ring is placed by the client's own guess")
	end
	local axis: Vector3 = if typeof(m.axis) == "Vector3" and m.axis.Magnitude > 1e-4 then m.axis.Unit else V3(1, 0, 0)
	local amp = tonumber(m.amp) or 0
	local period = math.max(0.1, tonumber(m.period) or 5)
	local a = 2 * math.pi * t / period + (tonumber(m.phase) or 0)
	local off: Vector3
	if m.circle then
		local other = V3(0, 1, 0):Cross(axis)
		if other.Magnitude < 1e-3 then
			other = V3(1, 0, 0)
		end
		off = axis * (amp * math.cos(a)) + other.Unit * (amp * math.sin(a))
	else
		off = axis * (amp * math.sin(a))
	end
	return row.cf + off
end

-- the sky rings to draw now: not passed, from refY down to `ahead` under it (one still above by less than its radius +
-- 40 is kept: the diver is going through it), nearest under first, at most `cap`
function SkydiveView.ringPlan(rows: { Row }, refY: number, passed: { [number]: boolean }?, cap: number, ahead: number): { Row }
	local cand = {}
	for _, row in rows do
		if row.stage == "sky" and not (passed and passed[row.index]) then
			local y = row.pos.Y
			if y - refY <= row.r + 40 and refY - y <= ahead then
				table.insert(cand, row)
			end
		end
	end
	table.sort(cand, function(a, b)
		if a.pos.Y ~= b.pos.Y then
			return a.pos.Y > b.pos.Y
		end
		return a.index < b.index
	end)
	while #cand > cap do
		table.remove(cand)
	end
	return cand
end

-- the ring the diver goes for next: of the rings not passed and not above them (by more than half its radius), the one
-- with the least height to go plus a third of the way across (in a fork: the nearer line's)
function SkydiveView.nextRing(rows: { Row }, pos: Vector3, passed: { [number]: boolean }?): Row?
	local best, bestScore = nil, math.huge
	for _, row in rows do
		if not (passed and passed[row.index]) then
			local dy = pos.Y - row.pos.Y
			if dy >= -(row.r * 0.5 + 8) then
				local fx, fz = row.pos.X - pos.X, row.pos.Z - pos.Z
				local score = math.max(dy, 0) + 0.35 * math.sqrt(fx * fx + fz * fz)
				if score < bestScore then
					best, bestScore = row, score
				end
			end
		end
	end
	return best
end

-- THE CLOUDS ---------------------------------------------------------------------------------------------------------
-- a seeded cell's numbers (xorshift32 from the cell's three integers): the same cell always gives the same cloud
local function hash3(i: number, j: number, k: number, seed: number): number
	local x = bit32.bxor((i * 73856093) % 4294967296, (j * 19349663) % 4294967296, (k * 83492791) % 4294967296, seed % 4294967296)
	for _ = 1, 3 do
		x = bit32.bxor(x, bit32.lshift(x, 13))
		x = bit32.bxor(x, bit32.rshift(x, 17))
		x = bit32.bxor(x, bit32.lshift(x, 5))
	end
	return if x == 0 then 0x9E3779B9 else x
end
local function rnd(x: number): (number, number)
	x = bit32.bxor(x, bit32.lshift(x, 13))
	x = bit32.bxor(x, bit32.rshift(x, 17))
	x = bit32.bxor(x, bit32.lshift(x, 5))
	return x, x / 4294967296
end
SkydiveView._hash3 = hash3

local function segDist(p: Vector3, a: Vector3, b: Vector3): number
	local ab = b - a
	local L2 = ab:Dot(ab)
	local u = if L2 > 1e-9 then math.clamp((p - a):Dot(ab) / L2, 0, 1) else 0
	return (p - (a + ab * u)).Magnitude
end
SkydiveView.segDist = segDist

-- the lines a diver (and the film's car) flies, kept clear of clouds: the apex to the first sky ring; each sky ring to the
-- next one it leads to (a fork's shared ring to the first of BOTH lines; a line's ring to the next of its own line or a
-- shared one); the last ones straight down through the deck; the film's two climbs (the bouncer and the islet's pad to the
-- apex). A moving ring's line carries its amplitude as extra room (`pad`).
function SkydiveView.skyPath(rows: { Row }, apex: Vector3, S: any): { any }
	local sky = {}
	for _, row in rows do
		if row.stage == "sky" then
			table.insert(sky, row)
		end
	end
	table.sort(sky, function(a, b)
		return a.index < b.index
	end)
	local segs = {}
	local function pad(row: Row): number
		return if row.move then (tonumber(row.move.amp) or 0) else 0
	end
	local function add(a: Vector3, b: Vector3, extra: number)
		table.insert(segs, { a = a, b = b, pad = extra })
	end
	if sky[1] then
		add(apex, sky[1].pos, pad(sky[1]))
	end
	local compat = function(from: Row, to: Row): boolean
		return from.branch == nil or to.branch == nil or from.branch == to.branch
	end
	for i, row in sky do
		local led = false
		local firstBranch: string? = nil
		for j = i + 1, #sky do
			local nxt = sky[j]
			if compat(row, nxt) then
				if not led then
					add(row.pos, nxt.pos, math.max(pad(row), pad(nxt)))
					led = true
					firstBranch = nxt.branch
					if row.branch ~= nil or nxt.branch == nil then
						break
					end
				elseif nxt.branch ~= nil and nxt.branch ~= firstBranch then
					-- (the fork: the other line's first ring)
					add(row.pos, nxt.pos, math.max(pad(row), pad(nxt)))
					break
				end
			end
		end
		if not led then
			add(row.pos, V3(row.pos.X, S.DeckY - 200, row.pos.Z), pad(row))
		end
	end
	if #sky == 0 then
		add(apex, V3(apex.X, S.DeckY - 200, apex.Z), 0)
	end
	-- the film's climbs (SkydiveIntro: from the bouncer's mat, or the islet's pad, to the apex)
	local I = type(KA.Intro) == "table" and KA.Intro or {}
	local mat = (type(I.Bouncer) == "table" and typeof(I.Bouncer.Mat) == "Vector3" and I.Bouncer.Mat) or V3(2000, 422, 5365)
	add(mat, apex, 0)
	local pads = type(KA.Launch) == "table" and KA.Launch.Pads
	if type(pads) == "table" and pads[2] and typeof(pads[2].pos) == "Vector3" then
		add(pads[2].pos, apex, 0)
	end
	return segs
end

export type Cloud = { key: string, pos: Vector3, size: number, yaw: number, radius: number }

local function clearOf(p: Vector3, radius: number, S: any, rows: { Row }, path: { any }): boolean
	for _, s in path do
		if segDist(p, s.a, s.b) < radius + S.CloudClear + s.pad then
			return false
		end
	end
	for _, row in rows do
		if row.stage == "sky" then
			local amp = if row.move then (tonumber(row.move.amp) or 0) else 0
			if (p - row.pos).Magnitude < radius + row.reach + amp + S.RingClear then
				return false
			end
		end
	end
	return true
end

-- the clouds in the air round the camera: one seeded cell per CloudCell cube within CloudReach across and 0.7 of it up
-- and down; only in the sky stage (CloudFloor over the deck up to Top); never near the course or a ring; the nearest
-- `cap`. The key changes only when the camera crosses into the next cell (then the caller re-reads the list).
function SkydiveView.airClouds(cam: Vector3, S: any, rows: { Row }, path: { any }, cap: number): (string, { Cloud })
	local c = S.CloudCell
	local ci, cj, ck = math.floor(cam.X / c), math.floor(cam.Y / c), math.floor(cam.Z / c)
	local key = ci .. "," .. cj .. "," .. ck
	local n = math.ceil(S.CloudReach / c)
	local nv = math.ceil(S.CloudReach * 0.7 / c)
	local lo, hi = S.DeckY + S.CloudFloor, S.Top
	local out = {}
	for i = ci - n, ci + n do
		for j = cj - nv, cj + nv do
			for k = ck - n, ck + n do
				local x, u = rnd(hash3(i, j, k, S.Seed))
				if u < S.CloudShare then
					local u1, u2, u3, u4, u5
					x, u1 = rnd(x)
					x, u2 = rnd(x)
					x, u3 = rnd(x)
					x, u4 = rnd(x)
					x, u5 = rnd(x)
					local size = S.CloudSize[1] + (S.CloudSize[2] - S.CloudSize[1]) * u4 * u4
					local p = V3((i + 0.15 + 0.7 * u1) * c, (j + 0.15 + 0.7 * u2) * c, (k + 0.15 + 0.7 * u3) * c)
					local radius = size * 0.5
					if p.Y - radius * 0.4 >= lo and p.Y <= hi and clearOf(p, radius, S, rows, path) then
						table.insert(out, { key = i .. "," .. j .. "," .. k, pos = p, size = size, yaw = u5 * 2 * math.pi, radius = radius })
					end
				end
			end
		end
	end
	-- (the camera's own cell's middle: the order does not change inside a cell)
	local mid = V3((ci + 0.5) * c, (cj + 0.5) * c, (ck + 0.5) * c)
	table.sort(out, function(a, b)
		return (a.pos - mid).Magnitude < (b.pos - mid).Magnitude
	end)
	while #out > cap do
		table.remove(out)
	end
	return key, out
end

-- the puffs lying on the deck round the camera (its top lumps: the cloud sea's surface, what tells the diver how near it
-- is): one seeded cell per PuffCell square within PuffReach, mostly sunk in the deck, the nearest `cap`
function SkydiveView.deckPuffs(cam: Vector3, S: any, cap: number): (string, { Cloud })
	local c = S.PuffCell
	local ci, ck = math.floor(cam.X / c), math.floor(cam.Z / c)
	local key = ci .. "," .. ck
	local n = math.ceil(S.PuffReach / c)
	local out = {}
	for i = ci - n, ci + n do
		for k = ck - n, ck + n do
			local x, u = rnd(hash3(i, -7, k, S.Seed + 1))
			if u < S.PuffChance then
				local u1, u2, u3, u4
				x, u1 = rnd(x)
				x, u2 = rnd(x)
				x, u3 = rnd(x)
				x, u4 = rnd(x)
				local size = S.PuffSize[1] + (S.PuffSize[2] - S.PuffSize[1]) * u3
				local p = V3((i + 0.1 + 0.8 * u1) * c, S.DeckY - size * 0.06, (k + 0.1 + 0.8 * u2) * c)
				table.insert(out, { key = "p" .. i .. "," .. k, pos = p, size = size, yaw = u4 * 2 * math.pi, radius = size * 0.5 })
			end
		end
	end
	local mid = V3((ci + 0.5) * c, 0, (ck + 0.5) * c)
	table.sort(out, function(a, b)
		local da, db = a.pos - mid, b.pos - mid
		return da.X * da.X + da.Z * da.Z < db.X * db.X + db.Z * db.Z
	end)
	while #out > cap do
		table.remove(out)
	end
	return key, out
end

-- THE HUD'S EDGE MARKER ----------------------------------------------------------------------------------------------
-- a viewport point (x, y; depth = its distance in front of the camera, < 0 behind) on a w x h screen: inside = on screen
-- (pad from each side, bottomPad more at the bottom); else the point on the inset edge toward it (behind the camera: the
-- way mirrored) and the angle a marker pointing at it turns (0 = up, clockwise)
function SkydiveView.edgeMark(x: number, y: number, depth: number, w: number, h: number, pad: number, bottomPad: number): (boolean, number, number, number)
	if depth > 0 and x > pad and x < w - pad and y > pad and y < h - pad - bottomPad then
		return true, x, y, 0
	end
	-- (from the middle of the inset rectangle [pad, w - pad] x [pad, h - pad - bottomPad] out to its edge)
	local cx, cy = w / 2, (h - bottomPad) / 2
	local dx, dy = x - cx, y - cy
	if depth <= 0 then
		dx, dy = -dx, -dy
	end
	if math.abs(dx) < 1e-3 and math.abs(dy) < 1e-3 then
		dy = 1
	end
	local hx = math.max(1, cx - pad)
	local hy = math.max(1, cy - pad)
	local k = math.min(hx / math.max(math.abs(dx), 1e-3), hy / math.max(math.abs(dy), 1e-3))
	return false, cx + dx * k, cy + dy * k, math.deg(math.atan2(dx, -dy))
end

-- one colour a ring kind (S's Rings.Kinds[kind].color; these when it has none: clearly different, none of them Neon-only)
local KIND_COLOR = {
	big = Color3.fromRGB(70, 190, 255), slalom = Color3.fromRGB(255, 146, 40), chain = Color3.fromRGB(255, 222, 60),
	gap = Color3.fromRGB(176, 108, 255), gate = Color3.fromRGB(64, 222, 132), easy = Color3.fromRGB(140, 236, 255),
	hard = Color3.fromRGB(255, 64, 86), mover = Color3.fromRGB(255, 104, 200), breakout = Color3.fromRGB(245, 245, 250),
	canopy = Color3.fromRGB(255, 196, 40),
}
function SkydiveView.kindColor(kind: string?): Color3
	local K2 = type(KA.Rings) == "table" and KA.Rings.Kinds
	local row = type(K2) == "table" and kind and K2[kind]
	if type(row) == "table" and typeof(row.color) == "Color3" then
		return row.color
	end
	return (kind and KIND_COLOR[kind]) or Color3.fromRGB(95, 227, 255)
end

return SkydiveView
