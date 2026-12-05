--!nocheck
-- tools/v5_s_config.luau (V5 2026-11-28, builder S; Lune 0.10.5): loads a Shared/Config.lua (staged or pre) on a fake
-- script whose only require is DriveConfig (the project's own src copy, run on its own fake script). V5's SkydiveService
-- requires Config (the Glider rows); the carried sims and tools/v5_s_sim.luau hand it this.
--   local loadConfig = require("./v5_s_config"); local Config = loadConfig(H, H.ST .. "Shared/Config.lua")
return function(H: any, path: string): any
	local driveTok = { __name = "DriveConfig" }
	local driveScript = { Name = "DriveConfig", Parent = { WaitForChild = function(_, n) return { __name = n } end, FindFirstChild = function(_, n) return { __name = n } end } }
	local drive = nil
	local okD = pcall(function()
		local env = H.env({ script = driveScript, Enum = setmetatable({}, { __index = function() return setmetatable({}, { __index = function(_, k) return k end }) end }) })
		env.require = function() return {} end
		drive = H.run(H.SRC .. "Shared/DriveConfig.lua", env)
	end)
	if not okD or type(drive) ~= "table" or not (drive.AChassis and drive.AChassis.Boost) then
		drive = { AChassis = { Boost = { TopSpeedBonus = 0.25 } } } -- (a stand-in: only Config.stats reads it)
	end
	local scriptObj = { Name = "Config", Parent = { WaitForChild = function(_, n) return if n == "DriveConfig" then driveTok else { __name = n } end } }
	local env = H.env({ script = scriptObj })
	env.require = function(tok)
		assert(tok == driveTok, "Config requires only DriveConfig")
		return drive
	end
	return H.run(path, env)
end
