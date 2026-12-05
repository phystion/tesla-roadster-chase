--!strict
-- NoticeConfig: the "why you can't do that" notices (2026-11-07, user: "Notifications for whenever you can't access stuff.
-- (for example, you can't create a race while you're in a police chase/doing a story quest, so let them know instead of
-- just making the button do nothing so they know why they can't perform that action yet").
-- Reasons[key] = { text, icon }: a few words in capitals (%d = the whole number the notice carries, e.g. the seconds left;
-- %s = that number with thousands commas) and the Astra icon (a ProgressConfig.Icons key: lock = the padlock, races = the
-- RACES helmet, callCar = the CALL CAR car, cash = the bill, invite = the INVITE art).
-- The race keys are Lib/RaceSchedule.busy's reasons and RaceUIConfig.JoinNo's keys (the refused JOIN says the same).
-- Shown by UI/Notice (Notice.show(key, n?)); the server sends a key with Lib/Notices.tell(player, key, n?) (the Notice
-- remote); a disabled button names its reason in its NoticeWhy attribute (UIKit.why).
local NoticeConfig = {}

NoticeConfig.Reasons = {
	-- what you are doing
	chase = { text = "END THE CHASE FIRST", icon = "lock" }, -- (NO POLICE in the POLICE picker ends it)
	quest = { text = "FINISH YOUR QUEST FIRST", icon = "lock" }, -- a story quest under way (MissionId)
	arrest = { text = "NOT WHILE ARRESTED", icon = "lock" },
	tutorial = { text = "FINISH THE TUTORIAL", icon = "lock" },
	racing = { text = "LEAVE THE RACE FIRST", icon = "races" },
	lobby = { text = "LEAVE THE LOBBY FIRST", icon = "races" },
	away = { text = "CAR NOT READY", icon = "callCar" }, -- the car put away by the garage
	nobody = { text = "CALL YOUR CAR FIRST", icon = "callCar" },
	profile = { text = "LOADING", icon = "lock" },
	busy = { text = "NOT RIGHT NOW", icon = "lock" },
	-- races
	tracks = { text = "NO RACES YET", icon = "races" },
	mapBusy = { text = "MAP IN USE", icon = "races" }, -- a race is running on that map
	full = { text = "LOBBY FULL", icon = "races" },
	raceFull = { text = "RACE FULL: YOU'RE IN THE NEXT ONE", icon = "races" }, -- a scheduled race filled up (Lib/RaceSchedule)
	expired = { text = "INVITE EXPIRED", icon = "races" },
	startNo = { text = "CAN'T START NOW", icon = "races" },
	theyBusy = { text = "PLAYER IS BUSY", icon = "invite" }, -- an invite: they're in a chase, a quest, an arrest ...
	theyRacing = { text = "PLAYER IS RACING", icon = "races" },
	invitesOff = { text = "INVITES OFF", icon = "invite" },
	noOneFree = { text = "NO ONE FREE", icon = "invite" },
	-- crews (2026-11-12, the leader's options: CrewService tells the member it happened to)
	crewOut = { text = "REMOVED FROM YOUR CREW", icon = "crew" },
	crewLead = { text = "YOU LEAD THE CREW NOW", icon = "crew" },
	-- police
	policeLater = { text = "POLICE AFTER THE RACE", icon = "races" }, -- a POLICE pick in a race comes back after it
	upgrade = { text = "UPGRADE YOUR CAR", icon = "lock" }, -- a locked police mode
	eventChase = { text = "NOT DURING THE EVENT", icon = "lock" }, -- a POLICE pick while Admin Abuse's MONEY RUN chases you (2026-11-13)
	-- the car
	wait = { text = "WAIT %ds", icon = "callCar" }, -- a cooldown: the whole seconds left
	cops = { text = "COPS TOO CLOSE", icon = "lock" }, -- TELEPORT TO ROAD with a police car near
	moving = { text = "STOP THE CAR FIRST", icon = "lock" },
	noRoad = { text = "NO ROAD NEAR", icon = "lock" },
	-- the skydive (SKYDIVE 2026-11-22, UI/SkydiveHud: the first dive ever, once; icon "none" = the words alone)
	skyOpen = { text = "JUMP: GLIDER", icon = "none" }, -- (V5 2026-11-28: was "JUMP: PARACHUTE"; read by no code today)
	-- V5 2026-11-28: no glider owned at LEAP OF FAITH's ACCEPT or a SKYDIVE pad (SkydiveService / MissionService send it).
	-- `fallback` = the ProgressConfig.Icons key shown while `icon`'s art is "" (UI/Notice): the SHOP button's art (where to get one).
	needGlider = { text = "YOU NEED A GLIDER", icon = "glider", fallback = "shop" },
	-- people
	closer = { text = "GET CLOSER", icon = "lock" },
	talkAgain = { text = "TALK TO THEM AGAIN", icon = "lock" }, -- a quest offer that ran out before ACCEPT
	-- the shop
	cash = { text = "NOT ENOUGH CASH", icon = "cash" },
	fine = { text = "KEEP $%s FOR THE FINE", icon = "cash" }, -- a chase's fine stays out of reach (GarageService.reserve)
	maxed = { text = "ALREADY MAXED", icon = "lock" },
	buyFirst = { text = "BUY IT FIRST", icon = "cash" },
	boostFull = { text = "CASH BOOST FULL", icon = "cash" }, -- the Robux 2x Cash boost (Boost_2x30): its 30 minutes wouldn't fit under the 24 h cap, so no prompt (Garage.promptProduct)
	-- the admin panel (admins only)
	filmOn = { text = "FILM ALREADY ON", icon = "lock" },
	runOn = { text = "RUN ALREADY ON", icon = "lock" },
	testOnly = { text = "TEST GAME ONLY", icon = "lock" },
	textBlocked = { text = "MESSAGE BLOCKED", icon = "lock" },
	noTime = { text = "SET A TIME", icon = "lock" },
	dropOn = { text = "DROP ALREADY ON", icon = "lock" },
	eventOn = { text = "EVENT ALREADY ON", icon = "lock" }, -- the MONEY RUN is on or coming: no second one, and no RUN FOR REWARDS beside it (2026-11-13)
	keepRunning = { text = "KEEP RUNNING!", icon = "car" }, -- the MONEY RUN: caught, and the police are after you again (2026-11-14)
	noAmount = { text = "SET AN AMOUNT", icon = "cash" },
}

-- Timing (s): on screen Hold, then a Fade; the same notice is shown again at most every Repeat (a press meanwhile only
-- nudges the one showing); the server sends the same key to one player at most every ServerGap.
NoticeConfig.Hold = 1.8
NoticeConfig.Fade = 0.3
NoticeConfig.Repeat = 2
NoticeConfig.ServerGap = 1.5

local function commas(n: number): string
	local s = tostring(math.floor(math.abs(n) + 0.5))
	return (s:reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", ""))
end

-- The words for a key (nil = not a reason); n fills %d (whole number) / %s (with commas), 0 when missing.
function NoticeConfig.text(key: any, n: any): string?
	local r = if type(key) == "string" then NoticeConfig.Reasons[key] else nil
	if not r then
		return nil
	end
	local v = tonumber(n) or 0
	if v ~= v or v == math.huge or v == -math.huge then
		v = 0
	end
	local t = r.text
	if string.find(t, "%%d") then
		t = string.gsub(t, "%%d", tostring(math.max(0, math.ceil(v - 1e-6))))
	elseif string.find(t, "%%s") then
		t = string.gsub(t, "%%s", commas(v))
	end
	return t
end

return NoticeConfig
