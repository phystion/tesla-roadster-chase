--!strict
-- SprintController (2026-11-28; user: "add shift to sprint on ground"): on foot, HOLDING SHIFT (either one) runs the player's own
-- character at Config.OnFoot.Sprint.Speed (24 studs/s; Roblox's walk is StarterPlayer.CharacterWalkSpeed, 16). Released, or
-- standing still, it is the walk again. Roblox's own run animation follows the speed by itself.
--   * Only the character on the ground game: ClientMode "OnFoot" (never in a car, a menu, a film, a talk, a dive).
--   * NOT inside a bank or a store, and not while carrying what was taken there (attributes BankDiamond / StoreCarried): every
--     robbery's numbers are written for 16 studs/s (the lasers' gaps, BankHeist's MinRun, the shop guard's 21 studs/s run), so
--     robbing stays exactly as hard as it was. Not while arrested or cuffed either (ArrestService owns the speed then).
--   * It never fights another system: it only ever writes the sprint speed over the walk speed and the walk speed over its own
--     sprint speed. A humanoid whose WalkSpeed is anything else (0 in an arrest, an officer's lead) is left alone.
--   * PHONES, TABLETS AND GAMEPADS (user: "mobile + ipad not sure how they sprint, typically i guess make it joystick based"):
--     the move stick held at its edge (Sprint.Stick of its reach) for Sprint.StickHold s = sprint; it ends when the stick comes
--     back under Sprint.StickOff. So a short push walks and a long full push runs. Which rule applies follows the device in use
--     (the last input: keyboard / mouse = Shift; touch or gamepad = the stick). In the car Shift stays BOOST: nothing here runs.
-- One look every Rate s and on the key's own events; no per-frame work, no Instance made.
--   SprintController.wants(held, mode, moving, blocked) -> boolean      (pure: the rule, for checks)
--   SprintController.next(current, walk, sprint, want, ours) -> number? (pure: the speed to write now, nil = leave it)
--   SprintController.stick(mag, since, now, on, S) -> (boolean, number?) (pure: the stick's rule: asked, the edge's start time)
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config: any = require(Shared:WaitForChild("Config") :: any)

local SprintController = {}

local S: any = (Config.OnFoot and Config.OnFoot.Sprint) or { Speed = 24, Rate = 0.1, PlaceWithin = 160, Stick = 0.9, StickOff = 0.7, StickHold = 0.45 }
local player = Players.LocalPlayer
local ours = false -- the humanoid's speed is our sprint speed
local acc = 0
local warned = false
local BankHeist: any = nil
local controls: any = nil
local stickOn = false -- the stick's sprint is on
local stickSince: number? = nil -- os.clock the stick reached its edge

-- The stick's rule. mag = the move stick's reach now (0 .. 1), since = when it reached the edge (nil = it is not there), on =
-- the sprint is on by the stick: asked while held at Stick for StickHold s, until it drops under StickOff.
function SprintController.stick(mag: number, since: number?, now: number, on: boolean, cfg: any): (boolean, number?)
	local edge = tonumber(cfg.Stick) or 0.9
	local off = tonumber(cfg.StickOff) or 0.7
	local hold = tonumber(cfg.StickHold) or 0.45
	if on then
		if mag < off then
			return false, nil
		end
		return true, since or now
	end
	if mag >= edge then
		local t0 = since or now
		return now - t0 >= hold, t0
	end
	return false, nil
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

-- "key" (keyboard / mouse) or "stick" (touch, gamepad): the device in use
local function device(): string
	local t = UserInputService:GetLastInputType()
	if t == Enum.UserInputType.Touch or string.sub(t.Name, 1, 7) == "Gamepad" then
		return "stick"
	elseif t == Enum.UserInputType.Keyboard or string.sub(t.Name, 1, 5) == "Mouse" then
		return "key"
	end
	return if UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled then "stick" else "key"
end

function SprintController.wants(held: boolean, mode: string, moving: boolean, blocked: boolean): boolean
	return held and mode == "OnFoot" and moving and not blocked
end

function SprintController.next(current: number, walk: number, sprint: number, want: boolean, mine: boolean): number?
	if want then
		-- only over the plain walk (or our own sprint already): anything else is another system's speed
		if math.abs(current - walk) < 0.01 then
			return sprint
		end
		return nil
	end
	if mine and math.abs(current - sprint) < 0.01 then
		return walk
	end
	return nil
end

local function held(): boolean
	if UserInputService:GetFocusedTextBox() then
		return false
	end
	return UserInputService:IsKeyDown(Enum.KeyCode.LeftShift) or UserInputService:IsKeyDown(Enum.KeyCode.RightShift)
end

-- in a bank or a store, or carrying their goods; arrested or cuffed; in a film, a dive or a talk
local function blocked(pos: Vector3): boolean
	if player:GetAttribute("Cuffed") ~= nil or player:GetAttribute("Arrest") ~= nil then
		return true
	end
	if player:GetAttribute("BankDiamond") ~= nil or player:GetAttribute("StoreCarried") ~= nil or player:GetAttribute("StorePlace") ~= nil then
		return true
	end
	if player:GetAttribute("Skydive") ~= nil or player:GetAttribute("SkyIntro") ~= nil or player:GetAttribute("TalkActive") == true then
		return true
	end
	if BankHeist == nil then
		local ok, mod = pcall(function(): any
			return require(Shared:WaitForChild("BankHeist") :: any)
		end)
		BankHeist = if ok and type(mod) == "table" then mod else false
	end
	if BankHeist and BankHeist.nearest and BankHeist.inside then
		local place, frame = BankHeist.nearest(pos, S.PlaceWithin or 160)
		if place and frame and BankHeist.inside(place, frame, pos) then
			return true
		end
	end
	return false
end

local function look()
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not hum or not root or not root:IsA("BasePart") or hum.Health <= 0 then
		ours = false
		return
	end
	local walk = StarterPlayer.CharacterWalkSpeed
	local sprint = math.max(walk, tonumber(S.Speed) or 24)
	local mode = player:GetAttribute("ClientMode") or "OnFoot"
	local down = false
	if device() == "stick" then
		local mag = 0
		local c = getControls()
		if c and c.GetMoveVector then
			local ok, v = pcall(c.GetMoveVector, c)
			if ok and typeof(v) == "Vector3" then
				mag = math.min(1, Vector3.new(v.X, 0, v.Z).Magnitude)
			end
		end
		stickOn, stickSince = SprintController.stick(mag, stickSince, os.clock(), stickOn, S)
		down = stickOn
	else
		stickOn, stickSince = false, nil
		down = held()
	end
	local want = false
	if down or ours then
		want = SprintController.wants(down, mode, hum.MoveDirection.Magnitude > 0.05, down and blocked(root.Position))
	end
	local v = SprintController.next(hum.WalkSpeed, walk, sprint, want, ours)
	if v ~= nil then
		hum.WalkSpeed = v
		ours = v == sprint and sprint > walk
	elseif not want then
		ours = false
	end
end

function SprintController:Init() end

function SprintController:Start()
	local function safe()
		local ok, err = pcall(look)
		if not ok and not warned then
			warned = true
			warn("[SprintController]", err)
		end
	end
	RunService.Heartbeat:Connect(function(dt: number)
		acc += dt
		if acc >= (tonumber(S.Rate) or 0.1) then
			acc = 0
			safe()
		end
	end)
	UserInputService.InputBegan:Connect(function(input: InputObject)
		if input.KeyCode == Enum.KeyCode.LeftShift or input.KeyCode == Enum.KeyCode.RightShift then
			safe()
		end
	end)
	UserInputService.InputEnded:Connect(function(input: InputObject)
		if input.KeyCode == Enum.KeyCode.LeftShift or input.KeyCode == Enum.KeyCode.RightShift then
			safe()
		end
	end)
	player.CharacterAdded:Connect(function()
		ours = false
	end)
end

return SprintController
