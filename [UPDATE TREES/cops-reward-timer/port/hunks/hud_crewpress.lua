	local function crewPress()
		-- the CREW panel (UI/CrewPanel: JOIN / CREATE, or your crew, and LEADERBOARD); a second press closes it (crews,
		-- ported 2026-11-06 from the cops reward timer local copy)
		local ph = self:panels()
		if ph and ph.open then
			ph.open("Crew")
		end
	end
