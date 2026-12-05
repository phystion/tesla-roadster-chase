# m1_patch.py (contract M1 + its CHANGE of 2026-11-23: "not badgets" / "just map points"): makes the staged UI/MinimapPOI
# and UI/WorldMap from today's src copies (stage_mapbadges\pre) by the old -> new text pairs below, and writes
# MinimapPOI's pairs as fixes\stage_mapbadges\edits.json, so the planning session can apply them to the stored copy
# ServerStorage.MT2Assets.MapOriginals.MinimapPOI (the form of backups\2026-11-22-bank-badges\edits.json: a list of
# [old, new]). Every old text stands exactly once in the text it is applied to; none touches a DISTRICTS row (the stored
# copy lacks the four mid-map rows there). UI/MapIcons is not changed (no new icon: the marks are plain points).
# Run: python -I m1_patch.py <project root>
import json
import os
import sys

ROOT = sys.argv[1]
ST = os.path.join(ROOT, "[update 2 tree", "map-expansion", "fixes", "stage_mapbadges")
PRE = os.path.join(ST, "pre", "src", "Client", "UI", "MinimapPOI.lua")
OUT = os.path.join(ST, "src", "Client", "UI", "MinimapPOI.lua")
EDITS = os.path.join(ST, "edits.json")
WORLD_PRE = os.path.join(ST, "pre", "src", "Client", "UI", "WorldMap.lua")
WORLD_OUT = os.path.join(ST, "src", "Client", "UI", "WorldMap.lua")

PAIRS = []


def pair(old, new):
    PAIRS.append([old, new])


# 1. the header
pair(
    """-- Shared with UI/WorldMap: Marks, shows(id), PLACES, places(), placePos(p), placeLit(p), placeColor(p), DISTRICTS,
-- anchor(id), lit(id, marker), LitChanged, GREY / GREY_INK.
""",
    """-- Shared with UI/WorldMap: Marks, shows(id), PLACES, places(), placePos(p), placeLit(p), placeColor(p), DISTRICTS,
-- anchor(id), lit(id, marker), LitChanged, GREY / GREY_INK; and, since 2026-11-23, point(parent, d, color, pos),
-- pointSize(dM), POINT.
-- 2026-11-23, MAP POINTS (contract M1; the user, asked "Add map badges for the 9 stores and the 25 things-to-do places?":
-- "Yes, add both", then of the badges: "not badgets", "just map points"): the shops you can rob and the things to do with
-- the car are places too, MADE FROM THE GAME'S OWN DATA when this module is first required (Shared/BankHeist.Places,
-- Shared/Activities.Places: "FROM DATA" below), never positions written here. Each is a plain POINT: a small disc in its
-- kind's colour with a darker rim, half a lit badge across, no icon, no text. On the minimap they ride the map and are
-- never pinned to its rim (off its window they do not show); on the world map all show and a tap pings one. Each shows
-- only while its place stands in the map (standing()).
""",
)

# 2. Marks: what the two new kinds are
pair(
    """--   courses  the course starts (MISSION's course_<id>: sky / token / ring): off
""",
    """--   courses  the course starts (MISSION's course_<id>: sky / token / ring): off
--   store    (MAP POINTS 2026-11-23) the shops you can rob (Shared/BankHeist.Places rows of kind "store"): a point in the
--            stores' colour while that store's job is ready, grey during its wait and its getaway (placeLit)
--   activity (MAP POINTS 2026-11-23) the things to do with the car (Shared/Activities.Places): a point in their one
--            colour, always (they have no wait); ROADSTER LABS is one point
""",
)

# 3. Marks: the two switches
pair(
    """	home = true,
	courses = false,
}
""",
    """	home = true,
	courses = false,
	store = true, -- (MAP POINTS 2026-11-23)
	activity = true, -- (MAP POINTS 2026-11-23)
}
""",
)

