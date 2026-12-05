-- round 2: runs improve\systems\tools\kit_systems_check.lua in cars2 in the background; poll _G.R2_CHECK (nil = running).
assert(game.PlaceId == 0 and game.Name == "cars2.rbxl", "wrong place: " .. game.Name)
local HS = game:GetService("HttpService")
_G.R2_CHECK = nil
local src = HS:GetAsync("http://127.0.0.1:58761/%5BUPDATE%20TREES/future-cars/improve/systems/tools/kit_systems_check.lua?t=" .. os.clock(), true)
local fn, err = loadstring(src, "=kit_systems_check")
if not fn then
	_G.R2_CHECK = "COMPILE ERROR " .. tostring(err)
	return _G.R2_CHECK
end
task.spawn(function()
	local ok, res = pcall(fn)
	_G.R2_CHECK = if ok then res else "ERROR " .. tostring(res)
end)
return "started"
