-- CODES: the Discord icon (Roblox's own, the one an experience page's social links show: nothing uploaded) and the
-- answers' words
local DISCORD_ICON = "rbxasset://textures/ui/LuaApp/ExternalSite/discord@3x.png"
local CODE_WHY = { invalid = "INVALID CODE", used = "ALREADY USED", expired = "EXPIRED", try = "TRY AGAIN" }
local GREEN = Color3.fromRGB(110, 230, 140)
-- May this player see a reference to Discord? Roblox allows it only where PolicyService lists "Discord" in the player's
-- AllowedExternalLinkReferences. Asked once; until it answers, or if asking fails, the icon stays hidden.
-- (SettingsPanel.debugDiscord = true / false overrides it: Studio checks.)
local discord = { known = false, ok = false }
task.spawn(function()
	local ok, info = pcall(function()
		return game:GetService("PolicyService"):GetPolicyInfoForPlayerAsync(game:GetService("Players").LocalPlayer)
	end)
	if ok and type(info) == "table" and type(info.AllowedExternalLinkReferences) == "table" then
		discord.ok = table.find(info.AllowedExternalLinkReferences, "Discord") ~= nil
	end
	discord.known = true
end)

