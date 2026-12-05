--!strict
-- KitClient (RoadsterKit): the few client duties the game's MenuController, SettingsController and
-- OnFootController had that the driving modules rely on, with none of their menus:
--   * LocalPlayer attribute ClientMode = "Driving" while my character sits in the DriverSeat of my own car
--     (MenuController's rule), else "OnFoot": DriveController, CameraController and the effects read it
--   * TouchDevice / FlyBoostTouch (SettingsController's rule and defaults): the jets' refill rules by device, and on
--     phones and tablets FLY burning BOOST with it
--   * Roblox's own character controls off while driving (OnFootController), so W A S D / the thumbstick / the jump
--     button never act on the seated character; back on if the character is ever out of the car
--   * my own body hidden in the first-person view (OnFootController)
--   * RESPAWN: the kit setting RespawnKey (R), gamepad D-pad down, or KitClient.respawn() (the HUD button): Net
--     "KitRespawn", the car back on its spawn
--   * the kit settings Boost / WallRide: off = BOOST never lights (the chassis' own "BOOST knocked out" timer held
--     on) / no driving up walls (DriveConfig.AChassis.BuildingRide.Enabled). (Fly is the server's: car attribute RaceNoFly.)
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local ContextActionService = game:GetService("ContextActionService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Net"))
local KitSettings = require(Shared:WaitForChild("KitSettings"))
local DriveConfig = require(Shared:WaitForChild("DriveConfig"))

local player = Players.LocalPlayer

local KitClient = {}

-- The respawn keys: the setting's key (an Enum.KeyCode name; R if it isn't one) + gamepad D-pad down.
function KitClient.respawnKey(): Enum.KeyCode
	local name = KitSettings.get("RespawnKey")
	local ok, kc = pcall(function()
		return (Enum.KeyCode :: any)[name]
	end)
	return if ok and typeof(kc) == "EnumItem" then kc else Enum.KeyCode.R
end

local DriveController: any = nil
local controls: any = nil
local controlsOn: boolean? = nil
local hidden = false
local lastRespawn = -math.huge

local function myCar(): Model?
	local cars = workspace:FindFirstChild("Cars")
	if not cars then
		return nil
	end
	for _, m in cars:GetChildren() do
		if m:IsA("Model") and m:GetAttribute("Owner") == player.UserId and m:GetAttribute("Police") ~= true then
			return m
		end
	end
	return nil
end

local function driving(): boolean
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local seat = hum and hum.SeatPart
	if not seat or seat.Name ~= "DriverSeat" then
		return false
	end
	local car = myCar()
	return car ~= nil and seat:IsDescendantOf(car)
end

local function touchDevice(): boolean
	return UserInputService.TouchEnabled and (not UserInputService.KeyboardEnabled or RunService:IsStudio())
end

local function getControls(): any
	if controls then
		return controls
	end
	local ps = player:FindFirstChild("PlayerScripts")
	local pm = ps and ps:FindFirstChild("PlayerModule")
	if pm then
		local ok, mod = pcall(require, pm)
		if ok and mod and mod.GetControls then
			controls = mod:GetControls()
		end
	end
	return controls
end

local function setOwnHidden(on: boolean)
	local char = player.Character
	if not char then
		hidden = false
		return
	end
	if on or hidden then
		local v = if on then 1 else 0
		for _, d in char:GetDescendants() do
			if (d:IsA("BasePart") or d:IsA("Decal")) and (d :: any).LocalTransparencyModifier ~= v then
				(d :: any).LocalTransparencyModifier = v
			end
		end
	end
	hidden = on
end

function KitClient.respawn()
	local now = os.clock()
	if now - lastRespawn < 2.2 then
		return
	end
	lastRespawn = now
	Net.send("KitRespawn")
end

local function frame()
	local isDriving = driving()
	local mode = if isDriving then "Driving" else "OnFoot"
	if player:GetAttribute("ClientMode") ~= mode then
		player:SetAttribute("ClientMode", mode)
	end
	local want = not isDriving
	if want ~= controlsOn then
		local c = getControls()
		if c then
			controlsOn = want
			if want then
				c:Enable()
			else
				c:Disable()
			end
		end
	end
	-- on foot (only between a respawn and the seat): Roblox's own camera
	local cam = workspace.CurrentCamera
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not isDriving and cam and hum then
		if cam.CameraType ~= Enum.CameraType.Custom then
			cam.CameraType = Enum.CameraType.Custom
		end
		if cam.CameraSubject ~= hum then
			cam.CameraSubject = hum
		end
	end
	-- BOOST off: the chassis' own "a hit knocked BOOST out" timer never ends
	if DriveController then
		local sim = DriveController.sim()
		local arcade = sim and sim.arcade
		if arcade then
			if KitSettings.get("Boost") ~= true then
				arcade.boostCutUntil = math.huge
			elseif arcade.boostCutUntil == math.huge then
				arcade.boostCutUntil = 0
			end
		end
	end
	local fp = isDriving and DriveController ~= nil and DriveController.state().camera == "First"
	if fp or hidden then
		setOwnHidden(fp)
	end
end

function KitClient:Init()
	local touch = touchDevice()
	player:SetAttribute("TouchDevice", touch)
	player:SetAttribute("FlyBoostTouch", touch)
	player:SetAttribute("ClientMode", "OnFoot")
end

function KitClient:Start()
	local ok, dc = pcall(require, script.Parent:WaitForChild("DriveController"))
	DriveController = if ok then dc else nil
	ContextActionService:BindAction("RoadsterKitRespawn", function(_, state)
		if state == Enum.UserInputState.Begin and not UserInputService:GetFocusedTextBox() and player:GetAttribute("ClientMode") == "Driving" then
			KitClient.respawn()
		end
		return Enum.ContextActionResult.Pass
	end, false, KitClient.respawnKey(), Enum.KeyCode.DPadDown)
	local ride = DriveConfig.AChassis.BuildingRide
	local function wallRide()
		ride.Enabled = KitSettings.get("WallRide") == true
	end
	wallRide()
	KitSettings.changed("WallRide", wallRide)
	player.CharacterAdded:Connect(function()
		hidden = false
		controlsOn = nil
	end)
	RunService:BindToRenderStep("RoadsterKitClient", Enum.RenderPriority.Camera.Value + 10, function()
		local okF, err = pcall(frame)
		if not okF then
			warn("[RoadsterKit] KitClient:", err)
		end
	end)
end

return KitClient
