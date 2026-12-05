-- a2_ui_check's stand-in for Controllers/SkydiveController: the HUD reads state(); the check sets it
local M = {}
M.current = nil
function M.state()
	return M.current
end
function M.switch() end
function M.buy() end
return M
