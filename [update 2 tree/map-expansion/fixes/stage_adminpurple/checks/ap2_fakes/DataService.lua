-- ap2_check's stand-in for Services/DataService (GarageService's view of it): the check sets M.profiles[player]
local M = { profiles = {}, pushed = 0 }
function M:get(player)
	return M.profiles[player]
end
function M:push()
	M.pushed += 1
end
function M:spendCash(player, n)
	local p = M.profiles[player]
	if p and p.cash >= n then
		p.cash -= n
		return true
	end
	return false
end
return M
