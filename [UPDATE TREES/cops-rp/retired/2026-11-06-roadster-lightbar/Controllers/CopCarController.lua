--!strict
--[[
	CopCarController (COPS RP, local copy only, 2026-11-06): a police light bar on every cop player's Roadster (car attribute CopCar, set
	by CopsService), on the visual CarVisualController builds (workspace.Cars.<car>.Visual; a rebuilt visual gets a new one). The lenses
	flash red / blue while any PLAYER CHASE runs (workspace attribute PlayerChases), else they sit dim; their PointLights only within
	LIGHT_RANGE of the camera, and nothing is written for bars past FLASH_RANGE. Shared/CopLightBar builds it.
]]
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CopLightBar = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("CopLightBar"))

local CopCarController = {}

local SCAN = 0.5 -- s between looks for new / gone cop cars
local FLASH_RANGE = 450 -- studs from the camera: bars further away keep their last look
local LIGHT_RANGE = 160 -- ... and the lens lights only this close

local bars: { [Model]: any } = {} -- visual -> bar

local function scan()
	local cars = workspace:FindFirstChild("Cars")
	local seen: { [Model]: boolean } = {}
	for _, car in if cars then cars:GetChildren() else {} do
		if not car:IsA("Model") or car:GetAttribute("Police") == true then
			continue
		end
		local visual = car:FindFirstChild("Visual")
		if not (visual and visual:IsA("Model") and visual.PrimaryPart) then
			continue
		end
		if car:GetAttribute("CopCar") == true then
			seen[visual] = true
			if not bars[visual] then
				local ok, bar = pcall(CopLightBar.attach, visual)
				if ok and bar then
					bars[visual] = bar
				end
			end
		elseif visual:FindFirstChild("CopLightBar") then
			CopLightBar.remove(visual)
		end
	end
	for visual in bars do
		if not seen[visual] or not visual.Parent then
			if visual.Parent then
				CopLightBar.remove(visual)
			end
			bars[visual] = nil
		end
	end
end

function CopCarController.state(): any
	local n = 0
	for _ in bars do
		n += 1
	end
	return { bars = n }
end

function CopCarController:Start()
	task.spawn(function()
		while true do
			local ok, err = pcall(scan)
			if not ok then
				warn("[CopCarController]", err)
			end
			task.wait(SCAN)
		end
	end)
	RunService.RenderStepped:Connect(function()
		local cam = workspace.CurrentCamera
		if not cam then
			return
		end
		local camPos = cam.CFrame.Position
		local active = (tonumber(workspace:GetAttribute("PlayerChases")) or 0) > 0
		local r, b = CopLightBar.flash(os.clock())
		for visual, bar in bars do
			local root = visual.PrimaryPart
			if not root then
				continue
			end
			local d = (root.Position - camPos).Magnitude
			if d > FLASH_RANGE then
				continue
			end
			if active then
				CopLightBar.set(bar, r, b, d <= LIGHT_RANGE)
			else
				CopLightBar.set(bar, false, false, false)
			end
		end
	end)
end

return CopCarController
