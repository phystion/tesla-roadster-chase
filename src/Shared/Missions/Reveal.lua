--!strict
-- Missions.Reveal (2026-11-14, user: "make it so that the platforms only show up when given that specific quest. So when the
-- quest is assined have a camera script to that location with the reveal of the jumps and platforms"): which of the quests'
-- platforms a player sees, and the numbers of the reveal. Data and pure rules; Controllers/QuestRevealController does the work
-- on each client (the platforms are the same parts for everyone: a client hides them for itself and lets its own car pass
-- through), Rules.deadline gives a timed quest the reveal's seconds back.
--
-- Groups: a model under Workspace.Map.Missions -> when THIS player sees it:
--   missions  while one of these quests is theirs (its course, or the climb it sends them up)
--   people    people who stand at the top of it: while the player's quest was given by one of them or sends them to one, and,
--             with no quest running, while one of them has a quest the player can start (their "!": the way up to them)
--   keep      pads (Places ids) that are always there: someone stands on them
--   pads      where the group's pads are listed in Places ("Courses" / "Climbs" and the key)
-- Everything else under Map.Missions (the people's rooms and props, the decks people stand on: struct_*) is always there.
local Config = require(script.Parent:WaitForChild("Config"))

local Reveal = {}

Reveal.Groups = {
	course_firstflight = { missions = { "firstflight" }, pads = { "Courses", "course_firstflight" } },
	course_yard = { missions = { "yard" }, pads = { "Courses", "course_yard" } },
	-- (N is NOVA's own platform: built with this course, always there)
	course_cloudring = { missions = { "cloudring" }, keep = { "N" }, pads = { "Courses", "course_cloudring" } },
	climb_nova = { missions = { "meetnova" }, people = { "nova" }, pads = { "Climbs", "climb_nova" } },
	-- (SKYLINE's pads are also the way up to THE BOSS and SKYE on the Sky Deck: Places climb_boss)
	course_skyline = { missions = { "skyline" }, people = { "boss", "skye" }, pads = { "Courses", "course_skyline" } },
	-- (the decks round the lighthouse are the way up to IRIS: Places climb_iris; FRESH CATCH sends you up there)
	course_harbour = { missions = { "freshcatch" }, people = { "iris" }, pads = { "Courses", "course_harbour" } },
} :: { [string]: any }

-- The reveal as a quest is given (seconds unless said): the camera goes to a view of the whole group, its pads come in one after
-- another in the order they are driven, the camera comes back.
Reveal.Timing = {
	TalkWait = 4, -- at most this long for the talk's own camera to finish first (else no camera: the group just fades in)
	In = 0.8, -- the camera's way there
	Pad = 0.5, -- one pad coming in (fading in, dropping from Drop studs above)
	Pads = 2.6, -- all the pads' starts are spread over this (a long course: closer together)
	PadGap = 0.3, -- at most this long between two pads' starts
	Hold = 1.0, -- the finished course, held
	Out = 0.7, -- the camera's way back
	Drop = 16, -- studs above its place a pad starts
	Fov = 60,
	Elevation = 32, -- degrees above the group the camera looks from
	Orbit = 14, -- degrees it drifts round the group meanwhile
	Margin = 10, -- studs round every part that must be in the picture
	Fill = 0.86, -- ... inside this share of the picture's width and height (the camera stands as near as that allows)
	MaxDistance = 900, -- the camera never stands further off than this
	Limit = 10, -- whatever happens, the camera and the controls are given back after this long
	Fade = 0.5, -- a group coming or going with no reveal (someone's offer; the quest over)
	Near = 14, -- a group that should go stays while the player is within this of one of its solid parts (never from under their car) ...
	NearUp = 60, -- ... or up to this far above it
	Sound = "click", -- UISounds key played as each pad comes in (its pitch rises along the course)
}
-- A timed quest's clock starts this much later (the reveal runs first): Rules.deadline
Reveal.Seconds = 6

local function has(list: { string }?, v: string?): boolean
	return v ~= nil and list ~= nil and table.find(list, v) ~= nil
end

-- Does this player see the group now? activeId = their quest (nil = none); offers = { [person] = quest id } they can start now
-- (Rules.offers; only looked at with no quest running).
function Reveal.shown(group: string, activeId: string?, offers: { [string]: string }?): boolean
	local g = Reveal.Groups[group]
	if not g then
		return true
	end
	if activeId then
		if has(g.missions, activeId) then
			return true
		end
		local m = (Config.Missions :: any)[activeId]
		return m ~= nil and g.people ~= nil and (has(g.people, m.giver) or has(g.people, m.target))
	end
	if g.people and offers then
		for _, p in g.people do
			if offers[p] ~= nil then
				return true
			end
		end
	end
	return false
end

-- The groups this quest brings in with a reveal as it is given (its own course or climb; a group it only keeps open isn't one).
function Reveal.groupsFor(id: string): { string }
	local out = {}
	for name, g in Reveal.Groups do
		if has(g.missions, id) then
			table.insert(out, name)
		end
	end
	table.sort(out)
	return out
end

-- Seconds a quest's clock waits for its reveal (0 = it has none).
function Reveal.seconds(id: string): number
	return if #Reveal.groupsFor(id) > 0 then Reveal.Seconds else 0
end

-- The group's pads from Places, in driving order.
function Reveal.pads(group: string, places: any): { any }
	local g = Reveal.Groups[group]
	local t = g and places and places[g.pads[1]]
	local c = t and t[g.pads[2]]
	return if c and c.pads then c.pads else {}
end

return Reveal
