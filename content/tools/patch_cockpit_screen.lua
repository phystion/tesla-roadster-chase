-- patch_cockpit_screen.lua: CONTENT PLACE ONLY (run through execute_luau on Content_place.rbxl's
-- instance, edit mode; never the main game's Studio, never src\). Lets the centre screen and the live
-- rear-view mirror run from the PASSENGER seat while a content replay plays (user: "why is the screen
-- like this and not screen seen from the driver sees", then "Make it live"): the game's
-- CockpitScreenController runs them only while ClientMode is "Driving"; this adds "or the LocalPlayer
-- attribute ContentLiveScreen is true" (Takes sets it during PLAY). Idempotent: run it again after the
-- content place's game scripts are refreshed from src\.
local SES = game:GetService("ScriptEditorService")
local CHS = game:GetService("ChangeHistoryService")
assert(not game:GetService("RunService"):IsRunning(), "edit mode only")
local s = game:GetService("StarterPlayer").StarterPlayerScripts.Controllers.CockpitScreenController
local OLD = 'local driving = car ~= nil and player:GetAttribute("ClientMode") == "Driving"\n'
local NEW = 'local driving = car ~= nil and (player:GetAttribute("ClientMode") == "Driving" or player:GetAttribute("ContentLiveScreen") == true) -- CONTENT PLACE ONLY (content\\tools\\patch_cockpit_screen.lua): live from the passenger seat during a replay\n'
local src = s.Source
if string.find(src, "ContentLiveScreen", 1, true) then
	return "already patched"
end
local a, b = string.find(src, OLD, 1, true)
assert(a, "the line to patch was not found (CockpitScreenController changed?)")
local out = string.sub(src, 1, a - 1) .. NEW .. string.sub(src, b + 1)
assert(loadstring(out, "=CockpitScreenController"))
CHS:SetWaypoint("Before content screen patch")
SES:UpdateSourceAsync(s, function()
	return out
end)
CHS:SetWaypoint("Content screen patch")
for _, d in SES:GetScriptDocuments() do
	local ok, sc = pcall(function()
		return d:GetScript()
	end)
	if ok and sc == s then
		pcall(function()
			d:CloseAsync()
		end)
	end
end
return ("patched (%d -> %d bytes)"):format(#src, #out)
