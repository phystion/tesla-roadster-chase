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
