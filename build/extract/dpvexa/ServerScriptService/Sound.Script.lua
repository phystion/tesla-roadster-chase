for i,v in pairs(game:GetDescendants()) do
	if v:IsA("Sound") and v.Name ~= "RadioSound" then
		v.SoundGroup = game.SoundService.MasterSound
	end
end

game.Workspace.Spawned.ChildAdded:Connect(function()
	task.wait(3)
	for i,v in pairs(workspace.Spawned:GetDescendants()) do
		if v:IsA("Sound") and v.Name ~= "RadioSound" then
			v.SoundGroup = game.SoundService.MasterSound
		end
	end
end)