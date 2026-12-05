--!nonstrict
-- DriverPoseController: the seated driver's body in a Roadster, drawn procedurally on every
-- client (user: "the model character in car also clips through side and under the car too fix
-- that"). The stock sit animation folds the shins straight down, through the floor and out under
-- the car, and lets the arms hang through the doors. Every character in a Roadster's DriverSeat
-- (any player, any rig, dummies too) gets a driving pose instead, written after the Animator has
-- run (PreSimulation, Motor6D.Transform, like ArrestPoseController): thighs forward into the
-- footwell under the dash, knees a little bent, arms out to the yoke, head looking ahead over the
-- reclined back (the seat's Recline attribute). Accessories that would still poke out of the
-- cabin (wings, big hats, capes, tails) are hidden on this client while seated and come back on
-- exit (Handle.Transparency, so the first-person body hiding, which uses
-- LocalTransparencyModifier, stays independent). R15 and R6.
-- Seat fit (recline, sinking under the canopy, scaling very tall avatars) is CharacterService's.
-- Third person (2026-10-21, user: "the head is still there, why dont we just remove the player from
-- the car in third person and just have it the person in the garage you put"): a seated body is
-- hidden on this client unless this client's camera is inside that car's cabin (a passenger next
-- to you seen from your first-person seat, the driver seen from a passenger's zoomed-in camera);
-- your own seated body is always hidden, first person included (OnFootController's first-person
-- hiding now covers only driving unseated), but for the first-person arms below. From
-- outside, a car shows no occupant through the tinted glass. LocalTransparencyModifier only (on
-- this client), put back when the body leaves the seat. The garage / showroom and the menu chase
-- pose their own avatar clones (not in workspace.Cars), so they keep showing it.
-- First-person arms (2026-11-20, user: "in first person add the characters arms and have animations
-- adjust on left and right depending on the wheel turning. just jerkey arm animations so make the arms
-- sharp"): while I drive my own car in first person (DriveController.state().camera "First", not as a
-- passenger), my arm parts show (DriverPose.ARM_PARTS; the rest of me stays hidden) and my arms are
-- solved onto the yoke's grips at its real turn (Visuals.yoke; DriverPose.armRig / armPose, re-solved
-- only when the turn changes, the rig re-read with the accessory check). The yoke itself snaps to the
-- steering (DriverPose.Arms, Visuals animate). Third person, passengers and other players: as before.
-- Since 2026-11-21 (user: "fix first person hands so its not just hands but your entire arm in view.",
-- "ok but the model shouldnt just be hands it looks weird") the first-person eye sits further back
-- (CameraController) so the whole arms come into the picture, and my arm parts are drawn thinner on this
-- client while they show (thinArms, DriverPose.Arms.Thin), put back on every way out (armsOff).
-- Steering-wheel shake (2026-11-21, user: "for first person add a little shake on steering wheel"): while
-- my first-person arms show, DriverPose.shakeStep (speed, BOOST, off the ground, the sim's impacts) gives a
-- small turn the yoke is drawn with on top of its real one (Visuals.setYokeShake) and my hands follow it;
-- nothing else (the steering, the camera, other cars) sees it.
-- The arms OFF since 2026-11-21 (user: "ok for now remove all hands etc in first person model in live
-- game", "set it to normal"): with DriverPose.Arms.Show false my whole seated body stays hidden in first
-- person again (no arm parts shown, none thinned); the shake still runs on the yoke (shakeYoke).
-- Open bodies (2026-11-21, the Neon Rider bike; user: "Show the rider"): on a body whose BodyKits row has `rider`, the driver rides
-- it in that pose (DriverPose.riderPose) and shows from everywhere but their own first person; the passenger, in the Roadster's
-- right seat beside the bike, never shows; no accessory is hidden (there is no roof).

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local DriverPose = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("DriverPose"))
local Visuals = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Visuals"))
local BodyKits = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("BodyKits"))

local DriverPoseController = {}
-- test hook: true shows every seated body (pose checks from outside)
DriverPoseController.debugShowBodies = false

local localPlayer = Players.LocalPlayer
local DriveController: any = nil -- (Start) the camera setting, for the first-person arms
local CarVisualController: any = nil -- (Start) my car's visual model, whose yoke the hands hold

-- (the cabin box that accessory handles must stay inside, under the glass roof, is
-- DriverPose.CABIN / DriverPose.roofAt, shared with the menu's avatar clone)
local CHECK_EVERY = 0.5 -- seconds between accessory checks per driver
local DEFAULT_RIDE = 1.85

-- The driving pose itself (joint Transforms per rig and recline) is Shared/DriverPose, which
-- the main menu's avatar clone (Cinematic.MenuChase) uses too.

-- a thinned arm part: its own Size and CustomPhysicalProperties, and the Size set
type Thin = { was: Vector3, set: Vector3, physics: PhysicalProperties? }
type Rec = {
	char: Model,
	motors: { [string]: any },
	r6: boolean,
	hidden: { [BasePart]: number },
	checkAt: number,
	jumpHum: Humanoid?,
	body: { Instance }?, -- BaseParts and Decals for the third-person hiding
	bodyHidden: boolean?,
	car: Model?,
	tagWas: Enum.HumanoidDisplayDistanceType?, -- its name tag, while hidden (setTag)
	arms: any?, -- my first-person arms: DriverPose.armRig (nil = not shown)
	armAngle: number?, -- the yoke turn rec.arms was last solved at
	armParts: { [Instance]: boolean }?, -- my arm parts shown while the rest is hidden (visibility)
	thin: { [BasePart]: Thin }?, -- my arm parts drawn thinner (thinArms)
	shake: any?, -- my steering-wheel shake's state (DriverPose.newShake)
	shakeSet: number?, -- the shake last put on the yoke (radians)
	shakeVisual: Model?, -- the car visual it was put on
	open: boolean?, -- the car's body is an open one (its BodyKits row has `rider`)
	rider: { [string]: CFrame }?, -- the rider pose on it (DriverPose.riderPose; nil = none: the passenger, an R6 rig)
	seat: any?, -- SEATS 2026-11-24: the body's seat (BodyKits.seat), read with the accessory check
	held: any?, -- SEATS 2026-11-24: the driver's arms holding the yoke (DriverPose.armRig with the seat's `elbow`; nil = the fixed pose)
	heldAngle: number?, -- the yoke turn rec.held was last solved at
}
local recs: { [Model]: Rec } = {}

-- The car's ground frame (wheels on y = 0, -Z ahead); nil without its chassis.
local function groundOf(car: Model): CFrame?
	local ch = car.PrimaryPart
	return ch and ch.CFrame * CFrame.new(0, -(car:GetAttribute("RideHeight") or DEFAULT_RIDE), 0)
end

-- The cabin box (car ground frame) the camera must be in to see the seated bodies.
local CABIN_VIEW = { x = 2.7, y0 = 0.6, y1 = 4.3, z0 = -3.8, z1 = 4.3 }
local function cameraInCabin(car: Model): boolean
	local cam = workspace.CurrentCamera
	local ground = groundOf(car)
	if not cam or not ground then
		return false
	end
	local p = ground:PointToObjectSpace(cam.CFrame.Position)
	return math.abs(p.X) < CABIN_VIEW.x and p.Y > CABIN_VIEW.y0 and p.Y < CABIN_VIEW.y1 and p.Z > CABIN_VIEW.z0 and p.Z < CABIN_VIEW.z1
end

local function bodyOf(char: Model): { Instance }
	local list = {}
	for _, d in char:GetDescendants() do
		if d:IsA("BasePart") or d:IsA("Decal") then
			list[#list + 1] = d
		end
	end
	return list
end

-- Hide or show a seated body on this client (written every frame while hidden: your own first-
-- person hiding in OnFootController shows the body once when first person ends). `keep` = parts
-- left shown while the rest hides (my arms in first person).
local function setBody(rec: Rec, hide: boolean, keep: { [Instance]: boolean }?)
	if not hide and not rec.bodyHidden then
		return
	end
	if not rec.body then
		rec.body = bodyOf(rec.char)
	end
	-- re-checked every frame, but only a differing value is written (2026-10-24 perf pass: this
	-- runs for every seated player in the server, every frame)
	for _, d in rec.body :: { Instance } do
		local v = if hide and not (keep and keep[d]) then 1 else 0
		if d.Parent and (d :: any).LocalTransparencyModifier ~= v then
			(d :: any).LocalTransparencyModifier = v
		end
	end
	rec.bodyHidden = hide
end

-- Roblox's name tag over a seated head, hidden while that person sits in a car, on every client
-- (2026-10-29, user: "make it so when player is in car, their humanoid nametag isnt preset only when
-- out of it": the car's own nameplate, CarVisualController, carries the name); back as they leave the
-- seat (restore). (2026-10-27 to -29 it was hidden only for whoever shares MY car: the passenger's
-- name floated over the driver's chase view and the driver's over the passenger's.)
local function setTag(rec: Rec, hide: boolean)
	if hide == (rec.tagWas ~= nil) then
		return
	end
	local hum = rec.char:FindFirstChildOfClass("Humanoid")
	if not hum then
		rec.tagWas = nil
		return
	end
	if hide then
		rec.tagWas = hum.DisplayDistanceType
		hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	else
		hum.DisplayDistanceType = rec.tagWas :: Enum.HumanoidDisplayDistanceType
		rec.tagWas = nil
	end
end

-- the rig's joints by name: Motor6Ds, or AnimationConstraints (avatar joint upgrade)
local function motorsOf(char: Model): ({ [string]: any }, boolean)
	local m = {}
	for _, d in char:GetDescendants() do
		if DriverPose.isJoint(d) then
			m[d.Name] = d
		end
	end
	return m, char:FindFirstChild("Torso") ~= nil
end

-- A thinned arm part back to its own physics, and to its own Size unless something else has resized it
-- since (then that Size stands).
local function unthin(part: BasePart, t: Thin)
	if part.Parent then
		if part.Size == t.set then
			part.Size = t.was
		end
		part.CustomPhysicalProperties = t.physics
	end
end

-- My arm parts drawn DriverPose.Arms.Thin as thick, the length kept (2026-11-21: the whole arms in the
-- first-person picture without filling it). Size only on this client (a client's property writes don't
-- replicate): everyone else, and every other view of mine, keeps the avatar's own arms. Nothing reads the
-- arms' Size here: the joints sit on the parts' attachments / C0 / C1, which a Size write leaves alone, and
-- the Humanoid rescales only when its scale values change. Each part's density goes up by what its cross
-- section lost, so its mass and the car's (this client simulates my car with me in it) stay the same:
-- the car drives the same in first and third person. Parts gone since (an avatar reload) are dropped, new
-- ones thinned; parts already thin are left.
local function thinArms(rec: Rec, parts: { [Instance]: boolean })
	local thin = rec.thin or {}
	rec.thin = thin
	for part, t in thin do
		if not parts[part] then
			unthin(part, t)
			thin[part] = nil
		end
	end
	local k = DriverPose.Arms.Thin
	for part in parts do
		if thin[part] == nil and part:IsA("BasePart") then
			local was, physics = part.Size, part.CustomPhysicalProperties
			local p = part.CurrentPhysicalProperties
			part.Size = Vector3.new(was.X * k, was.Y, was.Z * k)
			part.CustomPhysicalProperties =
				PhysicalProperties.new(math.min(p.Density / (k * k), 100), p.Friction, p.Elasticity, p.FrictionWeight, p.ElasticityWeight)
			thin[part] = { was = was, set = part.Size, physics = physics }
		end
	end
end

-- My first-person arms off: the parts back to their own Size, the wrists (not in the seated pose)
-- straight, once.
local function armsOff(rec: Rec)
	if not rec.arms and not rec.armParts then
		return
	end
	for part, t in rec.thin or {} do
		unthin(part, t)
	end
	for _, side in { "Right", "Left" } do
		local w = rec.motors[side .. "Wrist"]
		if w then
			w.Transform = CFrame.identity
		end
	end
	rec.arms, rec.armAngle, rec.armParts, rec.thin = nil, nil, nil, nil
end

-- The steering-wheel shake off: my yoke back to its real turn, once.
local function shakeOff(rec: Rec)
	if rec.shakeVisual then
		Visuals.setYokeShake(rec.shakeVisual, 0)
	end
	rec.shake, rec.shakeSet, rec.shakeVisual = nil, nil, nil
end

-- The steering-wheel shake one step on, put on my car visual's drawn yoke (only when it changes); -> the
-- shake (radians). Runs while I drive in first person, with or without the arms (DriverPose.Arms.Show).
local function shakeYoke(rec: Rec, visual: Model?, st: any, now: number, dt: number): number
	if not visual then
		shakeOff(rec)
		return 0
	end
	local sim = DriveController.sim()
	local a = sim and sim.arcade
	rec.shake = rec.shake or DriverPose.newShake()
	local shake = DriverPose.shakeStep(rec.shake, now, dt, st.speed or 0, st.boostActive == true, st.airborne == true,
		a and a.impact or 0, a and a.impactAt)
	if shake ~= rec.shakeSet or visual ~= rec.shakeVisual then
		if rec.shakeVisual and rec.shakeVisual ~= visual then
			Visuals.setYokeShake(rec.shakeVisual, 0)
		end
		rec.shakeSet, rec.shakeVisual = shake, visual
		Visuals.setYokeShake(visual, shake)
	end
	return shake
end

-- The rider pose off: the root joint (which the seated pose never moves) back, once.
local function riderOff(rec: Rec)
	if rec.rider and rec.motors.Root then
		rec.motors.Root.Transform = CFrame.identity
	end
	rec.rider = nil
end

-- SEATS 2026-11-24: the held-yoke arms off: the wrists (not in the fixed pose) straight, once.
local function heldOff(rec: Rec)
	if not rec.held then
		return
	end
	for _, side in { "Right", "Left" } do
		local w = rec.motors[side .. "Wrist"]
		if w then
			w.Transform = CFrame.identity
		end
	end
	rec.held, rec.heldAngle = nil, nil
end

-- SEATS 2026-11-24: a driver on a seat with `elbow` (BodyKits.seat; the Lambro Cyclone's narrow cabin) as everyone else sees them:
-- the hands on the yoke of the car's visual at its turn, the elbows pointing the seat's way (DriverPose.armRig, the first-person arm
-- solver), re-read with the accessory check (`refresh`), re-solved only when the yoke turns; nil (and nothing held) for any other seat,
-- and until the visual and its yoke are there.
local function heldPose(rec: Rec, car: Model, R: number, refresh: boolean): { [string]: CFrame }?
	local seat = rec.seat
	local visual = if seat and seat.elbow and CarVisualController then CarVisualController.visualOf(car) else nil
	local frame, angle = Visuals.yoke(visual)
	local root = visual and visual.PrimaryPart
	if not frame or not root then
		heldOff(rec)
		return nil
	end
	if not rec.held or refresh then
		rec.held = DriverPose.armRig(rec.char, R, root.CFrame, frame, seat.elbow)
		rec.heldAngle = nil
		if not rec.held then
			return nil
		end
	end
	if angle ~= rec.heldAngle then
		rec.heldAngle = angle
		DriverPose.armPose(rec.held, angle)
	end
	return rec.held.out
end

local function restore(rec: Rec)
	heldOff(rec) -- SEATS 2026-11-24
	armsOff(rec)
	shakeOff(rec)
	riderOff(rec)
	setBody(rec, false)
	setTag(rec, false)
	for part, t in rec.hidden do
		if part.Parent then
			part.Transparency = t
		end
	end
	rec.hidden = {}
	if rec.jumpHum then
		if rec.jumpHum.Parent then
			rec.jumpHum:SetStateEnabled(Enum.HumanoidStateType.Jumping, true)
		end
		rec.jumpHum = nil
	end
end

-- Hide (locally) the accessory handles that reach outside the cabin box.
-- SEATS 2026-11-24: `seat` = the body's seat (BodyKits.seat): a body with its own seat also hides what reaches over its headTop.
local function checkAccessories(rec: Rec, carFrame: CFrame, seat: any?)
	for h, out in DriverPose.accessoriesOutside(rec.char, carFrame, seat) do
		if out and rec.hidden[h] == nil then
			rec.hidden[h] = h.Transparency
			h.Transparency = 1
		elseif not out and rec.hidden[h] ~= nil then
			h.Transparency = rec.hidden[h]
			rec.hidden[h] = nil
		end
	end
end

-- Drivers: whoever sits in a Roadster's DriverSeat (its Occupant, or the character its
-- SeatWeld holds, so the pose never waits on the Occupant property); the PassengerSeat's rider
-- (2026-10-21) gets the same seat pose with the arms in the lap.
local SEAT_NAMES = { "DriverSeat", "PassengerSeat" }
-- Per car: police or not, and its seats, looked up once and again every few seconds (2026-10-25
-- perf pass: the every-frame FindFirstChild / GetAttribute scan of every car was ~2.5 ms per
-- second in Studio). A car still missing a seat (streaming in) is looked at again after 1 s.
-- SEATS2 2026-11-24: a one-seat body (BodyKits.hasPassenger false) has all its seats with the driver's alone, so it is looked at
-- again every 5 s like any complete car, not every 1 s; while it is one-seat its Body is read each frame (`oneSeat`), so a body
-- change that gives it a passenger seat again is seen at once. Every other car: as before.
local carInfo: { [Model]: { police: boolean, seats: { { seat: Seat, passenger: boolean } }, at: number, oneSeat: string? } } = {}
local out: { [Model]: { car: Model, seat: Seat, passenger: boolean } } = {}
local sweptAt = 0
local function infoOf(car: Model, now: number)
	local info = carInfo[car]
	if not info or now >= info.at or (info.oneSeat ~= nil and car:GetAttribute("Body") ~= info.oneSeat) then
		local seats = {}
		for _, seatName in SEAT_NAMES do
			local seat = car:FindFirstChild(seatName)
			if seat and seat:IsA("Seat") then
				table.insert(seats, { seat = seat, passenger = seatName == "PassengerSeat" })
			end
		end
		local body = car:GetAttribute("Body")
		local oneSeat = if BodyKits.hasPassenger(body) then nil else tostring(body)
		local want = if oneSeat then #SEAT_NAMES - 1 else #SEAT_NAMES
		info = { police = car:GetAttribute("Police") == true, seats = seats, at = now + (if #seats >= want then 5 else 1), oneSeat = oneSeat }
		carInfo[car] = info
	end
	return info
end
local function drivers(now: number): { [Model]: { car: Model, seat: Seat, passenger: boolean } }
	table.clear(out)
	local cars = workspace:FindFirstChild("Cars")
	if not cars then
		return out
	end
	if now - sweptAt > 5 then
		sweptAt = now
		for car in carInfo do
			if not car.Parent then
				carInfo[car] = nil
			end
		end
	end
	for _, car in cars:GetChildren() do
		if car:IsA("Model") then
			local info = infoOf(car, now)
			if not info.police then
				for _, s in info.seats do
					local seat = s.seat
					local hum = seat.Occupant
					local char = hum and hum.Parent
					if not char then
						local w = seat:FindFirstChild("SeatWeld")
						local p1 = w and w:IsA("Weld") and w.Part1
						char = p1 and p1.Parent
					end
					if char and char:IsA("Model") and char:FindFirstChildOfClass("Humanoid") then
						out[char] = { car = car, seat = seat, passenger = s.passenger }
					end
				end
			end
		end
	end
	return out
end

-- me, alive in the world, driving my own car in first person (FREE CAM reads as third person), with the
-- screen my own (not a talk's or a quest reveal's camera, TalkActive, nor an Admin Abuse film's,
-- AdminCine): DriveController.state() then (speed, BOOST, ground for the shake), else nil
local function firstPersonDriver(char: Model, passenger: boolean): any?
	if char ~= localPlayer.Character or passenger or char.Parent == nil or DriveController == nil then
		return nil -- (everyone else's bodies stop here, before any lookup)
	end
	local hum = char:FindFirstChildOfClass("Humanoid")
	if not hum or hum.Health <= 0 or localPlayer:GetAttribute("ClientMode") ~= "Driving"
		or localPlayer:GetAttribute("TalkActive") == true or localPlayer:GetAttribute("AdminCine") ~= nil then
		return nil
	end
	local st = DriveController.state()
	return if st.camera == "First" then st else nil
end

-- The driving pose with my arms on the yoke of my car `visual`, or nil (no visual / yoke yet: the plain
-- pose). `refresh` re-reads the rig and where it sits against the yoke (with the accessory check); `shake`
-- = the steering-wheel shake on the drawn yoke (shakeYoke), which the hands follow.
local function armsPose(rec: Rec, visual: Model?, R: number, refresh: boolean, shake: number): { [string]: CFrame }?
	local frame, angle = Visuals.yoke(visual)
	local root = visual and visual.PrimaryPart
	if not frame or not root then
		return nil
	end
	if not rec.arms or refresh then
		rec.arms = DriverPose.armRig(rec.char, R, root.CFrame, frame)
		rec.armAngle = nil
		if not rec.arms then
			return nil
		end
		local parts = {}
		for _, d in rec.char:GetChildren() do
			if DriverPose.ARM_PARTS[d.Name] then
				parts[d] = true
			end
		end
		rec.armParts = parts
		thinArms(rec, parts)
	end
	-- the hands on the drawn (shaking) yoke
	angle += shake
	if angle ~= rec.armAngle then
		rec.armAngle = angle
		DriverPose.armPose(rec.arms, angle)
	end
	return rec.arms.out
end

local function step(dt: number)
	local now = os.clock()
	local seated = drivers(now)
	for char, rec in recs do
		if not seated[char] or not char.Parent then
			restore(rec)
			recs[char] = nil
		end
	end
	for char, info in seated do
		local rec = recs[char]
		if not rec then
			local motors, r6 = motorsOf(char)
			rec = { char = char, motors = motors, r6 = r6, hidden = {}, checkAt = 0 }
			recs[char] = rec
		end
		local R = tonumber(info.seat:GetAttribute("Recline")) or 0
		local refresh = now >= rec.checkAt
		local ground = if refresh then groundOf(info.car) else nil
		if refresh then
			-- an open body: the driver's rider pose from where the seat holds the root now (before this frame's pose: no frame
			-- in the car pose shows)
			local rider = BodyKits.get(info.car:GetAttribute("Body")).rider
			local root = char:FindFirstChild("HumanoidRootPart")
			local riding = if rider and not info.passenger and ground and root then DriverPose.riderPose(char, rider, ground:ToObjectSpace(root.CFrame)) else nil
			if not riding then
				riderOff(rec)
			end
			rec.open, rec.rider = rider ~= nil, riding
			rec.seat = BodyKits.seat(info.car:GetAttribute("Body"), info.passenger) -- SEATS 2026-11-24: the body's seat
		end
		local st = firstPersonDriver(char, info.passenger)
		local pose = nil
		if st then
			local visual = CarVisualController and CarVisualController.visualOf(info.car)
			local shake = shakeYoke(rec, visual, st, now, dt)
			if DriverPose.Arms.Show and not rec.rider then
				pose = armsPose(rec, visual, R, refresh, shake)
			end
		elseif rec.shake then
			shakeOff(rec)
		end
		if not pose then
			armsOff(rec)
			-- SEATS 2026-11-24: on a seat with `elbow` the driver holds the yoke (not in my own first person: my body is hidden there)
			local held = if not st and not info.passenger and not rec.rider and rec.seat and rec.seat.elbow then heldPose(rec, info.car, R, refresh) else nil
			if not held then
				heldOff(rec)
			end
			pose = rec.rider or held or DriverPose.pose(rec.r6, R, info.passenger)
		end
		for name, cf in pose do
			local m = rec.motors[name]
			if m then
				m.Transform = cf -- (a removed joint takes the write harmlessly until the check below)
			end
		end
		-- your own avatar: no jumping while seated, so nothing (Space is FLY in the car, a
		-- stray jump input, a touch jump button) can pop it out of the seat or stand it up,
		-- not even for a frame (user: "make player sit in the car why are they standing looks
		-- weird when they fly too")
		if char == localPlayer.Character and not rec.jumpHum then
			local hum = char:FindFirstChildOfClass("Humanoid")
			if hum then
				hum:SetStateEnabled(Enum.HumanoidStateType.Jumping, false)
				rec.jumpHum = hum
			end
		end
		if refresh then
			rec.checkAt = now + CHECK_EVERY
			-- joints rebuilt (new body parts): pick them up (checked here, not every frame)
			for _, m in rec.motors do
				if not m.Parent then
					rec.motors = motorsOf(char)
					break
				end
			end
			rec.body = nil -- picks up accessories / body parts added since
			if ground and not rec.open then
				checkAccessories(rec, ground, rec.seat) -- SEATS 2026-11-24: + the body's seat
			end
		end
		rec.car = info.car
	end
end

-- Third person: no occupant shows from outside (see the header); the garage keeps it. Runs after
-- the cameras and OnFootController's first-person hiding (this frame's camera position).
local function visibility()
	local garage = localPlayer:GetAttribute("ClientMode") == "Garage"
	local me = localPlayer.Character
	-- (heist, TALK) in a talk, the car you sit in shows its driver and passenger in the talk's shots
	local talkCar = if localPlayer:GetAttribute("TalkActive") == true and me and recs[me] then recs[me].car else nil
	for char, rec in recs do
		local car = rec.car
		if car and car.Parent then
			-- (an open body: its rider shows but to themself in first person; its passenger never)
			local hide = not DriverPoseController.debugShowBodies
				and not garage
				and (if rec.open then rec.rider == nil or firstPersonDriver(char, false)
					else (char == me or not cameraInCabin(car)) and not (talkCar ~= nil and car == talkCar))
			setBody(rec, hide, rec.armParts)
			setTag(rec, char ~= me)
		end
	end
end

function DriverPoseController:Init() end

function DriverPoseController:Start()
	local okD, dc = pcall(require, script.Parent:WaitForChild("DriveController"))
	DriveController = if okD then dc else nil
	local okC, cv = pcall(require, script.Parent:WaitForChild("CarVisualController"))
	CarVisualController = if okC then cv else nil
	local warned = false
	RunService.PreSimulation:Connect(function(dt: number)
		local ok, err = pcall(step, dt)
		if not ok and not warned then
			warned = true
			warn("[DriverPoseController]", err)
		end
	end)
	RunService:BindToRenderStep("SeatedBodyVisibility", Enum.RenderPriority.Camera.Value + 11, function()
		local ok, err = pcall(visibility)
		if not ok and not warned then
			warned = true
			warn("[DriverPoseController]", err)
		end
	end)
end

return DriverPoseController
