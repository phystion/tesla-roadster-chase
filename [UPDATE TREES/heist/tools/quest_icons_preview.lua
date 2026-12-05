-- MAP quest-icon preview: draws MapIcons (read from disk through the file server, never pushed for this) as numbered
-- cards in ONE column (the heist edit view is narrow), each with the big icon and the icon at its real sizes in the
-- places it is used: map badges (phone 17, world map 22, PC minimap at 1080p 27 px), MissionHud's tracker well
-- (40 px round, the icon at 24 in cyan) and TalkPanel's offer well (58 / 76 px, the icon at 0.6 of it in the giver's
-- colour). Under CoreGui only; nothing goes into the place. Only for heist.rbxl. Through execute_luau:
--   local HS = game:GetService("HttpService")
--   local P = loadstring(HS:GetAsync("http://127.0.0.1:58761/%5BUPDATE%20TREES/heist/tools/quest_icons_preview.lua", true))()
--   return P("cards", { names = { "talk", ... }, first = 1, per = 5 })   cards first .. first + per - 1
--   return P("clear")                                                    removes the preview, frees the view lock
-- The edit view is shared: drawing takes workspace attribute HeistView = "MAP|<expiry>" only when free or expired.
local HS = game:GetService("HttpService")
local CoreGui = game:GetService("CoreGui")
local CHS = game:GetService("ChangeHistoryService")
local BASE = "http://127.0.0.1:58761/%5BUPDATE%20TREES/heist/src/StarterPlayer/StarterPlayerScripts/UI/"
local UIFolder = game:GetService("StarterPlayer").StarterPlayerScripts.UI
local UIKitModule = UIFolder.UIKit

assert(game.Name == "heist.rbxl" and game.PlaceId == 0, "quest icon preview refused: not heist.rbxl")

local PREFIX = "MAPPREVIEW_"

local function load(name: string): any
	local src = string.gsub(HS:GetAsync(BASE .. name .. ".luau", true), string.char(13), "")
	local chunk = assert(loadstring(src, "=" .. name))
	setfenv(chunk, setmetatable({
		script = { Name = name, Parent = {
			WaitForChild = function(_, n)
				return if n == "UIKit" then UIKitModule else UIFolder:WaitForChild(n)
			end,
			FindFirstChild = function(_, n)
				return UIFolder:FindFirstChild(n)
			end,
		} },
	}, { __index = getfenv(0) }))
	return chunk()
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
		if string.sub(g.Name, 1, #PREFIX) == PREFIX then
			g:Destroy()
		end
	end
end

local function F(parent: Instance, props: { [string]: any }): Frame
	local f = Instance.new("Frame")
	f.BorderSizePixel = 0
	for k, v in props do
		(f :: any)[k] = v
	end
	f.Parent = parent
	return f
end

local function round(o: Instance, r: any)
	local c = Instance.new("UICorner")
	c.CornerRadius = if r == "full" then UDim.new(0.5, 0) else UDim.new(0, r)
	c.Parent = o
end

local function T(parent: Instance, text: string, size: number, color: Color3, props: { [string]: any }?): TextLabel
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

local rgb = Color3.fromRGB
local CYAN = rgb(95, 227, 255)
local PANEL, CHARCOAL, BLACK = rgb(28, 32, 38), rgb(20, 23, 27), rgb(0, 0, 0)
local LAND = rgb(34, 47, 39)
local MUTED = rgb(120, 126, 136)
local function shade(c: Color3, k: number): Color3
	return Color3.new(c.R * k, c.G * k, c.B * k)
end

-- the colour each icon shows in (people: a giver's colour; objectives and the tracker: cyan)
local ROSA, BOSS = rgb(255, 150, 60), rgb(255, 205, 60)
local function colorOf(name: string): Color3
	if name == "boss" or string.find(name, "^boss_") then
		return BOSS
	elseif string.find(name, "^talk") or string.find(name, "^offer_") or string.find(name, "^done_") then
		return ROSA
	end
	return CYAN
end
local function isMission(name: string): boolean
	return string.sub(name, 1, 2) == "m_"
end

-- MissionHud's tracker well: 40 round, charcoal, a darker rim, the top in shadow; the icon at 24 in cyan.
local function trackerWell(MapIcons: any, parent: Instance, name: string, x: number, y: number, d: number, icon: number)
	local well = F(parent, { Name = "Tracker", BackgroundColor3 = CHARCOAL, Size = UDim2.fromOffset(d, d), Position = UDim2.fromOffset(x, y) })
	round(well, "full")
	local st = Instance.new("UIStroke")
	st.Color = shade(CHARCOAL, 0.5)
	st.Thickness = 2
	st.Parent = well
	local inner = F(well, { BackgroundColor3 = BLACK, Size = UDim2.fromScale(1, 1) })
	round(inner, "full")
	local g = Instance.new("UIGradient")
	g.Rotation = 90
	g.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.45), NumberSequenceKeypoint.new(0.5, 1), NumberSequenceKeypoint.new(1, 1) })
	g.Parent = inner
	MapIcons.draw(name, well, icon, CYAN)