# 4. the rows made from data, after PLACES
pair(
    """	{ id = "BankSummit", kind = "bank", icon = "bank", at = Vector3.new(15611.5, 2.3, 150.0), color = BANK_COLOR, ready = "BankReadyAt_summit", mission = "bankjob_summit" },
}
""",
    """	{ id = "BankSummit", kind = "bank", icon = "bank", at = Vector3.new(15611.5, 2.3, 150.0), color = BANK_COLOR, ready = "BankReadyAt_summit", mission = "bankjob_summit" },
}

-- FROM DATA (MAP POINTS 2026-11-23, contract M1). More rows of PLACES, made here when this module is first required from
-- the game's own lists, so a place that is added, moved or renamed there needs no edit here. The rows above (Home, the
-- garage, the five banks with their badge) are not touched.
--   stores      Shared/BankHeist.Places rows of kind "store": `at` = the row's `mark` (its front door), `ready` = its
--               `readyAttr`, `mission` = its quest id: lit and grey by the bank badge's rule (placeLit), each on its own
--               clock. id "Store_<row id>".
--   activities  Shared/Activities.Places: a row a place, `at` = where its run starts (the row's `start`). ROADSTER LABS
--               is ONE point for the campus (the rows whose id starts with "LABS_": the middle of their starts), none
--               for its machines. id "Act_<row id>" / "Act_LABS". No wait: always lit.
-- A row made here carries `point = true` (both maps draw it with MinimapPOI.point, not a badge) and `stands`: the names
-- from Workspace.Map down to its place's own folder (a store's Stores.<id>, a thing to do's MXLand.Activities.<id>; the
-- LABS: any of its machines' folders). It shows only while that stands (standing(), asked by placePos; again every 2 s:
-- watchStanding), so a place file without Map.Stores or without Map.MXLand.Activities, or without one place, shows no
-- such point and nothing errors.
-- COLOURS (the M1 agent's): stores in the banks' green turned toward yellow and lighter (still the colour of money, plainly
-- not the bank's emerald: a store is the small job); the things to do in ONE magenta of their own, a hue no quest person,
-- bank, police mark (red), player (silver), ping (yellow), objective (cyan) or race colour (blue, amber, gold) uses.
local STORE_COLOR = rgb(160, 220, 90)
local ACTIVITY_COLOR = rgb(240, 84, 226)
MinimapPOI.STORE_COLOR, MinimapPOI.ACTIVITY_COLOR = STORE_COLOR, ACTIVITY_COLOR
MinimapPOI.POINT = 0.5 -- a point is this share of a lit badge across (the same lit or grey)
local LABS = "LABS_"

-- A point's size from a map's lit badge size (the minimap's 18 / 17 -> 9, the world map's 22 / 19 -> 11 / 10).
function MinimapPOI.pointSize(dM: number): number
	return math.floor(dM * MinimapPOI.POINT + 0.5)
end

-- A point: a disc in `color` with a rim a darker shade of it (the badge's rim: x0.5, centred on the edge), d across,
-- its middle on pos. Made like a badge (a holder with the disc "Face" in it), so UI/WorldMap's hover, press and pop
-- looks work on it as on a badge.
function MinimapPOI.point(parent: Instance?, d: number, color: Color3, pos: UDim2?): any
	local b = frame(parent, {
		Name = "Point", Size = UDim2.fromOffset(d, d), AnchorPoint = Vector2.new(0.5, 0.5), Position = pos or UDim2.fromScale(0.5, 0.5),
	})
	local face = frame(b, {
		Name = "Face", BackgroundTransparency = 0, BackgroundColor3 = color, Size = UDim2.fromScale(1, 1),
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
	})
	UIKit.corner(face, "full")
	local rim = UIKit.stroke(face, MapIcons.shade(color, 0.5), math.max(1.5, d * 0.16))
	rim.BorderStrokePosition = Enum.BorderStrokePosition.Center
	return b
end

local function sharedData(name: string): any
	local ok, mod = pcall(function()
		return require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild(name, 5) :: any)
	end)
	return if ok and type(mod) == "table" then mod else nil
end

-- Does this place stand in the map? (a row without `stands`: always)
local function standing(p: any): boolean
	local path = p.stands
	if type(path) ~= "table" then
		return true
	end
	local at: Instance? = workspace:FindFirstChild("Map")
	for _, name in path do
		at = if at then at:FindFirstChild(name) else nil
	end
	if not at then
		return false
	end
	if type(p.standsAny) == "table" then
		for _, name in p.standsAny do
			if at:FindFirstChild(name) then
				return true
			end
		end
		return false
	end
	return true
end
MinimapPOI.standing = standing

do
	local places: { any } = MinimapPOI.PLACES :: any
	local BH = sharedData("BankHeist")
	if BH and type(BH.Places) == "table" then
		for _, row in BH.Places :: { any } do
			if type(row) == "table" and row.kind == "store" and type(row.id) == "string" and typeof(row.mark) == "Vector3"
				and type(row.readyAttr) == "string" and type(row.mission) == "string" then
				table.insert(places, {
					id = "Store_" .. row.id, kind = "store", point = true, at = row.mark, color = STORE_COLOR, ready = row.readyAttr,
					mission = row.mission, name = row.name, stands = { "Stores", row.id },
				})
			end
		end
	end
	local AC = sharedData("Activities")
	if AC and type(AC.Places) == "table" then
		local sum, ids = Vector3.zero, {}
		for _, row in AC.Places :: { any } do
			local s = if type(row) == "table" and type(row.id) == "string" and type(row.start) == "table" then row.start.p else nil
			if type(s) == "table" and type(s[1]) == "number" and type(s[2]) == "number" and type(s[3]) == "number" then
				local at = Vector3.new(s[1], s[2], s[3])
				if string.sub(row.id, 1, #LABS) == LABS then
					sum += at
					table.insert(ids, row.id)
				else
					table.insert(places, {
						id = "Act_" .. row.id, kind = "activity", point = true, at = at, color = ACTIVITY_COLOR, name = row.name,
						stands = { "MXLand", "Activities", row.id },
					})
				end
			end
		end
		if #ids > 0 then
			table.insert(places, {
				id = "Act_LABS", kind = "activity", point = true, at = sum / #ids, color = ACTIVITY_COLOR, name = "ROADSTER LABS",
				stands = { "MXLand", "Activities" }, standsAny = ids,
			})
		end
	end
end
""",
)

