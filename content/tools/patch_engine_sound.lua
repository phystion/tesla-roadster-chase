-- patch_engine_sound.lua: CONTENT PLACE ONLY (run through execute_luau on Content_place.rbxl's
-- instance, edit mode; never the main game's Studio, never src\). Lets your car make its own sounds
-- (engine, BOOST / FLY jets) while a content replay plays with you in the passenger seat (user: "on
-- replay make sure the sounds are correct too with actual game"): the game's EngineSoundController plays
-- your own car only while ClientMode is "Driving"; this adds "or the LocalPlayer attribute ContentReplay
-- is true" (Takes sets it during PLAY). Idempotent: run it again after the content place's game scripts
-- are refreshed from src\.
local SES = game:GetService("ScriptEditorService")
local CHS = game:GetService("ChangeHistoryService")
assert(not game:GetService("RunService"):IsRunning(), "edit mode only")
local s = game:GetService("StarterPlayer").StarterPlayerScripts.Controllers.EngineSoundController
local OLD = 'local driving = player:GetAttribute("ClientMode") == "Driving"\n'
local NEW = 'local driving = player:GetAttribute("ClientMode") == "Driving" or player:GetAttribute("ContentReplay") == true -- CONTENT PLACE ONLY (content\\tools\\patch_engine_sound.lua): your car\'s own sounds during a replay\n'
local src = s.Source
if string.find(src, "ContentReplay", 1, true) then
	return "already patched"
end
local a, b = string.find(src, OLD, 1, true)
assert(a, "the line to patch was not found (EngineSoundController changed?)")
assert(not string.find(src, OLD, b + 1, true), "the line to patch is there twice (EngineSoundController changed?)")
local out = string.sub(src, 1, a - 1) .. NEW .. string.sub(src, b + 1)
assert(loadstring(out, "=EngineSoundController"))
CHS:SetWaypoint("Before content engine sound patch")
SES:UpdateSourceAsync(s, function()
	return out
end)
CHS:SetWaypoint("Content engine sound patch")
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
