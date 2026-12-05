--!strict
-- MissionHud (heist copy, MISSION agent): the active mission's tracker and the MISSION COMPLETE / TIME'S UP banners.
-- Midnight Chrome look (UIKit colours and fonts), minimal text: an icon in a pressed-in well, a count ("3/8") or the
-- person to find, the time left (from the MissionEnds attribute) with a bar, and a quit X drawn from bars (tap once
-- to arm it red, again within 2 s to quit). Banners: MISSION COMPLETE with the reward (ShopIcons.money), TIME'S UP,
-- MISSION FAILED.
-- Its own ScreenGui (DisplayOrder 49: just under the HUD's 50, so the HUD's fold-outs draw over it) in the HUD's
-- space (CoreUISafeInsets, the HUD's UIScale), so its numbers are HUD units. Where (since 2026-11-06, the user: "under
-- the map"): just under the minimap, right-aligned with it, measured against the live HUD's own boxes twice a second
-- (Hud.lua is not touched); on down past anything already under it; tablets right of their bottom-left map (place()).
-- Falls off a sky run (MissionController "fall"): a black screen of its own (DisplayOrder 95, over the whole HUD)
-- fades in over Rules.Fall.FadeOut on "out", holds Rules.Fall.Hold after "in", fades back over Rules.Fall.FadeIn;
-- back by itself FALL_SAFETY s after an "out" with no "in".
-- Hidden while LocalPlayer TalkActive (TALK) is true, in the menu / garage, and with HIDE HUD on; banners that
-- arrive during a talk wait for it to end.
-- A chase quest (player attribute MissionChase, MissionService): the tracker gives way to UI/MissionChaseBar (centred
-- at the top: the chase's progress and its reward), hidden in the same cases; back to the tracker once the chase is
-- over (a DELIVER waiting for its talk).
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local UIKit = require(script.Parent:WaitForChild("UIKit"))
local ShopIcons = require(script.Parent:WaitForChild("ShopIcons"))
local MissionsFolder = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Missions")
local Config = require(MissionsFolder:WaitForChild("Config"))
local Rules = require(MissionsFolder:WaitForChild("Rules"))
local ChaseBar = require(script.Parent:WaitForChild("MissionChaseBar"))

local C, F = UIKit.C, UIKit.F
local frame, corner, label, new, tween = UIKit.frame, UIKit.corner, UIKit.label, UIKit.new, UIKit.tween

local MissionHud = {}
MissionHud.debugHudRoot = nil :: Frame? -- (tests: the HUD root to place against, instead of PlayerGui's RoadsterUI)
MissionHud.debugTrail = nil :: { string }?

local player = Players.LocalPlayer
local CYAN = C.cyan
local GREEN = Color3.fromRGB(116, 232, 128)
local CHASE_RESERVE = { pc = 118, phone = 92 } -- the chase panel's height (Hud.buildLeft) kept free above the tracker
local GAP = 10
local LOW_TIME = 10
local BAR_LINGER = 0.15 -- (2026-11-07) s the chase bar waits, still, after its chase quest's attributes go (a clear's event may follow)

local function shade(c: Color3, k: number): Color3
	return Color3.new(c.R * k, c.G * k, c.B * k)
end

local function strokeOf(o: Instance, color: Color3, thick: number): UIStroke
	local s = UIKit.stroke(o, color, thick)
	pcall(function()
		(s :: any).BorderStrokePosition = Enum.BorderStrokePosition.Center
	end)
	return s
end

local function lazyController(): any
	local f = script.Parent.Parent:FindFirstChild("Controllers")
	local m = f and f:FindFirstChild("MissionController")
	if not m then
		return nil
	end
	local ok, mod = pcall(require, m)
	return if ok then mod else nil
end

local function lazyUI(name: string): any
	local m = script.Parent:FindFirstChild(name)
	if not m then
		return nil
	end
	local ok, mod = pcall(require, m)
	return if ok then mod else nil
end

---------------------------------------------------------------------------------------------------------------------
-- Icons: MAP's MapIcons when it is there, else a small drawn fallback in the same bar language
---------------------------------------------------------------------------------------------------------------------
local function fallbackIcon(name: string, parent: Instance, s: number, color: Color3): any
	local h = frame(parent, { Name = "Icon_" .. name, Size = UDim2.fromOffset(s, s), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5) })
	local t = math.max(2, math.floor(s * 0.12 + 0.5))
	local function box(w: number, ht: number, rot: number, filled: boolean, round: any)
		local b = frame(h, { Size = UDim2.fromOffset(w, ht), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Rotation = rot })
		corner(b, round)
		if filled then
			b.BackgroundTransparency = 0
			b.BackgroundColor3 = color
			b:SetAttribute("Icon", true)
		else
			local st = UIKit.stroke(b, color, t)
			st:SetAttribute("IconStroke", true)
		end
		return b
	end
	if name == "token" or name == "sky" then
		box(s * 0.5, s * 0.5, 45, true, 2)
	elseif name == "ring" then
		box(s * 0.74, s * 0.74, 0, false, "full")
	elseif name == "zone" or name == "target" then
		box(s * 0.7, s * 0.7, 0, false, "full")
		box(s * 0.22, s * 0.22, 0, true, "full")
	else -- talk: a bubble with a tail
		local b = box(s * 0.78, s * 0.56, 0, false, math.floor(s * 0.2))
		b.Position = UDim2.new(0.5, 0, 0.5, -math.floor(s * 0.06))
		local tail = box(s * 0.16, s * 0.16, 45, true, 1)
		tail.Position = UDim2.new(0.5, -math.floor(s * 0.16), 0.5, math.floor(s * 0.26))
	end
	return h
end

local function drawIcon(name: string, parent: Instance, s: number, color: Color3, fallback: string?, alt: string?): any
	local MapIcons = lazyUI("MapIcons")
	if MapIcons and MapIcons.has and MapIcons.draw then
		-- (alt: the MapIcons name drawn until MAP has `name`, Config iconAlt)
		local use = if MapIcons.has(name) then name elseif alt and MapIcons.has(alt) then alt else nil
		if use then
			local ok, h = pcall(MapIcons.draw, use, parent, s, color)
			if ok and h then
				return h
			end
		end
	end
	return fallbackIcon(fallback or name, parent, s, color)
end

---------------------------------------------------------------------------------------------------------------------
-- Build
---------------------------------------------------------------------------------------------------------------------
type Hud = {
	gui: ScreenGui,
	root: Frame,
	scale: UIScale,
	phone: boolean,
	card: Frame,
	well: Frame,
	icon: any,
	iconName: string?,
	title: TextLabel,
	count: TextLabel,
	timer: TextLabel,
	barTrack: Frame,
	bar: Frame,
	quit: TextButton,
	quitFace: Frame,
	armedUntil: number,
	slot: number?,
	banner: CanvasGroup,
	bannerScale: UIScale,
	bannerTitle: TextLabel,
	bannerSub: TextLabel,
	bannerRule: Frame,
	moneySlot: Frame,
	queue: { { kind: string, data: any } },
	bannerUntil: number,
	cardShown: boolean,
}
local hud: Hud? = nil

local function card3d(parent: Instance, w: number, h: number, fill: Color3, radius: number): (Frame, Frame)
	-- soft shadow, darker lip, face with a top-to-bottom gradient, stroke a darker shade of the fill
	local holder = frame(parent, { Name = "Card", Size = UDim2.fromOffset(w, h) })
	local shadow = frame(holder, { Name = "Shadow", BackgroundTransparency = 0.7, BackgroundColor3 = C.black, Size = UDim2.new(1, 4, 1, 4), Position = UDim2.fromOffset(-2, 4) })
	corner(shadow, radius + 2)
	local lip = frame(holder, { Name = "Lip", BackgroundTransparency = 0, BackgroundColor3 = shade(fill, 0.55), Size = UDim2.fromScale(1, 1), Position = UDim2.fromOffset(0, 3) })
	corner(lip, radius)
	local face = frame(holder, { Name = "Face", BackgroundTransparency = 0.04, BackgroundColor3 = Color3.new(1, 1, 1), Size = UDim2.fromScale(1, 1) })
	corner(face, radius)
	new("UIGradient", { Rotation = 90, Color = ColorSequence.new(shade(fill, 1.35), fill) }, face)
	strokeOf(face, shade(fill, 0.5), 2)
	return holder, face
end

local function build(): Hud
	local playerGui = player:WaitForChild("PlayerGui")
	local gui = new("ScreenGui", { Name = "MissionHud", ResetOnSpawn = false, DisplayOrder = 49, ZIndexBehavior = Enum.ZIndexBehavior.Sibling })
	gui.IgnoreGuiInset = false
	gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	local root = frame(gui, { Name = "Root", Size = UDim2.fromScale(1, 1) })
	local scale = new("UIScale", nil, root)
	gui.Parent = playerGui

	local self: any = { gui = gui, root = root, scale = scale, phone = false, armedUntil = 0, queue = {}, bannerUntil = 0, cardShown = false }

	-- tracker card (built at PC size; a UIScale shrinks it on phones)
	local W, H = 214, 56
	local holder, face = card3d(root, W, H, C.panel, 12)
	holder.Visible = false
	new("UIScale", { Name = "Size" }, holder)
	self.card = holder
	local well = frame(face, { Name = "Well", BackgroundTransparency = 0, BackgroundColor3 = C.charcoal, Size = UDim2.fromOffset(40, 40), AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 8, 0.5, 0) })
	corner(well, "full")
	strokeOf(well, shade(C.charcoal, 0.5), 2)
	-- pressed in: a dark inner shade at the top of the well
	local inner = frame(well, { Name = "Inset", BackgroundTransparency = 0, BackgroundColor3 = C.black, Size = UDim2.fromScale(1, 1) })
	corner(inner, "full")
	new("UIGradient", { Rotation = 90, Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.45), NumberSequenceKeypoint.new(0.5, 1), NumberSequenceKeypoint.new(1, 1) }) }, inner)
	self.well = well
	self.title = label(face, "", 10, F.label, C.muted, { Name = "Title", Position = UDim2.fromOffset(56, 7), Size = UDim2.fromOffset(100, 12) })
	self.count = label(face, "", 20, F.display, C.silver, { Name = "Count", Position = UDim2.fromOffset(56, 20), Size = UDim2.fromOffset(100, 28), TextStrokeColor3 = C.charcoal, TextStrokeTransparency = 0.6 })
	self.timer = label(face, "", 15, F.display, C.silver, { Name = "Timer", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -42, 0.5, 2), Size = UDim2.fromOffset(56, 24), TextXAlignment = UIKit.RIGHT })
	local track = frame(face, { Name = "TimeTrack", BackgroundTransparency = 0, BackgroundColor3 = C.charcoal, AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 56, 1, -6), Size = UDim2.new(1, -100, 0, 3) })
	corner(track, "full")
	local bar = frame(track, { Name = "Fill", BackgroundTransparency = 0, BackgroundColor3 = CYAN, Size = UDim2.fromScale(1, 1) })
	corner(bar, "full")
	self.barTrack, self.bar = track, bar
	-- quit: a round dark-red button with an X of two bars
	local quit = new("TextButton", {
		Name = "Quit", Text = "", AutoButtonColor = false, BackgroundTransparency = 1, Size = UDim2.fromOffset(30, 30),
		AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -8, 0.5, 0), Selectable = true,
	}, face)
	quit.SelectionImageObject = UIKit.blank
	local qf = frame(quit, { Name = "Face", BackgroundTransparency = 0, BackgroundColor3 = Color3.fromRGB(58, 30, 34), Size = UDim2.fromScale(1, 1) })
	corner(qf, "full")
	strokeOf(qf, Color3.fromRGB(29, 15, 17), 2)
	UIKit.cross(qf, 14, 3, C.silver)
	self.quit, self.quitFace = quit, qf
	quit.Activated:Connect(function()
		local h = hud
		if not h then
			return
		end
		local now = os.clock()
		if now < h.armedUntil then
			h.armedUntil = 0
			UIKit.sound("back")
			local Net = require(ReplicatedStorage.Shared:WaitForChild("Net")) :: any
			pcall(Net.send, "MissionQuit")
		else
			h.armedUntil = now + 2
			UIKit.sound("click")
		end
	end)

	-- banner (centre, upper third)
	local banner = new("CanvasGroup", {
		Name = "Banner", BackgroundTransparency = 1, BorderSizePixel = 0, AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.3), Size = UDim2.fromOffset(560, 150), Visible = false, GroupTransparency = 1,
	}, root)
	self.bannerScale = new("UIScale", nil, banner)
	local col = frame(banner, { Size = UDim2.fromScale(1, 1) })
	UIKit.list(col, "y", 6, Enum.HorizontalAlignment.Center, Enum.VerticalAlignment.Center)
	self.bannerTitle = label(col, "", 34, F.display, C.silver, { Name = "Title", Size = UDim2.new(1, 0, 0, 42), TextXAlignment = UIKit.CENTER, LayoutOrder = 1, TextStrokeColor3 = C.charcoal, TextStrokeTransparency = 0.35 })
	self.bannerRule = frame(col, { Name = "Rule", BackgroundTransparency = 0, BackgroundColor3 = CYAN, Size = UDim2.fromOffset(64, 3), LayoutOrder = 2 })
	corner(self.bannerRule, "full")
	self.bannerSub = label(col, "", 15, F.label, C.muted, { Name = "Sub", Size = UDim2.new(1, 0, 0, 18), TextXAlignment = UIKit.CENTER, LayoutOrder = 3, TextStrokeColor3 = C.charcoal, TextStrokeTransparency = 0.5 })
	self.moneySlot = frame(col, { Name = "MoneySlot", AutomaticSize = UIKit.X, Size = UDim2.fromOffset(0, 40), LayoutOrder = 4 })
	self.banner = banner
	return self :: Hud
