local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")

local Modules = ReplicatedStorage:WaitForChild("Modules")
local VehicleStatModule = require(Modules.VehicleStats)
local tuningFolder = Modules:WaitForChild("Tuning")

local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local ModifyRemote = Remotes:WaitForChild("Modify")
local PaintRemote = Remotes:WaitForChild("ApplyPaint")

local UI = script.Parent
local SFX = UI.Parent:FindFirstChild("SFX")
local ButtonsFrame = UI:WaitForChild("ButtonsFrame")
local TunerFrame = UI:WaitForChild("TuningFrame")

local ToggleButton = TunerFrame:WaitForChild("ToggleButton")
local VehicleStats = TunerFrame:WaitForChild("VehicleStats")
local VehiclePaint = TunerFrame:WaitForChild("VehiclePaint")

local DisplayFrame = VehicleStats:WaitForChild("Display")
local NextButton = DisplayFrame:WaitForChild("Next")
local PrevButton = DisplayFrame:WaitForChild("Previous")
local DisplayState = DisplayFrame:WaitForChild("StateText")
local ChangeButton = DisplayFrame:WaitForChild("KitPart")
local DynamicStats = VehicleStats:WaitForChild("StatsDisplay")
local SpeedText = DynamicStats:WaitForChild("SpeedBack"):WaitForChild("StateText")
local HPText = DynamicStats:WaitForChild("HPBack"):WaitForChild("StateText")
local WeightText = DynamicStats:WaitForChild("WeightBack"):WaitForChild("StateText")
local DrivetrainText = DynamicStats:WaitForChild("DrivetrainBack"):WaitForChild("StateText")
local DriveTrainImageBack = DynamicStats:WaitForChild("DrivetrainBack"):WaitForChild("ImageBack")
local FWDisplay = DriveTrainImageBack:WaitForChild("FW")
local RWDisplay = DriveTrainImageBack:WaitForChild("RW")
local TunerButton = ButtonsFrame:WaitForChild("MechanicButton")

local PaintFrame = VehiclePaint:WaitForChild("PaintFrame")
local PaintDisplay = VehiclePaint:WaitForChild("Display")
local PaintApplyButton = PaintDisplay:WaitForChild("Apply")

local rgbBack = PaintFrame:WaitForChild("RGBBack")
local rgbPicker = rgbBack:WaitForChild("Picker")
local verticalBack = PaintFrame:WaitForChild("VerticalBack")
local verticalPicker = verticalBack:WaitForChild("Picker")
local verticalGradient = verticalBack:WaitForChild("UIGradient")

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera
local spawned = workspace:WaitForChild("Spawned")

local Vehicle, Seat, TuningModule = nil, nil, nil
local isTuningActive, isTweening, hasAppliedColor = false, false, true
local currentCameraIndex, timeAccumulator = 1, 0
local currentCFrame, CurrentColor = camera.CFrame, nil
local baseColors = {}

local cameraOrder = {
	"Resting","FrontBumper","FrontFender","Hood","Skirts","RearFender","RoofSpoiler","Spoiler","RearBumper","Exhaust"
}

function saveBaseColors()
	baseColors = {}
	if not Vehicle then return end
	local body = Vehicle:FindFirstChild("Body")
	if not body then return end
	for _, v in pairs(body:GetDescendants()) do
		if v:IsA("BasePart") and (v.Name == "Paint" or v.Name == "WeldIgnorance") then
			baseColors[v] = v.Color
		end
	end
end

function revertToBaseColors()
	for part, color in pairs(baseColors) do
		if part and part:IsDescendantOf(workspace) then
			part.Color = color
		end
	end
end

function tweenToCamera(camName)
	if not (Vehicle and TuningModule) or isTweening then return end
	if not hasAppliedColor then
		revertToBaseColors()
		hasAppliedColor = true
	end
	local body = Vehicle:FindFirstChild("Body")
	local modJoint = body and body:FindFirstChild("ModificationJoint")
	if not modJoint then return end
	local module = require(TuningModule)
	local camOffset = module.CameraOffsets[camName] or module.CameraOffsets.Resting
	isTweening = true
	local targetCFrame = modJoint.CFrame * camOffset
	local tween = TweenService:Create(camera, TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {CFrame = targetCFrame})
	tween:Play()
	tween.Completed:Connect(function()
		currentCFrame = targetCFrame
		isTweening = false
	end)