# 5. a place made from data that does not stand has no spot (both maps then draw nothing for it)
pair(
    """function MinimapPOI.placePos(p: any): Vector3?
	if typeof(p.at) == "Vector3" then
""",
    """function MinimapPOI.placePos(p: any): Vector3?
	if not standing(p) then
		return nil -- (MAP POINTS 2026-11-23: a place made from data whose folder is not in this map)
	end
	if typeof(p.at) == "Vector3" then
""",
)

# 6. lit / grey
pair(
    """function MinimapPOI.placeLit(p: any): boolean
	if p.kind ~= "bank" or typeof(player) ~= "Instance" then
		return false
	end
""",
    """function MinimapPOI.placeLit(p: any): boolean
	if p.kind == "activity" then
		return true -- (MAP POINTS 2026-11-23: a thing to do has no wait: always in its colour)
	end
	-- (MAP POINTS 2026-11-23: a store by the bank's rule, on its own attribute and quest: its row's `ready` / `mission`)
	if (p.kind ~= "bank" and p.kind ~= "store") or typeof(player) ~= "Instance" then
		return false
	end
""",
)

# 7. the minimap: a place made from data is a point
pair(
    """			local d = if lit then dM else dQ
			item = { id = p.id, kind = p.kind, pos = at, d = d, lit = lit }
			item.badge = MapIcons.badge(mm.marks, d, p.icon, MinimapPOI.placeColor(p, lit), canvasPos(mm, at.X, at.Z), if lit then nil else MinimapPOI.GREY_INK)
			item.badge.Name = "POI_" .. p.id
			item.badge.ZIndex = if lit then 12 else 10
""",
    """			-- (MAP POINTS 2026-11-23: a place made from data is a plain point, half a lit badge across, under the badges)
			local d = if p.point then MinimapPOI.pointSize(dM) elseif lit then dM else dQ
			item = { id = p.id, kind = p.kind, pos = at, d = d, lit = lit }
			if p.point then
				item.badge = MinimapPOI.point(mm.marks, d, MinimapPOI.placeColor(p, lit), canvasPos(mm, at.X, at.Z))
			else
				item.badge = MapIcons.badge(mm.marks, d, p.icon, MinimapPOI.placeColor(p, lit), canvasPos(mm, at.X, at.Z), if lit then nil else MinimapPOI.GREY_INK)
			end
			item.badge.Name = "POI_" .. p.id
			item.badge.ZIndex = if p.point then (if lit then 11 else 9) elseif lit then 12 else 10
""",
)

# 8. every 2 s: did a place made from data come or go?
pair(
    """local function tick()
	watch()
""",
    """-- MAP POINTS 2026-11-23: the places made from data show only while they stand in the map. Asked again every 2 s (8 ticks);
-- when one came or went both maps look again (the signal of a quest change).
local standTick = 0
local standWas: string? = nil
local function watchStanding()
	standTick += 1
	if standTick % 8 ~= 1 then
		return
	end
	local bits = table.create(#MinimapPOI.PLACES)
	for i, p in MinimapPOI.PLACES do
		bits[i] = if standing(p) then "1" else "0"
	end
	local now = table.concat(bits)
	if standWas ~= nil and now ~= standWas then
		stateChanged()
	end
	standWas = now
end
MinimapPOI.debugWatchStanding = watchStanding -- (checks)

local function tick()
	watch()
	watchStanding()
""",
)

