--!strict
-- AdminFreeze: holds a player still on the server while their client shows the Admin Abuse cinematic, and gives everything
-- back: their car's chassis (or their character's root) anchored where it stands, the chase clock stopped, no pull-over and
-- no pot growing (ChaseService:hold), their cops parked with lights on (PoliceService:holdTarget). Nothing is saved, no fine,
-- no arrest. Only what this module anchored is unanchored. Every call is through those services' public functions.
--   Freeze.bind(services)        { chase =, police =, character = }
--   Freeze.holdChase(player)     no new arrest from now on (the lead-up to the cinematic)
--   Freeze.hold(player)          the whole freeze
--   Freeze.release(player)       back to normal (a player without a hold: nothing)
--   Freeze.releaseAll()
--   Freeze.state(player) -> any  tests

local RunService = game:GetService("RunService")

local Freeze = {}

type Hold = { chassis: BasePart?, root: BasePart?, full: boolean, car: Model? }

local holds: { [Player]: Hold } = {}
local Chase: any, Police: any, Character: any = nil, nil, nil
local conn: RBXScriptConnection? = nil
local acc = 0

function Freeze.bind(s: any)
	Chase, Police, Character = s.chase, s.police, s.character
end

local function grip(player: Player, h: Hold)
	if not Character then
		return
	end
	local car, seat = Character:rideOf(player)
	if car then
		-- the driver's freeze holds the car; a passenger just rides in it
		local ch = car.PrimaryPart
		if seat == "DriverSeat" and ch and not ch.Anchored then
			ch.AssemblyLinearVelocity = Vector3.zero
			ch.AssemblyAngularVelocity = Vector3.zero
			ch.Anchored = true
			h.chassis = ch
			h.car = car
		end
	elseif not h.root or not h.root.Parent then
		local root = Character:root(player)
		if root and not root.Anchored then
			root.Anchored = true
			h.root = root
		end
	end
end

local function step(dt: number)
	for player, h in holds do
		if not player.Parent then
			holds[player] = nil
			continue
		end
		if Chase then
			pcall(Chase.hold, Chase, player, true)
			if h.full then
				-- the chase's clock doesn't run: the time goes back onto its start
				pcall(Chase.addProgress, Chase, player, -dt)
			end
		end
		if h.full then
			if Police and Police.holdTarget then
				pcall(Police.holdTarget, Police, player, true) -- (new cops too)
			end
			grip(player, h)
		end
	end
	if next(holds) == nil and conn then
		conn:Disconnect()
		conn = nil
	end
end

local function ensureLoop()
	if conn then
		return
	end
	acc = 0
	conn = RunService.Heartbeat:Connect(function(dt)
		acc += dt
		if acc >= 0.2 then
			local d = acc
			acc = 0
			step(d)
		end
	end)
end

function Freeze.holdChase(player: Player)
	if not holds[player] then
		holds[player] = { full = false }
	end
	if Chase then
		pcall(Chase.hold, Chase, player, true)
	end
	ensureLoop()
end

function Freeze.hold(player: Player)
	local h = holds[player]
	if not h then
		h = { full = true }
		holds[player] = h
	end
	h.full = true
	if Chase then
		pcall(Chase.hold, Chase, player, true)
	end
	if Police and Police.holdTarget then
		pcall(Police.holdTarget, Police, player, true)
	end
	grip(player, h)
	ensureLoop()
end

function Freeze.release(player: Player)
	local h = holds[player]
	if not h then
		return
	end
	holds[player] = nil
	if h.chassis and h.chassis.Parent then
		h.chassis.Anchored = false -- (VehicleService's watch hands the network owner back)
	end
	if h.root and h.root.Parent then
		h.root.Anchored = false
	end
	if player.Parent then
		if Chase then
			pcall(Chase.hold, Chase, player, false)
		end
		if Police and Police.holdTarget then
			pcall(Police.holdTarget, Police, player, false)
		end
	end
end

function Freeze.releaseAll()
	for player in holds do
		Freeze.release(player)
	end
end

function Freeze.state(player: Player): any
	local h = holds[player]
	if not h then
		return nil
	end
	return { full = h.full, chassis = h.chassis ~= nil and h.chassis.Anchored, root = h.root ~= nil and h.root.Anchored }
end

return Freeze
