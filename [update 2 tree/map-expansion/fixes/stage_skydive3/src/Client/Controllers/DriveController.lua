--!nonstrict
-- DriveController: runs the Roadster this client owns (VehicleService hands us network
-- ownership). The car is a real A-Chassis rig (Shared/AChassis, ported from DP VEXA
-- Chassis): AChassis/Drive is the drivetrain (electric motor, 2-speed auto, TCS, ABS,
-- differentials, brakes, handbrake, steering) and AChassis/Arcade adds the jets (BOOST,
-- FLY), air tilt, Stick surfaces, downforce, crash handling and flip recovery.
-- This controller feeds the inputs directly (the seat only holds the character). Input comes from the
-- keyboard, a gamepad, or the touch pedals/buttons (UI calls setTouch/setHold/action), and
-- only while LocalPlayer.ClientMode == "Driving" (2026-10-20: my character sits in the car's
-- DriverSeat; a parked car keeps its handbrake on). A cop's police cruiser (Kind = "Police")
-- is the same rig and runs here exactly like the Roadster, jets included.
--
-- API (used by the UI, the cameras and the chase agent's controllers):
--   DriveController.state() -> { speed, forward, grounded, airborne, airTime, height,
--       boostMeter 0-1, boostActive, flyMeter 0-1,
--       flying, camera = "Third"|"First", inCar, stick, spiked, rpm, redline,
--       gear (-1 R, 0 N, 1 forward: single-speed since 2026-10-28), throttle 0-1, handbrake, steer
--       -1..1 (+ right, this step's input) }
--       (stick: on a Stick surface, or rolling onto a building wall it flew into)
--   DriveController.setTouch(throttle -1..1, steer -1..1, stickY -1..1?)   stickY = the touch flight
--       joystick's up/down, mixed into air pitch exactly like the gamepad's left stick Y
--   DriveController.setHold(name "Boost" | "Fly", down: boolean)   (touch BOOST / FLY buttons)
--   DriveController.action(name)  "Camera" | "Reset"
--   DriveController.crash(impulse: Vector3, severity?)  traffic hits (TrafficController);
--       severity = closing speed: a bump, or a wreck above DriveConfig.Crash.WreckSpeed
--   DriveController.Changed:Connect(fn(what, value))  what = "camera" | "inCar"
--   DriveController.getCar() -> Model?
--   DriveController.sim() -> { model, chassis, heading, up, steer, height, grounded, airTime,
--       stickActive, speed, drive, arcade }?
--   DriveController.rollAngle() -> 0 (kept for old callers; no barrel roll any more)
--   DriveController.debugInput = { axis -1..1, steer -1..1, pitch?, handbrake?, boost?, fly? }
--       (Studio only: agent test drives replace the player's input while set)
--   DriveController.refillJets()  BOOST and FLY full at once, no wait after a let-go left (the server's Net "JetsRefill":
--       VehicleService:refillJets; and a landing landingRefill says yes to)
--   DriveController.landingRefill = fn(chassisPos, airSeconds) -> boolean  (MissionController sets it) asked on each
--       landing (the wheels down after time in the air): true = refillJets (Missions.Rules.JetRefill: a quest's platform)
-- Controls
--   (No ROCKET jump since 2026-10-20, user: "remove rocket it should just be fly and boost -
--   > fly is space".)
--   Keyboard: W/S or Up/Down gas / brake-reverse, A/D or Left/Right steer, hold Space FLY,
--     hold Left Shift BOOST, V camera, Backspace reset, F exits the car (X / Left Ctrl held the handbrake =
--     drift until 2026-10-31, gamepad LB too: user "remove drift from all devices")
--     (Q / E were the drive modes 2026-10-20 .. 10-28; they and E do nothing in the car now).
--   Gamepad (console, audited 2026-10-21): RT / LT analog gas / brake-reverse, left stick steer
--     (in the air: X tilts and turns, Y tilts the nose), right stick look (CameraController),
--     hold A FLY (let go to come down), hold B BOOST, (LB was the handbrake until 2026-10-31; Y was the drive mode and LB + RT
--     at a stop TRACK's launch control until 2026-10-28), X get in / out (OnFootController),
--     RB camera 1st / 3rd, R3 (right stick click) HELD reset = flip upright / unstick (2026-10-26: was
--     Select, which now opens the HUD focus with D-pad down; user: "Put car reset on R3"; since
--     2026-10-27 R3 tapped steps the camera zoom, CameraController owns R3). The
--     HUD owns the D-pad (radio / police / HUD focus), Select and L3 (the HUD focus).
--     While a menu or panel has gamepad selection (GuiService.SelectedObject) the
--     sticks and triggers do not drive. Vibration: PadRumbleController.
--   Touch: steering pad, GAS/BRAKE pedals, BOOST and FLY buttons (UI).
--   FLIP (2026-10-26): FLY pressed twice within DriveConfig.AChassis.Flip.DoubleTap (Space, gamepad
--     A, touch FLY) turns the car over toward the direction held at the second press (W / left
--     stick up / GAS = front, S / stick down / BRAKE = back, A / D / stick / steering = side,
--     nothing = front), on the ground or in the air, as often as you like (AChassis/Arcade.flip).
--     Holding FLY through a flip keeps lifting and flies on after. (One FLY press next to another
--     car flipped up and over it until 2026-10-30: gone, the press jumps like anywhere else.)
--   JUMP (2026-10-30): every other FLY press with the wheels on the ground pops the car up at once
--     (Arcade.jump, DriveConfig.AChassis.Jump: Rocket League's jump), held it flies on from there; in the
--     air (off a ledge) a press only lights the jets.
--   In the air (a jump, or flying): steer tilts the car left/right and banks the turn, W/S
--     (left stick Y, touch GAS/BRAKE) tilt the nose down/up. Flying into a building's wall
--     ends the flight (AChassis/WallRide rolls the car onto it): FLY stays off until let go.
--   Meter times come from the car's BoostSeconds / FlySeconds / JetRecharge attributes (the
--   Boost upgrade, Config.stats).

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local ContextActionService = game:GetService("ContextActionService")
local GuiService = game:GetService("GuiService")
local GamepadService = game:GetService("GamepadService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local DriveConfig = require(Shared:WaitForChild("DriveConfig"))
local Net = require(Shared:WaitForChild("Net"))
local AC = Shared:WaitForChild("AChassis")
local Tune = require(AC:WaitForChild("Tune"))
local Drive = require(AC:WaitForChild("Drive"))
local Arcade = require(AC:WaitForChild("Arcade"))
local Traffic = require(Shared:WaitForChild("Traffic"))
local CopView = require(Shared:WaitForChild("CopView"))

local player = Players.LocalPlayer
local JETS = DriveConfig.AChassis
-- a talk opened while rolling (Arcade.settle): the flat speed falls at (Rate + speed / Span) x speed per second, so the car
-- stops within Span x ln(1 + v / (Rate x Span)) studs: from 120 studs/s ~10, from a boosted maxed car's 243 ~15 (the talk's
-- walk-away is its range + 18)
local TALK_STOP = { Rate = 8, Span = 12 }

local DriveController = {}

local changed = Instance.new("BindableEvent")
DriveController.Changed = changed.Event

type Car = { model: Model, chassis: BasePart, tune: any, drive: any, arcade: any, view: any, spikedOn: boolean, standHold: boolean?, airFor: number? }
local car: Car? = nil
local skyRide = false -- SKYDIVE 2 2026-11-23: the skydive's ascent is flying the car (step)
local camera = "Third"
-- flat = the touch controls are on (TouchControls): Arcade's TouchAir in the air (2026-10-31: flying,
-- forward leans the car a little and pushes it forward, back and the sides fly as on a keyboard /
-- gamepad; a ramp jump stays level and turns flat)
local touch = { throttle = 0, steer = 0, stickY = 0, flat = false }
local steerNow = 0 -- this step's steer input, all sources (state().steer: the side jets fire from it)
local pad = { throttle = 0, brake = 0, steer = 0, stickY = 0, lastSteer = 0 }
-- hold abilities: meter 0-1, active burn, who is holding it (keys, pad, touch UI); blocked =
-- ended by the car (it rolled onto a building wall) or by the window losing focus, until let go
type Meter = { value: number, active: boolean, lastActive: number, ui: boolean, pad: boolean, blocked: boolean?, wasHeld: boolean?, heldAt: number? }
local meters: { [string]: Meter } = {
	Boost = { value = 1, active = false, lastActive = -math.huge, ui = false, pad = false },
	Fly = { value = 1, active = false, lastActive = -math.huge, ui = false, pad = false },
}
local HOLD_KEYS = { Boost = Enum.KeyCode.LeftShift, Fly = Enum.KeyCode.Space }
local HOLD_PAD = { [Enum.KeyCode.ButtonB] = "Boost", [Enum.KeyCode.ButtonA] = "Fly" }
local PAD_KEY = { Boost = Enum.KeyCode.ButtonB, Fly = Enum.KeyCode.ButtonA }

-- A pad hold counts only while a connected pad really has that button down: a release lost while
-- the window had no focus left FLY held with nothing pressed (2026-10-29, user: "the fly button is
-- activating automatically without me touching it"; it relit each time the meter refilled).
local function padDown(key: Enum.KeyCode): boolean
	for _, gp in UserInputService:GetConnectedGamepads() do
		if UserInputService:IsGamepadButtonDown(gp, key) then
			return true
		end
	end
	return false
end
-- Phones and tablets (setting flyBoost, on by default: LocalPlayer attribute FlyBoostTouch; 2026-11-04, user: "mobile and tablet only pressing
-- the fly button also activates boost", "despite being boost used during fly ... this does not affect their boost on ground"): while FLY burns
-- from the touch button BOOST burns with it, free and weaker (DriveConfig Boost.FlyPower): its meter holds still and can't refill until FLY
-- ends, so the road's BOOST is what it was. The BOOST button stays: pressed during FLY it is real BOOST, full strength, off its meter (user: "that also means
-- keeping regular boost button during fly on devices too").
local freeBoost = false
local lastTeleport = 0
local lastFlyTap = -math.huge -- the last FLY press (a second one soon after flips the car)
local lastSteerSide, lastSteerAt = 1, -math.huge -- the last steer left (-1) / right (1) (sideways flips over a car)
local lastBackAt = -math.huge -- the last back input (S / stick down / BRAKE): back flips over a car
local trafficCtl: any = nil -- TrafficController (lazy): the traffic cars near mine

-- (UNUSED since 2026-10-30, kept for a revert: no flip over a car any more, the press next to one jumps
-- like anywhere else; user: "remove the thing where if you are close to a car it flips automatically and
-- jumps. should just be like default fly is now". lastSteerSide / lastSteerAt / lastBackAt above only fed
-- its aim.)
-- FLY pressed next to another car: the one to flip over, as a flip direction (fwd, side) and the
-- push (flat, studs/s) that puts my car over it as it passes under; nil when there is none.
-- Every car (cops and players in workspace.Cars, the traffic near me) is judged by both cars'
-- velocities: T = when it comes closest (Flip.OverTimeMin..OverTimeMax; not closing:
-- OverTimeDefault), pT = where it will be then from where my car would be, push = pT / T (so a car
-- ahead at an angle or oncoming across the street counts when FLY is pressed in time; 2026-10-26,
-- user: "If im directly behind the car it works, but at an angle or car on other side of street it
-- doesnt"). Only cars within OverReach + my speed x OverReachTime now (slow = only the ones right
-- by my car; no limit while boosting); T also shortens until my car is past it by OverClearTime;
-- within OverRange and OverHeight, reachable (PushOverMax x OverPushSlack), not mostly backward
-- (OverBackPush). The car needing the least push wins, a car off to the side paying more
-- (OverSideBias); the flip is a front / back / side flip by where that car is (OverFrontCone /
-- OverBackCone).
local function carToFlipOver(c: Car): (number?, number?, Vector3?)
	local F = JETS.Flip
	local ch = c.chassis
	local cf = ch.CFrame
	local look = Vector3.new(cf.LookVector.X, 0, cf.LookVector.Z)
	if look.Magnitude < 0.2 then
		return nil, nil, nil
	end
	look = look.Unit
	local right = look:Cross(Vector3.yAxis)
	local myV = ch.AssemblyLinearVelocity
	myV = Vector3.new(myV.X, 0, myV.Z)
	local boost = meters.Boost
	local boosting = boost.active or freeBoost or os.clock() - boost.lastActive < F.OverBoostGrace
	local reach = if boosting then math.huge else F.OverReach + myV.Magnitude * F.OverReachTime
	local frontCos = math.cos(math.rad(F.OverFrontCone))
	local backCos = math.cos(math.rad(F.OverBackCone))
	local bestPush: Vector3? = nil
	local bestDir: Vector3 = look
	local bestCost = math.huge
	-- pos / vel / its look (any height) and half width / length of the other car
	local function consider(pos: Vector3, vel: Vector3, itsLook: Vector3, hw: number, hl: number)
		local d = pos - cf.Position
		if math.abs(d.Y) > F.OverHeight then
			return
		end
		local p0 = Vector3.new(d.X, 0, d.Z)
		local dist = p0.Magnitude
		if dist > reach then
			return -- too far from my car right now (slow: only the cars right by it)
		end
		local vr = Vector3.new(vel.X, 0, vel.Z) - myV
		local vv = vr:Dot(vr)
		local T = F.OverTimeDefault
		if vv > 1 then
			local tc = -p0:Dot(vr) / vv
			if tc > 0 then
				if tc < F.OverTimeMin then
					return -- it passes before my car is up
				elseif tc > F.OverTimeMax and dist > F.OverNear then
					return -- it passes after the hop, and isn't next to my car now
				end
				T = math.min(tc, F.OverTimeMax)
			end
		end
		-- (after the push it comes at me along -p0 at dist / T: past the far edge of both cars by
		-- OverClearTime, so T <= OverClearTime x dist / (dist + both half extents along p0))
		if dist > 1e-3 then
			local u = p0 / dist
			local il = Vector3.new(itsLook.X, 0, itsLook.Z)
			il = if il.Magnitude > 1e-3 then il.Unit else look
			local ir = il:Cross(Vector3.yAxis)
			local ext = math.abs(u:Dot(ir)) * hw + math.abs(u:Dot(il)) * hl
				+ math.abs(u:Dot(right)) * F.OverSelfHalf.X + math.abs(u:Dot(look)) * F.OverSelfHalf.Y
			T = math.min(T, F.OverClearTime * dist / (dist + ext))
			if T < F.OverTimeMin then
				return -- too close to clear (overlapping, or nearly)
			end
		end
		local pT = p0 + vr * T
		local push = pT / T
		local need = push.Magnitude
		-- where it is now, off my heading: the one in front beats one beside (behind: more still)
		local where = if dist > 2 then p0 / dist else look
		local ahead = where:Dot(look)
		local cost = need * (1 + F.OverSideBias * (1 - ahead))
		if pT.Magnitude <= F.OverRange and need <= F.PushOverMax * F.OverPushSlack and cost < bestCost and push:Dot(look) >= -F.OverBackPush then
			bestPush, bestCost = push, cost
			-- front flip for a car in front (also one across the street I'm closing on), back flip
			-- for one behind, else a side flip toward it; the push still goes where it's aimed
			bestDir = if ahead >= frontCos then look
				elseif ahead <= -backCos then -look
				elseif where:Dot(right) >= 0 then right
				else -right
		end
	end
	local cars = workspace:FindFirstChild("Cars")
	if cars then
		for _, m in cars:GetChildren() do
			local pp = m.PrimaryPart
			if m ~= c.model and m:IsA("Model") and pp then
				-- (a cop's chassis / a player's car, as TrafficService measures them; another player's
				-- cop isn't shown here and isn't flipped over: Shared/CopView)
				if m:GetAttribute("Police") then
					if CopView.shows(m) then
						consider(pp.Position, pp.AssemblyLinearVelocity, pp.CFrame.LookVector, 3.65, 7.75)
					end
				else
					consider(pp.Position, pp.AssemblyLinearVelocity, pp.CFrame.LookVector, 3.6, 8.5)
				end
			end
		end
	end
	if trafficCtl == nil then
		local mod = script.Parent:FindFirstChild("TrafficController")
		local ok, tc = pcall(require, mod :: any)
		trafficCtl = if ok and mod then tc else false
	end
	if trafficCtl and trafficCtl.debugActive and trafficCtl.plan then
		local ok, act, knocked = pcall(trafficCtl.debugActive)
		local okP, plan = pcall(trafficCtl.plan)
		if ok and okP and type(act) == "table" and type(plan) == "table" and plan.cars then
			local t = workspace:GetServerTimeNow()
			for id, inst in act do
				local car = plan.cars[id]
				if car and not (knocked and knocked[id]) then
					local okS, pose, spd = pcall(Traffic.state, car, t)
					if okS and typeof(pose) == "CFrame" then
						-- (traffic poses sit on the road; a car's middle is ~2 studs up, like my chassis)
						consider(pose.Position + Vector3.new(0, 2, 0), pose.LookVector * (tonumber(spd) or 0), pose.LookVector, car.width / 2, car.length / 2)
					end
				end
			end
		end
	end
	if not bestPush then
		return nil, nil, nil
	end
	local u = bestDir.Unit
	return u:Dot(look), u:Dot(right), bestPush
end

local function driving(): boolean
	return player:GetAttribute("ClientMode") == "Driving"
end

local function carAttr(name: string, default: number): number
	local c = car
	local v = c and c.model:GetAttribute(name)
	return if type(v) == "number" then v else default
end

-- Called with or without a self argument.
local function args(first: any, ...: any): ...any
	if first == DriveController then
		return ...
	end
	return first, ...
end

function DriveController.getCar(): Model?
	return if car then car.model else nil
end

function DriveController.sim()
	return if car then car.view else nil
end

function DriveController.rollAngle(): number
	return 0
end

local function spikedNow(c: Car): boolean
	return (c.model:GetAttribute("SpikedUntil") or 0) > workspace:GetServerTimeNow()
end

function DriveController.state()
	local c = car
	local base = {
		boostMeter = meters.Boost.value,
		boostActive = meters.Boost.active or freeBoost,
		boostBurning = meters.Boost.active, -- real BOOST, not FLY's weaker one: what the button's ring lights for
		flyMeter = meters.Fly.value,
		flying = meters.Fly.active,
		-- (the FREE CAM, Controllers/FreeCamController: the views read as third person while it is on, so a first-person
		-- driver's body and glass show from outside; `camera` itself is untouched and reads true again when it ends)
		camera = if player:GetAttribute("FreeCam") == true then "Third" else camera,
	}
	if not c then
		base.speed, base.forward, base.grounded, base.airborne, base.airTime, base.height = 0, 0, true, false, 0, 0
		base.inCar, base.stick, base.spiked = false, false, false
		base.rpm, base.redline, base.gear, base.throttle, base.handbrake = 0, 1, 0, 0, false
		base.flipping, base.steer = false, 0
		return base
	end
	local d, a = c.drive, c.arcade
	base.speed = math.abs(d.speed or 0)
	base.forward = d.speed or 0
	base.grounded = a.grounded
	base.airborne = a.airborne
	base.airTime = a.airTime
	base.height = a.height
	base.inCar = true
	base.stick = a.stickActive or a.attach ~= nil -- (rolling onto a building wall: the camera turns too)
	base.spiked = spikedNow(c)
	base.rpm = d.rpm or 0
	base.redline = d.redline or 1
	base.gear = d.gear or 0
	base.throttle = d.throttle or 0
	base.pedal = d.pedal or 0 -- the gas as pressed (throttle above dips to 0 in every gear shift)
	base.handbrake = d.PBrake == true
	base.flipping = a.flipping ~= nil
	base.steer = steerNow -- -1..1, + right
	return base
end

function DriveController.setTouch(...: any)
	local throttle, steer, stickY, flat = args(...)
	touch.throttle = math.clamp(tonumber(throttle) or 0, -1, 1)
	touch.steer = math.clamp(tonumber(steer) or 0, -1, 1)
	touch.stickY = math.clamp(tonumber(stickY) or 0, -1, 1)
	touch.flat = flat == true
end

function DriveController.setHold(...: any)
	local name, down = args(...)
	local m = meters[name]
	if m then
		m.ui = down == true
	end
end

-- theirs = the other car's own speed toward me (traffic / cops pass it: Arcade.crash softens a
-- hit by who did the hitting); mode = "struck" / "headon" / "mine" (traffic), "ramcop" / "block"
-- (cops): see Arcade.crash
function DriveController.crash(...: any)
	local impulse, severity, theirs, mode = args(...)
	if car and typeof(impulse) == "Vector3" then
		Arcade.crash(car.arcade, impulse, tonumber(severity), tonumber(theirs), if type(mode) == "string" then mode else nil)
	end
end

-- a cop chasing me blocks my car (PoliceController blockHold): at most `along` studs/s toward it along
-- the flat direction n while my car presses against it (Arcade.blockAt)
function DriveController.block(...: any)
	local n, along = args(...)
	if car and typeof(n) == "Vector3" then
		Arcade.blockAt(car.arcade, n, tonumber(along) or 0)
	end
end

local function setCamera(mode: string, save: boolean)
	if mode ~= "First" and mode ~= "Third" or mode == camera then
		return
	end
	camera = mode
	changed:Fire("camera", mode)
	if save then
		Net.send("SettingSet", "camera", mode)
	end
end

local function keySteer(): number
	local s = 0
	if UserInputService:IsKeyDown(Enum.KeyCode.A) or UserInputService:IsKeyDown(Enum.KeyCode.Left) then
		s -= 1
	end
	if UserInputService:IsKeyDown(Enum.KeyCode.D) or UserInputService:IsKeyDown(Enum.KeyCode.Right) then
		s += 1
	end
	return s
end

function DriveController.action(...: any)
	local name = args(...)
	if name == "Camera" then
		setCamera(if camera == "Third" then "First" else "Third", true)
		return
	end
	if not car or not driving() then
		return
	end
	if name == "Reset" then
		Net.send("ResetCar")
	end
end

-- BOOST and FLY full at once, any wait after a let-go dropped (2026-11-07, user: "for platforms too when getting a quest to go up
-- platforms, make it so the boost /fly resets instantly when landing. Same with when going through rings/flying quests"): the
-- server's "JetsRefill" (VehicleService:refillJets: a quest's ring passed, a fall's respawn, bonus rings) and a landing that
-- landingRefill (below) says yes to. A burn under way goes on from full.
function DriveController.refillJets()
	for _, m in meters do
		m.value = 1
		m.heldAt = nil
		if not m.active then
			m.lastActive = -math.huge
		end
	end
end
-- (MissionController sets it) asked on each landing: the wheels down (Arcade.airborne ends) after `air` s in the air, `pos` =
-- the chassis: true = both meters full at once (Missions.Rules.JetRefill: a quest's platform)
DriveController.landingRefill = nil :: ((pos: Vector3, air: number) -> boolean)?

-- Hold meters: drain while burning, refill by JETS.Refill (by device, on the ground or in the air; on foot counts as the ground); the server mirrors them.
-- Returns true on a new FLY press (keys, pad or touch) while driving: two close together flip.
-- SKYDIVE 2 2026-11-23 (contract V2): sky = the skydive's ascent (step below): both jets burn for show, free of their meters, whatever
-- is held; Arcade's own FLY / BOOST forces stay off (Controllers/SkydiveController flies the car).
local function stepMeters(dt: number, c: Car?, allowed: boolean, sky: boolean?): boolean
	local now = os.clock()
	local dbg = DriveController.debugInput
	-- the car ended the flight (it rolled onto a building wall): FLY stays off until let go
	if c and c.arcade.endFly then
		c.arcade.endFly = nil
		local m = meters.Fly
		m.blocked = true
		if m.active then
			m.active = false
			m.lastActive = now
			Net.send("Ability", "Fly", false)
		end
	end
	local flyTap = false
	local freeWanted = player:GetAttribute("FlyBoostTouch") == true and (meters.Fly.ui or (dbg ~= nil and RunService:IsStudio()))
	local wheelsDown = c == nil or c.arcade.airborne ~= true
	-- a landing (the wheels down after time in the air): a quest's platform refills both meters at once (landingRefill)
	if c then
		if c.arcade.airborne == true then
			c.airFor = c.arcade.airTime or 0
		elseif c.airFor then
			local air = c.airFor
			c.airFor = nil
			local ask = DriveController.landingRefill
			if ask then
				local ok, yes = pcall(ask, c.chassis.Position, air)
				if ok and yes == true then
					DriveController.refillJets()
				end
			end
		end
	end
	local rules = if player:GetAttribute("TouchDevice") == true then JETS.Refill.Touch else JETS.Refill.Other
	for name, m in meters do
		local cfg = JETS[name]
		local rule: any = rules[name]
		local after = if wheelsDown then rule.Ground else rule.Air -- seconds after let-go; 0 = at once, finger or not; false = not here
		local held
		if dbg and RunService:IsStudio() then
			held = dbg[string.lower(name)] == true
		else
			held = m.ui or (m.pad and padDown(PAD_KEY[name])) or (UserInputService:IsKeyDown(HOLD_KEYS[name]) and not UserInputService:GetFocusedTextBox())
		end
		if name == "Fly" and held and not m.wasHeld and allowed and c ~= nil then
			flyTap = true
		end
		m.wasHeld = held
		if m.blocked and not held then
			m.blocked = nil
		end
		local want = held and allowed and c ~= nil and not m.blocked
		if sky then
			want = c ~= nil -- SKYDIVE 2 2026-11-23
		end
		if name == "Fly" and c and c.model:GetAttribute("RaceNoFly") == true then
			-- racing on a ground track (RaceService sets the car attribute RaceNoFly; races local copy 2026-11-06): no FLY,
			-- and no FLY press jumps or flips (the HUD dims the FLY ring: UI/RaceHud)
			want = false
			flyTap = false
		end
		if name == "Boost" and c and now < (c.arcade.boostCutUntil or 0) then
			want = false -- a hit knocked BOOST out (Arcade.crash: Crash.HitBoostCut); held, it relights after
		end
		if (name == "Boost" and freeWanted and meters.Fly.active) or (after ~= 0 and not wheelsDown and held and allowed) then
			-- FLY's own weaker burn (below) gains nothing: unless BOOST is held too, its meter holds still until FLY ends (user, 2026-11-04:
			-- "dont make it last longer and dont make it fill that fast, like have a delay we had when you were on the ground, just make the
			-- delay start from when fly is let go"). And in the air a refill by time waits for the button to be let go, not for the meter to run out
			-- under a finger ("the delay starts from when you let go of the button"). Never on the ground: a held button still refills there (user:
			-- "holding the boost button or fly button , it never recharges in ground that should not happen"), and fires again at MinStart.
			-- Its own field: lastActive also gives the over-flip its grace
			m.heldAt = now
		end
		if want and not m.active and (sky or m.value >= cfg.MinStart) then -- (SKYDIVE 2 2026-11-23: sky)
			m.active = true
			Net.send("Ability", name, true)
		elseif m.active and (not want or (m.value <= 0 and not sky)) then -- (SKYDIVE 2 2026-11-23: sky)
			m.active = false
			m.lastActive = now
			Net.send("Ability", name, false)
		end
		if m.active then
			-- the tutorial's FLY step: FLY never runs out (server attribute TutorialFly)
			if not sky and not (name == "Fly" and player:GetAttribute("TutorialFly") == true) then -- (SKYDIVE 2 2026-11-23: sky)
				m.value = math.max(0, m.value - dt / carAttr(name .. "Seconds", cfg.Seconds))
			end
			m.lastActive = now
		elseif if after == 0 then m.heldAt ~= now else after and now - math.max(m.lastActive, m.heldAt or m.lastActive) > after then
			m.value = math.min(1, m.value + dt / (cfg.Recharge * carAttr("JetRecharge", 1)))
		end
	end
	local free = freeWanted and meters.Fly.active and not meters.Boost.active and allowed and c ~= nil and now >= (c.arcade.boostCutUntil or 0)
	if free ~= freeBoost then
		freeBoost = free
		Net.send("Ability", "FlyBoost", free)
	end
	if c and sky then -- SKYDIVE 2 2026-11-23: the look only (DriveController.state): no jet force from Arcade
		Arcade.setBoost(c.arcade, false)
		Arcade.setFly(c.arcade, false)
	elseif c then
		Arcade.setBoost(c.arcade, meters.Boost.active or free, if meters.Boost.active then 1 else JETS.Boost.FlyPower)
		Arcade.setFly(c.arcade, meters.Fly.active)
	end
	return flyTap
end

-- tyre friction from the tune (x0.4 grip on spikes), set when it changes
local function applyFriction(c: Car, spiked: boolean)
	c.spikedOn = spiked
	local t = c.tune
	local k = if spiked then DriveConfig.Spike.Grip else 1
	local wf = c.model:FindFirstChild("Wheels")
	for _, n in { "FL", "FR", "RL", "RR" } do
		local w = wf and wf:FindFirstChild(n)
		if w and w:IsA("BasePart") then
			local cpp = w.CurrentPhysicalProperties
			local fr = (if string.find(n, "F") then t.FTireFriction else t.RTireFriction) * k
			w.CustomPhysicalProperties = PhysicalProperties.new(cpp.Density, math.clamp(fr, 0, 2), cpp.Elasticity, t.TireFrictionWeight, cpp.ElasticityWeight)
		end
	end
end

local function attach(model: Model)
	if car and car.model == model then
		return
	end
	local ch = model.PrimaryPart
	if not ch then
		return
	end
	if car then
		Arcade.destroy(car.arcade) -- a new car replaces the old one: its helper parts go
	end
	local tune = Tune.forCar(model)
	local d = Drive.new(model, tune)
	local a = Arcade.new(model, tune)
	car = {
		model = model,
		chassis = ch,
		tune = tune,
		drive = d,
		arcade = a,
		spikedOn = false,
		view = { model = model, chassis = ch, heading = a.heading, up = a.up, steer = 0, height = 0, grounded = true, airTime = 0, stickActive = false, speed = 0, drive = d, arcade = a },
	}
	applyFriction(car, false)
	lastTeleport = model:GetAttribute("TeleportSeq") or 0
	for _, m in meters do
		m.value, m.active, m.lastActive = 1, false, -math.huge
	end
	changed:Fire("inCar", true)
end

local function detach()
	if not car then
		return
	end
	Arcade.destroy(car.arcade) -- its invisible ramps / wall-ride pipes go with it
	car = nil
	touch.throttle, touch.steer, touch.stickY = 0, 0, 0
	for _, m in meters do
		m.active, m.ui = false, false
	end
	changed:Fire("inCar", false)
end

local function step(dt: number)
	local c = car
	if not c then
		stepMeters(dt, nil, false)
		return
	end
	local model = c.model
	if not model.Parent or not c.chassis.Parent then
		detach()
		return
	end
	if c.chassis.Anchored then
		return -- the server is moving it
	end
	local seq = model:GetAttribute("TeleportSeq") or 0
	if seq ~= lastTeleport then
		lastTeleport = seq
		Arcade.reset(c.arcade)
	end
	-- the upgrade stats can change while parked in the garage: rebuild the tune then (2026-11-21: and a body's own Accel / Traction / BoostScale;
	-- the sim reads BoostScale from its tune, so it gets the new one too)
	local top = carAttr("TopSpeed", Tune.DefaultTopSpeed)
	if top ~= c.tune.TopSpeed or carAttr("GripScale", 1) ~= c.tune.GripScale or carAttr("Accel", Tune.DefaultAccel) ~= c.tune.Accel
		or carAttr("Traction", 1) ~= c.tune.Traction or carAttr("BoostScale", 1) ~= c.tune.BoostScale then
		c.tune = Tune.forCar(model)
		c.arcade.tune = c.tune
		c.drive = Drive.new(model, c.tune)
		c.view.drive = c.drive
		applyFriction(c, c.spikedOn)
	end

	local axis, steer, handbrake = 0, 0, false
	local pitch = 0
	local gamepad = false
	local dbg = DriveController.debugInput
	local live = driving() and player:GetAttribute("TalkActive") ~= true
	if dbg and RunService:IsStudio() then
		axis, steer, handbrake = tonumber(dbg.axis) or 0, tonumber(dbg.steer) or 0, dbg.handbrake == true
		pitch = tonumber(dbg.pitch) or axis
		live = true
	elseif live and not UserInputService:GetFocusedTextBox() then
		if UserInputService:IsKeyDown(Enum.KeyCode.W) or UserInputService:IsKeyDown(Enum.KeyCode.Up) then
			axis += 1
		end
		if UserInputService:IsKeyDown(Enum.KeyCode.S) or UserInputService:IsKeyDown(Enum.KeyCode.Down) then
			axis -= 1
		end
		-- the gamepad drives only while no menu / panel has gamepad selection (the left stick and
		-- the d-pad move that selection; the HUD agent's panels sink A / B / X / Y themselves) and the
		-- gamepad virtual cursor is off (PanelHost, 2026-10-27: the left stick moves it)
		local padOn = GuiService.SelectedObject == nil and not GamepadService.GamepadCursorEnabled
		local pT, pB, pS, pY = 0, 0, 0, 0
		if padOn then
			pT, pB, pS, pY = pad.throttle, pad.brake, pad.steer, pad.stickY
		end
		pitch = axis + touch.throttle + pY + touch.stickY
		steer = keySteer()
		-- (no handbrake / drift input on any device since 2026-10-31, user: "remove drift from all devices":
		-- X / Left Ctrl and gamepad LB held the handbrake until then; a parked car still keeps it on, below)
		axis += touch.throttle + pT - pB
		steer += touch.steer + pS
		gamepad = pad.steer ~= 0 or os.clock() - pad.lastSteer < 1
	else
		handbrake = true
	end
	axis = math.clamp(axis, -1, 1)
	steer = math.clamp(steer, -1, 1)
	local throttle, brake = math.max(axis, 0), math.max(-axis, 0)
	local hold = model:GetAttribute("Frozen") == true
	if hold then
		throttle, brake, steer, pitch = 0, 0, 0, 0
	end
	-- a talk opened while rolling (2026-11-07: the talk prompt shows while driving, user: "the prompt to talk to a npc should
	-- show up when moving/driving"): the car eases to a stop as the talk opens (TALK_STOP: within ~10-15 studs, about half
	-- a second), so the talk stays well inside its range (TalkController's walk-away: the range + 18)
	if player:GetAttribute("TalkActive") == true and not (dbg and RunService:IsStudio()) then
		local v = c.chassis.AssemblyLinearVelocity
		local flat = math.sqrt(v.X * v.X + v.Z * v.Z)
		if flat > 0.5 then
			Arcade.settle(c.arcade, dt, TALK_STOP.Rate + flat / TALK_STOP.Span)
		end
	end
	steerNow = steer
	if math.abs(steer) >= JETS.Flip.DeadZone then
		lastSteerSide, lastSteerAt = if steer > 0 then 1 else -1, os.clock()
	end
	if pitch <= -JETS.Flip.DeadZone then
		lastBackAt = os.clock()
	end
	-- SKYDIVE 2 2026-11-23 (contract V2): THE SKYDIVE'S ASCENT (SkydiveService: player attribute SkyRide). The car flies itself up
	-- (Controllers/SkydiveController: its own force on this car, along Shared/Skydive.ascent's timetable; it reads the
	-- steering from state().steer): no drivetrain and no Arcade step meanwhile (their forces and air control would fight it;
	-- Arcade.reset leaves them at rest), no pedals, no flip, no jump; the jets burn for show. When it ends the car is this
	-- controller's again from a clean Arcade.
	if player:GetAttribute("SkyRide") ~= nil then
		if not skyRide then
			skyRide = true
			Arcade.reset(c.arcade)
		end
		stepMeters(dt, c, false, true)
		return
	elseif skyRide then
		skyRide = false
		Arcade.reset(c.arcade)
	end
	if stepMeters(dt, c, live and not hold) then
		-- FLY twice in quick succession: a flip toward the direction held now (pitch + = forward)
		local now = os.clock()
		if now - lastFlyTap <= JETS.Flip.DoubleTap then
			lastFlyTap = -math.huge
			if Arcade.flip(c.arcade, math.clamp(pitch, -1, 1), steer, top) then
				pcall(Net.send, "Flip") -- (quests: Flip x times; TrafficService checks the spin)
			end
		else
			-- any other press pops the car up off the ground at once, Rocket League's jump (2026-10-30,
			-- user: "make it so that tapping fly boost every time has a jump up like how it is next to
			-- cars"; DriveConfig.AChassis.Jump); held, the jets fly on from there. Next to another car too:
			-- the flip up and over it is gone (user, same day: "remove the thing where if you are close to a
			-- car it flips automatically and jumps. should just be like default fly is now"; carToFlipOver)
			Arcade.jump(c.arcade, JETS.Jump.Speed)
			lastFlyTap = now
		end
	end
	local spiked = spikedNow(c)
	if spiked ~= c.spikedOn then
		applyFriction(c, spiked)
	end
	local limit = if spiked then top * DriveConfig.Spike.TopSpeed else nil
	-- standing still with no pedal: the brakes hold it (DriveConfig.AChassis.StandHold, 2026-11-06: with no pedal there was no
	-- brake at a standstill, so a stopped car rolled down slopes and back and forth after a shove). Wheels down, stuck to a wall
	-- and flipping are the last step's; a FLY press's jump this step already reads as moving
	local SH = JETS.StandHold
	local arc = c.arcade
	local park = false
	if SH and SH.Below > 0 and not hold and math.abs(axis) < 0.05 and not freeBoost and not meters.Boost.active and not meters.Fly.active
		and arc.grounded and not arc.stickActive and arc.attach == nil and arc.flipping == nil then
		park = c.chassis.AssemblyLinearVelocity.Magnitude < (if c.standHold then SH.Off else SH.Below)
	end
	c.standHold = park
	Drive.step(c.drive, dt, {
		throttle = throttle,
		brake = brake,
		steer = steer,
		handbrake = handbrake,
		gamepad = gamepad,
		speedLimit = limit,
		hold = hold,
		park = park,
	})
	-- gas / gear: the ledge assist needs the pedals' direction when the car is stopped at a step;
	-- flat (touch controls): flying, forward pitch is a small lean + a push forward (back and the sides as on a
	-- keyboard); on a ramp jump steer is a flat turn
	Arcade.step(c.arcade, dt, c.drive.speed or 0, top, {
		steer = steer, pitch = math.clamp(pitch, -1, 1), gas = if hold then 0 else axis, gear = c.drive.gear,
		flat = touch.flat or (dbg ~= nil and dbg.flat == true and RunService:IsStudio()),
	})

	local v, a, d = c.view, c.arcade, c.drive
	v.heading = a.heading
	v.up = a.up
	v.steer = d.steer or 0
	v.height = a.height
	v.grounded = a.grounded
	v.airTime = a.airTime
	v.stickActive = a.stickActive
	v.speed = d.speed or 0
end

local function isMine(model: Instance): boolean
	return model:IsA("Model") and model:GetAttribute("Owner") == player.UserId and model:GetAttribute("Police") ~= true and model:GetAttribute("AChassis") == true
end

local KEY_ACTIONS: { [Enum.KeyCode]: string } = {
	[Enum.KeyCode.V] = "Camera",
	[Enum.KeyCode.ButtonR1] = "Camera",
	[Enum.KeyCode.Backspace] = "Reset",
	-- (R3: CameraController, tapped = zoom presets, held = "Reset"; Select (PS touchpad / Xbox View)
	-- opens the HUD focus since 2026-10-26)
}

function DriveController:Init()
	Net.listen("Profile", function(data)
		if type(data) == "table" and type(data.settings) == "table" then
			setCamera(data.settings.camera, false)
		end
	end)
end

function DriveController:Start()
	local keys = {}
	for key in KEY_ACTIONS do
		table.insert(keys, key)
	end
	-- held abilities are sunk too so nothing else reacts to them while driving
	for _, key in HOLD_KEYS do
		table.insert(keys, key)
	end
	for key in HOLD_PAD do
		table.insert(keys, key)
	end
	ContextActionService:BindActionAtPriority("RoadsterDriveActions", function(_, state, input)
		if GamepadService.GamepadCursorEnabled then
			return Enum.ContextActionResult.Pass -- (the virtual cursor's A is a click, not FLY)
		end
		if not driving() or not car then
			-- riding along in another player's car: V / RB still switch 1st / 3rd person
			-- (CameraController follows that car); nothing else drives
			if KEY_ACTIONS[input.KeyCode] == "Camera" and player:GetAttribute("Seat") == "PassengerSeat" then
				if state == Enum.UserInputState.Begin then
					DriveController.action("Camera")
				end
				return Enum.ContextActionResult.Sink
			end
			return Enum.ContextActionResult.Pass
		end
		local hold = HOLD_PAD[input.KeyCode]
		if hold then
			meters[hold].pad = state == Enum.UserInputState.Begin
		elseif state == Enum.UserInputState.Begin then
			local name = KEY_ACTIONS[input.KeyCode]
			if name then
				DriveController.action(name)
			end
		end
		return Enum.ContextActionResult.Sink
	end, false, Enum.ContextActionPriority.High.Value, table.unpack(keys))

	-- analog gamepad: triggers, left stick
	UserInputService.InputChanged:Connect(function(input)
		if input.KeyCode == Enum.KeyCode.ButtonR2 then
			pad.throttle = input.Position.Z
		elseif input.KeyCode == Enum.KeyCode.ButtonL2 then
			pad.brake = input.Position.Z
		elseif input.KeyCode == Enum.KeyCode.Thumbstick1 then
			local x = input.Position.X
			pad.steer = if math.abs(x) < 0.12 then 0 else (x - math.sign(x) * 0.12) / 0.88
			local y = input.Position.Y
			pad.stickY = if math.abs(y) < 0.2 then 0 else (y - math.sign(y) * 0.2) / 0.8
			pad.lastSteer = os.clock()
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if input.KeyCode == Enum.KeyCode.ButtonR2 then
			pad.throttle = 0
		elseif input.KeyCode == Enum.KeyCode.ButtonL2 then
			pad.brake = 0
		elseif input.KeyCode == Enum.KeyCode.Thumbstick1 then
			pad.steer = 0
			pad.stickY = 0
		elseif HOLD_PAD[input.KeyCode] then
			meters[HOLD_PAD[input.KeyCode]].pad = false
		end
	end)
	UserInputService.GamepadDisconnected:Connect(function()
		pad.throttle, pad.brake, pad.steer, pad.stickY = 0, 0, 0, 0
		meters.Boost.pad, meters.Fly.pad = false, false
	end)
	UserInputService.WindowFocusReleased:Connect(function()
		-- every hold goes with the window's focus, and a key or button still down when it comes back
		-- counts again only once let go (blocked): its release, made elsewhere, was never seen
		for _, m in meters do
			m.ui, m.pad, m.blocked = false, false, true
		end
	end)

	-- the server's refill (VehicleService:refillJets); its own thread (the remote may still be on its way)
	task.spawn(function()
		local ok, err = pcall(Net.listen, "JetsRefill", function()
			DriveController.refillJets()
		end)
		if not ok then
			warn("[DriveController] JetsRefill:", err)
		end
	end)

	local cars = workspace:WaitForChild("Cars")
	local function check(model: Instance)
		if isMine(model) then
			task.spawn(function()
				local m = model :: Model
				if not m.PrimaryPart then
					m:WaitForChild("Chassis", 10)
				end
				local wf = m:WaitForChild("Wheels", 10)
				if wf then
					for _, n in { "FL", "FR", "RL", "RR" } do
						wf:WaitForChild(n, 10)
					end
				end
				m:WaitForChild("#Weight", 10)
				if m.Parent and m.PrimaryPart then
					attach(m)
				end
			end)
		end
	end
	for _, m in cars:GetChildren() do
		check(m)
	end
	cars.ChildAdded:Connect(check)
	cars.ChildRemoved:Connect(function(m)
		if car and m == car.model then
			detach()
		end
	end)
	RunService.PreSimulation:Connect(step)
	task.spawn(function()
		while true do
			task.wait(2)
			if car then
				Arcade.refreshFilter(car.arcade)
			end
		end
	end)
end

return DriveController
