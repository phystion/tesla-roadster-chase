-- m2_check.luau (contract M2, 2026-11-23; after m1_check.luau): the icon badges for the stores and the things to do,
-- checked with NO Studio. The REAL modules run on the stand-ins of m2_env.luau: UI/UIKit, UI/MapIcons (staged),
-- UI/MapMarkers, UI/MinimapPOI (staged), UI/Minimap, UI/WorldMap (staged), UI/MapData, Shared/BankHeist,
-- Shared/Activities. Stand-ins: UI/MapLayers (the world's bounds from MapData; draws nothing), UI/MapRoadNames (places
-- nothing), UI/PanelHost (nothing open), Shared/CopView, Controllers/MissionController (no offers), the player
-- (attributes), Workspace.Map's folders. "pre" = today's scripts (fixes\stage_mapbadges2\pre: the plain points of M1).
-- Run: lune run m2_check.luau <project root> <stage root>
-- Parts: data, lit, icons, minimap, world, off (a place without the folders / rows / modules), names (pre against staged).
local process = require("@lune/process")
local fs = require("@lune/fs")
local roblox = require("@lune/roblox") :: any
local Env = require("./m2_env")

local ROOT, STAGE = process.args[1], process.args[2]
local Vector2, Vector3, UDim2, Color3 = roblox.Vector2, roblox.Vector3, roblox.UDim2, roblox.Color3

local pass, fails = 0, 0
local lines: { string } = {}
local part = "?"
local perPart: { [string]: { number } } = {}
local order: { string } = {}
local function begin(name: string)
	part = name
	perPart[name] = { 0, 0 }
	table.insert(order, name)
end
local function check(ok: any, what: string, info: any?)
	if ok then
		pass += 1
		perPart[part][1] += 1
	else
		fails += 1
		perPart[part][2] += 1
		table.insert(lines, "FAIL [" .. part .. "] " .. what .. (if info ~= nil then "  (" .. tostring(info) .. ")" else ""))
	end
end
local function note(s: string)
	table.insert(lines, "[" .. part .. "] " .. s)
end
local function near(a: number, b: number, tol: number): boolean
	return math.abs(a - b) <= tol
end
local function sameColor(a: any, b: any): boolean
	return a ~= nil and near(a.R, b.R, 0.004) and near(a.G, b.G, 0.004) and near(a.B, b.B, 0.004)
end
local function count(t: any): number
	local n = 0
	for _ in t do
		n += 1
	end
	return n
end

local BANK_COLOR = Color3.fromRGB(60, 205, 115)
local STORE_COLOR = Color3.fromRGB(255, 146, 48)
local ACT_COLOR = Color3.fromRGB(224, 68, 210)
local GREY = Color3.fromRGB(112, 118, 128)
local GREY_INK = Color3.fromRGB(228, 231, 236)
local DARK_INK = Color3.fromRGB(16, 19, 24)
local WHITE = Color3.new(1, 1, 1)
local NEW_ICONS = { "store", "act_trial", "act_golf", "act_bowl", "act_pad", "act_updraft", "act_orbs", "act_labs" }

-- An environment. opts: variant "staged" | "pre"; folders (default true: every store's and place's folder stands);
-- noBank / noActs (the Shared module is not there); before(E) (runs before UI/MinimapPOI is first required)
local function makeEnv(opts: any): any
	opts = opts or {}
	local uiRoot = if opts.variant == "pre" then STAGE .. "/pre/src/Client/UI/" else STAGE .. "/src/Client/UI/"
	local shared: { [string]: any } = {
		CopView = { value = { shows = function()
			return true
		end } },
	}
	if not opts.noBank then
		shared.BankHeist = "src/Shared/BankHeist.lua"
	end
	if not opts.noActs then
		shared.Activities = "src/Shared/Activities.lua"
	end
	local E = Env.new({
		root = ROOT,
		ui = {
			UIKit = "src/Client/UI/UIKit.lua",
			MapIcons = uiRoot .. "MapIcons.lua",
			MapMarkers = "src/Client/UI/MapMarkers.lua",
			MinimapPOI = uiRoot .. "MinimapPOI.lua",
			Minimap = "src/Client/UI/Minimap.lua",
			WorldMap = uiRoot .. "WorldMap.lua",
			MapData = "src/Client/UI/MapData.lua",
			PanelHost = { value = {
				current = function()
					return nil
				end,
				cursorAt = function() end,
				cursorOff = function() end,
			} },
		},
		shared = shared,
		controllers = {
			MissionController = { value = {
				offers = function()
					return {}
				end,
				state = function()
					return { done = {} }
				end,
			} },
		},
	})
	local MapData = E.ui("MapData")
	local b = MapData.bounds
	E.module(E.uiFolder, "MapLayers", { value = {
		C = { land = Color3.fromRGB(34, 47, 39) },
		world = function()
			return b[1], b[2], b[3], b[4]
		end,
		new = function()
			return {
				show = function()
					return false
				end,
				zoom = function() end,
				destroy = function() end,
			}
		end,
	} })
	E.module(E.uiFolder, "MapRoadNames", { value = {
		new = function()
			return { shown = 0, pool = {}, show = function() end, destroy = function() end }
		end,
	} })
	E.bounds = b
	E.BH = if opts.noBank then nil else E.shared("BankHeist")
	E.AC = if opts.noActs then nil else E.shared("Activities")
	if opts.folders ~= false then
		E.folder("Map")
		if E.BH then
			for _, row in E.BH.Places do
				if row.kind == "store" then
					E.folder("Map", "Stores", row.id)
				end
			end
		end
		if E.AC then
			E.folder("Map", "MXLand", "Activities", "LABS")
			for _, row in E.AC.Places do
				E.folder("Map", "MXLand", "Activities", row.id)
			end
		end
	end
	if opts.before then
		opts.before(E)
	end
	E.POI = E.ui("MinimapPOI")
	return E
end

local function rowsById(POI: any): { [string]: any }
	local out = {}
	for _, p in POI.PLACES do
		out[p.id] = p
	end
	return out
end

local function faceColor(badge: any): any
	local f = badge:FindFirstChild("Face")
	return if f then f.BackgroundColor3 else nil
end

-- the ink of a badge's icon: the colour of its first filled piece (or stroke)
local function inkOf(badge: any, icon: string): any
	local f = badge:FindFirstChild("Face")
	local h = f and f:FindFirstChild("Icon_" .. icon)
	if not h then
		return nil
	end
	for _, c in h:GetDescendants() do
		if c.ClassName == "Frame" and c:GetAttribute("Icon") then
			return c.BackgroundColor3
		elseif c.ClassName == "UIStroke" and c:GetAttribute("IconStroke") then
			return c.Color
		end
	end
	return nil
end