end

---------------------------------------------------------------------------------------------------------------------
-- Placement against the live HUD
---------------------------------------------------------------------------------------------------------------------
local function hudRoot(): Frame?
	local pg = player:FindFirstChildOfClass("PlayerGui")
	local ui = pg and pg:FindFirstChild("RoadsterUI")
	local screen = ui and ui:FindFirstChild("Root") and (ui :: any).Root:FindFirstChild("Screen")
	local h = screen and screen:FindFirstChild("HUD")
	return if h and h:IsA("Frame") then h else nil
end

type Rect = { x: number, y: number, w: number, h: number, name: string? }

local function rectOf(g: GuiObject, origin: Vector2, s: number): Rect
	local p, z = (g.AbsolutePosition - origin) / s, g.AbsoluteSize / s
	return { x = p.X, y = p.Y, w = z.X, h = z.Y }
end

local function overlaps(a: Rect, b: Rect, m: number): boolean
	return a.x < b.x + b.w + m and b.x < a.x + a.w + m and a.y < b.y + b.h + m and b.y < a.y + a.h + m
end

local SKIP = { Popups = true, Banner = true, Caught = true } -- transient centre pieces (never where the slots are)

local function obstacles(root: Frame, origin: Vector2, s: number, screen: Vector2): ({ Rect }, { [string]: Rect })
	local out, named = {}, {}
	local function add(g: Instance, depth: number)
		for _, c in g:GetChildren() do
			if c:IsA("GuiObject") and c.Visible and not SKIP[c.Name] then
				local r = rectOf(c, origin, s)
				local huge = r.w > screen.X * 0.45 or r.h > screen.Y * 0.45
				if huge and depth < 3 and (c:IsA("Frame") and c.BackgroundTransparency >= 1) then
					add(c, depth + 1)
				elseif r.w > 1 and r.h > 1 and not huge then
					r.name = c.Name
					table.insert(out, r)
					if depth == 1 then
						named[c.Name] = r
					end
				end
			end
		end
	end
	add(root, 1)
	return out, named
