--!strict
-- AdminAbuse/State: what is running now, as attributes on one folder in ReplicatedStorage (AdminAbuseService owns them; they
-- reach every client and every late joiner by themselves). The one place the "$ multi" is worked out: ChaseService's
-- passMulti and the HUD timer read the same function.
--   CashMulti (number), CashFrom, CashUntil (server time): the $ multiplier
--   CountdownUntil (server time), 0 = none
--   CineId (string), "" = none; CineStart (server time this server began it); CineBy (user id of whoever pressed PLAY, 0 = none)

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local State = {}

State.FolderName = "AdminAbuseState"

local folder: Instance? = nil

function State.folder(): Instance?
	if folder and folder.Parent then
		return folder
	end
	folder = ReplicatedStorage:FindFirstChild(State.FolderName)
	return folder
end

function State.get(name: string): any
	local f = State.folder()
	return if f then f:GetAttribute(name) else nil
end

-- x the cash earned in play right now (1 = none). Called for every payout, so it only reads three attributes.
function State.cashMulti(): number
	local f = State.folder()
	if not f then
		return 1
	end
	local m, from, untilT = f:GetAttribute("CashMulti"), f:GetAttribute("CashFrom"), f:GetAttribute("CashUntil")
	if type(m) ~= "number" or type(untilT) ~= "number" or m <= 1 then
		return 1
	end
	local now = workspace:GetServerTimeNow()
	if now >= untilT or (type(from) == "number" and now < from) then
		return 1
	end
	return m
end

-- Seconds of it left (0 = none).
function State.cashLeft(): number
	if State.cashMulti() <= 1 then
		return 0
	end
	return math.max(0, (State.get("CashUntil") :: number) - workspace:GetServerTimeNow())
end

return State
