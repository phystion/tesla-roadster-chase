--!strict
-- CineCast: who is in the film, all R15 (user: "Keep all models r15 in the animation", "faces look good"). The driver is the
-- player's own avatar, the friend a friend's (a friend in this server first, else a random friend, else another player here, else
-- a stock R15). The chief is the premiere's presenter (Shared/Cinematic: dark suit, white shirt, red tie, short dark hair; the man
-- whose voice opens the game) as a dressed R15 with a dynamic head; officers the same in police blue (Config.CastLooks). A dynamic
-- head's mouth and brows move through FaceControls: the chief's mouth follows his voice lines.
--   Cast.pickFriend() -> userId?
--   Cast.seated(model, parent, passenger?) -> rig     in a seat: DriverPose's pose as the base, rig.seat and rig.headAt in the car's frame.
--                                                     A player's avatar keeps everything it wears (user: "you shouldnt have touched regular
--                                                     characters"); one whose hat or mask stands above the roof is made a little smaller to fit.
--   Cast.standIn() -> Model                           the passenger when there's nobody to take along
--   Cast.chief(parent) -> rig   rig.phone
--   Cast.officer(parent, "officer1" | "officer2") -> rig

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local DriverPose = require(Shared:WaitForChild("DriverPose"))
local Rig = require(script.Parent:WaitForChild("CineRig"))
local Config = require(script.Parent:WaitForChild("Config"))

local Cast = {}

local C = Color3.fromRGB

-- Studio tests can fix the choice.
Cast.debugFriend = nil :: number?
Cast.debugNoFriends = false
Cast.isFriend = function(lp: Player, userId: number): boolean -- (a test account has no friends: tests put a stand-in here)
	return lp:IsFriendsWith(userId)
end
Cast.lastPick = nil :: string?

