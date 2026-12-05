-- MAP preview: draws the REAL heist map modules (read from disk through the file server) in this Studio's edit view,
-- under CoreGui only: nothing goes into the place. Only for heist.rbxl. Run through execute_luau:
--   local HS = game:GetService("HttpService")
--   local P = loadstring(HS:GetAsync("http://127.0.0.1:58761/%5BUPDATE%20TREES/heist/tools/map_preview.lua", true))()
--   return P("icons")            the numbered icon sheet (big + real size, every icon and candidate)
--   return P("clear")            removes every preview gui and frees the shared view lock
--   return P("check4")           round 4 code checks (the click feedback), nothing shown; also "check", "check3"
--   return P("fx", opts)         round 4 preview: the world map with hover / press / ripple frozen in place
--   return P("ping", opts)       the ping's indicator (bottom centre) for a few directions + its world marker
--                                (its layout against the real HUD on five devices: tools/ping_check.lua)
-- The edit view is shared by four agents: every call that draws takes workspace attribute HeistView = "MAP|<expiry>"
-- (only when it is free or expired) and refuses when another agent holds it.
local HS = game:GetService("HttpService")
local CoreGui = game:GetService("CoreGui")
local CHS = game:GetService("ChangeHistoryService")
local BASE = "http://127.0.0.1:58761/%5BUPDATE%20TREES/heist/src/StarterPlayer/StarterPlayerScripts/UI/"
local UIFolder = game:GetService("StarterPlayer").StarterPlayerScripts.UI
local UIKitModule = UIFolder.UIKit

assert(game.Name == "heist.rbxl" and game.PlaceId == 0, "map preview refused: not heist.rbxl")

local PREFIX = "MAPPREVIEW_"

local function source(name: string): string
	return (string.gsub(HS:GetAsync(BASE .. name .. ".luau", true), "\r", ""))
end

