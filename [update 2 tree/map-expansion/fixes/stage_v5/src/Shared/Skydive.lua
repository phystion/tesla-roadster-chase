--!strict
-- Skydive (SKYDIVE 2026-11-22, contract V; REWORKED: SKYDIVE 2 2026-11-23, contract V2): the rules of CLOUD NINE's skydive as
-- pure functions over Shared/SkydiveConfig. Nothing happens on require. The server (Services/SkydiveService) judges with
-- these, the client (Controllers/SkydiveController) flies with the same step, the map builder (81_skydive_launch.lua) stands
-- the pads and the rings from them, and tools/v2_skydive_sim.luau runs them on a fake world.
--
-- THE STEP (frame-rate independent): within one step the controls are held, every velocity part eases toward its target
-- exactly (v = target + (v0 - target) e^(-dt / tau)) and the position moves by the exact integral of that, so 30, 60 and 120
-- steps a second give the same path (checks: within a stud).
--
-- SKYDIVE 2 (what is new here): Skydive.ascent (the launch's timetable), the free fall's dive / flare / track, the canopy's
-- speed-up / brake / flare, the switch (open, cut away, their cooldown and floor), the ring boost, the wider judge.
-- SKYDIVE 3 2026-11-26 (contract V3): Skydive.courseDir / Skydive.diveStart (the dive starts at the apex with no car);
-- Skydive.ascent / rideOk stay for reference, nothing calls them. The rings come from SkydiveConfig.Course.
-- SKYDIVE 4 2026-11-27 (contract V4: [update 2 tree/map-expansion/contracts/V4_skydive_high_varied.md section 3; report
-- reports/V4_S.md): THE RING is { index, cf (its frame at rest: LookVector = the way through), r (its radius), kind, stage
-- ("sky" over Sky.DeckY | "ground"), section ("A" .. "I"), branch ("easy" | "hard" in the fork), move? } (+ SKYDIVE 3's pos /
-- radius / stack, kept for old callers: MissionService reads pos). Skydive.ringCF(ring, t) = where it is at server time t
-- (a moving ring slides or circles in its own plane); Skydive.ringReach(ring) = its radius + Rings.Slack; Skydive.crossed(a,
-- b, got, t, t0?) judges a mover where it WAS at the crossing's moment (Rings.MoveLag before it allowed: latency);
-- Skydive.canOpen is false above Canopy.OpenMaxY; Skydive.boost(d, ring?) gives the ring's KIND's push (Rings.Kinds; with no
-- ring given, the ring the body has just crossed: Skydive.passedRing).
-- V5 2026-11-28 (GLIDERS; design reports/V5_design.md D10): the glider opens and closes AT ANY HEIGHT (canOpen / canCut: the
-- Cooldown only); THE AUTO-OPEN is at the dive's floor (d.floor, set by the client from a ray; nil = Canopy.AutoOpenY) and
-- only while d.noAuto is false; Skydive.markSwitch(d) (every hand switch) sets noAuto when the body is at or under the floor.
local SkydiveConfig = require(script.Parent:WaitForChild("SkydiveConfig"))

local Skydive = {}
Skydive.Config = SkydiveConfig

local V3 = Vector3.new
local ZERO = Vector3.zero
local K = SkydiveConfig

-- the flat unit vector of v (nil when it has no flat length)
function Skydive.flat(v: Vector3): Vector3?
	local f = V3(v.X, 0, v.Z)
	if f.Magnitude < 1e-4 then
		return nil
	end
	return f.Unit
end

function Skydive.inBox(p: Vector3, box: any): boolean
	local a, b = box.min, box.max
	return p.X >= a.X and p.X <= b.X and p.Y >= a.Y and p.Y <= b.Y and p.Z >= a.Z and p.Z <= b.Z
end

function Skydive.inJumpZone(p: Vector3): boolean
	return Skydive.inBox(p, K.JumpZone)
end

function Skydive.inArea(p: Vector3): boolean
	return Skydive.inBox(p, K.Area)
end

-- the game's metre (MapPing's): whole metres over the sea
function Skydive.heightMetres(y: number): number
	return math.max(0, math.floor((y - K.World.SeaY) / K.Hud.StudsPerM + 0.5))
end

-- flat studs from the bull's-eye
function Skydive.bullDist(p: Vector3): number
	local I = K.Land.Islet
	return V3(p.X - I.x, 0, p.Z - I.z).Magnitude
end

-- the height of p over the surface a canopy lands on: the islet's flat top inside its radius, else the sea
function Skydive.heightOver(p: Vector3): number
	local I = K.Land.Islet
	return p.Y - (if Skydive.bullDist(p) <= I.r then I.top else K.World.SeaY)
end

local function smooth(u: number): number
	return u * u * (3 - 2 * u)
end
local function smoothD(u: number): number
	return 6 * u * (1 - u)
end

---------------------------------------------------------------------------------------------------------------------
-- THE LAUNCH (SKYDIVE 2): the pads and the ascent's timetable
---------------------------------------------------------------------------------------------------------------------
-- the pad a car's centre is on: its index in Launch.Pads, or nil
function Skydive.padAt(p: Vector3): number?
	for i, pad in K.Launch.Pads do
		local d = p - pad.pos
		if V3(d.X, 0, d.Z).Magnitude <= pad.r and d.Y >= -1 and d.Y <= K.Launch.Arm.Up then
			return i
		end
	end
	return nil
end

-- the flat unit way from pad i to the apex
function Skydive.launchDir(i: number): Vector3
	local pad = K.Launch.Pads[i]
	return Skydive.flat(K.Launch.Apex - pad.pos) or V3(0, 0, -1)
end

-- SKYDIVE 3 2026-11-26 (contract V3 3.4): the dive's start way = launchDir of pad 1 (from the runway's pad toward the
-- apex: north-north-east), whatever the intro's cut: the course (SkydiveConfig.Course) begins along it. The film's hold
-- faces it too (the hand-over is a hard cut onto a body facing this way).
function Skydive.courseDir(): Vector3
	return Skydive.launchDir(1)
end

-- SKYDIVE 3 2026-11-26: where an intro's dive begins (SkydiveService on the SKY DIVE press, or HoldMax s after the hold):
-- the body 3 studs over Launch.Apex, facing Skydive.courseDir, carrying Launch.EndSpeed flat along it. (pos, vel, look)
function Skydive.diveStart(): (Vector3, Vector3, Vector3)
	local look = Skydive.courseDir()
	return K.Launch.Apex + V3(0, 3, 0), look * K.Launch.EndSpeed, look
end

-- (SKYDIVE 3: no caller any more: the real car never flies)
-- Where the car's centre is t s after it left pad i, and its velocity. off = where the centre really was at t = 0 less the
-- pad's own point (it fades into the line over Launch.OffsetTime). Past Launch.Time: on from the apex at the end's speed.
function Skydive.ascent(i: number, t: number, off: Vector3?): (Vector3, Vector3)
	local L = K.Launch
	local pad = L.Pads[i]
	local T = L.Time
	local rise = L.Apex.Y - pad.pos.Y
	local flatV = V3(L.Apex.X - pad.pos.X, 0, L.Apex.Z - pad.pos.Z)
	local dist = flatV.Magnitude
	local dir = if dist > 1e-3 then flatV / dist else V3(0, 0, -1)
	if t >= T then
		return L.Apex + dir * (L.EndSpeed * (t - T)), dir * L.EndSpeed
	end
	local u = math.clamp(t / T, 0, 1)
	local run = T * (1 - L.Hold) -- s of flat travel
	local u2 = math.clamp((u - L.Hold) / (1 - L.Hold), 0, 1)
	local k = if dist > 1e-3 then math.clamp(L.EndSpeed * run / (2 * dist), 0, 1) else 0
	local g = (1 - k) * smooth(u2) + k * u2 * u2
	local gd = if u > L.Hold then ((1 - k) * smoothD(u2) + 2 * k * u2) / run else 0
	local pos = pad.pos + dir * (dist * g) + V3(0, rise * smooth(u), 0)
	local vel = dir * (dist * gd) + V3(0, rise * smoothD(u) / T, 0)
	if off then
		local w = math.clamp(t / L.OffsetTime, 0, 1)
		pos += off * (1 - smooth(w))
		if w < 1 then
			vel -= off * (smoothD(w) / L.OffsetTime)
		end
	end
	return pos, vel
end

-- Is a car at p, t s into its ascent from pad i, where the timetable (and the driver's steer) could have it? (the server)
function Skydive.rideOk(i: number, t: number, p: Vector3): boolean
	local at = Skydive.ascent(i, math.max(t, 0), nil)
	return (p - at).Magnitude <= K.Launch.Corridor
end

---------------------------------------------------------------------------------------------------------------------
-- THE FLIGHT
---------------------------------------------------------------------------------------------------------------------
export type Dive = {
	phase: string, -- "fall" | "canopy"
	p: Vector3, -- position (the sim's; the client's real one is the physics engine's)
	v: Vector3, -- velocity
	coast: Vector3, -- free fall: the flat velocity carried out of the car / the canopy (dying away)
	steer: Vector3, -- free fall: the body's own flat velocity (dive forward, flare back, track)
	vy: number, -- free fall: the vertical speed without a ring's lift
	boost: Vector3, -- free fall: a ring's flat boost (dying away)
	lift: number, -- free fall: a ring's lift (studs/s up, dying away)
	surge: number, -- canopy: a ring's forward surge (studs/s, dying away)
	heading: Vector3, -- flat unit: where the body faces (fall) / the canopy flies (canopy)
	turn: number, -- deg/s the heading turned in the last step (signed: + = to the right)
	lean: number, -- looks: -1 flare .. +1 dive (fall); -1 brake .. +1 speed (canopy)
	bank: number, -- looks: -1 .. 1, the track to the right of the heading (fall)
	flare: number, -- looks: 0 .. 1, the canopy's landing flare
	t: number, -- s since the bail
	openAt: number?, -- t the canopy last opened
	cutAt: number?, -- t the canopy was last cut away
	tumble: boolean, -- thrown out of the car at the apex: Skydive.orient turns it over once
	floor: number?, -- V5 2026-11-28: the world height the glider opens by itself at (the client sets it every frame; nil = AutoOpenY)
	noAuto: boolean?, -- V5 2026-11-28: the switch was touched by hand at or below the floor: no auto-open any more (Skydive.markSwitch)
}
-- the controls of one step: move = the move control in the world (flat, length 0 .. 1) and look = the camera's flat way
-- (free fall: the part of move along look dives / flares, the rest tracks; nil look = the body's heading); turn = the
-- stick's left / right share (-1 .. 1, + = right) and drive = forward (+, speed up) / back (-, brake) (canopy)
export type Input = { move: Vector3?, look: Vector3?, turn: number?, drive: number? }

function Skydive.newDive(pos: Vector3, vel: Vector3, look: Vector3?, tumble: boolean?): Dive
	local h = (look and Skydive.flat(look)) or Skydive.flat(vel) or V3(0, 0, -1)
	return {
		phase = "fall", p = pos, v = vel, coast = V3(vel.X, 0, vel.Z), steer = ZERO, vy = vel.Y, boost = ZERO, lift = 0, surge = 0,
		heading = h, turn = 0, lean = 0, bank = 0, flare = 0, t = 0, openAt = nil, cutAt = nil, tumble = tumble == true,
		floor = nil, noAuto = false, -- V5 2026-11-28
	}
end

-- THE SWITCH: may the canopy open / be cut away now? (the cooldown since the last switch; no cut-away below CutMinY)
-- SKYDIVE 4 2026-11-27: no opening above Canopy.OpenMaxY (the switch is locked up there)
-- V5 2026-11-28 (design D10): AT ANY HEIGHT, ANY TIME: only the Cooldown (0.35 s) since the last switch counts.
function Skydive.canOpen(d: Dive): boolean
	return d.phase == "fall" and (d.cutAt == nil or d.t - d.cutAt >= K.Canopy.Cooldown)
end
function Skydive.canCut(d: Dive): boolean
	return d.phase == "canopy" and (d.openAt == nil or d.t - d.openAt >= K.Canopy.Cooldown)
end

-- V5 2026-11-28: the floor the glider opens by itself at (d.floor, else Canopy.AutoOpenY)
function Skydive.floorOf(d: Dive): number
	return if type(d.floor) == "number" then d.floor else K.Canopy.AutoOpenY
end

-- V5 2026-11-28 (design D10): EVERY HAND SWITCH calls this (the client before Skydive.open / Skydive.cut on a press; the server
-- on an "open" / "cut" it accepts): touched by hand at or below the floor = the glider never opens by itself again this dive
-- (a diver who closed it low by hand is left alone). A switch above the floor changes nothing: the auto-open still comes.
function Skydive.markSwitch(d: Dive)
	if d.p.Y <= Skydive.floorOf(d) then
		d.noAuto = true
	end
end

-- the canopy opens (no-op when it is open): it flies the way the body was going, else the way it faced
function Skydive.open(d: Dive)
	if d.phase == "canopy" then
		return
	end
	d.phase = "canopy"
	d.openAt = d.t
	d.heading = Skydive.flat(d.v) or d.heading
	d.surge, d.boost, d.lift = 0, ZERO, 0
	d.lean, d.bank, d.flare = 0, 0, 0
end

-- the canopy is cut away (no-op in free fall): back to free fall, carrying the canopy's flat speed (it dies away)
function Skydive.cut(d: Dive)
	if d.phase ~= "canopy" then
		return
	end
	d.phase = "fall"
	d.cutAt = d.t
	d.coast = V3(d.v.X, 0, d.v.Z)
	d.steer, d.boost, d.lift, d.surge = ZERO, ZERO, 0, 0
	d.vy = d.v.Y
	d.turn, d.lean, d.bank, d.flare = 0, 0, 0, 0
	d.tumble = false
end

-- A RING'S BOOST (SKYDIVE 2: a ring pays nothing, it pushes): free fall = Boost.FallSpeed more along the body's heading
-- and Boost.FallLift less sink; canopy = Boost.CanopySpeed more forward. A second ring while one still pushes tops it up
-- (never more than one ring's worth).
-- SKYDIVE 4 2026-11-27: in free fall the ring's KIND says how much (Rings.Kinds[kind].boost = the share of FallSpeed, .lift
-- = the share of FallLift; under 0 = a push down: the chain). `ring` = the ring passed (a Skydive.rings() row or its index);
-- none given (SKYDIVE 3's callers: the client boosts on the server's "ring" word) = the ring the body has just crossed
-- (Skydive.passedRing: a pure function of where the body is, so the client, the server's model and the sim agree).
function Skydive.boost(d: Dive, ring: any?)
	local B = K.Rings.Boost
	if d.phase == "fall" then
		local row: any = nil
		if type(ring) == "table" then
			row = ring
		elseif type(ring) == "number" then
			row = Skydive.rings()[ring]
		else
			local i = Skydive.passedRing(d.p)
			row = if i then Skydive.rings()[i] else nil
		end
		local kind = row and K.Rings.Kinds[row.kind]
		local share = if kind and type(kind.boost) == "number" then kind.boost else 1
		local lift = if kind and type(kind.lift) == "number" then kind.lift else 1
		d.boost = d.heading * (B.FallSpeed * share)
		d.lift = B.FallLift * lift
	else
		-- (the surge is part of the velocity at once: canopyStep takes it off again before it eases the rest)
		d.v += d.heading * (B.CanopySpeed - d.surge)
		d.surge = B.CanopySpeed
	end
end

-- the signed angle (radians, + = clockwise seen from above = to the right) from flat unit a to flat unit b
local function signedAngle(a: Vector3, b: Vector3): number
	local cross = a.X * b.Z - a.Z * b.X -- (y of a x b, with +Z south: clockwise seen from above is +)
	local dot = a.X * b.X + a.Z * b.Z
	return math.atan2(cross, dot)
end
Skydive.signedAngle = signedAngle

local function rotate(h: Vector3, ang: number): Vector3
	-- (clockwise seen from above by ang, the sense signedAngle measures)
	local c, s = math.cos(ang), math.sin(ang)
	return V3(h.X * c - h.Z * s, 0, h.X * s + h.Z * c)
end
Skydive.rotate = rotate

-- exact ease of one component over dt toward `to` with time constant tau: (new value, distance moved)
local function ease(v0: number, to: number, tau: number, dt: number): (number, number)
	local k = math.exp(-dt / tau)
	return to + (v0 - to) * k, to * dt + (v0 - to) * tau * (1 - k)
end
-- exact decay of a value over dt: (new value, its integral)
local function decay(v0: number, tau: number, dt: number): (number, number)
	local k = math.exp(-dt / tau)
	return v0 * k, v0 * tau * (1 - k)
end

-- a stick share past the dead zone, rescaled to 0 .. 1 (sign kept)
local function stick(x: number?): number
	local v = tonumber(x) or 0
	local dead = K.Canopy.Dead
	local a = math.abs(v)
	if a <= dead then
		return 0
	end
	return math.sign(v) * math.min(1, (a - dead) / (1 - dead))
end

local LOOKS_TAU = 0.22 -- s: how fast the body's lean / bank / facing follow the controls (looks, and the boost's way)

-- the free fall over dt (no opening inside it). m = the move control (world, flat), look = the camera's flat way
local function fallStep(d: Dive, m: Vector3, look: Vector3, dt: number)
	local F = K.Fall
	local along = m:Dot(look)
	local side = m - look * along
	local want = look * (if along > 0 then along * F.Forward else along * F.Back) + side * F.Track
	local sink = F.Down * (if along > 0 then 1 + (F.DiveMul - 1) * along else 1 - (1 - F.FlareMul) * (-along))
	local kc = math.exp(-dt / F.TauCoast)
	local coastMove = d.coast * (F.TauCoast * (1 - kc))
	d.coast *= kc
	local sx, dsx = ease(d.steer.X, want.X, F.TauSteer, dt)
	local sz, dsz = ease(d.steer.Z, want.Z, F.TauSteer, dt)
	d.steer = V3(sx, 0, sz)
	local B = K.Rings.Boost
	local kb = math.exp(-dt / B.FallTau)
	local boostMove = d.boost * (B.FallTau * (1 - kb))
	d.boost *= kb
	local vy, dy = ease(d.vy, -sink, F.TauV, dt)
	local lift, dl = decay(d.lift, B.LiftTau, dt)
	d.vy, d.lift = vy, lift
	local flatV = d.coast + d.steer + d.boost
	d.v = V3(flatV.X, vy + lift, flatV.Z)
	d.p += V3(coastMove.X + dsx + boostMove.X, dy + dl, coastMove.Z + dsz + boostMove.Z)
	-- the body turns to face the way it goes over the ground (standing still over it: the way the camera looks); its lean
	-- and bank follow the controls
	local kl = 1 - math.exp(-dt / LOOKS_TAU)
	local face = if flatV.Magnitude > 6 then flatV.Unit else look
	local ang = signedAngle(d.heading, face)
	d.heading = rotate(d.heading, ang * kl)
	d.turn = if dt > 0 then math.deg(ang * kl / dt) else 0
	d.lean += (along - d.lean) * kl
	d.bank += (math.clamp(side:Dot(V3(-look.Z, 0, look.X)), -1, 1) - d.bank) * kl
	d.flare = 0
end

-- the canopy over dt. turnIn / driveIn = the stick's shares (-1 .. 1)
local function canopyStep(d: Dive, turnIn: number, driveIn: number, dt: number)
	local C = K.Canopy
	local turnBy = math.rad(turnIn * C.Turn) * dt
	local mid = rotate(d.heading, turnBy / 2)
	d.heading = rotate(d.heading, turnBy)
	d.turn = turnIn * C.Turn
	local fwd, down = C.Forward, C.Down
	local fl = 0
	if driveIn > 0 then
		fwd += (C.SpeedForward - C.Forward) * driveIn
		down += (C.SpeedDown - C.Down) * driveIn
	elseif driveIn < 0 then
		local b = -driveIn
		fwd += (C.BrakeForward - C.Forward) * b
		down += (C.BrakeDown - C.Down) * b
		if b > 0.5 and Skydive.heightOver(d.p) <= C.FlareH then
			fl = (b - 0.5) * 2
			fwd += (C.FlareForward - fwd) * fl
			down += (C.FlareDown - down) * fl
		end
	end
	local vx, dx = ease(d.v.X - mid.X * d.surge, mid.X * fwd, C.Tau, dt)
	local vz, dz = ease(d.v.Z - mid.Z * d.surge, mid.Z * fwd, C.Tau, dt)
	local vy, dy = ease(d.v.Y, -down, C.Tau, dt)
	local surge, ds = decay(d.surge, K.Rings.Boost.CanopyTau, dt)
	d.surge = surge
	d.v = V3(vx + mid.X * surge, vy, vz + mid.Z * surge)
	d.p += V3(dx + mid.X * ds, dy, dz + mid.Z * ds)
	local kl = 1 - math.exp(-dt / LOOKS_TAU)
	d.lean += (driveIn - d.lean) * kl
	d.flare += (fl - d.flare) * kl
	d.bank = 0
end

-- One step of dt with the controls `input` (Skydive.Input). Advances the dive; the canopy opens by itself where the free
-- fall crosses AutoOpenY, inside the step (so the path doesn't depend on the step's length). Returns d.
function Skydive.step(d: Dive, input: Input?, dt: number): Dive
	if dt <= 0 then
		return d
	end
	local inp: any = input or {}
	local m = if typeof(inp.move) == "Vector3" then V3(inp.move.X, 0, inp.move.Z) else ZERO
	if m.Magnitude > 1 then
		m = m.Unit
	end
	local look = (typeof(inp.look) == "Vector3" and Skydive.flat(inp.look)) or d.heading
	local turnIn, driveIn = stick(inp.turn), stick(inp.drive)
	local left = dt
	if d.phase == "fall" and d.noAuto == true then
		-- V5 2026-11-28: the switch was touched by hand under the floor: no auto-open (the crossing search is skipped)
		fallStep(d, m, look, dt)
		d.t += dt
		left = 0
	elseif d.phase == "fall" then
		local floor = Skydive.floorOf(d) -- V5 2026-11-28: d.floor (the client's ray) or AutoOpenY
		local function yAfter(t: number): number
			local c = table.clone(d)
			fallStep(c, m, look, t)
			return c.p.Y
		end
		if d.p.Y <= floor then
			Skydive.open(d)
		elseif yAfter(dt) <= floor then
			-- it reaches the floor inside this step: fall to it, open, fly the rest
			local lo, hi = 0, dt
			for _ = 1, 30 do
				local mid = (lo + hi) / 2
				if yAfter(mid) > floor then
					lo = mid
				else
					hi = mid
				end
			end
			fallStep(d, m, look, hi)
			d.t += hi
			left = dt - hi
			Skydive.open(d)
		else
			fallStep(d, m, look, dt)
			d.t += dt
			left = 0
		end
	end
	if left > 0 and d.phase == "canopy" then
		canopyStep(d, turnIn, driveIn, left)
	end
	d.t += left
	return d
end

-- The root's orientation for the dive at `pos`. Free fall = belly down, head along the heading, head down in a dive and up
-- in a flare, rolled into a track; thrown out of the car, one forward turn over in Launch.Tumble s. Canopy = upright,
-- facing the heading, swinging into the turn (Canopy.Bank at a full-rate turn), feet forward for a moment as it opens and
-- in the flare.
function Skydive.orient(d: Dive, pos: Vector3): CFrame
	local h = d.heading
	local base = CFrame.lookAt(pos, pos + h)
	if d.phase == "fall" then
		local pitch = math.rad(-90 - 38 * math.clamp(d.lean, -0.5, 1))
		if d.tumble and d.t < K.Launch.Tumble then
			pitch -= 2 * math.pi * (1 - smooth(d.t / K.Launch.Tumble))
		end
		return base * CFrame.Angles(pitch, 0, 0) * CFrame.Angles(0, math.rad(32) * d.bank, 0)
	end
	local lean = math.clamp(d.turn / K.Canopy.Turn, -1, 1) * math.rad(K.Canopy.Bank)
	local swing = math.rad(14) * d.flare
	if d.openAt then
		local s = d.t - d.openAt
		if s < 1.6 then
			swing += math.rad(28) * math.exp(-2.6 * s) * math.cos(5.2 * s)
		end
	end
	return base * CFrame.Angles(swing, 0, -lean)
end

---------------------------------------------------------------------------------------------------------------------
-- THE RINGS
---------------------------------------------------------------------------------------------------------------------
-- SKYDIVE 4 2026-11-27: the contract V4 section 3 shape (index, cf, r, kind, stage, section, branch, move) + SKYDIVE 3's pos /
-- radius / stack (kept: MissionService and the old builder read them). move = { axis (unit, world), amp, period, phase,
-- circle? }: a slide along axis (amp x sin) or a circle round the rest place in the ring's own plane.
export type Move = { axis: Vector3, amp: number, period: number, phase: number, circle: boolean? }
export type Ring = {
	index: number, cf: CFrame, r: number, kind: string, stage: string, section: string, branch: string?, move: Move?,
	pos: Vector3, radius: number, stack: number,
}
local ringCache: { Ring }? = nil

-- every ring, in play order (by height: both of the fork's lines interleaved)
function Skydive.rings(): { Ring }
	if ringCache then
		return ringCache
	end
	local R = K.Rings
	local list = R.List
	local deck = if type((K :: any).Sky) == "table" then (K :: any).Sky.DeckY else -math.huge
	local out = {}
	for i, row in list do
		local p = row.pos
		local dir: Vector3
		if typeof(row.face) == "Vector3" and row.face.Magnitude > 1e-3 then
			dir = row.face
		else
			local prev = if i == 1 then R.From else list[i - 1].pos
			local nxt = if i == #list then R.To else list[i + 1].pos
			dir = nxt - prev
		end
		if dir.Magnitude < 1e-3 then
			dir = V3(0, 0, -1)
		end
		-- (an up vector across the way through: a ring facing straight down still gets a frame)
		local up = if math.abs(dir.Unit.Y) > 0.95 then V3(0, 0, -1) else V3(0, 1, 0)
		local r = tonumber(row.r) or R.Radius
		local move: Move? = nil
		if type(row.move) == "table" and typeof(row.move.axis) == "Vector3" then
			local m = row.move
			move = { axis = m.axis.Unit, amp = tonumber(m.amp) or 0, period = math.max(0.1, tonumber(m.period) or 5), phase = tonumber(m.phase) or 0, circle = m.circle == true }
		end
		out[i] = {
			index = i, cf = CFrame.lookAt(p, p + dir.Unit, up), r = r, kind = if type(row.kind) == "string" then row.kind else "big",
			stage = if p.Y > deck then "sky" else "ground", section = if type(row.section) == "string" then row.section else "?",
			branch = if type(row.branch) == "string" then row.branch else nil, move = move,
			pos = p, radius = r, stack = tonumber(row.stack) or 0,
		}
	end
	ringCache = out
	return out
end

-- SKYDIVE 4: a moving ring's other in-plane way: up x axis for a ring lying flat (its plane level: the client's guess in
-- SkydiveView uses the same), else the way through x axis
local function moveSide(ring: Ring, m: Move): Vector3
	local n = ring.cf.LookVector
	local other = if math.abs(n.Y) > 0.95 then V3(0, 1, 0):Cross(m.axis) else n:Cross(m.axis)
	if other.Magnitude < 1e-4 then
		return V3(1, 0, 0)
	end
	return other.Unit
end

-- SKYDIVE 4: where the ring is at server time t (workspace:GetServerTimeNow()): its frame at rest, or a mover's frame moved
-- along its slide / round its circle (a pure function of the clock: the server's judge and every client agree). t nil = at
-- rest.
function Skydive.ringCF(ring: Ring, t: number?): CFrame
	local m = ring.move
	if not m or t == nil then
		return ring.cf
	end
	local a = 2 * math.pi * ((t / m.period) % 1) + m.phase
	local off: Vector3
	if m.circle then
		off = m.axis * (m.amp * math.cos(a)) + moveSide(ring, m) * (m.amp * math.sin(a))
	else
		off = m.axis * (m.amp * math.sin(a))
	end
	return ring.cf + off
end

-- the judged radius (the ring's radius + Slack). SKYDIVE 4: of a given ring; with none (SKYDIVE 3's callers) the template's
-- Rings.Radius + Slack
function Skydive.ringReach(ring: Ring?): number
	if type(ring) == "table" and type(ring.r) == "number" then
		return ring.r + K.Rings.Slack
	end
	return K.Rings.Radius + K.Rings.Slack
end

-- SKYDIVE 4: the ring the body at p has crossed last (its plane behind the body, at most `back` studs: default 240), near
-- enough the ring's middle in its plane (its reach + a mover's swing + 90: the client's word arrives a moment after the
-- crossing): the index, or nil. The boost's way to know which kind it is when no ring is named.
function Skydive.passedRing(p: Vector3, back: number?): number?
	local most = back or 240
	local best, bestS = nil, math.huge
	for i, ring in Skydive.rings() do
		local n = ring.cf.LookVector
		local d = p - ring.cf.Position
		local s = d:Dot(n)
		if s >= 0 and s <= most and s < bestS then
			local side = (d - n * s).Magnitude
			local swing = if ring.move then ring.move.amp else 0
			if side <= Skydive.ringReach(ring) + swing + 90 then
				best, bestS = i, s
			end
		end
	end
	return best
end

-- Does the path a -> b cross the ring's plane within r of its centre? (either way; Missions.Rules.segCrossesRing's test)
function Skydive.segCrossesRing(a: Vector3, b: Vector3, cf: CFrame, r: number): boolean
	local n = cf.LookVector
	local c = cf.Position
	local da, db = (a - c):Dot(n), (b - c):Dot(n)
	if (da > 0 and db > 0) or (da < 0 and db < 0) then
		return false
	end
	if da == db then
		return (a - c).Magnitude <= r or (b - c).Magnitude <= r
	end
	local t = da / (da - db)
	local hit = a + (b - a) * t
	return (hit - c).Magnitude <= r
end

-- the rings the path a -> b passes that `got` doesn't hold yet, in course order
-- SKYDIVE 4 2026-11-27: t = the server time of the sample at b (the judge's workspace:GetServerTimeNow()), t0 = of a (default
-- t - 1 / Judge.Hz). A MOVER is judged where it WAS: its plane never moves (it slides in it), so the crossing point and its
-- moment come from the path; the ring's middle is taken at that moment and up to Rings.MoveLag s before it (what the
-- client drew when its body got there: the sample is a little behind it), the nearest of those, against its reach +
-- Rings.MoveSlack. No t: every ring at rest (SKYDIVE 3's callers).
local MOVE_STEPS = 6
function Skydive.crossed(a: Vector3, b: Vector3, got: { [number]: boolean }, t: number?, t0: number?): { number }
	local out = {}
	for i, ring in Skydive.rings() do
		if got[i] then
			continue
		end
		local reach = Skydive.ringReach(ring)
		if not ring.move or t == nil then
			if Skydive.segCrossesRing(a, b, ring.cf, reach) then
				table.insert(out, i)
			end
			continue
		end
		local n = ring.cf.LookVector
		local c = ring.cf.Position
		local da, db = (a - c):Dot(n), (b - c):Dot(n)
		if (da > 0 and db > 0) or (da < 0 and db < 0) then
			continue
		end
		local s = if da == db then 0 else da / (da - db)
		local hit = a + (b - a) * s
		local tStart = if t0 ~= nil then t0 else t - 1 / K.Judge.Hz
		local tc = tStart + (t - tStart) * s
		local lag = K.Rings.MoveLag or 0
		local near = math.huge
		for k = 0, MOVE_STEPS do
			local at = Skydive.ringCF(ring, tc - lag * k / MOVE_STEPS).Position
			near = math.min(near, (hit - at).Magnitude)
		end
		if near <= reach + (K.Rings.MoveSlack or 0) then
			table.insert(out, i)
		end
	end
	return out
end

---------------------------------------------------------------------------------------------------------------------
-- LANDING, SCORE, PLACES
---------------------------------------------------------------------------------------------------------------------
function Skydive.onIslet(p: Vector3): boolean
	local I = K.Land.Islet
	return Skydive.bullDist(p) <= I.r and p.Y <= I.top + K.Land.Up
end

-- What the body at p has come down on: "islet" | "sea" | "ground" | nil (still in the air). below = what a ray straight down
-- from p found within Land.Probe: nil (nothing), or { water = true } (terrain water), or { y = the hit's height }.
function Skydive.classify(p: Vector3, below: any?): string?
	if Skydive.onIslet(p) then
		return "islet"
	end
	if p.Y <= K.World.SeaY + K.Land.Wet or (below ~= nil and below.water == true) then
		return "sea"
	end
	if below ~= nil and type(below.y) == "number" then
		return "ground"
	end
	return nil
end

-- the score of a dive that landed on the islet (SKYDIVE 2: the bull's-eye alone; `rings` is taken and ignored, so an old
-- caller's two arguments still work)
function Skydive.score(rings: number, dist: number?): number
	local S = K.Score
	local d = if dist == nil then rings else dist
	if d <= S.BullR then
		return S.Bull
	elseif d < S.Edge then
		return math.floor(S.Bull * (1 - (d - S.BullR) / (S.Edge - S.BullR)) + 0.5)
	end
	return 0
end

-- the ground CFrame (feet / wheels level, facing on) where the car goes: "islet" | "runway"
-- RING RUN 2026-11-27 (design 3.5): slot = Car.IsletSlots / RunwaySlots[slot] (none, or past the list: slot 1 = the spot
-- as before)
function Skydive.carGround(which: string, slot: number?): CFrame
	local car: any = K.Car
	local list = if which == "islet" then car.IsletSlots else car.RunwaySlots
	local c = (slot and type(list) == "table" and list[slot]) or (if which == "islet" then K.Car.Islet else K.Car.Runway) -- RING RUN 2026-11-27
	local y = if which == "islet" then K.Land.Islet.top else K.World.Street
	local p = V3(c.x, y, c.z)
	return CFrame.lookAt(p, p + c.look)
end

-- RING RUN 2026-11-27: how many car slots `which` has (1 where the config has none)
function Skydive.carSlots(which: string): number
	local car: any = K.Car
	local list = if which == "islet" then car.IsletSlots else car.RunwaySlots
	return if type(list) == "table" and #list > 0 then #list else 1
end

---------------------------------------------------------------------------------------------------------------------
-- THE SERVER'S JUDGE (pure: the service keeps the samples)
---------------------------------------------------------------------------------------------------------------------
-- what a ring's boost may add to the flat speed, boostAge s after the server counted one (nil = none)
-- SKYDIVE 4 2026-11-27: the strongest kind's push (Rings.Kinds[*].boost x FallSpeed) or the canopy's
local function boostRoom(boostAge: number?): number
	local B = K.Rings.Boost
	if boostAge ~= nil and boostAge >= 0 and boostAge <= B.Window then
		local most = 1
		for _, kind in K.Rings.Kinds or {} do
			if type(kind.boost) == "number" then
				most = math.max(most, kind.boost)
			end
		end
		return math.max(B.FallSpeed * most, B.CanopySpeed)
	end
	return 0
end

-- the flat speed a cut-away can carry out of the canopy (its sped-up flight and a ring's surge): the judge's carry then
function Skydive.cutCarry(): number
	return K.Canopy.SpeedForward + K.Rings.Boost.CanopySpeed
end

-- the flat speed allowed t s after the body last took a flat speed of `carry` with it (the bail: the car's; a cut-away:
-- Skydive.cutCarry): the most the free fall (its track or dive forward, + that carry dying away) or the canopy (sped up)
-- can do, + a ring's boost
function Skydive.speedCap(t: number, carry: number, boostAge: number?): number
	local J = K.Judge
	local F = K.Fall
	local base = math.max(K.Canopy.SpeedForward, math.max(F.Track, F.Forward) + carry * math.exp(-math.max(t, 0) / F.TauCoast))
	return (base + boostRoom(boostAge)) * J.Slack + J.Extra
end

-- Is the step p0 -> p1 over dt (t s after the bail) one a real dive could make? (ok, why). launch = the car's speed at the
-- bail (3D); carry / carryAge = the flat speed the body last took with it and the s since (the bail's flat speed and t,
-- or a cut-away's); boostAge = s since the server counted a ring (nil = none). Inside Grace only a jump faster than
-- anything the dive can do is refused (a teleport); after it, the flat speed and the climb too.
function Skydive.plausibleStep(p0: Vector3, p1: Vector3, dt: number, t: number, carry: number, launch: number?, boostAge: number?, carryAge: number?): (boolean, string?)
	if dt <= 0 then
		return true, nil
	end
	local J = K.Judge
	local d = p1 - p0
	local top = math.max(launch or carry, Skydive.cutCarry(), K.Fall.Track) + K.Fall.Down * K.Fall.DiveMul + boostRoom(boostAge)
	if d.Magnitude / dt > top * J.Slack + J.Extra then
		return false, "teleport"
	end
	if t < J.Grace then
		return true, nil
	end
	local flatSpeed = V3(d.X, 0, d.Z).Magnitude / dt
	if flatSpeed > Skydive.speedCap(carryAge or t, carry, boostAge) then
		return false, "fast"
	end
	if d.Y / dt > J.Rise then
		return false, "rise"
	end
	return true, nil
end

-- Over the samples { { t, y } } (oldest first) of the last Window s: has it sunk at least MinSink on average? (true when the
-- window isn't full yet, or within Grace of the bail)
function Skydive.sinking(samples: { any }, now: number, bailT: number): boolean
	local J = K.Judge
	if now - bailT < J.Grace + J.Window then
		return true
	end
	local first: any = nil
	for _, s in samples do
		if now - s.t <= J.Window + 1e-6 then
			first = s
			break
		end
	end
	local last = samples[#samples]
	if not first or not last or last.t - first.t < J.Window * 0.6 then
		return true
	end
	local sink = (first.y - last.y) / (last.t - first.t)
	return sink >= J.MinSink
end

-- the road's deck height at a bearing (deg clockwise from north about the centre): the turn's control points, linear
function Skydive.turnHeight(bearing: number): number
	local hs = K.World.Turn.heights
	local b = bearing % 360
	for i = 1, #hs - 1 do
		local a, c = hs[i], hs[i + 1]
		if b >= a[1] and b <= c[1] then
			return a[2] + (c[2] - a[2]) * (b - a[1]) / (c[1] - a[1])
		end
	end
	return hs[#hs][2]
end

-- a point's bearing (deg clockwise from north) and flat distance about Cloud Nine's centre
function Skydive.polar(p: Vector3): (number, number)
	local c = K.World.Centre
	local dx, dz = p.X - c.X, p.Z - c.Z
	local bearing = math.deg(math.atan2(dx, -dz)) % 360
	return bearing, math.sqrt(dx * dx + dz * dz)
end

-- (nothing else: positions, clocks and players are the caller's)
Skydive.ZERO = ZERO
return Skydive
