--!strict
-- MapMarkers (heist, MAP): the registry of extra places the minimap (UI/MinimapPOI) and the full map
-- (UI/WorldMap) draw on top of the district markers. Client-only, no remotes, nothing on require.
-- MISSION writes into it (DESIGN.md "Map markers"):
--   npc_<id>     every person: icon "talkOffer" (has a mission for you) / "talk" / "talkDone" (all done)
--   course_<id>  every course start: icon "sky" / "token" / "ring"
--   target       the active objective: pinned (stays on the minimap rim with an arrow), pulsing
-- Which of them the maps draw is UI/MinimapPOI.Marks' (by kind: npc_ = people, course_ = courses; since 2026-11-21 the
-- course starts stay in here but are drawn on neither map). The registry itself keeps every marker it is given.
-- API
--   MapMarkers.set(id, { pos = Vector3, icon = string, color = Color3?, pinned = boolean?, pulse = boolean?, z = number? })
--   MapMarkers.clear(id)
--   MapMarkers.get(id) -> Marker?
--   MapMarkers.all() -> { [id]: Marker }   (read-only: the registry's own table)
--   MapMarkers.Changed: RBXScriptSignal     (id) after a set that changed something, or a clear
--   MapMarkers.setWaypoint(pos?, exact?) / MapMarkers.waypoint() -> (Vector3?, boolean)
--                the player's own map pin, the "ping" (WorldMap: tap a spot on the map, or a place on it; tap it again
--                or set nil to remove). It is the marker "waypoint" (icon "pin": a map pin, pinned), so it shows like
--                any other marker; UI/MapPing guides you to it (an arrow on screen, the distance, a marker in the world)
--                and clears it when you arrive. exact = true: pos is a real place (a person, Home...) with its real
--                height; false / nil: a tap on the open map (y 0: the ground's height there is not known).
--   MapMarkers.setWaypoint(pos, exact, by) / MapMarkers.waypointBy() -> string?
--                who set the ping: nil = the player (WorldMap's two-argument calls), a tag = set by the game
--                (MISSION's "mission": the giver of the next story mission, MissionController). The game only
--                replaces an empty ping or one it set itself, never the player's own.
-- icon: a name MapIcons.has() knows (unknown names draw a plain dot). z: draw order (higher on top; default 0,
-- the target 10). A set with the same values does nothing (no Changed), so calling it every frame is cheap;
-- a position counts as changed when it moved more than 0.5 studs.
local MapMarkers = {}

export type Marker = {
	pos: Vector3,
	icon: string,
	color: Color3?,
	pinned: boolean?,
	pulse: boolean?,
	z: number?,
	exact: boolean?, -- (the waypoint only: a real place with its real height)
	by: string?, -- (the waypoint only: nil = the player's own, a tag = set by the game)
}

local markers: { [string]: Marker } = {}
local changed = Instance.new("BindableEvent")
MapMarkers.Changed = changed.Event

local MOVE = 0.5 -- studs: smaller moves don't count as a change
local WAYPOINT = "waypoint"
local WAYPOINT_COLOR = Color3.fromRGB(255, 214, 70)

local function same(a: Marker, b: Marker): boolean
	return a.icon == b.icon and a.color == b.color and (a.pinned == true) == (b.pinned == true)
		and (a.pulse == true) == (b.pulse == true) and (a.z or 0) == (b.z or 0) and (a.exact == true) == (b.exact == true)
		and a.by == b.by and (a.pos - b.pos).Magnitude <= MOVE
end

function MapMarkers.set(id: string, m: Marker)
	assert(type(id) == "string" and id ~= "", "MapMarkers.set: id must be a string")
	assert(type(m) == "table" and typeof(m.pos) == "Vector3", "MapMarkers.set: m.pos must be a Vector3")
	assert(type(m.icon) == "string", "MapMarkers.set: m.icon must be a string")
	local old = markers[id]
	if old and same(old, m) then
		return
	end
	markers[id] = {
		pos = m.pos, icon = m.icon, color = m.color, pinned = m.pinned == true, pulse = m.pulse == true, z = m.z,
		exact = if m.exact == true then true else nil,
		by = if type(m.by) == "string" then m.by else nil,
	}
	changed:Fire(id)
end

function MapMarkers.clear(id: string)
	if markers[id] then
		markers[id] = nil
		changed:Fire(id)
	end
end

function MapMarkers.get(id: string): Marker?
	return markers[id]
end

function MapMarkers.all(): { [string]: Marker }
	return markers
end

-- The player's own pin on the map (WorldMap). nil removes it. exact: pos is a real place with its real height.
-- by: nil = the player set it; a tag = the game set it (see waypointBy).
function MapMarkers.setWaypoint(pos: Vector3?, exact: boolean?, by: string?)
	if pos then
		MapMarkers.set(WAYPOINT, { pos = pos, icon = "pin", color = WAYPOINT_COLOR, pinned = true, z = 9, exact = exact == true, by = by })
	else
		MapMarkers.clear(WAYPOINT)
	end
end

function MapMarkers.waypoint(): (Vector3?, boolean)
	local m = markers[WAYPOINT]
	return if m then m.pos else nil, m ~= nil and m.exact == true
end

-- Who set the ping: nil = the player (or no ping), a tag = the game.
function MapMarkers.waypointBy(): string?
	local m = markers[WAYPOINT]
	return if m then m.by else nil
end

MapMarkers.WAYPOINT = WAYPOINT
MapMarkers.WAYPOINT_COLOR = WAYPOINT_COLOR

return MapMarkers
