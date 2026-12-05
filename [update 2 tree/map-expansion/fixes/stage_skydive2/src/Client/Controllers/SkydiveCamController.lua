--!strict
-- SkydiveCamController (SKYDIVE 2 2026-11-23, contract V2 item 10: [update 2 tree/map-expansion/contracts/V2_skydive_overhaul.md;
-- the user: "add a camera script + animation for the skydiving"): THE SKYDIVE CAMERA. The maths is Shared/SkydiveView
-- (pure: one orbit camera, per-phase numbers in SkydiveConfig.Camera); what to frame comes from Controllers/
-- SkydiveController.camInfo() (the car on the ascent, the body in free fall and under the canopy, the body for a moment
-- after a touch-down; nil = nothing).
--   * How it sits beside the game's cameras: it is bound one step AFTER them (RenderPriority.Camera + 2: Roblox's own camera
--     runs at Camera, Controllers/CameraController at Camera + 1) and, while there is something to frame, writes the
--     camera's CFrame / Focus / FieldOfView over theirs. It never changes CameraType or CameraSubject and never stops the
--     other cameras: the moment camInfo() is nil (landed, put back, died, left, seated by another system, an error here)
--     the game's own camera is what is on screen, eased back to over Camera.Out s (no cut), the field of view put back.
--     There is no state to get stuck in.
--   * The player turns it: right mouse drag, a finger dragged on open screen, the right stick (SkydiveConfig.Camera Mouse /
--     Touch / Stick). The code only keeps the subject framed: it never turns toward a ring or the islet (those are shown by
--     UI/SkydiveHud's markers).
-- API (checks): SkydiveCamController.debugState() -> { holding, phase, out }
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local SkydiveConfig = require(Shared:WaitForChild("SkydiveConfig"))
local SkydiveView = require(Shared:WaitForChild("SkydiveView"))

local K = SkydiveConfig
local C = K.Camera
local SkydiveCamController = {}
local player = Players.LocalPlayer

local cam = SkydiveView.newCam()
local holding = false
local last: { cf: CFrame, fov: number }? = nil
local out: { cf: CFrame, fov: number, t: number }? = nil
local footFov = 70 -- the on-foot camera's field of view, as last seen while this camera was not in charge
-- the player's turn since the last frame
local look = { mouse = false, touch = nil :: InputObject?, stick = Vector2.zero, dYaw = 0, dPitch = 0 }

local controllerMod: any = nil
local function controller(): any
	if controllerMod == nil then
		local m = script.Parent:FindFirstChild("SkydiveController")
		local ok, mod = pcall(require, m)
		controllerMod = if ok and type(mod) == "table" then mod else false
	end
	return controllerMod or nil
end

local function release(camera: Camera?)
	if not holding then
		return
	end
	holding = false
	SkydiveView.camReset(cam)
	look.mouse, look.touch, look.dYaw, look.dPitch = false, nil, 0, 0
	out = if last and camera then { cf = last.cf, fov = last.fov, t = 0 } else nil
	last = nil
end

local function render(dt: number)
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	local SC = controller()
	local info = nil
	if SC and SC.camInfo and player:GetAttribute("TalkActive") ~= true then
		local ok, res = pcall(SC.camInfo)
		info = if ok then res else nil
	end
	if info then
		local stick = look.stick
		local turning = look.mouse or look.touch ~= nil or stick.Magnitude > 0.15
		info.dYaw = look.dYaw - (if stick.Magnitude > 0.15 then stick.X * C.Stick * dt else 0)
		info.dPitch = look.dPitch + (if stick.Magnitude > 0.15 then stick.Y * C.Stick * 0.6 * dt else 0)
		info.input = turning
		info.now = os.clock()
		look.dYaw, look.dPitch = 0, 0
		local cf, fov, focus = SkydiveView.camStep(cam, info, dt)
		if cf and fov and focus then
			out = nil
			holding = true
			last = { cf = cf, fov = fov }
			camera.CFrame = cf
			camera.Focus = CFrame.new(focus)
			camera.FieldOfView = fov
			return
		end
	end
	release(camera)
	local o = out
	if o then
		-- handing back: from where this camera was to where the game's own camera is this frame (it has just written it)
		o.t += dt
		local driving = player:GetAttribute("ClientMode") == "Driving"
		local a = SkydiveView.smooth(o.t / C.Out)
		local wantFov = if driving then camera.FieldOfView else footFov
		if a >= 1 then
			out = nil
			if not driving then
				camera.FieldOfView = footFov
			end
		else
			camera.CFrame = o.cf:Lerp(camera.CFrame, a)
			camera.FieldOfView = o.fov + (wantFov - o.fov) * a
		end
	elseif player:GetAttribute("ClientMode") == "OnFoot" then
		footFov = camera.FieldOfView
	end
end

function SkydiveCamController.debugState(): any
	return { holding = holding, phase = cam.phase, out = out ~= nil }
end

function SkydiveCamController:Init() end

function SkydiveCamController:Start()
	UserInputService.InputBegan:Connect(function(input, processed)
		if not holding or processed then
			return
		end
		if input.UserInputType == Enum.UserInputType.MouseButton2 then
			look.mouse = true
		elseif input.UserInputType == Enum.UserInputType.Touch and not look.touch then
			look.touch = input
		end
	end)
	UserInputService.InputChanged:Connect(function(input)
		if input.KeyCode == Enum.KeyCode.Thumbstick2 then
			local p = input.Position
			look.stick = if p.Magnitude > 0.15 then Vector2.new(p.X, p.Y) else Vector2.zero
			return
		end
		if not holding then
			return
		end
		if input.UserInputType == Enum.UserInputType.MouseMovement and look.mouse then
			look.dYaw -= input.Delta.X * C.Mouse
			look.dPitch -= input.Delta.Y * C.Mouse
		elseif input == look.touch then
			look.dYaw -= input.Delta.X * C.Touch
			look.dPitch -= input.Delta.Y * C.Touch
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton2 then
			look.mouse = false
		elseif input == look.touch then
			look.touch = nil
		elseif input.KeyCode == Enum.KeyCode.Thumbstick2 then
			look.stick = Vector2.zero
		end
	end)
	UserInputService.WindowFocusReleased:Connect(function()
		look.mouse, look.touch, look.stick = false, nil, Vector2.zero
	end)
	RunService:BindToRenderStep("RoadsterSkydiveCamera", Enum.RenderPriority.Camera.Value + 2, function(dt: number)
		local ok, err = pcall(render, dt)
		if not ok then
			-- an error here never keeps the camera: the game's own is on screen from the next frame
			holding, out, last = false, nil, nil
			SkydiveView.camReset(cam)
			local camera = workspace.CurrentCamera
			if camera and player:GetAttribute("ClientMode") ~= "Driving" then
				camera.FieldOfView = footFov
			end
			warn("[SkydiveCamController]", err)
		end
	end)
end

return SkydiveCamController
