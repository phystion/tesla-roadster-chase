--!strict
--[[
	CharacterService: players as on-foot characters (2026-10-20, user: "players can go out of
	car"). CharacterAutoLoads is on; every character spawns next to its player's parked car
	(the first one too: no title menu, players join straight into the world at the Home lot).
	Getting in and out goes through the rig's invisible Seats (VehicleService adds them):
	the server seats a character with Seat:Sit, makes its parts Massless and moves them to
	the "Riders" collision group (collides with nothing, so a head poking through the roof
	never touches the world), and the car owner keeps network ownership of the whole
	assembly. On foot, characters are in the "Characters" group, which never collides with
	cars (no fling, no running people over); arrests are proximity based.

	Remotes: EnterCar (own car, in range, not locked or cuffed), ExitCar (slow
	enough; driver or passenger), CallCar (on foot and far from my car: the car comes to the road
	next to me and I get in; not during a chase or arrest; attributes CarFar / CallCarReadyAt;
	cooldown), RideCar(ownerUserId) (2026-10-21, user: "make it so a passenger can get in the
	car, only 1": another player's car, by its passenger door, its one PassengerSeat free, not
	in a chase or cuffed; the passenger door opens and shuts; a passenger never drives and is
	put out by that door, also when a chase of their own starts).
	Player attributes: Seat ("DriverSeat" | "PassengerSeat" | nil), SeatCar (owner UserId of
	the car I sit in). Car attribute DoorState: "Open" (driver's door) | "Passenger" | "Both" |
	"Closed".
	SKYDIVE 2026-11-22: ExitCar asks SkydiveService first: the driver in the air in Cloud Nine's jump zone with a parachute
	bails out (SkydiveService:bail); a dive or its put-back (attribute Skydive) refuses CALL CAR, DESPAWN and riding along.
	Races (RaceService, races local copy 2026-11-06): a racer can't get out, call or put away the car, or ride along, and
	nobody rides along in a racer's car; a racer's new character goes into the car at the last checkpoint
	(RaceService:onCharacter) instead of beside the car.

	API
	  CharacterService:seat(player, car, seatName) -> boolean
	  CharacterService:unseat(player, at: CFrame?, noPlace: boolean?)  (placed by the door)
	  CharacterService:vacate(car)                  everyone out (before a car is removed)
	  CharacterService:refit(player) / :refitCar(car)  fit seated bodies again after the car's body changed (SEATS 2026-11-24)
	  CharacterService:rideOf(player) -> (Model?, string?)
	  CharacterService:isDriving(player) -> boolean (own car, driver seat)
	  CharacterService:bodyOf(player) -> BasePart?  the car chassis while seated, else the root
	  CharacterService:root(player) -> BasePart?    HumanoidRootPart of a living character
	  CharacterService:placeBeside(player, car?)    stand by the driver's door
	  CharacterService:respawnAtLot(player, seated?) fresh car at the role lot, player by it
	  CharacterService:doorPoint(car) -> CFrame
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local PhysicsService = game:GetService("PhysicsService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Net"))
local Config = require(Shared:WaitForChild("Config"))

local R = Config.OnFoot
local CharacterService = {}

local FOOT, RIDE = "Characters", "Riders"
local CAR_GROUPS = { "PlayerCars", "Police" }

type Ride = { car: Model, seat: Seat, name: string, conn: RBXScriptConnection?, fit: any? } -- SEATS 2026-11-24: + fit (fitSeat's start)
local DriverPose = require(Shared:WaitForChild("DriverPose")) -- SEATS 2026-11-24: the exact head fit (headTopAt)
local SEAT_MIN_SCALE = require(Shared:WaitForChild("BodyKits")).Seat.MinScale -- SEATS 2026-11-24: its floor (x0.6)
local rides: { [Player]: Ride } = {}
local lastCall: { [Player]: number } = {}
local services: { [string]: any } = {}

local function svc(name: string): any
	local s = services[name]
	if s then
		return s
	end
	local m = script.Parent:FindFirstChild(name)
	if not m then
		return nil
	end
	local ok, mod = pcall(require, m)
	if ok and type(mod) == "table" then
		services[name] = mod
		return mod
	end
	return nil
end

local function group(name: string)
	pcall(function()
		PhysicsService:RegisterCollisionGroup(name)
	end)
end

function CharacterService:root(player: Player): BasePart?
	local c = player.Character
	local hum = c and c:FindFirstChildOfClass("Humanoid")
	local r = c and c:FindFirstChild("HumanoidRootPart")
	if hum and hum.Health > 0 and r and r:IsA("BasePart") then
		return r
	end
	return nil
end

local function humanoidOf(player: Player): Humanoid?
	local c = player.Character
	local hum = c and c:FindFirstChildOfClass("Humanoid")
	return if hum and hum.Health > 0 then hum else nil
end

local function setRiding(char: Model, on: boolean)
	for _, d in char:GetDescendants() do
		if d:IsA("BasePart") then
			if on then
				if d:GetAttribute("RE_Massless") == nil then
					d:SetAttribute("RE_Massless", d.Massless)
				end
				d.Massless = true
			else
				local was = d:GetAttribute("RE_Massless")
				if was ~= nil then
					d.Massless = was == true
					d:SetAttribute("RE_Massless", nil)
				end
			end
			d.CollisionGroup = if on then RIDE else FOOT
		end
	end
end

local function rayParams(): RaycastParams
	local p = RaycastParams.new()
	p.FilterType = Enum.RaycastFilterType.Exclude
	p.RespectCanCollide = true
	local list: { Instance } = {}
	for _, name in { "Cars", "LocalTraffic", "LocalEffects", "ChaseFx" } do
		local f = workspace:FindFirstChild(name)
		if f then
			table.insert(list, f)
		end
	end
	for _, pl in Players:GetPlayers() do
		if pl.Character then
			table.insert(list, pl.Character)
		end
	end
	p.FilterDescendantsInstances = list
	return p
end

-- A standing CFrame by the car: the driver's (left) side, else the right, else behind (the
-- passenger's (right) side first when passenger is true).
function CharacterService:doorPoint(car: Model, passenger: boolean?): CFrame
	local ch = car.PrimaryPart :: BasePart
	local cf = ch.CFrame
	local look = Vector3.new(cf.LookVector.X, 0, cf.LookVector.Z)
	look = if look.Magnitude > 1e-3 then look.Unit else Vector3.new(0, 0, -1)
	local params = rayParams()
	local spots = { Vector3.new(-6, 0, 0.5), Vector3.new(6, 0, 0.5), Vector3.new(0, 0, 11), Vector3.new(0, 0, -11) }
	if passenger then
		spots[1], spots[2] = spots[2], spots[1]
	end
	for _, off in spots do
		local p = cf:PointToWorldSpace(off)
		-- nothing solid between the car and the spot (walls, the garage bay)
		local wall = workspace:Raycast(ch.Position, p - ch.Position, params)
		if not wall then
			local hit = workspace:Raycast(p + Vector3.new(0, 6, 0), Vector3.new(0, -40, 0), params)
			if hit then
				local at = hit.Position + Vector3.new(0, 3.2, 0)
				return CFrame.lookAt(at, at + look)
			end
		end
	end
	local at = ch.Position + Vector3.new(0, 4, 0)
	return CFrame.lookAt(at, at + look)
end

function CharacterService:rideOf(player: Player): (Model?, string?)
	local r = rides[player]
	if r and r.car.Parent then
		return r.car, r.name
	end
	return nil, nil
end

function CharacterService:isDriving(player: Player): boolean
	local r = rides[player]
	return r ~= nil and r.car.Parent ~= nil and r.name == "DriverSeat" and r.car:GetAttribute("Owner") == player.UserId
end

function CharacterService:bodyOf(player: Player): BasePart?
	local r = rides[player]
	if r and r.car.Parent and r.car.PrimaryPart then
		return r.car.PrimaryPart
	end
	return self:root(player)
end

-- State clean-up when a ride ends for any reason (unseat, seat removed, death).
local function endRide(player: Player, r: Ride)
	if rides[player] ~= r then
		return
	end
	rides[player] = nil
	if r.conn then
		r.conn:Disconnect()
	end
	local char = player.Character
	if char then
		setRiding(char, false)
		-- an avatar scaled down to fit the cabin gets its own size back
		local scale = char:GetAttribute("RE_SeatScale")
		if type(scale) == "number" then
			char:SetAttribute("RE_SeatScale", nil)
			pcall(function()
				char:ScaleTo(scale)
			end)
		end
	end
	if r.name == "DriverSeat" and r.car.Parent and r.car:GetAttribute("Driver") == player.UserId then
		r.car:SetAttribute("Driver", 0)
	end
	-- seats stay Disabled while empty: walking past a car must never sit you in it
	if r.seat.Parent and not r.seat.Occupant then
		r.seat.Disabled = true
	end
	player:SetAttribute("Seat", nil)
	player:SetAttribute("SeatCar", nil)
end

-- Doors (2026-10-21, model pass; Visuals animates them on every client from the car's
-- "DoorState" attribute, style from "DoorStyle"): a door opens before the character gets in or
-- out of its seat and shuts after (onEnter / onRide / onExit), and opens when someone is put out
-- of a seat by anything else (an arrest). Each side keeps its own token; both open = "Both".
local doorSeq = 0
local doorOpen: { [Model]: { [string]: number } } = {}
local function doorState(car: Model)
	local d = doorOpen[car]
	local dr, pa = d ~= nil and d.driver ~= nil, d ~= nil and d.passenger ~= nil
	car:SetAttribute("DoorState", if dr and pa then "Both" elseif dr then "Open" elseif pa then "Passenger" else "Closed")
end
local function openDoor(car: Model, which: string?)
	local side = which or "driver"
	doorSeq += 1
	local d = doorOpen[car] or {}
	doorOpen[car] = d
	d[side] = doorSeq
	doorState(car)
end
local function closeDoor(car: Model, after: number, which: string?)
	local side = which or "driver"
	local d = doorOpen[car]
	local token = d and d[side]
	task.delay(after, function()
		local d2 = doorOpen[car]
		if d2 and d2[side] == token then
			d2[side] = nil
			if next(d2) == nil then
				doorOpen[car] = nil
			end
			if car.Parent then
				doorState(car)
			end
		end
	end)
end
local function doorOf(seatName: string): string
	return if seatName == "PassengerSeat" then "passenger" else "driver"
end

-- Seating a body (CharacterService:seat, and again by refit when the car's body changes: SEATS 2026-11-24, the code of :seat moved
-- here as it was). `ft` = what the sit started from: the SeatWeld's C0 / C1 as Seat:Sit made them and the body's upright sizes (the
-- head's top over the root, the hip joint under it, half the thigh's thickness), at the body's own size.
-- keep the whole body inside the cabin (user: "head also sticking out when driving"; "the
-- model character in car also clips through side and under the car"; 2026-10-21 "it needs to
-- be a little lower without clipping under car or sides, and also more upright"): recline
-- (seat attribute Recline), then sit the seat of the pants down on the cushion (seat
-- attribute MinButt, chassis space: a little into the soft cushion; lifted when the default
-- sit leaves it lower, never more than MaxSink down), so every body sits as low as the seat
-- allows and the hips never go through the seat or the floor. `fit` returns how far the head top
-- then still reaches above MaxHead (chassis space), for the scaling below.
-- SEATS 2026-11-24: a seat with the attribute HeadTop (a body whose BodyKits row has `seat`: VehicleService placeSeats) is fitted
-- EXACTLY: the head's highest point as every client draws it seated (DriverPose.headTopAt: the head carried through the rig's own
-- joints in DriverPose's seated pose, its neck turned level) is kept under HeadTop (chassis space), the avatar scaled by the share
-- that puts it there (the seat of the pants stays on MinButt, so everything over it shrinks in proportion), never under
-- BodyKits.Seat.MinScale (x0.6) of its own size. A seat without HeadTop (every body without `seat`) is fitted as before, line for line.
type Fit = { base: CFrame, c1: CFrame, headUp: number, hipDrop: number, thighHalf: number }
local function fitSeat(char: Model, s: Seat, sw: Weld, chassis: BasePart, ft: Fit, passenger: boolean)
	local headUp, hipDrop, thighHalf = ft.headUp, ft.hipDrop, ft.thighHalf
	local function fit(w: Weld, base: CFrame): number
		local recline = math.rad(s:GetAttribute("Recline") or 0)
		w.C0 = base * CFrame.Angles(recline, 0, 0)
		local rootCF = s.CFrame * w.C0 * w.C1:Inverse()
		local function chassisY(p: Vector3): number
			return chassis.CFrame:PointToObjectSpace(rootCF:PointToWorldSpace(p)).Y
		end
		local top = chassisY(Vector3.new(0, headUp, 0))
		local sink = 0
		local minButt = s:GetAttribute("MinButt")
		if type(minButt) == "number" then
			local butt = chassisY(Vector3.new(0, -hipDrop, 0)) - thighHalf
			sink = math.clamp(butt - minButt, -0.4, tonumber(s:GetAttribute("MaxSink")) or 0.8)
		end
		w.C0 = CFrame.new(0, -sink, 0) * w.C0
		local maxHead = s:GetAttribute("MaxHead")
		if type(maxHead) ~= "number" then
			return 0
		end
		return math.max(0, top - sink - maxHead)
	end
	local base = ft.base
	-- SEATS 2026-11-24: the exact fit (HeadTop)
	local cap, minButt = s:GetAttribute("HeadTop"), s:GetAttribute("MinButt")
	local m = if type(cap) == "number" and type(minButt) == "number" then DriverPose.measure(char) else nil
	if m and m.headChain then
		local R = tonumber(s:GetAttribute("Recline")) or 0
		local function headTop(k: number): number
			return DriverPose.headTopAt(m, chassis.CFrame:ToObjectSpace(s.CFrame * sw.C0 * sw.C1:Inverse()), R, passenger, k) or -math.huge
		end
		fit(sw, base)
		local top = headTop(1)
		if top - cap > 0.005 and char:GetAttribute("RE_SeatScale") == nil then
			local scale = char:GetScale()
			local c1 = sw.C1
			local f = 1
			-- twice at most: a second step only when the seat of the pants could not stay on MinButt (MaxSink)
			for _ = 1, 2 do
				if top - cap <= 0.005 or f <= SEAT_MIN_SCALE then
					break
				end
				local nf = math.clamp(f * (cap - minButt) / math.max(top - minButt, 1e-3), SEAT_MIN_SCALE, 1)
				if not pcall(function()
					char:ScaleTo(scale * nf)
				end) then
					break
				end
				f = nf
				char:SetAttribute("RE_SeatScale", scale)
				sw.C1 = CFrame.new(c1.Position * f) * c1.Rotation
				headUp, hipDrop, thighHalf = ft.headUp * f, ft.hipDrop * f, ft.thighHalf * f
				fit(sw, base)
				top = headTop(f)
			end
		end
		return
	end
	local over = fit(sw, base)
	-- still too tall for the canopy: scale the avatar down a little and keep it seated
	-- (2026-10-21: un-sitting to re-sit at the new size failed, Seat:Sit refuses a humanoid
	-- that has just left, and the rider fell through the world). endRide gives the size
	-- back. The SeatWeld lives in the seat, outside the character, so ScaleTo leaves it
	-- alone: the root's offset above the seat shrinks with the body here.
	if over > 0.03 and char:GetAttribute("RE_SeatScale") == nil then
		local scale = char:GetScale()
		local f = math.clamp(1 - over / math.max(1.5, headUp + 0.8), 0.78, 1)
		local c1 = sw.C1
		if pcall(function()
			char:ScaleTo(scale * f)
		end) then
			char:SetAttribute("RE_SeatScale", scale)
			sw.C1 = CFrame.new(c1.Position * f) * c1.Rotation
			headUp, hipDrop, thighHalf = headUp * f, hipDrop * f, thighHalf * f
			fit(sw, base)
		end
	end
end

function CharacterService:seat(player: Player, car: Model, seatName: string): boolean
	local hum = humanoidOf(player)
	local char = player.Character
	local seat = car:FindFirstChild(seatName)
	local chassis = car.PrimaryPart
	if not hum or not char or not chassis or not (seat and seat:IsA("Seat")) then
		return false
	end
	local s = seat :: Seat
	if s.Occupant and s.Occupant ~= hum then
		return false
	end
	local cur = rides[player]
	if cur then
		if cur.seat == s then
			return true
		end
		self:unseat(player, nil, true)
	end
	-- how far the head reaches above the root (any rig, any avatar height), measured upright
	local root = char:FindFirstChild("HumanoidRootPart") :: BasePart?
	local head = char:FindFirstChild("Head") :: BasePart?
	local headUp = if root and head then root.CFrame:PointToObjectSpace(head.Position).Y + head.Size.Y / 2 else 2.2
	-- and where the seat of the pants is: the hip joint below the root, plus half the thigh's
	-- thickness (the driving pose lays the thighs forward on the cushion), R15 or R6
	local hipDrop, thighHalf = 0.45, 0.5
	for _, name in { "RightHip", "Right Hip" } do
		local m = char:FindFirstChild(name, true)
		if root and m and m:IsA("Motor6D") and m.Part0 and m.Part1 then
			hipDrop = -root.CFrame:PointToObjectSpace((m.Part0.CFrame * m.C0).Position).Y
			thighHalf = m.Part1.Size.Z / 2
			break
		elseif root and m and m:IsA("AnimationConstraint") and m.Attachment0 and m.Attachment1 then
			-- avatars with Roblox's avatar joint upgrade
			hipDrop = -root.CFrame:PointToObjectSpace(m.Attachment0.WorldPosition).Y
			local leg = m.Attachment1.Parent
			if leg and leg:IsA("BasePart") then
				thighHalf = leg.Size.Z / 2
			end
			break
		end
	end
	local function sitDown(): Weld?
		char:PivotTo(s.CFrame * CFrame.new(0, 2.5, 0))
		s.Disabled = false
		s:Sit(hum)
		local w = s:FindFirstChild("SeatWeld")
		return if w and w:IsA("Weld") then w else nil
	end
	local sw = sitDown()
	if not sw then
		-- Seat:Sit refused (a humanoid that only just left a seat can't sit again at once):
		-- never register a ride without a weld, a rider in "Riders" would fall through the world
		s.Disabled = true
		return false
	end
	-- SEATS 2026-11-24: the fit and the scaling moved into fitSeat (below) unchanged, so a body change can run them again (refit);
	-- what they start from is kept with the ride
	local ft: Fit = { base = sw.C0, c1 = sw.C1, headUp = headUp, hipDrop = hipDrop, thighHalf = thighHalf }
	if chassis then
		fitSeat(char, s, sw, chassis, ft, seatName == "PassengerSeat")
	end
	setRiding(char, true)
	local r: Ride = { car = car, seat = s, name = seatName, conn = nil, fit = ft }
	rides[player] = r
	r.conn = s:GetPropertyChangedSignal("Occupant"):Connect(function()
		if s.Occupant ~= hum then
			endRide(player, r)
		end
	end)
	if seatName == "DriverSeat" then
		car:SetAttribute("Driver", player.UserId)
	end
	player:SetAttribute("Seat", seatName)
	player:SetAttribute("SeatCar", car:GetAttribute("Owner"))
	-- the car's owner simulates the whole assembly, passengers included
	local owner = Players:GetPlayerByUserId(car:GetAttribute("Owner") or 0)
	if owner then
		pcall(function()
			chassis:SetNetworkOwner(owner)
		end)
	end
	return true
end

-- SEATS 2026-11-24: the car's body changed under a seated player (VehicleService placeSeats moved the seat or changed its numbers):
-- the body gets its own size back and is fitted again to the seat as it is now, as if it had just sat down (fitSeat), still seated.
function CharacterService:refit(player: Player)
	local r = rides[player]
	local char = player.Character
	local chassis = r and r.car.Parent and r.car.PrimaryPart
	local sw = r and r.seat:FindFirstChild("SeatWeld")
	if not r or not r.fit or not char or not chassis or not (sw and sw:IsA("Weld")) then
		return
	end
	local scale = char:GetAttribute("RE_SeatScale")
	if type(scale) == "number" then
		char:SetAttribute("RE_SeatScale", nil)
		pcall(function()
			char:ScaleTo(scale)
		end)
	end
	sw.C1 = r.fit.c1
	sw.C0 = r.fit.base
	fitSeat(char, r.seat, sw, chassis, r.fit, r.name == "PassengerSeat")
end

-- SEATS 2026-11-24: everyone seated in `car` refitted (VehicleService:applyLook, after a body change moved its seats).
function CharacterService:refitCar(car: Model)
	for player, r in rides do
		if r.car == car then
			self:refit(player)
		end
	end
end

local SEAT_BACK = 3 -- studs from the seat that count as "put back in the car by its own client" after an exit (EXIT IN THE AIR 2)
function CharacterService:unseat(player: Player, at: CFrame?, noPlace: boolean?)
	local r = rides[player]
	if not r then
		return
	end
	local char = player.Character
	if char then
		setRiding(char, false)
	end
	local weld = r.seat:FindFirstChild("SeatWeld")
	if weld then
		weld:Destroy()
	end
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if hum then
		hum.Sit = false
	end
	local passenger = r.name == "PassengerSeat"
	local spot = if noPlace or not r.car.Parent then nil else (at or self:doorPoint(r.car, passenger))
	if spot and (r.name == "DriverSeat" or passenger) then
		openDoor(r.car, doorOf(r.name))
		closeDoor(r.car, 0.9, doorOf(r.name))
	end
	local seat0 = r.seat.Position -- (EXIT IN THE AIR 2: where the seat was at the exit)
	endRide(player, r)
	if char and spot then
		local place = spot :: CFrame
		char:PivotTo(place)
		local root = char:FindFirstChild("HumanoidRootPart")
		if root and root:IsA("BasePart") then
			root.AssemblyLinearVelocity = Vector3.zero
			-- the owning client can still hold the old seated pose for a frame or two and put
			-- the character back in the car: place it again until it sticks
			for _, t in { 0.15, 0.4 } do
				task.delay(t, function()
					if player.Character == char and not rides[player] and root.Parent then
						-- EXIT IN THE AIR 2026-11-24 (user: "jumping out of car you still get stuck in the air for a second before
						-- eventually falling"): a body that has only FALLEN from the place (lower, hardly moved sideways) was not put
						-- back in the car by its client: leave it falling. (This check used to lift it back up to the door's height
						-- with no speed 0.4 s after an exit in the air: 0.4 s of falling is 15 studs, over the 4 it allows.)
						-- EXIT IN THE AIR 2 2026-11-28 (user: "leaving car i still get stuck in the air for a period of time - no glider -
						-- thats when getting chased"): the rule above still lifted a falling body back up to the door's height, with no
						-- speed, whenever it had also moved more than 4 studs SIDEWAYS in those 0.4 s: a player steering the fall or
						-- running (16 studs/s x 0.4 = 6.4; a sprint 9.6), which is what one does when chased. On the ground the same rule
						-- pulled a player who ran off at once back to the door. Now only a body that is BACK IN THE CAR is placed again
						-- (within SEAT_BACK of the seat, where it was or where it is now, and not below the place): what the check is for.
						local off = root.Position - place.Position
						local seatNow = if r.seat.Parent then r.seat.Position else seat0
						local nearSeat = (root.Position - seat0).Magnitude <= SEAT_BACK or (root.Position - seatNow).Magnitude <= SEAT_BACK
						if nearSeat and off.Y > -2 and off.Magnitude > 2 then
							char:PivotTo(place)
							root.AssemblyLinearVelocity = Vector3.zero
						end
					end
				end)
			end
		end
	end
end

-- ArrestService: the officer opens the driver's door (closes itself after `closeAfter` s).
function CharacterService:openDriverDoor(car: Model, closeAfter: number)
	openDoor(car, "driver")
	closeDoor(car, closeAfter, "driver")
end

function CharacterService:vacate(car: Model)
	for player, r in rides do
		if r.car == car then
			self:unseat(player)
		end
	end
end

local PLACE_CHECKS = { 0.15, 0.35, 0.7, 1.2 } -- s after placing
local PLACE_NEAR = 4 -- studs from the door (or the spawn) that count as there
-- SPRINT 2026-11-28: 18 (a walk at 16 + room) or, with the sprint, its speed + the same room (Config.OnFoot.Sprint.Speed 24 -> 26)
local PLACE_WALK = math.max(18, ((Config.OnFoot and Config.OnFoot.Sprint and tonumber(Config.OnFoot.Sprint.Speed)) or 16) + 2) -- studs/s a character could have gone since
function CharacterService:placeBeside(player: Player, car: Model?)
	local char = player.Character
	local VS = svc("VehicleService")
	car = car or (VS and VS:getCar(player))
	if not char or not car or not car.PrimaryPart then
		return
	end
	local m = car :: Model
	local place = self:doorPoint(m)
	char:PivotTo(place)
	-- a fresh character can still be put on its spawn by the engine after this: check again, against the door, not the car. Since the
	-- spawn moved onto the Home lot (2026-11-03) it is 5-21 studs from 6 of the lot's 30 car spots, which "more than 25 from the car" let
	-- through (2026-11-04, user: "make sure player spawns next to car, now sometimes the player isnt spawning right next to its car").
	-- Back if it stands on the spawn, or further from the door than it could have walked by itself
	for _, t in PLACE_CHECKS do
		task.delay(t, function()
			local root = self:root(player)
			if not root or not m.Parent or player.Character ~= char or rides[player] then
				return
			end
			local off = (root.Position - place.Position).Magnitude
			if off <= PLACE_NEAR then
				return
			end
			local sl = workspace:FindFirstChild("SpawnLocation")
			local onSpawn = sl ~= nil and sl:IsA("BasePart") and Vector3.new(root.Position.X - sl.Position.X, 0, root.Position.Z - sl.Position.Z).Magnitude <= PLACE_NEAR
			if onSpawn or off > PLACE_NEAR + t * PLACE_WALK then
				char:PivotTo(place)
				root.AssemblyLinearVelocity = Vector3.zero
			end
		end)
	end
end

-- A fresh car at the role's lot with the player beside it (or in it).
function CharacterService:respawnAtLot(player: Player, seated: boolean?)
	local VS = svc("VehicleService")
	if not VS or not player.Parent then
		return
	end
	self:unseat(player, nil, true)
	local car = VS:spawn(player)
	if not self:root(player) then
		return -- dead: CharacterAdded puts the new character by the car
	end
	if seated then
		if not self:seat(player, car, "DriverSeat") then
			self:placeBeside(player, car)
		end
	else
		self:placeBeside(player, car)
	end
end

local function blocked(player: Player): boolean
	return player:GetAttribute("Cuffed") ~= nil -- being arrested by the AI police
end

-- SKYDIVE 2026-11-22: a skydive under way or its put-back (player attribute Skydive, SkydiveService): no CALL CAR, no
-- DESPAWN, no riding along (the car is waiting to be put on the islet or the runway)
local function diving(player: Player): boolean
	-- (SKYDIVE 2 2026-11-23: the ascent too, attribute SkyRide)
	-- (SKYDIVE 3 2026-11-26: and the intro, attribute SkyIntro: the film plays, the car is taken, the body is held)
	return player:GetAttribute("Skydive") ~= nil or player:GetAttribute("SkyRide") ~= nil or player:GetAttribute("SkyIntro") ~= nil
end

-- In a race (count to return): no getting out, no calling / despawning the car, no riding along.
local function racing(player: Player): boolean
	local RS = svc("RaceService")
	if not RS or not RS.isRacing then
		return false
	end
	local ok, r = pcall(RS.isRacing, RS, player)
	return ok and r == true
end

-- Why a press did nothing, to the player (Lib/Notices -> UI/Notice; 2026-11-07, user: "Notifications for whenever you can't
-- access stuff"). The client says most of these itself and doesn't send (OnFootController); these are the server's word.
local function tell(player: Player, key: string?, n: number?)
	if key then
		pcall(function()
			require((script.Parent.Parent :: any).Lib.Notices).tell(player, key, n)
		end)
	end
end

local DOOR_LEAD, DOOR_HOLD = 0.4, 0.6
local pending: { [Player]: boolean } = {}

local function onEnter(player: Player)
	local VS = svc("VehicleService")
	local car = VS and VS:getCar(player)
	local root = CharacterService:root(player)
	if not car or not root or rides[player] or pending[player] or blocked(player) then
		return
	end
	if diving(player) then -- SKYDIVE 3 2026-11-26: no ENTER in the intro, a dive or its put-back (the islet's car waits after the landing: SkyCar is no block)
		return
	end
	local ch = car.PrimaryPart :: BasePart
	if (root.Position - ch.Position).Magnitude > R.EnterRange + 2 then
		return
	end
	if (car:GetAttribute("LockedUntil") or 0) > workspace:GetServerTimeNow() then
		Net.fire(player, "Event", { type = "Locked", until_ = car:GetAttribute("LockedUntil") })
		return
	end
	pending[player] = true
	openDoor(car)
	task.delay(DOOR_LEAD, function()
		pending[player] = nil
		if player.Parent and car.Parent and not rides[player] and not blocked(player) and CharacterService:root(player) then
			CharacterService:seat(player, car, "DriverSeat")
		end
		closeDoor(car, DOOR_HOLD)
	end)
end

-- Getting out works at any speed (2026-10-27, user, on a complaint that getting out of vehicles is
-- buggy: "it waits for you to stop to get out. So make it so you can always get out"): it used to
-- refuse over Config.OnFoot.ExitMaxSpeed, and checked again after the door opened, so a car still
-- speeding up opened its door and kept you in. Now you are put beside the car where it is, and the
-- empty car rolls on.
local function onExit(player: Player)
	local r = rides[player]
	if r and not blocked(player) and racing(player) then
		tell(player, "racing")
	end
	if not r or pending[player] or blocked(player) or racing(player) then
		return
	end
	-- SKYDIVE 2 2026-11-23 (contract V2): on the skydive's ascent (SkydiveService: player attribute SkyRide) nobody gets out: the car
	-- can't be stopped, and at the top the service takes the driver out itself
	if player:GetAttribute("SkyRide") ~= nil or player:GetAttribute("SkyIntro") ~= nil then -- (SKYDIVE 3 2026-11-26: nor in the intro)
		return
	end
	-- SKYDIVE 2026-11-22: the driver in the air inside Cloud Nine's jump zone with a parachute bails out (SkydiveService: out
	-- where the car is, at its speed, the car taken away, the dive begins); anything else (SkydiveService:canBail says no) gets
	-- out exactly as before
	if r.name == "DriverSeat" then
		local SD = svc("SkydiveService")
		-- SKYDIVE review: canBail in a pcall too, so an error in it can never take EXIT away from every driver
		local okC, can = false, false
		if SD and SD.canBail then
			okC, can = pcall(SD.canBail, SD, player, r.car)
		end
		if okC and can == true then
			local ok, done = pcall(SD.bail, SD, player, r.car)
			if ok and done then
				return
			end
		end
	end
	local which = doorOf(r.name)
	pending[player] = true
	openDoor(r.car, which)
	task.delay(DOOR_LEAD * 0.75, function()
		pending[player] = nil
		if rides[player] == r and not blocked(player) then
			CharacterService:unseat(player)
		end
		closeDoor(r.car, DOOR_HOLD + 0.2, which)
	end)
end

-- Ride along (RideCar): another player's car, standing by its passenger (right) door, its one
-- PassengerSeat free, the car about stopped; not in a chase (the police chase you, not the car),
-- not cuffed, not already seated. The passenger door opens, you sit, it shuts.
local PASSENGER_DOOR = Vector3.new(3.4, 0, 0.2) -- chassis space
local RIDE_RANGE = 10
local ridePending: { [Model]: boolean } = {}

local function onRide(player: Player, ownerId: number)
	if ownerId == player.UserId or rides[player] or pending[player] or blocked(player) or (player:GetAttribute("Heat") or 0) > 0 or racing(player)
		or diving(player) then -- (SKYDIVE 2026-11-22)
		return
	end
	local owner = Players:GetPlayerByUserId(ownerId)
	if owner and racing(owner) then
		tell(player, "theyRacing")
		return -- nobody rides along in a race
	end
	local VS = svc("VehicleService")
	local car = owner and VS and VS:getCar(owner)
	local root = CharacterService:root(player)
	local ch = car and car.PrimaryPart
	if not car or not ch or not root or ridePending[car] then
		return
	end
	local seat = car:FindFirstChild("PassengerSeat")
	if not (seat and seat:IsA("Seat")) or seat.Occupant or seat:FindFirstChild("SeatWeld") then
		return -- one passenger only
	end
	if (root.Position - ch.CFrame:PointToWorldSpace(PASSENGER_DOOR)).Magnitude > RIDE_RANGE then
		return
	end
	if ch.AssemblyLinearVelocity.Magnitude > R.ExitMaxSpeed then
		return
	end
	pending[player] = true
	ridePending[car] = true
	openDoor(car, "passenger")
	task.delay(DOOR_LEAD, function()
		pending[player] = nil
		ridePending[car] = nil
		local s = car:FindFirstChild("PassengerSeat")
		if player.Parent and car.Parent and s and s:IsA("Seat") and not s.Occupant and not rides[player] and not blocked(player)
			and CharacterService:root(player) then
			CharacterService:seat(player, car, "PassengerSeat")
		end
		closeDoor(car, DOOR_HOLD, "passenger")
	end)
end

-- Call the car (user: "make it so you can spawn in the vehicle when you get too far from it"):
-- on foot, alive, the car more than CallCarFar studs away (or gone), and not in a chase, being
-- arrested, cuffed, or with the car put away by the menu / garage. The car comes to the road
-- next to you (spawn-guarded, VehicleService:callPoint) and you are seated as its driver.
-- Adversarial: never during a chase (no escaping the police or the fine), the car comes to
-- you and never you to a place (no free travel), CallCarCooldown s between calls.
local CALL_COOLDOWN = math.max(R.CallCarCooldown or 0, 15)
local CALL_FAR = R.CallCarFar or 120

local function callable(player: Player): boolean
	if rides[player] or pending[player] or blocked(player) or (player:GetAttribute("Heat") or 0) > 0 or racing(player)
		or diving(player) then -- (SKYDIVE 2026-11-22)
		return false
	end
	local Chase = svc("ChaseService")
	if Chase and Chase.isChased and Chase:isChased(player) then
		return false
	end
	local AS = svc("ArrestService")
	if AS and AS.isArresting and AS:isArresting(player) then
		return false
	end
	local VS = svc("VehicleService")
	if not VS or (VS.isAway and VS:isAway(player)) then
		return false
	end
	local root = CharacterService:root(player)
	local hum = humanoidOf(player)
	if not root or not hum or hum.Health <= 0 then
		return false
	end
	local car = VS:getCar(player)
	local ch = car and car.PrimaryPart
	return not ch or (ch.Position - root.Position).Magnitude > CALL_FAR
end

-- why CALL CAR can't now (nil: nothing to say: the car is close, no character ...)
local function callWhy(player: Player): string?
	if blocked(player) then
		return "arrest"
	end
	if racing(player) then
		return "racing"
	end
	local Chase = svc("ChaseService")
	if (player:GetAttribute("Heat") or 0) > 0 or (Chase and Chase.isChased and Chase:isChased(player)) then
		return "chase"
	end
	local AS = svc("ArrestService")
	if AS and AS.isArresting and AS:isArresting(player) then
		return "arrest"
	end
	local VS = svc("VehicleService")
	if VS and VS.isAway and VS:isAway(player) then
		return "away"
	end
	return nil
end

local function onCall(player: Player)
	if not callable(player) then
		tell(player, callWhy(player))
		return
	end
	local now = os.clock()
	if now < (lastCall[player] or 0) then
		tell(player, "wait", (lastCall[player] or 0) - now)
		return
	end
	local VS = svc("VehicleService")
	local root = CharacterService:root(player) :: BasePart
	if root.AssemblyLinearVelocity.Y < -30 then
		return -- falling: not until you land
	end
	local car = VS:getCar(player)
	local ground = VS.callPoint and VS:callPoint(root.Position, root.CFrame.LookVector, car)
	if not ground then
		Net.fire(player, "Event", { type = "CallBlocked" })
		return
	end
	lastCall[player] = now + CALL_COOLDOWN
	player:SetAttribute("CallCarReadyAt", workspace:GetServerTimeNow() + CALL_COOLDOWN)
	player:SetAttribute("CarFar", nil)
	pending[player] = true
	task.spawn(function()
		local ok, err = pcall(function()
			local c = VS:getCar(player)
			if c and c.PrimaryPart then
				CharacterService:vacate(c) -- anyone riding along gets out where the car was
				VS:teleport(player, ground)
			else
				c = VS:spawn(player, ground)
			end
			c = VS:getCar(player)
			if c and player.Parent and not blocked(player) and not rides[player] and CharacterService:root(player) then
				openDoor(c)
				task.wait(DOOR_LEAD)
				if player.Parent and c.Parent and not blocked(player) and not rides[player] then
					pending[player] = nil
					CharacterService:seat(player, c, "DriverSeat")
				end
				closeDoor(c, DOOR_HOLD)
			end
		end)
		pending[player] = nil
		if not ok then
			warn("[CharacterService] call car:", err)
		end
		Net.fire(player, "Event", { type = "CarCalled" })
	end)
end

-- Despawn the car (2026-10-23, user: "make it so when you are close to a vehicle, the car button
-- becomes despawn button for the car"): the same conditions as calling it (on foot, alive, not
-- riding / being seated, not cuffed / arrested, no chase: nobody puts the car away to dodge the
-- police, car not already put away by the menu / garage), but with the car within CallCarFar.
-- Riders are put out first; the car is removed (VehicleService:despawn), so CarFar turns true and
-- the button flips back to CALL CAR. Player attribute CarNear = true while this is allowed.
local function despawnable(player: Player): boolean
	if rides[player] or pending[player] or blocked(player) or (player:GetAttribute("Heat") or 0) > 0 or racing(player)
		or diving(player) then -- (SKYDIVE 2026-11-22)
		return false
	end
	local Chase = svc("ChaseService")
	if Chase and Chase.isChased and Chase:isChased(player) then
		return false
	end
	local AS = svc("ArrestService")
	if AS and AS.isArresting and AS:isArresting(player) then
		return false
	end
	local VS = svc("VehicleService")
	if not VS or (VS.isAway and VS:isAway(player)) then
		return false
	end
	local root = CharacterService:root(player)
	local hum = humanoidOf(player)
	if not root or not hum or hum.Health <= 0 or hum.SeatPart then
		return false
	end
	local car = VS:getCar(player)
	local ch = car and car.PrimaryPart
	return ch ~= nil and (ch.Position - root.Position).Magnitude <= CALL_FAR
end

local function onDespawn(player: Player)
	if not despawnable(player) then
		return
	end
	if player:GetAttribute("TutorialActive") == true then
		tell(player, "tutorial")
		return -- the first-time tutorial is guiding them to this car (TutorialService)
	end
	local VS = svc("VehicleService")
	local car = VS:getCar(player)
	if car then
		pcall(CharacterService.vacate, CharacterService, car) -- anyone riding along gets out first
	end
	VS:despawn(player)
	player:SetAttribute("CarNear", nil)
	Net.fire(player, "Event", { type = "CarDespawned" })
end

local function watchCharacter(player: Player, char: Model)
	for _, d in char:GetDescendants() do
		if d:IsA("BasePart") then
			d.CollisionGroup = FOOT
		end
	end
	char.DescendantAdded:Connect(function(d)
		if d:IsA("BasePart") then
			local r = rides[player]
			if r then
				d:SetAttribute("RE_Massless", d.Massless)
				d.Massless = true
			end
			d.CollisionGroup = if r then RIDE else FOOT
		end
	end)
	-- a stale ride from the previous character
	local old = rides[player]
	if old then
		endRide(player, old)
	end
	task.spawn(function()
		local root = char:WaitForChild("HumanoidRootPart", 10)
		if not root or player.Character ~= char then
			return
		end
		-- racing: into the car at the last checkpoint (RaceService)
		local RS = svc("RaceService")
		if RS and RS.onCharacter then
			local ok, handled = pcall(RS.onCharacter, RS, player)
			if ok and handled == true then
				return
			end
		end
		local VS = svc("VehicleService")
		local car = VS and VS:getCar(player)
		if not car and VS then
			car = VS:spawn(player)
		end
		CharacterService:placeBeside(player, car)
	end)
end

function CharacterService:Init()
	Players.CharacterAutoLoads = true
	Players.RespawnTime = 3
	group(FOOT)
	group(RIDE)
	for _, g in CAR_GROUPS do
		group(g)
		PhysicsService:CollisionGroupSetCollidable(FOOT, g, false)
	end
	for _, g in { "Default", FOOT, RIDE, table.unpack(CAR_GROUPS) } do
		PhysicsService:CollisionGroupSetCollidable(RIDE, g, false)
	end
	Net.on("EnterCar", onEnter)
	Net.on("ExitCar", onExit)
	Net.on("CallCar", onCall)
	Net.on("DespawnCar", onDespawn)
	Net.on("RideCar", onRide)
	-- CarFar: true while the car is far (or gone) and can be called (cooldown: CallCarReadyAt)
	task.spawn(function()
		while true do
			task.wait(0.5)
			for _, p in Players:GetPlayers() do
				local ok, can = pcall(callable, p)
				local v = if ok and can then true else nil
				if p:GetAttribute("CarFar") ~= v then
					p:SetAttribute("CarFar", v)
				end
				-- CarNear: true while the car is close and may be put away (DESPAWN)
				local okN, near = pcall(despawnable, p)
				local n = if okN and near then true else nil
				if p:GetAttribute("CarNear") ~= n then
					p:SetAttribute("CarNear", n)
				end
				-- a passenger whose own chase starts (or who gets cuffed) is put out by the door
				local r = rides[p]
				if r and r.name == "PassengerSeat" and not pending[p] and ((p:GetAttribute("Heat") or 0) > 0 or blocked(p)) then
					pcall(CharacterService.unseat, CharacterService, p)
				end
			end
		end
	end)
	local function added(player: Player)
		player.CharacterAdded:Connect(function(char)
			watchCharacter(player, char)
		end)
		if player.Character then
			watchCharacter(player, player.Character)
		end
	end
	Players.PlayerAdded:Connect(added)
	for _, p in Players:GetPlayers() do
		added(p)
	end
	Players.PlayerRemoving:Connect(function(player)
		local r = rides[player]
		if r then
			endRide(player, r)
		end
		lastCall[player] = nil
	end)
end

return CharacterService
