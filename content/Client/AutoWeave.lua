--!nonstrict
-- AutoWeave (content bot, CONTENT PLACE ONLY): AUTO on the panel drives your car through traffic on the
-- Ring while you sit at the wheel (user: "this auto drive you are doing is good, could you add an auto
-- weave where like you try to stay in the middle and then just small adjustments 1 lane over depending
-- on where the car is in front. and then 2 if theres 2 cars over"). It feeds DriveController's Studio
-- input hook (debugInput) the way keys would, so the car really drives: physics, sounds, jets, and a REC
-- take records it like your own driving.
--   Plan (WeavePlan, every PlanEvery s): not reactive (user: "can you like hack the game so you have more
--   context too like have full context of the road ... rather than being reactive"). Traffic is
--   deterministic, so it knows where every car near you will be over the next 4 s (Planner.tracks; the
--   take's scene clock while recording; LEAD's car in front doesn't count: it is on your own path ahead
--   of you) and picks the lane
--   timeline and speed for them: the fastest speed with a clear path through, one or two lanes over at a
--   time, back to the middle lane (ContentConfig.AutoWeave.Home) when it's free. It brakes only when no
--   quicker path gets through (user: "typically dont break go faster").
--   Both sides (user: "dont always go to the right lane sometimes go to left if theres 2 options"): each
--   pass it would rather go one side, picked at random (SideBias), so a close call goes either way.
--   Flips (user: "if there are 3 cars do a back flip over you can even adjust jump height if its
--   easier"): three cars side by side across the road ahead: a back flip over the one in its lane, with
--   AUTO's own higher hop (FlipHop), the flight and landing in a lane planned against every car
--   (Planner.backFlip); while the flip will fit when it gets there it holds its lane and speed (no
--   braking for the wall).
--   You: Space = jump over a car (user: "make it so i can jump over cars when i want too and the auto
--   doesnt turn off and it properly stays within lines still too"): the same planned flip, as soon as one
--   fits within JumpWait s (it keeps its lane meanwhile); AUTO stays on through it and back on a lane's
--   centre after. Shift = BOOST. A / D / S or the arrows take the wheel back (AUTO off). Only while you
--   drive your car on your side of the Ring; otherwise it waits (AUTO breathes).
--   Steering: along the planned line (a quintic to the next lane's centre, its turn fed forward, plus
--   corrections for being off it: user: "you can even adjust the movement keep it somewhat same but like
--   obviously you can adjust it so you have better more accurate movement then regular person").
-- API: AutoWeave.init(controllers, LeadDrive); AutoWeave.set(on); AutoWeave.state.on;
--      AutoWeave.waiting() -> on but not driving yet; AutoWeave.changed (BindableEvent);
--      AutoWeave.jump() -> asks for a jump (Space does it); AutoWeave.debug (tests: lane, d, dRef, v,
--      changes, steer, axis, flips, brakeTo, prof, full, boxed, planMs, tracks, s)
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CC = require(ReplicatedStorage:WaitForChild("ContentBot"):WaitForChild("ContentConfig"))
local Road = require(script.Parent:WaitForChild("Road"))
local Planner = require(script.Parent:WaitForChild("Planner"))
local WeavePlan = require(script.Parent:WaitForChild("WeavePlan"))
local Lanes = require(script.Parent:WaitForChild("Lanes"))
local Pilot = require(script.Parent:WaitForChild("Pilot"))
local Arcade = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("AChassis"):WaitForChild("Arcade"))
local DriveConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("DriveConfig"))

local AW = CC.AutoWeave
local LANE = AW.LaneD or Road.LANES -- where in each lane it drives
local player = Players.LocalPlayer

local AutoWeave = {}
AutoWeave.state = { on = false }
AutoWeave.changed = Instance.new("BindableEvent")
AutoWeave.debug = {}

local ctl: any = nil
local LeadDrive: any = nil
-- the input it drives with (only this table is ever cleared from DriveController.debugInput: a replay's
-- inputs are left alone)
local own = { axis = 0, steer = 0, pitch = 0, handbrake = false, boost = false, fly = false }
local cur: any = nil -- { fwd, road, lane, s, d, hint, hints, tracks, planAt, plan, ref, refAt, changes, ... }
local active = false
local lastFlip = -math.huge
local flips = 0
local jumpAsked = -math.huge -- (Space before the car is ready: kept JumpWait s)
local spaceWas = false

local TAKE_BACK = {
	[Enum.KeyCode.A] = true, [Enum.KeyCode.D] = true, [Enum.KeyCode.S] = true,
	[Enum.KeyCode.Left] = true, [Enum.KeyCode.Right] = true, [Enum.KeyCode.Down] = true,
}

local function release()
	active = false
	local dc = ctl and ctl.Drive
	if dc and dc.debugInput == own then
		dc.debugInput = nil
	end
end

-- Other cars on the road that aren't traffic (police patrols, other players' cars: workspace.Cars, not in
-- Traffic's plan, so Planner.tracks never sees them; AUTO ran into patrolling cops): straight on at
-- their speed along the road, their box a little bigger for the guess, counted like traffic (walls,
-- flips, open road).
local function otherTracks(c: any, road: any, s: number, myCar: Model, ahead: number, out: any)
	local cars = workspace:FindFirstChild("Cars")
	if not cars then
		return
	end
	c.otherHints = c.otherHints or {}
	for _, m in cars:GetChildren() do
		-- (not LEAD's car in front: it drives on your own path ahead of you, never in your way)
		local ch = m ~= myCar and m:IsA("Model") and not m:GetAttribute("ContentLead") and (m.PrimaryPart or m:FindFirstChild("Chassis"))
		if ch and ch:IsA("BasePart") then
			local s1, d1, i1 = road:project(ch.Position, c.otherHints[m])
			c.otherHints[m] = i1
			local ds = road:ds(s, s1)
			if d1 > -16 and d1 < 40 and ds > -90 and ds < ahead then
				local p1, tx, tz = road:at(s1)
				if math.abs(ch.Position.Y - p1.Y) < 10 then
					local vel = ch.AssemblyLinearVelocity
					local tr = Planner.carTrack(ds, d1, vel.X * tx + vel.Z * tz, m)
					tr.kind = "traffic"
					tr.hw, tr.hl = AW.OtherHW, AW.OtherHL
					table.insert(out, tr)
				end
			end
		end
	end
end

local function laneAt(d: number): number
	local best, bd = 1, math.huge
	for i, x in LANE do
		if math.abs(d - x) < bd then
			best, bd = i, math.abs(d - x)
		end
	end
	return best
end

-- tracks as they will be tf s from now (the same reference along the road)
local function later(tracks: any, tf: number): any
	local DT = Planner.P.DT
	local out = table.create(#tracks)
	for i, tr in tracks do
		local n = tr.n
		local ss, dd = table.create(n), table.create(n)
		for k = 1, n do
			ss[k], dd[k] = Planner.trackAt(tr, tf + (k - 1) * DT)
		end
		out[i] = { s = ss, d = dd, v = tr.v, hw = tr.hw, hl = tr.hl, n = n, kind = tr.kind, id = tr.id }
	end
	return out
end

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

-- A back flip over the car ahead in my lane (Planner.backFlip's rule), landing in my lane or one lane
-- over: the top of the hop over the car's centre, or half a lane to either side of it (the hop lands
-- twice as far across as its top). Walls of three cars come in packs (a slow stretch of road): landing
-- straight on behind the one flipped over was never clear there, so it sat behind them at 35-70 studs/s.
-- The least push wins. Flight and landing: Planner.hopClear.
local AIMS = { 0, -5.5, 5.5 }
local function backFlipAny(road: any, ego: any, tracks: any, g: number): any
	local PP = Planner.P
	local tA = PP.HOP / g
	local reach = (math.max(ego.vs, 0) + PP.PUSH_MAX) * (2 * PP.HOP / g) + 40
	if road:curvature(ego.s, reach) * reach >= PP.FLIP_TURN then
		return nil -- (the road bends too much under the hop: it would land pointing off the road)
	end
	local _, tx, tz = road:at(ego.s)
	local P0, V0 = flat(ego.pos), flat(ego.vel)
	local best = nil
	for _, tr in tracks do
		local ahead = tr.s[1] - (ego.base or 0)
		if tr.kind == "traffic" and math.abs(tr.d[1] - ego.d) <= 4.5 and ahead > Planner.EGO_HL + tr.hl and ahead < 140 then
			local sC, dC = Planner.trackAt(tr, tA)
			for _, off in AIMS do
				local aimD = dC + off
				local landD = ego.d + 2 * (aimD - ego.d)
				if landD >= 5 and landD <= 26 then
					local push = (flat(road:world(ego.sRef + sC, aimD)) - (P0 + V0 * tA)) / tA
					local m = push.Magnitude
					local pLong = push.X * tx + push.Z * tz
					local pLat = -push.X * tz + push.Z * tx
					local room = if m > 1e-3 then math.max(0, ego.cap - V0:Dot(push / m)) else math.huge
					if m <= PP.PUSH_OVER_MAX and m <= room * 1.03 and pLong <= PP.PUSH_MAX and pLong >= -PP.PUSH_BACK and math.abs(pLat) <= 16 and (not best or m < best.m) then
						local ok, _, ld = Planner.hopClear(road, ego, tracks, push, g, tr)
						if ok then
							best = { kind = "back", fwd = -1, side = 0, push = push, pLong = pLong, pLat = pLat, landD = ld, target = tr, m = m }
						end
					end
				end
			end
		end
	end
	return best
end

-- A flip over a car that fits now, or tf s from now holding this lane and speed (backFlipAny /
-- Planner.sideFlip: the push that puts the car over it at the top of the hop; the flight, the landing in
-- a lane and the road after it checked against every car), with AUTO's own hop (FlipHop studs/s up; FLY's
-- over-flip has HopOver 55: higher = longer out of the way, more cars in reach) and FlipAfter s of clear
-- road after touchdown (then the plan takes over). kinds: "back" | "side" | "any". Right after the tracks
-- are sampled (they start now).
local function flipFor(c: any, v: number, car: Model, ch: BasePart, arc: any, kinds: string, tf: number?, sOff: number?): any
	if not arc or arc.flipping or not arc.grounded or v < AW.FlipMinSpeed then
		return nil
	end
	local road = c.road
	local top = car:GetAttribute("TopSpeed") or 120
	local cap = top * (1 + DriveConfig.AChassis.Boost.TopSpeedBonus)
	local ego, tracks
	if tf and tf > 0 then
		-- (tf s on: sOff studs further along the road than now, or v x tf; at speed v)
		local ahead = sOff or v * tf
		local s2 = c.s + ahead
		local _, tx, tz = road:at(s2)
		local pos = road:world(s2, c.d)
		local _, _, i2 = road:project(pos)
		ego = { s = s2, sRef = c.s, base = ahead, d = c.d, vs = v, pos = pos, vel = Vector3.new(tx, 0, tz) * v, cap = cap, hint = i2 }
		tracks = later(c.tracks, tf)
	else
		ego = { s = c.s, sRef = c.s, base = 0, d = c.d, vs = v, pos = ch.Position, vel = ch.AssemblyLinearVelocity, cap = cap, hint = c.hint }
		tracks = c.tracks
	end
	local g = arc.g or 90
	local PP = Planner.P
	local hop0, after0 = PP.HOP, PP.FLIP_AFTER
	PP.HOP, PP.FLIP_AFTER = AW.FlipHop, AW.FlipAfter
	local ok, back, side = pcall(function()
		local b = if kinds ~= "side" then backFlipAny(road, ego, tracks, g) else nil
		local sd = if kinds ~= "back" then Planner.sideFlip(road, ego, tracks, g) else nil
		if kinds == "any" and not b and not sd then
			-- (Space with no car in reach: a back flip straight up and on, its flight and landing checked
			-- the same way; a press that did nothing felt broken)
			local clear, _, landD = Planner.hopClear(road, ego, tracks, Vector3.zero, g, nil)
			if clear then
				b = { kind = "jump", fwd = -1, side = 0, push = Vector3.zero, landD = landD }
			end
		end
		return b, sd
	end)
	PP.HOP, PP.FLIP_AFTER = hop0, after0
	if not ok then
		return nil
	end
	local f = back
	if side and (not f or math.random() < AW.SideFlipShare) then
		f = side
	end
	return f
end

local function doFlip(c: any, arc: any, car: Model, f: any, now: number, why: string): boolean
	local F = DriveConfig.AChassis.Flip
	local over0 = F.HopOver
	F.HopOver = AW.FlipHop
	local ok, done = pcall(Arcade.flip, arc, f.fwd, f.side, car:GetAttribute("TopSpeed") or 120, f.push)
	F.HopOver = over0
	if not (ok and done) then
		return false
	end
	lastFlip = now
	flips += 1
	jumpAsked = -math.huge
	c.ref = nil -- (planned again from where it lands)
	c.wall = nil
	c.lastFlip = { kind = f.kind, why = why, landD = f.landD, at = now }
	return true
end

-- Three cars across the road ahead (one in each lane, side by side; user: "if there are 3 cars do a back
-- flip over"): the one in my lane, how far it is (centre to centre) and how fast I close on it.
local function wallAhead(c: any, v: number): any
	local nearest = {}
	for _, tr in c.tracks do
		local ds = tr.s[1]
		if tr.kind == "traffic" and ds > Planner.EGO_HL + tr.hl and ds < AW.WallReach then
			local L = Planner.laneOf(tr.d[1])
			if not nearest[L] or ds < nearest[L].s[1] then
				nearest[L] = tr
			end
		end
	end
	if not (nearest[1] and nearest[2] and nearest[3]) then
		return nil
	end
	local lo, hi = math.huge, -math.huge
	for L = 1, 3 do
		lo = math.min(lo, nearest[L].s[1])
		hi = math.max(hi, nearest[L].s[1])
	end
	if hi - lo > AW.WallSpread then
		return nil
	end
	local mine = nearest[Planner.laneOf(c.d)]
	return { tr = mine, D = mine.s[1], closing = v - mine.v }
end

-- Boxed in (the last plan found no clear path near the top speed, or it is driving up to flip): the car
-- ahead in my lane, to flip over like a wall (in a slow stretch the packs are rarely three side by side
-- yet nothing gets past them: it crawled behind them at 35-70 studs/s half the time).
local function boxedAhead(c: any, v: number): any
	if not (c.plan and (c.plan.boxed or c.plan.wall)) then
		return nil
	end
	local best = nil
	for _, tr in c.tracks do
		local ds = tr.s[1]
		if tr.kind == "traffic" and ds > Planner.EGO_HL + tr.hl and ds < AW.WallReach and math.abs(tr.d[1] - c.d) < 4.5 and (not best or ds < best.s[1]) then
			best = tr
		end
	end
	return if best then { tr = best, D = best.s[1], closing = v - best.v, boxed = true } else nil
end

local function newBias(): number
	return (if math.random() < 0.5 then 1 else -1) * AW.SideBias
end

-- the plan (WeavePlan), and the flips: a wall of three cars ahead, or boxed in behind the car in my lane
-- (back flip over it: it drives up to it in its lane while the flip will fit when it gets there, else it
-- plans as usual and flips once it fits), or a jump asked for (Space)
local function plan(c: any, v: number, vd: number, car: Model, ch: BasePart, arc: any, now: number)
	local road = c.road
	local s = c.s
	local settled = math.abs(c.d - LANE[c.lane]) < 1.5 and math.abs(vd) < 5
	local wantJump = now - jumpAsked < AW.JumpWait
	if AW.Flip and wantJump then
		local f = flipFor(c, v, car, ch, arc, "any")
		if f and doFlip(c, arc, car, f, now, "asked") then
			return
		end
	end
	local wall = AW.Flip and now - lastFlip > AW.FlipCooldown and (wallAhead(c, v) or boxedAhead(c, v))
	c.wall = nil
	if wall then
		c.walls.seen += 1
		local f = flipFor(c, v, car, ch, arc, "back")
		if f and doFlip(c, arc, car, f, now, if wall.boxed then "boxed" else "wall") then
			c.walls.flipped += 1
			return
		end
		-- not in reach yet: will it fit once it gets there? then it drives up to it in its lane (at least
		-- WallApproach studs/s faster than the wall; at the wall's own speed it sat 100 studs behind it and
		-- the flip never came in reach) instead of braking for it
		if settled then
			local tA = AW.FlipHop / (arc and arc.g or 90)
			local vWall = wall.tr.v
			local vA = math.max(v, vWall + AW.WallApproach)
			local close = vA - vWall
			local dAim = (close + AW.FlipPushAim) * tA -- (the car it flips over this far ahead then)
			local aUp = 30
			local tAcc = math.max(0, (vA - v) / aUp)
			local c0 = math.max(v - vWall, 0)
			local closeAcc = (c0 + close) / 2 * tAcc
			local tf = if wall.D - dAim <= closeAcc then (wall.D - dAim) / math.max((c0 + close) / 2, 5) else tAcc + (wall.D - dAim - closeAcc) / close
			local sWall = Planner.trackAt(wall.tr, tf)
			if tf > 0.05 and tf < WeavePlan.P.H - 0.5 and flipFor(c, vA, car, ch, arc, "back", tf, sWall - dAim) then
				c.walls.held += 1
				c.wall = { at = now + tf, D = wall.D }
				local segs = { { t0 = 0, s0 = 0, v0 = v, a = if tAcc > 0 then aUp else 0 } }
				if tAcc > 0 then
					table.insert(segs, { t0 = tAcc, s0 = v * tAcc + 0.5 * aUp * tAcc * tAcc, v0 = vA, a = 0 })
				end
				c.plan = { lane = c.lane, prof = { segs = segs, vs0 = v, vT = vA, boost = false, name = "approach" }, full = true, boxed = false, wall = true }
				c.planAt = now
				if not c.ref then
					c.ref, c.refAt = WeavePlan.quintic(c.d, vd, 0, LANE[c.lane], 0.6), now
				end
				return
			end
		end
	end
	local top = car:GetAttribute("TopSpeed") or 120
	if AW.Speed then
		top = math.min(top, AW.Speed)
	end
	local cap = (car:GetAttribute("TopSpeed") or 120) * (1 + DriveConfig.AChassis.Boost.TopSpeedBonus)
	local st = ctl.Drive.state()
	local meter = st.boostMeter or 0
	local boosting = st.boostActive == true
	local bend = road:curvature(s, math.max(80, v * 2))
	local vBend = if bend > 1e-5 then math.sqrt(AW.LiftAccel / bend) else math.huge
	-- (BOOST only where the road ahead is straight enough for BOOST's speed: into a bend at 236 studs/s
	-- it slid wide into the next lane)
	local bendBoost = road:curvature(s, math.max(80, v * AW.BoostLook))
	local canBoost = AW.Boost and ((boosting and meter > 0.05) or meter >= 0.15) and bendBoost * cap * cap < AW.CornerAccel
	-- the car ahead in my lane (its speed: tucking in behind it)
	local aheadV, aheadS = nil, math.huge
	for _, tr in c.tracks do
		if tr.s[1] > 0 and tr.s[1] < aheadS and math.abs(tr.d[1] - c.d) < 5 then
			aheadV, aheadS = tr.v, tr.s[1]
		end
	end
	-- the line it follows now, while it is on it (else every move is planned from where the car is)
	local ref, t = nil, 0
	if c.ref then
		t = now - c.refAt
		local dr, vdr = WeavePlan.lateral(c.ref, t)
		if math.abs(c.d - dr) < AW.Track and math.abs(vd - vdr) < AW.TrackV then
			ref = c.ref
		end
	end
	c.sideBias = c.sideBias or newBias()
	local clock = os.clock()
	local p = WeavePlan.plan(
		{ d = c.d, vd = vd, ad = 0, vs = v, top = top, cap = cap, canBoost = canBoost, vBend = vBend },
		c.tracks,
		{ lanes = LANE, home = AW.Home, lane = c.lane, ref = ref, t = t, aheadV = aheadV, holdLane = wantJump, sideBias = c.sideBias }
	)
	c.planMs = (os.clock() - clock) * 1000
	c.plan, c.planAt = p, now
	if not p.keep then
		if p.lane ~= c.lane then
			c.changes += 1
			c.sideBias = newBias() -- (the next pass: either side again)
		end
		c.lane = p.lane
		c.ref, c.refAt = p.ref, now - (p.t0 or 0)
	end
end

local function step(dt: number)
	local dc = ctl and ctl.Drive
	if not AutoWeave.state.on or not dc then
		release()
		return
	end
	local car = dc.getCar()
	local ch = car and car.PrimaryPart
	if player:GetAttribute("ClientMode") ~= "Driving" or player:GetAttribute("Seat") ~= "DriverSeat" or not ch or ch.Anchored then
		release()
		return
	end
	local typing = UserInputService:GetFocusedTextBox() ~= nil
	-- Space: a jump over a car (edge: one press, one jump)
	local space = not typing and UserInputService:IsKeyDown(Enum.KeyCode.Space)
	if space and not spaceWas then
		jumpAsked = os.clock()
	end
	spaceWas = space
	local on, fwd = Lanes.onRing(ch.Position, ch.CFrame.LookVector)
	local sim = dc.sim()
	local arc = sim and sim.arcade
	local inAir = arc ~= nil and (arc.flipping ~= nil or not arc.grounded)
	local c = cur
	if c and active then
		-- once driving it keeps the wheel anywhere on the carriageway, facing its way (just over the yellow
		-- line: back to its lanes; it used to let go there and the car drifted into oncoming traffic), and
		-- through a flip or a jump, however high (the nose points anywhere then)
		local s0, d0 = c.road:project(ch.Position, c.hint)
		local p0, ftx, ftz = c.road:at(s0)
		local look = ch.CFrame.LookVector
		local high = math.abs(ch.Position.Y - p0.Y)
		if d0 < -36 or d0 > 36 or high > 80 or (not inAir and (high > 8 or look.X * ftx + look.Z * ftz < 0)) then
			release()
			cur = nil
			return
		end
	elseif not on then
		release()
		cur = nil
		return
	end
	local now = os.clock()
	if not c or (not active and c.fwd ~= fwd) then
		local road = Road.get(fwd)
		local _, d0 = road:project(ch.Position)
		c = { fwd = fwd, road = road, lane = laneAt(d0), d = d0, hints = {}, tracks = {}, planAt = -math.huge, changes = 0, walls = { seen = 0, held = 0, flipped = 0 } }
		cur = c
	end
	local road = c.road
	local s, d, idx = road:project(ch.Position, c.hint)
	c.hint = idx
	c.s, c.d = s, d
	local _, tx, tz = road:at(s)
	local vel = ch.AssemblyLinearVelocity
	local v = math.max(0, vel.X * tx + vel.Z * tz)
	local right = Vector3.new(-tz, 0, tx)
	local vd = vel:Dot(right)
	-- traffic (and the car in front) where they will be, then the plan, every PlanEvery s (not in the air)
	if now - c.planAt >= AW.PlanEvery and not inAir then
		local tp = ctl.Traffic and ctl.Traffic.plan()
		local reach = (math.max(v, 100) - 40) * WeavePlan.P.H + 150 -- (the cars it can catch up with in H s)
		local ahead = math.max(v, 100) * WeavePlan.P.H + 150
		c.tracks = Planner.tracks(road, tp, s, ch.Position, workspace:GetServerTimeNow(), math.max(450, reach), ahead, 90, c.hints, d)
		otherTracks(c, road, s, car, ahead, c.tracks)
		plan(c, v, vd, car, ch, arc, now)
	end
	-- steering: along the planned line (where it should be Lag s on, the sideways speed that gets it
	-- there, the heading that gives that speed, the line's own turn fed forward, damped by the turn the
	-- car already has beyond the road's bend)
	-- (+ steer = right = d up; psi + = pointing right of the road; yaw + = turning left; a road bending
	-- right (K +) turns you right: yawRoad < 0)
	local tau = now - (c.refAt or now)
	local dr, vdr, adr = LANE[c.lane], 0, 0
	local dNow, vdNow = dr, 0
	if c.ref then
		dr, vdr = WeavePlan.lateral(c.ref, tau + AW.Lag)
		local _, _, a = WeavePlan.lateral(c.ref, tau + AW.FeedLead)
		adr = a
		dNow, vdNow = WeavePlan.lateral(c.ref, tau)
	end
	local side = math.min(AW.SideSpeedMax, math.max(v, 0) * AW.SideShare)
	local vdWant = math.clamp(vdr + (dr - (d + vd * AW.Lag)) * AW.SideGain, -side, side)
	-- (past the lanes' edges: back in, more the further out; a fixed half of the sideways limit kicked the
	-- car 6 studs over into the next lane's car)
	if d < Road.D_MIN then
		vdWant = math.max(vdWant, (Road.D_MIN - d) * AW.SideGain)
	elseif d > Road.D_MAX + 1 then
		vdWant = math.min(vdWant, (Road.D_MAX + 1 - d) * AW.SideGain)
	end
	local vv = math.max(v, 30)
	local psiWant = math.asin(math.clamp(vdWant / vv, -0.4, 0.4))
	local look = ch.CFrame.LookVector
	local flat = Vector3.new(look.X, 0, look.Z)
	flat = if flat.Magnitude > 1e-3 then flat.Unit else Vector3.new(tx, 0, tz)
	local psi = math.asin(math.clamp(flat:Dot(right), -1, 1))
	local yaw = ch.AssemblyAngularVelocity:Dot(ch.CFrame.UpVector)
	local K = road.K[idx] or 0
	local yawRoad = -K * v
	local gain = math.max(Pilot.yawPerSteer(v), 1e-3)
	local psiDot = adr / vv -- the line's own turn off the road's heading (+ right)
	local steer = K * v / gain + psiDot / gain * AW.TurnFeed + (psiWant - psi) * AW.HeadGain + (yaw - yawRoad + psiDot) * AW.YawDamp
	steer = math.clamp(steer, -AW.SteerMax, AW.SteerMax)
	-- in the air (a flip, a jump): hands off the wheel, the flip does its own turn
	if inAir then
		steer = 0
	end
	-- Hands more accurate than a player's (user: "you can even adjust the movement keep it somewhat same
	-- but like obviously you can adjust it so you have better more accurate movement then regular person"):
	-- the car's sideways speed and heading nudged toward the planned line's, at most AssistLat studs/s^2
	-- and AssistYaw rad/s^2, the whole rig at once like Arcade's own pushes (Arcade's lastVel moved with
	-- it, so a real knock still counts as one). Steering alone lagged the line ~0.15 s and the
	-- counter-steer at the end of a quick move saturated: it slid 3-4 studs past the lane into the next.
	if AW.Assist and arc and arc.parts and not inAir and v > 30 then
		local vdDes = math.clamp(vdNow + (dNow - d) * AW.AssistGain, -side, side)
		local dvd = math.clamp(vdDes - vd, -AW.AssistLat * dt, AW.AssistLat * dt)
		local psiDes = math.asin(math.clamp(vdDes / vv, -0.4, 0.4))
		local yawDes = yawRoad - (psiDot + (psiDes - psi) * AW.AssistHead) -- (+ = turning left)
		local dyaw = math.clamp(yawDes - yaw, -AW.AssistYaw * dt, AW.AssistYaw * dt)
		local before = ch.AssemblyLinearVelocity
		local push = right * dvd
		local w = Vector3.yAxis * dyaw
		local center = (arc.weight or ch).AssemblyCenterOfMass
		local seen = {}
		for _, part in arc.parts do
			local root = part.AssemblyRootPart
			if root and not seen[root] and not root.Anchored then
				seen[root] = true
				root.AssemblyLinearVelocity += push + w:Cross(root.AssemblyCenterOfMass - center)
				root.AssemblyAngularVelocity += w
			end
		end
		if arc.lastVel then
			arc.lastVel += ch.AssemblyLinearVelocity - before
		end
	end
	-- speed: the plan's (full throttle at the top / BOOST; holding, easing off or braking to its speed);
	-- too fast for the bend ahead: less gas, well over it a light brake
	local axis = 1
	local want = nil
	local prof = c.plan and c.plan.prof
	if prof and prof.name ~= "top" and prof.name ~= "boost" then
		local tp = now - c.planAt
		want = WeavePlan.vAt(prof, tp + 0.3)
		local err = want - v
		if WeavePlan.accAt(prof, tp) < -1 and v > want + 1 then
			axis = -1 -- (slowing as planned: WeavePlan's A_DOWN is a little under the full brake's)
		elseif err > 4 then
			axis = 1
		elseif err > -3 then
			axis = math.clamp(0.35 + err * 0.08, 0.05, 1)
		else
			axis = -math.clamp(0.25 + (-err - 3) * 0.05, 0.25, 1)
		end
	end
	local bend = road:curvature(s, math.max(40, v * 1.2))
	if bend > 1e-5 then
		local vBend = math.sqrt(AW.LiftAccel / bend)
		if v > vBend + AW.BendBrakeOver then
			axis = math.min(axis, AW.BendBrake)
		elseif v > vBend then
			axis = math.min(axis, AW.BendThrottle)
		end
	end
	own.axis, own.steer, own.pitch, own.handbrake = axis, steer, 0, false
	-- BOOST: the plan's, or Shift; FLY stays off (Space is the jump)
	local planBoost = c.plan and c.plan.boost and prof and v < prof.vT + 4 and not inAir
	own.boost = planBoost == true or (not typing and UserInputService:IsKeyDown(Enum.KeyCode.LeftShift))
	own.fly = false
	dc.debugInput = own
	active = true
	AutoWeave.debug = {
		lane = c.lane, d = d, dRef = dNow, v = v, changes = c.changes, steer = steer, axis = axis, flips = flips,
		brakeTo = if axis < 0 then (want or v) else nil, tracks = c.tracks, s = s, prof = prof and prof.name,
		full = c.plan and c.plan.full, boxed = c.plan and c.plan.boxed, planMs = c.planMs, inAir = inAir,
		jump = now - jumpAsked < AW.JumpWait, lastFlip = c.lastFlip, wall = c.wall, sideBias = c.sideBias, walls = c.walls,
	}
end

function AutoWeave.set(on: boolean)
	AutoWeave.state.on = on == true
	if not AutoWeave.state.on then
		release()
		cur = nil
	end
	AutoWeave.changed:Fire()
end

-- on, but not driving yet (not in the driver's seat on your side of the Ring)
function AutoWeave.waiting(): boolean
	return AutoWeave.state.on and not active
end

-- a jump over a car, as soon as one fits within JumpWait s (Space)
function AutoWeave.jump()
	jumpAsked = os.clock()
end

function AutoWeave.init(controllers: any, leadDrive: any)
	ctl = controllers
	LeadDrive = leadDrive
	RunService.Heartbeat:Connect(function(dt)
		local ok, err = pcall(step, dt)
		if not ok and not AutoWeave.warned then
			AutoWeave.warned = true
			warn("[ContentBot] auto weave:", err)
		end
	end)
	-- steering or braking yourself takes the wheel back
	UserInputService.InputBegan:Connect(function(input, processed)
		if AutoWeave.state.on and not processed and TAKE_BACK[input.KeyCode] and not UserInputService:GetFocusedTextBox() then
			AutoWeave.set(false)
		end
	end)
end

return AutoWeave
