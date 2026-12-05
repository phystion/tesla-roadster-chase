local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Modules = ReplicatedStorage:WaitForChild("Modules")
local RadioIDsModule = require(Modules.RadioIDs)

local player = game.Players.LocalPlayer
local car = script.Parent.Parent.Car.Value
local radioPart = car.Body.Radio
local radioSound = radioPart.RadioSound

local radioFrame = script.Parent
local radioFrameMain = script.Parent.RadioFrame
local holderFrame = radioFrameMain.ScrollingFrame
local playingDisplayLabel = radioFrameMain.PlayingDisplay
local soundButtonTemplate = script.SoundTemplate
local radioDisplayToggle = script.Parent.RadioToggleDisplay
local volumeButton = radioFrameMain.VolumeButton

local radioRemote = script.UpdateRadio

if player.Name == "EP1C_Studios" then
	script.Parent.Visible = true
else
	script.Parent:Destroy()
end

local config = {
	ClosedPosition = UDim2.new(-0.07, 0, 0.5, 0),
	OpenPosition = UDim2.new(0.0675, 0, 0.5, 0),
	Colors = {
		Idle = Color3.fromRGB(50, 50, 50),
		Playing = Color3.fromRGB(85, 170, 127),
		Paused = Color3.fromRGB(255, 98, 101)
	}
}

local isOpen = false
local currentSongButton = nil
local isPaused = false
local currentIndex = nil
local songButtons = {}
local volumeLevel = 0.25
volumeButton.Text = "VOLUME | "..volumeLevel

radioDisplayToggle.MouseButton1Click:Connect(function()
	isOpen = not isOpen
	local goal = isOpen and config.OpenPosition or config.ClosedPosition
	radioFrame:TweenPosition(goal, Enum.EasingDirection.Out, Enum.EasingStyle.Quad, 0.3, true)
end)

function playSong(songData, button, index)
	if currentSongButton then
		currentSongButton.BackgroundColor3 = config.Colors.Idle
	end

	radioRemote:FireServer(radioSound, volumeLevel, songData.SoundID, true, "Play")

	isPaused = false
	currentSongButton = button
	currentIndex = index
	button.BackgroundColor3 = config.Colors.Playing
	playingDisplayLabel.Text = "PLAYING | "..songData.SongName
end

function togglePause(button)
	if not currentSongButton then return end

	if isPaused then
		radioRemote:FireServer(radioSound, volumeLevel, nil, true, "Resume")
		button.BackgroundColor3 = config.Colors.Playing
		isPaused = false
	else
		radioRemote:FireServer(radioSound, volumeLevel, nil, false, "Pause")
		button.BackgroundColor3 = config.Colors.Paused
		isPaused = true
	end
end

volumeButton.MouseButton1Click:Connect(function()
	volumeLevel = volumeLevel + 0.25
	if volumeLevel > 3 then
		volumeLevel = 0.25
	end
	radioRemote:FireServer(radioSound, volumeLevel, nil, not isPaused, isPaused and "Pause" or "Resume")
	volumeButton.Text = "VOLUME | "..volumeLevel
end)

for i, songData in ipairs(RadioIDsModule) do
	local button = soundButtonTemplate:Clone()
	button.Parent = holderFrame
	button.Visible = true
	button.Text = songData.SongName
	button.BackgroundColor3 = config.Colors.Idle
	songButtons[i] = button

	button.MouseButton1Click:Connect(function()
		if currentSongButton == button then
			togglePause(button)
		else
			playSong(songData, button, i)
		end
	end)
end

radioSound.Ended:Connect(function()
	if currentSongButton then
		currentSongButton.BackgroundColor3 = config.Colors.Idle
	end
	isPaused = false
end)
