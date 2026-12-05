-- The final quest-icon contact sheet's cards (MAP): every quest / mission icon in the colours it really shows in
-- (people in a person's colour, goals in cyan, the waypoint in yellow, mission icons in their giver's colour on the
-- offer card and cyan in the tracker). Draws page `page` (10 cards in two columns on a wide edit view, else 5) with
-- tools/quest_icons_preview.lua. Through
-- execute_luau:
--   local HS = game:GetService("HttpService")
--   return loadstring(HS:GetAsync("http://127.0.0.1:58761/%5BUPDATE%20TREES/heist/tools/quest_icons_sheet.lua", true))()(1)
local HS = game:GetService("HttpService")
local P = loadstring(HS:GetAsync("http://127.0.0.1:58761/%5BUPDATE%20TREES/heist/tools/quest_icons_preview.lua", true))()
local rgb = Color3.fromRGB
local CYAN = rgb(95, 227, 255)
local LIST = {
	{ "talk", "talk: someone to talk to", rgb(86, 170, 220) },
	{ "talkOffer", "talkOffer: has a mission for you", rgb(255, 150, 60) },
	{ "talkDone", "talkDone: all done", rgb(200, 90, 255) },
	{ "boss", "boss: The Boss (to talk to)", rgb(255, 205, 60) },
	{ "token", "token: collect the gems", CYAN },
	{ "ring", "ring: fly through the rings", CYAN },
	{ "zone", "zone: reach the place", CYAN },
	{ "sky", "sky: a sky course", CYAN },
	{ "target", "target: the person to go to", CYAN },
	{ "pin", "pin: your own map pin", rgb(255, 214, 70) },
	{ "clock", "clock (kept)", CYAN },
	{ "check", "check (kept)", CYAN },
	{ "m_firstflight", "First Flight (Rosa)", rgb(255, 150, 60) },
	{ "m_tipoff", "Tip-off (Sal)", rgb(120, 200, 110) },
	{ "m_roadblock", "Roadblocks (Theo)", rgb(196, 140, 96) },
	{ "m_harbour", "Harbour Hops (Marv)", rgb(86, 170, 220) },
	{ "m_engineer", "The Engineer (Vix)", rgb(255, 80, 60) },
	{ "m_cloudring", "Cloud Rings (Nova)", rgb(95, 227, 255) },
	{ "m_skyline", "Skyline (Juno)", rgb(255, 110, 160) },
	{ "m_gala", "The Gala (Skye)", rgb(140, 220, 255) },
	{ "m_crusher", "Crusher (Big Ray)", rgb(255, 196, 40) },
	{ "m_lookout", "Lookout (Hank)", rgb(110, 160, 80) },
	{ "m_key", "Spare Key (Dex)", rgb(200, 90, 255) },
	{ "m_testdrive", "Test Drive (Margo)", rgb(240, 120, 190) },
	{ "m_boss", "The Boss (Margo)", rgb(240, 120, 190) },
	{ "m_getaway", "Getaway (The Boss)", rgb(255, 205, 60) },
}
return function(page: number): string
	local names, labels, colors = {}, {}, {}
	for i, e in LIST do
		names[i], labels[i] = e[1], e[2]
		colors[e[1]] = e[3]
	end
	-- two columns of five when the edit view is wide enough (>= 600 px), else one column of five
	local wide = workspace.CurrentCamera.ViewportSize.X >= 600
	local per = if wide then 10 else 5
	return P("cards", { names = names, labels = labels, colors = colors, first = (page - 1) * per + 1, per = per, cols = if wide then 2 else 1 })
end
