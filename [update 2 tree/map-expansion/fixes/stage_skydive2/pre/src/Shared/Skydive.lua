--!strict
-- Skydive (SKYDIVE 2026-11-22, contract V): the rules of CLOUD NINE's skydive as pure functions over Shared/SkydiveConfig.
-- Nothing happens on require. The server (Services/SkydiveService) judges with these, the client (Controllers/
-- SkydiveController) flies with the same step, the map builder (31_skyshop.lua) stands the rings from Skydive.rings(), and
-- checks/skydive_sim.lua runs them on a fake world.
--
-- THE STEP (frame-rate independent): within one step the target velocity is held (its heading taken at the step's middle),
-- the velocity eases toward it exactly (v = target + (v0 - target) e^(-dt / tau)) and the position moves by the exact
-- integral of that, so 30, 60 and 120 steps a second give the same path (checks: within a stud).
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

---------------------------------------------------------------------------------------------------------------------
-- THE FLIGHT
---------------------------------------------------------------------------------------------------------------------
export type Dive = {
	phase: string, -- "fall" | "canopy"
	p: Vector3, -- position (the sim's; the client's real one is the physics engine's)
	v: Vector3, -- velocity
	coast: Vector3, -- free fall: the flat velocity carried out of the car (dying away)
	steer: Vector3, -- free fall: the body's own flat steering velocity
	heading: Vector3, -- flat unit: where the body faces (fall) / the canopy flies (canopy)
	turn: number, -- deg/s the heading turned in the last step (signed: + = to the right)
	t: number, -- s since the bail
	openAt: number?, -- s since the bail the canopy opened
}
-- the controls of one step: move = the move control in the world (flat, length 0 .. 1: free fall); turn = the stick's
-- left / right share (-1 .. 1, + = right) and brake = how far it is pulled back (0 .. 1) (canopy)
export type Input = { move: Vector3?, turn: number?, brake: number? }

function Skydive.newDive(pos: Vector3, vel: Vector3, look: Vector3?): Dive
	local h = Skydive.flat(vel) or (look and Skydive.flat(look)) or V3(0, 0, -1)
	return { phase = "fall", p = pos, v = vel, coast = V3(vel.X, 0, vel.Z), steer = ZERO, heading = h, turn = 0, t = 0, openAt = nil }
end

-- the canopy opens (no-op when it is open): its heading = the flat velocity's way, else the body's
function Skydive.open(d: Dive)
	if d.phase == "canopy" then
		return
	end
	d.phase = "canopy"
	d.openAt = d.t
	d.heading = Skydive.flat(d.v) or d.heading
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

-- the free fall over dt (no opening inside it)
local function fallStep(d: Dive, m: Vector3, dt: number)
	local F = K.Fall
	local kc = math.exp(-dt / F.TauCoast)
	local coastMove = d.coast * (F.TauCoast * (1 - kc))
	local coast = d.coast * kc
	local sx, dsx = ease(d.steer.X, m.X * F.Across, F.TauSteer, dt)
	local sz, dsz = ease(d.steer.Z, m.Z * F.Across, F.TauSteer, dt)
	local vy, dy = ease(d.v.Y, -F.Down, F.TauV, dt)
	d.coast = coast
	d.steer = V3(sx, 0, sz)
	local flatV = coast + d.steer
	d.v = V3(flatV.X, vy, flatV.Z)
	d.p += V3(coastMove.X + dsx, dy, coastMove.Z + dsz)
	d.turn = 0
	local h = Skydive.flat(flatV)
	if h and flatV.Magnitude > 2 then
		d.heading = h
	end
end

-- how far the free fall drops over dt from vertical speed vy0 (the exact ease)
local function fallDrop(vy0: number, dt: number): number
	local F = K.Fall
	local _, dy = ease(vy0, -F.Down, F.TauV, dt)
	return -dy
end

-- the canopy over dt
local function canopyStep(d: Dive, turnIn: number, brakeIn: number, dt: number)
	local C = K.Canopy
	local turnBy = math.rad(turnIn * C.Turn) * dt
	local mid = rotate(d.heading, turnBy / 2)
	d.heading = rotate(d.heading, turnBy)
	d.turn = turnIn * C.Turn
	local b = math.clamp(brakeIn, 0, 1)
	local fwd = C.Forward + (C.BrakeForward - C.Forward) * b
	local down = C.Down + (C.BrakeDown - C.Down) * b
	local vx, dx = ease(d.v.X, mid.X * fwd, C.Tau, dt)
	local vz, dz = ease(d.v.Z, mid.Z * fwd, C.Tau, dt)
	local vy, dy = ease(d.v.Y, -down, C.Tau, dt)
	d.v = V3(vx, vy, vz)
	d.p += V3(dx, dy, dz)
end

-- One step of dt with the controls `input` (Skydive.Input). Advances d.v, d.p, d.heading, d.turn, d.t; the canopy opens by
-- itself where the free fall crosses AutoOpenY, inside the step (so the path doesn't depend on the step's length). Returns d.
function Skydive.step(d: Dive, input: Input?, dt: number): Dive
	if dt <= 0 then
		return d
	end
	local inp: any = input or {}
	local m = if typeof(inp.move) == "Vector3" then V3(inp.move.X, 0, inp.move.Z) else ZERO
	if m.Magnitude > 1 then
		m = m.Unit
	end
	local turnIn, brakeIn = stick(inp.turn), math.max(0, stick(inp.brake))
	local left = dt
	if d.phase == "fall" then
		local floor = K.Canopy.AutoOpenY
		if d.p.Y <= floor then
			Skydive.open(d)
		elseif d.p.Y - fallDrop(d.v.Y, dt) <= floor then
			-- it reaches the floor inside this step: fall to it, open, fly the rest
			local lo, hi = 0, dt
			for _ = 1, 30 do
				local mid = (lo + hi) / 2
				if d.p.Y - fallDrop(d.v.Y, mid) > floor then
					lo = mid
				else
					hi = mid
				end
			end
			fallStep(d, m, hi)
			d.t += hi
			left = dt - hi
			Skydive.open(d)
		else
			fallStep(d, m, dt)
			d.t += dt
			left = 0
		end
	end
	if left > 0 and d.phase == "canopy" then
		canopyStep(d, turnIn, brakeIn, left)
	end
	d.t += left
	return d
end

-- The root's orientation for the dive at `pos`: free fall = belly down, head along the heading; canopy = upright, facing the
-- heading, leaning into the turn (Canopy.Bank at a full-rate turn).
function Skydive.orient(d: Dive, pos: Vector3): CFrame
	local h = d.heading
	local base = CFrame.lookAt(pos, pos + h)
	if d.phase == "fall" then
		return base * CFrame.Angles(math.rad(-90), 0, 0)
	end
	local lean = math.clamp(d.turn / K.Canopy.Turn, -1, 1) * math.rad(K.Canopy.Bank)
	return base * CFrame.Angles(0, 0, -lean)
end

---------------------------------------------------------------------------------------------------------------------
-- THE RINGS
---------------------------------------------------------------------------------------------------------------------
export type Ring = { pos: Vector3, cf: CFrame, radius: number }
local ringCache: { Ring }? = nil

-- every ring: its centre, its frame (LookVector = the way through: from the ring before to the ring after), its radius
function Skydive.rings(): { Ring }
	if ringCache then
		return ringCache
	end
	local R = K.Rings
	local list = R.List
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
		out[i] = { pos = p, cf = CFrame.lookAt(p, p + dir.Unit, up), radius = R.Radius }
	end
	ringCache = out
	return out
end

-- the judged radius (the inner radius + Slack)
function Skydive.ringReach(): number
	return K.Rings.Radius + K.Rings.Slack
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
function Skydive.crossed(a: Vector3, b: Vector3, got: { [number]: boolean }): { number }
	local out = {}
	local r = Skydive.ringReach()
	for i, ring in Skydive.rings() do
		if not got[i] and Skydive.segCrossesRing(a, b, ring.cf, r) then
			table.insert(out, i)
		end
	end
	return out
end

---------------------------------------------------------------------------------------------------------------------
-- LANDING, SCORE, PLACES
---------------------------------------------------------------------------------------------------------------------
-- flat studs from the bull's-eye
function Skydive.bullDist(p: Vector3): number
	local I = K.Land.Islet
	return V3(p.X - I.x, 0, p.Z - I.z).Magnitude
end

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

-- the score of a dive that landed on the islet: rings x Ring + the bull's-eye bonus
function Skydive.score(rings: number, dist: number): number
	local S = K.Score
	local bonus = 0
	if dist <= S.BullR then
		bonus = S.Bull
	elseif dist < S.Edge then
		bonus = S.Bull * (1 - (dist - S.BullR) / (S.Edge - S.BullR))
	end
	return math.floor(rings * S.Ring + bonus + 0.5)
end

-- the ground CFrame (feet / wheels level, facing on) where the car goes: "islet" | "runway"
function Skydive.carGround(which: string): CFrame
	local c = if which == "islet" then K.Car.Islet else K.Car.Runway
	local y = if which == "islet" then K.Land.Islet.top else K.World.Street
	local p = V3(c.x, y, c.z)
	return CFrame.lookAt(p, p + c.look)
end

---------------------------------------------------------------------------------------------------------------------
-- THE SERVER'S JUDGE (pure: the service keeps the samples)
---------------------------------------------------------------------------------------------------------------------
-- the flat speed allowed t s after a bail whose flat launch speed was launchH: the coast dying away plus the steering, or
-- the canopy's speed, whichever is more
function Skydive.speedCap(t: number, launchH: number): number
	local J = K.Judge
	local base = math.max(K.Canopy.Forward, K.Fall.Across + launchH * math.exp(-t / K.Fall.TauCoast))
	return base * J.Slack + J.Extra
end

-- Is the step p0 -> p1 over dt (t s after the bail) one a real dive could make? (ok, why). launch = the car's speed at the
-- bail (3D) and launchH its flat part. Inside Grace only a jump faster than the launch itself (+ the fall's own speed) is
-- refused (a teleport); after it, the flat speed, the climb and (sinking) the hover too.
function Skydive.plausibleStep(p0: Vector3, p1: Vector3, dt: number, t: number, launchH: number, launch: number?): (boolean, string?)
	if dt <= 0 then
		return true, nil
	end
	local J = K.Judge
	local d = p1 - p0
	if d.Magnitude / dt > (math.max(launch or launchH, K.Canopy.Forward) + K.Fall.Down) * J.Slack + J.Extra then
		return false, "teleport"
	end
	if t < J.Grace then
		return true, nil
	end
	local flatSpeed = V3(d.X, 0, d.Z).Magnitude / dt
	if flatSpeed > Skydive.speedCap(t, launchH) then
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