local loaded = {}
local function load(name: string): any
	if loaded[name] then
		return loaded[name]
	end
	local chunk = assert(loadstring(source(name), "=" .. name))
	local fakeScript = {
		Name = name,
		Parent = {
			WaitForChild = function(_, n)
				if n == "UIKit" then
					return UIKitModule
				end
				return { __heist = n }
			end,
			FindFirstChild = function(_, n)
				return { __heist = n }
			end,
			-- (PlayerScripts: no Controllers in a preview, so MinimapPOI.lit reads MISSION's icons, as without data)
			Parent = {
				FindFirstChild = function()
					return nil
				end,
			},
		},
	}
	setfenv(chunk, setmetatable({
		script = fakeScript,
		require = function(m)
			if m == UIKitModule then
				return require(m)
			end
			if type(m) == "table" and m.__heist then
				return load(m.__heist)
			end
			return require(m)
		end,
	}, { __index = getfenv(0) }))
	local out = chunk()
	loaded[name] = out
	return out
end

-- The game's own Minimap / MinimapPOI from before this work (heist/pre, copied from src), for "before" shots: their
-- other requires resolve to the real Studio modules (UIKit, ShopIcons); MinimapPOI's internals are exposed.
local PRE = "http://127.0.0.1:58761/%5BUPDATE%20TREES/heist/pre/"
local oldLoaded = {}
local function loadOld(name: string): any
	if oldLoaded[name] then
		return oldLoaded[name]
	end
	local src = string.gsub(HS:GetAsync(PRE .. name .. ".lua", true), string.char(13), "")
	if name == "MinimapPOI" then
		local NL = string.char(10)
		src = string.gsub(src, NL .. "return MinimapPOI%s*$", NL .. "MinimapPOI._tick = tick" .. NL .. "MinimapPOI._setUI = function(u) UI = u end" .. NL .. "return MinimapPOI" .. NL)
	end
	local chunk = assert(loadstring(src, "=old_" .. name))
	setfenv(chunk, setmetatable({
		script = { Name = name, Parent = UIFolder },
		require = require,
	}, { __index = getfenv(0) }))
	local out = chunk()
	oldLoaded[name] = out
	return out
end

local function lock(): (boolean, string)
	local v = workspace:GetAttribute("HeistView")
	if type(v) == "string" and v ~= "" then
		local who, exp = string.match(v, "^(%w+)|(%d+)$")
		if who and who ~= "MAP" and tonumber(exp) and tonumber(exp) > os.time() then
			return false, "view held by " .. v
		end
	end
	CHS:SetWaypoint("Before MAP view lock")
	workspace:SetAttribute("HeistView", "MAP|" .. (os.time() + 120))
	CHS:SetWaypoint("MAP view lock")
	return true, "ok"
end

local function unlock()
	local v = workspace:GetAttribute("HeistView")
	if type(v) == "string" and string.sub(v, 1, 4) == "MAP|" then
		CHS:SetWaypoint("Before MAP view unlock")
		workspace:SetAttribute("HeistView", nil)
		CHS:SetWaypoint("MAP view unlock")
	end
end

local function clear()
	for _, g in CoreGui:GetChildren() do
		if string.sub(g.Name, 1, #PREFIX) == PREFIX or g.Name == "HeistMap" or g.Name == "HeistMapDim" then
			g:Destroy()
		end
	end
end

local function gui(name: string, order: number?): ScreenGui
	local g = Instance.new("ScreenGui")
	g.Name = PREFIX .. name
	g.DisplayOrder = order or 500 -- (over other agents' previews left in CoreGui)
	g.IgnoreGuiInset = true
	g.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	g.Parent = CoreGui
	return g
end

local function F(parent, props)
	local f = Instance.new("Frame")
	f.BorderSizePixel = 0
	for k, v in props do
		(f :: any)[k] = v
	end
	f.Parent = parent
	return f
end

local function T(parent, text, size, color, props)
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.Text = text
	t.TextSize = size
	t.Font = Enum.Font.GothamBold
	t.TextColor3 = color
	for k, v in props or {} do
		(t :: any)[k] = v
	end
	t.Parent = parent
	return t
end

local COLORS = {
	home = Color3.fromRGB(95, 227, 255), garage = Color3.fromRGB(255, 190, 60), downtown = Color3.fromRGB(230, 233, 237),
	uptown = Color3.fromRGB(130, 170, 255), stuntpark = Color3.fromRGB(175, 100, 255), industrial = Color3.fromRGB(236, 146, 74),
	coast = Color3.fromRGB(64, 196, 222), forest = Color3.fromRGB(120, 204, 120), venue = Color3.fromRGB(255, 96, 176),
	suburbs = Color3.fromRGB(214, 222, 120),
}
local DEFAULT = Color3.fromRGB(116, 232, 128)

local function iconSheet(opts: any): string
	local MapIcons = load("MapIcons")
	local g = gui("Icons")
	local cam = workspace.CurrentCamera
	local vp = cam.ViewportSize
	local names = table.clone(MapIcons.NAMES)
	for _, n in MapIcons.CANDIDATES do
		table.insert(names, n)
	end
	-- part p of the sheet: cells (p - 1) * per + 1 .. p * per
	local cols = opts.cols or 3
	local per = opts.per or 12
	local part = opts.part or 1
	local first, last = (part - 1) * per + 1, math.min(#names, part * per)
	local cw, ch = opts.cw or 228, opts.ch or 176
	local rows = math.ceil((last - first + 1) / cols)
	local bg = F(g, {
		Name = "Sheet", BackgroundColor3 = Color3.fromRGB(14, 16, 19), Size = UDim2.fromOffset(cols * cw + 6, rows * ch + 6),
		Position = UDim2.fromOffset(0, 0),
	})
	local big = opts.big or 84
	for i = first, last do
		local name = names[i]
		local j = i - first
		local cx, cy = j % cols, j // cols
		local cell = F(bg, {
			Name = "Cell" .. i, BackgroundColor3 = Color3.fromRGB(26, 29, 34), Size = UDim2.fromOffset(cw - 6, ch - 6),
			Position = UDim2.fromOffset(3 + cx * cw + 3, 3 + cy * ch + 3),
		})
		local cr = Instance.new("UICorner")
		cr.CornerRadius = UDim.new(0, 8)
		cr.Parent = cell
		T(cell, tostring(i), 14, Color3.fromRGB(230, 233, 237), { Size = UDim2.fromOffset(26, 18), Position = UDim2.fromOffset(8, 5), TextXAlignment = Enum.TextXAlignment.Left })
		T(cell, name, 12, Color3.fromRGB(170, 176, 186), { Size = UDim2.fromOffset(150, 18), Position = UDim2.fromOffset(34, 5), TextXAlignment = Enum.TextXAlignment.Left })
		local key = string.match(name, "^(%l+)") or name
		local color = COLORS[name] or COLORS[key] or DEFAULT
		local well = F(cell, {
			Name = "Well", BackgroundColor3 = Color3.fromRGB(18, 20, 24), Size = UDim2.fromOffset(big + 18, big + 18),
			Position = UDim2.fromOffset(8, 28),
		})
		local wr = Instance.new("UICorner")
		wr.CornerRadius = UDim.new(0, 10)
		wr.Parent = well
		MapIcons.draw(name, well, big, color)
		-- real sizes: the plain icon at 22 (PC) and 16 (phone); the minimap badge at 32 (PC at 1080p: 21 units x 1.5)
		-- and 20 (phone: 20 units x 1)
		local x0 = big + 34
		MapIcons.draw(name, cell, 22, color, UDim2.fromOffset(x0 + 16, 50))
		MapIcons.draw(name, cell, 16, color, UDim2.fromOffset(x0 + 62, 50))
		MapIcons.badge(cell, 32, name, color, UDim2.fromOffset(x0 + 16, 100))
		MapIcons.badge(cell, 20, name, color, UDim2.fromOffset(x0 + 62, 100))
		T(cell, "PC", 10, Color3.fromRGB(120, 126, 136), { Size = UDim2.fromOffset(40, 12), Position = UDim2.fromOffset(x0 - 4, 124), TextXAlignment = Enum.TextXAlignment.Center })
		T(cell, "PHONE", 10, Color3.fromRGB(120, 126, 136), { Size = UDim2.fromOffset(46, 12), Position = UDim2.fromOffset(x0 + 39, 124), TextXAlignment = Enum.TextXAlignment.Center })
	end
	return string.format("sheet part %d: icons %d..%d of %d, %dx%d px, viewport %dx%d", part, first, last, #names, cols * cw + 6, rows * ch + 6, vp.X, vp.Y)
end

---------------------------------------------------------------------------------------------------------------------
-- Minimap / world map previews: the real modules on a fake `ui` (UIController's fields they read), fake markers set
-- the way MissionController sets them (people at their Places spots in their Config colours, course starts, the
-- active objective pinned + pulsing), a few patrol cops as parentless models (never in the place).
---------------------------------------------------------------------------------------------------------------------
local ROOT = "http://127.0.0.1:58761/%5BUPDATE%20TREES/heist/src/"
local function data(path: string): any
	local src = string.gsub(HS:GetAsync(ROOT .. path .. ".luau", true), "\r", "")
	return assert(loadstring(src, "=" .. path))()
end

local function fakeUI(phone: boolean, scale: number, cars: Instance?): any
	return {
		phone = phone, scale = scale, minT = 0, input = "Keyboard", mode = "HUD", modal = false, tablet = false,
		_cars = function()
			return cars
		end,
		_put = function(_, obj, prop, v)
			if obj[prop] ~= v then
				obj[prop] = v
			end
		end,
		_t = function(_, h)
			return h
		end,
	}
end

local CYAN = Color3.fromRGB(95, 227, 255)
local function fakeMarkers(MM: any)
	local okP, Places = pcall(data, "ReplicatedStorage/Shared/Missions/Places")
	local okC, Config = pcall(data, "ReplicatedStorage/Shared/Missions/Config")
	if not okP or not okC then
		return "no Places / Config: " .. tostring(Places) .. " " .. tostring(Config)
	end
	local icons = { "talkOffer", "talk", "talkDone" }
	local i = 0
	local ids = {}
	for id in Config.People do
		table.insert(ids, id)
	end
	table.sort(ids)
	for _, id in ids do
		local person = Config.People[id]
		local spot = Places.Spots[person.spot]
		if spot then
			i += 1
			local icon = if id == "boss" then "boss" else icons[(i - 1) % 3 + 1]
			MM.set("npc_" .. id, { pos = spot.cf.Position, icon = icon, color = person.color, z = 2 })
		end
	end
	for cid, c in Places.Courses do
		local at = if typeof(c.start) == "CFrame" then c.start.Position else c.points[1]
		MM.set(cid, { pos = at, icon = if c.kind == "rings" then "ring" elseif c.finish then "sky" else "token", color = CYAN, z = 1 })
	end
	-- the active objective: a talk mission's person to go to (the way MissionController sets it), and the player's own pin
	local tp = Config.People.iris and Places.Spots[Config.People.iris.spot]
	if tp then
		MM.set("target", { pos = tp.cf.Position, icon = "target", color = CYAN, pinned = true, pulse = true, z = 10 })
	end
	if MM.setWaypoint then
		MM.setWaypoint(Vector3.new(1500, 0, 1200))
	end
	return string.format("%d people, courses, target, waypoint", i)
end

local function fakeCops(around: Vector3, n: number): Folder
	local f = Instance.new("Folder")
	f.Name = "Cars"
	for j = 1, n do
		local m = Instance.new("Model")
		m.Name = "Cop" .. j
		local p = Instance.new("Part")
		p.Anchored = true
		p.Parent = m
		m.PrimaryPart = p
		local a = j * 2.4
		m:PivotTo(CFrame.new(around + Vector3.new(math.cos(a) * (120 + j * 90), 0, math.sin(a) * (120 + j * 90))))
		m:SetAttribute("Police", true)
		m:SetAttribute("ChaseOf", 0)
		m.Parent = f
	end
	return f
end

local function minimapPreview(o: any): string
	local old = o.old == true
	local Minimap = if old then loadOld("Minimap") else load("Minimap")
	local POI = if old then loadOld("MinimapPOI") else load("MinimapPOI")
	local note = if old then "the game's minimap before (heist/pre)" else fakeMarkers(load("MapMarkers"))
	local g = gui("Minimap")
	-- a plain sky-to-street backdrop (the edit view behind may hold anything)
	local back = Instance.new("Frame")
	back.Name = "Backdrop"
	back.BorderSizePixel = 0
	back.BackgroundColor3 = Color3.new(1, 1, 1)
	back.Size = UDim2.fromScale(1, 1)
	local bg = Instance.new("UIGradient")
	bg.Rotation = 90
	bg.Color = ColorSequence.new(Color3.fromRGB(118, 150, 178), Color3.fromRGB(58, 62, 68))
	bg.Parent = back
	back.Parent = g
	local out = { note }
	-- one minimap per case: { name, phone, scale, x, z, heading (deg), heat, x on screen, y on screen }
	local cases = o.cases or {
		{ "pc_home", false, 1.5, -150, 430, 30, 0, 8, 8 },
		{ "pc_chase", false, 1.0, 640, 2290, -60, 2, 8, 310 },
		{ "phone_downtown", true, 1.0, 120, -200, 120, 0, 220, 310 },
		{ "phone_coast", true, 1.0, 2700, 2300, 200, 0, 380, 310 },
	}
	for _, cs in cases do
		local name, phone, scale, x, z, head, heat, sx, sy = table.unpack(cs)
		local holder = Instance.new("Frame")
		holder.Name = name
		holder.BackgroundTransparency = 1
		holder.Size = UDim2.fromOffset(400, 400)
		holder.Position = UDim2.fromOffset(sx, sy)
		holder.Parent = g
		local sc = Instance.new("UIScale")
		sc.Scale = scale
		sc.Parent = holder
		-- (the old minimap places its dots round the edit camera, not the case's spot: none in the before shots)
		local cars = if old then nil else fakeCops(Vector3.new(x, 0, z), if heat > 0 then 5 else 2)
		local ui = fakeUI(phone, scale, cars)
		local size = if phone then 124 else 190
		local t0 = os.clock()
		local mm = Minimap.new(ui, holder, size, UDim2.fromOffset(0, 0), Vector2.zero)
		local tNew = os.clock() - t0
		local a = math.rad(head)
		local pose = { Vector3.new(x, 0, z), Vector3.new(math.sin(a), 0, -math.cos(a)) }
		if old then
			-- (the old minimap follows the camera when there is no player: point the camera's focus there, in a
			-- fake camera table the module reads through workspace.CurrentCamera... it reads the real one, so the
			-- old map is placed by moving its canvas by hand after each update instead)
			ui.hud = { minimap = mm }
			POI._setUI(ui)
		else
			mm.debugPose = pose
			POI.mountOn(ui, mm)
		end
		local function oldPlace()
			-- the old minimap centred itself on the camera; put it on the case's spot like the new one
			local k, half = mm.k, mm.size / 2
			mm.canvas.Position = UDim2.fromOffset(half - pose[1].X * k, half - pose[1].Z * k)
			mm.arrow.Rotation = head
			POI._tick()
		end
		local t1 = os.clock()
		for _ = 1, 12 do
			mm:update(heat)
			if old then
				oldPlace()
			end
		end
		local tUpd = (os.clock() - t1) / 12
		-- one more timed update once every tile is built (the steady state: nothing moves)
		local t2 = os.clock()
		mm:update(heat)
		if old then
			oldPlace()
		end
		local tSteady = os.clock() - t2
		local built, shown, tiles = 0, 0, 0
		if mm.layers then
			built, shown, tiles = mm.layers:count()
		end
		local frames = 0
		for _, d in mm.root:GetDescendants() do
			if d:IsA("GuiObject") then
				frames += 1
			end
		end
		table.insert(out, string.format("%s: new %.1f ms, update %.2f ms (first 12 avg, tiles building), steady %.2f ms; tiles %d/%d shown, %d map frames built, %d GuiObjects in the minimap",
			name, tNew * 1000, tUpd * 1000, tSteady * 1000, shown, tiles, built, frames))
	end
	return table.concat(out, "\n")
end

local function worldPreview(o: any): string
	local WorldMap = load("WorldMap")
	local MM = load("MapMarkers")
	local note = fakeMarkers(MM)
	MM.setWaypoint(o.waypoint or Vector3.new(1500, 0, 1200))
	WorldMap.debugParent = CoreGui
	WorldMap.debugScreen = o.screen -- px of the screen being drawn for (nil = the whole edit view)
	local here = o.here or Vector3.new(-120, 0, 380)
	local a = math.rad(o.heading or 40)
	WorldMap.debugPose = { here, Vector3.new(math.sin(a), 0, -math.cos(a)) }
	local cars = fakeCops(here, 3)
	local ui = fakeUI(o.phone == true, o.scale or 1, cars)
	ui.minT = o.minT or 0
	local t0 = os.clock()
	local S = WorldMap.preview(ui, o.view)
	local tOpen = os.clock() - t0
	S.dimGui.DisplayOrder, S.gui.DisplayOrder = 498, 499 -- (over other agents' previews left in CoreGui)
	local built, shown, tiles = S.layers:count()
	local frames = 0
	for _, d in S.gui:GetDescendants() do
		if d:IsA("GuiObject") then
			frames += 1
		end
	end
	return string.format("%s; world map open %.1f ms (build + first view), window %dx%d units, k %.3f (min %.3f max %.3f), tiles %d/%d, %d map frames, %d GuiObjects",
		note, tOpen * 1000, S.winW, S.winH, S.view.k, S.kMin, S.kMax, shown, tiles, built, frames)
end

---------------------------------------------------------------------------------------------------------------------
-- Code checks (nothing shown: the guis stay disabled): the minimap's pinned badges stay inside the window, the world
-- map's zoom keeps the point under the pointer still, its view stays inside the world, edge chips stay inside the
-- window and off the zoom column, a tap's waypoint lands on the tapped spot, MapMarkers fires only on change.
---------------------------------------------------------------------------------------------------------------------
local function checks(): string
	local out, fails = {}, 0
	local function ok(cond: boolean, what: string)
		if not cond then
			fails += 1
			table.insert(out, "FAIL " .. what)
		end
	end
	local MM = load("MapMarkers")
	fakeMarkers(MM)
	-- MapMarkers: change-only signal
	local fired = 0
	local c = MM.Changed:Connect(function()
		fired += 1
	end)
	local m0 = MM.get("target")
	MM.set("target", { pos = m0.pos + Vector3.new(0.3, 0, 0), icon = m0.icon, color = m0.color, pinned = true, pulse = true, z = 10 })
	MM.set("target", { pos = m0.pos + Vector3.new(3, 0, 0), icon = m0.icon, color = m0.color, pinned = true, pulse = true, z = 10 })
	task.wait()
	c:Disconnect()
	ok(fired == 1, "MapMarkers fired " .. fired .. " times for a 0.3-stud and a 3-stud move (want 1)")
	-- the minimap: pinned badges inside the window from 200 random spots
	local Minimap = load("Minimap")
	local POI = load("MinimapPOI")
	local g = gui("Check")
	g.Enabled = false
	local worst = math.huge
	local updates = {}
	for _, phone in { false, true } do
		local ui = fakeUI(phone, 1, nil)
		local holder = Instance.new("Frame")
		holder.Parent = g
		local mm = Minimap.new(ui, holder, if phone then 124 else 190, UDim2.new(), Vector2.zero)
		local mount = POI.mountOn(ui, mm)
		local rng = Random.new(7)
		for _ = 1, 200 do
			local x, z = rng:NextNumber(-2300, 3600), rng:NextNumber(-1550, 2950)
			mm.debugPose = { Vector3.new(x, 0, z), Vector3.new(0, 0, -1) }
			local t0 = os.clock()
			mm:update(0)
			table.insert(updates, os.clock() - t0)
			for _, it in mount.items do
				if it.pinned then
					local p = it.badge.Position
					local r = it.d / 2
					local room = math.min(mm.half - math.abs(p.X.Offset), mm.half - math.abs(p.Y.Offset)) - r
					worst = math.min(worst, room)
				end
			end
			for _, it in mount.markers do
				if it.pinned then
					local p = it.badge.Position
					local room = math.min(mm.half - math.abs(p.X.Offset), mm.half - math.abs(p.Y.Offset)) - it.d / 2
					worst = math.min(worst, room)
				end
			end
		end
		-- the centre spot maps to the window's middle
		local wx, wz = mm:toWindow(mm.hereX, mm.hereZ)
		ok(math.abs(wx) < 1e-6 and math.abs(wz) < 1e-6, "toWindow(centre) ~= 0")
		local built, shown, tiles = mm.layers:count()
		table.insert(out, string.format("%s minimap: %d map frames built over the 200 spots, %d/%d tiles shown at the last", if phone then "phone" else "PC", built, shown, tiles))
		mm:destroy()
	end
	ok(worst >= 0, string.format("a pinned badge left the window by %.1f px", -worst))
	table.sort(updates)
	table.insert(out, string.format("pinned badges: closest to the window's edge %.1f px inside; minimap update over 400 random jumps: median %.3f ms, 95th %.3f ms, worst %.2f ms (a jump builds new tiles)",
		worst, updates[#updates // 2] * 1000, updates[math.floor(#updates * 0.95)] * 1000, updates[#updates] * 1000))
	g:Destroy()
	-- the world map
	local WorldMap = load("WorldMap")
	WorldMap.debugParent = CoreGui
	WorldMap.debugScreen = Vector2.new(1280, 720)
	WorldMap.debugPose = { Vector3.new(0, 0, 0), Vector3.new(0, 0, -1) }
	local ui = fakeUI(false, 1, nil)
	local S = WorldMap.preview(ui, nil)
	S.dimGui.Enabled, S.gui.Enabled = false, false
	local D = WorldMap.debug
	local rng = Random.new(11)
	local drift, outside = 0, 0
	for _ = 1, 300 do
		local px, pz = rng:NextNumber(0, S.winW), rng:NextNumber(0, S.winH)
		S.view.cx, S.view.cz = rng:NextNumber(-2300, 3600), rng:NextNumber(-1550, 2950)
		S.view.k = rng:NextNumber(S.kMin, S.kMax)
		D.apply()
		local wx, wz = D.worldAt(px, pz)
		local f = rng:NextNumber(0.5, 2)
		local kBefore = S.view.k
		D.zoomAt(f, px, pz)
		local wx2, wz2 = D.worldAt(px, pz)
		-- only when neither the zoom limits nor the world's edge stopped it
		local free = S.view.k > S.kMin * 1.0001 and S.view.k < S.kMax * 0.9999 and math.abs(S.view.k - kBefore * f) < 1e-6
		local hw, hh = S.winW / 2 / S.view.k, S.winH / 2 / S.view.k
		local clamped = S.view.cx - hw <= S.X0 - 59 or S.view.cx + hw >= S.X0 + S.W + 59 or S.view.cz - hh <= S.Z0 - 59 or S.view.cz + hh >= S.Z0 + S.H + 59
		if free and not clamped then
			drift = math.max(drift, math.sqrt((wx2 - wx) ^ 2 + (wz2 - wz) ^ 2) * S.view.k)
		end
		-- the view inside the world (+ 60 studs), or centred when the world is smaller
		if hw * 2 < S.W + 120 and (S.view.cx - hw < S.X0 - 60.5 or S.view.cx + hw > S.X0 + S.W + 60.5) then
			outside += 1
		end
		if hh * 2 < S.H + 120 and (S.view.cz - hh < S.Z0 - 60.5 or S.view.cz + hh > S.Z0 + S.H + 60.5) then
			outside += 1
		end
		-- edge chips inside the window, off the zoom column
		D.edges()
		for _, list in { S.markers } do
			for _, it in list do
				if it.pinned and it.edge and it.edge.Visible then
					local p = it.edge.Position
					local r = it.d / 2
					if p.X.Offset - r < -0.5 or p.Y.Offset - r < -0.5 or p.X.Offset + r > S.winW + 0.5 or p.Y.Offset + r > S.winH + 0.5 then
						fails += 1
						table.insert(out, "FAIL edge chip outside the window: " .. tostring(it.id))
					end
					if p.X.Offset + r > S.winW - S.controlsW and p.Y.Offset + r > S.winH - S.controlsH then
						fails += 1
						table.insert(out, "FAIL edge chip on the zoom column: " .. tostring(it.id))
					end
				end
			end
		end
	end
	ok(drift <= 1.5, string.format("zoom moved the point under the pointer by %.2f units", drift))
	ok(outside == 0, outside .. " views left the world")
	-- a tap's waypoint is where the tap was
	S.view.cx, S.view.cz, S.view.k = 500, 400, 0.5
	D.apply()
	local tx, tz = D.worldAt(300, 200)
	ok(math.abs(tx - (500 + (300 - S.winW / 2) / S.kx)) < 1e-6, "worldAt x")
	table.insert(out, string.format("world map: zoom drift %.3f units (300 random zooms about random points), views outside the world %d", drift, outside))
	WorldMap.debugDestroy()
	table.insert(out, 1, if fails == 0 then "ALL CHECKS PASS" else (fails .. " FAILS"))
	return table.concat(out, string.char(10))
end

---------------------------------------------------------------------------------------------------------------------
-- Round 3 code checks (2026-11-06): road names, the ping's arrow maths, taps on places, the grey / coloured rule.
-- Draws nothing visible (the world map's guis stay disabled).
---------------------------------------------------------------------------------------------------------------------
local function checks3(): string
	local out, fails = {}, 0
	local function ok(cond: boolean, what: string)
		if not cond then
			fails += 1
			table.insert(out, "FAIL " .. what)
		end
	end
	-- 1. road names: every edge named, labels never overlapping, never upside down, on their own road
	local RNames = load("MapRoadNames")
	local roads = RNames.roads()
	ok(roads ~= nil and #roads > 0, "no named roads")
	local seen, names = {}, {}
	for _, r in roads or {} do
		if not seen[r.name] then
			seen[r.name] = true
			table.insert(names, r.name)
		end
	end
	table.sort(names)
	table.insert(out, string.format("%d named polylines, %d names: %s", #(roads or {}), #names, table.concat(names, ", ")))
	local RNet = require(game:GetService("ReplicatedStorage").Shared.RoadNetwork)
	local unnamed = 0
	for _, e in RNet.Edges do
		if not RNames.nameOf(e) then
			unnamed += 1
		end
	end
	ok(unnamed == 0, unnamed .. " road edges without a name")
	local function distToRoad(name: string, x: number, z: number): number
		local best = math.huge
		for _, r in roads do
			if r.name == name then
				for q = 1, #r.xs - 1 do
					local ax, az, bx, bz = r.xs[q], r.zs[q], r.xs[q + 1], r.zs[q + 1]
					local dx, dz = bx - ax, bz - az
					local L2 = dx * dx + dz * dz
					local t = if L2 > 0 then math.clamp(((x - ax) * dx + (z - az) * dz) / L2, 0, 1) else 0
					best = math.min(best, math.sqrt((ax + dx * t - x) ^ 2 + (az + dz * t - z) ^ 2))
				end
			end
		end
		return best
	end
	for _, phone in { false, true } do
		local line = {}
		for _, k in { 0.06, 0.14, 0.2, 0.3, 0.45, 0.6, 0.85 } do
			local t0 = os.clock()
			local labels = RNames.place(k, { phone = phone })
			local ms = (os.clock() - t0) * 1000
			local boxes, bad, upside, off, hw = {}, 0, 0, 0, 0
			for _, lb in labels do
				local box = { cx = lb.x * k, cz = lb.z * k, hw = lb.w / 2, hh = lb.h / 2, a = math.rad(lb.rot) }
				for j = 1, #boxes do
					if RNames.overlap(box, boxes[j]) then
						bad += 1
					end
				end
				table.insert(boxes, box)
				if lb.rot >= 89.999 or lb.rot < -90.001 then
					upside += 1
				end
				if distToRoad(lb.text, lb.x, lb.z) * k > 3 then
					off += 1
				end
				if lb.kind == "highway" then
					hw += 1
				end
			end
			ok(bad == 0, string.format("k %.2f %s: %d overlapping label pairs", k, if phone then "phone" else "PC", bad))
			ok(upside == 0, string.format("k %.2f: %d labels upside down", k, upside))
			ok(off == 0, string.format("k %.2f: %d labels more than 3 units off their road", k, off))
			table.insert(line, string.format("k %.2f: %d (%d hwy) %.1f ms", k, #labels, hw, ms))
		end
		table.insert(out, (if phone then "phone " else "PC    ") .. table.concat(line, " | "))
	end
	-- 2. the ping's arrow: points where the ping is, from the camera
	local MP = load("MapPing")
	local function near(v: Vector3, w: Vector3, eps: number): boolean
		return (v - w).Magnitude < eps
	end
	local north = CFrame.lookAt(Vector3.new(0, 10, 0), Vector3.new(0, 10, -100))
	ok(near(MP.direction(north, Vector3.new(0, 10, -500)), Vector3.new(0, 0, -1), 1e-3), "arrow: ahead")
	ok(near(MP.direction(north, Vector3.new(500, 10, 0)), Vector3.new(1, 0, 0), 1e-3), "arrow: right")
	ok(near(MP.direction(north, Vector3.new(-500, 10, 0)), Vector3.new(-1, 0, 0), 1e-3), "arrow: left")
	ok(near(MP.direction(north, Vector3.new(0, 10, 500)), Vector3.new(0, 0, 1), 1e-3), "arrow: behind")
	ok(math.abs(MP.direction(north, Vector3.new(0, 5000, -1)).Y - 0.62) < 1e-3, "arrow: tilt kept under 0.62 (straight up)")
	ok(math.abs(MP.direction(north, Vector3.new(0, -5000, -1)).Y + 0.62) < 1e-3, "arrow: tilt kept under 0.62 (straight down)")
	local east = CFrame.lookAt(Vector3.new(0, 10, 0), Vector3.new(100, 10, 0))
	ok(near(MP.direction(east, Vector3.new(500, 10, 0)), Vector3.new(0, 0, -1), 1e-3), "arrow: ahead while facing east")
	ok(near(MP.direction(east, Vector3.new(0, 10, 500)), Vector3.new(1, 0, 0), 1e-3), "arrow: south is right while facing east")
	local pitched = CFrame.lookAt(Vector3.new(0, 10, 0), Vector3.new(0, -30, -100))
	ok(near(MP.direction(pitched, Vector3.new(0, 10, -500)), Vector3.new(0, 0, -1), 1e-3), "arrow: the camera's pitch doesn't tilt it")
	local down = CFrame.lookAt(Vector3.new(0, 100, 0), Vector3.new(0, 0, 0), Vector3.new(0, 0, -1))
	ok(MP.direction(down, Vector3.new(0, 0, -500)).Z < -0.75, "arrow: looking straight down, north is ahead")
	-- the arrow model: its tip is at -Z, 1.5 studs out; after a turn toward +X the tip is at +X
	local model = MP.arrowModel(Color3.new(1, 0.8, 0.3))
	local function tipOf(m: Model, dir: Vector3): Vector3
		local best, bd = Vector3.zero, -math.huge
		for _, part in m:GetChildren() do
			if part:IsA("WedgePart") and not string.find(part.Name, "Edge") then
				local cf, sz = part.CFrame, part.Size
				for _, c in { Vector3.new(0, -sz.Y / 2, -sz.Z / 2), Vector3.new(0, -sz.Y / 2, sz.Z / 2), Vector3.new(0, sz.Y / 2, sz.Z / 2) } do
					local w = cf:PointToWorldSpace(c)
					local along = w:Dot(dir)
					if along > bd then
						best, bd = w, along
					end
				end
			end
		end
		return best
	end
	local tip0 = tipOf(model, Vector3.new(0, 0, -1))
	ok(near(tip0, Vector3.new(0, 0, -1.5), 1e-3), string.format("arrow model tip at %s (want 0, 0, -1.5)", tostring(tip0)))
	for _, part in model:GetChildren() do
		if part:IsA("WedgePart") and not string.find(part.Name, "Edge") then
			local c = part.CFrame:PointToWorldSpace(Vector3.new(0, part.Size.Y / 2, part.Size.Z / 2))
			ok(math.abs(c.Z + 0.1) < 1e-3 and math.abs(math.abs(c.X) - 1.15) < 1e-3, "arrow model base corner " .. tostring(c))
			local r = part.CFrame:PointToWorldSpace(Vector3.new(0, -part.Size.Y / 2, part.Size.Z / 2))
			ok(near(r, Vector3.new(0, 0, -0.1), 1e-3), "arrow model right angle " .. tostring(r))
		end
	end
	model:PivotTo(CFrame.lookAt(Vector3.zero, Vector3.new(1, 0, 0)))
	ok(near(tipOf(model, Vector3.new(1, 0, 0)), Vector3.new(1.5, 0, 0), 1e-3), "arrow model turned toward +X: tip at +X")
	model:Destroy()
	ok(MP.metres(25) == "10 m", "metres(25) = " .. MP.metres(25))
	ok(MP.metres(1234 * 2.5) == "1,230 m", "metres(3085) = " .. MP.metres(1234 * 2.5))
	-- 3. the grey / coloured rule (no mission data in a preview: MISSION's icon decides for people)
	local POI = load("MinimapPOI")
	ok(POI.lit("target", { icon = "target" }) == true, "lit: target")
	ok(POI.lit("waypoint", { icon = "pin" }) == true, "lit: waypoint")
	ok(POI.lit("npc_rosa", { icon = "talkOffer" }) == true, "lit: a person with a mission")
	ok(POI.lit("npc_theo", { icon = "talk" }) == false, "grey: a person with nothing for you")
	ok(POI.lit("npc_boss", { icon = "boss" }) == false, "grey: The Boss with nothing for you")
	ok(POI.lit("course_firstflight", { icon = "token" }) == false, "grey: a course whose mission is not on")
	-- 4. taps on the world map: a place's badge picks it (waypoint ON it), again removes it; the open map pins
	local MM = load("MapMarkers")
	fakeMarkers(MM)
	MM.setWaypoint(nil)
	local WorldMap = load("WorldMap")
	WorldMap.debugParent = CoreGui
	WorldMap.debugScreen = Vector2.new(1280, 720)
	WorldMap.debugPose = { Vector3.new(0, 0, 0), Vector3.new(0, 0, -1) }
	local S = WorldMap.preview(fakeUI(false, 1, nil), { cx = 300, cz = 300, k = 0.45 })
	S.dimGui.Enabled, S.gui.Enabled = false, false
	local D = WorldMap.debug
	local tried, picked, waypointOn, cleared, wrong = 0, 0, 0, 0, {}
	for id, it in S.markers do
		if id ~= "waypoint" then
			local x, z = D.windowAt(it.pos.X, it.pos.Z)
			x += it.ox or 0
			z += it.oz or 0
			if x > 20 and z > 20 and x < S.winW - 60 and z < S.winH - 20 then
				tried += 1
				local h = D.hitAt(x + 2, z - 2)
				if h == it then
					picked += 1
					D.tap(x + 2, z - 2)
					local wp, exact = MM.waypoint()
					if wp and (wp - it.pos).Magnitude < 0.6 and exact then
						waypointOn += 1
					end
					task.wait(0.35) -- (a second press within 0.3 s is the same press: pick ignores it)
					local h2 = D.hitAt(x + 2, z - 2)
					D.tap(x + 2, z - 2)
					if MM.waypoint() == nil then
						cleared += 1
					else
						table.insert(wrong, id .. " not removed (second tap hit " .. tostring(h2 and h2.id) .. ")")
						MM.setWaypoint(nil)
					end
				else
					table.insert(wrong, id .. " -> " .. tostring(h and (h.id or "chip")))
				end
			end
		end
	end
	ok(picked == tried and waypointOn == picked and cleared == picked, string.format("taps on %d markers in view: %d picked, %d put the waypoint on it, %d removed it", tried, picked, waypointOn, cleared))
	if #wrong > 0 then
		table.insert(out, "  overlapping / missed: " .. table.concat(wrong, "; "))
	end
	table.insert(out, string.format("taps on %d markers in view: %d picked, %d waypoint on it, %d removed by a second tap", tried, picked, waypointOn, cleared))
	local placesTried, placesOk = 0, 0
	for _, it in S.places do
		local x, z = D.windowAt(it.pos.X, it.pos.Z)
		if x > 20 and z > 20 and x < S.winW - 60 and z < S.winH - 20 then
			placesTried += 1
			if D.hitAt(x, z) == it then
				placesOk += 1
			end
		end
	end
	local namesTried, namesOk = 0, 0
	for _, nm in S.names do
		if nm.word.Visible then
			local x, z = D.windowAt(nm.pos.X, nm.pos.Z)
			z += nm.dz or 0
			if x > 20 and z > 20 and x < S.winW - 60 and z < S.winH - 20 then
				namesTried += 1
				if D.hitAt(x, z) == nm then
					namesOk += 1
				end
			end
		end
	end
	ok(placesOk == placesTried, string.format("Home / Garage: %d of %d in view picked", placesOk, placesTried))
	ok(namesOk == namesTried, string.format("district names: %d of %d shown in view picked", namesOk, namesTried))
	table.insert(out, string.format("Home / Garage in view picked: %d / %d; district names shown in view picked: %d / %d", placesOk, placesTried, namesOk, namesTried))
	-- the open map: a spot with nothing on it, tap: a waypoint there, not exact
	local rng = Random.new(3)
	local pinned = false
	for _ = 1, 200 do
		local px, pz = rng:NextNumber(40, S.winW - 80), rng:NextNumber(40, S.winH - 40)
		if D.hitAt(px, pz) == nil then
			task.wait(0.35)
			D.tap(px, pz)
			local wp, exact = MM.waypoint()
			local wx, wz = D.worldAt(px, pz)
			pinned = wp ~= nil and math.abs(wp.X - wx) < 0.01 and math.abs(wp.Z - wz) < 0.01 and wp.Y == 0 and not exact
			break
		end
	end
	ok(pinned, "a tap on the open map puts a not-exact waypoint at the spot")
	MM.setWaypoint(nil)
	-- 5. the gamepad cursor: its look (places get hit areas, buttons turn Selectable) and A on a place it is over
	D.cursorLook(true)
	local hitsOn, hitsAll = 0, 0
	for _, h in S.hits do
		hitsAll += 1
		if h.Visible and h.Selectable then
			hitsOn += 1
		end
	end
	local nPlaces = #S.places + #S.names + (if S.parkedItem then 1 else 0) -- (round 4: your parked car is a place)
	for _ in S.markers do
		nPlaces += 1
	end
	local selOn = 0
	for _, b in S.buttons do
		if b.Selectable then
			selOn += 1
		end
	end
	ok(hitsOn == hitsAll and hitsAll == nPlaces, string.format("cursor on: %d of %d hit areas shown (places + markers + names + the parked car: %d)", hitsOn, hitsAll, nPlaces))
	ok(selOn == #S.buttons, string.format("cursor on: %d of %d buttons Selectable", selOn, #S.buttons))
	local someone = nil
	for id, it in S.markers do
		if id ~= "waypoint" and id ~= "target" then
			someone = it
			break
		end
	end
	MM.setWaypoint(nil)
	task.wait(0.35)
	S.hoverHit = someone
	local r = D.cursorClick()
	local wpC = MM.waypoint()
	ok(r == Enum.ContextActionResult.Sink and wpC ~= nil and someone ~= nil and (wpC - someone.pos).Magnitude < 0.6, "cursor A over a place: the waypoint goes on it")
	S.hoverHit = nil
	S.buttons[2]:SetAttribute("Hover", true)
	ok(D.cursorClick() == Enum.ContextActionResult.Pass, "cursor A over a button: passed on (the cursor clicks the button itself)")
	S.buttons[2]:SetAttribute("Hover", false)
	D.cursorLook(false)
	local hitsLeft, selLeft = 0, 0
	for _, h in S.hits do
		if h.Visible then
			hitsLeft += 1
		end
	end
	for _, b in S.buttons do
		if b.Selectable then
			selLeft += 1
		end
	end
	ok(hitsLeft == 0 and selLeft == 0, string.format("cursor off: %d hit areas and %d buttons still Selectable", hitsLeft, selLeft))
	table.insert(out, string.format("gamepad cursor: on = %d hit areas + %d buttons Selectable; A over a place puts the waypoint on it; off = none", hitsOn, selOn))
	MM.setWaypoint(nil)
	-- the road names at this zoom and the size of it all
	local t0 = os.clock()
	D.roads()
	local roadMs = (os.clock() - t0) * 1000
	local guis = 0
	for _, d in S.gui:GetDescendants() do
		if d:IsA("GuiObject") then
			guis += 1
		end
	end
	local shownNames, nMarkers = 0, 0
	for _, nm in S.names do
		if nm.word.Visible then
			shownNames += 1
		end
	end
	for _ in S.markers do
		nMarkers += 1
	end
	table.insert(out, string.format("world map at k 0.45: %d road names (placed in %.1f ms), %d of %d district names shown, %d markers, %d places, %d GuiObjects",
		S.roads:count(), roadMs, shownNames, #S.names, nMarkers, #S.places, guis))
	WorldMap.debugDestroy()
	table.insert(out, 1, if fails == 0 then "ALL ROUND-3 CHECKS PASS" else (fails .. " FAILS"))
	return table.concat(out, string.char(10))
end

---------------------------------------------------------------------------------------------------------------------
-- The ping (UI/MapPing, round 3; at the bottom since round 5): the real module's indicator (3D arrow + metres, no
-- backdrop) for a few directions side by side along the bottom of the edit view, and its marker in the world (a client
-- part + BillboardGui in workspace.HeistPingLocal, removed by
-- "clear"). opts: { from = Vector3, look = Vector3 (where the edit camera looks from `from`), ping = Vector3,
-- phone, scale, cam = false (keep the edit camera where it is) }
---------------------------------------------------------------------------------------------------------------------
local pingMade: { any } = {}
local function pingClear()
	for _, G in pingMade do
		pcall(function()
			G.gui:Destroy()
			G.folder:Destroy()
		end)
	end
	pingMade = {}
	for _, c in workspace:GetChildren() do
		if c.Name == "HeistPingLocal" then
			c:Destroy()
		end
	end
end

local function pingPreview(o: any): string
	local MP = load("MapPing")
	local MM = load("MapMarkers")
	CHS:SetWaypoint("Before MAP ping preview")
	pingClear()
	local cam = workspace.CurrentCamera
	local from = o.from or Vector3.new(-60, 12, 470)
	local look = o.look or Vector3.new(-60, 4, 120)
	if o.cam ~= false then
		-- (kept in a workspace attribute: "clear" runs in a later call, with a fresh copy of this tool)
		if workspace:GetAttribute("MapPrevCam") == nil then
			workspace:SetAttribute("MapPrevCam", cam.CFrame)
		end
		cam.CFrame = CFrame.lookAt(from, look)
		cam.Focus = CFrame.new(look)
	end
	local camCF = cam.CFrame
	local ui = fakeUI(o.phone == true, o.scale or 1, nil)
	local ping = o.ping or Vector3.new(-40, 0, -150)
	local cases = o.cases or {
		{ "the ping in view", ping, true },
		{ "to the right", camCF.Position + camCF.RightVector * 700 + camCF.LookVector * 60, false },
		{ "behind, left", camCF.Position - camCF.LookVector * 600 - camCF.RightVector * 300, false },
		{ "up on a roof", camCF.Position + camCF.LookVector * 220 + Vector3.new(0, 260, 0), false },
		{ "left", camCF.Position - camCF.RightVector * 600, false },
	}
	local out = {}
	local vp = cam.ViewportSize
	for i, c in cases do
		local g = gui("Ping" .. i, 501)
		MP.debugForce = { from = camCF.Position, cam = camCF }
		MM.setWaypoint(c[2], true)
		local G = MP.debug.build(g, ui, { frame = true, world = workspace })
		MP.debug.step(1)
		MP.debug.step(1)
		G.ind.Visible = true
		table.insert(pingMade, G)
		-- every indicator but the first: beside it along the bottom (the first stays where MapPing put it)
		if i > 1 then
			local w = G.ind.AbsoluteSize.X
			local slot = (if i % 2 == 0 then -1 else 1) * (i // 2)
			local p = G.ind.Position
			G.ind.Position = UDim2.fromOffset(math.floor(p.X.Offset + slot * (w + 14)), p.Y.Offset)
		end
		if not c[3] then
			G.billboard.Enabled = false -- (only the ping in view keeps its world marker)
		end
		local d = MP.direction(camCF, c[2])
		table.insert(out, string.format("%d %s: arrow (%.2f, %.2f, %.2f) %s", i, c[1], d.X, d.Y, d.Z, G.dist.Text))
	end
	MP.debugForce = nil
	CHS:SetWaypoint("MAP ping preview")
	return table.concat(out, string.char(10))
end

---------------------------------------------------------------------------------------------------------------------
-- Round 4 checks: the click feedback on every kind of place (looks set at once with `instant`: edit mode runs no
-- tweens, so a started effect is checked by the state it records: fx, fxK), hover by position, the objective's pulse
-- handing its scale over and back, the sounds (a spy on UIKit.sound), the parked car as a place, the waypoint's drop
-- and ripple, a pinned place's chip, the pad's A, closing. Nothing shown (the guis stay disabled).
---------------------------------------------------------------------------------------------------------------------
local function checks4(): string
	local out, fails = {}, 0
	local function ok(cond: boolean, what: string)
		if not cond then
			fails += 1
			table.insert(out, "FAIL " .. what)
		end
	end
	local function near(a: number, b: number, e: number?): boolean
		return math.abs(a - b) <= (e or 1e-3)
	end
	local function sameColor(a: Color3, b: Color3): boolean
		return near(a.R, b.R, 0.004) and near(a.G, b.G, 0.004) and near(a.B, b.B, 0.004)
	end
	local UIK = require(UIKitModule)
	local MM = load("MapMarkers")
	local POI = load("MinimapPOI")
	fakeMarkers(MM)
	MM.setWaypoint(nil)
	local WorldMap = load("WorldMap")
	WorldMap.debugParent = CoreGui
	WorldMap.debugScreen = Vector2.new(1280, 720)
	WorldMap.debugPose = { Vector3.new(0, 0, 0), Vector3.new(0, 0, -1) }
	local carAt = Vector3.new(180, 0, 420)
	WorldMap.debugParked = carAt
	local S = WorldMap.preview(fakeUI(false, 1, nil), { cx = 300, cz = 300, k = 0.45 })
	S.dimGui.Enabled, S.gui.Enabled = false, false
	local D = WorldMap.debug
	local realSound = UIK.sound
	local heard = {}
	UIK.sound = function(name: string)
		table.insert(heard, name)
	end
	local good, err = pcall(function()
		local function inView(x: number, z: number): boolean
			return x > 20 and z > 20 and x < S.winW - 60 and z < S.winH - 20
		end
		local car = S.parkedItem
		ok(car ~= nil and car.dot.Visible and car.hit ~= nil and table.find(S.hits, car.hit) ~= nil, "the parked car: its square shown (on foot), with a hit area for the pad's cursor")
		local items = {}
		for _, it in S.markers do
			local x, z = D.windowAt(it.pos.X, it.pos.Z)
			if inView(x + (it.ox or 0), z + (it.oz or 0)) then
				table.insert(items, it)
			end
		end
		for _, it in S.places do
			local x, z = D.windowAt(it.pos.X, it.pos.Z)
			if inView(x, z) then
				table.insert(items, it)
			end
		end
		for _, nm in S.names do
			if nm.word.Visible then
				table.insert(items, nm)
			end
		end
		table.insert(items, car)
		-- 1. the names' highlight: ready on every name, hidden at rest
		local ready = 0
		for _, nm in S.names do
			local w = nm.word
			if w:FindFirstChildOfClass("UICorner") and w:FindFirstChildOfClass("UIPadding") and w.BackgroundTransparency == 1 and sameColor(w.BackgroundColor3, UIK.C.silver) then
				ready += 1
			end
		end
		ok(ready == #S.names, string.format("name highlights ready and hidden at rest: %d of %d", ready, #S.names))
		-- 2. every kind of place in view: hover, press and rest looks
		local kinds = {}
		local function kindOf(it: any): string
			if it == car then
				return "parked car"
			elseif it.word then
				return "name"
			elseif it.id == "target" then
				return "objective"
			elseif string.sub(it.id or "", 1, 4) == "npc_" then
				return "person"
			elseif string.sub(it.id or "", 1, 7) == "course_" then
				return "course"
			end
			return "place " .. tostring(it.id)
		end
		for _, it in items do
			local kind = kindOf(it)
			local k = kinds[kind] or { n = 0, ok = 0 }
			kinds[kind] = k
			k.n += 1
			local obj = it.badge or it.word or it.dot
			local sc = D.fxScale(obj)
			D.look(it, "hover", true)
			local fine = near(sc.Scale, 1.15) and it.fx == "hover"
			if it.word then
				fine = fine and near(it.word.BackgroundTransparency, 0.82) and sameColor(it.word.TextColor3, Color3.fromRGB(246, 248, 250))
			elseif it.badge then
				local face = it.badge:FindFirstChild("Face")
				fine = fine and face ~= nil and sameColor(face.BackgroundColor3, it.color:Lerp(Color3.new(1, 1, 1), 0.24))
			end
			D.look(it, "press", true)
			fine = fine and near(sc.Scale, 0.84) and it.fx == "press"
			if it.word then
				fine = fine and near(it.word.BackgroundTransparency, 0.7)
			end
			D.look(it, "rest", true)
			fine = fine and near(sc.Scale, 1) and it.fx == "rest"
			if it.word then
				fine = fine and near(it.word.BackgroundTransparency, 1) and sameColor(it.word.TextColor3, POI.NAME_COLOR)
			elseif it.badge then
				fine = fine and sameColor(it.badge.Face.BackgroundColor3, it.color)
			end
			if fine then
				k.ok += 1
			end
		end
		local line, allOk = {}, true
		for kind, k in kinds do
			table.insert(line, string.format("%s %d/%d", kind, k.ok, k.n))
			allOk = allOk and k.ok == k.n
		end
		table.sort(line)
		ok(allOk, "hover / press / rest looks: " .. table.concat(line, ", "))
		table.insert(out, "hover x1.15 + brighter, press x0.84, rest x1 (names: the highlight 0.82 / 0.7 / none): " .. table.concat(line, ", "))
		-- 3. the objective's pulse: handed to the effect while hovered, started again after
		local target = S.markers.target
		if target then
			task.wait(0.3)
			local pulsing = target.tween ~= nil
			D.look(target, "hover")
			local handed = target.tween == nil
			D.look(target, "rest")
			local stillOff = target.tween == nil
			task.wait(0.3)
			local back = target.tween ~= nil
			ok(pulsing and handed and stillOff and back, string.format("objective pulse: at rest %s, stopped while hovered %s, back a beat after %s / %s", tostring(pulsing), tostring(handed), tostring(stillOff), tostring(back)))
		else
			ok(false, "no objective marker")
		end
		-- 4. hover by position (PC mouse / the pad's cursor): a person, an empty spot, a name; the hover tick
		local person: any = nil
		for id, it in S.markers do
			if string.sub(id, 1, 4) == "npc_" then
				local x, z = D.windowAt(it.pos.X, it.pos.Z)
				x += it.ox or 0
				z += it.oz or 0
				if inView(x, z) and D.hitAt(x, z) == it then
					person = { it = it, x = x, z = z }
					break
				end
			end
		end
		local empty: any = nil
		local rng = Random.new(7)
		for _ = 1, 300 do
			local px, pz = rng:NextNumber(40, S.winW - 80), rng:NextNumber(40, S.winH - 40)
			if D.hitAt(px, pz) == nil then
				empty = { x = px, z = pz }
				break
			end
		end
		if person and empty then
			local it = person.it
			table.clear(heard)
			local h = D.hover(person.x, person.z)
			ok(h == it and S.hover == it and it.fx == "hover" and it.fxK == 1.15 and heard[#heard] == "hover", "hover by position: the person grows (x1.15) with the hover tick")
			D.hover(empty.x, empty.z)
			ok(S.hover == nil and it.fx == "rest" and it.fxK == 1, "the mouse off it: back to rest")
		else
			ok(false, "no person in view / no empty spot")
		end
		local nameDone = false
		for _, nm in S.names do
			if nm.word.Visible then
				local x, z = D.windowAt(nm.pos.X, nm.pos.Z)
				z += nm.dz or 0
				if inView(x, z) and D.hitAt(x, z) == nm then
					D.hover(x, z)
					ok(S.hover == nm and nm.fx == "hover" and nm.fxK == 1.15, "hover by position: a district name highlights")
					if empty then
						D.hover(empty.x, empty.z)
						ok(S.hover == nil and nm.fx == "rest", "the mouse off the name: no highlight")
					end
					nameDone = true
					break
				end
			end
		end
		ok(nameDone, "no district name in view to hover")
		-- 5. the parked car: a tap puts the waypoint exactly on it; the pop, the confirm sound, the pin's drop (beside
		-- the car's square), the ripple at the spot under the pin; a second tap removes it (the back sound)
		local cx, cz = D.windowAt(carAt.X, carAt.Z)
		ok(D.hitAt(cx, cz) == car, "the parked car is a place a tap picks")
		task.wait(0.35)
		table.clear(heard)
		D.tap(cx, cz)
		local wp, exact = MM.waypoint()
		local wpIt = S.markers.waypoint
		ok(wp ~= nil and (wp - carAt).Magnitude < 0.01 and exact == true, "a tap on the parked car: the waypoint exactly on it")
		ok(car.fx == "pop" and car.fxK == 1.22 and heard[#heard] == "confirm", "the tapped place pops (x1.22) with the confirm sound")
		local function dropAt(it: any): number?
			local pad = it and it.badge:FindFirstChild("Drop")
			return if pad then pad.PaddingTop.Offset else nil
		end
		local h = if wpIt then math.floor(wpIt.d * 0.9 + 0.5) else 0
		ok(wpIt ~= nil and S.lastDrop == wpIt.badge and dropAt(wpIt) == -h, string.format("the pin drops in: its drawing starts %d units up (got %s)", h, tostring(dropAt(wpIt))))
		ok(wpIt ~= nil and (wpIt.ox or 0) < 0 and (wpIt.oz or 0) < 0, "the pin sits at the car's upper left (both show, both can be tapped)")
		task.wait(0.3)
		local ring = S.lastRipple
		ok(ring ~= nil and ring.Parent == S.marks and ring.Position == UDim2.new((carAt.X - S.X0) / S.W, 0, (carAt.Z - S.Z0) / S.H, 0)
			and wpIt ~= nil and ring.ZIndex < wpIt.badge.ZIndex and ring.Size.X.Offset > wpIt.d * 1.2, "a ring ripples out at the spot, under the pin, growing")
		-- (this Studio runs tweens in edit mode: the effects really play)
		task.wait(0.6)
		ok(dropAt(wpIt) == 0, "the drop played to the end (the pin on its spot)")
		ok(ring ~= nil and ring.Parent == nil, "the ripple played out and is gone")
		ok(car.fx == "rest" and near(D.fxScale(car.dot).Scale, 1, 0.01), "the pop played and settled back to rest")
		table.clear(heard)
		D.tap(cx, cz)
		ok(MM.waypoint() == nil and heard[#heard] == "back", "a second tap on the car removes the waypoint (the back sound)")
		-- 6. the waypoint moving: under a stud no drop, further a new drop
		MM.setWaypoint(Vector3.new(600, 0, 300))
		local w2 = S.markers.waypoint
		local h2 = if w2 then math.floor(w2.d * 0.9 + 0.5) else 0
		ok(w2 ~= nil and dropAt(w2) == -h2, "a new waypoint (a tap on the open map) drops in")
		if w2 then
			task.wait(0.55)
			MM.setWaypoint(Vector3.new(600.4, 0, 300))
			ok(dropAt(w2) == 0, "moved under a stud: no drop")
			MM.setWaypoint(Vector3.new(640, 0, 300))
			ok(dropAt(w2) == -h2, "moved further: it drops in again")
		end
		MM.setWaypoint(nil)
		-- the hover tween plays: the person at x1.15, its face brighter, a beat later
		if person then
			local it = person.it
			D.hover(person.x, person.z)
			task.wait(0.25)
			local face = it.badge:FindFirstChild("Face")
			ok(near(D.fxScale(it.badge).Scale, 1.15, 0.01) and face ~= nil and sameColor(face.BackgroundColor3, it.color:Lerp(Color3.new(1, 1, 1), 0.24)),
				"the hover played: x1.15 and the face brighter")
			if empty then
				D.hover(empty.x, empty.z)
				task.wait(0.25)
				ok(near(D.fxScale(it.badge).Scale, 1, 0.01) and face ~= nil and sameColor(face.BackgroundColor3, it.color), "off it: back to x1 and its own colour")
			end
		end
		-- 7. the pad's A over a place: a quick shrink and the pop, the waypoint on it
		if person then
			local it = person.it
			task.wait(0.35)
			D.look(it, "rest", true)
			S.hoverHit = it
			table.clear(heard)
			D.cursorClick()
			local w3 = MM.waypoint()
			ok(it.fx == "pop" and it.fxK == 1.22 and w3 ~= nil and (w3 - it.pos).Magnitude < 0.6 and heard[#heard] == "confirm", "the pad's A over a person: the pop, the waypoint on it")
			S.hoverHit = nil
			MM.setWaypoint(nil)
		end
		-- 8. a pinned place's chip on the window's edge: one stable item, grows when hovered, a tap brings the view there
		if target then
			local farX = if target.pos.X - S.X0 > S.W / 2 then S.X0 + 300 else S.X0 + S.W - 300
			S.view.cx, S.view.cz = farX, target.pos.Z
			D.apply()
			D.edges()
			local c = target.chipAt
			if c then
				local h1 = D.hitAt(c.X, c.Y)
				local h2 = D.hitAt(c.X, c.Y)
				ok(h1 ~= nil and h1 == h2 and h1.chip == target, "the objective's chip on the edge: one stable item to hover")
				if h1 then
					D.look(h1, "hover", true)
					ok(near(D.fxScale(target.edge).Scale, 1.15), "the chip grows when hovered")
					D.look(h1, "rest", true)
					table.clear(heard)
					D.activate(h1)
					local popped = h1.fx == "pop"
					D.edges()
					local x, z = D.windowAt(target.pos.X, target.pos.Z)
					local inside = x >= 0 and z >= 0 and x <= S.winW and z <= S.winH
					ok(popped and inside and target.chipAt == nil and heard[#heard] == "click", "a tap on the chip: the view brings the place in (its chip goes), the pop, the click")
				end
			else
				ok(false, "the objective's chip didn't show with the view away from it")
			end
		end
		-- 9. closing: whatever is hovered or pressed rests
		local a, b = items[1], items[2]
		D.look(a, "press", true)
		S.pressed = a
		D.look(b, "hover", true)
		S.hover = b
		WorldMap.close()
		ok(S.hover == nil and S.pressed == nil and a.fx == "rest" and b.fx == "rest", "closing: the hovered and the pressed place rest")
	end)
	UIK.sound = realSound
	if not good then
		fails += 1
		table.insert(out, "ERROR " .. tostring(err))
	end
	WorldMap.debugParked = nil
	WorldMap.debugDestroy()
	table.insert(out, 1, if fails == 0 then "ALL ROUND-4 CHECKS PASS" else (fails .. " FAILS"))
	return table.concat(out, string.char(10))
end

---------------------------------------------------------------------------------------------------------------------
-- Round 4 preview: the world map with the click feedback frozen in place (instant looks): a person hovered (bigger,
-- brighter), a district name hovered (its highlight), Home or Garage pressed (smaller), your parked car, the waypoint
-- with its ripple half-way out. opts as "world" + parked = Vector3.
---------------------------------------------------------------------------------------------------------------------
local function fxPreview(o: any): string
	local WorldMap = load("WorldMap")
	WorldMap.debugParked = o.parked
	local msg = worldPreview(o)
	local D = WorldMap.debug
	local S = D.state()
	WorldMap.debugParked = nil
	if o.rest then
		return msg .. " | at rest (the same layout, no effects)" -- (the "before" of a side-by-side)
	end
	local notes = {}
	local function inView(x: number, z: number): boolean
		return x > 30 and z > 30 and x < S.winW - 90 and z < S.winH - 30
	end
	local function closest(list: any, filter: (any, any) -> boolean): any
		local best, bd = nil, math.huge
		for key, it in list do
			if filter(key, it) then
				local x, z = D.windowAt(it.pos.X, it.pos.Z)
				x += it.ox or 0
				z += (it.oz or 0) + (it.dz or 0)
				if inView(x, z) then
					local d = (x - S.winW / 2) ^ 2 + (z - S.winH / 2) ^ 2
					if d < bd then
						best, bd = it, d
					end
				end
			end
		end
		return best
	end
	local person = closest(S.markers, function(id: any)
		return string.sub(id, 1, 4) == "npc_"
	end)
	if person then
		D.look(person, "hover", true)
		table.insert(notes, "hover: " .. person.id)
	end
	local name = closest(S.names, function(_, nm: any)
		return nm.word.Visible
	end)
	if name then
		D.look(name, "hover", true)
		table.insert(notes, "hover: name " .. name.id)
	end
	local place = closest(S.places, function()
		return true
	end)
	if place then
		D.look(place, "press", true)
		table.insert(notes, "press: " .. place.id)
	end
	local wp = S.markers.waypoint
	if wp then
		D.ripple(wp.pos, wp.color, wp.d)
		-- (this Studio runs tweens in edit mode: the real ring plays out and goes; a still copy of it half-way)
		local live = S.lastRipple
		local ring = live:Clone()
		ring.Name = "RippleStill"
		ring.Parent = live.Parent
		live:Destroy()
		ring.Size = UDim2.fromOffset(math.floor(wp.d * 2), math.floor(wp.d * 2))
		ring.BackgroundTransparency = 0.86
		local st = ring:FindFirstChildOfClass("UIStroke")
		if st then
			st.Transparency = 0.3
			st.Thickness = 2
		end
		table.insert(notes, "the waypoint's ripple half-way")
	end
	WorldMap.debugParked = nil
	return msg .. " | " .. table.concat(notes, "; ")
end

return function(what: string, opts: any?): string
	local o = opts or {}
	if what == "clear" then
		clear()
		pingClear()
		local back = workspace:GetAttribute("MapPrevCam")
		if typeof(back) == "CFrame" then
			workspace.CurrentCamera.CFrame = back
			workspace:SetAttribute("MapPrevCam", nil)
		end
		unlock()
		return "cleared"
	elseif what == "check" then
		return checks() -- (draws nothing visible: no lock needed)
	elseif what == "check3" then
		return checks3() -- (draws nothing visible: no lock needed)
	elseif what == "check4" then
		return checks4() -- (draws nothing visible: no lock needed)
	end
	local ok, msg = lock()
	if not ok then
		clear() -- never leave a preview of ours over another agent's view
		return "NOT DRAWN: " .. msg
	end
	clear()
	if what == "icons" then
		return iconSheet(o)
	elseif what == "minimap" then
		return minimapPreview(o)
	elseif what == "world" then
		return worldPreview(o)
	elseif what == "ping" then
		return pingPreview(o)
	elseif what == "fx" then
		return fxPreview(o)
	end
	return "unknown preview " .. tostring(what)
end
