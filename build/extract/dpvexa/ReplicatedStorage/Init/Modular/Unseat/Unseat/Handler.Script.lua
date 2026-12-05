local UnseatRemote = script.Parent

UnseatRemote.OnServerEvent:Connect(function(plr, seat)
	if seat and seat.Occupant then
		local humanoid = seat.Occupant
		if humanoid.Parent == plr.Character then
			humanoid.Sit = false
		end
	end
end)
