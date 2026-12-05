--!strict
-- ContentBotServer (Script, CONTENT PLACE ONLY: ServerScriptService.ContentBotServer of
-- Content_place.rbxl, never src/ or the live game). The server half of the content bot (client: the
-- ContentBot LocalScript). Remote ReplicatedStorage.ContentBot.Remote:
--   "ride", true, { spot = CFrame?, max, driver }  -> the car goes to `spot` (a Ring lane the client
--       picked) if given, wears the content look (every slot default + ContentConfig.Look's wing; the
--       profile's equipped loadout is never touched), every upgrade's stats when `max`, and you sit in
--       its PassengerSeat (CharacterService:seat), a driver figure in its DriverSeat when `driver`.
--       Answers "ride", ok.
--   "ride", false   -> figure out, your own look and stats back (VehicleService:applyLook), you back
--       behind the wheel (Takes sends it as a replay ends).
--   "max", on / "driver", on   -> every upgrade on / off; the driver figure while riding.
--   "place", CFrame?   -> (Takes REC) out of the passenger seat, behind the wheel, moved there first.
--       Answers "place", ok (the driver's seat held).
--   "slow", k          -> (Takes SLOW REC) the car's top speed x k and acceleration x k^2 (1 = off).
--   "unstick", CFrame  -> (the AI bot) a stuck car back on the road there.
-- In this place every car wears the content look and (MAX, on by default) every upgrade: the game's
-- VehicleService:applyLook is wrapped to put them on in the same step (no flicker), and once a second
-- they are put back if anything else changed them.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local folder = ReplicatedStorage:WaitForChild("ContentBot")
local CC = require(folder:WaitForChild("ContentConfig")) :: any
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config")) :: any

local remote = folder:FindFirstChild("Remote") :: RemoteEvent?
if not remote then
	local r = Instance.new("RemoteEvent")
	r.Name = "Remote"
	r.Parent = folder
	remote = r
end
local Remote = remote :: RemoteEvent

-- the game's Bootstrap has its services running once workspace.Cars exists (VehicleService:Init)
workspace:WaitForChild("Cars")
local Services = ServerScriptService:WaitForChild("Services")
local VS = require(Services:WaitForChild("VehicleService")) :: any
local CS = require(Services:WaitForChild("CharacterService")) :: any

type St = { on: boolean, max: boolean, driver: boolean, slow: number? }
local states: { [Player]: St } = {}

local LOOK = Config.lookAttributes({ Wing = CC.Look.Wing })
local MAX = Config.stats(CC.MaxLevels, { Engine = CC.MaxEngine, Wing = CC.Look.Wing })
local STATS = {
	TopSpeed = CC.TopSpeed or MAX.topSpeed,
	Accel = MAX.accel,
	GripScale = MAX.grip,
	BoostSeconds = MAX.boostSeconds,
	FlySeconds = MAX.flySeconds,
	JetRecharge = MAX.jetRecharge,
}

local function newState(): St
	return { on = false, max = true, driver = true }
end

-- The game sets a car's look and stats from the profile (VehicleService:applyLook, also on every
-- profile push: cash, quests ...). In this place it is wrapped: right after it, in the same step, the
-- content look goes on while riding and every upgrade whenever MAX is on (user: "make cars have maxed
-- upgrades too"), so nothing flickers (user: "why is the wing switching on and off": a profile push put
-- the profile's no-wing look on and a once-a-second check put the wing back).
local gameApplyLook = VS.applyLook
VS.applyLook = function(self, player: Player)
	gameApplyLook(self, player)
	local st = states[player]
	local car = self:getCar(player)
	if not st or not car then
		return
	end
	-- the content look always (you record in it, the replay and the car in front wear it)
	for k, v in LOOK do
		car:SetAttribute(k, v)
	end
	if st.max then
		for k, v in STATS do
			car:SetAttribute(k, v)
		end
	end
	-- recording in slow motion (Takes SLOW): the world runs at k, so the car does too (top speed x k,
	-- acceleration x k^2) and the take plays back at full speed
	local k = st.slow
	if k and k < 1 then
		car:SetAttribute("TopSpeed", (car:GetAttribute("TopSpeed") or 120) * k)
		car:SetAttribute("Accel", (car:GetAttribute("Accel") or 38) * k * k)
	end
end

local function dress(player: Player, _car: Model, _max: boolean)
	pcall(VS.applyLook, VS, player)
end

local function dressed(car: Model, on: boolean, max: boolean): boolean
	if on then
		for k, v in LOOK do
			if car:GetAttribute(k) ~= v then
				return false
			end
		end
	end
	if max then
		for k, v in STATS do
			if car:GetAttribute(k) ~= v then
				return false
			end
		end
	end
	return true
end

---------------------------------------------------------------------------------------------
-- The driver figure: an R15 from a plain HumanoidDescription (ArrestService's officer does the same),
-- seated and fitted like CharacterService seats a player; DriverPoseController poses it at the yoke on
-- every client and hides it unless the camera is in the cabin.
---------------------------------------------------------------------------------------------
local function removeDriver(car: Model)
	local d = car:FindFirstChild("ContentDriver")
	if d then
		d:Destroy()
	end
	local seat = car:FindFirstChild("DriverSeat")
	if seat and seat:IsA("Seat") then
		task.defer(function()
			if seat.Parent and not seat.Occupant then
				seat.Disabled = true
			end
		end)
	end
end

local function placeDriver(car: Model, owner: Player)
	if car:FindFirstChild("ContentDriver") then
		return
	end
	local seat = car:FindFirstChild("DriverSeat")
	local chassis = car.PrimaryPart
	if not (seat and seat:IsA("Seat")) or seat.Occupant or not chassis then
		return
	end
	local D = CC.Driver
	local desc: HumanoidDescription? = nil
	if D.UserId then
		local ok, d = pcall(function()
			return Players:GetHumanoidDescriptionFromUserId(D.UserId)
		end)
		if ok then
			desc = d
		end
	end
	if not desc then
		local d = Instance.new("HumanoidDescription")
		d.HeadColor = D.Skin
		d.TorsoColor = D.Top
		d.LeftArmColor = D.Top
		d.RightArmColor = D.Top
		d.LeftLegColor = D.Legs
		d.RightLegColor = D.Legs
		desc = d
	end
	local ok, model = pcall(function()
		return Players:CreateHumanoidModelFromDescription(desc :: HumanoidDescription, Enum.HumanoidRigType.R15)
	end)
	if not ok or not model then
		warn("[ContentBot] driver figure failed:", model)
		return
	end
	local char = model :: Model
	char.Name = "ContentDriver"
	local hum = char:FindFirstChildOfClass("Humanoid") :: Humanoid
	hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	for _, d in char:GetDescendants() do
		if d:IsA("BasePart") then
			d.Massless = true
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
			d.CollisionGroup = "Riders"
		elseif d:IsA("Script") or d:IsA("LocalScript") then
			d:Destroy()
		end
	end
	-- (CharacterService.seat: head height and the seat of the pants, measured upright)
	local root = char:FindFirstChild("HumanoidRootPart") :: BasePart?
	local head = char:FindFirstChild("Head") :: BasePart?
	local headUp = if root and head then root.CFrame:PointToObjectSpace(head.Position).Y + head.Size.Y / 2 else 2.2
	local hipDrop, thighHalf = 0.45, 0.5
	local hip = char:FindFirstChild("RightHip", true)
	if root and hip and hip:IsA("Motor6D") and hip.Part0 and hip.Part1 then
		hipDrop = -root.CFrame:PointToObjectSpace((hip.Part0.CFrame * hip.C0).Position).Y
		thighHalf = hip.Part1.Size.Z / 2
	end
	char:PivotTo(seat.CFrame * CFrame.new(0, 2.5, 0))
	char.Parent = car
	seat.Disabled = false
	seat:Sit(hum)
	local w = seat:FindFirstChild("SeatWeld")
	if not (w and w:IsA("Weld")) then
		char:Destroy()
		seat.Disabled = true
		return
	end
	local base = w.C0
	local recline = math.rad(seat:GetAttribute("Recline") or 0)
	w.C0 = base * CFrame.Angles(recline, 0, 0)
	local rootCF = seat.CFrame * w.C0 * w.C1:Inverse()
	local function chassisY(p: Vector3): number
		return chassis.CFrame:PointToObjectSpace(rootCF:PointToWorldSpace(p)).Y
	end
	local minButt = seat:GetAttribute("MinButt")
	local sink = 0
	if type(minButt) == "number" then
		local butt = chassisY(Vector3.new(0, -hipDrop, 0)) - thighHalf
		sink = math.clamp(butt - minButt, -0.4, 0.8)
	end
	w.C0 = CFrame.new(0, -sink, 0) * w.C0
	local maxHead = seat:GetAttribute("MaxHead")
	if type(maxHead) == "number" then
		local over = chassisY(Vector3.new(0, headUp, 0)) - sink - maxHead
		if over > 0.03 then
			local scale = char:GetScale()
			local f = math.clamp(1 - over / math.max(1.5, headUp + 0.8), 0.78, 1)
			local c1 = w.C1
			if pcall(function()
				char:ScaleTo(scale * f)
			end) then
				w.C1 = CFrame.new(c1.Position * f) * c1.Rotation
			end
		end
	end
	pcall(function()
		chassis:SetNetworkOwner(owner)
	end)
end

---------------------------------------------------------------------------------------------
-- Seats (Seat:Sit refuses a humanoid that has only just left a seat: retried). From one seat of the
-- car to another you get out by the new seat's door first and sit down a moment later:
-- CharacterService:seat stands you up (Humanoid.Sit = false) and sits you down in one step, and your
-- client could take the stand-up after the new seat, throwing you out of it (seen as a replay was
-- stopped: in the driver's seat for 0.06 s, then on foot; user: "i get stuck in car, like in passenger
-- seat. and i cant switch"). A seat that doesn't hold for HOLD_CHECK s is tried again.
---------------------------------------------------------------------------------------------
local SWITCH_PAUSE = 0.3
local HOLD_CHECK = 0.5
local function seatIn(player: Player, car: Model, seatName: string): boolean
	for _ = 1, 8 do
		local ride, name = CS:rideOf(player)
		if ride == car and name == seatName then
			return true
		end
		if ride then
			CS:unseat(player, CS:doorPoint(car, seatName == "PassengerSeat"))
			task.wait(SWITCH_PAUSE)
		end
		if CS:seat(player, car, seatName) then
			task.wait(HOLD_CHECK)
			local held, heldName = CS:rideOf(player)
			if held == car and heldName == seatName then
				return true
			end
		else
			task.wait(0.3)
		end
	end
	return false
end

local function startRide(player: Player, opts: any)
	local st = states[player] or newState()
	states[player] = st
	opts = if type(opts) == "table" then opts else {}
	st.max = opts.max ~= false
	st.driver = opts.driver ~= false
	local car = VS:getCar(player)
	if not car then
		car = VS:spawn(player)
	end
	if typeof(opts.spot) == "CFrame" then
		VS:teleport(player, opts.spot, false)
		car = VS:getCar(player)
	end
	if not car then
		Remote:FireClient(player, "ride", false)
		return
	end
	removeDriver(car)
	st.on = true
	dress(player, car, st.max)
	local ok = seatIn(player, car, "PassengerSeat")
	if ok and st.driver then
		task.wait(0.1)
		placeDriver(car, player)
	end
	if not ok then
		st.on = false
	end
	Remote:FireClient(player, "ride", ok)
end

local function stopRide(player: Player)
	local st = states[player]
	if st then
		st.on = false
	end
	local car = VS:getCar(player)
	if not car then
		return
	end
	removeDriver(car)
	pcall(VS.applyLook, VS, player)
	local ride, name = CS:rideOf(player)
	if ride == car and name == "PassengerSeat" then
		task.wait(0.15)
		seatIn(player, car, "DriverSeat")
	end
end

Remote.OnServerEvent:Connect(function(player: Player, what: any, a: any, b: any)
	if what == "ride" then
		if a == true then
			startRide(player, b)
		else
			stopRide(player)
		end
	elseif what == "place" then
		-- recording a take (Takes): behind the wheel of your own car, moved to `a` first when given
		-- (behind where the car in front starts)
		local st = states[player] or newState()
		states[player] = st
		local car = VS:getCar(player)
		if car and st.on then
			st.on = false
			removeDriver(car)
			pcall(VS.applyLook, VS, player)
		end
		if not car then
			car = VS:spawn(player)
		end
		if typeof(a) == "CFrame" then
			VS:teleport(player, a, false)
			car = VS:getCar(player)
		end
		if car then
			task.wait(0.15)
		end
		Remote:FireClient(player, "place", car ~= nil and seatIn(player, car, "DriverSeat"))
	elseif what == "reseat" then
		-- (Takes PLAY) the rider fell out of the passenger seat mid replay: back in it
		local st = states[player]
		local car = VS:getCar(player)
		if st and st.on and car then
			seatIn(player, car, "PassengerSeat")
		end
	elseif what == "slow" then
		local st = states[player] or newState()
		states[player] = st
		st.slow = if type(a) == "number" and a > 0.1 and a < 1 then a else nil
		pcall(VS.applyLook, VS, player)
	elseif what == "unstick" then
		-- the bot car got stuck (a spin into a wall, a bad landing): back on the road where the client says
		local st = states[player]
		if st and st.on and typeof(a) == "CFrame" then
			VS:teleport(player, a, false)
		end
	elseif what == "max" or what == "driver" then
		local st = states[player] or newState()
		states[player] = st
		local car = VS:getCar(player)
		if what == "max" then
			st.max = a == true
			if car then
				dress(player, car, st.max)
			end
		else
			st.driver = a == true
			if st.on and car then
				if st.driver then
					placeDriver(car, player)
				else
					removeDriver(car)
				end
			end
		end
	end
end)

Players.PlayerRemoving:Connect(function(player)
	states[player] = nil
end)

-- every upgrade from the start (MAX is on by default): the car is parented after spawn's own
-- applyLook, so dress it again once it is in the world
local function joined(player: Player)
	states[player] = states[player] or newState()
end
Players.PlayerAdded:Connect(joined)
for _, p in Players:GetPlayers() do
	joined(p)
end
VS.CarSpawned:Connect(function(player: Player)
	task.defer(function()
		pcall(VS.applyLook, VS, player)
	end)
end)

-- a safety net: if anything else ever changes the look / stats, put them back
task.spawn(function()
	while true do
		task.wait(1)
		for player, st in states do
			do
				local car = VS:getCar(player)
				if car and not dressed(car, true, st.max and not st.slow) then
					dress(player, car, st.max)
				end
			end
		end
	end
end)
