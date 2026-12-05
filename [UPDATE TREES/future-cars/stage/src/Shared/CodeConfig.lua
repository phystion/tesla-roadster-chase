--!strict
-- CodeConfig: the public half of reward codes (2026-11-06, the "cops reward timer + community + crew" local copy;
-- user: "add a section in bottom of settings for "Codes" make it say Join Community for Reward Codes!").
-- SETTINGS > CODES (UI/SettingsPanel) reads this; CodeService checks what is typed. The codes themselves and their
-- rewards are NOT here: they live server-side in ServerScriptService.Lib.RewardCodes (anything in ReplicatedStorage
-- is readable by players, so codes here would leak before they are posted).
local CodeConfig = {}

-- "Join Community for Reward Codes!": the Roblox community (group) players join, where codes get posted; the game's
-- own group, North & Co. Games (the FREE REWARD's group too)
CodeConfig.Group = 427251353
CodeConfig.Line = "Join Community for Reward Codes!"
CodeConfig.MaxLength = 20

-- What CodeService looks up: capitals, no spaces; nil when empty or too long.
function CodeConfig.normalize(s: any): string?
	if type(s) ~= "string" then
		return nil
	end
	local t = string.upper((string.gsub(s, "%s+", "")))
	if #t == 0 or #t > CodeConfig.MaxLength or not string.match(t, "^[%w_%-]+$") then
		return nil
	end
	return t
end

return CodeConfig