end

-- Where (user, play test 2026-11-06: "adjust the quests so its under the map"): just under the minimap, right-aligned
-- with its right edge (PC, consoles, phones). Something already there (the Direct arm's DAILY cell, phones' POLICE in a
-- chase quest, ENTER on the right edge): the card goes on down, just under it; no room on down (phones driving with the
-- DAILY cell, BOOST right under it): beside it, left of it, still just under the map. Tablets (the minimap stands at the
-- bottom left over the steering pad, Hud.placeTabletMap; under it is the pad / the flight joystick): right of the map,
-- its bottom on the map's bottom. No minimap (HIDE HUD hides the card too) or no room: the old slots. Moving back up
-- waits UP_HOLD s of the higher spot staying free (ENTER showing and hiding doesn't bounce it).
local UP_HOLD = 1
local function place(h: Hud)
	local hr = MissionHud.debugHudRoot or hudRoot()
	local s = math.max(0.01, h.scale.Scale)
	local screen = h.root.AbsoluteSize / s
	local card = h.card
	local k = (card:FindFirstChild("Size") :: UIScale).Scale
	local W, H = 214 * k, 56 * k
	if not hr then
		card.Position = UDim2.fromOffset(screen.X - W - 20, 230)
		return
	end
	local origin = h.root.AbsolutePosition
	local obs, named = obstacles(hr, origin, s, screen)
	local function hitAt(p: Vector2): Rect?
		if p.X < 0 or p.Y < 2 or p.X + W > screen.X + 0.5 or p.Y + H > screen.Y - 4 then
			return { x = p.X, y = screen.Y, w = 0, h = 0, name = "edge" } -- (off the screen: nothing further down fits)
		end
		local me = { x = p.X, y = p.Y, w = W, h = H }
		local low: Rect? = nil
		for _, o in obs do
			if overlaps(me, o, 6) and (not low or o.y + o.h > low.y + low.h) then
				low = o
			end
		end
		return low
	end
	local function free(p: Vector2): boolean
		return hitAt(p) == nil
	end
	local pick: Vector2? = nil
	local mm = named.Minimap
	local UI = lazyUI("UIController")
	if mm then
		if UI and UI.tablet == true and mm.y + mm.h / 2 > screen.Y / 2 then
			local p = Vector2.new(mm.x + mm.w + GAP, mm.y + mm.h - H)
			if free(p) then
				pick = p
			end
		else
			-- under the map, then on down past whatever stands under it
			local p = Vector2.new(mm.x + mm.w - W, mm.y + mm.h + GAP)
			local trail = {}
			MissionHud.debugTrail = trail -- (tests: what stood in the way, top down)
			local first: Rect? = nil
			for _ = 1, 10 do
				local hit = hitAt(p)
				table.insert(trail, if hit then string.format("%s @%d", tostring(hit.name), math.floor(hit.y)) else "free")
				if not hit then
					pick = p
					break
				end
				first = first or hit
				if hit.y >= screen.Y then
					break
				end
				p = Vector2.new(p.X, hit.y + hit.h + GAP)
			end
			-- no room on down (phones driving with the DAILY cell: BOOST right under it): beside what stands under the
			-- map, its top on the map's bottom
			local f = first
			if not pick and f and f.y < screen.Y then
				local q = Vector2.new(f.x - GAP - W, mm.y + mm.h + GAP)
				if free(q) then
					pick = q
				end
			end
		end
	end
	if not pick then
		-- (the old slots: under the top-left chase panel, under the top-right button row, left of it, the top)
		local cands: { Vector2 } = {}
		local left = hr:FindFirstChild("Left")
		if left and left:IsA("GuiObject") then
			local r = rectOf(left, origin, s)
			local reserve = if h.phone then CHASE_RESERVE.phone else CHASE_RESERVE.pc
			table.insert(cands, Vector2.new(r.x, r.y + math.max(r.h, reserve) + GAP))
		end
		local tr = hr:FindFirstChild("TopRight")
		local row = tr and tr:FindFirstChild("Buttons")
		if row and row:IsA("GuiObject") then
			local r = rectOf(row, origin, s)
			table.insert(cands, Vector2.new(r.x + r.w - W, r.y + r.h + GAP))
			table.insert(cands, Vector2.new(r.x - GAP - W, r.y))
		end
		table.insert(cands, Vector2.new(screen.X / 2 + 150, 12))
		for _, p in cands do
			if free(p) then
				pick = p
				break
			end
		end
		pick = pick or cands[#cands]
	end
	local p = pick :: Vector2
	-- moving up: only once the higher spot has stayed free UP_HOLD s (and the card's spot now is still free)
	local cur = card.Position
	local now = os.clock()
	local hh: any = h
	local fresh = hh.fresh == true
	hh.fresh = nil
	if not fresh and h.cardShown and math.abs(cur.X.Offset - math.floor(p.X + 0.5)) <= 1 and p.Y < cur.Y.Offset - 1
		and free(Vector2.new(cur.X.Offset, cur.Y.Offset)) then
		hh.upSince = hh.upSince or now
		if now - hh.upSince < UP_HOLD then
			return
		end
	end
	hh.upSince = nil
	local want = UDim2.fromOffset(math.floor(p.X + 0.5), math.floor(p.Y + 0.5))
	if card.Position ~= want then
		card.Position = want
	end
end
MissionHud._place = function()
	if hud then
		place(hud)
	end
end

---------------------------------------------------------------------------------------------------------------------
-- Tracker contents
---------------------------------------------------------------------------------------------------------------------
local function setIcon(h: Hud, name: string, fallback: string?, alt: string?)
	if h.iconName == name then
		return
	end
	if h.icon then
		h.icon:Destroy()
	end
	h.iconName = name
	h.icon = drawIcon(name, h.well, 24, CYAN, fallback, alt)
end

local function fill(h: Hud, st: any)
	local a = st and st.active
	if not a then
		return
	end
	local m = Config.Missions[a.id]
	if not m then
		return
	end
	-- the mission's own MapIcons glyph (m_*); until MAP has it, a drawn one by kind
	local dk = Rules.drawKind(a.id) or m.kind
	setIcon(h, m.icon or "token", if dk == "tokens" then "token" elseif dk == "rings" then "ring" elseif dk == "reach" then "zone" else "talk", m.iconAlt)
	h.title.Text = m.title or string.upper(a.id)
	if a.kind == "talk" then
		local p = Config.People[a.target or m.target]
		h.count.Text = p and p.name or "?"
		h.count.TextColor3 = p and p.color or C.silver
	elseif a.kind == "reach" then
		h.count.Text = if (a.count or 0) > 0 then "1/1" else "0/1"
		h.count.TextColor3 = C.silver
	else
		h.count.Text = string.format("%d/%d", a.count or 0, a.goal or 0)
		h.count.TextColor3 = C.silver
	end
end

local function stepTimer(h: Hud, t: number)
	local ends = player:GetAttribute("MissionEnds")
	local id = player:GetAttribute("MissionId")
	local m = type(id) == "string" and Config.Missions[id] or nil
	if type(ends) ~= "number" or not m or not m.time then
		if h.timer.Visible then
			h.timer.Visible = false
			h.barTrack.Visible = false
		end
		return
	end
	local left = math.max(0, ends - workspace:GetServerTimeNow())
	h.timer.Visible = true
	h.barTrack.Visible = true
	local txt = UIKit.time(math.ceil(left))
	if h.timer.Text ~= txt then
		h.timer.Text = txt
	end
	local low = left <= LOW_TIME
	local col = if low then C.red else C.silver
	if h.timer.TextColor3 ~= col then
		h.timer.TextColor3 = col
	end
	h.timer.TextTransparency = if low then 0.25 - 0.25 * math.cos(t * 9) else 0
	local frac = math.clamp(left / m.time, 0, 1)
	h.bar.Size = UDim2.fromScale(frac, 1)
	h.bar.BackgroundColor3 = if low then C.red else CYAN
end

---------------------------------------------------------------------------------------------------------------------
-- Banners
---------------------------------------------------------------------------------------------------------------------
local function showBanner(h: Hud, kind: string, data: any)
	local m = Config.Missions[data.id]
	for _, c in h.moneySlot:GetChildren() do
		c:Destroy()
	end
	h.moneySlot.Visible = false
	local hold = 2.2
	if kind == "complete" then
		-- the completion sound plays WITH the banner (2026-11-07, user: "i dont hear the sfx on all quests when you complete a
		-- quest. some play but not all"): MissionController played it on the server's "complete", but a talk / deliver quest
		-- completes as its talk opens, and this banner waits for the talk to end (not `talking`), so it came up silent.
		UIKit.sound("reward")
		h.bannerTitle.Text = "MISSION COMPLETE"
		h.bannerTitle.TextColor3 = C.silver
		h.bannerRule.BackgroundColor3 = CYAN
		h.bannerSub.Text = m and m.title or ""
		local amount = math.floor(tonumber(data.reward) or 0)
		-- crates on top of the cash (GETAWAY: 5 Pro crates on every clear), beside it
		local crates = if type(data.crates) == "table" then data.crates else nil
		if crates then
			h.moneySlot.Visible = true
			UIKit.list(h.moneySlot, "x", if h.phone then 10 else 14, nil, Enum.VerticalAlignment.Center)
			local size = if h.phone then 24 else 30
			for crateId, n in crates do
				if type(crateId) == "string" and type(n) == "number" and n > 0 then
					local row = frame(h.moneySlot, { Name = "Crates", AutomaticSize = UIKit.X, Size = UDim2.fromOffset(0, math.ceil(size * 1.3)), LayoutOrder = 2 })
					UIKit.list(row, "x", 4, nil, Enum.VerticalAlignment.Center)
					ShopIcons.draw("crate_" .. string.lower(crateId), row, math.floor(size * 1.4), C.silver).LayoutOrder = 1
					local t = label(row, "+" .. n, size, F.display, GREEN, { AutomaticSize = UIKit.X, Size = UDim2.fromScale(0, 1), LayoutOrder = 2 })
					t.TextStrokeColor3 = shade(GREEN, 0.25)
					t.TextStrokeTransparency = 0.35
				end
			end
		end
		if amount > 0 then
			h.moneySlot.Visible = true
			local row, value = ShopIcons.money(h.moneySlot, 0, if h.phone then 24 else 30, GREEN, "+")
			for _, d in row:GetChildren() do
				if d:IsA("TextLabel") then
					d.TextStrokeColor3 = shade(GREEN, 0.25)
					d.TextStrokeTransparency = 0.35
				end
			end
			-- count up (0.8 s)
			local nv = Instance.new("NumberValue")
			nv.Changed:Connect(function(v)
				value.Text = UIKit.commas(v)
			end)
			tween(nv, 0.8, { Value = amount }, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
			task.delay(1, function()
				nv:Destroy()
			end)
		end
		hold = if crates then 3.4 else 2.8
	else
		-- why it ended (2026-11-07, the user: "I got a something failed notification despite not being arrested yet"): BUSTED for a
		-- real catch, TIME'S UP, POLICE OFF for a chase quest ended by NO POLICE (quit "police"), else MISSION FAILED (its title under it)
		local why = data and data.reason
		h.bannerTitle.Text = if kind == "fail" and why == "time" then "TIME'S UP"
			elseif kind == "fail" and why == "caught" then "BUSTED"
			elseif kind == "quit" then "POLICE OFF"
			else "MISSION FAILED"
		h.bannerTitle.TextColor3 = C.red
		h.bannerRule.BackgroundColor3 = C.red
		h.bannerSub.Text = m and m.title or ""
	end
	local b = h.banner
	b.Visible = true
	b.GroupTransparency = 1
	h.bannerScale.Scale = 0.7
	tween(b, 0.25, { GroupTransparency = 0 })
	tween(h.bannerScale, 0.45, { Scale = 1 }, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
	h.bannerUntil = os.clock() + hold + 0.5
	task.delay(hold, function()
		if b.Parent and not (h :: any).frozen then -- (a preview holds it)
			tween(b, 0.4, { GroupTransparency = 1 })
		end
	end)
end

-- The fall fade (its own ScreenGui, made the first time)
local FALL_SAFETY = 2.5
local fade: Frame? = nil
local fadeSafety = 0
local fadeSeq = 0
local function fadeFrame(): Frame
	local f = fade
	if f and f.Parent and f.Parent.Parent then
		return f
	end
	local gui = Instance.new("ScreenGui")
	gui.Name = "MissionFade"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 95
	gui.IgnoreGuiInset = true
	gui.ScreenInsets = Enum.ScreenInsets.None
	local black = Instance.new("Frame")
	black.Name = "Black"
	black.Size = UDim2.fromScale(1, 1)
	black.BackgroundColor3 = Color3.new(0, 0, 0)
	black.BackgroundTransparency = 1
	black.BorderSizePixel = 0
	black.Parent = gui
	gui.Parent = player:WaitForChild("PlayerGui")
	fade = black
	return black
end
local function fadeTo(transparency: number, seconds: number)
	TweenService:Create(fadeFrame(), TweenInfo.new(seconds, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut), {
		BackgroundTransparency = transparency,
	}):Play()
end
local function onFall(data: any)
	local f = Rules.Fall
	if data and data.phase == "out" then
		fadeSeq += 1
		fadeSafety = os.clock() + FALL_SAFETY
		fadeTo(0, f.FadeOut)
	else
		local seq = fadeSeq
		fadeSafety = 0
		task.delay(f.Hold, function()
			if seq == fadeSeq then
				fadeTo(1, f.FadeIn)
			end
		end)
	end
end
MissionHud.debugFade = function(): any
	return { transparency = fade and fade.BackgroundTransparency, safety = fadeSafety, seq = fadeSeq }
end

local function onChanged(kind: string, data: any)
	if kind == "fall" then
		onFall(data)
		return
	end
	local h = hud
	if not h then
		return
	end
	if kind == "complete" or (kind == "fail" and data and data.reason ~= "missing") or (kind == "quit" and data and data.reason == "police") then
		table.insert(h.queue, { kind = kind, data = data })
	end
	-- a cleared ESCAPE: its bar fills to the end before it goes (2026-11-07, MissionChaseBar.finish)
	local cm = if kind == "complete" and data and type(data.id) == "string" then Config.Missions[data.id] else nil
	if cm and cm.kind == "escape" then
		ChaseBar.finish(data.id)
	end
	local MC = lazyController()
	fill(h, MC and MC.state())
end

---------------------------------------------------------------------------------------------------------------------
-- Per frame
---------------------------------------------------------------------------------------------------------------------
local lastPlace = 0
local lastStep = 0
local function step(t: number)
	local dt = math.clamp(t - lastStep, 0, 0.25)
	lastStep = t
	if fadeSafety > 0 and os.clock() > fadeSafety then
		fadeSafety = 0 -- (no "in" came: never leave the screen black)
		fadeTo(1, Rules.Fall.FadeIn)
	end
	local h = hud
	if not h or (h :: any).frozen then
		return
	end
	-- the HUD's scale (UIController) and phone layout
	local UI = lazyUI("UIController")
	local s = if UI and type(UI.scale) == "number" then UI.scale else 1
	if h.scale.Scale ~= s then
		h.scale.Scale = s
	end
	local phone = UI and UI.phone == true or false
	if phone ~= h.phone then
		h.phone = phone
		h.slot = nil
		local k = if phone then 0.82 else 1
		(h.card:FindFirstChild("Size") :: UIScale).Scale = k
		h.bannerTitle.TextSize = if phone then 24 else 34
	end
	local abs = h.gui.AbsoluteSize
	local size = UDim2.fromOffset(abs.X / s, abs.Y / s)
	if h.root.Size ~= size then
		h.root.Size = size
	end
	local mode = player:GetAttribute("ClientMode")
	local world = mode == nil or mode == "Driving" or mode == "OnFoot"
	local talking = player:GetAttribute("TalkActive") == true
	local hidden = player:GetAttribute("SettingHideHud") == true
	local MC = lazyController()
	local st = MC and MC.state()
	-- a chase quest: the chase bar instead of the tracker
	local chaseOn = player:GetAttribute("MissionChase") == true and st ~= nil and st.active ~= nil
	local hb: any = h -- (the bar's linger, barGone)
	if world and not talking and not hidden and chaseOn then
		hb.barGone = nil
		ChaseBar.show(st.active.id)
		ChaseBar.step(dt)
	elseif ChaseBar.finishing() then
		hb.barGone = nil
		ChaseBar.step(dt) -- (a cleared ESCAPE: full for a moment, then hidden here)
	elseif ChaseBar.shown() then
		-- (2026-11-07) a clear's "complete" can come a frame after its attributes have gone: the bar waits BAR_LINGER s, still, before
		-- it goes, so a cleared ESCAPE goes straight on to full (ChaseBar.finish) instead of blinking out first
		local gone = hb.barGone or os.clock()
		hb.barGone = gone
		if os.clock() - gone >= BAR_LINGER then
			hb.barGone = nil
			ChaseBar.hide()
		end
	end
	local showCard = world and not talking and not hidden and st ~= nil and st.active ~= nil and not chaseOn
	if showCard ~= h.cardShown then
		h.cardShown = showCard
		h.card.Visible = showCard
		if showCard then
			fill(h, st)
			local hf: any = h
			hf.fresh = true -- (placed at once, no hold)
			lastPlace = -math.huge
		end
	end
	if showCard then
		if t - lastPlace >= 0.5 then
			lastPlace = t
			place(h)
		end
		stepTimer(h, t)
		local armed = os.clock() < h.armedUntil
		local qc = if armed then C.red else Color3.fromRGB(58, 30, 34)
		if h.quitFace.BackgroundColor3 ~= qc then
			h.quitFace.BackgroundColor3 = qc
		end
	end
	-- queued banners wait for the talk to end and for the one on screen
	if #h.queue > 0 and world and not talking and os.clock() >= h.bannerUntil then
		local q = table.remove(h.queue, 1) :: any
		showBanner(h, q.kind, q.data)
	end
	if h.banner.Visible and os.clock() > h.bannerUntil and #h.queue == 0 then
		h.banner.Visible = false
	end
end

-- Previews / tests: draw a state without the server.
function MissionHud.preview(st: any, banner: { kind: string, data: any }?)
	local h = hud
	if not h then
		return
	end
	local hh: any = h
	hh.frozen = true -- (the per-frame step leaves a preview alone)
	h.card.Visible = st ~= nil
	h.cardShown = st ~= nil
	if st then
		fill(h, st)
		hh.fresh = true
		place(h)
		stepTimer(h, 0)
	end
	if banner then
		showBanner(h, banner.kind, banner.data)
	end
end
function MissionHud.debugHud(): any
	return hud
end

function MissionHud:Start()
	hud = build()
	local MC = lazyController()
	if MC and MC.changed then
		MC.changed:Connect(onChanged)
	end
	RunService.RenderStepped:Connect(function()
		local ok, err = pcall(step, os.clock())
		if not ok then
			warn("[MissionHud]", err)
		end
	end)
end

return MissionHud
