--!strict
-- VehicleService: spawns each player's Roadster as an A-Chassis rig (Shared/AChassis/Build,
-- a port of DP VEXA Chassis' loader), hands its physics to the player's client
-- (DriveController runs AChassis/Drive + AChassis/Arcade there), keeps the look and
-- upgrade attributes in sync, mirrors the BOOST / FLY meters, and sanity-checks speed and
-- teleports. Ported from the reference CarService (spawn, constraints, ownership, server
-- teleport with ownership held while it lands).
--
-- API (docs/OPEN_WORLD_DESIGN.md):
--   VehicleService:spawn(player, cframe?) -> Model     (cframe = ground level, facing the road)
--   VehicleService:despawn(player)
--   VehicleService:getCar(player) -> Model?
--   VehicleService:teleport(player, cframe)            (ground-level CFrame)
--   VehicleService:applyLook(player)                   (equipped looks + upgrade stats)
--   VehicleService:setSpiked(player, seconds)          (sets SpikedUntil = server time + seconds; no event)
--   VehicleService:spawnPoint(kind?) -> CFrame         ("PlayerSpawn" default, preferring Area="Home"; or "PoliceSpawn")
--   VehicleService.garageZoneAt(pos, margin?) -> BasePart?  (the GarageZone pad at a point, margin studs round it: 2)
--   VehicleService:returnToRoad(player)                 (nearest road point, facing along the road)
--   VehicleService:toRoad(player) -> ok, why            (TELEPORT TO ROAD for a stuck car: checked, then returnToRoad)
-- World safety (sanity loop): a car outside the playable bounds (workspace.Map attributes
-- WorldMin/WorldMax, else RoadNetwork.WorldBounds, else the road network's extent plus a
-- margin), below the kill height, sitting in the sea (terrain water) or fallen out of the
-- world is put back on the nearest road.
-- Upgrade shops: EnterGarage parks the car (despawn) and remembers the pad; the next Spawn
-- puts it back on that pad facing out of the bay.
--   VehicleService.CarSpawned:Connect(fn(player, model))
--   VehicleService.CarRemoved:Connect(fn(player, model))
-- Car attributes: Owner, Paint, BoostColor, Interior, Wing, WingFinish, Rims, Tint, Underglow,
-- Trail, Engine ("Stock" | "Sport" | "Race" | "Hyper"), TopSpeed, Accel, GripScale,
-- BoostSeconds, FlySeconds, JetRecharge (meter times from the Boost upgrade), RideHeight,
-- BoostActive (BOOST held), Flying (FLY held), SpikedUntil, TeleportSeq. Boost and Fly are
-- hold abilities with meters (DriveConfig.AChassis.Boost / Fly); the server mirrors the
-- meters from the Ability remote and only shows (attributes) what the meter allows. There is
-- no rocket jump any more (user, 2026-10-20: "remove rocket it should just be fly and boost").
--   VehicleService:refillJets(player)  both meters full at once: this mirror, then that client (Net "JetsRefill",
--     DriveController.refillJets). While the player attribute JetRefill is set (MissionService: a sky quest whose
--     jets refill on landing, Missions.Rules.JetRefill) the mirror stays full.
-- On foot (2026-10-20): players walk around as characters (CharacterService); each rig
-- carries an invisible DriverSeat (attributes MaxHead / Recline keep the seated body under
-- the roof). The owner client still steps the drivetrain directly (network ownership = the
-- player) while its character sits in the seat. AI police keep Shared/CarPhysics (server
-- AI). Car attributes added: Driver (UserId of the seated driver, 0 = parked), LockedUntil
-- (server time; a car the police pulled you out of).
--   VehicleService:lotPoint(player) -> CFrame           a free stall at the Home lot
-- Races (races local copy 2026-11-06, RaceService): teleport(player, ground, allowCovered, { exact = true } (no spawn guard:
-- a grid slot / checkpoint on a race track), { hold = true } (stays anchored, server-owned, until release(player): the start
-- grid)) returns true when it moved the car; spawn(player, ground, allowCovered, exact); stopAbilities(player); FLY refused
-- while the car has RaceNoFly. While a player races, RESET CAR, TELEPORT TO ROAD and the sanity loop's own put-backs (out of
-- bounds, fell, water, chassis destroyed) go to RaceService:onCarEvent (back to the last checkpoint; a sky track over the
-- world's bounds is left alone).

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CollectionService = game:GetService("CollectionService")
local PhysicsService = game:GetService("PhysicsService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared.Net)
local Config = require(Shared.Config)
local DriveConfig = require(Shared.DriveConfig)
local CarPhysics = require(Shared.CarPhysics)
local BodyKits = require(Shared:WaitForChild("BodyKits")) -- SEATS 2026-11-24: the seats' numbers (BodyKits.Seat / BodyKits.seat)
local AChassisBuild = require(Shared:WaitForChild("AChassis"):WaitForChild("Build"))
local AChassisTune = require(Shared.AChassis:WaitForChild("Tune"))
local RIDE = AChassisTune.Rig.ChassisY

local VehicleService = {}

local GROUP = "PlayerCars"

-- Tiny signal: handlers get the same Instances (no BindableEvent copying).
local function newSignal()
	local handlers: { (...any) -> () } = {}
	local signal = {}
	function signal:Connect(fn: (...any) -> ())
		table.insert(handlers, fn)
		local conn = { Connected = true }
		function conn:Disconnect()
			conn.Connected = false
			local i = table.find(handlers, fn)
			if i then
				table.remove(handlers, i)
			end
		end
		return conn
	end
	function signal:Fire(...: any)
		for _, fn in table.clone(handlers) do
			task.spawn(fn, ...)
		end
	end
	return signal
end

VehicleService.CarSpawned = newSignal()
VehicleService.CarRemoved = newSignal()

type CarState = {
	player: Player,
	model: Model,
	chassis: BasePart,
	graceUntil: number,
	good: { pos: Vector3, t: number },
	sample: { pos: Vector3, t: number },
	strikes: number,
	moving: boolean,
	seaSince: number?,
	meters: { [string]: { value: number, active: boolean, last: number } },
	held: { BasePart }?, -- teleport { hold = true }: anchored until release
}

local cars: { [Player]: CarState } = {}
local CharacterService: any = nil
local garageReturn: { [Player]: CFrame } = {} -- where the car comes back after an upgrade-shop visit
local away: { [Player]: boolean } = {} -- car put away by the menu / garage (no calling it out)
-- The drive-in shop (EnterGarage, 2026-11-07): studs round the pad for the server's copy of the car (the client asks the moment its own
-- car is on the pad, and the server's copy of a client-driven car is a moment behind it: with the old 2 a fast drive in could be
-- refused, the client black for 3 s and no garage), and the s the car stays after a yes, so it goes under the client's black
-- (MenuController GARAGE_FADE.out, 0.28 s from its ask)
local GARAGE_MARGIN = 8
local GARAGE_HIDE = 0.32
Players.PlayerRemoving:Connect(function(p)
	away[p] = nil
end)
local folder: Folder
local DataService: any = nil
local TrialService: any = nil -- the free Aurora test drive: overlays its look in applyLook (server memory only)

local roadNet: any = nil
local function roads(): any
	if roadNet == nil then
		local m = Shared:FindFirstChild("RoadNetwork")
		local ok, r = pcall(require, m)
		roadNet = if ok and type(r) == "table" then r else false
	end
	return roadNet or nil
end

-- Playable bounds (min, max). The map agent publishes them; until then the roads' extent.
local fallbackBounds: { Vector3 }? = nil
local function worldBounds(): (Vector3, Vector3)
	local map = workspace:FindFirstChild("Map")
	local mn, mx = map and map:GetAttribute("WorldMin"), map and map:GetAttribute("WorldMax")
	if typeof(mn) == "Vector3" and typeof(mx) == "Vector3" then
		return mn, mx
	end
	local R = roads()
	local wb = R and R.WorldBounds
	if type(wb) == "table" then
		local a, b = wb.Min or wb.min, wb.Max or wb.max
		if typeof(a) == "Vector3" and typeof(b) == "Vector3" then
			return a, b
		end
		if type(wb.W) == "number" and type(wb.E) == "number" and type(wb.N) == "number" and type(wb.S) == "number" then
			return Vector3.new(wb.W, wb.MinY or -60, wb.N), Vector3.new(wb.E, wb.MaxY or 700, wb.S)
		end
	end
	if not fallbackBounds then
		local lo, hi = Vector3.new(-3000, -60, -3000), Vector3.new(3600, 700, 3000)
		if R and type(R.Nodes) == "table" then
			local x0, z0, x1, z1 = math.huge, math.huge, -math.huge, -math.huge
			for _, p in R.Nodes do
				if typeof(p) == "Vector3" then
					x0, z0, x1, z1 = math.min(x0, p.X), math.min(z0, p.Z), math.max(x1, p.X), math.max(z1, p.Z)
				end
			end
			if x0 < x1 then
				lo, hi = Vector3.new(x0 - 450, -60, z0 - 450), Vector3.new(x1 + 450, 700, z1 + 450)
			end
		end
		fallbackBounds = { lo, hi }
	end
	local fb = fallbackBounds :: { Vector3 }
	return fb[1], fb[2]
end

local function lazy(name: string): any
	local m = script.Parent:FindFirstChild(name)
	if not m then
		return nil
	end
	local ok, mod = pcall(require, m)
	return if ok and type(mod) == "table" then mod else nil
end

-- Races: true when RaceService took this car event (the player is racing). why: "reset" | "road" | "bounds" | "fall" |
-- "water" | "destroyed".
local function raceHandles(player: Player, why: string): boolean
	local RS = lazy("RaceService")
	if not RS or not RS.onCarEvent then
		return false
	end
	local ok, handled = pcall(RS.onCarEvent, RS, player, why)
	return ok and handled == true
end

local function stats(player: Player)
	DataService = DataService or lazy("DataService")
	if DataService and DataService.stats then
		local ok, s = pcall(DataService.stats, DataService, player)
		if ok and type(s) == "table" then
			return s
		end
	end
	return Config.stats(nil)
end

local function groundParams(): RaycastParams
	local p = RaycastParams.new()
	p.FilterType = Enum.RaycastFilterType.Exclude
	p.RespectCanCollide = true
	local list: { Instance } = { folder }
	for _, name in { "LocalTraffic", "LocalEffects" } do
		local f = workspace:FindFirstChild(name)
		if f then
			table.insert(list, f)
		end
	end
	p.FilterDescendantsInstances = list
	return p
end

-- A pole, post, sign or lamp head (thin in two directions) is never ground.
local function thin(part: BasePart): boolean
	local s = part.Size
	local a, b, c = s.X, s.Y, s.Z
	-- the two smallest sides
	local lo1, lo2 = math.min(a, b, c), 0
	if lo1 == a then
		lo2 = math.min(b, c)
	elseif lo1 == b then
		lo2 = math.min(a, c)
	else
		lo2 = math.min(a, b)
	end
	return lo2 < 4
end

-- Ground-level CFrame under/at a point, facing `look` (flattened). Rays pass through poles,
-- posts and lamp heads (thin parts) and steep faces, so a car is never placed on top of one
-- (user: "make sure car never spawns in the pole like that").
local function groundAt(pos: Vector3, look: Vector3, ignore: Instance?): CFrame
	local params = groundParams()
	if ignore then
		params:AddToFilter(ignore)
	end
	local origin = pos + Vector3.new(0, 8, 0)
	local at = pos
	for _ = 1, 8 do
		local res = workspace:Raycast(origin, Vector3.new(0, -400, 0), params)
		if not res then
			break
		end
		local inst = res.Instance
		if inst:IsA("Terrain") or (res.Normal.Y > 0.7 and inst:IsA("BasePart") and not thin(inst)) then
			at = res.Position
			break
		end
		params:AddToFilter(inst)
		origin = res.Position + Vector3.new(0, 0.05, 0)
	end
	return CFrame.lookAt(at, at + CarPhysics.flat(look))
end

-- Spawn guard: the car's footprint box (ground-aligned, from FOOT_LIFT above the ground up)
-- must be empty of anything visible or solid: buildings, walls, lamps, signs, traffic lights,
-- trees, umbrellas (breakable props are non-collidable, so CanCollide doesn't matter), parked
-- cars. The floor / road / kerbs (below FOOT_LIFT) and invisible trigger parts don't count.
local FOOT = Vector3.new(8, 5, 17)
local FOOT_LIFT = 0.8
local LOW_LIFT = 0.25 -- solid parts this high under the car already wedge it (kerbs)
local PATH_AHEAD = 8 -- studs of free path in front of the nose
local guardParams = OverlapParams.new()
guardParams.FilterType = Enum.RaycastFilterType.Exclude
guardParams.RespectCanCollide = false
local NOT_SOLID_TAGS = { "PlayerSpawn", "PoliceSpawn", "GarageZone", "StuntGate" }

-- oriented box vs oriented box (separating axis test)
local function boxesOverlap(ca: CFrame, ha: Vector3, cb: CFrame, hb: Vector3): boolean
	local axes = { ca.RightVector, ca.UpVector, ca.LookVector, cb.RightVector, cb.UpVector, cb.LookVector }
	local A = { ca.RightVector, ca.UpVector, ca.LookVector }
	local B = { cb.RightVector, cb.UpVector, cb.LookVector }
	for i = 1, 3 do
		for j = 1, 3 do
			local c = A[i]:Cross(B[j])
			if c.Magnitude > 1e-4 then
				table.insert(axes, c.Unit)
			end
		end
	end
	local d = cb.Position - ca.Position
	for _, ax in axes do
		local ra = math.abs(ca.RightVector:Dot(ax)) * ha.X + math.abs(ca.UpVector:Dot(ax)) * ha.Y + math.abs(ca.LookVector:Dot(ax)) * ha.Z
		local rb = math.abs(cb.RightVector:Dot(ax)) * hb.X + math.abs(cb.UpVector:Dot(ax)) * hb.Y + math.abs(cb.LookVector:Dot(ax)) * hb.Z
		if math.abs(d:Dot(ax)) > ra + rb then
			return false
		end
	end
	return true
end

-- a WedgePart is only the half of its box under the slope (local: solid where z/hz >= y/hy,
-- high at the back); separating axis test on its 6 corners against the footprint box
local function wedgeOverlaps(ca: CFrame, ha: Vector3, w: BasePart): boolean
	local cf, h = w.CFrame, w.Size / 2
	local pts = {
		cf * Vector3.new(-h.X, -h.Y, -h.Z), cf * Vector3.new(h.X, -h.Y, -h.Z),
		cf * Vector3.new(-h.X, -h.Y, h.Z), cf * Vector3.new(h.X, -h.Y, h.Z),
		cf * Vector3.new(-h.X, h.Y, h.Z), cf * Vector3.new(h.X, h.Y, h.Z),
	}
	local slope = cf:VectorToWorldSpace(Vector3.new(0, h.Z, -h.Y)) -- normal of the sloped face
	slope = if slope.Magnitude > 1e-4 then slope.Unit else cf.UpVector
	local slopeDir = cf:VectorToWorldSpace(Vector3.new(0, h.Y, h.Z)).Unit -- along the slope
	local axes = { ca.RightVector, ca.UpVector, ca.LookVector, cf.RightVector, cf.UpVector, cf.LookVector, slope }
	for _, e1 in { ca.RightVector, ca.UpVector, ca.LookVector } do
		for _, e2 in { cf.RightVector, cf.UpVector, cf.LookVector, slopeDir } do
			local c = e1:Cross(e2)
			if c.Magnitude > 1e-4 then
				table.insert(axes, c.Unit)
			end
		end
	end
	for _, ax in axes do
		local c = ca.Position:Dot(ax)
		local r = math.abs(ca.RightVector:Dot(ax)) * ha.X + math.abs(ca.UpVector:Dot(ax)) * ha.Y + math.abs(ca.LookVector:Dot(ax)) * ha.Z
		local lo, hi = math.huge, -math.huge
		for _, q in pts do
			local d = q:Dot(ax)
			lo, hi = math.min(lo, d), math.max(hi, d)
		end
		if hi < c - r or lo > c + r then
			return false
		end
	end
	return true
end

local function blocking(part: BasePart): boolean
	if part.Transparency >= 0.9 and not part.CanCollide then
		return false
	end
	for _, tag in NOT_SOLID_TAGS do
		if CollectionService:HasTag(part, tag) then
			return false
		end
	end
	return true
end

-- The first part inside the footprint at a ground CFrame, or nil when the spot is clear.
local function blockedAt(ground: CFrame, ignore: Instance?): BasePart?
	local list: { Instance } = {}
	for _, name in { "LocalTraffic", "LocalEffects", "Wrecks" } do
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
	if ignore then
		table.insert(list, ignore)
	end
	-- the floor right under the car doesn't count, and the box follows its slope (ramps,
	-- viaduct approaches: a level box would cut into the road ahead)
	local base = ground
	local floorParams = groundParams()
	floorParams:AddToFilter(list)
	local fl = workspace:Raycast(ground.Position + Vector3.new(0, 3, 0), Vector3.new(0, -8, 0), floorParams)
	if fl and fl.Normal.Y > 0.7 then
		table.insert(list, fl.Instance)
		local up = fl.Normal
		local look = CarPhysics.flat(ground.LookVector)
		look = (look - up * look:Dot(up)).Unit
		base = CFrame.fromMatrix(fl.Position, look:Cross(up), up)
	end
	guardParams.FilterDescendantsInstances = list
	local cf = base * CFrame.new(0, FOOT_LIFT + FOOT.Y / 2, 0)
	local half = FOOT / 2
	for _, part in workspace:GetPartBoundsInBox(cf, FOOT, guardParams) do
		local hit = if part:IsA("WedgePart") then wedgeOverlaps(cf, half, part) else boxesOverlap(cf, half, part.CFrame, part.Size / 2)
		if blocking(part) and hit then
			return part
		end
	end
	-- low things a car wedges on (kerbs, wheel stops, a raised slab edge): solid parts rising
	-- LOW_LIFT+ above the floor under the footprint, and anything solid up to 4 studs high in
	-- the path PATH_AHEAD studs past the nose, so the car always drives straight out
	local boxes = {
		{ base * CFrame.new(0, LOW_LIFT + (FOOT_LIFT - LOW_LIFT) / 2, 0), Vector3.new(FOOT.X, FOOT_LIFT - LOW_LIFT, FOOT.Z) },
		{ base * CFrame.new(0, LOW_LIFT + 2, -(FOOT.Z / 2 + PATH_AHEAD / 2)), Vector3.new(FOOT.X - 0.6, 4, PATH_AHEAD) },
	}
	for _, box in boxes do
		local bcf, bsize = box[1], box[2]
		for _, part in workspace:GetPartBoundsInBox(bcf, bsize, guardParams) do
			if part.CanCollide and blocking(part) then
				local hit = if part:IsA("WedgePart") then wedgeOverlaps(bcf, bsize / 2, part) else boxesOverlap(bcf, bsize / 2, part.CFrame, part.Size / 2)
				if hit then
					return part
				end
			end
		end
	end
	return nil
end
VehicleService.blockedAt = blockedAt

-- Under cover: something solid overhead within 70 studs (a tunnel roof, a flyover deck, an
-- overhang, a building). Poles / lamp heads (thin) and non-collidable props don't count.
-- Placement never picks a covered spot unless the car / player is already under cover there
-- (user: "i was in a tunnel for some reason").
local function covered(pos: Vector3, ignore: Instance?): boolean
	local params = groundParams()
	if ignore then
		params:AddToFilter(ignore)
	end
	local origin = pos + Vector3.new(0, 3, 0)
	for _ = 1, 5 do
		local res = workspace:Raycast(origin, Vector3.new(0, 70, 0), params)
		if not res then
			return false
		end
		local inst = res.Instance
		if inst:IsA("BasePart") and not thin(inst) and inst.Transparency < 0.95 then
			return true
		end
		params:AddToFilter(inst)
		origin = res.Position + Vector3.new(0, 0.05, 0)
	end
	return false
end
VehicleService.covered = covered

-- A clear ground spot at or near `ground` (same heading, within ~60 studs, same level), or nil.
-- Unless `allowCovered`, the spot must also be open to the sky (see covered).
local function findClear(ground: CFrame, ignore: Instance?, allowCovered: boolean?): CFrame?
	local function ok(g: CFrame): boolean
		return not blockedAt(g, ignore) and (allowCovered == true or not covered(g.Position, ignore))
	end
	if ok(ground) then
		return ground
	end
	local look, right = CarPhysics.flat(ground.LookVector), CarPhysics.flat(ground.RightVector)
	for r = 1, 6 do
		for _, o in { look * 10 * r, -look * 10 * r, right * 10 * r, -right * 10 * r, (look + right) * 8 * r, (look - right) * 8 * r, (-look + right) * 8 * r, (-look - right) * 8 * r } do
			local g = groundAt(ground.Position + o + Vector3.new(0, 3, 0), look, ignore)
			if math.abs(g.Position.Y - ground.Position.Y) < 6 and ok(g) then
				return g
			end
		end
	end
	return nil
end

-- The GarageZone part (upgrade shop drive-in pad, tagged by the map) containing a point.
-- Shared logic with MenuController's client check; generous vertical tolerance. `margin`: studs round the pad (default 2;
-- EnterGarage's GARAGE_MARGIN).
function VehicleService.garageZoneAt(pos: Vector3, margin: number?): BasePart?
	local m = margin or 2
	for _, z in CollectionService:GetTagged("GarageZone") do
		if z:IsA("BasePart") and z:IsDescendantOf(workspace) then
			local lp = z.CFrame:PointToObjectSpace(pos)
			local half = z.Size / 2
			if math.abs(lp.X) <= half.X + m and math.abs(lp.Z) <= half.Z + m and math.abs(lp.Y) <= half.Y + 6 then
				return z
			end
		end
	end
	return nil
end

-- Player spawns prefer the home district's parking lot (spawn parts with Area = "Home").
function VehicleService:spawnPoint(kind: string?): CFrame
	local tag = kind or "PlayerSpawn"
	local list = CollectionService:GetTagged(tag)
	if tag == "PlayerSpawn" then
		local home = {}
		for _, p in list do
			if p:GetAttribute("Area") == "Home" then
				table.insert(home, p)
			end
		end
		if #home > 0 then
			list = home
		end
	end
	local candidates = {}
	for _, p in list do
		if p:IsA("BasePart") and p:IsDescendantOf(workspace) then
			local free = true
			for _, st in cars do
				if st.chassis.Parent and (st.chassis.Position - p.Position).Magnitude < 14 then
					free = false
					break
				end
			end
			table.insert(candidates, { part = p, free = free })
		end
	end
	-- spawn guard: a free stall whose footprint is empty (shuffled), else a clear spot near
	-- one, never into a lamp post, a facade or a parked car
	for i = #candidates, 2, -1 do
		local j = math.random(1, i)
		candidates[i], candidates[j] = candidates[j], candidates[i]
	end
	table.sort(candidates, function(a, b)
		return a.free and not b.free
	end)
	for _, c in candidates do
		if c.free then
			local g = groundAt(c.part.Position, c.part.CFrame.LookVector, c.part)
			if not blockedAt(g) and not covered(g.Position) then
				return g
			end
		end
	end
	for _, c in candidates do
		local g = findClear(groundAt(c.part.Position, c.part.CFrame.LookVector, c.part), nil, false)
		if g then
			return g
		end
	end
	if #candidates > 0 then
		warn("[VehicleService] no clear spawn stall found")
		local p = candidates[1].part
		return groundAt(p.Position, p.CFrame.LookVector, p)
	end
	local loc = workspace:FindFirstChildWhichIsA("SpawnLocation", true)
	if loc then
		return groundAt(loc.Position, loc.CFrame.LookVector, loc)
	end
	return CFrame.new(0, 2, 0)
end

-- Where a player's car comes back: a free stall at the Home lot.
function VehicleService:lotPoint(_player: Player): CFrame
	return self:spawnPoint("PlayerSpawn")
end

-- Invisible seats welded to the chassis (CanTouch off: nobody sits by walking into them;
-- CharacterService seats players with Seat:Sit). Offsets are chassis-relative.
-- MaxHead = the highest a seated head may reach (chassis space; CharacterService sits the hips
-- down on the cushion, then scales a still-too-tall avatar down): the Roadster's glass roof is
-- ~3.92 above the road over the seated head and the chassis centre rides 1.85 above it.
-- Recline in degrees: 18 since 2026-10-21 (user: "player model in car looks really strange but it
-- needs to be a little lower without clipping under car or sides, and also more upright too to
-- look more normal"; it was a 32-degree racing recline), matching Visuals SEAT and
-- DriverPose.RECLINE. MinButt = where the seat of the pants rests (chassis space; the cushion top
-- is ~0.88 above the road under the hips, cabin floor 0.75, both lowered 0.2 with the seats).
-- SEATS 2026-11-24 (user: "Yes, per-car seats"): the numbers are the body's seat, BodyKits.seat(Body, passenger?) (offset = .at,
-- MaxHead = .maxHead, Recline = .recline, MinButt = .minButt; a body without a `seat` entry = the Roadster's numbers above, unchanged);
-- spawn makes the seats with the Roadster's, applyLook (the only writer of the car's Body: spawn and every equip) moves them to the
-- body's and refits whoever sits in them (placeSeats). A custom seat also carries HeadTop (= its maxHead): CharacterService's exact fit.
local SEATS = {
	DriverSeat = { BodyKits.Seat.Driver.at, BodyKits.Seat.Driver.maxHead, BodyKits.Seat.Driver.recline, BodyKits.Seat.Driver.minButt },
	-- one passenger (2026-10-21, user: "make it so a passenger can get in the car, only 1"):
	-- the right front seat, the driver's mirror image (CharacterService RideCar)
	PassengerSeat = { BodyKits.Seat.Passenger.at, BodyKits.Seat.Passenger.maxHead, BodyKits.Seat.Passenger.recline, BodyKits.Seat.Passenger.minButt },
}
-- SEATS2 2026-11-24: one seat made as spawn always made it (now also when a body change puts a PassengerSeat back)
local function makeSeat(model: Model, chassis: BasePart, name: string, spec: { any })
	do
		local offset = spec[1]
		local seat = Instance.new("Seat")
		seat.Name = name
		seat.Size = Vector3.new(1.6, 0.4, 1.6)
		seat.CFrame = chassis.CFrame * CFrame.new(offset)
		seat.Transparency = 1
		seat.CanCollide = false
		seat.CanTouch = false
		seat.CanQuery = false
		seat.CastShadow = false
		seat.Massless = true
		seat.TopSurface = Enum.SurfaceType.Smooth
		seat.BottomSurface = Enum.SurfaceType.Smooth
		seat.CollisionGroup = GROUP
		seat.Disabled = true -- CharacterService enables it only to seat someone
		seat:SetAttribute("MaxHead", spec[2])
		seat:SetAttribute("Recline", spec[3])
		seat:SetAttribute("MinButt", spec[4])
		local w = Instance.new("Weld")
		w.Name = "SeatMount"
		w.Part0 = chassis
		w.Part1 = seat
		w.C0 = CFrame.new(offset)
		w.Parent = seat
		seat.Parent = model
	end
end
local function addSeats(model: Model, chassis: BasePart)
	for name, spec in SEATS do
		makeSeat(model, chassis, name, spec) -- SEATS2 2026-11-24: (the loop's body moved into makeSeat as it was)
	end
end

-- SEATS 2026-11-24: the car's seats to its body's (BodyKits.seat of the car's Body attribute): the seat part's place (its SeatMount
-- weld) and its attributes, written only where they differ (a Roadster-seat body on Roadster seats writes nothing). -> the names of
-- the seats that changed (their occupants need CharacterService:refit).
-- SEATS2 2026-11-24: a one-seat body (BodyKits.seat(body, true).none: its row's `seat` says passenger = false) has NO PassengerSeat:
-- it is taken off the car, after `evict(name)` has put out whoever sits in it (applyLook: CharacterService:vacateSeat, the game's own
-- way out by that door); any other body gets it back, made as spawn makes it, then placed below. Both count as changed.
local function placeSeats(model: Model, evict: ((string) -> ())?): { string }
	local changed = {}
	local chassis = model.PrimaryPart
	if not chassis then
		return changed
	end
	local body = model:GetAttribute("Body")
	for name, spec in SEATS do
		local none = BodyKits.seat(body, name == "PassengerSeat").none == true
		local was = model:FindFirstChild(name)
		if none then
			if was then
				if evict then
					pcall(evict, name)
				end
				was:Destroy()
				table.insert(changed, name)
			end
			continue
		elseif not was then
			makeSeat(model, chassis, name, spec)
			table.insert(changed, name)
		end
		local seat = model:FindFirstChild(name)
		local mount = seat and seat:FindFirstChild("SeatMount")
		if seat and seat:IsA("Seat") and mount and mount:IsA("Weld") then
			local s = BodyKits.seat(body, name == "PassengerSeat")
			local headTop = if s.custom then s.maxHead else nil
			local moved = mount.C0.Position ~= s.at
			if moved or seat:GetAttribute("MaxHead") ~= s.maxHead or seat:GetAttribute("Recline") ~= s.recline
				or seat:GetAttribute("MinButt") ~= s.minButt or seat:GetAttribute("HeadTop") ~= headTop then
				if moved then
					mount.C0 = CFrame.new(s.at)
					seat.CFrame = chassis.CFrame * CFrame.new(s.at)
				end
				seat:SetAttribute("MaxHead", s.maxHead)
				seat:SetAttribute("Recline", s.recline)
				seat:SetAttribute("MinButt", s.minButt)
				seat:SetAttribute("HeadTop", headTop)
				if not table.find(changed, name) then -- SEATS2 2026-11-24: (a seat just made counts once)
					table.insert(changed, name)
				end
			end
		end
	end
	return changed
end

-- Chassis CFrame for a ground-level CFrame.
local function lifted(ground: CFrame, ride: number): CFrame
	return ground + ground.UpVector * (ride + 0.4)
end

-- The car was put away by the menu or the garage (CharacterService won't call it out).
function VehicleService:isAway(player: Player): boolean
	return away[player] == true
end

-- Call-car spot (CharacterService onCall): the road under / near `near` (within 45 studs, about
-- the same level), facing along it the way closest to `look`; else beside the player. Always
-- spawn-guarded (findClear) and within 70 studs of `near` at about the same height; nil if no
-- clear spot.
function VehicleService:callPoint(near: Vector3, look: Vector3, ignore: Instance?): CFrame?
	look = CarPhysics.flat(look)
	local underCover = covered(near - Vector3.new(0, 2, 0), ignore)
	local function ok(g: CFrame?): CFrame?
		if g and math.abs(g.Position.Y - near.Y) < 14 and Vector3.new(g.X - near.X, 0, g.Z - near.Z).Magnitude <= 70 then
			return g
		end
		return nil
	end
	local R = roads()
	if R and type(R.nearestOnRoad) == "function" then
		local good, q, a, b = pcall(R.nearestOnRoad, near)
		if good and typeof(q) == "Vector3" and Vector3.new(q.X - near.X, 0, q.Z - near.Z).Magnitude <= 45 and math.abs(q.Y - near.Y) < 12 then
			local dir = look
			local pa, pb = R.Nodes and R.Nodes[a], R.Nodes and R.Nodes[b]
			if typeof(pa) == "Vector3" and typeof(pb) == "Vector3" and (pb - pa).Magnitude > 1e-3 then
				dir = CarPhysics.flat(pb - pa)
				if dir:Dot(look) < 0 then
					dir = -dir
				end
			end
			local g = ok(findClear(groundAt(q + Vector3.new(0, 4, 0), dir, ignore), ignore, underCover))
			if g then
				return g
			end
		end
	end
	local right = look:Cross(Vector3.yAxis)
	for _, o in { right * 9, -right * 9, look * 12, -look * 12 } do
		local g = ok(findClear(groundAt(near + o + Vector3.new(0, 4, 0), look, ignore), ignore, underCover))
		if g then
			return g
		end
	end
	return nil
end

function VehicleService:getCar(player: Player): Model?
	local st = cars[player]
	return if st and st.model.Parent then st.model else nil
end

function VehicleService:applyLook(player: Player)
	local st = cars[player]
	if not st then
		return
	end
	DataService = DataService or lazy("DataService")
	local profile = DataService and DataService.get and DataService:get(player)
	local equipped = (profile and profile.equipped) or Config.newProfile().equipped
	-- a running Aurora test drive wears the pass set on top (never saved; TrialService)
	TrialService = TrialService or lazy("TrialService")
	if TrialService and TrialService.overlay then
		local ok, e = pcall(TrialService.overlay, TrialService, player, equipped)
		if ok and type(e) == "table" then
			equipped = e
		end
	end
	local model = st.model
	-- every item slot (Config.lookAttributes): Paint, BoostColor, Interior, Wing (+ WingFinish),
	-- Rims, Tint, Underglow, Trail and Engine (tier id for the engine sound / exhaust fire)
	for key, id in Config.lookAttributes(equipped) do
		model:SetAttribute(key, id)
	end
	local s = stats(player)
	model:SetAttribute("TopSpeed", s.topSpeed)
	model:SetAttribute("Accel", s.accel)
	model:SetAttribute("GripScale", s.grip)
	model:SetAttribute("Traction", s.traction)
	model:SetAttribute("BoostScale", s.boostScale)
	model:SetAttribute("BoostSeconds", s.boostSeconds)
	model:SetAttribute("FlySeconds", s.flySeconds)
	model:SetAttribute("JetRecharge", s.jetRecharge)
	-- SEATS 2026-11-24: the seats follow the body (at spawn and on every equip, the driver and a passenger already seated too)
	-- SEATS2 2026-11-24: a body without a passenger seat puts its passenger out by their door first (CharacterService:vacateSeat)
	if #placeSeats(model, function(name: string)
		CharacterService = CharacterService or lazy("CharacterService")
		if CharacterService and CharacterService.vacateSeat then
			CharacterService:vacateSeat(model, name)
		end
	end) > 0 then
		CharacterService = CharacterService or lazy("CharacterService")
		if CharacterService and CharacterService.refitCar then
			pcall(CharacterService.refitCar, CharacterService, model)
		end
	end
end

function VehicleService:despawn(player: Player)
	local st = cars[player]
	if not st then
		return
	end
	cars[player] = nil
	if player.ReplicationFocus == st.chassis then
		player.ReplicationFocus = nil
	end
	st.model:Destroy()
	VehicleService.CarRemoved:Fire(player, st.model)
end

function VehicleService:spawn(player: Player, ground: CFrame?, allowCovered: boolean?, exact: boolean?): Model
	local old = cars[player]
	CharacterService = CharacterService or lazy("CharacterService")
	if old and CharacterService and CharacterService.vacate then
		pcall(CharacterService.vacate, CharacterService, old.model) -- nobody rides a car that is going away
	end
	self:despawn(player)
	-- spawn guard (garage BACK, fell out of the world, any caller's spot): never into anything
	-- (exact: a race's grid slot / checkpoint, placed as given)
	local at = (ground and (if exact then ground else findClear(ground, nil, allowCovered ~= false))) or self:spawnPoint("PlayerSpawn")
	local model = AChassisBuild.create("Roadster_" .. player.UserId, lifted(at, RIDE), { collisionGroup = GROUP })
	local chassis = model.PrimaryPart :: BasePart
	addSeats(model, chassis)
	model:SetAttribute("Driver", 0)
	model:SetAttribute("LockedUntil", 0)
	model:SetAttribute("Owner", player.UserId)
	model:SetAttribute("BoostActive", false)
	model:SetAttribute("Flying", false)
	model:SetAttribute("SpikedUntil", 0)
	model:SetAttribute("TeleportSeq", 0)
	model.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	local st: CarState = {
		player = player,
		model = model,
		chassis = chassis,
		graceUntil = os.clock() + DriveConfig.Sanity.Grace,
		good = { pos = chassis.Position, t = os.clock() },
		sample = { pos = chassis.Position, t = os.clock() },
		strikes = 0,
		moving = false,
		meters = {
			Boost = { value = 1, active = false, last = os.clock() },
			Fly = { value = 1, active = false, last = os.clock() },
		},
	}
	cars[player] = st
	away[player] = nil
	self:applyLook(player)
	model.Parent = folder
	pcall(function()
		chassis:SetNetworkOwner(player)
	end)
	model.Destroying:Connect(function()
		if cars[player] == st then
			cars[player] = nil
			VehicleService.CarRemoved:Fire(player, model)
		end
	end)
	VehicleService.CarSpawned:Fire(player, model)
	Net.fire(player, "Event", { type = "Spawned" })
	return model
end

-- Server-authoritative move: take ownership, anchor, place, give it back. opts (races): exact = no spawn guard; hold = stay
-- anchored and server-owned until VehicleService:release(player). true when the car was moved.
function VehicleService:teleport(player: Player, ground: CFrame, allowCovered: boolean?, opts: any?): boolean
	local st = cars[player]
	if not st or st.moving then
		return false
	end
	local exact = type(opts) == "table" and opts.exact == true
	local hold = type(opts) == "table" and opts.hold == true
	if not exact then
		if allowCovered == nil then
			allowCovered = covered(st.chassis.Position - Vector3.new(0, 2, 0), st.model)
		end
		-- spawn guard: a blocked spot moves to a clear one nearby, else a clear Home stall
		local clear = findClear(ground, st.model, allowCovered)
		if not clear then
			local b = blockedAt(ground, st.model)
			warn(("[VehicleService] teleport target %s blocked by %s: using a Home stall"):format(tostring(ground.Position), if b then b:GetFullName() else "?"))
		end
		ground = clear or self:spawnPoint("PlayerSpawn")
	end
	st.moving = true
	local model, ch = st.model, st.chassis
	local ride = model:GetAttribute("RideHeight") or RIDE
	local cf = lifted(ground, ride)
	pcall(function()
		ch:SetNetworkOwner(nil)
	end)
	-- the rig is several assemblies (chassis, wheels, carriers): hold them all
	local held = {}
	for _, p in model:GetDescendants() do
		if p:IsA("BasePart") and not p.Anchored then
			p.Anchored = true
			table.insert(held, p)
		end
	end
	AChassisBuild.place(model, cf)
	model:SetAttribute("TeleportSeq", (model:GetAttribute("TeleportSeq") or 0) + 1)
	task.wait(0.2)
	if hold and model.Parent and cars[player] == st then
		AChassisBuild.place(model, cf)
		st.held = held -- (st.moving stays true: the sanity loop leaves a held car alone)
		return true
	end
	if model.Parent then
		AChassisBuild.place(model, cf)
		for _, p in held do
			if p.Parent then
				p.Anchored = false
			end
		end
		AChassisBuild.place(model, cf)
		if player.Parent then
			pcall(function()
				ch:SetNetworkOwner(player)
			end)
		end
	end
	st.graceUntil = os.clock() + DriveConfig.Sanity.Grace
	st.good = { pos = cf.Position, t = os.clock() }
	st.sample = { pos = cf.Position, t = os.clock() }
	st.strikes = 0
	st.moving = false
	return true
end

-- Lets a car held by teleport { hold = true } go: unanchored, back to its player's physics, a sanity grace.
function VehicleService:release(player: Player): boolean
	local st = cars[player]
	if not st or not st.held then
		return false
	end
	local held = st.held :: { BasePart }
	st.held = nil
	for _, p in held do
		if p.Parent then
			p.Anchored = false
		end
	end
	if player.Parent and st.chassis.Parent then
		pcall(function()
			st.chassis:SetNetworkOwner(player)
		end)
	end
	local pos = st.chassis.Position
	st.graceUntil = os.clock() + DriveConfig.Sanity.Grace
	st.good = { pos = pos, t = os.clock() }
	st.sample = { pos = pos, t = os.clock() }
	st.strikes = 0
	st.moving = false
	return true
end

function VehicleService:setSpiked(player: Player, seconds: number)
	local car = self:getCar(player)
	if car then
		car:SetAttribute("SpikedUntil", workspace:GetServerTimeNow() + math.max(0, seconds))
	end
end

-- Flip upright / unstick: onto the ground below, keeping the heading.
function VehicleService:resetCar(player: Player)
	local st = cars[player]
	if not st or st.moving then
		return
	end
	if raceHandles(player, "reset") then
		return -- racing: back to the last checkpoint
	end
	local ch = st.chassis
	local pos = ch.Position
	if pos.Y < workspace.FallenPartsDestroyHeight + 60 then
		self:teleport(player, self:lotPoint(player))
		return
	end
	local res = workspace:Raycast(pos + Vector3.new(0, 6, 0), Vector3.new(0, -300, 0), groundParams())
	if res then
		local look = CarPhysics.flat(ch.CFrame.LookVector)
		self:teleport(player, CFrame.lookAt(res.Position, res.Position + look) + Vector3.new(0, 1, 0))
	else
		self:teleport(player, self:lotPoint(player))
	end
end

-- Back on the nearest road point, facing along the road (the way closest to the car's heading).
function VehicleService:returnToRoad(player: Player, from: Vector3?)
	local st = cars[player]
	if not st or st.moving then
		return
	end
	local R = roads()
	local pos = from or st.chassis.Position
	if not R or type(R.nearestOnRoad) ~= "function" then
		self:teleport(player, self:lotPoint(player))
		return
	end
	local ok, q, a, b = pcall(R.nearestOnRoad, pos)
	if not ok or typeof(q) ~= "Vector3" then
		self:teleport(player, self:lotPoint(player))
		return
	end
	local dir = Vector3.new(0, 0, -1)
	local pa, pb = R.Nodes and R.Nodes[a], R.Nodes and R.Nodes[b]
	if typeof(pa) == "Vector3" and typeof(pb) == "Vector3" and (pb - pa).Magnitude > 1e-3 then
		dir = CarPhysics.flat(pb - pa)
		if dir:Dot(CarPhysics.flat(st.chassis.CFrame.LookVector)) < 0 then
			dir = -dir
		end
	end
	-- never into a tunnel or under a flyover unless the car is already under cover: else the
	-- nearest road node out in the open
	local ground = groundAt(q + Vector3.new(0, 4, 0), dir)
	if not covered(pos - Vector3.new(0, 2, 0), st.model) and covered(ground.Position) and R.Nodes then
		local best, bestD = nil, math.huge
		for _, node in R.Nodes do
			if typeof(node) == "Vector3" then
				local d = (node - pos).Magnitude
				if d < bestD and d < 900 then
					local g = groundAt(node + Vector3.new(0, 4, 0), dir)
					if not covered(g.Position) then
						best, bestD = g, d
					end
				end
			end
		end
		if best then
			ground = best
		end
	end
	self:teleport(player, ground)
end

-- TELEPORT TO ROAD (2026-10-31, UI/RoadButton; user: "if players car gets stuck for 5+ s between a building
-- or between two objects (obviously not cops) add a button ... Teleport to Road"; in a chase "Yes, if no cop
-- is near"): the client offers it after 5 s of trying to drive without moving; here the same rules are
-- checked again before returnToRoad: my own car, driven by me, not being moved, not pulled over / under
-- arrest / cuffed, nearly stopped (MaxSpeed), no police car I can see (mine or a patrol) within CopNear, at
-- most once per Cooldown, and a road within MaxRoad (so it is never free travel across the map, and never
-- the Home-lot fallback that would end a chase in the safe zone). In the water (2026-11-04, user: "if you fall in water add the teleport to street button
-- too") the speed, the police cars and the road's distance don't count: as when sanity puts a car near the surface back by itself. Returns ok, why.
VehicleService.ToRoad = { CopNear = 45, MaxSpeed = 10, MaxRoad = 300, Cooldown = 8 }
local toRoadAt: { [Player]: number } = {}
Players.PlayerRemoving:Connect(function(p)
	toRoadAt[p] = nil
end)
function VehicleService:toRoad(player: Player): (boolean, string?)
	local K = VehicleService.ToRoad
	local st = cars[player]
	if not st or st.moving or not st.chassis.Parent or st.chassis.Anchored then
		return false, "car"
	end
	if raceHandles(player, "road") then
		return true, nil -- racing: back to the last checkpoint
	end
	local now = os.clock()
	if now < (toRoadAt[player] or 0) then
		return false, "cooldown"
	end
	CharacterService = CharacterService or lazy("CharacterService")
	if not (CharacterService and CharacterService.isDriving and CharacterService:isDriving(player)) then
		return false, "driving"
	end
	if player:GetAttribute("Cuffed") ~= nil or player:GetAttribute("Arrest") ~= nil or (tonumber(player:GetAttribute("PullOver")) or 0) > 0 then
		return false, "arrest"
	end
	local AS = lazy("ArrestService")
	if AS and AS.isArresting and AS:isArresting(player) then
		return false, "arrest"
	end
	local ch = st.chassis
	local pos = ch.Position
	local wet = CarPhysics.inWater(pos)
	local v = ch.AssemblyLinearVelocity
	if not wet and Vector3.new(v.X, 0, v.Z).Magnitude > K.MaxSpeed then
		return false, "moving"
	end
	local carsFolder = workspace:FindFirstChild("Cars")
	if carsFolder and not wet then
		for _, m in carsFolder:GetChildren() do
			if m:IsA("Model") and m:GetAttribute("Police") == true then
				local of = m:GetAttribute("ChaseOf")
				local p = m.PrimaryPart
				-- (another player's cops are invisible and ghosts to me: CopView)
				if p and (of == nil or of == 0 or of == player.UserId) and (p.Position - pos).Magnitude < K.CopNear then
					return false, "cop"
				end
			end
		end
	end
	local R = roads()
	if not R or type(R.nearestOnRoad) ~= "function" then
		return false, "roads"
	end
	local ok, q = pcall(R.nearestOnRoad, pos)
	if not ok or typeof(q) ~= "Vector3" or (not wet and Vector3.new(q.X - pos.X, 0, q.Z - pos.Z).Magnitude > K.MaxRoad) then
		return false, "far"
	end
	toRoadAt[player] = now + K.Cooldown
	self:returnToRoad(player)
	return true, nil
end

local seaParams = RaycastParams.new()
seaParams.FilterType = Enum.RaycastFilterType.Exclude
seaParams.IgnoreWater = false

-- Is the chassis sitting in terrain water (the sea)?
local function inWater(ch: BasePart): boolean
	seaParams.FilterDescendantsInstances = { folder }
	local res = workspace:Raycast(ch.Position + Vector3.new(0, 4, 0), Vector3.new(0, -8, 0), seaParams)
	return res ~= nil and res.Material == Enum.Material.Water
end

-- Hold-ability meters (Boost, Fly), mirrored from the client's Ability calls.
local ATTR = { Boost = "BoostActive", Fly = "Flying" }
-- A phone or tablet's FLY burns BOOST too, free of its meter (DriveController, Ability "FlyBoost"): BoostActive stays on while either burns;
-- FLY ending takes the free burn with it
local function flyBoostEnds(st: any, name: string)
	if st.flyBoost then
		if name == "Fly" then
			st.flyBoost = false
		end
		st.model:SetAttribute("BoostActive", st.meters.Boost.active or st.flyBoost == true)
	end
end
local function stepMeter(st: CarState, name: string, now: number)
	local m = st.meters[name]
	local cfg = DriveConfig.AChassis[name]
	local dt = now - m.last
	m.last = now
	-- a quest whose jets refill at once on landing (MissionService: player attribute JetRefill; the client refills them itself
	-- the frame its wheels touch, Missions.Rules.JetRefill): this mirror stays full, so it can never fall behind the client's
	if st.player and st.player:GetAttribute("JetRefill") == true then
		m.value = 1
		return
	end
	-- SKYDIVE 2 2026-11-23 (contract V2): the skydive's ascent (SkydiveService: player attribute SkyRide) burns FLY and BOOST for
	-- show the whole way up (DriveController holds them on, free of their meters): this mirror stays full, so it never
	-- switches the jets off under them
	if st.player and st.player:GetAttribute("SkyRide") ~= nil then
		m.value = 1
		return
	end
	local seconds = st.model:GetAttribute(name .. "Seconds") or cfg.Seconds
	local recharge = cfg.Recharge * (st.model:GetAttribute("JetRecharge") or 1)
	if m.active then
		-- the tutorial's FLY step: FLY never runs out (TutorialService sets TutorialFly)
		if not (name == "Fly" and st.player and st.player:GetAttribute("TutorialFly") == true) then
			m.value = math.max(0, m.value - dt / seconds)
		end
		if m.value <= 0 then
			m.active = false
			st.model:SetAttribute(ATTR[name], false)
			flyBoostEnds(st, name)
		end
	elseif not (name == "Boost" and (st :: any).flyBoost) then -- (a phone's FLY burns BOOST free: its meter holds still until FLY ends)
		-- No wait (DriveConfig Refill is the client's): the server reads neither wheels nor device, so its copy stays ahead of the client's, which decides
		m.value = math.min(1, m.value + dt / recharge)
	end
end

-- Races: BOOST and FLY off (RaceNoFly set on a ground race).
function VehicleService:stopAbilities(player: Player)
	local st: any = cars[player]
	if not st then
		return
	end
	st.flyBoost = false
	for name, attr in ATTR do
		st.meters[name].active = false
		st.model:SetAttribute(attr, false)
	end
end

-- Both meters full at once (2026-11-07, user: "for platforms too when getting a quest to go up platforms, make it so the boost
-- /fly resets instantly when landing. Same with when going through rings/flying quests"): this mirror first, then that client
-- (Net "JetsRefill": DriveController sets both full and drops any wait after a let-go), so the mirror is never behind it. A
-- burn under way goes on from full. MissionService calls it for a quest's ring passed and a fall's respawn onto the
-- checkpoint pad; anything else may (bonus rings: `if VS.refillJets then VS:refillJets(player) end`). On foot too (the
-- client's meters stay with the player).
function VehicleService:refillJets(player: Player)
	local st: any = cars[player]
	if st then
		local now = os.clock()
		for name in ATTR do
			local m = st.meters[name]
			if m then
				m.value = 1
				m.last = now
			end
		end
	end
	if typeof(player) == "Instance" and player:IsA("Player") and player.Parent then
		pcall(Net.fire, player, "JetsRefill")
	end
end

local function onAbility(player: Player, name: string, down: boolean)
	local st: any = cars[player]
	-- a ground race (car attribute RaceNoFly, RaceService): no FLY (DriveController shows it unavailable too)
	if st and down and (name == "Fly" or name == "FlyBoost") and st.model:GetAttribute("RaceNoFly") == true then
		return
	end
	if st and name == "FlyBoost" then
		st.flyBoost = down == true and st.meters.Fly.active
		st.model:SetAttribute("BoostActive", st.meters.Boost.active or st.flyBoost)
		return
	end
	if not st or not ATTR[name] then
		return
	end
	local now = os.clock()
	stepMeter(st, name, now)
	local m = st.meters[name]
	local cfg = DriveConfig.AChassis[name]
	if down and not m.active then
		if m.value >= cfg.MinStart * 0.5 and not st.chassis.Anchored then
			m.active = true
			st.model:SetAttribute(ATTR[name], true)
		end
	elseif not down and m.active then
		m.active = false
		st.model:SetAttribute(ATTR[name], false)
		flyBoostEnds(st, name)
	end
end

-- Speed / teleport sanity, 4 Hz per car. The client owns the physics, so the server
-- only judges distances over time and puts the car back where it last was believable.
local function sanity()
	local S = DriveConfig.Sanity
	local now = os.clock()
	for player, st in cars do
		local ch = st.chassis
		if st.moving then
			continue
		end
		stepMeter(st, "Boost", now)
		stepMeter(st, "Fly", now)
		-- SKYDIVE 2 2026-11-23 (contract V2): THE SKYDIVE'S ALLOWANCE. A car on the skydive's ascent (its owner's attribute SkyRide) or
		-- flying on for a moment after its driver was thrown out at the top (Skydive) climbs to y 2,800 at up to 360 studs/s:
		-- over the world's top (WorldMax y 960) and the speed rules here. SkydiveService judges that car against the ascent's
		-- timetable instead; this loop leaves it alone (its last good place kept fresh). Nothing else gains height: the
		-- world's bounds, FLY's ceiling (Arcade.worldTop) and these rules are unchanged for every other car.
		if ch.Parent and (player:GetAttribute("SkyRide") ~= nil or player:GetAttribute("Skydive") ~= nil) then
			st.good = { pos = ch.Position, t = now }
			st.sample = { pos = ch.Position, t = now }
			st.strikes = 0
			st.seaSince = nil
			continue
		end
		if not ch.Parent then
			-- the chassis fell out of the world and was destroyed: a fresh car on the road
			-- nearest to where it last was believable
			if player.Parent and raceHandles(player, "destroyed") then
				continue -- racing: a fresh car at the last checkpoint
			end
			if player.Parent then
				local last = st.good.pos
				task.spawn(function()
					local R = roads()
					local at: CFrame? = nil
					if R and type(R.nearestOnRoad) == "function" then
						local ok, q = pcall(R.nearestOnRoad, last)
						if ok and typeof(q) == "Vector3" then
							at = groundAt(q + Vector3.new(0, 4, 0), Vector3.new(0, 0, -1))
						end
					end
					VehicleService:spawn(player, at, covered(last))
				end)
			end
			continue
		end
		local pos = ch.Position
		local mn, mx = worldBounds()
		local outside = pos.X < mn.X or pos.X > mx.X or pos.Z < mn.Z or pos.Z > mx.Z or pos.Y > mx.Y
		if outside or pos.Y < mn.Y or pos.Y < workspace.FallenPartsDestroyHeight + 60 then
			-- racing: a sky track over the world's bounds is left alone (the checks below still run), anything else goes
			-- back to the last checkpoint
			local why = if outside and pos.Y >= mn.Y then "bounds" else "fall"
			if raceHandles(player, why) then
				if why ~= "bounds" then
					continue
				end
			else
				task.spawn(VehicleService.returnToRoad, VehicleService, player, if outside then st.good.pos else pos)
				continue
			end
		end
		if not ch.Anchored and inWater(ch) then
			st.seaSince = st.seaSince or now
			if now - (st.seaSince :: number) > 1.5 then
				st.seaSince = nil
				if not raceHandles(player, "water") then
					task.spawn(VehicleService.returnToRoad, VehicleService, player, pos)
				end
				continue
			end
		else
			st.seaSince = nil
		end
		if not ch.Anchored then
			local owner = ch:GetNetworkOwner()
			if owner ~= player and player.Parent then
				pcall(function()
					ch:SetNetworkOwner(player)
				end)
			end
		end
		local dtS = now - st.sample.t
		local step = (pos - st.sample.pos).Magnitude
		st.sample = { pos = pos, t = now }
		if now < st.graceUntil then
			st.good = { pos = pos, t = now }
			continue
		end
		local bad = dtS > 0 and dtS < 0.6 and step > S.TeleportStep
		local dt = now - st.good.t
		if not bad and dt >= S.Window then
			local d = pos - st.good.pos
			local horiz = Vector3.new(d.X, 0, d.Z).Magnitude / dt
			local rise = d.Y / dt
			local A = DriveConfig.AChassis
			local cap = (st.model:GetAttribute("TopSpeed") or DriveConfig.TopSpeed) * (1 + A.Boost.TopSpeedBonus * (st.model:GetAttribute("BoostScale") or 1))
			local limit = cap * S.SpeedSlack + S.SpeedExtra
			-- on Stick loops/walls the car can move vertically at full speed
			if horiz > limit or rise > math.max(S.MaxRise, limit) then
				st.strikes += 1
				bad = st.strikes >= S.Strikes
			else
				st.strikes = 0
				st.good = { pos = pos, t = now }
			end
		end
		if bad then
			warn(("[VehicleService] %s moved implausibly; putting the car back"):format(player.Name))
			st.strikes = 0
			local back = st.good.pos
			task.spawn(VehicleService.teleport, VehicleService, player, groundAt(back, ch.CFrame.LookVector), true)
		end
	end
end

function VehicleService:Init()
	pcall(function()
		PhysicsService:RegisterCollisionGroup(GROUP)
	end)
	PhysicsService:CollisionGroupSetCollidable(GROUP, GROUP, false)

	local existing = workspace:FindFirstChild("Cars")
	if existing and existing:IsA("Folder") then
		folder = existing
	else
		folder = Instance.new("Folder")
		folder.Name = "Cars"
		folder.Parent = workspace
	end

	-- No title menu any more (2026-10-20): CharacterService spawns the car on join. Spawn only
	-- comes back from an upgrade shop: the car on its pad, facing out of the bay, driver in.
	Net.on("Spawn", function(player)
		local at = garageReturn[player]
		if not at then
			if cars[player] then
				Net.fire(player, "Event", { type = "Spawned" })
			end
			return
		end
		garageReturn[player] = nil
		local model = self:spawn(player, at)
		CharacterService = CharacterService or lazy("CharacterService")
		if CharacterService and CharacterService.seat then
			pcall(CharacterService.seat, CharacterService, player, model, "DriverSeat")
		end
	end)
	Net.on("Despawn", function(player)
		if (player:GetAttribute("Heat") or 0) > 0 then
			return -- no escaping a chase through the menu
		end
		garageReturn[player] = nil
		self:despawn(player)
		away[player] = true
	end)
	-- Drive-in upgrade shop: the car must really be on a GarageZone pad (GARAGE_MARGIN round it), with no wanted level, and the
	-- player in no race lobby or race (RaceState; 2026-11-07: a racer could drive onto a pad and the shop put the car away
	-- mid-race). A no is said ("GarageNo": the client's black goes at once, it used to stay 3 s); a yes puts the car away GARAGE_HIDE
	-- s later, under the client's black, then "Garage" (2026-11-07, user: "make the garage fade into black and the garage instead of
	-- it being instant"; MenuController GARAGE_FADE).
	Net.on("EnterGarage", function(player)
		local function no()
			Net.fire(player, "Event", { type = "GarageNo" })
		end
		local st = cars[player]
		if not st or not st.model.Parent or (player:GetAttribute("Heat") or 0) > 0 then
			no()
			return
		end
		local zone = VehicleService.garageZoneAt(st.chassis.Position, GARAGE_MARGIN)
		if not zone then
			no()
			return
		end
		local race = player:GetAttribute("RaceState")
		if race ~= nil then
			pcall(function() -- (why the shop didn't open: Lib/Notices -> UI/Notice; the client doesn't ask in a race)
				require((script.Parent.Parent :: any).Lib.Notices).tell(player, if race == "Lobby" then "lobby" else "racing")
			end)
			no()
			return
		end
		local back = groundAt(zone.Position, zone.CFrame.LookVector, zone)
		task.delay(GARAGE_HIDE, function()
			-- (the same car, still free: a chase, a race or another car in the meantime is a no)
			if not player.Parent or cars[player] ~= st or not st.model.Parent or (player:GetAttribute("Heat") or 0) > 0
				or player:GetAttribute("RaceState") ~= nil then
				no()
				return
			end
			garageReturn[player] = back
			CharacterService = CharacterService or lazy("CharacterService")
			if CharacterService and CharacterService.vacate then
				pcall(CharacterService.vacate, CharacterService, st.model)
			end
			self:despawn(player)
			away[player] = true
			Net.fire(player, "Event", { type = "Garage" })
		end)
	end)
	Players.PlayerRemoving:Connect(function(player)
		garageReturn[player] = nil
	end)
	Net.on("ResetCar", function(player)
		self:resetCar(player)
	end)
	Net.on("ToRoad", function(player)
		local ok, why = self:toRoad(player)
		if not ok and why then -- (why TELEPORT TO ROAD did nothing: Lib/Notices -> UI/Notice, 2026-11-07)
			local key = ({ cooldown = "wait", arrest = "arrest", moving = "moving", cop = "cops", far = "noRoad", roads = "noRoad" })[why]
			pcall(function()
				require((script.Parent.Parent :: any).Lib.Notices).tell(player, key, if why == "cooldown" then (toRoadAt[player] or 0) - os.clock() else nil)
			end)
		end
	end)
	-- (IntroDone is no longer handled: no intro on join, and it could respawn a car anywhere)
	Net.on("Ability", function(player, name, down)
		onAbility(player, name, down == true)
	end)

	Players.PlayerRemoving:Connect(function(player)
		self:despawn(player)
	end)
end

function VehicleService:Start()
	local acc = 0
	RunService.Heartbeat:Connect(function(dt)
		acc += dt
		if acc >= 0.25 then
			acc = 0
			sanity()
		end
	end)
end

return VehicleService
