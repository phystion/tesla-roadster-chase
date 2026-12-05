local TweenService = game:GetService("TweenService")

local MainUI = script.Parent.Parent
local UI = script.Parent
local Buttons = UI.ButtonsFrame

local defaultSize = UDim2.new(0, 100, 0, 100)
local hoverSize = UDim2.new(0, 125, 0, 125)
local clickSize = UDim2.new(0, 90, 0, 90)
local tweenInfo = TweenInfo.new(0.15, Enum.EasingStyle.Sine, Enum.EasingDirection.Out)

local frames = {
	SettingsButton = UI.SettingsFrame,
	VehicleButton = UI.VehiclesFrame
}

function hideAll()
	for _, frame in pairs(frames) do
		frame.Visible = false
	end
end

for name, frame in pairs(frames) do
	local button = Buttons:FindFirstChild(name)
	if not button then continue end

	button.MouseEnter:Connect(function()
		TweenService:Create(button, tweenInfo, {Size = hoverSize}):Play()
	end)

	button.MouseLeave:Connect(function()
		TweenService:Create(button, tweenInfo, {Size = defaultSize}):Play()
	end)

	button.MouseButton1Down:Connect(function()
		local downTween = TweenService:Create(button, tweenInfo, {Size = clickSize})
		downTween:Play()
		downTween.Completed:Wait()
		TweenService:Create(button, tweenInfo, {Size = hoverSize}):Play()
	end)

	button.MouseButton1Click:Connect(function()
		if frame.Visible then
			hideAll()
			return
		end
		hideAll()
		frame.Visible = true
	end)
end

MainUI:GetPropertyChangedSignal("Enabled"):Connect(function()
	if MainUI.Enabled then
		task.spawn(function()
			for i = 1, 5 do
				for _, button in pairs(Buttons:GetChildren()) do
					if button:IsA("TextButton") or button:IsA("ImageButton") then
						local flashToRed = TweenService:Create(button, TweenInfo.new(0.15, Enum.EasingStyle.Sine, Enum.EasingDirection.Out), {BackgroundColor3 = Color3.fromRGB(255, 98, 101)})
						local flashToBlack = TweenService:Create(button, TweenInfo.new(0.15, Enum.EasingStyle.Sine, Enum.EasingDirection.Out), {BackgroundColor3 = Color3.fromRGB(0, 0, 0)})
						flashToRed:Play()
						flashToRed.Completed:Wait()
						flashToBlack:Play()
					end
				end
				task.wait(0.3)
			end
		end)
	end
end)
