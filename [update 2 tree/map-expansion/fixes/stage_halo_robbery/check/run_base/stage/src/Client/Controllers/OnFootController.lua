--!nonstrict
-- OnFootController: the player as a character (2026-10-20). While LocalPlayer.ClientMode is
-- "OnFoot" the normal Roblox character controls and camera run; while "Driving" they are
-- switched off (DriveController and CameraController are in charge) and, in first person,
-- your own character is hidden (the seated body stays visible to everyone else). Being
-- arrested (attribute Cuffed): no controls at all.
-- Context actions (the HUD shows a button only while one applies):
--   Enter / Exit   own car (enter E or F, exit F, gamepad X, the touch button); exit at any
--                  speed since 2026-10-27 (E / Q switch drive modes while driving)
--   Ride / Exit    another player's car (2026-10-27, user: "make it so player can get into
--                  passenger too"): the same ENTER (E, F, gamepad X, tap) at its free passenger
--                  door rides along (PassengerController.target, RideCar; the nearer of that door
--                  and your own car wins); riding, EXIT (F, gamepad X, tap; not E) gets you out
--   Call car       your car back to the Home lot (C or the HUD button; not in a chase)
--   Despawn car    the same key / button while your car is close (server attribute CarNear;
--                  not in a chase): the car is put away (2026-10-23)
-- While riding as a passenger the camera is CameraController's (1st / 3rd person), not Roblox's.
-- SKYDIVE 2026-11-22: EXIT in the air in Cloud Nine's jump zone with a parachute is a bail-out (the server's word:
-- SkydiveService); while the Skydive attribute is set, no CALL CAR / DESPAWN / ENTER.
-- API (Hud): OnFootController.actions() -> { enter, ride (owner UserId), exit, call, despawn }
--            OnFootController.press(name, down)  name "Enter" | "Call"

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ContextActionService = game:GetService("ContextActionService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Net"))
local Config = require(Shared:WaitForChild("Config"))

local R = Config.OnFoot
local player = Players.LocalPlayer
local OnFootController = {}

local controls: any = nil
local controlsOn: boolean? = nil
local hidden = false
local DriveController: any = nil
local PassengerController: any = nil
local lastActions = { enter = false, exit = false, call = false }

local function mode(): string
	return player:GetAttribute("ClientMode") or "OnFoot"
end

local function restrained(): boolean
	return player:GetAttribute("Cuffed") ~= nil
end

local function myCar(): Model?
	local cars = workspace:FindFirstChild("Cars")
	local car = cars and cars:FindFirstChild("Roadster_" .. player.UserId)
	return if car and car:IsA("Model") then car else nil
end

local function rootOf(): BasePart?
	local c = player.Character
	local hum = c and c:FindFirstChildOfClass("Humanoid")
	local r = c and c:FindFirstChild("HumanoidRootPart")
	if hum and hum.Health > 0 and r and r:IsA("BasePart") then
		return r
	end
	return nil
end

local function seated(): boolean
	local c = player.Character
	local hum = c and c:FindFirstChildOfClass("Humanoid")
	return hum ~= nil and hum.SeatPart ~= nil
end

-- riding along in another player's car (its PassengerSeat)
local function riding(): boolean
	local c = player.Character
	local hum = c and c:FindFirstChildOfClass("Humanoid")
	local s = hum and hum.SeatPart
	return s ~= nil and s.Name == "PassengerSeat"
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

function OnFootController.actions()
	return lastActions
end

