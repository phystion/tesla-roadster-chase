--!strict
-- CopView (2026-10-29): which police a client sees (user: "for cops, make it so you can only see your
-- own cops, and someone else can only see yours if they sit in your seat. You should not be able to
-- collid with other peoples cops", "make sure for the cops ... this is done to optimize performance since
-- others cops and collisons with all the 12 people in the server casuses lag when close to others").
-- The server marks everything of a chase with the chased player's UserId: AI cops (model attribute
-- ChaseOf, PoliceService; 0 = a patrol, nobody's), roadblocks (model attribute Owner) and arresting
-- officers (ChaseOf, ArrestService). A client shows one, and lets its car touch it, only when it is the
-- VIEWER's: the local player's, or, while they sit in another player's car (the passenger seat), that
-- car owner's. Patrols (ChaseOf 0) and anything unmarked are everyone's.
-- Readers: PoliceController (bodies, sirens, local collisions), EngineSoundController (hums),
-- CockpitScreenController (radar), Minimap (dots), TrafficController (cops ploughing traffic),
-- PedHitController, DriveController (FLY over-flips), EffectsController (spikes), ArrestPoseController
-- (officers). The server keeps the same rule for pull-overs, arrests, bumps, rams and spikes
-- (PoliceService / ChaseService / ArrestService).
-- API: CopView.viewer() -> UserId ; CopView.shows(inst) -> boolean (a cop model, a roadblock part or
-- model, an officer model). Test hook: CopView.everyone = true shows every player's police (the old rule).

local Players = game:GetService("Players")

local CopView = {}
CopView.everyone = false

local cached, cachedAt = 0, -math.huge

-- The UserId whose police this client shows: the owner of the car the local player sits in (their
-- own, or another player's as a passenger), else the local player.
function CopView.viewer(): number
	local now = os.clock()
	if now - cachedAt < 0.2 then
		return cached
	end
	cachedAt = now
	local me = Players.LocalPlayer
	local id = if me then me.UserId else 0
	local char = me and me.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local seat = hum and hum.SeatPart
	local cars = workspace:FindFirstChild("Cars")
	if seat and cars then
		local car: Instance? = seat
		while car and car.Parent ~= cars do
			car = car.Parent
		end
		local owner = car and car:GetAttribute("Owner")
		-- (~= 0: Studio's test players have negative UserIds)
		if type(owner) == "number" and owner ~= 0 and car and car:GetAttribute("Police") ~= true then
			id = owner
		end
	end
	cached = id
	return id
end

function CopView.shows(inst: Instance?): boolean
	if CopView.everyone or not inst then
		return true
	end
	local owner = inst:GetAttribute("ChaseOf")
	if owner == nil then
		-- a roadblock (model attribute Owner), or one of its parts
		local m = if inst:IsA("BasePart") then inst.Parent else inst
		owner = if m then m:GetAttribute("Owner") else nil
	end
	if type(owner) ~= "number" or owner == 0 then
		return true
	end
	return owner == CopView.viewer()
end

return CopView
