--!strict
--[[
	CharacterService (RoadsterKit): the part of the game's CharacterService the car needs, and nothing of its on-foot
	play (no getting out, no calling the car, no passengers, no doors).
	A player's character is seated in the Roadster's DriverSeat the moment both exist, and again after every respawn;
	a character that leaves the seat for any reason is put back (KitService's loop).
	`seat` is the game's own routine (src/Server/Services/CharacterService.lua, 2026-11): Seat:Sit, the recline and
	sink onto the cushion, a too-tall avatar scaled down, every body part Massless and in the "Riders" collision group
	(collides with nothing), so the body never changes how the car drives.

	API (what VehicleService and KitService call)
	  CharacterService:seat(player, car, seatName) -> boolean
	  CharacterService:vacate(car)                  everyone out (before a car is removed)
	  CharacterService:isDriving(player) -> boolean
	  CharacterService:rideOf(player) -> (Model?, string?)
]]

local Players = game:GetService("Players")
local PhysicsService = game:GetService("PhysicsService")

local CharacterService = {}

local FOOT, RIDE = "Characters", "Riders"
local CAR_GROUPS = { "PlayerCars" }

type Ride = { car: Model, seat: Seat, name: string, conn: RBXScriptConnection? }
local rides: { [Player]: Ride } = {}

local function group(name: string)
	pcall(function()
		PhysicsService:RegisterCollisionGroup(name)
	end)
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

function CharacterService:rideOf(player: Player): (Model?, string?)
	local r = rides[player]
	if r and r.car.Parent then
		return r.car, r.name
	end
	return nil, nil
end

function CharacterService:isDriving(player: Player): boolean
	local r = rides[player]
	return r ~= nil and r.name == "DriverSeat" and r.car.Parent ~= nil and r.car:GetAttribute("Owner") == player.UserId
end

-- State clean-up when a ride ends for any reason (seat removed, death).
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
	if r.seat.Parent and not r.seat.Occupant then
		r.seat.Disabled = true
	end
	player:SetAttribute("Seat", nil)
	player:SetAttribute("SeatCar", nil)
end

function CharacterService:unseat(player: Player)
	local r = rides[player]
	if not r then
		return
	end
	local hum = humanoidOf(player)
	if hum and r.seat.Occupant == hum then
		local w = r.seat:FindFirstChild("SeatWeld")
		if w then
			w:Destroy()
		end
	end
	endRide(player, r)
end

-- (the game's CharacterService:seat)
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
		if cur.seat == s and s.Occupant == hum then
			return true
		end
		self:unseat(player)
	end
	-- how far the head reaches above the root (any rig, any avatar height), measured upright
	local root = char:FindFirstChild("HumanoidRootPart") :: BasePart?
	local head = char:FindFirstChild("Head") :: BasePart?
	local headUp = if root and head then root.CFrame:PointToObjectSpace(head.Position).Y + head.Size.Y / 2 else 2.2
	-- and where the seat of the pants is: the hip joint below the root, plus half the thigh's thickness
	local hipDrop, thighHalf = 0.45, 0.5
	for _, name in { "RightHip", "Right Hip" } do
		local m = char:FindFirstChild(name, true)
		if root and m and m:IsA("Motor6D") and m.Part0 and m.Part1 then
			hipDrop = -root.CFrame:PointToObjectSpace((m.Part0.CFrame * m.C0).Position).Y
			thighHalf = m.Part1.Size.Z / 2
			break
		elseif root and m and m:IsA("AnimationConstraint") and m.Attachment0 and m.Attachment1 then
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
	local sw = sitDown()
	if not sw then
		-- Seat:Sit refused: never register a ride without a weld, a rider in "Riders" would fall through the world
		s.Disabled = true
		return false
	end
	local base = sw.C0
	local over = fit(sw, base)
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
	setRiding(char, true)
	local r: Ride = { car = car, seat = s, name = seatName, conn = nil }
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
	-- the car's owner simulates the whole assembly
	local owner = Players:GetPlayerByUserId(car:GetAttribute("Owner") or 0)
	if owner then
		pcall(function()
			chassis:SetNetworkOwner(owner)
		end)
	end
	return true
end

-- Everyone out of a car that is going away (their characters stay where they are; KitService seats them again).
function CharacterService:vacate(car: Model)
	for player, r in rides do
		if r.car == car then
			self:unseat(player)
		end
	end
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
	local old = rides[player]
	if old then
		endRide(player, old)
	end
end

function CharacterService:Init()
	group(FOOT)
	group(RIDE)
	for _, g in CAR_GROUPS do
		group(g)
		PhysicsService:CollisionGroupSetCollidable(FOOT, g, false)
	end
	for _, g in { "Default", FOOT, RIDE, table.unpack(CAR_GROUPS) } do
		PhysicsService:CollisionGroupSetCollidable(RIDE, g, false)
	end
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
	end)
end

return CharacterService
