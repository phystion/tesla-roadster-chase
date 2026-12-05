--!strict
-- Notices (server, 2026-11-07): tell a player why what they pressed did nothing (user: "Notifications for whenever you can't
-- access stuff ... let them know instead of just making the button do nothing"). The words are Shared/NoticeConfig's, the
-- client's UI/Notice shows them.
--   Notices.tell(player, key, n?)   fires the Notice remote (key, n): a NoticeConfig.Reasons key, n the number its words
--                                   carry (seconds, cash). The same key to the same player at most every
--                                   NoticeConfig.ServerGap s. Never errors (an unknown key, a player gone, no remote).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Net"))
local NoticeConfig = require(Shared:WaitForChild("NoticeConfig"))

local Notices = {}

local last: { [Player]: { [string]: number } } = {}
Notices.sent = {} :: { string } -- (checks: the last few sent, "Name key n")

function Notices.tell(player: any, key: any, n: any)
	if typeof(player) ~= "Instance" or not player:IsA("Player") or not player.Parent then
		return
	end
	if type(key) ~= "string" or NoticeConfig.Reasons[key] == nil then
		return
	end
	local now = os.clock()
	local mine = last[player]
	if not mine then
		mine = {}
		last[player] = mine
	end
	if now - (mine[key] or -math.huge) < NoticeConfig.ServerGap then
		return
	end
	mine[key] = now
	local num = if type(n) == "number" and n == n then n else nil
	table.insert(Notices.sent, player.Name .. " " .. key .. (if num then " " .. tostring(num) else ""))
	if #Notices.sent > 20 then
		table.remove(Notices.sent, 1)
	end
	pcall(Net.fire, player, "Notice", key, num)
end

Players.PlayerRemoving:Connect(function(p)
	last[p] = nil
end)

return Notices