-- Is this thing a badge in the format of the standing ones (UI/MapIcons.badge): a holder d x d with Shadow, Lip and
-- Face (round, in `color`, lit from the top, a rim a darker shade of it centred on the edge) and on the Face the icon
-- `icon`, 0.66 d across, in `ink`?
local function isBadge(b: any, d: number, color: any, icon: string, ink: any): (boolean, string)
	if not (b.Size.X.Offset == d and b.Size.Y.Offset == d and b.Size.X.Scale == 0 and b.AnchorPoint.X == 0.5 and b.AnchorPoint.Y == 0.5) then
		return false, "size " .. tostring(b.Size)
	end
	local names = {}
	for _, c in b:GetChildren() do
		if c.Name ~= "Hit" then -- (UI/WorldMap's own tap area over a place's badge, as on a bank's)
			table.insert(names, c.Name)
		end
	end
	table.sort(names)
	if table.concat(names, ",") ~= "Face,Lip,Shadow" then
		return false, "children " .. table.concat(names, ",")
	end
	local face = b.Face
	local cr, st, gr = face:FindFirstChildOfClass("UICorner"), face:FindFirstChildOfClass("UIStroke"), face:FindFirstChildOfClass("UIGradient")
	if not (cr and cr.CornerRadius.Scale == 1) then
		return false, "not round"
	end
	if not sameColor(face.BackgroundColor3, color) or face.BackgroundTransparency ~= 0 then
		return false, "fill"
	end
	if not (st and sameColor(st.Color, Color3.new(color.R * 0.5, color.G * 0.5, color.B * 0.5)) and tostring(st.BorderStrokePosition) == "Enum.BorderStrokePosition.Center"
		and near(st.Thickness, math.max(1, d * 0.06), 1e-6)) then
		return false, "rim"
	end
	if not gr then
		return false, "no top light"
	end
	if not sameColor(b.Lip.BackgroundColor3, Color3.new(color.R * 0.42, color.G * 0.42, color.B * 0.42)) then
		return false, "lip"
	end
	local h = face:FindFirstChild("Icon_" .. icon)
	if not h then
		local got = {}
		for _, c in face:GetChildren() do
			if string.sub(c.Name, 1, 5) == "Icon_" then
				table.insert(got, c.Name)
			end
		end
		return false, "icon " .. table.concat(got, ",")
	end
	if h.Size.X.Offset ~= math.floor(d * 0.66 + 0.5) then
		return false, "icon size " .. h.Size.X.Offset
	end
	if #h:GetChildren() == 0 then
		return false, "empty icon"
	end
	if not sameColor(inkOf(b, icon), ink) then
		return false, "ink " .. tostring(inkOf(b, icon))
	end
	for _, c in b:GetDescendants() do
		if c.ClassName == "TextLabel" or c.ClassName == "ImageLabel" or c.ClassName == "ImageButton" then
			return false, "has a " .. c.ClassName
		end
	end
	return true, ""
end

-- the minimap, mounted on the real UI/Minimap
local function mountMini(E: any, phone: boolean, here: any): any
	local Minimap = E.ui("Minimap")
	local gui = E.screen(1280, 720, "Mini")
	local ui = Env.fakeUI(phone)
	local mm = Minimap.new(ui, gui, 190, UDim2.fromOffset(40, 40), Vector2.new(0, 0))
	mm.debugPose = { here, Vector3.new(0, 0, -1) }
	local m = E.POI.mountOn(ui, mm)
	mm:update(0)
	return { mm = mm, m = m, ui = ui, gui = gui }
end
local function goTo(M: any, pos: any)
	M.mm.debugPose = { pos, Vector3.new(0, 0, -1) }
	M.mm:update(0)
end
-- a badge's middle, px from the window's middle
local function offOf(M: any, badge: any): (number, number)
	local w = M.mm.window
	local c = w.AbsolutePosition + w.AbsoluteSize / 2
	local p = badge.AbsolutePosition + badge.AbsoluteSize / 2
	return p.X - c.X, p.Y - c.Y
end

-- what the data says there must be: { id = { at, color, kind, icon, ink, ready, mission, name } }
local function wanted(E: any): ({ [string]: any }, number, number)
	local want: { [string]: any } = {}
	local stores, acts = 0, 0
	for _, row in E.BH.Places do
		if row.kind == "store" then
			stores += 1
			want["Store_" .. row.id] = { at = row.mark, color = STORE_COLOR, kind = "store", icon = "store", ink = DARK_INK, ready = row.readyAttr, mission = row.mission, name = row.name }
		end
	end
	local sum, n = Vector3.new(0, 0, 0), 0
	for _, row in E.AC.Places do
		local p = row.start.p
		local at = Vector3.new(p[1], p[2], p[3])
		if string.sub(row.id, 1, 5) == "LABS_" then
			sum += at
			n += 1
		else
			acts += 1
			want["Act_" .. row.id] = { at = at, color = ACT_COLOR, kind = "activity", icon = "act_" .. row.kind, ink = WHITE, name = row.name }
		end
	end
	if n > 0 then
		acts += 1
		want.Act_LABS = { at = sum / n, color = ACT_COLOR, kind = "activity", icon = "act_labs", ink = WHITE, name = "ROADSTER LABS" }
	end
	return want, stores, acts
end

---------------------------------------------------------------------------------------------------------------------
begin("data")
do
	local E = makeEnv({})
	local POI, MapIcons = E.POI, E.ui("MapIcons")
	local rows = rowsById(POI)
	local want, nStores, nActs = wanted(E)
	check(nStores == 9, "the data has 9 stores", nStores)
	check(nActs == 22, "the data gives 22 things-to-do badges (25 places, the LABS' four as one)", nActs)
	check(#E.AC.Places == 25, "Activities.Places has 25 rows", #E.AC.Places)
	check(#POI.PLACES == 7 + 9 + 22, "PLACES: the 7 standing rows + 9 stores + 22 things to do", #POI.PLACES)
	check(POI.Marks.store == true and POI.Marks.activity == true, "Marks has store and activity on")
	check(sameColor(POI.STORE_COLOR, STORE_COLOR) and sameColor(POI.ACTIVITY_COLOR, ACT_COLOR), "the two colours")
	check(POI.point == nil and POI.pointSize == nil and POI.POINT == nil, "the plain point is gone from UI/MinimapPOI (point, pointSize, POINT)")
	local byIcon: { [string]: number } = {}
	for id, w in want do
		local p = rows[id]
		check(p ~= nil, id .. ": a row")
		if p then
			check(p.kind == w.kind, id .. ": kind " .. w.kind, p.kind)
			check(E.typeof(p.at) == "Vector3" and (p.at - w.at).Magnitude < 1e-4, id .. ": at = the data's own spot", tostring(p.at) .. " vs " .. tostring(w.at))
			check(p.icon == w.icon and p.point == nil, id .. ": its icon by its kind in the data (" .. w.icon .. "), no point", tostring(p.icon))
			check(MapIcons.has(p.icon), id .. ": UI/MapIcons draws that icon", tostring(p.icon))
			check(p.minor == true, id .. ": minor (under the standing badges; no name is hidden for it)")
			check(sameColor(p.color, w.color), id .. ": its colour")
			check(p.name == w.name, id .. ": its name from the data", p.name)
			check(type(p.stands) == "table", id .. ": made from data (stands)")
			if w.kind == "store" then
				check(p.ready == w.ready and p.mission == w.mission, id .. ": its own ready attribute and quest", tostring(p.ready) .. " / " .. tostring(p.mission))
				check(p.ready == "BankReadyAt_" .. string.sub(id, 7) and p.mission == "bankjob_" .. string.sub(id, 7), id .. ": named as BankHeist names them")
			else
				check(p.ready == nil and p.mission == nil, id .. ": no wait")
			end
			byIcon[p.icon] = (byIcon[p.icon] or 0) + 1
		end
	end
	local parts = {}
	for _, name in NEW_ICONS do
		table.insert(parts, name .. " " .. (byIcon[name] or 0))
	end
	note("badges by icon: " .. table.concat(parts, ", "))
	check(byIcon.store == 9 and byIcon.act_trial == 4 and byIcon.act_golf == 1 and byIcon.act_bowl == 1 and byIcon.act_pad == 10 and byIcon.act_updraft == 5 and byIcon.act_labs == 1
		and byIcon.act_orbs == nil, "9 carts, 4 flags, 1 golf, 1 bowling, 10 jump pads, 5 turbines, 1 flask; no badge of the kind orbs (it is inside the LABS)")
	-- one icon per kind that exists in Shared/Activities.Kinds, none for a kind that does not
	local kinds = {}
	for kind in E.AC.Kinds do
		table.insert(kinds, kind)
		check(MapIcons.has("act_" .. kind), "Activities.Kinds." .. kind .. " has its icon act_" .. kind)
	end
	check(#kinds == 6, "Activities.Kinds has 6 kinds", #kinds)
	for _, name in MapIcons.NAMES do
		if string.sub(name, 1, 4) == "act_" and name ~= "act_labs" then
			check(E.AC.Kinds[string.sub(name, 5)] ~= nil, "icon " .. name .. " is a kind that exists")
		end
	end
	for _, row in E.AC.Places do
		check(E.AC.Kinds[row.kind] ~= nil, row.id .. ": its kind " .. tostring(row.kind) .. " is in Activities.Kinds")
	end
	-- the LABS: one badge, none for its machines, within 600 studs of each
	local labs = rows.Act_LABS
	for _, row in E.AC.Places do
		if string.sub(row.id, 1, 5) == "LABS_" then
			check(rows["Act_" .. row.id] == nil, row.id .. ": no badge of its own")
			local p = row.start.p
			local d = (Vector3.new(p[1], 0, p[3]) - Vector3.new(labs.at.X, 0, labs.at.Z)).Magnitude
			check(d < 600, row.id .. ": within 600 studs of the LABS badge", d)
		end
	end
	check(#labs.standsAny == 4, "the LABS badge stands on any of its four machines' folders", #labs.standsAny)
	-- against today's module: the 7 standing rows field for field; the 31 data rows the same but for the badge fields
	local Epre = makeEnv({ variant = "pre" })
	local pre = Epre.POI.PLACES
	check(#pre == 38, "pre (today): 38 rows", #pre)
	local FIELDS = { "id", "kind", "icon", "anchor", "at", "color", "ready", "mission", "point", "minor", "stands", "standsAny", "name" }
	for i = 1, 7 do
		local q = pre[i]
		local p = POI.PLACES[i]
		check(p ~= nil and p.id == q.id, "row " .. i .. " is still " .. q.id, p and p.id)
		if p and p.id == q.id then
			local diff = {}
			for _, f in FIELDS do
				if p[f] ~= q[f] then
					table.insert(diff, f)
				end
			end
			check(#diff == 0 and count(p) == count(q) and p.minor == nil, q.id .. ": every field as before", table.concat(diff, ","))
		end
	end
	for i = 8, #pre do
		local q, p = pre[i], POI.PLACES[i]
		local ok = p ~= nil and p.id == q.id and p.kind == q.kind and p.at == q.at and p.ready == q.ready and p.mission == q.mission and p.name == q.name
			and table.concat(p.stands, "/") == table.concat(q.stands, "/") and q.point == true and q.icon == nil
		check(ok, "row " .. i .. " (" .. q.id .. "): the same place, spot, clock and folder as today's point", p and p.id)
	end
	-- no store's or place's numbers are written in the staged file
	local src = fs.readFile(STAGE .. "/src/Client/UI/MinimapPOI.lua")
	local written = 0
	for id, w in want do
		for _, v in { w.at.X, w.at.Z } do
			local s1, s2 = string.format("%.2f", v), string.format("%.1f", v)
			if math.abs(v) > 50 and (string.find(src, s1, 1, true) or string.find(src, s2 .. ",", 1, true) or string.find(src, tostring(math.floor(v)) .. ",", 1, true)) then
				written += 1
				note("a number of " .. id .. " stands in the file: " .. s1)
			end
		end
	end
	check(written == 0, "no store's or place's position is written in UI/MinimapPOI (all from data)", written)
	local wsrc = fs.readFile(STAGE .. "/src/Client/UI/WorldMap.lua")
	check(not string.find(wsrc, "Store_", 1, true) and not string.find(wsrc, "Act_", 1, true) and not string.find(wsrc, "act_", 1, true), "UI/WorldMap names no store, place or icon")
	check(not string.find(src, "%.point[^%w_]") and not string.find(wsrc, "%.point[^%w_]") and not string.find(src, "point = true", 1, true), "neither staged script reads or sets `point` any more")
	-- a row added to the data shows by itself: a pretend store, a pretend pad, a place of a kind with no icon
	local E2 = makeEnv({ before = function(E: any)
		local BH = E.shared("BankHeist")
		BH.add({ id = "zz1", kind = "store", name = "TEST SHOP", path = { "Map", "Stores", "zz1", "Store", "Heist", "Origin" }, course = "minimart", mark = Vector3.new(111, 1.1, 222) })
		E.folder("Map", "Stores", "zz1")
		table.insert(E.shared("Activities").Places, { id = "ZZ_NEW", kind = "pad", name = "NEW PAD", start = { p = { 5, 6, 7 } } })
		E.folder("Map", "MXLand", "Activities", "ZZ_NEW")
		table.insert(E.shared("Activities").Places, { id = "ZZ_ODD", kind = "kart", name = "NEW KIND", start = { p = { 900, 6, 7 } } })
		E.folder("Map", "MXLand", "Activities", "ZZ_ODD")
	end })
	local r2 = rowsById(E2.POI)
	check(r2.Store_zz1 ~= nil and (r2.Store_zz1.at - Vector3.new(111, 1.1, 222)).Magnitude == 0 and r2.Store_zz1.ready == "BankReadyAt_zz1" and r2.Store_zz1.icon == "store",
		"a store row added to BankHeist.Places gets its store badge with no edit here")
	check(r2.Act_ZZ_NEW ~= nil and (r2.Act_ZZ_NEW.at - Vector3.new(5, 6, 7)).Magnitude == 0 and r2.Act_ZZ_NEW.icon == "act_pad", "a pad row added to Activities.Places gets its jump-pad badge with no edit here")
	check(r2.Act_ZZ_ODD ~= nil and r2.Act_ZZ_ODD.icon == "act_kart" and not E2.ui("MapIcons").has("act_kart"), "a row of a kind with no icon is made all the same (icon act_kart: none drawn yet)")
	check(#E2.POI.PLACES == 41 and #E2.POI.places() == 41, "... 41 rows then, all standing", #E2.POI.PLACES)
	do
		local M2 = mountMini(E2, false, Vector3.new(900, 0, 7))
		local it = M2.m.places.Act_ZZ_ODD
		local face = it and it.badge and it.badge:FindFirstChild("Face")
		local h = face and face:FindFirstChild("Icon_act_kart")
		check(h ~= nil and #h:GetChildren() == 1 and sameColor(faceColor(it.badge), ACT_COLOR), "... and is drawn as a badge with the plain dot (UI/MapIcons' rule for a name it does not know), no error")
	end
	check(#E.warnings == 0 and #Epre.warnings == 0 and #E2.warnings == 0, "no warnings", table.concat(E.warnings, " | "))
	-- how near they stand to each other (the minimap's window reaches 460 studs each way on a PC, 380 on a phone)
	local nn, nnWho, ns, nsWho = math.huge, "", math.huge, ""
	for i, p in POI.PLACES do
		for j, q in POI.PLACES do
			if j > i and p.at and q.at and (p.minor or q.minor) then
				local dd = (Vector3.new(p.at.X, 0, p.at.Z) - Vector3.new(q.at.X, 0, q.at.Z)).Magnitude
				if p.minor and q.minor then
					if dd < nn then
						nn, nnWho = dd, p.id .. " / " .. q.id
					end
				elseif dd < ns then
					ns, nsWho = dd, p.id .. " / " .. q.id
				end
			end
		end
	end
	check(nn > 460, "no two of the 31 new badges stand within 460 studs of each other", nn)
	note(string.format("the nearest two new badges: %d studs (%s); the nearest new badge to a standing one: %d studs (%s)", nn, nnWho, ns, nsWho))
	note(string.format("PLACES %d rows: 7 standing + %d stores + %d things to do", #POI.PLACES, nStores, nActs))
end

---------------------------------------------------------------------------------------------------------------------
begin("lit")
do
	local E = makeEnv({})
	local POI = E.POI
	local rows = rowsById(POI)
	local fired = 0
	POI.LitChanged:Connect(function()
		fired += 1
	end)
	local stores = {}
	for id, p in rows do
		if p.kind == "store" then
			table.insert(stores, p)
		end
	end
	table.sort(stores, function(a, b)
		return a.id < b.id
	end)
	for i, p in stores do
		check(POI.placeLit(p) == true, p.id .. ": lit when nothing is set")
		check(sameColor(POI.placeColor(p, true), STORE_COLOR) and sameColor(POI.placeColor(p, false), GREY), p.id .. ": its colour lit, grey quiet")
		local f0 = fired
		E.player:SetAttribute(p.ready, E.now + 600)
		check(fired == f0 + 1, p.id .. ": its attribute tells both maps (LitChanged once)", fired - f0)
		check(POI.placeLit(p) == false, p.id .. ": grey while its 10-minute wait runs")
		local other = stores[i % #stores + 1]
		check(POI.placeLit(other) == true, p.id .. ": another store stays lit meanwhile (its own clock)")
		E.player:SetAttribute(p.ready, E.now - 5)
		check(POI.placeLit(p) == true, p.id .. ": lit once the time is past")
		E.player:SetAttribute(p.ready, nil)
		check(POI.placeLit(p) == true, p.id .. ": lit when the server clears it")
		E.player:SetAttribute("MissionId", p.mission)
		check(POI.placeLit(p) == false, p.id .. ": grey during its own getaway (MissionId " .. p.mission .. ")")
		check(POI.placeLit(other) == true, p.id .. ": another store lit during it")
		E.player:SetAttribute("MissionId", nil)
	end
	-- the things to do: always lit
	E.player:SetAttribute("MissionId", "bankjob")
	E.player:SetAttribute("BankReadyAt", E.now + 600)
	for id, p in rows do
		if p.kind == "activity" then
			check(POI.placeLit(p) == true and sameColor(POI.placeColor(p, true), ACT_COLOR), id .. ": always lit, in the things-to-do colour")
		end
	end
	-- the banks: as before
	check(POI.placeLit(rows.Bank) == false, "Downtown's bank grey during its wait / getaway (as before)")
	check(POI.placeLit(rows.BankJackpot) == true, "Jackpot's bank lit meanwhile (as before)")
	E.player:SetAttribute("MissionId", nil)
	E.player:SetAttribute("BankReadyAt", nil)
	check(POI.placeLit(rows.Bank) == true, "Downtown's bank lit again")
	local f1 = fired
	E.player:SetAttribute("BankReadyAt", E.now + 5)
	check(fired == f1 + 1, "Downtown's attribute fires LitChanged once (as before)", fired - f1)
	E.player:SetAttribute("BankReadyAt", nil)
	local f2 = fired
	E.player:SetAttribute("BankReadyAt_neon", E.now + 5)
	check(fired == f2 + 1 and POI.placeLit(rows.BankNeon) == false, "Neon Harbor's bank on its own attribute (as before)")
	E.player:SetAttribute("BankReadyAt_neon", nil)
	check(POI.placeLit(rows.Home) == false and POI.placeLit(rows.Garage) == false, "Home and the garage quiet (as before)")
	-- the size rule: the standing badges' own (lit dM, grey dQ); STEP = 1
	check(POI.STEP == 1, "STEP is 1: a data-made badge is the size of a standing one", POI.STEP)
	for _, s in { { 18, 15 }, { 17, 14 }, { 22, 18 }, { 19, 16 } } do
		local dM, dQ = s[1], s[2]
		check(POI.sizeOf(rows.Store_coral1, true, dM, dQ) == dM and POI.sizeOf(rows.Store_coral1, false, dM, dQ) == dQ and POI.sizeOf(rows.Act_LABS, true, dM, dQ) == dM
			and POI.sizeOf(rows.Bank, true, dM, dQ) == dM and POI.sizeOf(rows.Bank, false, dM, dQ) == dQ and POI.sizeOf(rows.Home, false, dM, dQ) == dQ,
			"sizeOf at a map's " .. dM .. " / " .. dQ .. ": a store and a thing to do as a bank (lit " .. dM .. ", grey " .. dQ .. ")")
	end
	POI.STEP = 0.9
	check(POI.sizeOf(rows.Store_coral1, true, 22, 18) == 20 and POI.sizeOf(rows.Bank, true, 22, 18) == 22, "STEP 0.9 would draw the data-made ones 20 of 22 and leave a bank's alone")
	POI.STEP = 1
	check(#E.warnings == 0, "no warnings", table.concat(E.warnings, " | "))
end

---------------------------------------------------------------------------------------------------------------------
begin("icons")
do
	local E = makeEnv({})
	local POI, MapIcons = E.POI, E.ui("MapIcons")
	local Epre = makeEnv({ variant = "pre" })
	local MapIconsPre = Epre.ui("MapIcons")
	local screen = E.screen(4000, 4000, "Icons")
	local screenPre = Epre.screen(4000, 4000, "Icons")
	check(#MapIcons.NAMES == #MapIconsPre.NAMES + 8, "UI/MapIcons has 8 more icons than today's", #MapIcons.NAMES - #MapIconsPre.NAMES)
	for i, name in MapIconsPre.NAMES do
		check(MapIcons.NAMES[i] == name, "NAMES[" .. i .. "] is still " .. name)
	end
	-- a signature of everything an icon draws: every piece's class, place, size, turn, corner, colour, stroke, gradient
	local function sig(top: any): string
		local out = {}
		for _, c in top:GetDescendants() do
			local s = c.ClassName
			if c.ClassName == "Frame" then
				s ..= string.format("|%.4f,%.4f|%.4f,%.4f|%.2f|%s|%.2f", c.Position.X.Scale, c.Position.Y.Scale, c.Size.X.Scale, c.Size.Y.Scale, c.Rotation, tostring(c.BackgroundColor3), c.BackgroundTransparency)
			elseif c.ClassName == "UIStroke" then
				s ..= "|" .. tostring(c.Thickness) .. "|" .. tostring(c.Color)
			elseif c.ClassName == "UICorner" then
				s ..= "|" .. tostring(c.CornerRadius)
			elseif c.ClassName == "UIGradient" then
				s ..= "|" .. tostring(c.Rotation)
			end
			table.insert(out, s)
		end
		return table.concat(out, ";")
	end
	-- every icon today's module has is drawn exactly as today (the new block touches none of them)
	local same = 0
	for _, name in MapIconsPre.NAMES do
		for _, s in { 12, 15, 24, 40 } do
			local a = MapIcons.draw(name, screen, s, WHITE, UDim2.fromOffset(100, 100))
			local b = MapIconsPre.draw(name, screenPre, s, WHITE, UDim2.fromOffset(100, 100))
			if sig(a) == sig(b) and #a:GetDescendants() > 0 then
				same += 1
			else
				check(false, "icon " .. name .. " at " .. s .. " is drawn as today")
			end
			a:Destroy()
			b:Destroy()
		end
	end
	check(same == #MapIconsPre.NAMES * 4, "all " .. #MapIconsPre.NAMES .. " standing icons are drawn piece for piece as today (4 sizes each)", same)
	-- the new ones
	local sigs: { [string]: string } = {}
	for _, name in NEW_ICONS do
		check(MapIcons.has(name) and table.find(MapIcons.NAMES, name) ~= nil and not MapIconsPre.has(name), "icon " .. name .. ": new, in NAMES")
		for _, s in { 9, 10, 11, 12, 13, 15, 24, 96 } do
			local ok, h = pcall(MapIcons.draw, name, screen, s, WHITE, UDim2.fromOffset(2000, 2000))
			check(ok, "icon " .. name .. " at " .. s .. ": draws", h)
			if not ok then
				continue
			end
			local pieces, bad, out, images = 0, 0, 0, 0
			local hx, hy = h.AbsolutePosition.X, h.AbsolutePosition.Y
			for _, c in h:GetDescendants() do
				if c.ClassName == "Frame" then
					local filled = c.BackgroundTransparency < 1
					local st = c:FindFirstChildOfClass("UIStroke")
					if filled or st then
						pieces += 1
						-- recoloured like any icon: a filled piece carries "Icon", an outline's stroke "IconStroke"
						if (filled and not c:GetAttribute("Icon")) or (st and not st:GetAttribute("IconStroke")) then
							bad += 1
						end
						-- its middle inside the icon's box
						local cx, cy = c.AbsolutePosition.X + c.AbsoluteSize.X / 2 - hx, c.AbsolutePosition.Y + c.AbsoluteSize.Y / 2 - hy
						if cx < 0 or cy < 0 or cx > s or cy > s then
							out += 1
						end
					end
				elseif c.ClassName == "TextLabel" or c.ClassName == "ImageLabel" then
					images += 1
				end
			end
			check(pieces >= 3 and pieces <= 16, "icon " .. name .. " at " .. s .. ": 3 .. 16 drawn pieces", pieces)
			check(bad == 0 and out == 0 and images == 0, "icon " .. name .. " at " .. s .. ": every piece recolours, sits in the box; no image, no text", bad .. "/" .. out .. "/" .. images)
			if s == 12 then
				sigs[name] = sig(h)
				note(string.format("icon %s: %d pieces, %d instances at 12 px", name, pieces, #h:GetDescendants()))
			end
			h:Destroy()
		end
	end
	for i, a in NEW_ICONS do
		for j, b in NEW_ICONS do
			if j > i then
				check(sigs[a] ~= sigs[b], "icons " .. a .. " and " .. b .. " are different drawings")
			end
		end
	end
	-- on a badge: the standing format, the right ink
	for _, spec in {
		{ "store", STORE_COLOR, nil, DARK_INK }, { "store", GREY, GREY_INK, GREY_INK }, { "act_trial", ACT_COLOR, nil, WHITE }, { "act_golf", ACT_COLOR, nil, WHITE },
		{ "act_bowl", ACT_COLOR, nil, WHITE }, { "act_pad", ACT_COLOR, nil, WHITE }, { "act_updraft", ACT_COLOR, nil, WHITE }, { "act_labs", ACT_COLOR, nil, WHITE },
		{ "bank", BANK_COLOR, nil, DARK_INK },
	} do
		for _, d in { 14, 15, 16, 17, 18, 19, 22 } do
			local b = MapIcons.badge(screen, d, spec[1], spec[2], UDim2.fromOffset(500, 500), spec[3])
			local ok, why = isBadge(b, d, spec[2], spec[1], spec[4])
			check(ok, "badge " .. spec[1] .. " at " .. d .. (if spec[3] then " (grey)" else "") .. ": the standing badge format, its icon 0.66 across, its ink", why)
			b:Destroy()
		end
	end
	-- a store badge and a bank badge of one size are the same thing but for colour and icon
	do
		local a = MapIcons.badge(screen, 18, "bank", BANK_COLOR)
		local b = MapIcons.badge(screen, 18, "store", STORE_COLOR)
		local function shape(x: any): string
			local out = {}
			for _, c in x:GetChildren() do
				table.insert(out, c.Name .. ":" .. tostring(c.Size) .. ":" .. tostring(c.Position))
			end
			table.sort(out)
			return table.concat(out, ";")
		end
		check(shape(a) == shape(b) and a.Face.Icon_bank.Size == b.Face.Icon_store.Size, "a store badge and a bank badge of one size: the same shadow, lip, disc and icon box")
		check(sameColor(inkOf(a, "bank"), DARK_INK) and sameColor(inkOf(b, "store"), DARK_INK), "dark ink on the bank's green and on the stores' orange")
	end
	check(#E.warnings == 0 and #Epre.warnings == 0, "no warnings", table.concat(E.warnings, " | "))
end

---------------------------------------------------------------------------------------------------------------------
begin("minimap")
do
	local E = makeEnv({})
	local POI = E.POI
	local rows = rowsById(POI)
	local want = wanted(E)
	local HERE = Vector3.new(-200, 0, 300) -- Downtown's south (the Mini Mart 70 studs off)
	local M = mountMini(E, false, HERE)
	local mm, m = M.mm, M.m
	check(#m.items == 38 and count(m.places) == 38, "minimap: 38 places (7 + 9 + 22)", #m.items)
	note(string.format("minimap: 38 badges; %d instances under the marks layer", #mm.marks:GetDescendants()))
	-- every new badge: go there -> on the map where it is, in its colour, its icon; go away -> gone, not pinned
	local range = mm.range
	local seen = 0
	for id, w in want do
		local it = m.places[id]
		check(it ~= nil and it.badge ~= nil, "minimap: " .. id .. " drawn")
		if not (it and it.badge) then
			continue
		end
		goTo(M, Vector3.new(w.at.X + 60, 0, w.at.Z - 40))
		seen += 1
		check(it.badge.Parent == mm.marks, "minimap: " .. id .. " rides the map (the canvas layer, not the rim's)")
		check(it.badge.Visible == true, "minimap: " .. id .. " shown near you")
		local ox, oz = offOf(M, it.badge)
		check(near(ox, -60 * mm.k, 1.01) and near(oz, 40 * mm.k, 1.01), "minimap: " .. id .. " on screen where its world spot is", string.format("%.1f,%.1f vs %.1f,%.1f", ox, oz, -60 * mm.k, 40 * mm.k))
		check(math.abs(ox) < mm.half and math.abs(oz) < mm.half, "minimap: " .. id .. " inside the window")
		local ok, why = isBadge(it.badge, 18, w.color, w.icon, w.ink)
		check(ok and it.d == 18, "minimap: " .. id .. " is a badge like a lit bank's (18 across) in its colour with " .. w.icon, why)
		check(it.pinned == nil and it.pointer == nil, "minimap: " .. id .. " has no rim arrow")
		-- 1,000 studs away (the window reaches 460): hidden, and where it would be is outside the window, not on its rim
		goTo(M, Vector3.new(w.at.X + 1000, 0, w.at.Z))
		check(it.badge.Visible == false, "minimap: " .. id .. " hidden 1,000 studs away")
		ox, oz = offOf(M, it.badge)
		check(math.abs(ox) > mm.half + 5 and it.badge.Parent == mm.marks, "minimap: " .. id .. " is not put on the rim (it stays on the map, off the window)", ox)
		-- just outside the window (60 studs past its 460 reach: a badge is 18 px = 92 studs across): on the canvas, wholly
		-- outside the window, which cuts it off (nearer, the window's edge cuts through it, as through a bank's badge)
		goTo(M, Vector3.new(w.at.X - range - 60, 0, w.at.Z))
		ox, oz = offOf(M, it.badge)
		check(ox - it.d / 2 - 1 > mm.half and mm.window.ClipsDescendants == true and it.badge:IsDescendantOf(mm.window),
			"minimap: " .. id .. " 60 studs past the window's reach lies wholly outside it (the window cuts it off)", ox)
	end
	check(seen == 31, "minimap: all 31 new badges checked", seen)
	local nothing = 0
	for _, g in mm.overlay:GetDescendants() do
		if string.sub(g.Name, 1, 4) == "POI_" then
			nothing += 1
		end
	end
	check(nothing == 0, "minimap: no place under the rim layer (the overlay)", nothing)
	-- how many show at once: at each new badge, the new badges whose middle is inside the window
	local most, mostAt, total = 0, "", 0
	for id, w in want do
		goTo(M, w.at)
		local n = 0
		for id2 in want do
			local it = m.places[id2]
			if it.badge and it.badge.Visible then
				local ox, oz = offOf(M, it.badge)
				if math.abs(ox) <= mm.half and math.abs(oz) <= mm.half then
					n += 1
				end
			end
		end
		total += n
		if n > most then
			most, mostAt = n, id
		end
	end
	check(most <= 2, "minimap: never more than 2 new badges in the window at once (standing at each of them)", most .. " at " .. mostAt)
	note(string.format("minimap: standing at each new badge, the new badges in the window: at most %d (at %s), %.2f on average", most, mostAt, total / 31))
	-- no new badge's disc touches another badge's on the minimap (PC: k units a stud)
	do
		local touch = 0
		for i, p in POI.PLACES do
			for j, q in POI.PLACES do
				if j > i and (p.minor or q.minor) and p.at and q.at then
					local dd = (Vector3.new(p.at.X, 0, p.at.Z) - Vector3.new(q.at.X, 0, q.at.Z)).Magnitude * mm.k
					if dd < 18 then
						touch += 1
						note("minimap: " .. p.id .. " and " .. q.id .. " touch (" .. string.format("%.1f", dd) .. " px apart)")
					end
				end
			end
		end
		check(touch == 0, "minimap: no new badge touches another place's badge (18 px discs)", touch)
	end
	-- a store lit / grey on the minimap by its attribute
	do
		local p = rows.Store_coral1
		goTo(M, p.at)
		local it = m.places.Store_coral1
		check(sameColor(faceColor(it.badge), STORE_COLOR), "minimap: the SURF SHOP's badge lit (ready)")
		E.player:SetAttribute(p.ready, E.now + 600)
		mm:update(0)
		it = m.places.Store_coral1
		local ok, why = isBadge(it.badge, 15, GREY, "store", GREY_INK)
		check(ok and it.d == 15 and it.badge.Visible and it.badge.ZIndex == 9, "minimap: the SURF SHOP's badge grey with grey ink, 15 across (a bank's grey size), while its wait runs", why)
		local act = m.places.Act_PAD_DUNEHOP
		E.player:SetAttribute(p.ready, nil)
		mm:update(0)
		it = m.places.Store_coral1
		check(it and sameColor(faceColor(it.badge), STORE_COLOR) and it.d == 18, "minimap: the SURF SHOP's badge lit again when the wait is over")
		check(m.places.Act_PAD_DUNEHOP == act, "minimap: a thing to do is not drawn again by a store's change")
		E.player:SetAttribute("MissionId", p.mission)
		POI.debugStateChanged() -- (in the game the module's own loop listens to MissionId: MinimapPOI's watch())
		mm:update(0)
		check(sameColor(faceColor(m.places.Store_coral1.badge), GREY), "minimap: the SURF SHOP's badge grey during its getaway")
		E.player:SetAttribute("MissionId", nil)
		POI.debugStateChanged()
		mm:update(0)
	end
	-- the standing badges did not change: Home, the garage, the five banks
	goTo(M, Vector3.new(-368.5, 0, 102))
	for _, id in { "Bank", "BankJackpot", "BankCoral", "BankNeon", "BankSummit" } do
		local it = m.places[id]
		local ok, why = isBadge(it.badge, 18, BANK_COLOR, "bank", DARK_INK)
		check(it and ok and it.d == 18 and it.badge.ZIndex == 12, "minimap: " .. id .. " a lit badge with the bank icon, 18 across, as before", why)
	end
	check(m.places.Home and sameColor(faceColor(m.places.Home.badge), GREY) and m.places.Home.d == 15 and m.places.Home.badge.Face:FindFirstChild("Icon_home") ~= nil, "minimap: Home grey and small with its icon, as before")
	check(m.places.Garage and m.places.Garage.badge.Face:FindFirstChild("Icon_garage") ~= nil and m.places.Garage.d == 15, "minimap: the garage as before")
	check(m.places.Store_downtown1.badge.ZIndex == 11 and m.places.Act_LABS.badge.ZIndex == 11, "minimap: a new badge draws under a lit standing badge")
	-- a quest person's marker standing on a new badge goes to its upper right (the rule for every place badge)
	do
		local MM = E.ui("MapMarkers")
		local p = rows.Store_neon1
		goTo(M, p.at)
		MM.set("npc_test", { pos = p.at + Vector3.new(4, 0, 3), icon = "talk", color = Color3.fromRGB(95, 227, 255), z = 2 })
		local mk = m.markers.npc_test
		check(mk ~= nil and mk.badge.Position.X.Offset > 0 and mk.badge.Position.Y.Offset < 0, "minimap: a person's marker on a store's badge sits at its upper right, so both show",
			mk and tostring(mk.badge.Position))
		MM.clear("npc_test")
	end
	-- a kind switched off, and on again
	POI.Marks.store = false
	POI.debugStateChanged()
	local left = 0
	for id in m.places do
		if string.sub(id, 1, 6) == "Store_" then
			left += 1
		end
	end
	check(left == 0 and #m.items == 29, "minimap: Marks.store = false takes the 9 stores away", left)
	POI.Marks.activity = false
	POI.debugStateChanged()
	check(#m.items == 7, "minimap: Marks.activity = false takes the 22 things to do away", #m.items)
	POI.Marks.store, POI.Marks.activity = true, true
	POI.debugStateChanged()
	check(#m.items == 38, "minimap: both on again: 38", #m.items)
	-- a place's folder goes from the map: its badge goes within 2 s (8 ticks of the module's own loop), and comes back
	POI.debugWatchStanding() -- (the loop's first look: what stands now)
	E.workspace.Map.Stores.coral1:Destroy()
	for _ = 1, 8 do
		POI.debugWatchStanding()
	end
	check(m.places.Store_coral1 == nil and #m.items == 37, "minimap: the SURF SHOP's folder gone -> its badge gone (the 2 s watch)", #m.items)
	E.folder("Map", "Stores", "coral1")
	for _ = 1, 8 do
		POI.debugWatchStanding()
	end
	check(m.places.Store_coral1 ~= nil and #m.items == 38, "minimap: ... back -> its badge back", #m.items)
	-- a phone
	local MP = mountMini(E, true, rows.Store_neon2.at)
	local itp = MP.m.places.Store_neon2
	local okp, whyp = isBadge(itp.badge, 17, STORE_COLOR, "store", DARK_INK)
	check(itp and okp and itp.d == 17 and itp.badge.Visible, "minimap (phone): a store badge 17 across (a lit bank's there)", whyp)
	check(MP.m.places.Act_LABS.d == 17 and MP.m.places.Bank.d == 17, "minimap (phone): a thing to do 17, a bank 17")
	check(#E.warnings == 0, "no warnings", table.concat(E.warnings, " | "))
end

---------------------------------------------------------------------------------------------------------------------
local function openWorld(E: any, cx: number, cz: number, k: number, phone: boolean?): (any, any, any)
	local WM = E.ui("WorldMap")
	WM.debugParent = E.coreGui
	WM.debugScreen = Vector2.new(1280, 720)
	WM.debugPose = { Vector3.new(cx, 0, cz), Vector3.new(0, 0, -1) }
	local S = WM.preview(Env.fakeUI(phone == true), { cx = cx, cz = cz, k = k })
	return WM, S, WM.debug
end

begin("world")
do
	local E = makeEnv({})
	local POI = E.POI
	local rows = rowsById(POI)
	local want = wanted(E)
	local MM = E.ui("MapMarkers")
	local WM, S, D = openWorld(E, -200, 300, 0.6)
	check(S ~= nil and D.state() == S, "world map: built on the real UI/WorldMap (staged)")
	check(#S.places == 38, "world map: all 38 places drawn wherever you are (7 + 9 + 22)", #S.places)
	check(S.dM == 22 and S.dQ == 18, "world map: a lit badge is 22 across, a grey one 18", S.dM)
	for id, w in want do
		local it = S.placeById[id]
		check(it ~= nil and table.find(S.places, it) ~= nil, "world map: " .. id .. " drawn")
		if not it then
			continue
		end
		local sx, sz = (w.at.X - S.X0) / S.W, (w.at.Z - S.Z0) / S.H
		check(near(it.badge.Position.X.Scale, sx, 1e-6) and near(it.badge.Position.Y.Scale, sz, 1e-6) and it.badge.Position.X.Offset == 0, "world map: " .. id .. " on its world spot (canvas)")
		local ok, why = isBadge(it.badge, 22, w.color, w.icon, w.ink)
		check(ok and it.d == 22 and it.minor == true, "world map: " .. id .. " is a badge like a lit bank's (22 across) in its colour with " .. w.icon, why)
		check(it.exact == true, "world map: " .. id .. " pings exact (it has its real height)")
		-- look at it; a tap on it is on it, and pings its spot
		S.view.cx, S.view.cz = w.at.X, w.at.Z
		D.apply()
		local px, pz = D.windowAt(w.at.X, w.at.Z)
		check(near(px, S.winW / 2, 0.01) and near(pz, S.winH / 2, 0.01), "world map: " .. id .. " in the window's middle when looked at")
		local hit = D.hitAt(px, pz)
		check(hit == it, "world map: a tap on " .. id .. " is on it", hit and hit.id)
		check(D.hitAt(px + 10, pz) == it and D.hitAt(px, pz - 10) == it, "world map: ... and at its rim still")
		MM.setWaypoint(nil)
		D.tap(px, pz)
		local wp, exact = MM.waypoint()
		check(wp ~= nil and (wp - w.at).Magnitude < 0.01 and exact == true, "world map: a tap on " .. id .. " pings its spot, exact", tostring(wp))
		MM.setWaypoint(nil)
	end
	-- hover / press look on a new badge (the badge's own: its Face goes lighter, back at rest)
	do
		local it = S.placeById.Act_TT_MUDLARK
		D.look(it, "hover", true)
		local c = faceColor(it.badge)
		check(c.G > ACT_COLOR.G + 0.1 and it.fxK and it.fxK > 1, "world map: a hovered badge brightens and grows (the badge's hover look)")
		D.look(it, "rest", true)
		check(sameColor(faceColor(it.badge), ACT_COLOR), "world map: ... and is itself again at rest")
	end
	-- a store lit / grey on the world map
	do
		local p = rows.Store_summit2
		E.player:SetAttribute(p.ready, E.now + 600)
		local it = S.placeById.Store_summit2
		local ok, why = isBadge(it.badge, 18, GREY, "store", GREY_INK)
		check(it and ok and it.d == 18 and it.badge.ZIndex == 11, "world map: the JEWELER's badge grey with grey ink, 18 across (a bank's grey size), while its wait runs", why)
		S.view.cx, S.view.cz = p.at.X, p.at.Z
		D.apply()
		local px, pz = D.windowAt(p.at.X, p.at.Z)
		check(D.hitAt(px, pz) == it, "world map: the grey JEWELER can still be tapped")
		E.player:SetAttribute(p.ready, nil)
		it = S.placeById.Store_summit2
		check(it and sameColor(faceColor(it.badge), STORE_COLOR) and it.d == 22, "world map: the JEWELER's badge lit again")
	end
	-- the banks, Home, the garage as before
	for _, id in { "Bank", "BankJackpot", "BankCoral", "BankNeon", "BankSummit" } do
		local it = S.placeById[id]
		local ok, why = isBadge(it.badge, 22, BANK_COLOR, "bank", DARK_INK)
		check(it and ok and it.d == 22 and it.badge.ZIndex == 13 and it.minor == nil, "world map: " .. id .. " a lit badge with the bank icon, 22 across, as before", why)
	end
	check(sameColor(faceColor(S.placeById.Home.badge), GREY) and sameColor(faceColor(S.placeById.Garage.badge), GREY) and S.placeById.Home.d == S.dQ and S.placeById.Home.badge.ZIndex == 12,
		"world map: Home and the garage grey, as before")
	check(S.placeById.Store_downtown1.badge.ZIndex == 11 and S.placeById.Act_LABS.badge.ZIndex == 11, "world map: a new badge draws under the standing badges")
	-- off and on
	POI.Marks.activity = false
	POI.debugStateChanged()
	check(#S.places == 16, "world map: Marks.activity = false: 16 places left", #S.places)
	do
		local w = want.Act_GOLF_UPLAND
		S.view.cx, S.view.cz = w.at.X, w.at.Z
		D.apply()
		local px, pz = D.windowAt(w.at.X, w.at.Z)
		local hit = D.hitAt(px, pz)
		check(hit == nil or hit.id ~= "Act_GOLF_UPLAND", "world map: a kind that is off can't be tapped")
	end
	POI.Marks.activity = true
	POI.debugStateChanged()
	check(#S.places == 38, "world map: on again: 38", #S.places)
	-- a folder gone
	POI.debugWatchStanding() -- (the loop's first look: what stands now)
	E.workspace.Map.MXLand.Activities.GOLF_UPLAND:Destroy()
	for _ = 1, 8 do
		POI.debugWatchStanding()
	end
	check(S.placeById.Act_GOLF_UPLAND == nil and #S.places == 37, "world map: CAR GOLF's folder gone -> its badge gone", #S.places)
	-- the LABS: one badge while any machine stands
	for _, id in { "LABS_MAGROLL", "LABS_ZEROG", "LABS_CANNON" } do
		E.workspace.Map.MXLand.Activities[id]:Destroy()
	end
	for _ = 1, 8 do
		POI.debugWatchStanding()
	end
	check(S.placeById.Act_LABS ~= nil, "world map: the LABS badge stays while one of its machines stands")
	E.workspace.Map.MXLand.Activities.LABS_HOLO:Destroy()
	for _ = 1, 8 do
		POI.debugWatchStanding()
	end
	check(S.placeById.Act_LABS == nil, "world map: ... and goes with the last of them")
	WM.debugDestroy()
	-- a phone: 19 across
	local E3 = makeEnv({})
	local WM3, S3 = openWorld(E3, -200, 300, 0.6, true)
	check(S3.dM == 19 and S3.placeById.Store_downtown1.d == 19 and S3.placeById.Act_LABS.d == 19, "world map (phone): a new badge 19 across (a lit bank's there)", S3.placeById.Store_downtown1.d)
	WM3.debugDestroy()
	check(#E.warnings == 0 and #E3.warnings == 0, "no warnings", table.concat(E.warnings, " | "))
end

---------------------------------------------------------------------------------------------------------------------
begin("off")
do
	-- a place file without Map.Stores and without Map.MXLand.Activities (the rows are in the data all the same)
	local E = makeEnv({ folders = false })
	check(#E.POI.PLACES == 38, "no folders: the rows are made (the data has them)", #E.POI.PLACES)
	check(#E.POI.places() == 7, "no folders: only the 7 standing places are drawn", #E.POI.places())
	local M = mountMini(E, false, Vector3.new(7532, 0, 5617))
	check(#M.m.items == 7, "no folders: the minimap has 7 places, standing on the SURF SHOP's spot", #M.m.items)
	local _, S = openWorld(E, 7532, 5617, 0.6)
	check(#S.places == 7, "no folders: the world map has 7 places", #S.places)
	check(#E.warnings == 0, "no folders: no warnings, no errors", table.concat(E.warnings, " | "))
	-- only Map.Stores missing; only the activities missing
	local E1 = makeEnv({ folders = false, before = function(E: any)
		E.folder("Map", "MXLand", "Activities", "LABS")
		for _, row in E.shared("Activities").Places do
			E.folder("Map", "MXLand", "Activities", row.id)
		end
	end })
	check(#E1.POI.places() == 7 + 22, "Map.Stores missing: no store badge, the 22 things to do stay", #E1.POI.places())
	local E2 = makeEnv({ folders = false, before = function(E: any)
		for _, row in E.shared("BankHeist").Places do
			if row.kind == "store" then
				E.folder("Map", "Stores", row.id)
			end
		end
		E.folder("Map", "MXLand")
	end })
	check(#E2.POI.places() == 7 + 9, "Map.MXLand.Activities missing: no thing-to-do badge, the 9 stores stay", #E2.POI.places())
	-- one place's folder missing
	local E3 = makeEnv({ before = function(E: any)
		E.workspace.Map.Stores.neon1:Destroy()
		E.workspace.Map.MXLand.Activities.UP_WINDFALL:Destroy()
	end })
	local r3 = {}
	for _, p in E3.POI.places() do
		r3[p.id] = true
	end
	check(#E3.POI.places() == 36 and not r3.Store_neon1 and not r3.Act_UP_WINDFALL and r3.Store_neon2 and r3.Act_UP_DUSTDEVIL, "one store's and one updraft's folder missing: those two badges only are gone", #E3.POI.places())
	-- no Workspace.Map at all
	local E4 = makeEnv({ folders = false })
	check(E4.workspace:FindFirstChild("Map") == nil and #E4.POI.places() == 7, "no Workspace.Map: 7 places, no error")
	-- a row missing from the data: the badge is not made (its folder standing alone makes nothing)
	local E5 = makeEnv({ before = function(E: any)
		local BH, AC = E.shared("BankHeist"), E.shared("Activities")
		for i, row in BH.Places do
			if row.id == "coral1" then
				table.remove(BH.Places, i)
				break
			end
		end
		for i, row in AC.Places do
			if row.id == "BOWL_ICE" then
				table.remove(AC.Places, i)
				break
			end
		end
		-- a row with no start, a row with no mark, a row with no kind: left out / made without an error
		table.insert(AC.Places, { id = "ODD_NOSTART", kind = "pad", name = "ODD" })
		table.insert(BH.Places, { id = "oddstore", kind = "store", name = "ODD", readyAttr = "x", mission = "y" })
		table.insert(AC.Places, { id = "ODD_NOKIND", name = "ODD", start = { p = { 1, 2, 3 } } })
	end })
	local r5 = rowsById(E5.POI)
	check(#E5.POI.PLACES == 37 and r5.Store_coral1 == nil and r5.Act_BOWL_ICE == nil and r5.Act_ODD_NOSTART == nil and r5.Store_oddstore == nil, "a row missing from the data (or without its spot): no badge, no error", #E5.POI.PLACES)
	check(r5.Act_ODD_NOKIND ~= nil and r5.Act_ODD_NOKIND.icon == "act_nil", "a row with no kind: made, its icon a name UI/MapIcons does not know (the plain dot)", r5.Act_ODD_NOKIND and r5.Act_ODD_NOKIND.icon)
	check(#E5.warnings == 0, "... no warnings", table.concat(E5.warnings, " | "))
	-- the Shared modules not there at all (another place's scripts): the module still loads, the 7 rows as written
	local E6 = makeEnv({ noBank = true, noActs = true })
	check(#E6.POI.PLACES == 7, "no Shared/BankHeist, no Shared/Activities: 7 rows as written", #E6.POI.PLACES)
	local r6 = rowsById(E6.POI)
	check(E6.POI.placeLit(r6.Bank) == true, "... and the bank's rule still runs")
	local M6 = mountMini(E6, false, Vector3.new(-200, 0, 300))
	check(#M6.m.items == 7 and #E6.warnings == 0, "... the minimap mounts with 7 places, no warnings", table.concat(E6.warnings, " | "))
	local E7 = makeEnv({ noActs = true })
	check(#E7.POI.PLACES == 16, "no Shared/Activities only: the 9 stores still", #E7.POI.PLACES)
end

---------------------------------------------------------------------------------------------------------------------
begin("names")
do
	-- The world map's district names, today (pre: the 31 are plain points no name gives way to) and staged, at the opening
	-- zoom and at the far zooms. Staged: no name is hidden or shown for a new badge; a shown name with one on its letters
	-- may change row (UI/WorldMap.placeNames' second pass), only to a row free of every badge and every other name.
	local ZOOMS = { 1, 1.5, 2, 3, 4, 6, 8 } -- x the whole-world zoom (kMin), then the opening zoom 0.6
	local function names(variant: string, folders: boolean): any
		local E = makeEnv({ variant = variant, folders = folders })
		local WM, S, D = openWorld(E, 500, -5800, 0.6)
		local res: any = { places = #S.places, total = #S.names, kMin = S.kMin, at = {}, geo = {} }
		local function snap(key: string)
			local t = {}
			local g: any = { k = S.view.k, names = {}, minor = {}, hard = {} }
			for _, nm in S.names do
				t[nm.id] = if nm.word.Visible then (nm.dz or 0) else false
				g.names[nm.id] = { x = nm.pos.X * S.view.k, z = nm.pos.Z * S.view.k, half = nm.half, hh = nm.hh, posDz = nm.word.Position.Y.Offset }
			end
			for _, it in S.places do
				table.insert(if it.minor or it.point then g.minor else g.hard, { it.pos.X * S.view.k, it.pos.Z * S.view.k, it.d / 2, it.id })
			end
			res.at[key] = t
			res.geo[key] = g
		end
		snap("open")
		for _, f in ZOOMS do
			S.view.k = S.kMin * f
			D.apply()
			snap("x" .. f)
		end
		WM.debugDestroy()
		return res
	end
	local function shownIn(t: any): number
		local n = 0
		for _, v in t do
			if v ~= false then
				n += 1
			end
		end
		return n
	end
	-- does a badge of `list` lie on the name's box at row dz (r = the badge's radius + pad)
	local function onBox(list: any, nm: any, dz: number, pad: number): boolean
		for _, b in list do
			local nx = math.clamp(b[1], nm.x - nm.half, nm.x + nm.half)
			local nz = math.clamp(b[2], nm.z + dz - nm.hh, nm.z + dz + nm.hh)
			if (b[1] - nx) ^ 2 + (b[2] - nz) ^ 2 < (b[3] + pad) ^ 2 then
				return true
			end
		end
		return false
	end
	local pre = names("pre", true)
	local now = names("staged", true)
	local bare = names("staged", false) -- the staged scripts in a place with no store / thing-to-do folder
	local preBare = names("pre", false)
	check(pre.places == 38 and now.places == 38 and bare.places == 7 and preBare.places == 7, "pre 38 places, staged 38, each without the folders 7", pre.places .. " / " .. now.places .. " / " .. bare.places)
	check(pre.total == now.total and pre.total == 19, "the same 19 district names exist", pre.total .. " / " .. now.total)
	local keys = { "open" }
	for _, f in ZOOMS do
		table.insert(keys, "x" .. f)
	end
	for _, key in keys do
		local a, b, c, c0 = pre.at[key], now.at[key], bare.at[key], preBare.at[key]
		local diff = 0
		for id, v in c0 do
			if c[id] ~= v or a[id] ~= v then
				diff += 1
			end
		end
		check(diff == 0, "zoom " .. key .. ": without the new badges every name is placed exactly as today's script places it (same spot, same row)", diff)
		local lost, gained, moved = {}, {}, {}
		for id, v in a do
			if v ~= false and b[id] == false then
				table.insert(lost, id)
			elseif v == false and b[id] ~= false then
				table.insert(gained, id)
			elseif v ~= b[id] then
				table.insert(moved, id)
			end
		end
		table.sort(moved)
		check(#lost == 0 and #gained == 0, "zoom " .. key .. ": with the 31 badges the same district names show as today (none hidden, none new)", table.concat(lost, ",") .. " / " .. table.concat(gained, ","))
		-- a moved name: on a row free of every badge and every other shown name, and it had a new badge on its letters
		local g = now.geo[key]
		local okMoves = true
		for _, id in moved do
			local nm = g.names[id]
			local dz = b[id]
			local free = not onBox(g.hard, nm, dz, 2) and not onBox(g.minor, nm, dz, 2) and onBox(g.minor, nm, a[id], 2) and nm.posDz == dz
			for id2, nm2 in g.names do
				if id2 ~= id and b[id2] ~= false then
					local dz2 = b[id2]
					if nm.x - nm.half < nm2.x + nm2.half and nm.x + nm.half > nm2.x - nm2.half and nm.z + dz - nm.hh < nm2.z + dz2 + nm2.hh and nm.z + dz + nm.hh > nm2.z + dz2 - nm2.hh then
						free = false
					end
				end
			end
			if not free then
				okMoves = false
				note("zoom " .. key .. ": " .. id .. " moved to a row that is not free")
			end
		end
		check(okMoves, "zoom " .. key .. ": each name that changed row had a new badge on its letters and now stands clear of every badge and name", table.concat(moved, ","))
		-- names with a new badge on their letters: as today's rows would leave them, and now
		local before, after = 0, 0
		for id, nm in g.names do
			if a[id] ~= false and onBox(g.minor, nm, a[id], 0) then
				before += 1
			end
			if b[id] ~= false and onBox(g.minor, nm, b[id], 0) then
				after += 1
			end
		end
		check(after <= before, "zoom " .. key .. ": no more names have a new badge on their letters than if no name moved", before .. " -> " .. after)
		note(string.format("zoom %s: district names shown today %d of %d, now %d; changed row: %s; with a new badge on its letters: %d if none moved, %d now", key, shownIn(a), pre.total, shownIn(b),
			if #moved > 0 then table.concat(moved, ", ") else "none", before, after))
	end
end

---------------------------------------------------------------------------------------------------------------------
print(string.format("m2_check: %d passed, %d failed", pass, fails))
for _, name in order do
	print(string.format("  %-8s %d passed, %d failed", name, perPart[name][1], perPart[name][2]))
end
for _, l in lines do
	print(l)
end
if fails > 0 then
	process.exit(1)
end