-- Why a press did nothing (UI/Notice: a few words and an icon; 2026-11-07, user: "Notifications for whenever you can't
-- access stuff").
local function notice(key: string, n: number?)
	pcall(function()
		local ui = script.Parent.Parent:FindFirstChild("UI")
		local m = ui and ui:FindFirstChild("Notice")
		if m then
			(require(m) :: any).show(key, n)
		end
	end)
end
local RACING = { Count = true, Grid = true, Racing = true, Finished = true }

local function compute()
	local m = mode()
	local a = { enter = false, ride = nil :: number?, exit = false, call = false, despawn = false }
	local car = myCar()
	local ch = car and car.PrimaryPart
	local free = not restrained()
	local chased = (player:GetAttribute("Heat") or 0) > 0
	if m == "Driving" then
		a.exit = free and ch ~= nil -- (at any speed since 2026-10-27: CharacterService onExit)
	elseif m == "OnFoot" and free and riding() then
		a.exit = true -- a passenger gets out by the passenger door (CharacterService onExit)
	elseif m == "OnFoot" and free and not seated() then
		local root = rootOf()
		local own = math.huge
		if root and ch then
			local d = (root.Position - ch.Position).Magnitude
			local locked = (car:GetAttribute("LockedUntil") or 0) > workspace:GetServerTimeNow()
			a.enter = d <= R.EnterRange and not locked
			if a.enter then
				own = d
			end
			a.call = d > 80 and not chased
		elseif root and not car then
			a.call = not chased
		end
		-- another player's free passenger door within reach, nearer than my own car: RIDE
		local t = PassengerController and PassengerController.target()
		if t and t.dist < own then
			a.enter = false
			a.ride = t.owner
		end
		-- DESPAWN (the same button / C / gamepad Y while the car is close): the server's CarNear
		a.despawn = root ~= nil and not chased and player:GetAttribute("CarNear") == true
		if a.despawn then
			a.call = false
		end
		-- SKYDIVE 2026-11-22: during a skydive or its put-back (attribute Skydive, SkydiveService) no CALL CAR / DESPAWN: the
		-- car comes back by itself when the dive ends (CharacterService refuses them too)
		if player:GetAttribute("Skydive") ~= nil then
			a.call, a.despawn, a.enter = false, false, false
		end
		-- STORES 2 2026-11-23: inside a shop (Controllers/StoreShelfController sets StoreInside on this client) E / X take
		-- things off the shelves: no ENTER or RIDE through the shop's wall into a car parked at its front; nor from the
		-- guard's shoulder on his way out of the door (StoreCarried: the server's, Services/StoreGuardService)
		if player:GetAttribute("StoreInside") ~= nil or player:GetAttribute("StoreCarried") ~= nil then
			a.enter, a.ride = false, nil
		end
	end
	lastActions = a
end

function OnFootController.press(...: any)
	local first = ...
	local name, down
	if first == OnFootController then
		name, down = select(2, ...)
	else
		name, down = ...
	end
	if not down then
		return
	end
	compute()
	local a = lastActions
	if name == "Enter" then
		if a.exit and RACING[player:GetAttribute("RaceState") or ""] then
			notice("racing") -- (no getting out in a race: CharacterService refuses it)
		elseif a.exit then
			Net.send("ExitCar")
		elseif a.ride then
			Net.send("RideCar", a.ride)
		elseif a.enter then
			Net.send("EnterCar")
		end
	elseif name == "Call" then
		if a.despawn and player:GetAttribute("TutorialActive") == true then
			notice("tutorial") -- (the tutorial is guiding them to this car: CharacterService refuses it)
		elseif a.despawn then
			Net.send("DespawnCar")
		elseif a.call then
			local left = (tonumber(player:GetAttribute("CallCarReadyAt")) or 0) - workspace:GetServerTimeNow()
			if left > 0.5 then
				notice("wait", left) -- (the ring is still filling)
			else
				Net.send("CallCar")
			end
		elseif mode() == "OnFoot" and not seated() and not restrained() and (player:GetAttribute("Heat") or 0) > 0 then
			notice("chase") -- (no CALL CAR / DESPAWN in a chase)
		end
	end
end