end

function tweenNumber(label, fromValue, toValue, suffix, duration)
	label.Text = fromValue .. suffix
	local value = Instance.new("NumberValue")
	value.Value = fromValue
	local tween = TweenService:Create(value, TweenInfo.new(duration or 0.8, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {Value = toValue})
	tween:Play()
	value.Changed:Connect(function(v)
		label.Text = string.format("%d%s", math.floor(v), suffix)
	end)
	tween.Completed:Connect(function()
		label.Text = toValue .. suffix
		value:Destroy()
	end)
end

function updateDrivetrainVisual(dt)
	if dt == "FWD" then
		FWDisplay.ImageColor3 = Color3.fromRGB(85, 170, 127)
		RWDisplay.ImageColor3 = Color3.fromRGB(255, 98, 101)
	elseif dt == "RWD" then
		FWDisplay.ImageColor3 = Color3.fromRGB(255, 98, 101)
		RWDisplay.ImageColor3 = Color3.fromRGB(85, 170, 127)
	elseif dt == "AWD" then
		FWDisplay.ImageColor3 = Color3.fromRGB(85, 170, 127)
		RWDisplay.ImageColor3 = Color3.fromRGB(85, 170, 127)
	end
end

function updateStats()
	if not Vehicle then return end
	local carName = Vehicle:GetAttribute("CarRealName")
	local stats = VehicleStatModule[carName]
	if not stats then return end
	tweenNumber(SpeedText, 0, stats.TopSpeed, " KPH")
	tweenNumber(HPText, 0, stats.HP, " HP")
	tweenNumber(WeightText, 0, stats.Weight, " KG")
	DrivetrainText.Text = stats.DriveTrain
	updateDrivetrainVisual(stats.DriveTrain)
end

function updateKitButton()
	if not (Vehicle and TuningModule) then return end
	local camName = cameraOrder[currentCameraIndex] or "Resting"
	if camName == "Resting" then
		ChangeButton.Visible = false
		DynamicStats.Visible = true
		return
	end
	local body = Vehicle:FindFirstChild("Body")
	local modsFolder = body and body:FindFirstChild("Modifications")
	if not modsFolder then
		ChangeButton.Visible = false
		DynamicStats.Visible = true
		return
	end
	local viewFolder = modsFolder:FindFirstChild(DisplayState.Text)
	if not viewFolder then
		ChangeButton.Visible = false
		DynamicStats.Visible = true
		return
	end
	ChangeButton.Visible = true
	DynamicStats.Visible = false
	local firstChild = viewFolder:FindFirstChildWhichIsA("Model")
	ChangeButton.Text = "> " .. (firstChild and firstChild.Name or "Default") .. " <"
end

function applyColorToParts(newColor)
	local body = Vehicle and Vehicle:FindFirstChild("Body")
	if not body then return end
	local modsFolder = body:FindFirstChild("Modifications")
	local paintFolder = body:FindFirstChild("Paint")
	if DisplayState.Text == "VIEWING" then
		if modsFolder then
			for _, v in pairs(modsFolder:GetDescendants()) do
				if v:IsA("BasePart") and (v.Name == "Paint" or v.Name == "WeldIgnorance") then v.Color = newColor end
			end
		end
		if paintFolder then
			for _, v in pairs(paintFolder:GetDescendants()) do
				if v:IsA("BasePart") and (v.Name == "Paint" or v.Name == "WeldIgnorance") then v.Color = newColor end
			end
		end
	else
		if modsFolder then
			local viewFolder = modsFolder:FindFirstChild(DisplayState.Text)
			if viewFolder then
				for _, v in pairs(viewFolder:GetDescendants()) do
					if v:IsA("BasePart") and (v.Name == "Paint" or v.Name == "WeldIgnorance") then v.Color = newColor end
				end
			end
		end
	end
end

RunService.RenderStepped:Connect(function(dt)
	Vehicle = spawned:FindFirstChild(player.Name .. "'s Vehicle")
	if player.Character and player.Character:FindFirstChild("Humanoid") then
		script.Parent.Visible = not player.Character.Humanoid.Sit
		script.Parent.Parent.Controls.Visible = player.Character.Humanoid.Sit
	end
	if Vehicle and not (player.Character and player.Character:FindFirstChild("Humanoid") and player.Character.Humanoid.Sit) then
		Seat = Vehicle:FindFirstChild("DriveSeat")
		local carName = Vehicle:GetAttribute("CarRealName")
		TuningModule = carName and tuningFolder:FindFirstChild(carName) or nil
		TunerButton.Visible = TuningModule ~= nil
	else
		TunerButton.Visible = false
		TuningModule = nil
	end
	if isTuningActive and Vehicle and TuningModule and Seat then
		if Seat:FindFirstChild("ProximityPrompt") then Seat.ProximityPrompt.Enabled = false end
		local body = Vehicle:FindFirstChild("Body")
		local modJoint = body and body:FindFirstChild("ModificationJoint")
		if modJoint then
			local module = require(TuningModule)
			local camName = cameraOrder[currentCameraIndex] or "Resting"
			local camOffset = module.CameraOffsets[camName] or module.CameraOffsets.Resting
			timeAccumulator += dt
			local swayMagnitude, swaySpeed = 0.015, 1
			local swayCFrame = CFrame.Angles(math.sin(timeAccumulator * swaySpeed) * swayMagnitude, math.cos(timeAccumulator * swaySpeed * 0.7) * swayMagnitude, math.sin(timeAccumulator * swaySpeed * 0.9) * swayMagnitude)
			local targetCFrame = modJoint.CFrame * camOffset * swayCFrame
			currentCFrame = currentCFrame:Lerp(targetCFrame, math.clamp(dt * 6, 0, 1))
			camera.CFrame = currentCFrame
			DisplayState.Text = module.CameraStates[camName] or camName
			updateKitButton()
		end
	end
end)

if NextButton then
	NextButton.MouseButton1Click:Connect(function()
		if not TuningModule or isTweening then return end
		currentCameraIndex = currentCameraIndex + 1 > #cameraOrder and 1 or currentCameraIndex + 1
		tweenToCamera(cameraOrder[currentCameraIndex])
	end)
end

if PrevButton then
	PrevButton.MouseButton1Click:Connect(function()
		if not TuningModule or isTweening then return end
		currentCameraIndex = currentCameraIndex - 1 < 1 and #cameraOrder or currentCameraIndex - 1
		tweenToCamera(cameraOrder[currentCameraIndex])
	end)
end

TunerButton.MouseButton1Click:Connect(function()
	if not (Vehicle and TuningModule) or isTweening then return end
	local body = Vehicle:FindFirstChild("Body")
	local modJoint = body and body:FindFirstChild("ModificationJoint")
	if not modJoint then return end
	local module = require(TuningModule)
	currentCameraIndex = 1
	local camName = cameraOrder[currentCameraIndex]
	local targetCFrame = modJoint.CFrame * (module.CameraOffsets[camName] or module.CameraOffsets.Resting)
	if not isTuningActive then
		isTweening = true
		local tween = TweenService:Create(camera, TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {CFrame = targetCFrame})
		tween:Play()
		local fovTween = TweenService:Create(camera, TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {FieldOfView = 55})
		fovTween:Play()
		tween.Completed:Connect(function()
			currentCFrame = targetCFrame
			isTuningActive = true
			isTweening = false
			TunerFrame.Visible = true
			saveBaseColors()
			hasAppliedColor = true
			updateStats()
		end)
	else
		if Seat and Seat:FindFirstChild("ProximityPrompt") then Seat.ProximityPrompt.Enabled = true end
		TunerFrame.Visible = false
		isTuningActive = false
		isTweening = false
		local fovTween = TweenService:Create(camera, TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {FieldOfView = 70})
		fovTween:Play()
	end
end)

ChangeButton.MouseButton1Click:Connect(function()
	if not (Vehicle and TuningModule) then return end
	local body = Vehicle:FindFirstChild("Body")
	local modsFolder = body and body:FindFirstChild("Modifications")
	if not modsFolder then return end
	local viewName = DisplayState.Text
	if viewName == "VIEWING" then return end
	local carName = Vehicle:GetAttribute("CarRealName")
	ModifyRemote:FireServer(carName, viewName)
	if SFX and SFX:FindFirstChild("Success") then
		SFX.Success:Play()
	end
end)

local hue,value,draggingRGB,draggingVertical=0,1,false,false
function hueToColor(h)return Color3.fromHSV(h,1,1)end
function getRelativeX(f,x)local a=f.AbsolutePosition.X;local b=f.AbsoluteSize.X;return math.clamp((x-a)/b,0,1)end
function getRelativeY(f,y)local a=f.AbsolutePosition.Y;local b=f.AbsoluteSize.Y;return math.clamp((y-a)/b,0,1)end
function updateVerticalGradient()local c=hueToColor(hue)verticalGradient.Color=ColorSequence.new({ColorSequenceKeypoint.new(0,c),ColorSequenceKeypoint.new(1,Color3.new(0,0,0))})end
function getFinalColor()local c=hueToColor(hue)return c:Lerp(Color3.new(0,0,0),1-value)end
function updateRGBPickerFromX(x)local n=getRelativeX(rgbBack,x)hue=n;rgbPicker.Position=UDim2.new(n,0,0.5,0)updateVerticalGradient()end
function updateVerticalPickerFromY(y)local n=getRelativeY(verticalBack,y)value=1-n;verticalPicker.Position=UDim2.new(0.5,0,n,0)end

rgbBack.InputBegan:Connect(function(i)
	if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
		draggingRGB = true
		updateRGBPickerFromX(i.Position.X)
		CurrentColor = getFinalColor()
		applyColorToParts(CurrentColor)
		hasAppliedColor = false
	end
end)

verticalBack.InputBegan:Connect(function(i)
	if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
		draggingVertical = true
		updateVerticalPickerFromY(i.Position.Y)
		CurrentColor = getFinalColor()
		applyColorToParts(CurrentColor)
		hasAppliedColor = false
	end
end)

rgbPicker.InputBegan:Connect(function(i) if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then draggingRGB = true end end)
verticalPicker.InputBegan:Connect(function(i) if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then draggingVertical = true end end)

UserInputService.InputChanged:Connect(function(i)
	if i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch then
		if draggingRGB then
			updateRGBPickerFromX(i.Position.X)
			CurrentColor = getFinalColor()
			applyColorToParts(CurrentColor)
			hasAppliedColor = false
		elseif draggingVertical then
			updateVerticalPickerFromY(i.Position.Y)
			CurrentColor = getFinalColor()
			applyColorToParts(CurrentColor)
			hasAppliedColor = false
		end
	end
end)

UserInputService.InputEnded:Connect(function(i)
	if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
		draggingRGB = false
		draggingVertical = false
	end
end)

function setColor(c)
	local h,s,v = c:ToHSV()
	hue = h
	value = v
	rgbPicker.Position = UDim2.new(hue, 0, 0.5, 0)
	verticalPicker.Position = UDim2.new(0.5, 0, 1-value, 0)
	updateVerticalGradient()
	CurrentColor = getFinalColor()
	applyColorToParts(CurrentColor)
	hasAppliedColor = false
end

updateVerticalGradient()
setColor(Color3.fromRGB(150, 150, 150))

PaintApplyButton.MouseButton1Click:Connect(function()
	local viewName = DisplayState.Text
	if not CurrentColor then CurrentColor = getFinalColor() end
	PaintRemote:FireServer(viewName, CurrentColor)
	if SFX and SFX:FindFirstChild("Success") then SFX.Success:Play() end
	saveBaseColors()
	hasAppliedColor = true
end)

ToggleButton.MouseButton1Click:Connect(function()
	local nowPaint = not VehiclePaint.Visible
	VehiclePaint.Visible = nowPaint
	VehicleStats.Visible = not nowPaint
	ToggleButton.TextLabel.Text = nowPaint and "BODY" or "PAINT"
	if nowPaint then
		local body = Vehicle and Vehicle:FindFirstChild("Body")
		if body then
			saveBaseColors()
			local paintPart = body:FindFirstChildWhichIsA("BasePart", true)
			if paintPart then
				setColor(paintPart.Color)
			end
		end
	else
		if not hasAppliedColor then
			revertToBaseColors()
			hasAppliedColor = true
		end
		saveBaseColors()
	end
end)