# UI/WorldMap: TWO small changes.
#   upsertPlace: a place made from data is drawn as a point (MinimapPOI.point), half a lit badge across. The hit area, the
#     tap that pings it, hover / press / pop work on a point as on a badge with no change.
#   placeNames: a district name gives way to a badge; a point is not counted as one. With the 31 points counted, JACKPOT
#     CITY, NEON HARBOR and CORAL KEY lost all three of their spots at the far zooms (tools\m1_check.luau "same" measured
#     it: 10 of 19 names -> 7 at the whole-world zoom). Not counted, every name stands exactly where it stands today at
#     every zoom; a point may then lie on a letter (it is 11 across, draws on top and takes the tap).
WORLD_PAIRS = [
    [
        """	for _, it in S.places do
		table.insert(badges, { it.pos.X * k, it.pos.Z * k, it.d / 2 })
	end
	for _, it in S.markers do
		table.insert(badges, { it.pos.X * k + (it.ox or 0), it.pos.Z * k + (it.oz or 0), it.d / 2 })
	end
	for _, nm in S.names do
""",
        """	for _, it in S.places do
		-- (MAP POINTS 2026-11-23, contract M1: a store's or a thing-to-do's point is not a badge a name gives way to: 31 of
		-- them crowded three city names off the far zooms. The names stand exactly as before; a point may lie on a letter.)
		if not it.point then
			table.insert(badges, { it.pos.X * k, it.pos.Z * k, it.d / 2 })
		end
	end
	for _, it in S.markers do
		table.insert(badges, { it.pos.X * k + (it.ox or 0), it.pos.Z * k + (it.oz or 0), it.d / 2 })
	end
	for _, nm in S.names do
""",
    ],
    [
        """	local d = if lit then S.dM else S.dQ
	local color = MinimapPOI.placeColor(p, lit)
	it = { id = p.id, kind = p.kind, pos = at, d = d, icon = p.icon, color = color, lit = lit, exact = typeof(p.at) == "Vector3" }
	it.badge = MapIcons.badge(S.marks, d, p.icon, color, canvasPos(at.X, at.Z), if lit then nil else MinimapPOI.GREY_INK)
	it.badge.Name = "Place_" .. p.id
	it.badge.ZIndex = if lit then 13 else 12
""",
        """	-- (MAP POINTS 2026-11-23, contract M1: a place UI/MinimapPOI made from data, a store or a thing to do, is a plain
	-- point: a small disc with a darker rim, half a lit badge across, under the badges)
	local d = if p.point then MinimapPOI.pointSize(S.dM) elseif lit then S.dM else S.dQ
	local color = MinimapPOI.placeColor(p, lit)
	it = { id = p.id, kind = p.kind, pos = at, d = d, icon = p.icon, color = color, lit = lit, exact = typeof(p.at) == "Vector3", point = p.point }
	if p.point then
		it.badge = MinimapPOI.point(S.marks, d, color, canvasPos(at.X, at.Z))
	else
		it.badge = MapIcons.badge(S.marks, d, p.icon, color, canvasPos(at.X, at.Z), if lit then nil else MinimapPOI.GREY_INK)
	end
	it.badge.Name = "Place_" .. p.id
	it.badge.ZIndex = if p.point then 11 elseif lit then 13 else 12
""",
    ],
]


def apply(text, pairs, what):
    for i, (old, new) in enumerate(pairs, 1):
        n = text.count(old)
        if n != 1:
            raise SystemExit("%s: edit %d: its old text stands %d times" % (what, i, n))
        text = text.replace(old, new)
    return text


pre = open(PRE, "rb").read().decode("utf-8")
assert "\r" not in pre
out = apply(pre, PAIRS, "MinimapPOI pre")
open(OUT, "wb").write(out.encode("utf-8"))
open(EDITS, "wb").write(json.dumps(PAIRS, ensure_ascii=True).encode("ascii"))
print("m1_patch: %d edits; MinimapPOI %d -> %d bytes; edits.json %d bytes" % (len(PAIRS), len(pre.encode("utf-8")), len(out.encode("utf-8")), os.path.getsize(EDITS)))

wpre = open(WORLD_PRE, "rb").read().decode("utf-8")
assert "\r" not in wpre
wout = apply(wpre, WORLD_PAIRS, "WorldMap pre")
open(WORLD_OUT, "wb").write(wout.encode("utf-8"))
print("m1_patch: %d edits; WorldMap %d -> %d bytes" % (len(WORLD_PAIRS), len(wpre.encode("utf-8")), len(wout.encode("utf-8"))))
