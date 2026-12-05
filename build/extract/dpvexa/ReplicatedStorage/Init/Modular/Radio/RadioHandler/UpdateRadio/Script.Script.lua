script.Parent.OnServerEvent:Connect(function(player, radioSound, volume, radioID, isPlaying, action)
	if not radioSound or not radioSound:IsA("Sound") then return end

	if volume then
		radioSound.Volume = volume
	end

	if radioID then
		local newSoundId = "rbxassetid://" .. radioID
		if radioSound.SoundId ~= newSoundId then
			radioSound.SoundId = newSoundId
		end
	end

	if action == "Play" then
		radioSound:Play()
	elseif action == "Pause" then
		radioSound:Pause()
	elseif action == "Resume" then
		radioSound:Resume()
	end
end)
