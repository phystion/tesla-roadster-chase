--!strict
-- RadioController: the car radio from inside the car (user: "in car radio should come out of both
-- ears"). RadioService plays each car's radio as a positional Sound "Music" in its chassis, so
-- everyone outside hears it from the car. While the local player sits in a car (driver or
-- passenger, any car), that car's positional Sound is muted locally and a centred 2D copy in
-- SoundService plays the same song in sync instead; on getting out the copy stops and the car's
-- own Sound comes back. The copy carries attribute Radio, so SettingsController puts it in the
-- RoadsterRadio group (music volume, no crash duck).
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")

local RadioController = {}

local DRIFT = 0.35 -- seconds of drift before the copy is re-synced
local player = Players.LocalPlayer
local copy: Sound? = nil
local muted: Sound? = nil
local mutedVolume = 0.55
local MENU_MODES = { Menu = true, Garage = true, Intro = true } -- ClientMode values (MenuController)

local radioCar: Instance? = nil -- seatedRadio's cache: the car, its Music sound, the next re-scan
local radioSound: Sound? = nil
local radioScanAt = 0

-- The radio Sound of the car the local player is sitting in, if any.
local function seatedRadio(): Sound?
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local seat = hum and hum.SeatPart
	if not seat then
		-- SKYDIVE 2 2026-11-23 (contract V2): on a skydive the radio came along (RadioService:carry: the car's Sound now sits in my
		-- root part, attribute Carried): the same centred copy plays from it, until the next car takes it back
		local root = char and char:FindFirstChild("HumanoidRootPart")
		local s = root and root:FindFirstChild("Music")
		if s and s:IsA("Sound") and s:GetAttribute("Carried") == true then
			return s
		end
		return nil
	end
	local cars = workspace:FindFirstChild("Cars")
	local node: Instance? = seat
	while node and node.Parent ~= cars do
		node = node.Parent
	end
	if not node or not cars then
		return nil
	end
	-- found once per car, not by a GetDescendants of the whole car every frame (2026-10-24 perf
	-- pass); a car without its Music sound yet is looked at again 4 times a second
	if node == radioCar and radioSound and radioSound:IsDescendantOf(node) then
		return radioSound
	end
	if node == radioCar and os.clock() < radioScanAt then
		return nil
	end
	radioCar, radioSound, radioScanAt = node, nil, os.clock() + 0.25
	for _, d in node:GetDescendants() do
		if d:IsA("Sound") and d.Name == "Music" then
			radioSound = d
			return d
		end
	end
	return nil
end

local function release()
	if muted and muted.Parent then
		muted.Volume = mutedVolume
	end
	muted = nil
	if copy then
		copy:Stop()
	end
end

local function step()
	local src = seatedRadio()
	if not src then
		release()
		return
	end
	if muted ~= src then
		-- (SKYDIVE 2 2026-11-23: the same song from another Sound (the radio moved from the car to the diver, or back into a car)
		-- keeps the copy playing: no gap at the bail-out)
		if muted and muted.Parent and muted ~= src then
			muted.Volume = mutedVolume
		end
		if not (copy and copy.IsPlaying and copy.SoundId == src.SoundId) then
			release()
		end
		muted = src
		mutedVolume = if src.Volume > 0 then src.Volume else mutedVolume
	end
	if src.Volume ~= 0 then
		mutedVolume = src.Volume
		src.Volume = 0 -- local only: the car keeps its volume for everyone else
	end
	-- no radio on the menu / garage / intro screens, even while still seated (2026-10-24, user: "in
	-- garage i hear a different music ... i guess its the radio i hear in the menu"); the copy
	-- picks the song back up in sync on return
	if MENU_MODES[player:GetAttribute("ClientMode") or ""] then
		if copy and copy.IsPlaying then
			copy:Stop()
		end
		return
	end
	if not copy then
		local s = Instance.new("Sound")
		s.Name = "Music"
		s:SetAttribute("Radio", true)
		s.Looped = false
		s.Parent = SoundService
		copy = s
	end
	local c = copy :: Sound
	c.Volume = mutedVolume
	local playing = src.IsPlaying and src.SoundId ~= ""
	if not playing then
		if c.IsPlaying then
			c:Stop()
		end
		return
	end
	if c.SoundId ~= src.SoundId then
		c.SoundId = src.SoundId
		c.TimePosition = src.TimePosition
		c:Play()
	elseif not c.IsPlaying then
		c.TimePosition = src.TimePosition
		c:Play()
	elseif math.abs(c.TimePosition - src.TimePosition) > DRIFT and src.TimeLength > 0 then
		c.TimePosition = src.TimePosition
	end
end

function RadioController:Start()
	local acc = 0
	RunService.Heartbeat:Connect(function(dt)
		acc += dt
		if acc < 0.15 then
			return
		end
		acc = 0
		local ok, err = pcall(step)
		if not ok then
			warn("[RadioController]", err)
		end
	end)
end

return RadioController