end

-- TalkPanel's offer well: a rounded square, shade(panel, 0.62), the top third in shadow; the icon at 0.6 of it.
local function offerWell(MapIcons: any, parent: Instance, name: string, x: number, y: number, d: number, color: Color3)
	local well = F(parent, { Name = "Offer", BackgroundColor3 = shade(PANEL, 0.62), Size = UDim2.fromOffset(d, d), Position = UDim2.fromOffset(x, y) })
	round(well, 12)
	local st = Instance.new("UIStroke")
	st.Color = shade(PANEL, 0.4)
	st.Thickness = 1.5
	st.Parent = well
	local inner = F(well, { BackgroundColor3 = BLACK, Size = UDim2.new(1, 0, 0, math.floor(d * 0.32)) })
	round(inner, 12)
	local g = Instance.new("UIGradient")
	g.Rotation = 90
	g.Transparency = NumberSequence.new(0.55, 1)
	g.Parent = inner
	MapIcons.draw(name, well, math.floor(d * 0.6), color)
end

local function cards(o: any): string
	local MapIcons = load("MapIcons")
	local names = o.names or MapIcons.NAMES
	local first, per = o.first or 1, o.per or 5
	local last = math.min(#names, first + per - 1)
	local g = Instance.new("ScreenGui")
	g.Name = PREFIX .. "QuestIcons"
	g.DisplayOrder = 500
	g.IgnoreGuiInset = true
	g.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	g.Parent = CoreGui
	local CW, CH = o.cw or 292, o.ch or 142
	local bg = F(g, { Name = "Sheet", BackgroundColor3 = rgb(14, 16, 19), Size = UDim2.fromScale(1, 1) })
	-- a magenta marker in the top-left corner (to find the sheet in a window capture)
	F(bg, { Name = "Mark", BackgroundColor3 = rgb(255, 0, 255), Size = UDim2.fromOffset(2, 2), Position = UDim2.fromOffset(0, 0) })
	local big = o.big or 72
	for i = first, last do
		local name = names[i]
		local j = i - first
		local cell = F(bg, {
			Name = "Card" .. i, BackgroundColor3 = rgb(26, 29, 34), Size = UDim2.fromOffset(CW, CH - 6),
			Position = UDim2.fromOffset(2 + (j % (o.cols or 1)) * (CW + 6), 4 + (j // (o.cols or 1)) * CH),
		})
		round(cell, 8)
		local color = (o.colors and o.colors[name]) or colorOf(name)
		T(cell, tostring(o.numbers and o.numbers[i] or i), 13, rgb(230, 233, 237), { Size = UDim2.fromOffset(24, 16), Position = UDim2.fromOffset(7, 4), TextXAlignment = Enum.TextXAlignment.Left })
		T(cell, (o.labels and o.labels[i]) or name, 11, rgb(170, 176, 186), { Size = UDim2.fromOffset(250, 16), Position = UDim2.fromOffset(32, 4), TextXAlignment = Enum.TextXAlignment.Left })
		local well = F(cell, { Name = "Big", BackgroundColor3 = rgb(18, 20, 24), Size = UDim2.fromOffset(big + 14, big + 14), Position = UDim2.fromOffset(6, 24) })
		round(well, 10)
		MapIcons.draw(name, well, big, color)
		local x0 = big + 28
		if isMission(name) then
			-- the offer card's well (phone 58 / PC 76) and the tracker well (40, icon 24)
			offerWell(MapIcons, cell, name, x0, 24, 76, color)
			offerWell(MapIcons, cell, name, x0 + 82, 24, 58, color)
			trackerWell(MapIcons, cell, name, x0 + 146, 26, 40, 24)
			trackerWell(MapIcons, cell, name, x0 + 146, 72, 40, 20)
			T(cell, "CARD", 9, MUTED, { Size = UDim2.fromOffset(140, 10), Position = UDim2.fromOffset(x0, 104), TextXAlignment = Enum.TextXAlignment.Center })
			T(cell, "HUD", 9, MUTED, { Size = UDim2.fromOffset(40, 10), Position = UDim2.fromOffset(x0 + 146, 114), TextXAlignment = Enum.TextXAlignment.Center })
		else
			-- the map: badges on the map's land colour (phone 17, world map 22, PC minimap at 1080p 27)
			local strip = F(cell, { Name = "Map", BackgroundColor3 = LAND, Size = UDim2.fromOffset(CW - x0 - 6, 42), Position = UDim2.fromOffset(x0, 23) })
			round(strip, 6)
			local xs = { 18, 52, 92, 138 }
			local ds = { 17, 22, 27, 34 }
			for k = 1, 4 do
				MapIcons.badge(strip, ds[k], name, color, UDim2.fromOffset(xs[k], 20))
			end
			T(cell, "MAP", 9, MUTED, { Size = UDim2.fromOffset(CW - x0 - 6, 10), Position = UDim2.fromOffset(x0, 67), TextXAlignment = Enum.TextXAlignment.Center })
			-- the tracker well (40, icon 24) and the offer well (58, icon 34)
			trackerWell(MapIcons, cell, name, x0, 82, 40, 24)
			trackerWell(MapIcons, cell, name, x0 + 46, 86, 32, 19)
			offerWell(MapIcons, cell, name, x0 + 86, 78, 50, color)
			-- the plain icon at its real size on the panel (TALK's head marker is the same drawing at 88, in a board)
			MapIcons.draw(name, cell, 24, color, UDim2.fromOffset(x0 + 160, 92))
			MapIcons.draw(name, cell, 16, color, UDim2.fromOffset(x0 + 160, 120))
		end
	end
	return string.format("cards %d..%d of %d (%d px tall each)", first, last, #names, CH)
end

-- The head marks (bang, bubble) at TALK's 88 px over the live 3D edit view (no backdrop: whatever the edit camera
-- shows: sky, trees, streets), in several people's colours; their small sizes on a dark strip at the bottom.
local function heads(o: any): string
	local MapIcons = load("MapIcons")
	local g = Instance.new("ScreenGui")
	g.Name = PREFIX .. "HeadMarks"
	g.DisplayOrder = 500
	g.IgnoreGuiInset = true
	g.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	g.Parent = CoreGui
	F(g, { Name = "Mark", BackgroundColor3 = rgb(255, 0, 255), Size = UDim2.fromOffset(2, 2), Position = UDim2.fromOffset(0, 0) })
	local colors = o.colors or {
		rgb(255, 150, 60), rgb(255, 214, 110), rgb(95, 227, 255), rgb(200, 90, 255), rgb(110, 160, 80),
	}
	local size = o.size or 88
	local rows = o.rows or { { "bang", 14 }, { "bubble", 118 }, { "bang", 420 }, { "bubble", 524 } }
	for _, r in rows do
		for i, col in colors do
			MapIcons.draw(r[1], g, size, col, UDim2.fromOffset(18 + size / 2 + (i - 1) * (size + 26), r[2] + size / 2))
		end
	end
	-- small sizes on a dark strip
	local strip = F(g, { Name = "Small", BackgroundColor3 = rgb(26, 29, 34), Size = UDim2.fromOffset(o.stripW or 600, 64), Position = UDim2.fromOffset(4, o.stripY or 640) })
	round(strip, 8)
	local x = 30
	for _, name in { "bang", "bubble" } do
		for _, sz in { 16, 24, 34 } do
			for _, col in { rgb(255, 150, 60), rgb(95, 227, 255) } do
				MapIcons.draw(name, strip, sz, col, UDim2.fromOffset(x, 32))
				x += math.max(22, sz + 8)
			end
		end
		x += 14
	end
	return "head marks drawn over the edit view (" .. tostring(workspace.CurrentCamera.ViewportSize) .. ")"
end

return function(what: string, opts: any?): string
	local o = opts or {}
	if what == "clear" then
		clear()
		unlock()
		return "cleared"
	end
	local ok, msg = lock()
	if not ok then
		clear()
		return "NOT DRAWN: " .. msg
	end
	clear()
	if what == "cards" then
		return cards(o)
	elseif what == "heads" then
		return heads(o)
	end
	return "unknown preview " .. tostring(what)
end
