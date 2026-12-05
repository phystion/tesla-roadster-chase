--!strict
-- AdminAbuse/State: what is running now, as attributes on one folder in ReplicatedStorage (AdminAbuseService owns them; they
-- reach every client and every late joiner by themselves). The one place the "$ multi" is worked out: ChaseService's
-- passMulti and the HUD timer read the same function.
--   CashMulti (number), CashFrom, CashUntil (server time): the $ multiplier
--   CountdownUntil (server time), 0 = none
--   DropId (string), "" = none; DropFrom, DropUntil (server time): the MONEY DROP (Lib/AdminDrop)
--   CineId (string), "" = none; CineStart (server time this server began it); CineBy (user id of whoever pressed PLAY, 0 = none)
--   CineFilm (string; 2026-11-13): which film that is, a Shared/AdminAbuse/CineFilms name ("chase", "drop"); "" = none. Written BEFORE CineId
--     (clients act on CineId changing and read this then)
--   The MONEY RUN (2026-11-13; Lib/AdminEvent, Shared/AdminAbuse/EventConfig): EventId (string), "" = none (set last: clients act on it);
--     EventFrom, EventUntil (server time: the same on every server); EventFilm (string): the CineFilms name of the film that opens it,
--     "" = none or stopped (a player's own late film is ordered by their player attribute EventCine); EventTotal (number): the bags
--     picked up in the whole game, as this server knows it (it never goes down)
--   RING RUN 2026-11-27 (the third event; Lib/AdminSky, Shared/AdminAbuse/SkyConfig): SkyId (string), "" = none (set last, cleared
--     first: clients act on it); SkyFrom, SkyUntil (server time: the event's clock, the same on every server); SkyCut ("event" =
--     PLAY's film, "run" = START's); SkyGoal (number: X, the rings for the SKY RING rims, as the server reckoned it); SkyPress (server
--     time of the press: the panel's PLAYING light); SkyBy (user id of whoever pressed it). A player in it has the player attributes
--     SkyEvent = true, SkyRings (their rings counted), SkyPaid (their marks paid).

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
