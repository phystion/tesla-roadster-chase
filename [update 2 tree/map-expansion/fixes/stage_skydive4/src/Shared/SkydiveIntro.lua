--!strict
-- SkydiveIntro (SKYDIVE 3 2026-11-26, contract V3 "F": [update 2 tree/map-expansion/contracts/V3_skydive_intro.md): THE
-- SKYDIVE INTRO's film as data and pure functions of the film's time. The user: "add a cutsecene that appears right after you
-- accept the quest. You should have a cutscene where the player puts on a lifejacket -> make this with closeups, then car drives
-- on a bouncer and gets shot up into the air, Then we see the car flying super high up in the game and then add a button to
-- Sky dive". One event: GEARED UP -> RUN -> BOUNCED -> UP THERE -> (the player's press) OUT. Played by
-- Controllers/SkydiveIntroController on copies (the player's car through Visuals, their avatar through CineRig / CineCast) on
-- the REAL map; the server's word picks the cut (Net "Skydive" "intro"): SkydiveConfig.Intro.Cuts holds each cut's length to THE
-- HOLD (the car hanging at the apex, the SKY DIVE button up).
--   full   A1 A2 A3 A4 (the lifejacket, close-ups, where the player stands) B (the run) C (the bounce) D1 D2 (the sky)
--   run    B C D1 D2          bounce   Cb D1 D2 (from pad 1)          jets   C2 D1 D2 (the islet's pad: the car lifts on its jets)
-- Nothing here touches an Instance: Vector3 / CFrame in, Vector3 / CFrame out (tools: fixes/stage_skydive3/checks/).
-- SKYDIVE 4 2026-11-27 (contract V4 section 6 "C" 4: [update 2 tree/map-expansion/contracts/V4_skydive_high_varied.md, report
-- reports/V4_C.md): THE SKY SHOTS FOR THE NEW HEIGHT (the apex at y 10,000, the cloud deck at Sky.DeckY; the cuts' lengths
-- in Intro.Cuts unchanged). D1 climbs THROUGH THE CLOUD DECK: the sky path is the same curve, run on a time warp
-- (SkydiveIntro.warpS) so the car takes N.DeckTime s through Sky.Band (the white-out reads as a cloud, not a flicker) at
-- N.DeckShare of D1, and once above it the lens lifts its aim over the car into open sky over the cloud sea. D2 and THE
-- HOLD look at plan.holdAt: Cam.Hold.at turned (SkydiveIntro.holdAim) toward the first sky ring under the apex (ctx.rings,
-- the controller's) as far as the car stays whole in the frame. The scenery (the deck, the clouds, the white, the rings)
-- is Controllers/SkydiveSkyController's: on while the film's camera is above Sky.Band.bottom.
--   SkydiveIntro.plan(cut, ctx) -> plan        ctx = { apex, facing, start?, set?, front? } (below, `plan`)
--   SkydiveIntro.shotAt(plan, t) -> shot, index, u
--   SkydiveIntro.car(plan, t) -> state         { cf (the car's ground frame: wheels on y = 0, -Z = the nose), centre, speed,
--                                               steer, boost, fly, shown }; past plan.length: the hold
--   SkydiveIntro.camera(plan, t) -> (CFrame, fov, Vector3 focus)    the master's lens (16:9; the controller fits it to the screen)
--   SkydiveIntro.squash(plan, t) -> (height, width)                   the bouncer's scale this frame (1, 1 = as built)
--   SkydiveIntro.standRoot(plan, t) -> CFrame                         the standing copy's root (cut "full", shots A)
--   SkydiveIntro.vest(plan, t, fk) -> (attach, world)                 where the standing copy's vest is (shots A), see `vest`
--   SkydiveIntro.linger(plan, s) -> CFrame                            the car flying on s s after the dive took over
--   SkydiveIntro.audio(plan, rows) -> film                            CineAudio's film table for this cut
--   SkydiveIntro.facing(pad) -> Vector3                               the hold's (and the dive's) flat way: Skydive.launchDir
-- Every number marked GUESS is the film's own pick, to be judged on screen.
local SkydiveConfig = require(script.Parent:WaitForChild("SkydiveConfig"))
local Skydive = require(script.Parent:WaitForChild("Skydive"))
local Clips = require(script.Parent:WaitForChild("SkydiveIntroClips"))

local SkydiveIntro = {}
SkydiveIntro.Clips = Clips

local K = SkydiveConfig
local I = K.Intro
local V3 = Vector3.new
local CF = CFrame.new
local RAD = math.rad
local exp = math.exp

local function smooth(x: number): number
	x = math.clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end
SkydiveIntro.smooth = smooth
local function lerp(a: number, b: number, x: number): number
	return a + (b - a) * x
end
-- cubic Hermite on [0, 1]: from p0 (tangent m0) to p1 (tangent m1), tangents in "per unit of s"
local function hermite(p0: any, m0: any, p1: any, m1: any, s: number): any
	local s2, s3 = s * s, s * s * s
	return p0 * (2 * s3 - 3 * s2 + 1) + m0 * (s3 - 2 * s2 + s) + p1 * (-2 * s3 + 3 * s2) + m1 * (s3 - s2)
end
local function hermiteD(p0: any, m0: any, p1: any, m1: any, s: number): any
	local s2 = s * s
	return p0 * (6 * s2 - 6 * s) + m0 * (3 * s2 - 4 * s + 1) + p1 * (-6 * s2 + 6 * s) + m1 * (3 * s2 - 2 * s)
end
local function flat(v: Vector3): Vector3
	local f = V3(v.X, 0, v.Z)
	return if f.Magnitude > 1e-4 then f.Unit else V3(0, 0, -1)
end

---------------------------------------------------------------------------------------------------------------------
-- THE NUMBERS (the map's from SkydiveConfig; the film's own marked GUESS)
---------------------------------------------------------------------------------------------------------------------
local STREET = K.World.Street -- the runway's top (420.4)
local RUN_X = K.World.Runway.x
local MAT = I.Bouncer.Mat -- the middle of the blue mat's top
SkydiveIntro.N = {
	CentreUp = 1.4, -- the car's centre over its ground frame (the Roadster: 4 tall)
	FrontAxle = 4.8, RearAxle = 5.0, -- (RoadsterGeometry ZF / ZR)
	MatNear = MAT.Z - 3.4, -- the mat's near (north) edge on the runway: the front wheels touch here (the mesh's mat x -19 .. -12)
	RunStart = K.Car.Runway.z, -- B: the run starts at the runway's head (the put-back spot)
	RunV0 = 15, RunV1 = 120, -- GUESS studs/s at B's first frame and at the mat (constant push between)
	RollTime = 1.05, -- Cb: s the car rolls from pad 1 onto the mat (the contact)
	Creep = 0.1, Sink = 0.32, Release = 0.5, -- s after the contact: the front climbs the mat's toe / sinks with the castle / leaves
	ClimbPitch = 18, SinkPitch = 10, ReleasePitch = 32, -- GUESS degrees nose up (the car pivots on its rear axle until it leaves)
	SinkCreep = 1.0, -- studs it creeps on while the castle gives
	RiseV = 260, RiseDecay = 0.35, Drift = 25, -- GUESS the throw: studs/s up at the release (dying away /s), studs/s back north
	FlipTo = 150, FlipRate = 2.4, -- GUESS the backflip: pitch it tends to (degrees, over the top) and how fast (1/s)
	LiftDelay = 0.5, LiftAcc = 50, -- C2: s before the jets lift the car off the islet pad; studs/s^2 up after
	ClimbMax = 55, -- degrees: the climb's nose-up limit in D1 (the car flies "along" its path up to this)
	HoverPitch = 12, -- degrees nose up of a car rising on its jets (the jets cut's climb)
	HoldDrop = 5, -- the hold car's ground frame this far under the apex (the dive's body appears at apex + 3, over its roof)
	-- the castle (SkydiveConfig.Intro.Bouncer.Squash = the height share lost at the deepest)
	SquashFrom = 0.1, SquashDeep = 0.32, SpringTop = 0.52, Wobble = 0.62, WobbleDecay = 4.2, Overshoot = 0.16, Bulge = 0.6,
	SquashEnd = 1.6,
	-- SKYDIVE 4: the climb through the cloud deck (D1)
	DeckShare = 0.58, -- where in D1 the car is at the deck (its share of D1)
	DeckTime = 0.4, -- s through Sky.Band (its 400 studs at 1,000 studs/s)
	-- the climb's last stretch comes up from BEHIND the hold (moving up and ApproachLean forward along the dive's way: the
	-- course's first rings lie ahead of and under the apex, and the islet's pad is ahead of it), its tangent ApproachK x the
	-- climb's length; the car stops at the hold all the same (the warp's pace is 0 there)
	ApproachLean = 0.35, ApproachK = 0.5,
}
local N = SkydiveIntro.N

-- SKYDIVE 4: the cloud deck and its white band (S's Sky block; defaults as contract V4 section 3)
local SKY: any = (type((K :: any).Sky) == "table" and (K :: any).Sky) or {}
local DECK_Y = tonumber(SKY.DeckY) or 3400
local BAND_TOP = (type(SKY.Band) == "table" and tonumber(SKY.Band.top)) or DECK_Y + 220
local BAND_BOT = (type(SKY.Band) == "table" and tonumber(SKY.Band.bottom)) or DECK_Y - 180
SkydiveIntro.Deck = { y = DECK_Y, top = BAND_TOP, bottom = BAND_BOT }

-- the shots: id -> { len, job } (the storyboard's words); D2's length is what the cut leaves (SkydiveConfig.Intro.Cuts)
SkydiveIntro.Shots = {
	A1 = { len = 2.2, job = "THE VEST: on the bonnet, the hand lifts it" },
	A2 = { len = 2.0, job = "ARMS THROUGH: it settles on the shoulders" },
	A3 = { len = 1.8, job = "THE STRAP: pulled tight, a click, a tug" },
	A4 = { len = 2.0, job = "READY: a nod, the turn to the door" },
	B = { len = 2.6, job = "THE RUN: beside the car, the bouncer ahead" },
	-- (C / Cb end about 1.05 s after the throw, cut on the action while the car is still big; D1 takes the rise from there)
	C = { len = 2.0, job = "THE BOUNCE: the castle squashes, throws it up" },
	Cb = { len = 2.6, job = "THE BOUNCE: from the pad onto the mat, thrown up" },
	C2 = { len = 1.6, job = "THE JETS: they light, the car lifts off" },
	D1 = { len = 2.4, job = "UP: from above, the ground falls away" },
	D2 = { len = 2.0, job = "THE TOP: it slows, hangs on its jets" },
}
SkydiveIntro.Order = {
	full = { "A1", "A2", "A3", "A4", "B", "C", "D1", "D2" },
	run = { "B", "C", "D1", "D2" },
	bounce = { "Cb", "D1", "D2" },
	jets = { "C2", "D1", "D2" },
}
SkydiveIntro.D2Min = 1.2 -- s: under this a cut's length leaves D2 too short (warned; D2 kept at this)

-- the vest (shots A): the grip point of its right shoulder strap in its own frame (the fitting frame: +Y = its open top, -Z =
-- its front), its lift onto the shoulders (HI) before it drops into place. GUESS: the template's straps were not seen.
SkydiveIntro.Vest = {
	Grip = V3(0.55, 0.95, -0.4),
	Hi = CF(0, 0.5, 0.1) * CFrame.Angles(RAD(8), 0, 0),
	DropUnder = 0.06, DropAt = 2.62, -- it overshoots under its place by this, at this
	Thick = 0.58, -- half its depth: the back's distance from its frame (it lies on its back on the bonnet)
}
-- the standing copy's place by the car in shots A: in the car's ground frame, in front of the nose's left corner, facing the
-- car (the bonnet before it, the driver's door to its right)
SkydiveIntro.BodyInCar = CF(-1.5, 0, -9.3) * CFrame.Angles(0, math.pi, 0)

-- the hold's (and the dive's) flat way: the dive starts "facing along Skydive.launchDir" (contract V3 3.4), which the server's
-- Skydive.courseDir gives for every cut (pad 1's launchDir: north-north-east); without it, launchDir of the cut's pad (a talk
-- has none: pad 1's, the runway the film's car is thrown from). The hand-over is a hard cut onto a body facing this way.
function SkydiveIntro.facing(pad: number?): Vector3
	local course = (Skydive :: any).courseDir
	local ok, dir
	if type(course) == "function" then
		ok, dir = pcall(course)
	else
		ok, dir = pcall(Skydive.launchDir, if type(pad) == "number" and K.Launch.Pads[pad] then pad else 1)
	end
	return if ok and typeof(dir) == "Vector3" then flat(dir) else V3(0, 0, -1)
end

---------------------------------------------------------------------------------------------------------------------
-- THE PLAN
---------------------------------------------------------------------------------------------------------------------
-- ctx = {
--   apex: Vector3          the hold's point (the server's "intro" apex; SkydiveConfig.Launch.Apex)
--   facing: Vector3        flat unit: the hold's heading (SkydiveIntro.facing(pad))
--   start: CFrame?         the car's ground frame at the film's first frame (cuts "bounce" / "jets": the real car on its pad)
--   set: {                 cut "full": the set by the player (the controller places it on the real ground)
--     car: CFrame          the car's ground frame there
--     body: CFrame         the standing copy's ground frame (feet on the ground, facing the car)
--     standY: number       its root's height over its soles
--     vestRest: CFrame     the vest lying on the bonnet (its pivot)
--     points: { vest, chest, waist, head }   world points the close-ups frame (the copy's own, by its joints)
--   }?
-- }
function SkydiveIntro.plan(cut: string, ctx: any): any
	local order = SkydiveIntro.Order[cut] or SkydiveIntro.Order.run
	local length = (I.Cuts :: any)[cut] or (I.Cuts :: any).run
	local shots, t = {}, 0
	local others = 0
	for _, id in order do
		if id ~= "D2" then
			others += SkydiveIntro.Shots[id].len
		end
	end
	local d2 = length - others
	local warnText = nil
	if d2 < SkydiveIntro.D2Min - 1e-6 then
		warnText = ("cut %s: SkydiveConfig.Intro.Cuts gives D2 %.2f s (< %.2f): kept at %.2f, the film runs %.2f s"):format(cut, d2, SkydiveIntro.D2Min, SkydiveIntro.D2Min, others + SkydiveIntro.D2Min)
		d2 = SkydiveIntro.D2Min
	end
	for i, id in order do
		local len = if id == "D2" then d2 else SkydiveIntro.Shots[id].len
		table.insert(shots, { id = id, index = i, t = t, len = len, job = SkydiveIntro.Shots[id].job })
		t += len
	end
	local plan: any = {
		cut = cut, shots = shots, length = t, warn = warnText, ctx = ctx,
		apex = ctx.apex or K.Launch.Apex, facing = flat(ctx.facing or V3(0, 0, -1)),
	}
	plan.rf = CFrame.lookAt(Vector3.zero, plan.facing) -- the hold's frame: its -Z along `facing`
	plan.holdCF = CF(plan.apex - V3(0, N.HoldDrop, 0)) * plan.rf -- the hold car's ground frame (before its sway)
	local byId = {}
	for _, s in shots do
		byId[s.id] = s
	end
	plan.byId = byId
	-- the events: when the car touches the mat (contact), leaves it (release), the sky shots begin (sky), the hold (top)
	local ev: any = { top = plan.length }
	local D1 = byId.D1
	ev.sky = D1.t
	if byId.B then
		local B, C = byId.B, byId.C
		local zEnd = N.RunStart + (N.RunV0 + N.RunV1) / 2 * B.len
		local zc = N.MatNear - N.FrontAxle
		ev.runFrom, ev.runZEnd = B.t, zEnd
		ev.contact = C.t + math.max(0, (zc - zEnd) / N.RunV1)
		ev.contactV = N.RunV1
		ev.seatStart = B.t
	elseif byId.Cb then
		ev.contact = byId.Cb.t + N.RollTime
		ev.seatStart = byId.Cb.t
	else
		ev.seatStart = byId.C2.t
	end
	if ev.contact then
		ev.release = ev.contact + N.Release
	end
	plan.ev = ev
	-- the bounce cut's roll: from where the real car stood (its heading toward the bouncer: nearly south) to the contact
	if byId.Cb then
		local s = ctx.start or CF(RUN_X, STREET, K.Launch.Pads[1].pos.Z) * CFrame.Angles(0, math.pi, 0)
		local p0 = V3(s.Position.X, STREET, s.Position.Z)
		local p1 = V3(RUN_X, STREET, N.MatNear - N.FrontAxle)
		local dist = (p1 - p0).Magnitude
		local look = flat(s.LookVector)
		if look:Dot(V3(0, 0, 1)) < 0.5 then
			look = V3(0, 0, 1) -- (a car that stood facing away is shown facing the bouncer: the black hides the turn)
		end
		plan.roll = { p0 = p0, p1 = p1, m0 = look * (0.3 * dist), m1 = V3(0, 0, 1) * (2 * dist), dist = dist }
		ev.contactV = 2 * dist / N.RollTime
	end
	-- the jets cut's start: the car on the islet pad
	if byId.C2 then
		local s = ctx.start or CF(K.Launch.Pads[2].pos) * CFrame.Angles(0, math.pi, 0)
		plan.pad = CF(s.Position) * CFrame.lookAt(Vector3.zero, flat(s.LookVector))
	end
	-- the state the sky shots start from (the end of C / Cb / C2), and their path to the hold
	local p0, v0, o0 = SkydiveIntro._groundEnd(plan)
	local hc = plan.holdCF * V3(0, N.CentreUp, 0)
	local LD = plan.length - D1.t
	plan.sky = { p0 = p0, m0 = v0 * LD, p1 = hc, m1 = Vector3.zero, len = LD, o0 = o0 }
	-- SKYDIVE 4: through the cloud deck at N.DeckShare of D1, N.DeckTime s inside the band (nil = the deck is not on the way)
	plan.sky.m1 = (V3(0, 1, 0) + plan.facing * N.ApproachLean).Unit * ((hc - p0).Magnitude * N.ApproachK)
	plan.warp = SkydiveIntro._warp(plan)
	if not plan.warp then
		plan.sky.m1 = Vector3.zero -- (no warp: SKYDIVE 3's curve, stopping by itself at the hold)
	end
	local sDeck = SkydiveIntro._sAtHeight(plan, DECK_Y)
	if sDeck then
		ev.deck = ev.sky + SkydiveIntro._uAtS(plan, sDeck)
	end
	-- the climb's attitude at D1's end: along the path (nose up at most ClimbMax), upright; a climb whose way over the ground
	-- is not the hold's (the islet's pad: the apex lies behind the car) rises on its jets instead, level, nose a little up
	local sEnd = (SkydiveIntro.warpS(plan, D1.len))
	local dir = hermiteD(p0, v0 * LD, hc, Vector3.zero, sEnd)
	dir = if dir.Magnitude > 1e-3 then dir.Unit else V3(0, 1, 0)
	local pitch = math.min(math.asin(math.clamp(dir.Y, -1, 1)), RAD(N.ClimbMax))
	if flat(dir):Dot(plan.facing) > 0.5 then
		plan.sky.o1 = CFrame.lookAt(Vector3.zero, flat(dir)) * CFrame.Angles(pitch, 0, 0)
	else
		plan.sky.o1 = plan.rf * CFrame.Angles(RAD(N.HoverPitch), 0, 0)
	end
	plan.seat = Clips.seat({ start = ev.seatStart, contact = ev.contact, release = ev.release, sky = ev.sky, top = ev.top })
	-- SKYDIVE 4: the hold's aim, turned toward the first sky rings under the apex while the car stays whole in the frame
	plan.holdAt = SkydiveIntro.holdAim(plan, ctx.rings)
	return plan
end

---------------------------------------------------------------------------------------------------------------------
-- SKYDIVE 4: THE SKY PATH'S TIME WARP (the same curve; the car slows through the cloud deck's band)
---------------------------------------------------------------------------------------------------------------------
-- the sky curve's height at s (0 .. 1)
local function skyY(plan: any, s: number): number
	local sk = plan.sky
	return hermite(sk.p0, sk.m0, sk.p1, sk.m1, s).Y
end
-- the s where the curve is at height y (it climbs all the way: a bisection), nil when it never is
function SkydiveIntro._sAtHeight(plan: any, y: number): number?
	if skyY(plan, 0) >= y or skyY(plan, 1) <= y then
		return nil
	end
	local lo, hi = 0, 1
	for _ = 1, 48 do
		local mid = (lo + hi) / 2
		if skyY(plan, mid) < y then
			lo = mid
		else
			hi = mid
		end
	end
	return (lo + hi) / 2
end
-- the warp: phase 1 (0 .. u1) eases from the curve's own pace (1 / len: the throw's speed carried) down to the band's;
-- phase 2 (u1 .. u2) through the band at a constant pace; phase 3 (u2 .. len) up to the apex (where the curve stops anyway)
function SkydiveIntro._warp(plan: any): any
	local sb = SkydiveIntro._sAtHeight(plan, BAND_BOT)
	local st = SkydiveIntro._sAtHeight(plan, BAND_TOP)
	if not sb or not st or st <= sb then
		return nil
	end
	local LD = plan.sky.len
	local D1 = plan.byId.D1
	local uc = D1.len * N.DeckShare
	local W = N.DeckTime
	local u1, u2 = uc - W / 2, uc + W / 2
	if u1 < 0.3 or u2 > LD - 0.8 then
		return nil
	end
	return { u1 = u1, u2 = u2, sb = sb, st = st, k = (st - sb) / W, m = 1 / LD, len = LD }
end
-- s along the sky curve u s after the sky shots began, and ds / du
function SkydiveIntro.warpS(plan: any, u: number): (number, number)
	local LD = plan.sky.len
	local w = plan.warp
	if not w then
		if u <= 0 or u >= LD then
			return math.clamp(u / LD, 0, 1), if u <= 0 then 1 / LD else 0
		end
		return u / LD, 1 / LD
	end
	if u <= 0 then
		return 0, w.m
	elseif u >= LD then
		return 1, 0
	elseif u <= w.u1 then
		local h = w.u1
		local x = u / h
		return hermite(0, w.m * h, w.sb, w.k * h, x), hermiteD(0, w.m * h, w.sb, w.k * h, x) / h
	elseif u <= w.u2 then
		return w.sb + w.k * (u - w.u1), w.k
	end
	local h = LD - w.u2
	local x = (u - w.u2) / h
	return hermite(w.st, w.k * h, 1, 0, x), hermiteD(w.st, w.k * h, 1, 0, x) / h -- (pace 0 at the hold: the car stops there)
end
-- the u (s after the sky shots began) where the warp is at s
function SkydiveIntro._uAtS(plan: any, s: number): number
	local lo, hi = 0, plan.sky.len
	for _ = 1, 48 do
		local mid = (lo + hi) / 2
		if (SkydiveIntro.warpS(plan, mid)) < s then
			lo = mid
		else
			hi = mid
		end
	end
	return (lo + hi) / 2
end

function SkydiveIntro.shotAt(plan: any, t: number): (any, number, number)
	local shots = plan.shots
	for i = #shots, 1, -1 do
		if t >= shots[i].t then
			return shots[i], i, t - shots[i].t
		end
	end
	return shots[1], 1, t - shots[1].t
end

---------------------------------------------------------------------------------------------------------------------
-- THE CAR
---------------------------------------------------------------------------------------------------------------------
local SOUTH = CFrame.Angles(0, math.pi, 0) -- facing +Z: down the runway toward the bouncer

-- on the runway, the rear axle on the deck at z, pitched nose up about it
local function onRear(zRear: number, pitchDeg: number): CFrame
	return CF(RUN_X, STREET, zRear) * SOUTH * CFrame.Angles(RAD(pitchDeg), 0, 0) * CF(0, 0, -N.RearAxle)
end

-- after the contact (s s on): the creep, the sink, the spring; then the throw (a backflip)
local function bounceState(plan: any, s: number): (CFrame, Vector3)
	local ev = plan.ev
	local vc = ev.contactV or N.RunV1
	local zc = N.MatNear - N.FrontAxle
	local stop = zc + vc * N.Creep / 2 -- (decelerating to rest over Creep)
	if s < N.Release then
		local z, pitch
		if s < N.Creep then
			z = zc + vc * s - vc / (2 * N.Creep) * s * s
			pitch = N.ClimbPitch * smooth(s / N.Creep)
		elseif s < N.Sink then
			local x = (s - N.Creep) / (N.Sink - N.Creep)
			z = stop + N.SinkCreep * smooth(x)
			pitch = lerp(N.ClimbPitch, N.SinkPitch, smooth(x))
		else
			-- the spring: the nose kicked up, ending at the backflip's own rate
			local d = N.Release - N.Sink
			local x = (s - N.Sink) / d
			z = stop + N.SinkCreep
			local rate = N.FlipRate * (N.FlipTo - N.ReleasePitch) -- deg/s at the release
			pitch = hermite(N.SinkPitch, 0, N.ReleasePitch, rate * d, x)
		end
		local cf = onRear(z - N.RearAxle, pitch)
		local v = V3(0, 0, if s < N.Creep then vc * (1 - s / N.Creep) else 0)
		return cf, v
	end
	-- the throw: the centre up (dying away), back north a little; the nose over the top
	local release = onRear(stop + N.SinkCreep - N.RearAxle, N.ReleasePitch)
	local c0 = release * V3(0, N.CentreUp, 0)
	local tau = s - N.Release
	local up = N.RiseV / N.RiseDecay * (1 - exp(-N.RiseDecay * tau))
	local centre = c0 + V3(0, up, -N.Drift * tau)
	local pitch = N.ReleasePitch + (N.FlipTo - N.ReleasePitch) * (1 - exp(-N.FlipRate * tau))
	local cf = CF(centre) * SOUTH * CFrame.Angles(RAD(pitch), 0, 0) * CF(0, -N.CentreUp, 0)
	return cf, V3(0, N.RiseV * exp(-N.RiseDecay * tau), -N.Drift)
end

-- the ground shots' car at film time t (before the sky shots): ground frame, velocity
function SkydiveIntro._ground(plan: any, t: number): (CFrame, Vector3)
	local ev, by = plan.ev, plan.byId
	if by.C2 then
		local C2 = by.C2
		local u = t - C2.t
		local pad: CFrame = plan.pad
		local lift = math.max(0, u - N.LiftDelay)
		local up = 0.5 * N.LiftAcc * lift * lift
		-- the heading turns from the pad's to the hold's as it rises
		local y0 = math.atan2(-pad.LookVector.X, -pad.LookVector.Z)
		local y1 = math.atan2(-plan.facing.X, -plan.facing.Z)
		local dy = (y1 - y0 + math.pi) % (2 * math.pi) - math.pi
		local yaw = y0 + dy * smooth((u - 0.9) / math.max(0.1, C2.len - 0.9))
		local bob = if u < N.LiftDelay then 0.08 * math.sin(u / N.LiftDelay * math.pi) else 0
		local cf = CF(pad.Position + V3(0, up + bob, 0)) * CFrame.Angles(0, yaw, 0)
		return cf, V3(0, N.LiftAcc * lift, 0)
	end
	if ev.contact and t >= ev.contact then
		local s = t - ev.contact
		local cf = bounceState(plan, s)
		if s < N.Release then
			-- (pivoting on its rear axle: the centre's velocity from its path, not just the creep)
			local h = 1e-3
			local a = bounceState(plan, math.max(0, s - h)) * V3(0, N.CentreUp, 0)
			local b = bounceState(plan, s + h) * V3(0, N.CentreUp, 0)
			return cf, (b - a) / (s + h - math.max(0, s - h))
		end
		return bounceState(plan, s)
	end
	if by.Cb then
		local r = plan.roll
		local x = math.clamp((t - by.Cb.t) / N.RollTime, 0, 1)
		local p = hermite(r.p0, r.m0, r.p1, r.m1, x)
		local d = hermiteD(r.p0, r.m0, r.p1, r.m1, x)
		local look = if d.Magnitude > 1e-3 then flat(d) else flat(r.m0)
		return CF(p) * CFrame.lookAt(Vector3.zero, look), d / N.RollTime
	end
	-- the run: B's push from RunV0 to RunV1, then on at RunV1 to the mat
	local B = by.B
	local u = math.max(0, t - B.t)
	local z, v
	if u <= B.len then
		local a = (N.RunV1 - N.RunV0) / B.len
		z = N.RunStart + N.RunV0 * u + 0.5 * a * u * u
		v = N.RunV0 + a * u
	else
		z = ev.runZEnd + N.RunV1 * (u - B.len)
		v = N.RunV1
	end
	return CF(RUN_X, STREET, z) * SOUTH, V3(0, 0, v)
end

-- the sky shots start from the ground shots' last frame: its centre, velocity and attitude
function SkydiveIntro._groundEnd(plan: any): (Vector3, Vector3, CFrame)
	local t = plan.byId.D1.t
	local cf, v = SkydiveIntro._ground(plan, t)
	return cf * V3(0, N.CentreUp, 0), v, cf.Rotation
end

-- the car at film time t
function SkydiveIntro.car(plan: any, t: number): any
	local ev, by = plan.ev, plan.byId
	if t >= plan.length then
		local cf = SkydiveIntro.holdCar(plan, t - plan.length)
		return { cf = cf, centre = cf * V3(0, N.CentreUp, 0), speed = 0, vel = Vector3.zero, steer = 0, boost = false, fly = true, shown = true }
	end
	if t < ev.sky then
		if by.A1 and t < by.B.t then
			-- the lifejacket: the car parked by the player (the set)
			local set = plan.ctx.set
			local cf = if set then set.car else CF(0, -500, 0)
			return { cf = cf, centre = cf * V3(0, N.CentreUp, 0), speed = 0, vel = Vector3.zero, steer = 0, boost = false, fly = false, shown = set ~= nil }
		end
		local cf, v = SkydiveIntro._ground(plan, t)
		local speed = v:Dot(cf.LookVector)
		local boost = by.B ~= nil and t >= by.B.t + 0.15 and t < by.B.t + by.B.len - 0.5
		local fly = by.C2 ~= nil and t >= by.C2.t + 0.3
		return { cf = cf, centre = cf * V3(0, N.CentreUp, 0), speed = speed, vel = v, steer = 0, boost = boost, fly = fly, shown = true }
	end
	-- the sky: one path from the ground shots' end to the hold, the attitude eased through the climb to level
	local sk = plan.sky
	local x, dx = SkydiveIntro.warpS(plan, t - ev.sky) -- (SKYDIVE 4: on the warp; was (t - ev.sky) / sk.len)
	local centre = hermite(sk.p0, sk.m0, sk.p1, sk.m1, x)
	local vel = hermiteD(sk.p0, sk.m0, sk.p1, sk.m1, x) * dx
	local D1, D2 = by.D1, by.D2
	local rot: CFrame
	if t < D2.t then
		rot = sk.o0:Lerp(sk.o1, smooth((t - D1.t) / D1.len))
	else
		rot = sk.o1:Lerp(plan.rf, smooth((t - D2.t) / D2.len))
	end
	local cf = CF(centre) * rot * CF(0, -N.CentreUp, 0)
	return {
		cf = cf, centre = centre, speed = vel.Magnitude, vel = vel, steer = 0,
		boost = t < D2.t + 0.15, -- BOOST rockets it up, off as it slows
		fly = t >= D2.t + 0.2, -- the jets hold it at the top
		shown = true,
	}
end

-- the hold: hanging on its jets at the apex, a slow sway and bob (h = s since the hold began; eased in from 0)
function SkydiveIntro.holdCar(plan: any, h: number): CFrame
	local inK = smooth(h / 1.5)
	local bob = 0.55 * math.sin(h * 2 * math.pi / 2.3) * inK
	local roll = RAD(2.4) * math.sin(h * 2 * math.pi / 3.1 + 0.6) * inK
	local pitch = RAD(1.4) * math.sin(h * 2 * math.pi / 2.7 + 1.9) * inK
	local base: CFrame = plan.holdCF
	local c = base * V3(0, N.CentreUp, 0)
	return CF(c + V3(0, bob, 0)) * base.Rotation * CFrame.Angles(pitch, 0, roll) * CF(0, -N.CentreUp, 0)
end

-- the car flying on after the dive took over (s s since): faster along the hold's way, a little up; the controller fades it
function SkydiveIntro.linger(plan: any, from: CFrame, s: number): CFrame
	local along = 30 * s + 30 * s * s
	return from + plan.facing * along + V3(0, 12 * s, 0)
end
SkydiveIntro.LingerTime = 1.0

---------------------------------------------------------------------------------------------------------------------
-- THE BOUNCER
---------------------------------------------------------------------------------------------------------------------
-- (height, width) scale of the castle at film time t: squashed by the car, sprung back past its size, a wobble, still again
function SkydiveIntro.squash(plan: any, t: number): (number, number)
	local c = plan.ev.contact
	if not c then
		return 1, 1
	end
	local s = t - c
	local deep = 1 - (I.Bouncer.Squash or 0.45)
	local k = 1
	if s < N.SquashFrom then
		k = 1 - 0.04 * smooth(s / N.SquashFrom) * (if s >= 0 then 1 else 0)
	elseif s < N.SquashDeep then
		local x = (s - N.SquashFrom) / (N.SquashDeep - N.SquashFrom)
		k = lerp(0.96, deep, 1 - (1 - x) * (1 - x))
	elseif s < N.SpringTop then
		k = lerp(deep, 1 + N.Overshoot, smooth((s - N.SquashDeep) / (N.SpringTop - N.SquashDeep)))
	elseif s < N.SquashEnd then
		local w = s - N.SpringTop
		k = 1 + N.Overshoot * exp(-N.WobbleDecay * w) * math.cos(2 * math.pi * w / N.Wobble)
	end
	if s < 0 then
		k = 1
	end
	local wdt = if k < 1 then 1 + N.Bulge * (1 - k) * 0.5 else 1 - 0.3 * (k - 1)
	return k, wdt
end

---------------------------------------------------------------------------------------------------------------------
-- THE STANDING COPY AND ITS VEST (cut "full", shots A)
---------------------------------------------------------------------------------------------------------------------
local function sampleYaw(t: number): number
	local keys = Clips.VestYaw
	if t <= keys[1][1] then
		return keys[1][2]
	end
	for i = 2, #keys do
		local b = keys[i]
		if t <= b[1] then
			local a = keys[i - 1]
			return lerp(a[2], b[2], smooth((t - a[1]) / math.max(1e-4, b[1] - a[1])))
		end
	end
	return keys[#keys][2]
end

function SkydiveIntro.standRoot(plan: any, t: number): CFrame
	local set = plan.ctx.set
	if not set then
		return CF(0, -500, 0)
	end
	return set.body * CFrame.Angles(0, RAD(sampleYaw(t)), 0) * CF(0, set.standY or 3, 0)
end

-- the vest's lying frame on the bonnet: its back on the surface (normal n), its top toward the body, its right the body's right;
-- placed so its grip point is at `grip` (the copy's right hand at the grab)
function SkydiveIntro.vestRest(body: CFrame, grip: Vector3, n: Vector3, scale: number): CFrame
	local zv = -n.Unit
	local toBody = body.LookVector * -1 -- (the body faces the car: back toward the body is its -LookVector)
	local yv = (toBody - n.Unit * toBody:Dot(n.Unit))
	yv = if yv.Magnitude > 1e-3 then yv.Unit else body.LookVector * -1
	local xv = yv:Cross(zv)
	local rot = CFrame.fromMatrix(Vector3.zero, xv, yv, zv)
	return CF(grip - rot * (SkydiveIntro.Vest.Grip * scale)) * rot
end

-- Where the vest is at film time t (shots A). fk(t) -> { grip: CFrame (the right hand's grip point frame), hand: CFrame (the
-- RightHand part), ut: CFrame (the UpperTorso) } of the standing copy at that time, by its own joints. Returns the part to hold
-- it ("car" | "hand" | "torso") and its pivot's world frame.
function SkydiveIntro.vest(plan: any, t: number, fk: (number) -> any, scale: number): (string, CFrame)
	local set = plan.ctx.set
	local T = Clips.Times
	local V = SkydiveIntro.Vest
	local rest: CFrame = set.vestRest
	if t < T.Lift then
		return "car", rest
	end
	local gripK = V.Grip * scale
	-- in the right hand: its grip point stays in the hand, it turns from lying to hanging upright in front of the body (the
	-- body's own frame: its front away from the body, its open top up) as it is lifted, whatever the wrist does
	local function carried(at: number): CFrame
		local f = fk(at)
		local rot = rest.Rotation:Lerp(set.body.Rotation, smooth((at - T.Lift) / (T.Hang - T.Lift)))
		return CF(f.grip.Position - rot * gripK) * rot
	end
	if t < T.Both then
		return "hand", carried(t)
	end
	local f = fk(t)
	local on = f.ut * V.Hi
	if t < T.On then
		local e = smooth((t - T.Both) / (T.On - T.Both))
		return "torso", carried(t):Lerp(on, e)
	end
	if t < T.Settled then
		-- drops into place, a little under it, back
		local x = (t - T.On) / (T.Settled - T.On)
		local hi = V.Hi
		local y: number
		local at = (V.DropAt - T.On) / (T.Settled - T.On)
		if x < at then
			y = lerp(hi.Position.Y, -V.DropUnder, smooth(x / at))
		else
			y = lerp(-V.DropUnder, 0, smooth((x - at) / (1 - at)))
		end
		local e = smooth(x)
		local rot = hi.Rotation:Lerp(CFrame.identity, e)
		return "torso", f.ut * CF(0, y, hi.Position.Z * (1 - e)) * rot
	end
	-- worn: the tugs pull it down a hair and let go
	local dy = 0
	for _, tug in T.Tugs do
		local s = t - tug[1]
		if s >= -0.08 and s < 0.25 then
			dy -= tug[2] * (if s < 0 then smooth((s + 0.08) / 0.08) else 1 - smooth(s / 0.25))
		end
	end
	return "torso", f.ut * CF(0, dy, 0)
end

---------------------------------------------------------------------------------------------------------------------
-- THE CAMERA (the master's lens: 16:9; the controller's screen fit narrows it for wider screens' thinner bars)
---------------------------------------------------------------------------------------------------------------------
-- spherical (radius, azimuth about Y, elevation) of an offset in the hold frame, and back
local function toSph(v: Vector3): (number, number, number)
	local r = v.Magnitude
	return r, math.atan2(v.X, v.Z), math.asin(math.clamp(v.Y / math.max(r, 1e-6), -1, 1))
end
local function fromSph(r: number, az: number, el: number): Vector3
	return V3(r * math.cos(el) * math.sin(az), r * math.sin(el), r * math.cos(el) * math.cos(az))
end
-- a look-at point no higher than maxEl degrees over the eye
local function capEl(eye: Vector3, at: Vector3, maxEl: number): Vector3
	local d = at - eye
	local f = V3(d.X, 0, d.Z)
	local h = math.max(f.Magnitude, 1e-3)
	local el = math.atan2(d.Y, h)
	if el <= RAD(maxEl) then
		return at
	end
	return eye + f.Unit * 10 + V3(0, 10 * math.tan(RAD(maxEl)), 0)
end

SkydiveIntro.Cam = {
	-- A: offsets from the copy's own points (A1 in the car's frame from the vest; A2 .. A4 in the body's frame), FOV, drift
	A1 = { eye = V3(2.4, 2.6, 0.9), at = V3(-0.2, 0.15, -0.35), fov = 40, push = 0.12 },
	A2 = { eye = V3(0.35, 0.5, -3.6), at = V3(0, 0.75, 0), fov = 48, drift = V3(0.15, 0, 0) },
	A3 = { eye = V3(0.45, 0.25, -1.55), at = V3(0, 0, 0), fov = 42, drift = V3(-0.1, 0, 0.1) },
	A4 = { eye = V3(-0.55, 0.05, -2.55), at = V3(0, -0.1, 0), fov = 46, drift = V3(0, 0.05, 0.12) },
	-- B: in the car's frame, low beside it on the driver's side, a little behind, looking ahead across its bonnet down the
	-- runway: the driver in the right half, the bouncer ahead in the left; the lens gains on the car a little
	B = { eye0 = V3(-9.5, 2.8, 6.0), eye1 = V3(-9.0, 2.5, 5.0), at = V3(3.5, 2.2, -16), fov = 58 },
	-- C / Cb: side-on from the east at the runway's end: led onto the arriving car (lead), on the mat at the contact, tilting
	-- up after the car as it is thrown (lag s behind it, at most maxEl degrees up)
	C = { eye = V3(2047, 425.5, 5349), at = V3(2000, 424.2, 5357.5), fov = 52, fovUp = 58, lag = 0.05, follow = 0.2, maxEl = 68, lead = 0.5 },
	-- C2: low beside the car on the islet pad (its frame), tilting up after it
	C2 = { eye = V3(-19, 2.6, -7), fov = 50, fovUp = 56, lag = 0.12, maxEl = 62 },
	-- D1: above and behind the climbing car (the hold frame), looking down past it at the ground below
	D1 = { eye = V3(4, 14, 20), down = 6, fov = 70,
		-- SKYDIVE 4: through the deck, the aim lifts (upDelay s after the deck, over upTime s) to `after` (the hold frame, from
		-- the car's centre): over the car into open sky, the cloud sea below
		after = V3(0, -4, -26), upDelay = 0.12, upTime = 0.6 },
	-- D2: from its right side round to behind and above it (= the hold's lens)
	D2 = { eye0 = V3(22, 3, 2), fov0 = 60 },
	Hold = { eye = V3(3, 15, 20), at = V3(0, -12, -8), fov = 66 }, -- (the car in the frame's upper middle, the sea below it)
}
local CAM = SkydiveIntro.Cam

function SkydiveIntro.camera(plan: any, t: number): (CFrame, number, Vector3)
	if t >= plan.length then
		return SkydiveIntro.holdCam(plan, t - plan.length)
	end
	local shot, _, u = SkydiveIntro.shotAt(plan, t)
	local id = shot.id
	local eye: Vector3, at: Vector3, fov: number
	local set = plan.ctx.set
	if string.sub(id, 1, 1) == "A" and set then
		local c = CAM[id]
		local P = set.points
		local x = smooth(u / shot.len)
		if id == "A1" then
			local off = set.car:VectorToWorldSpace(c.eye) * (1 - c.push * x)
			at = P.vest + set.car:VectorToWorldSpace(c.at)
			eye = P.vest + off
		else
			local base = if id == "A2" then P.chest elseif id == "A3" then P.waist else P.head
			eye = base + set.body:VectorToWorldSpace(c.eye + c.drift * x)
			at = base + c.at
		end
		fov = c.fov
	elseif id == "B" then
		local c = CAM.B
		local car = SkydiveIntro._ground(plan, t)
		local e = c.eye0:Lerp(c.eye1, smooth(u / shot.len))
		eye = car * e
		at = car * c.at
		-- the runway's rumble on the lens, hardly there
		eye += car.RightVector * (0.025 * math.sin(t * 57)) + V3(0, 0.02 * math.sin(t * 71 + 1), 0)
		fov = c.fov
	elseif id == "C" or id == "Cb" then
		local c = CAM.C
		eye = c.eye
		local ev = plan.ev
		local rel = ev.release
		local aim = c.at
		if t < ev.contact then
			-- led onto the car as it arrives, the mat by the contact
			local now = SkydiveIntro._ground(plan, t) * V3(0, N.CentreUp, 0)
			aim = c.at:Lerp(now, c.lead * (1 - smooth((t - shot.t) / math.max(0.05, ev.contact - shot.t))))
		end
		local w = smooth((t - rel) / c.follow)
		local carAt = SkydiveIntro._ground(plan, math.max(rel, t - c.lag)) * V3(0, N.CentreUp, 0)
		at = capEl(eye, aim:Lerp(carAt, w), c.maxEl)
		fov = lerp(c.fov, c.fovUp, smooth((t - rel) / 1.0))
	elseif id == "C2" then
		local c = CAM.C2
		local pad: CFrame = plan.pad
		eye = pad * c.eye
		local carAt = SkydiveIntro._ground(plan, math.max(shot.t, t - c.lag)) * V3(0, N.CentreUp, 0)
		at = capEl(eye, carAt, c.maxEl)
		fov = lerp(c.fov, c.fovUp, smooth((u - N.LiftDelay) / 1.4))
	elseif id == "D1" then
		local c = CAM.D1
		local st = SkydiveIntro.car(plan, t)
		eye = st.centre + plan.rf:VectorToWorldSpace(c.eye)
		at = st.centre - V3(0, c.down, 0)
		-- SKYDIVE 4: above the cloud deck the lens looks up over the car (open sky; the cloud sea under it)
		local dk = plan.ev.deck
		if dk then
			local x = smooth((t - dk - c.upDelay) / c.upTime)
			if x > 0 then
				at = at:Lerp(st.centre + plan.rf:VectorToWorldSpace(c.after), x)
			end
		end
		fov = c.fov
	else -- D2: round from the side to the hold's lens
		local st = SkydiveIntro.car(plan, t)
		local x = smooth(u / shot.len)
		local r0, a0, e0 = toSph(CAM.D2.eye0)
		local r1, a1, e1 = toSph(CAM.Hold.eye)
		local off = fromSph(lerp(r0, r1, x), lerp(a0, a1, x), lerp(e0, e1, x))
		eye = st.centre + plan.rf:VectorToWorldSpace(off)
		at = st.centre + plan.rf:VectorToWorldSpace((plan.holdAt or CAM.Hold.at) * x)
		fov = lerp(CAM.D2.fov0, CAM.Hold.fov, x)
	end
	return CFrame.lookAt(eye, at), fov, at
end

-- the hold's lens: behind and above the car, looking down past it; a slow drift (eased in from the hold's first frame)
function SkydiveIntro.holdCam(plan: any, h: number): (CFrame, number, Vector3)
	local c = CAM.Hold
	local inK = smooth(h / 2)
	local drift = V3(1.6 * math.sin(h * 2 * math.pi / 9.0), 0.8 * math.sin(h * 2 * math.pi / 7.0 + 0.7), 1.2 * math.sin(h * 2 * math.pi / 11.0 + 1.3)) * inK
	local hc = plan.holdCF * V3(0, N.CentreUp, 0)
	local eye = hc + plan.rf:VectorToWorldSpace(c.eye + drift)
	local at = hc + plan.rf:VectorToWorldSpace(plan.holdAt or c.at)
	return CFrame.lookAt(eye, at), c.fov + 1.2 * math.sin(h * 2 * math.pi / 8.0) * inK, at
end

-- SKYDIVE 4: the hold's aim (the hold frame, from the car's centre): Cam.Hold.at turned toward points[1] (the first sky
-- ring under the apex, world) by the least that brings it inside 0.8 of the frame, never so far that a corner of the car's
-- box leaves 0.97 of it (then as far as the car allows). No points = Cam.Hold.at.
local CAR_HALF = V3(3.9, 2.15, 8.1)
function SkydiveIntro.holdAim(plan: any, points: any): Vector3
	local c = CAM.Hold
	if type(points) ~= "table" or typeof(points[1]) ~= "Vector3" then
		return c.at
	end
	local hc = plan.holdCF * V3(0, N.CentreUp, 0)
	local E: Vector3 = c.eye
	local dist = (c.at - E).Magnitude
	local D0 = (c.at - E).Unit
	local target = plan.rf:VectorToObjectSpace(points[1] - hc)
	local R = (target - E).Unit
	local tanV = math.tan(RAD(c.fov) / 2)
	local tanH = tanV * 16 / 9
	local function fits(aim: Vector3, p: Vector3, k: number): boolean
		local l = CFrame.lookAt(E, aim):PointToObjectSpace(p)
		local depth = -l.Z
		return depth > 0 and math.abs(l.Y / depth) <= tanV * k and math.abs(l.X / depth) <= tanH * k
	end
	local best = c.at
	for i = 0, 24 do
		local dir = D0:Lerp(R, i / 24)
		if dir.Magnitude < 1e-4 then
			break
		end
		local aim = E + dir.Unit * dist
		local whole = true
		for _, sx in { -1, 1 } do
			for _, sy in { -1, 1 } do
				for _, sz in { -1, 1 } do
					if not fits(aim, V3(sx * CAR_HALF.X, sy * CAR_HALF.Y, sz * CAR_HALF.Z), 0.97) then
						whole = false
					end
				end
			end
		end
		if not whole then
			break
		end
		best = aim
		if fits(aim, target, 0.8) then
			break
		end
	end
	return best
end

---------------------------------------------------------------------------------------------------------------------
-- SOUND: CineAudio's film table (the game's own sounds: Shared/AdminAbuse/Config.CineSounds rows, no new id)
---------------------------------------------------------------------------------------------------------------------
-- rows: CineSounds; a few are looped here (the FLY hum) and levelled for this film (GUESS: nobody has heard the mix)
SkydiveIntro.SoundRows = {
	air = { from = "air", volume = 1.6 }, road = { from = "road" }, wind = { from = "wind" }, jet = { from = "jet" },
	jets = { from = "jets", loop = true }, weightless = { from = "weightless" },
	cloth = { from = "cloth" }, beep = { from = "beep", volume = 3.2 }, phoneClick = { from = "phoneClick" },
	leather = { from = "leather" }, step1 = { from = "step1" }, heel = { from = "heel" },
	chirp = { from = "chirp" }, pedal = { from = "pedal" }, flame = { from = "flame" }, elecPass = { from = "elecPass" },
	landingLow = { from = "landingLow" }, thud = { from = "thud" }, springs = { from = "springs" }, sub = { from = "sub" },
	whooshBig = { from = "whooshBig" }, jetRise = { from = "jetRise" }, thruster = { from = "thruster" },
	whine = { from = "whine" }, blowoff = { from = "blowoff" }, flameBy = { from = "flameBy" },
}
SkydiveIntro.Loops = { "engine", "engineIn", "sirenFar", "air", "road", "wind", "jet", "jets", "weightless" }

-- each shot's loop levels { name = level or { { u, level }, ... } } (u = s into the shot)
local function mixFor(plan: any, shot: any): { [string]: any }
	local id = shot.id
	local ev = plan.ev
	if string.sub(id, 1, 1) == "A" then
		return { air = 0.5 }
	elseif id == "B" then
		return { engine = { { 0, 0.7 }, { shot.len, 1 } }, road = { { 0, 0.6 }, { shot.len, 1 } }, wind = 0.25, air = 0.2 }
	elseif id == "C" or id == "Cb" then
		local c = ev.contact - shot.t
		return {
			engine = { { 0, if id == "C" then 1 else 0.5 }, { c, if id == "C" then 1 else 0.6 }, { c + 0.15, 0.25 }, { c + 1.2, 0 } },
			road = { { 0, if id == "C" then 1 else 0.3 }, { c, if id == "C" then 1 else 0.3 }, { c + 0.1, 0 } },
			wind = { { 0, 0.2 }, { c + 0.5, 0.2 }, { c + 1.5, 0.7 } },
		}
	elseif id == "C2" then
		return { jets = { { 0, 0 }, { 0.3, 0.5 }, { shot.len, 1 } }, engine = 0.3, wind = { { 0, 0.1 }, { shot.len, 0.5 } } }
	elseif id == "D1" then
		return { wind = 1, jet = { { 0, 0.4 }, { shot.len, 0.9 } }, jets = if plan.byId.C2 then { { 0, 1 }, { 0.4, 0 } } else 0 }
	elseif id == "D2" then
		return { wind = { { 0, 0.9 }, { shot.len, 0.3 } }, jet = { { 0, 0.8 }, { shot.len, 0.2 } }, jets = { { 0, 0 }, { 0.4, 0.9 } }, weightless = { { 0, 0 }, { shot.len, 0.6 } } }
	end
	return {}
end
SkydiveIntro.HoldMix = { jets = 0.6, weightless = 0.6, wind = 0.25 }

-- one-shots: { film s, row name, level?, pitch? }
local function cuesFor(plan: any): { any }
	local out = {}
	local by, ev = plan.byId, plan.ev
	local function add(t: number?, name: string, vol: number?, pitch: number?)
		if t and t >= 0 then
			table.insert(out, { t, name, vol, pitch })
		end
	end
	if by.A1 then
		local T = Clips.Times
		add(T.Grab + 0.02, "cloth", 0.9)
		add(T.Both, "cloth", 0.7)
		add(T.On + 0.05, "cloth", 1)
		add(T.Settled - 0.12, "cloth", 0.8)
		add(T.Tugs[1][1], "leather", 0.7)
		add(T.Click, "beep")
		add(T.Click, "phoneClick")
		add(T.Tugs[2][1] - 0.02, "leather", 0.9)
		add(T.Tugs[3][1], "cloth", 0.6)
		add(T.TurnFrom + 0.25, "step1", 0.8)
		add(T.TurnFrom + 0.48, "heel", 0.7)
	end
	if by.B then
		add(by.B.t + 0.03, "chirp")
		add(by.B.t + 0.15, "flame")
		add(by.B.t + 1.55, "elecPass", 0.8)
	end
	if by.Cb then
		add(by.Cb.t + 0.05, "pedal")
		add(by.Cb.t + 0.15, "chirp", 0.6)
	end
	if ev.contact then
		add(ev.contact, "landingLow", 1.2)
		add(ev.contact, "thud", 0.9)
		add(ev.contact + 0.12, "springs")
		add(ev.contact + N.SquashDeep, "sub")
		add(ev.release - 0.05, "whooshBig")
		add(ev.release + 0.2, "jetRise")
	end
	if by.C2 then
		add(by.C2.t, "whine")
		add(by.C2.t + 0.3, "thruster")
		add(by.C2.t + N.LiftDelay + 0.2, "jetRise")
		add(by.C2.t + 1.0, "flameBy", 0.6)
	end
	add(by.D1.t + 0.05, "flame")
	add(by.D1.t + 0.05, "thruster", 0.6)
	add(by.D2.t + 0.05, "blowoff")
	add(by.D2.t + 0.25, "thruster")
	table.sort(out, function(a, b)
		return a[1] < b[1]
	end)
	return out
end

-- CineAudio's film table for this cut (rows = Shared/AdminAbuse/Config.CineSounds). A row it lacks is left out.
function SkydiveIntro.audio(plan: any, rows: { [string]: any }): any
	local sounds = {}
	for name, spec in SkydiveIntro.SoundRows do
		local base = rows[spec.from]
		if type(base) == "table" and type(base.id) == "string" then
			local row = table.clone(base)
			if spec.volume then
				row.volume = spec.volume
			end
			if spec.loop then
				row.loop = true
			end
			sounds[name] = row
		end
	end
	local cues = {}
	for _, c in cuesFor(plan) do
		if sounds[c[2]] then
			table.insert(cues, c)
		end
	end
	local loops = {}
	for _, name in SkydiveIntro.Loops do
		if name == "engine" or name == "engineIn" or name == "sirenFar" or sounds[name] then
			table.insert(loops, name)
		end
	end
	local film = {
		name = "SkydiveIntro", Rate = 1, Sounds = sounds, Voices = {}, Loops = loops,
		Levels = { engine = 1.4, engineIn = 1.2, sirenFar = 0 },
		Shots = { Cues = cues, Steps = {}, Voices = {}, Length = plan.length },
	}
	-- each shot as CineAudio reads one: its start, its mix, outside
	plan.audioShots = {}
	for _, s in plan.shots do
		plan.audioShots[s.index] = { t = s.t, id = s.id, mix = mixFor(plan, s), kind = "EXT" }
	end
	plan.audioHold = { t = plan.length, id = "Hold", mix = SkydiveIntro.HoldMix, kind = "EXT" }
	return film
end

---------------------------------------------------------------------------------------------------------------------
-- CHECKS (the offline tool's; cheap)
---------------------------------------------------------------------------------------------------------------------
-- every cut's shots add up to SkydiveConfig.Intro.Cuts[cut]: { cut = { want, got } }
function SkydiveIntro.sums(): { [string]: { number } }
	local out = {}
	for cut, order in SkydiveIntro.Order do
		local p = SkydiveIntro.plan(cut, { apex = K.Launch.Apex, facing = SkydiveIntro.facing(nil) })
		out[cut] = { (I.Cuts :: any)[cut], p.length, #order }
	end
	return out
end

return SkydiveIntro
