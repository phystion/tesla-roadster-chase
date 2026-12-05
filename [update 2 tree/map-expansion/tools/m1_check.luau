-- m1_check.luau (contract M1 + its CHANGE of 2026-11-23, "just map points"): the map points for the stores and the things
-- to do, checked with NO Studio. After backups/2026-11-21-getup-radio-admin/tools/map_marks_check.lua (which needs
-- Studio's edit mode): the REAL modules run on the stand-ins of m1_env.luau: UI/UIKit, UI/MapIcons (today's src: it is
-- not changed), UI/MapMarkers, UI/MinimapPOI (staged), UI/Minimap, UI/WorldMap (staged), UI/MapData, Shared/BankHeist,
-- Shared/Activities. Stand-ins: UI/MapLayers (the world's bounds from MapData; draws nothing), UI/MapRoadNames (places
-- nothing), UI/PanelHost (nothing open), Shared/CopView, Controllers/MissionController (no offers), the player
-- (attributes), Workspace.Map's folders.
-- Run: lune run m1_check.luau <project root> <stage root>
-- Parts: data, lit, point, minimap, world, off (a place without the folders / rows / modules), same (pre against staged).
local process = require("@lune/process")
local fs = require("@lune/fs")
local roblox = require("@lune/roblox") :: any
local Env = require("./m1_env")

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
local STORE_COLOR = Color3.fromRGB(160, 220, 90)
local ACT_COLOR = Color3.fromRGB(240, 84, 226)
local GREY = Color3.fromRGB(112, 118, 128)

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
			MapIcons = "src/Client/UI/MapIcons.lua",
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

-- is this thing a plain point: a holder with one disc "Face" (full corner, a rim a darker shade of its fill), no icon
local function isPoint(b: any, d: number, color: any): (boolean, string)
	local kids = b:GetChildren()
	local face = b:FindFirstChild("Face")
	if not face then
		return false, "no Face"
	end
	for _, c in b:GetDescendants() do
		if string.sub(c.Name, 1, 5) == "Icon_" or c.ClassName == "TextLabel" or c.ClassName == "ImageLabel" then
			return false, "has " .. c.Name
		end
	end
	local frames = 0
	for _, c in kids do
		if c.ClassName == "Frame" then
			frames += 1
		end
	end
	if frames ~= 1 then
		return false, "frames " .. frames
	end
	local cr, st = face:FindFirstChildOfClass("UICorner"), face:FindFirstChildOfClass("UIStroke")
	if not (cr and cr.CornerRadius.Scale == 1) then
		return false, "not round"
	end
	if not (st and sameColor(st.Color, Color3.new(color.R * 0.5, color.G * 0.5, color.B * 0.5))) then
		return false, "rim colour"
	end
	if tostring(st.BorderStrokePosition) ~= "Enum.BorderStrokePosition.Center" or not near(st.Thickness, math.max(1.5, d * 0.16), 1e-6) then
		return false, "rim"
	end
	if not (b.Size.X.Offset == d and b.Size.Y.Offset == d and b.Size.X.Scale == 0) then
		return false, "size " .. tostring(b.Size)
	end
	if not sameColor(face.BackgroundColor3, color) or face.BackgroundTransparency ~= 0 then
		return false, "fill"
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

-- what the data says there must be: { id = { at, color, kind, ready, mission, name } }
local function wanted(E: any): ({ [string]: any }, number, number)
	local want: { [string]: any } = {}
	local stores, acts = 0, 0
	for _, row in E.BH.Places do
		if row.kind == "store" then
			stores += 1
			want["Store_" .. row.id] = { at = row.mark, color = STORE_COLOR, kind = "store", ready = row.readyAttr, mission = row.mission, name = row.name }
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
			want["Act_" .. row.id] = { at = at, color = ACT_COLOR, kind = "activity", name = row.name }
		end
	end
	if n > 0 then
		acts += 1
		want.Act_LABS = { at = sum / n, color = ACT_COLOR, kind = "activity", name = "ROADSTER LABS" }
	end
	return want, stores, acts
end

---------------------------------------------------------------------------------------------------------------------
begin("data")
do
	local E = makeEnv({})
	local POI = E.POI
	local rows = rowsById(POI)
	local want, nStores, nActs = wanted(E)
	check(nStores == 9, "the data has 9 stores", nStores)
	check(nActs == 22, "the data gives 22 things-to-do points (25 places, the LABS' four as one)", nActs)
	check(#E.AC.Places == 25, "Activities.Places has 25 rows", #E.AC.Places)
	check(#POI.PLACES == 7 + 9 + 22, "PLACES: the 7 standing rows + 9 stores + 22 things to do", #POI.PLACES)
	check(POI.Marks.store == true and POI.Marks.activity == true, "Marks has store and activity on")
	check(sameColor(POI.STORE_COLOR, STORE_COLOR) and sameColor(POI.ACTIVITY_COLOR, ACT_COLOR), "the two colours")
	for id, w in want do
		local p = rows[id]
		check(p ~= nil, id .. ": a row")
		if p then
			check(p.kind == w.kind, id .. ": kind " .. w.kind, p.kind)
			check(E.typeof(p.at) == "Vector3" and (p.at - w.at).Magnitude < 1e-4, id .. ": at = the data's own spot", tostring(p.at) .. " vs " .. tostring(w.at))
			check(p.point == true and p.icon == nil, id .. ": a point, no icon", tostring(p.icon))
			check(sameColor(p.color, w.color), id .. ": its colour")
			check(p.name == w.name, id .. ": its name from the data", p.name)
			check(type(p.stands) == "table", id .. ": made from data (stands)")
			if w.kind == "store" then
				check(p.ready == w.ready and p.mission == w.mission, id .. ": its own ready attribute and quest", tostring(p.ready) .. " / " .. tostring(p.mission))
				check(p.ready == "BankReadyAt_" .. string.sub(id, 7) and p.mission == "bankjob_" .. string.sub(id, 7), id .. ": named as BankHeist names them")
			else
				check(p.ready == nil and p.mission == nil, id .. ": no wait")
			end
		end
	end
	-- the LABS: one point, none for its machines, within 600 studs of each
	local labs = rows.Act_LABS
	for _, row in E.AC.Places do
		if string.sub(row.id, 1, 5) == "LABS_" then
			check(rows["Act_" .. row.id] == nil, row.id .. ": no point of its own")
			local p = row.start.p
			local d = (Vector3.new(p[1], 0, p[3]) - Vector3.new(labs.at.X, 0, labs.at.Z)).Magnitude
			check(d < 600, row.id .. ": within 600 studs of the LABS point", d)
		end
	end
	check(#labs.standsAny == 4, "the LABS point stands on any of its four machines' folders", #labs.standsAny)
	-- the 7 standing rows (Home, the garage, the five banks): every field as today's module has it
	local Epre = makeEnv({ variant = "pre" })
	local pre = Epre.POI.PLACES
	check(#pre == 7, "pre: 7 rows", #pre)
	local FIELDS = { "id", "kind", "icon", "anchor", "at", "color", "ready", "mission", "point", "stands", "name" }
	for i, q in pre do
		local p = POI.PLACES[i]
		check(p ~= nil and p.id == q.id, "row " .. i .. " is still " .. q.id, p and p.id)
		if p and p.id == q.id then
			local diff = {}
			for _, f in FIELDS do
				if p[f] ~= q[f] then
					table.insert(diff, f)
				end
			end
			check(#diff == 0 and count(p) == count(q), q.id .. ": every field as before", table.concat(diff, ","))
		end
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
	-- a row added to the data shows by itself: a pretend store, added before the module loads
	local E2 = makeEnv({ before = function(E: any)
		local BH = E.shared("BankHeist")
		BH.add({ id = "zz1", kind = "store", name = "TEST SHOP", path = { "Map", "Stores", "zz1", "Store", "Heist", "Origin" }, course = "minimart", mark = Vector3.new(111, 1.1, 222) })
		E.folder("Map", "Stores", "zz1")
		table.insert(E.shared("Activities").Places, { id = "ZZ_NEW", kind = "pad", name = "NEW PAD", start = { p = { 5, 6, 7 } } })
		E.folder("Map", "MXLand", "Activities", "ZZ_NEW")
	end })
	local r2 = rowsById(E2.POI)
	check(r2.Store_zz1 ~= nil and (r2.Store_zz1.at - Vector3.new(111, 1.1, 222)).Magnitude == 0 and r2.Store_zz1.ready == "BankReadyAt_zz1", "a store row added to BankHeist.Places gets its point with no edit here")
	check(r2.Act_ZZ_NEW ~= nil and (r2.Act_ZZ_NEW.at - Vector3.new(5, 6, 7)).Magnitude == 0, "a row added to Activities.Places gets its point with no edit here")
	check(#E2.POI.PLACES == 40 and #E2.POI.places() == 40, "... 40 rows then, all standing", #E2.POI.PLACES)
	check(#E.warnings == 0 and #Epre.warnings == 0 and #E2.warnings == 0, "no warnings", table.concat(E.warnings, " | "))
	-- how near the points stand to each other (the minimap's window reaches 460 studs each way on a PC, 380 on a phone)
	local nn, nnWho, ns, nsWho = math.huge, "", math.huge, ""
	for i, p in POI.PLACES do
		for j, q in POI.PLACES do
			if j > i and p.at and q.at and (p.point or q.point) then
				local dd = (Vector3.new(p.at.X, 0, p.at.Z) - Vector3.new(q.at.X, 0, q.at.Z)).Magnitude
				if p.point and q.point then
					if dd < nn then
						nn, nnWho = dd, p.id .. " / " .. q.id
					end
				elseif dd < ns then
					ns, nsWho = dd, p.id .. " / " .. q.id
				end
			end
		end
	end
	check(nn > 460, "no two of the 31 points stand within 460 studs of each other", nn)
	note(string.format("the nearest two points: %d studs (%s); the nearest point to a bank: %d studs (%s)", nn, nnWho, ns, nsWho))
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
	check(#E.warnings == 0, "no warnings", table.concat(E.warnings, " | "))
end

---------------------------------------------------------------------------------------------------------------------
begin("point")
do
	local E = makeEnv({})
	local POI, MapIcons = E.POI, E.ui("MapIcons")
	local screen = E.screen(2000, 2000, "Points")
	-- its size: half a lit badge
	check(POI.POINT == 0.5, "a point is half a lit badge across")
	check(POI.pointSize(18) == 9 and POI.pointSize(17) == 9, "minimap: a lit badge 18 (PC) / 17 (phone) -> a point 9", POI.pointSize(18) .. " / " .. POI.pointSize(17))
	check(POI.pointSize(22) == 11 and POI.pointSize(19) == 10, "world map: a lit badge 22 (PC) / 19 (phone) -> a point 11 / 10", POI.pointSize(22) .. " / " .. POI.pointSize(19))
	for _, spec in { { STORE_COLOR, "store" }, { ACT_COLOR, "thing to do" }, { GREY, "grey store" } } do
		for _, d in { 9, 10, 11, 40 } do
			local b = POI.point(screen, d, spec[1], UDim2.fromOffset(500, 500))
			local ok, why = isPoint(b, d, spec[1])
			check(ok, spec[2] .. " point at " .. d .. ": one disc, round, its rim a darker shade of its fill, centred on the edge, no icon, no text", why)
			check(b.AnchorPoint.X == 0.5 and b.AnchorPoint.Y == 0.5 and b.Position.X.Offset == 500, spec[2] .. " point at " .. d .. ": its middle on its spot")
			check(#b:GetDescendants() == 3, spec[2] .. " point at " .. d .. ": 3 instances under its holder (the disc, its corner, its rim)", #b:GetDescendants())
			b:Destroy()
		end
	end
	-- a bank badge beside it: unchanged (the real MapIcons, today's src)
	local bank = MapIcons.badge(screen, 18, "bank", BANK_COLOR)
	check(bank.Face:FindFirstChild("Icon_bank") ~= nil, "a bank badge still carries the bank icon")
	check(not MapIcons.has("store") and not MapIcons.has("racetrack") and table.find(MapIcons.NAMES, "store") == nil, "UI/MapIcons has no new icon")
	local ok, exists = pcall(fs.isFile, STAGE .. "/src/Client/UI/MapIcons.lua")
	check(ok and exists == false, "no staged UI/MapIcons (the script is not changed)")
	check(#E.warnings == 0, "no warnings", table.concat(E.warnings, " | "))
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
	note(string.format("minimap: 38 places = 7 badges + 31 points; %d instances under the marks layer", #mm.marks:GetDescendants()))
	-- every point: go there -> on the map where it is, in its colour, a point; go away -> gone, not pinned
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
		local ok, why = isPoint(it.badge, 9, w.color)
		check(ok and it.d == 9, "minimap: " .. id .. " is a plain point, 9 across (a lit bank badge is 18), in its colour", why)
		check(it.pinned == nil and it.pointer == nil, "minimap: " .. id .. " has no rim arrow")
		-- 1,000 studs away (the window reaches 460): hidden, and where it would be is outside the window, not on its rim
		goTo(M, Vector3.new(w.at.X + 1000, 0, w.at.Z))
		check(it.badge.Visible == false, "minimap: " .. id .. " hidden 1,000 studs away")
		ox, oz = offOf(M, it.badge)
		check(math.abs(ox) > mm.half + 5 and it.badge.Parent == mm.marks, "minimap: " .. id .. " is not put on the rim (it stays on the map, off the window)", ox)
		-- just outside the window (40 studs past its 460 reach): on the canvas, wholly outside the window, which cuts it off
		goTo(M, Vector3.new(w.at.X - range - 40, 0, w.at.Z))
		ox, oz = offOf(M, it.badge)
		check(ox - it.d / 2 - 1 > mm.half and mm.window.ClipsDescendants == true and it.badge:IsDescendantOf(mm.window),
			"minimap: " .. id .. " 40 studs past the window's reach lies wholly outside it (the window cuts it off)", ox)
	end
	check(seen == 31, "minimap: all 31 points checked", seen)
	local nothing = 0
	for _, g in mm.overlay:GetDescendants() do
		if string.sub(g.Name, 1, 4) == "POI_" then
			nothing += 1
		end
	end
	check(nothing == 0, "minimap: no place under the rim layer (the overlay)", nothing)
	-- how many show at once: at each point, the points whose middle is inside the window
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
	check(most <= 2, "minimap: never more than 2 points in the window at once (standing at each of them)", most .. " at " .. mostAt)
	note(string.format("minimap: standing at each point, the points in the window: at most %d (at %s), %.2f on average", most, mostAt, total / 31))
	-- a store lit / grey on the minimap by its attribute
	do
		local p = rows.Store_coral1
		goTo(M, p.at)
		local it = m.places.Store_coral1
		check(sameColor(faceColor(it.badge), STORE_COLOR), "minimap: the SURF SHOP's point lit (ready)")
		E.player:SetAttribute(p.ready, E.now + 600)
		mm:update(0)
		it = m.places.Store_coral1
		local ok, why = isPoint(it.badge, 9, GREY)
		check(ok and it.d == 9 and it.badge.Visible, "minimap: the SURF SHOP's point grey (the same size) while its wait runs", why)
		local act = m.places.Act_PAD_DUNEHOP
		E.player:SetAttribute(p.ready, nil)
		mm:update(0)
		it = m.places.Store_coral1
		check(it and sameColor(faceColor(it.badge), STORE_COLOR), "minimap: the SURF SHOP's point lit again when the wait is over")
		check(m.places.Act_PAD_DUNEHOP == act, "minimap: a thing to do is not drawn again by a store's change")
		E.player:SetAttribute("MissionId", p.mission)
		POI.debugStateChanged() -- (in the game the module's own loop listens to MissionId: MinimapPOI's watch())
		mm:update(0)
		check(sameColor(faceColor(m.places.Store_coral1.badge), GREY), "minimap: the SURF SHOP's point grey during its getaway")
		E.player:SetAttribute("MissionId", nil)
		POI.debugStateChanged()
		mm:update(0)
	end
	-- the standing badges did not change: Home, the garage, the five banks
	goTo(M, Vector3.new(-368.5, 0, 102))
	for _, id in { "Bank", "BankJackpot", "BankCoral", "BankNeon", "BankSummit" } do
		local it = m.places[id]
		check(it and it.badge and sameColor(faceColor(it.badge), BANK_COLOR) and it.d == 18 and it.badge.Face:FindFirstChild("Icon_bank") ~= nil and it.badge.ZIndex == 12,
			"minimap: " .. id .. " a lit badge with the bank icon, 18 across, as before")
	end
	check(m.places.Home and sameColor(faceColor(m.places.Home.badge), GREY) and m.places.Home.d == 15 and m.places.Home.badge.Face:FindFirstChild("Icon_home") ~= nil, "minimap: Home grey and small with its icon, as before")
	check(m.places.Garage and m.places.Garage.badge.Face:FindFirstChild("Icon_garage") ~= nil and m.places.Garage.d == 15, "minimap: the garage as before")
	check(m.places.Store_downtown1.badge.ZIndex == 11, "minimap: a point draws under a lit badge")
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
	-- a place's folder goes from the map: its point goes within 2 s (8 ticks of the module's own loop), and comes back
	POI.debugWatchStanding() -- (the loop's first look: what stands now)
	E.workspace.Map.Stores.coral1:Destroy()
	for _ = 1, 8 do
		POI.debugWatchStanding()
	end
	check(m.places.Store_coral1 == nil and #m.items == 37, "minimap: the SURF SHOP's folder gone -> its point gone (the 2 s watch)", #m.items)
	E.folder("Map", "Stores", "coral1")
	for _ = 1, 8 do
		POI.debugWatchStanding()
	end
	check(m.places.Store_coral1 ~= nil and #m.items == 38, "minimap: ... back -> its point back", #m.items)
	-- a phone
	local MP = mountMini(E, true, rows.Store_neon2.at)
	local itp = MP.m.places.Store_neon2
	check(itp and itp.badge and itp.d == 9 and itp.badge.Visible, "minimap (phone): a point 9 across (a lit badge 17)", itp and itp.d)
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
	check(S.dM == 22, "world map: a lit badge is 22 across", S.dM)
	for id, w in want do
		local it = S.placeById[id]
		check(it ~= nil and table.find(S.places, it) ~= nil, "world map: " .. id .. " drawn")
		if not it then
			continue
		end
		local sx, sz = (w.at.X - S.X0) / S.W, (w.at.Z - S.Z0) / S.H
		check(near(it.badge.Position.X.Scale, sx, 1e-6) and near(it.badge.Position.Y.Scale, sz, 1e-6) and it.badge.Position.X.Offset == 0, "world map: " .. id .. " on its world spot (canvas)")
		local ok, why = isPoint(it.badge, 11, w.color)
		check(ok and it.d == 11, "world map: " .. id .. " is a plain point, 11 across (a lit bank badge is 22), in its colour", why)
		check(it.exact == true, "world map: " .. id .. " pings exact (it has its real height)")
		-- look at it; a tap on it is on it, and pings its spot
		S.view.cx, S.view.cz = w.at.X, w.at.Z
		D.apply()
		local px, pz = D.windowAt(w.at.X, w.at.Z)
		check(near(px, S.winW / 2, 0.01) and near(pz, S.winH / 2, 0.01), "world map: " .. id .. " in the window's middle when looked at")
		local hit = D.hitAt(px, pz)
		check(hit == it, "world map: a tap on " .. id .. " is on it", hit and hit.id)
		check(D.hitAt(px + 9, pz) == it and D.hitAt(px, pz - 9) == it, "world map: ... and 9 units off its middle still (a point takes a finger)")
		MM.setWaypoint(nil)
		D.tap(px, pz)
		local wp, exact = MM.waypoint()
		check(wp ~= nil and (wp - w.at).Magnitude < 0.01 and exact == true, "world map: a tap on " .. id .. " pings its spot, exact", tostring(wp))
		MM.setWaypoint(nil)
	end
	-- hover / press look on a point (the badge's own: its Face goes lighter, back at rest)
	do
		local it = S.placeById.Act_TT_MUDLARK
		D.look(it, "hover", true)
		local c = faceColor(it.badge)
		check(c.G > ACT_COLOR.G + 0.1 and it.fxK and it.fxK > 1, "world map: a hovered point brightens and grows (the badge's hover look)")
		D.look(it, "rest", true)
		check(sameColor(faceColor(it.badge), ACT_COLOR), "world map: ... and is itself again at rest")
	end
	-- a store lit / grey on the world map
	do
		local p = rows.Store_summit2
		E.player:SetAttribute(p.ready, E.now + 600)
		local it = S.placeById.Store_summit2
		local ok, why = isPoint(it.badge, 11, GREY)
		check(it and ok and it.d == 11, "world map: the JEWELER's point grey (the same size) while its wait runs", why)
		S.view.cx, S.view.cz = p.at.X, p.at.Z
		D.apply()
		local px, pz = D.windowAt(p.at.X, p.at.Z)
		check(D.hitAt(px, pz) == it, "world map: the grey JEWELER can still be tapped")
		E.player:SetAttribute(p.ready, nil)
		it = S.placeById.Store_summit2
		check(it and sameColor(faceColor(it.badge), STORE_COLOR) and it.d == 11, "world map: the JEWELER's point lit again")
	end
	-- the banks, Home, the garage as before
	for _, id in { "Bank", "BankJackpot", "BankCoral", "BankNeon", "BankSummit" } do
		local it = S.placeById[id]
		check(it and sameColor(faceColor(it.badge), BANK_COLOR) and it.d == 22 and it.badge.Face:FindFirstChild("Icon_bank") ~= nil and it.badge.ZIndex == 13,
			"world map: " .. id .. " a lit badge with the bank icon, 22 across, as before")
	end
	check(sameColor(faceColor(S.placeById.Home.badge), GREY) and sameColor(faceColor(S.placeById.Garage.badge), GREY) and S.placeById.Home.d == S.dQ, "world map: Home and the garage grey, as before")
	check(S.placeById.Store_downtown1.badge.ZIndex == 11, "world map: a point draws under the badges")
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
	check(S.placeById.Act_GOLF_UPLAND == nil and #S.places == 37, "world map: CAR GOLF's folder gone -> its point gone", #S.places)
	-- the LABS: one point while any machine stands
	for _, id in { "LABS_MAGROLL", "LABS_ZEROG", "LABS_CANNON" } do
		E.workspace.Map.MXLand.Activities[id]:Destroy()
	end
	for _ = 1, 8 do
		POI.debugWatchStanding()
	end
	check(S.placeById.Act_LABS ~= nil, "world map: the LABS point stays while one of its machines stands")
	E.workspace.Map.MXLand.Activities.LABS_HOLO:Destroy()
	for _ = 1, 8 do
		POI.debugWatchStanding()
	end
	check(S.placeById.Act_LABS == nil, "world map: ... and goes with the last of them")
	WM.debugDestroy()
	-- a phone: a point 10 across (a lit badge 19)
	local E3 = makeEnv({})
	local WM3, S3 = openWorld(E3, -200, 300, 0.6, true)
	check(S3.dM == 19 and S3.placeById.Store_downtown1.d == 10, "world map (phone): a point 10 across (a lit badge 19)", S3.placeById.Store_downtown1.d)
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
	check(#E1.POI.places() == 7 + 22, "Map.Stores missing: no store point, the 22 things to do stay", #E1.POI.places())
	local E2 = makeEnv({ folders = false, before = function(E: any)
		for _, row in E.shared("BankHeist").Places do
			if row.kind == "store" then
				E.folder("Map", "Stores", row.id)
			end
		end
		E.folder("Map", "MXLand")
	end })
	check(#E2.POI.places() == 7 + 9, "Map.MXLand.Activities missing: no thing-to-do point, the 9 stores stay", #E2.POI.places())
	-- one place's folder missing
	local E3 = makeEnv({ before = function(E: any)
		E.workspace.Map.Stores.neon1:Destroy()
		E.workspace.Map.MXLand.Activities.UP_WINDFALL:Destroy()
	end })
	local r3 = {}
	for _, p in E3.POI.places() do
		r3[p.id] = true
	end
	check(#E3.POI.places() == 36 and not r3.Store_neon1 and not r3.Act_UP_WINDFALL and r3.Store_neon2 and r3.Act_UP_DUSTDEVIL, "one store's and one updraft's folder missing: those two points only are gone", #E3.POI.places())
	-- no Workspace.Map at all
	local E4 = makeEnv({ folders = false })
	check(E4.workspace:FindFirstChild("Map") == nil and #E4.POI.places() == 7, "no Workspace.Map: 7 places, no error")
	-- a row missing from the data: the point is not made (its folder standing alone makes nothing)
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
		-- a row with no start, a row with no mark: left out without an error
		table.insert(AC.Places, { id = "ODD_NOSTART", kind = "pad", name = "ODD" })
		table.insert(BH.Places, { id = "oddstore", kind = "store", name = "ODD", readyAttr = "x", mission = "y" })
	end })
	local r5 = rowsById(E5.POI)
	check(#E5.POI.PLACES == 36 and r5.Store_coral1 == nil and r5.Act_BOWL_ICE == nil and r5.Act_ODD_NOSTART == nil and r5.Store_oddstore == nil, "a row missing from the data (or without its spot): no point, no error", #E5.POI.PLACES)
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
begin("same")
do
	-- The world map's district names, before and after, at the opening zoom and at the far zooms. A name gives way to a
	-- badge (UI/WorldMap.placeNames); a point is not counted as one, so the 31 points must not move or cost a single name.
	local ZOOMS = { 1, 1.5, 2, 3, 4, 6, 8 } -- x the whole-world zoom (kMin), then the opening zoom 0.6
	local function names(variant: string, folders: boolean): any
		local E = makeEnv({ variant = variant, folders = folders })
		local WM, S, D = openWorld(E, 500, -5800, 0.6)
		local res: any = { places = #S.places, total = #S.names, kMin = S.kMin, at = {} }
		local function snap(key: string)
			local t = {}
			for _, nm in S.names do
				t[nm.id] = if nm.word.Visible then (nm.dz or 0) else false
			end
			res.at[key] = t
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
	local pre = names("pre", true)
	local now = names("staged", true)
	local bare = names("staged", false) -- the staged scripts in a place with no store / thing-to-do folder
	check(pre.places == 7 and now.places == 38 and bare.places == 7, "pre 7 places, staged 38, staged without the folders 7", pre.places .. " / " .. now.places .. " / " .. bare.places)
	check(pre.total == now.total and pre.total == 19, "the same 19 district names exist", pre.total .. " / " .. now.total)
	local keys = { "open" }
	for _, f in ZOOMS do
		table.insert(keys, "x" .. f)
	end
	for _, key in keys do
		local a, b, c = pre.at[key], now.at[key], bare.at[key]
		local diff = 0
		for id, v in a do
			if c[id] ~= v then
				diff += 1
			end
		end
		check(diff == 0, "zoom " .. key .. ": without the points every name is placed exactly as before (same spot, same row)", diff)
		local changed = {}
		for id, v in a do
			if b[id] ~= v then
				table.insert(changed, id)
			end
		end
		table.sort(changed)
		check(#changed == 0, "zoom " .. key .. ": with the 31 points every district name is where it was before (shown or not, same row)", table.concat(changed, ","))
		note(string.format("zoom %s: district names shown before %d of %d, now %d", key, shownIn(a), pre.total, shownIn(b)))
	end
end

---------------------------------------------------------------------------------------------------------------------
print(string.format("m1_check: %d passed, %d failed", pass, fails))
for _, name in order do
	print(string.format("  %-8s %d passed, %d failed", name, perPart[name][1], perPart[name][2]))
end
for _, l in lines do
	print(l)
end
if fails > 0 then
	process.exit(1)
end
