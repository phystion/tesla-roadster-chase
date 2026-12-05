local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local RunService = game:GetService("RunService")

local LocalPlayer = Players.LocalPlayer
local PlayerGui = LocalPlayer:WaitForChild("PlayerGui")
local Character = LocalPlayer.Character or LocalPlayer.CharacterAdded:Wait()
local Root = Character:WaitForChild("HumanoidRootPart")

local ui = PlayerGui:WaitForChild("UI")
local promptDisplay = ui:WaitForChild("PromptDisplay")

local playerAttachment = Instance.new("Attachment")
playerAttachment.Name = "PlayerAttach"
playerAttachment.Parent = Root

local activePrompt
local activeBeam
local promptAttachment
local currentAlpha = 0

local function setPromptTransparency(alpha)
	if promptDisplay and promptDisplay.TextTransparency ~= (1 - alpha) then
		promptDisplay.TextTransparency = 1 - alpha
	end
end

local function updatePromptText(prompt)
	if not prompt then return end
	local keyText = "[ " .. (prompt.KeyboardKeyCode.Name or "?") .. " ]"
	promptDisplay.Text = keyText .. " " .. prompt.ActionText
end

ProximityPromptService.PromptShown:Connect(function(prompt)
	if not prompt.Parent then return end
	if prompt.Style == Enum.ProximityPromptStyle.Default then return end
	local part = prompt.Parent
	promptAttachment = Instance.new("Attachment")
	promptAttachment.Name = "PromptAttach"
	promptAttachment.Parent = part
	local beam = Instance.new("Beam")
	beam.FaceCamera = true
	beam.Attachment0 = playerAttachment
	beam.Attachment1 = promptAttachment
	beam.Color = ColorSequence.new(Color3.fromRGB(255, 255, 255))
	beam.Width0 = 0.12
	beam.Width1 = 0.12
	beam.Transparency = NumberSequence.new(1)
	beam.LightEmission = 1
	beam.Enabled = true
	beam.Parent = part
	activePrompt = prompt
	activeBeam = beam
	updatePromptText(prompt)
	setPromptTransparency(0)
	promptDisplay.Visible = true
end)

ProximityPromptService.PromptHidden:Connect(function(prompt)
	if activePrompt == prompt then
		if activeBeam then
			activeBeam.Enabled = false
			activeBeam:Destroy()
			activeBeam = nil
		end
		if promptAttachment then
			promptAttachment:Destroy()
			promptAttachment = nil
		end
		activePrompt = nil
		promptDisplay.Visible = false
	end
end)

RunService.RenderStepped:Connect(function(dt)
	if activeBeam and activePrompt and activePrompt.Parent then
		local distance = (Root.Position - activePrompt.Parent.Position).Magnitude
		local maxDistance = activePrompt.MaxActivationDistance
		local alpha
		if distance <= 5 then
			alpha = 1
		else
			alpha = math.clamp(1 - ((distance - 5) / (maxDistance - 5)), 0, 1)
		end
		currentAlpha = currentAlpha + (alpha - currentAlpha) * math.min(dt * 8, 1)
		activeBeam.Transparency = NumberSequence.new(1 - currentAlpha)
		setPromptTransparency(currentAlpha)
	else
		if currentAlpha > 0 then
			currentAlpha = currentAlpha + (0 - currentAlpha) * 0.2
			setPromptTransparency(currentAlpha)
		end
	end
end)