-- My body's parts and decals, kept current by signals instead of a GetDescendants every frame
-- (2026-10-24 perf pass: first person runs this every frame).
local bodyChar: Model? = nil
local bodyParts: { Instance } = {}
local bodyDirty = true
local bodyConns: { RBXScriptConnection } = {}
local function ownBody(char: Model): { Instance }
	if char ~= bodyChar then
		for _, c in bodyConns do
			c:Disconnect()
		end
		table.clear(bodyConns)
		bodyChar = char
		bodyDirty = true
		local function dirty()
			bodyDirty = true
		end
		table.insert(bodyConns, char.DescendantAdded:Connect(dirty))
		table.insert(bodyConns, char.DescendantRemoving:Connect(dirty))
	end
	if bodyDirty then
		bodyDirty = false
		table.clear(bodyParts)
		for _, d in char:GetDescendants() do
			if d:IsA("BasePart") or d:IsA("Decal") then
				table.insert(bodyParts, d)
			end
		end
	end
	return bodyParts
end

local function setOwnHidden(on: boolean)
	local char = player.Character
	if not char then
		hidden = false
		return
	end
	if on or hidden then
		local v = if on then 1 else 0
		-- re-checked every frame (something may reset it), but only a differing value is written
		for _, d in ownBody(char) do
			if (d :: any).LocalTransparencyModifier ~= v then
				(d :: any).LocalTransparencyModifier = v
			end
		end
	end
	hidden = on
end

local function frame()
	compute()
	local m = mode()
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	-- character controls only on foot and free
	local want = m == "OnFoot" and not restrained() and not seated() and player:GetAttribute("TalkActive") ~= true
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
	-- camera: ours while driving or riding along (CameraController), Roblox's on foot
	local cam = workspace.CurrentCamera
	if m == "OnFoot" and cam and hum and not riding() and player:GetAttribute("TalkActive") ~= true then
		if cam.CameraType ~= Enum.CameraType.Custom then
			cam.CameraType = Enum.CameraType.Custom
		end
		if cam.CameraSubject ~= hum then
			cam.CameraSubject = hum
		end
	end
	-- first person in the car: hide my own body (others still see it). Seated, DriverPoseController
	-- hides it (all but the first-person arms since 2026-11-20), so this covers only the moments
	-- driving without a seat; writing here too would fight its arms every frame.
	local fp = m == "Driving" and not seated() and DriveController ~= nil and DriveController.state().camera == "First"
	if fp or hidden then
		setOwnHidden(fp)
	end
end

function OnFootController:Init() end

function OnFootController:Start()
	local ok, dc = pcall(require, script.Parent:WaitForChild("DriveController"))
	DriveController = if ok then dc else nil
	local okP, pc = pcall(require, script.Parent:WaitForChild("PassengerController"))
	PassengerController = if okP then pc else nil
	ContextActionService:BindAction("RoadsterOnFootEnter", function(_, state, input)
		-- (a passenger gets out with F / X / tap like the driver: E never exits. The driver neither:
		-- E was the next drive mode in the car until 2026-10-28, and F stays the one exit key)
		local inCar = riding() or player:GetAttribute("ClientMode") == "Driving"
		if state == Enum.UserInputState.Begin and not (input.KeyCode == Enum.KeyCode.E and inCar) then
			OnFootController.press("Enter", true)
		end
		return Enum.ContextActionResult.Pass
	end, false, Enum.KeyCode.E, Enum.KeyCode.F, Enum.KeyCode.ButtonX) -- E enters, F / X enter and exit
	ContextActionService:BindAction("RoadsterOnFootCall", function(_, state)
		if state == Enum.UserInputState.Begin then
			OnFootController.press("Call", true)
		end
		return Enum.ContextActionResult.Pass
	end, false, Enum.KeyCode.C)
	player.CharacterAdded:Connect(function()
		hidden = false
		controlsOn = nil
	end)
	RunService:BindToRenderStep("RoadsterOnFoot", Enum.RenderPriority.Camera.Value + 10, function()
		local ok2, err = pcall(frame)
		if not ok2 then
			warn("[OnFootController]", err)
		end
	end)
end

return OnFootController