function Cast.pickFriend(): number?
	local lp = Players.LocalPlayer
	if Cast.debugFriend then
		Cast.lastPick = "debug"
		return Cast.debugFriend
	end
	-- every player here asked at once (11-06: one after another, a full server took a second or more each, behind the film's black); what's
	-- answered within Cine.FriendWait s counts
	local here, others = {}, {}
	local pending = 0
	for _, p in Players:GetPlayers() do
		if p ~= lp then
			local id = p.UserId
			table.insert(others, id)
			if not Cast.debugNoFriends then
				pending += 1
				task.spawn(function()
					local ok, yes = pcall(function()
						return Cast.isFriend(lp, id)
					end)
					if ok and yes then
						table.insert(here, id)
					end
					pending -= 1
				end)
			end
		end
	end
	local askedBy = os.clock() + (Config.Cine.FriendWait or 1.5)
	while pending > 0 and os.clock() < askedBy do
		task.wait(0.05)
	end
	here = table.clone(here) -- (a late answer can't change the pick)
	if #here > 0 then
		Cast.lastPick = "friend here"
		return here[math.random(1, #here)]
	end
	if not Cast.debugNoFriends then
		local ok, pages = pcall(function()
			return Players:GetFriendsAsync(lp.UserId)
		end)
		if ok and pages then
			local list = {}
			local okPage, page = pcall(function()
				return pages:GetCurrentPage()
			end)
			if okPage and type(page) == "table" then
				for _, row in page do
					if type(row) == "table" and type(row.Id) == "number" then
						table.insert(list, row.Id)
					end
				end
			end
			if #list > 0 then
				Cast.lastPick = "random friend"
				return list[math.random(1, #list)]
			end
		end
	end
	if #others > 0 then
		Cast.lastPick = "someone here"
		return others[math.random(1, #others)]
	end
	Cast.lastPick = "stock"
	return nil
end

local function deco(rig: any, onName: string, name: string, size: Vector3, c0: CFrame, color: Color3, material: Enum.Material?): BasePart?
	local on = rig.model:FindFirstChild(onName)
	if not on or not on:IsA("BasePart") then
		return nil
	end
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	p.CFrame = on.CFrame * c0
	local w = Instance.new("Weld")
	w.Part0 = on
	w.Part1 = p
	w.C0 = c0
	w.Parent = p
	p.Parent = rig.model
	rig:adopt(p)
	return p
end
Cast.deco = deco

-- The highest point of what they're wearing, in the car's frame, seated in `parkCF`.
local function topOfHats(model: Model, parkCF: CFrame): number
	local top = -math.huge
	for _, acc in model:GetChildren() do
		local h = acc:IsA("Accessory") and acc:FindFirstChild("Handle")
		-- (layered clothing's box is the standing body's, not the seated shape; a mesh rarely fills its box's corners)
		if h and h:IsA("BasePart") and not h:FindFirstChildOfClass("WrapLayer") then
			local half = h.Size * 0.375
			for _, sx in { -1, 1 } do
				for _, sy in { -1, 1 } do
					for _, sz in { -1, 1 } do
						local p = parkCF:PointToObjectSpace(h.CFrame:PointToWorldSpace(Vector3.new(sx * half.X, sy * half.Y, sz * half.Z)))
						top = math.max(top, p.Y)
					end
				end
			end
		end
	end
	return top
end

-- In a seat: pose from DriverPose, head kept under the roof.
-- SEATS 2026-11-24: `seat` = the film car's body's seat (BodyKits.seat(body, passenger), CineDirector): a body with its own seat puts
-- them on it and keeps the head (and the hats' re-fit) under its headTop; nil, or a body without one, as before.
function Cast.seated(model: Model, parent: Instance, passenger: boolean?, parkCF: CFrame, seat: any?): any
	local own = seat ~= nil and seat.custom == true
	local roofY = if own then seat.headTop else DriverPose.ROOF_Y
	local cushionY = if own then seat.cushion else DriverPose.CUSHION_Y
	local rig = Rig.new(model, parent)
	local measure = DriverPose.measure(model)
	local k = DriverPose.fitScale(measure, seat)
	if k < 1 then
		pcall(function()
			model:ScaleTo(k)
		end)
	end
	local function seatAt(scale: number): CFrame
		if own then
			return DriverPose.rootIn(measure, scale, seat)
		end
		local cf = DriverPose.rootIn(measure, scale)
		return if passenger then CFrame.new(-cf.X, cf.Y, cf.Z) * cf.Rotation else cf
	end
	local cf = seatAt(k)
	rig.seat = cf
	rig:setBase(DriverPose.pose(false, if own then seat.recline else DriverPose.RECLINE, passenger))
	-- where the head is: measured seated, a moment later (the joints solve on the next step)
	local head = model:FindFirstChild("Head") :: BasePart?
	rig.headAt = Vector3.new(cf.X, cf.Y + 1.3, cf.Z + 0.25)
	rig.root.CFrame = parkCF * cf
	rig:play(nil, 0)
	task.delay(0.2, function()
		if not model.Parent then
			return
		end
		local top = topOfHats(model, parkCF)
		rig.hatTop = top
		if top > roofY then -- SEATS 2026-11-24: roofY / cushionY = the seat's (DriverPose.ROOF_Y / CUSHION_Y for the Roadster's)
			local k2 = math.clamp(k * (roofY - cushionY) / (top - cushionY), 0.7, 1)
			pcall(function()
				model:ScaleTo(k2)
			end)
			rig.seat = seatAt(k2)
			rig.root.CFrame = parkCF * rig.seat
			rig:play(nil, 0)
			task.wait(0.15)
			if not model.Parent then
				return
			end
		end
		if head then
			rig.headAt = parkCF:PointToObjectSpace(head.Position)
			-- the room over them under the glass, for a clip that lifts them (CineDirector: the float, the slam's start; user 11-06: "they clip though the
			-- ceiling"): from the top of the head or of the highest thing worn, layered ones too (their box is the standing shape's: the room only gets smaller)
			local top = rig.headAt.Y + head.Size.Y / 2
			for _, acc in model:GetChildren() do
				local h = acc:IsA("Accessory") and acc:FindFirstChild("Handle")
				if h and h:IsA("BasePart") then
					local half = h.Size * 0.375
					for _, sx in { -1, 1 } do
						for _, sy in { -1, 1 } do
							for _, sz in { -1, 1 } do
								top = math.max(top, parkCF:PointToObjectSpace(h.CFrame:PointToWorldSpace(Vector3.new(sx * half.X, sy * half.Y, sz * half.Z))).Y)
							end
						end
					end
				end
			end
			-- (measured where it was parked: a person already shown in the car reads as far over the roof, so no lift at all; at most 0.6 whatever happens)
			rig.room = math.clamp(math.min(DriverPose.roofAt(rig.headAt.Z), if own then seat.headTop + 0.1 else math.huge) - 0.1 - top, 0, 0.6) -- SEATS 2026-11-24: + the seat's headTop
		end
	end)
	return rig
end

function Cast.standIn(): Model?
	return Rig.fromLook(Config.CastLooks.friend, Config.CastBody)
end

-- A dressed person standing: hands stay skin under a shirt's sleeves, shoes polished.
local function dressed(look: any, parent: Instance): any
	local model = Rig.fromLook(look, Config.CastBody)
	if not model then
		return nil
	end
	local rig = Rig.new(model, parent)
	rig:setBase({})
	for _, n in { "LeftHand", "RightHand" } do
		local h = model:FindFirstChild(n)
		if h and h:IsA("BasePart") then
			h.Color = look.skin
		end
	end
	for _, n in { "LeftFoot", "RightFoot" } do
		local h = model:FindFirstChild(n)
		if h and h:IsA("BasePart") then
			h.Color = look.shoes
			h.Material = Enum.Material.SmoothPlastic
			h.Reflectance = 0.1
		end
	end
	return rig
end

function Cast.chief(parent: Instance): any
	local rig = dressed(Config.CastLooks.chief, parent)
	if not rig then
		return nil
	end
	-- his mouth is his voice's (Cast.setMouth), not a clip's
	for _, n in { "JawDrop", "LeftUpperLipRaiser", "RightUpperLipRaiser", "LeftLipStretcher", "RightLipStretcher", "LipsTogether" } do
		rig.faceSkip[n] = true
	end
	-- the phone, in the right hand; hidden until it comes out of the jacket. Its place in the hand: found with the arm at his ear
	-- (CineClips PHONE_EAR): it lies along his cheek, top at the ear, the bottom toward the mouth.
	local c0 = CFrame.new(-0.3522, -0.1666, 0.2650, -0.4955, 0.8623, 0.0997, -0.5752, -0.4122, 0.7060, 0.6499, 0.2926, 0.7009)
	-- (a dark matte case: the light grey metal one glinted as it swung from the jacket to his ear, user 11-06: "when the guy pulls out his phone his
	-- roblox model still flashes")
	local phone = deco(rig, "RightHand", "Phone", Vector3.new(0.5, 1, 0.09), c0, C(30, 32, 36), Enum.Material.SmoothPlastic)
	-- (its screen faces his cheek at the ear, so it shows while he thumbs it)
	local screen = deco(rig, "RightHand", "PhoneScreen", Vector3.new(0.44, 0.92, 0.012), c0 * CFrame.new(0, 0, -0.05), C(120, 160, 210), Enum.Material.SmoothPlastic)
	rig.phone = { phone, screen }
	if phone and screen then
		phone.Transparency, screen.Transparency = 1, 1
	end
	return rig
end

-- Mouth by loudness (0..1): the chief speaks in time with his voice lines. He snarls as it opens.
function Cast.setMouth(rig: any, open: number)
	if not rig.fc then
		return
	end
	local k = math.clamp(open, 0, 1)
	rig:setFace("JawDrop", k)
	rig:setFace("LeftUpperLipRaiser", k * 0.55)
	rig:setFace("RightUpperLipRaiser", k * 0.55)
	rig:setFace("LeftLipStretcher", k * 0.3)
	rig:setFace("RightLipStretcher", k * 0.3)
end

function Cast.showPhone(rig: any, on: boolean)
	if rig.phone then
		for _, p in rig.phone do
			if p then
				p.Transparency = if on then 0 else 1
			end
		end
	end
end

function Cast.officer(parent: Instance, key: string?): any
	return dressed(Config.CastLooks[key or "officer1"], parent)
end

return Cast
