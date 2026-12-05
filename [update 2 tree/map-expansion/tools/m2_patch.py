# m2_patch.py (contract M2, 2026-11-23: the stores and the things to do become ICON BADGES): makes the three staged
# scripts from today's src copies (fixes\stage_mapbadges2\pre\src) by the old -> new text pairs below, and writes
# UI/MinimapPOI's pairs as fixes\stage_mapbadges2\edits.json (a list of [old, new]: the form of
# fixes\stage_mapbadges\edits.json), so the planning session can apply them to the stored copy
# ServerStorage.MT2Assets.MapOriginals.MinimapPOI. Every old text stands exactly once in the text it is applied to; none
# of MinimapPOI's touches a DISTRICTS row (the stored copy differs there).
#   UI/MapIcons    + eight icons (tools\m2_icons_block.lua, put in before the "Unknown names" dot), NAMES, the header
#   UI/MinimapPOI  the rows made from data carry an icon and `minor`; both maps draw them with MapIcons.badge
#   UI/WorldMap    upsertPlace draws them as badges; placeNames
# Run: python -I m2_patch.py <project root>
import json
import os
import sys

ROOT = sys.argv[1]
MX = os.path.join(ROOT, "[update 2 tree", "map-expansion")
ST = os.path.join(MX, "fixes", "stage_mapbadges2")
REL = os.path.join("src", "Client", "UI")


def read(path):
    return open(path, "rb").read().decode("utf-8")


def apply(name, pairs):
    text = read(os.path.join(ST, "pre", REL, name))
    for i, (old, new) in enumerate(pairs, 1):
        n = text.count(old)
        if n != 1:
            raise SystemExit("%s: edit %d's old text stands %d times" % (name, i, n))
        text = text.replace(old, new)
    assert "\r" not in text
    open(os.path.join(ST, REL, name), "wb").write(text.encode("utf-8"))
    print("%s: %d edits, %d bytes" % (name, len(pairs), len(text.encode("utf-8"))))
    return text


# ---------------------------------------------------------------------------------------------------------------------
# UI/MapIcons
# ---------------------------------------------------------------------------------------------------------------------
ICONS = [
    [
        """--   missions m_<id>: each mission's own picture (Missions.Config `icon`)
""",
        """--   missions m_<id>: each mission's own picture (Missions.Config `icon`)
--   data     (2026-11-23, contract M2) store = a shop you can rob; act_<kind> = a thing to do with the car, by its kind in
--            Shared/Activities (act_trial, act_golf, act_bowl, act_pad, act_updraft, act_orbs), act_labs = ROADSTER
--            LABS: UI/MinimapPOI's badges for the places it makes from the game's data
""",
    ],
    [
        """-- Unknown names: a plain dot.
""",
        read(os.path.join(MX, "tools", "m2_icons_block.lua")) + """-- Unknown names: a plain dot.
""",
    ],
    [
        """	"m_coffee", "m_lantern", "m_megajump",
}
""",
        """	"m_coffee", "m_lantern", "m_megajump",
	@NAMES@ -- (MAP BADGES 2026-11-23)
}
""",
    ],
]

# ---------------------------------------------------------------------------------------------------------------------
# UI/MinimapPOI (these pairs are edits.json)
# ---------------------------------------------------------------------------------------------------------------------
POI = []


def pair(old, new):
    POI.append([old, new])


# 1. the header
pair(
    """-- anchor(id), lit(id, marker), LitChanged, GREY / GREY_INK; and, since 2026-11-23, point(parent, d, color, pos),
-- pointSize(dM), POINT.
-- 2026-11-23, MAP POINTS (contract M1; the user, asked "Add map badges for the 9 stores and the 25 things-to-do places?":
-- "Yes, add both", then of the badges: "not badgets", "just map points"): the shops you can rob and the things to do with
-- the car are places too, MADE FROM THE GAME'S OWN DATA when this module is first required (Shared/BankHeist.Places,
-- Shared/Activities.Places: "FROM DATA" below), never positions written here. Each is a plain POINT: a small disc in its
-- kind's colour with a darker rim, half a lit badge across, no icon, no text. On the minimap they ride the map and are
-- never pinned to its rim (off its window they do not show); on the world map all show and a tap pings one. Each shows
-- only while its place stands in the map (standing()).
""",
    """-- anchor(id), lit(id, marker), LitChanged, GREY / GREY_INK; and, since 2026-11-23, STEP, sizeOf(p, lit, dM, dQ).
-- 2026-11-23, MAP POINTS (contract M1; the user, asked "Add map badges for the 9 stores and the 25 things-to-do places?":
-- "Yes, add both", then of the badges: "not badgets", "just map points"): the shops you can rob and the things to do with
-- the car are places too, MADE FROM THE GAME'S OWN DATA when this module is first required (Shared/BankHeist.Places,
-- Shared/Activities.Places: "FROM DATA" below), never positions written here. On the minimap they ride the map and are
-- never pinned to its rim (off its window they do not show); on the world map all show and a tap pings one. Each shows
-- only while its place stands in the map (standing()).
-- 2026-11-23 later, MAP BADGES (contract M2; the user, after playing with those plain points: "stores cant be a green dot
-- make it the format of the other places", "adjust purple dots i dont knwo what they are"): each of them is a BADGE in
-- the format of the bank's, Home's and the garage's (MapIcons.badge) with an icon that says what it is: a store's
-- shopping cart, a thing to do's by its kind (a chequered flag, a golf pin, a bowling pin, a ramp, a wind turbine, a lab
-- flask). The plain points are gone (point(), pointSize(), POINT with them).
""",
)

# 2. Marks: what the two kinds are
pair(
    """--   store    (MAP POINTS 2026-11-23) the shops you can rob (Shared/BankHeist.Places rows of kind "store"): a point in the
--            stores' colour while that store's job is ready, grey during its wait and its getaway (placeLit)
--   activity (MAP POINTS 2026-11-23) the things to do with the car (Shared/Activities.Places): a point in their one
--            colour, always (they have no wait); ROADSTER LABS is one point
""",
    """--   store    (MAP POINTS 2026-11-23; badges since M2) the shops you can rob (Shared/BankHeist.Places rows of kind
--            "store"): the store badge in the stores' colour while that store's job is ready, grey during its wait and
--            its getaway (placeLit)
--   activity (MAP POINTS 2026-11-23; badges since M2) the things to do with the car (Shared/Activities.Places): a badge
--            with its kind's icon in their one colour, always (they have no wait); ROADSTER LABS is one badge
""",
)

# 3. FROM DATA: the comment, the colours, the size rule (the point is gone)
pair(
    """-- A row made here carries `point = true` (both maps draw it with MinimapPOI.point, not a badge) and `stands`: the names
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
""",
    """-- A row made here carries `icon` (MAP BADGES 2026-11-23: a store's "store"; a thing to do's "act_" .. its row's `kind`,
-- so a kind gets its picture by UI/MapIcons having one of that name and a kind without one shows the plain dot; the
-- LABS' "act_labs"), `minor = true` (drawn under the standing badges; on UI/WorldMap a district name is not hidden
-- for it) and `stands`: the names
-- from Workspace.Map down to its place's own folder (a store's Stores.<id>, a thing to do's MXLand.Activities.<id>; the
-- LABS: any of its machines' folders). It shows only while that stands (standing(), asked by placePos; again every 2 s:
-- watchStanding), so a place file without Map.Stores or without Map.MXLand.Activities, or without one place, shows no
-- such badge and nothing errors.
-- COLOURS (the M2 agent's; the user: stores "cant be a green dot"): stores in a shop sign's ORANGE, the warm side of
-- the wheel from the bank's green and the things to do's magenta and nothing like Home's and the garage's grey; dark ink
-- on it, as on the bank's (the two kinds of job read as one family, told apart by colour and picture). The things to do
-- keep M1's ONE magenta, a shade deeper so the white ink on it reads (240, 84, 226 gave white 3.0 : 1; this 3.5 : 1).
local STORE_COLOR = rgb(255, 146, 48)
local ACTIVITY_COLOR = rgb(224, 68, 210)
MinimapPOI.STORE_COLOR, MinimapPOI.ACTIVITY_COLOR = STORE_COLOR, ACTIVITY_COLOR
local LABS = "LABS_"

-- SIZE (MAP BADGES 2026-11-23). A badge made from data is the size of the standing ones: a map's lit size dM while it
-- has something for you, its quiet size dQ when grey (a store in its wait), exactly as a bank's. STEP is the ONE number
-- that would draw them smaller (x that size); 1 = the same. Why 1: measured on the real UI/WorldMap at its far zooms
-- (tools/m2_measure.luau), a smaller step frees nothing (at the whole-world zoom 10 pairs of badges touch at 1 and at
-- 0.9, 9 at 0.82, and 9 as M1's half-size points: the places stand that near each other), and it costs the icon the
-- pixels it needs to say what the place is (an icon is 0.66 of its badge: 12 px on the minimap's 18).
MinimapPOI.STEP = 1
function MinimapPOI.sizeOf(p: any, lit: boolean, dM: number, dQ: number): number
	local d = if lit then dM else dQ
	if p.minor and MinimapPOI.STEP ~= 1 then
		d = math.floor(d * MinimapPOI.STEP + 0.5)
	end
	return d
end
""",
)

# 4. the rows: an icon, `minor`
pair(
    """					id = "Store_" .. row.id, kind = "store", point = true, at = row.mark, color = STORE_COLOR, ready = row.readyAttr,
""",
    """					id = "Store_" .. row.id, kind = "store", icon = "store", minor = true, at = row.mark, color = STORE_COLOR, ready = row.readyAttr,
""",
)
pair(
    """						id = "Act_" .. row.id, kind = "activity", point = true, at = at, color = ACTIVITY_COLOR, name = row.name,
""",
    """						id = "Act_" .. row.id, kind = "activity", icon = "act_" .. tostring(row.kind), minor = true, at = at, color = ACTIVITY_COLOR, name = row.name,
""",
)
pair(
    """				id = "Act_LABS", kind = "activity", point = true, at = sum / #ids, color = ACTIVITY_COLOR, name = "ROADSTER LABS",
""",
    """				id = "Act_LABS", kind = "activity", icon = "act_labs", minor = true, at = sum / #ids, color = ACTIVITY_COLOR, name = "ROADSTER LABS",
""",
)

# 5. the minimap draws them as badges
pair(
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
    """			-- (MAP BADGES 2026-11-23: a place made from data is a badge too, with its own icon, sizeOf across, under the
			-- standing badges)
			local d = MinimapPOI.sizeOf(p, lit, dM, dQ)
			item = { id = p.id, kind = p.kind, pos = at, d = d, lit = lit }
			item.badge = MapIcons.badge(mm.marks, d, p.icon, MinimapPOI.placeColor(p, lit), canvasPos(mm, at.X, at.Z), if lit then nil else MinimapPOI.GREY_INK)
			item.badge.Name = "POI_" .. p.id
			item.badge.ZIndex = if p.minor then (if lit then 11 else 9) elseif lit then 12 else 10
""",
)


# ---------------------------------------------------------------------------------------------------------------------
# UI/WorldMap
# ---------------------------------------------------------------------------------------------------------------------
WORLD = [
    [
        """	for _, it in S.places do
		-- (MAP POINTS 2026-11-23, contract M1: a store's or a thing-to-do's point is not a badge a name gives way to: 31 of
		-- them crowded three city names off the far zooms. The names stand exactly as before; a point may lie on a letter.)
		if not it.point then
			table.insert(badges, { it.pos.X * k, it.pos.Z * k, it.d / 2 })
		end
	end
""",
        """	local minor = {}
	for _, it in S.places do
		-- (MAP POINTS 2026-11-23, contract M1; badges since M2: a store's or a thing-to-do's badge is not one a name is
		-- HIDDEN for: 31 of them crowded city names off the far zooms. Every name is shown or not exactly as without them;
		-- a shown name with such a badge on its letters only changes row when it can: the second pass below.)
		table.insert(if it.minor then minor else badges, { it.pos.X * k, it.pos.Z * k, it.d / 2 })
	end
""",
    ],
    [
        """		nm.rect = if vis then shown[#shown] else nil
	end
end
""",
        """		nm.rect = if vis then shown[#shown] else nil
	end
	-- (MAP BADGES 2026-11-23, contract M2) The second pass: a shown name with a store's or a thing-to-do's badge on its
	-- letters goes to another of its three rows when one is free of every badge and every other shown name; when none
	-- is, it stays where it stands (the badge draws over it and takes the tap). No name is hidden or shown by this, and
	-- with no such badge on the map nothing here runs.
	if #minor > 0 then
		local function onBadge(list: { any }, cx: number, cz: number, half: number, hh: number): boolean
			for _, b in list do
				local nx = math.clamp(b[1], cx - half, cx + half)
				local nz = math.clamp(b[2], cz - hh, cz + hh)
				if (b[1] - nx) ^ 2 + (b[2] - nz) ^ 2 < (b[3] + 2) ^ 2 then
					return true
				end
			end
			return false
		end
		for _, nm in S.names do
			local half, hh = nm.half, nm.hh
			local x0, z0 = nm.pos.X * k, nm.pos.Z * k
			if nm.rect and onBadge(minor, x0, z0 + nm.dz, half, hh) then
				for _, dz in { 0, hh * 2 + 6, -(hh * 2 + 6) } do
					local cz = z0 + dz
					local free = dz ~= nm.dz and not onBadge(badges, x0, cz, half, hh) and not onBadge(minor, x0, cz, half, hh)
					if free then
						for _, other in S.names do
							local r = other.rect
							if other ~= nm and r and x0 - half < r[2] and x0 + half > r[1] and cz - hh < r[4] and cz + hh > r[3] then
								free = false
								break
							end
						end
					end
					if free then
						nm.dz = dz
						nm.word.Position = canvasPos(nm.pos.X, nm.pos.Z, 0, dz)
						nm.rect = { x0 - half, x0 + half, cz - hh, cz + hh }
						break
					end
				end
			end
		end
	end
end
""",
    ],
    [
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
        """	-- (MAP BADGES 2026-11-23, contract M2: a place UI/MinimapPOI made from data, a store or a thing to do, is a badge
	-- with its own icon, MinimapPOI.sizeOf across, under the standing badges)
	local d = MinimapPOI.sizeOf(p, lit, S.dM, S.dQ)
	local color = MinimapPOI.placeColor(p, lit)
	it = { id = p.id, kind = p.kind, pos = at, d = d, icon = p.icon, color = color, lit = lit, exact = typeof(p.at) == "Vector3", minor = p.minor }
	it.badge = MapIcons.badge(S.marks, d, p.icon, color, canvasPos(at.X, at.Z), if lit then nil else MinimapPOI.GREY_INK)
	it.badge.Name = "Place_" .. p.id
	it.badge.ZIndex = if p.minor then 11 elseif lit then 13 else 12
""",
    ],
]

import re
NAMES = re.findall(r"^DRAW\.(\w+) = function", read(os.path.join(MX, "tools", "m2_icons_block.lua")), re.M)
ICONS = [[old, new.replace("@NAMES@", ", ".join('"%s"' % n for n in NAMES) + ",")] for old, new in ICONS]
apply("MapIcons.lua", ICONS)
apply("MinimapPOI.lua", POI)
apply("WorldMap.lua", WORLD)
open(os.path.join(ST, "edits.json"), "wb").write(json.dumps(POI, indent=1).encode("ascii"))
print("edits.json: %d pairs" % len(POI))
