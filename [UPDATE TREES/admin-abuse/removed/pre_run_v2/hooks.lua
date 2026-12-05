-- Admin Abuse: the one-line hooks in existing scripts, applied with a plain find-and-replace that refuses anything unexpected.
-- PORT.md lists the same lines. Safe to run twice (a hook already in is left alone).
local SES = game:GetService("ScriptEditorService")
local CHS = game:GetService("ChangeHistoryService")

local HOOKS = {
	{
		path = { "ReplicatedStorage", "Shared", "NetDefs" },
		find = "\t\tClaimDaily = { rate = 1, args = {} },\n",
		put = "\t\tClaimDaily = { rate = 1, args = {} },\n\t\tAdminAbuse = { rate = 8, args = { \"string\" } }, -- the admin panel's commands (AdminAbuseService: admins only, the rest logged)\n\t\tAdminCine = { rate = 3, args = { \"string\", \"string\" } }, -- my client about its own Admin Abuse film: \"freeze\" | \"skip\" | \"done\", film id\n",
		mark = "AdminCine = {",
	},
	{
		path = { "ReplicatedStorage", "Shared", "NetDefs" },
		find = "\t\t\"PedHitFx\", -- { victim, car?, traffic?, pos, speed } someone on foot was hit: thud there; the car's driver reacts\n",
		put = "\t\t\"PedHitFx\", -- { victim, car?, traffic?, pos, speed } someone on foot was hit: thud there; the car's driver reacts\n\t\t\"AdminAbuse\", -- (\"message\" | \"rsvp\", data): Admin Abuse one-shots (AdminAbuseController)\n",
		mark = "\"AdminAbuse\", --",
	},
	{
		path = { "StarterPlayer", "StarterPlayerScripts", "Controllers", "MenuController" },
		find = "\t\tif inIntro then\n\t\t\treturn -- the premiere cinematic owns the camera and ClientMode \"Intro\"\n",
		put = "\t\tif inIntro or player:GetAttribute(\"AdminCine\") then\n\t\t\treturn -- the premiere cinematic (or Admin Abuse's) owns the camera and ClientMode\n",
		mark = "GetAttribute(\"AdminCine\")",
	},
	{
		path = { "ServerScriptService", "Services", "ChaseService" },
		find = "\treturn if type(m) == \"number\" and m == m and m >= 1 and m <= 10 then m else 1\n",
		put = "\treturn (if type(m) == \"number\" and m == m and m >= 1 and m <= 10 then m else 1) * AdminAbuseState.cashMulti() -- (x the Admin Abuse $ multiplier)\n",
		mark = "AdminAbuseState.cashMulti",
	},
	{
		path = { "ServerScriptService", "Services", "ChaseService" },
		find = "local SafeZone = require(Shared:WaitForChild(\"SafeZone\"))\n",
		put = "local SafeZone = require(Shared:WaitForChild(\"SafeZone\"))\nlocal AdminAbuseState = require(Shared:WaitForChild(\"AdminAbuse\"):WaitForChild(\"State\"))\n",
		mark = "local AdminAbuseState",
	},
	-- RUN FOR REWARDS (Lib/AdminRun): the run's cops by its stage and the car, at a chase's start and as the stage moves on
	{
		path = { "ServerScriptService", "Services", "ChaseService" },
		find = "\tst.d = CC.weakened(st.d, share)\n\tst.hardAt = nil\n",
		put = "\tst.d = CC.weakened(st.d, share)\n\tif ChaseService.override then -- (Admin Abuse's run: its cops by its stage and the car, Lib/AdminRun)\n\t\tlocal od, oname = ChaseService.override(player)\n\t\tif od then\n\t\t\tst.d = od\n\t\t\tst.name = oname or st.name\n\t\tend\n\tend\n\tst.hardAt = nil\n",
		mark = "Admin Abuse's run: its cops",
	},
	{
		path = { "ServerScriptService", "Services", "ChaseService" },
		find = "\t\tlocal level = CC.level(d, seconds - (st.levelBase or 0))\n",
		put = "\t\tif ChaseService.override then -- (Admin Abuse's run: the stage moves on as the run does, Lib/AdminRun)\n\t\t\tlocal od, oname = ChaseService.override(player)\n\t\t\tif od and od ~= st.d then\n\t\t\t\tst.d, d = od, od\n\t\t\t\tst.name = oname or st.name\n\t\t\tend\n\t\tend\n\t\tlocal level = CC.level(d, seconds - (st.levelBase or 0))\n",
		mark = "the stage moves on as the run does",
	},
	-- the run hides the HUD but what you drive with (AdminAbuseController sets the attribute on this client)
	{
		path = { "StarterPlayer", "StarterPlayerScripts", "UI", "Hud" },
		find = "\t\t\tui:_put(g, \"Visible\", not hidden)\n",
		put = "\t\t\tui:_put(g, \"Visible\", not hidden and not (player and player:GetAttribute(\"AdminRunHud\") == true)) -- (Admin Abuse's run: nothing but driving)\n",
		mark = "AdminRunHud",
	},
	-- the run's prize: the exclusive paint, its rarity, and how the garage shows it (locked, the event's name)
	{
		path = { "ReplicatedStorage", "Shared", "Config" },
		find = "\t\t{ id = \"Career\", name = \"Career Yellow\", color = { 255, 200, 20 }, accent = { 255, 210, 60 }, rarity = \"Career\", career = true },\n",
		put = "\t\t{ id = \"Career\", name = \"Career Yellow\", color = { 255, 200, 20 }, accent = { 255, 210, 60 }, rarity = \"Career\", career = true },\n\t\t-- Admin Blaze (2026-11-05, Admin Abuse's run: \"30 minutes the player gets an exclusive car paint\"): no price, no crate, no pass; only the\n\t\t-- run's last mark gives it (Lib/AdminRun). `event` = the garage's words for how you get it, its card locked.\n\t\t{ id = \"Blaze\", name = \"Admin Blaze\", color = { 255, 112, 20 }, accent = { 255, 214, 60 }, rarity = \"Event\", event = \"Admin Abuse event\" },\n",
		mark = "id = \"Blaze\"",
	},
	{
		path = { "ReplicatedStorage", "Shared", "ProgressConfig" },
		find = "\tCareer = { color = { 255, 196, 40 }, refund = 20000, gradient = { { 255, 226, 96 }, { 255, 170, 20 }, { 255, 238, 140 } } },\n",
		put = "\tCareer = { color = { 255, 196, 40 }, refund = 20000, gradient = { { 255, 226, 96 }, { 255, 170, 20 }, { 255, 238, 140 } } },\n\t-- Event (2026-11-05): Admin Abuse's run prize (Admin Blaze), never in a crate or for sale; flows orange and yellow like the run's bar.\n\tEvent = { color = { 255, 140, 30 }, refund = 20000, gradient = { { 255, 112, 20 }, { 255, 214, 60 }, { 255, 150, 40 } } },\n",
		mark = "\tEvent = {",
	},
	{
		path = { "StarterPlayer", "StarterPlayerScripts", "UI", "Garage" },
		find = "\telseif item.career then\n\t\t-- the career's last prize (Career Yellow): not for sale, not in a crate\n",
		put = "\telseif item.career or item.event then\n\t\t-- the career's last prize (Career Yellow), an event's (Admin Blaze): not for sale, not in a crate\n",
		mark = "item.career or item.event",
	},
	{
		path = { "StarterPlayer", "StarterPlayerScripts", "UI", "Garage" },
		find = "\t\telseif item.career then \"Finish the career\"\n",
		put = "\t\telseif item.event then item.event\n\t\telseif item.career then \"Finish the career\"\n",
		mark = "elseif item.event then item.event",
	},
	{
		path = { "StarterPlayer", "StarterPlayerScripts", "UI", "Garage" },
		find = "\tif item.career then\n\t\t-- unlocked only by the career's last quest",
		put = "\tif item.event then\n\t\t-- an event's prize (Admin Blaze): only that event gives it\n\t\tself.action = self:actionButton(card, y, {\n\t\t\tname = \"Action\", kind = \"secondary\", text = \"EVENT\", textColor = MP.white,\n\t\t\tdrawIcon = function(parent, size, color)\n\t\t\t\treturn ShopIcons.draw(\"lock\", parent, math.floor(size * 0.9), MP.white)\n\t\t\tend,\n\t\t\tonActivate = function() end,\n\t\t})\n\t\treturn\n\tend\n\tif item.career then\n\t\t-- unlocked only by the career's last quest",
		mark = "an event's prize (Admin Blaze): only that event",
	},
}

return function()
	CHS:SetWaypoint("Before Admin Abuse hooks")
	local out = {}
	for _, h in HOOKS do
		local cur = game:GetService(h.path[1])
		for i = 2, #h.path do
			cur = cur and cur:FindFirstChild(h.path[i])
		end
		local name = table.concat(h.path, ".")
		if not cur then
			table.insert(out, "MISSING " .. name)
		else
			SES:UpdateSourceAsync(cur, function(old)
				if string.find(old, h.mark, 1, true) then
					table.insert(out, "already " .. name .. " " .. h.mark)
					return old
				end
				local a, b = string.find(old, h.find, 1, true)
				if not a then
					table.insert(out, "NOT FOUND " .. name .. ": " .. string.sub(h.find, 1, 50))
					return old
				end
				table.insert(out, "hooked " .. name)
				return string.sub(old, 1, a - 1) .. h.put .. string.sub(old, b + 1)
			end)
		end
	end
	CHS:SetWaypoint("Admin Abuse hooks")
	return table.concat(out, "\n")
end
