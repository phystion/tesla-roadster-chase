--!strict
-- CrewPanel: crews (2026-11-06, the "cops reward timer + community + crew" local copy; user: "add a secition where
-- palyers can Join Crew, Create Crew , and Leaderboard for Top Gangs which takes a collection of players Best Chase,
-- There should be crew names, crew tag (max 3 letters), and a invite code people type to join"). The HUD's CREW button
-- opens it (PanelHost "Crew"). The rules are Shared/CrewConfig's: the server (CrewService) checks the same ones.
-- Laid out after another game's Clubs page (the user, with a picture of it: "instead of top Gangs make it say
-- Leaderboard. Join Crew and Create Crew should be same option at least initially break upcreate Crew better too.
-- Reference how its done in image but obviously adjust to our criteria and ui style"): wider than the other panels, so
-- two cards fit side by side.
-- Tabs (L1 / R1 on a pad): not in a crew JOIN / CREATE and LEADERBOARD; in one MY CREW and LEADERBOARD.
--   JOIN / CREATE: the create card on the left (the crew emblem in a framed well, CREATE YOUR OWN CREW, CREATE) and the
--   join card on the right (JOIN A CREW: the invite code box and JOIN, lit once the code is whole).
--   CREATE (after pressing it) is two steps (four since 11-07: the colour and the picture after the tag, below). The left card becomes the crew as you make it: the emblem, [TAG], the name,
--   and the tag before your name as it shows over your car and character. The right card holds the step: 1/2 the name
--   (NEXT), 2/2 the tag (CREATE), each box with its rule under it (ticked once the box passes). BACK, or B on a pad,
--   goes a step back and keeps what was typed; a name the server refuses (taken, against the rules) sends you back to 1.
--   MY CREW: the crew's tag and name, members (n / max), its total Best Chase and its LEADERBOARD place; the invite
--   code (select it to copy); the members by Best Chase (the owner starred, you striped); LEAVE (press twice).
--   LEADERBOARD (named TOP GANGS until 11-06; the old name stays in some server comments): place, the crew's name (no
--   tag: user, 11-06, "make leaderboard dont have the blue next to name"), members, total Best Chase in $ (the sum of
--   its members'; the order); your crew striped.
-- A refusal shows one short red line (WHY); typing again clears it.
-- Round 3 (11-06, user: "tag make it centered, not sure what this icon is delete it. make leaderboard dont have the blue
-- next to name. Yes make leaderboard by $. the backdrop for 1 doesnt look good make it look mroe futuristic. or car
-- like. I dont like the nametag either should be [] brackets in blue. mkae top bar crew smaller on mobile"): the tag is
-- "[TAG]" with the brackets blue everywhere it shows (CrewConfig.tagRich; the names over characters and cars too:
-- CrewNametagController, CarVisualController), the preview's name line has no car icon and is centred, the tag box
-- and the rules are centred, the place is a racing "P1" plate (place), and on phones the tabs sit in the title row.
-- A crew on the LEADERBOARD opens (11-07, user: "you cant even see the members of the crew in the leaderboards"): a
-- tap, click or pad A on its row (a chevron at the row's end) shows that crew in the LEADERBOARD tab like MY CREW
-- without the invite code and LEAVE: a header card ([TAG] name, members, total, its P plate) with a round back chevron
-- at its left, then the members by Best Chase (the owner starred, you striped). Back = that chevron, a pad's B, or the
-- LEADERBOARD tab; the list comes back where it was scrolled. The server's CrewView (one crew by id, cached there);
-- the panel keeps each answer VIEW_FRESH s.
-- The crew's picture (11-07, user: "make it so for crews, players can upload their own image associated with the crew
-- thats a decal id or image id idk which ones better. So on leaderboard it shows #1 -> then the image and the name and
-- [] abbreviation under it. sorted by money which it is sorted by now for leaderboard"): a square tile (picTile) on
-- each LEADERBOARD row ("#1", the picture, the name with [TAG] under it, members, total, chevron; the order unchanged),
-- in MY CREW's header and an opened crew's header. No picture, or one that doesn't load: the tag's letters on the tile.
-- The crew's colour (11-07, user: "for crews can you make it so people can set a color -> for their crew it should show
-- [crew index] name"): the whole tag, brackets and letters, in the crew's colour wherever it shows (the headers, the
-- LEADERBOARD's [TAG], the names over characters and cars); Default = the blue it had.
-- Colour and picture are asked once, in CREATE (11-07, user: "For crew color and Decal id/crew image it should be only
-- prompted once in the setup -> like how you put name /abbreviation"; they were the owner's PICTURE and COLOUR cards in
-- MY CREW, every visit): CREATE is four steps, 1/4 the name, 2/4 the tag, 3/4 the colour (a round swatch per
-- CrewConfig.Colors, outlined a darker shade of itself, the pick ringed; its own sound, UISounds "swatch"), 4/4 the
-- picture (CrewConfig.Picture.Defaults: a few of the game's own emblems to pick, or a DECAL ID typed (a bare number,
-- rbxassetid://N or a pasted link: the box keeps the number); nothing picked = the tag's letters on the tile) and
-- CREATE. The left card shows the crew as it will be (from 3/4 its picture tile, the tag in its colour). The server's
-- CrewCreate checks both (the palette; an Image or Decal, CrewConfig.Picture); a refused picture sends you back to 4/4,
-- a refused name to 1/4. MY CREW asks nothing. Crews made before keep what they have.
-- Sounds (11-07, user: "use a different sfx when changing the crew color. Not sure if another crew ui uses that but if it
-- does just use default"): the swatches play "swatch"; crew made / joined play only the button's own click (they played
-- "confirm" too).
-- Testers (2026-11-09; user: "Also in Crews, a player that is a tester it stats [TESTER] also next to their name"): in
-- the member lists (MY CREW, a crew opened from the LEADERBOARD) a tester's name is followed by "[TESTER]" in the
-- flowing greens of the [TESTER] line over their head (Shared/Roles: the server's Tester attribute for a player in this
-- server, else the role list). The name gives up room for it (cut with "..." first); nobody else changes.
local Players = game:GetService("Players")
local GuiService = game:GetService("GuiService")
local TextService = game:GetService("TextService")

local UIKit = require(script.Parent:WaitForChild("UIKit"))
local ShopIcons = require(script.Parent:WaitForChild("ShopIcons"))
local PanelHost = require(script.Parent:WaitForChild("PanelHost"))
local TextField = require(script.Parent:WaitForChild("TextField"))
local Net = require(UIKit.Shared:WaitForChild("Net"))
local CrewConfig = require(UIKit.Shared:WaitForChild("CrewConfig"))
local Roles = require(UIKit.Shared:WaitForChild("Roles"))

local C, F = UIKit.C, UIKit.F
local frame, label, corner, list, new = UIKit.frame, UIKit.label, UIKit.corner, UIKit.list, UIKit.new
local X = Enum.AutomaticSize.X
local player = Players.LocalPlayer

local CrewPanel = {}
CrewPanel.__index = CrewPanel

local TAB_WORD = { join = "JOIN / CREATE", mine = "MY CREW", top = "LEADERBOARD" }
local WHY = {
	name = "NAME: " .. CrewConfig.Name.Min .. "-" .. CrewConfig.Name.Max .. " LETTERS / NUMBERS",
	tag = "TAG: " .. CrewConfig.Tag.Min .. "-" .. CrewConfig.Tag.Max .. " LETTERS",
	filtered = "NAME OR TAG NOT ALLOWED", -- (the server's filter check doesn't say which one)
	taken = "NAME TAKEN",
	code = "CODE NOT FOUND",
	full = "CREW FULL",
	increw = "LEAVE YOUR CREW FIRST",
	nocrew = "NOT IN A CREW",
	cash = "NOT ENOUGH CASH",
	try = "TRY AGAIN",
	busy = "TRY AGAIN",
	gone = "CREW NOT FOUND",
	owner = "OWNER ONLY",
	picid = "NOT AN ID",
	pictype = "IMAGE OR DECAL IDS ONLY",
	picnone = "ID NOT FOUND",
	color = "TRY AGAIN",
	member = "NOT IN YOUR CREW",
	kicked = "REMOVED FROM THIS CREW",
}
-- making a crew: each step's title, and the rule under its box
local STEP_WORD = { "NAME YOUR CREW", "PICK A TAG", "PICK A COLOR", "CREW PICTURE" }
local RULE = {
	name = CrewConfig.Name.Min .. "-" .. CrewConfig.Name.Max .. " letters or numbers",
	tag = CrewConfig.Tag.Min .. "-" .. CrewConfig.Tag.Max .. " letters, shown before your name",
}
-- the panel (wider than the other panels: the two cards of JOIN / CREATE side by side)
local PANEL = { phoneW = 620, phoneH = 372, pcW = 700, pcH = 580 }
local TOP_FRESH = 20 -- s before LEADERBOARD asks the server again (the server reads the board once a minute)
local LEAVE_ARM = 3 -- s the second LEAVE press has
local VIEW_FRESH = 20 -- s a crew opened from the LEADERBOARD shows its last answer before asking the server again

-- colours: the owner's star; the empty tag's letters ("[---]" while none is typed, C.dim)
local GOLD = Color3.fromRGB(255, 205, 80)
local DIM_HEX = "#545A63"
-- the place plates (place): 1-3 metal, light upper half and darker lower half (light, dark); the rest smoked
local PLATE_METAL = {
	{ Color3.fromRGB(255, 232, 140), Color3.fromRGB(222, 166, 44) }, -- gold
	{ Color3.fromRGB(244, 247, 251), Color3.fromRGB(160, 168, 180) }, -- silver
	{ Color3.fromRGB(248, 192, 142), Color3.fromRGB(176, 100, 52) }, -- bronze
}
local PLATE_SLANT = 16 -- degrees the plate's ends lean

local function shade(c: Color3, k: number): Color3
	return Color3.new(c.R * k, c.G * k, c.B * k)
end

-- The leader's options (2026-11-12, user: "make it so there are crew options for kicking players. or changing leader that
-- can do that"): in MY CREW the leader has two round buttons at the end of every other member's row, a gold crown (make
-- them the leader: the crown by the leader's name) and a red X (kick). 2026-11-14 (user: "make it so that the star icon is
-- really a crown and make it centered. make sure the two kick and make leader are scaled properly on all devices, and also
-- make it so it has a separate popup for are you sure you want to kick x, or make x leader? , instead of current popup"):
-- the star became a drawn crown (UIKit.crownIcon); the two discs are the same share of their row on every device (MANAGE:
-- the disc's size in the panel's units; on touch each has an unseen touch-sized press area round it instead of growing, so
-- a phone's rows keep their height); a press opens a question over the panel (CrewPanel:confirm: the member's picture,
-- "ARE YOU SURE YOU WANT TO KICK NAME?" / "... MAKE NAME LEADER?", CANCEL and the red KICK / gold MAKE LEADER), in place of
-- the press-twice line under the list. The server checks it all (CrewKick / CrewLeader: the leader only).
UIKit.STYLE.crewLead = { bg = C.charcoal, hover = C.raised, bgT = 0.15, text = GOLD, stroke = GOLD, strokeT = 0.1 }
UIKit.STYLE.crewLeadGo = { bg = GOLD, hover = Color3.fromRGB(255, 220, 120), bgT = 0, text = C.charcoal, stroke = shade(GOLD, 0.6), strokeT = 0 }
UIKit.STYLE.crewKickGo = { bg = C.red, hover = C.red, bgT = 0, text = C.white, stroke = shade(C.red, 0.6), strokeT = 0 }
-- disc = a manage button's diameter; gap = between the two; edge = from the row's right end; crown / cross = the icon's share of
-- the disc; thick = the cross's bars' share
local MANAGE = { phone = 28, pc = 32, gap = 6, edge = 12, crown = 0.66, cross = 0.42, thick = 0.09 }
local CONFIRM = {
	kick = { ask = "ARE YOU SURE YOU WANT TO", line = "KICK %s?", go = "KICK", style = "crewKickGo" },
	lead = { ask = "ARE YOU SURE YOU WANT TO", line = "MAKE %s LEADER?", go = "MAKE LEADER", style = "crewLeadGo" },
}

local function centreStroke(s: any)
	pcall(function()
		s.BorderStrokePosition = Enum.BorderStrokePosition.Center
	end)
end

-- A card standing off the panel: a darker lip under the face, the face shaded top to bottom, its outline a darker
-- shade of the face. stripe = a cyan bar down its left (you / your crew).
local function card(parent: Instance, name: string, x: number, y: number, w: number, h: number, stripe: boolean?): any
	local lip = frame(parent, {
		Name = name .. "_Lip", BackgroundTransparency = 0.2, BackgroundColor3 = C.charcoal,
		Size = UDim2.fromOffset(w, h), Position = UDim2.fromOffset(x, y + 3),
	})
	corner(lip, 10)
	local f = frame(parent, {
		Name = name, BackgroundTransparency = 0.08, BackgroundColor3 = C.raised,
		Size = UDim2.fromOffset(w, h), Position = UDim2.fromOffset(x, y),
	})
	corner(f, 10)
	new("UIGradient", { Rotation = 90, Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(196, 200, 206)) }, f)
	centreStroke(UIKit.stroke(f, shade(C.raised, 0.62), 1, 0))
	if stripe then
		local s = frame(f, { Name = "Stripe", BackgroundTransparency = 0, BackgroundColor3 = C.cyan, Size = UDim2.new(0, 4, 1, -14), Position = UDim2.fromOffset(6, 7) })
		corner(s, 2)
	end
	return f
end

-- A card's title strip (JOIN A CREW): a darker band across its top, a hairline under it, the title on its left.
local function header(parent: Instance, text: string, w: number, h: number, P: boolean)
	local strip = frame(parent, {
		Name = "Strip", BackgroundTransparency = 0, BackgroundColor3 = C.panel, Size = UDim2.fromOffset(w - 2, h - 1),
		Position = UDim2.fromOffset(1, 1),
	})
	corner(strip, 9)
	-- (its lower corners square: a plain band over them)
	frame(strip, {
		Name = "Square", BackgroundTransparency = 0, BackgroundColor3 = C.panel, Size = UDim2.new(1, 0, 0, math.ceil(h / 2)),
		Position = UDim2.new(0, 0, 1, -math.ceil(h / 2)),
	})
	frame(strip, { Name = "Hairline", BackgroundTransparency = 0, BackgroundColor3 = C.hair, Size = UDim2.new(1, 0, 0, 1), Position = UDim2.new(0, 0, 1, -1) })
	label(strip, text, if P then 11 else 12, F.label, C.muted, { Name = "Title", Size = UDim2.new(1, -28, 1, 0), Position = UDim2.fromOffset(14, 0) })
end

-- The crew emblem (the CREW icon) in a dark well with a thin mark at each corner: the left card's picture.
local function emblemWell(parent: Instance, x: number, y: number, w: number, h: number, P: boolean): any
	local well = frame(parent, {
		Name = "Emblem", BackgroundTransparency = 0.2, BackgroundColor3 = C.charcoal, Size = UDim2.fromOffset(w, h),
		Position = UDim2.fromOffset(x, y),
	})
	corner(well, 8)
	local inset, arm = if P then 8 else 12, if P then 10 else 14
	for _, c in { { 0, 0 }, { 1, 0 }, { 0, 1 }, { 1, 1 } } do
		local ax, ay = c[1], c[2]
		local pos = UDim2.new(ax, if ax == 0 then inset else -inset, ay, if ay == 0 then inset else -inset)
		for _, size in { UDim2.fromOffset(arm, 2), UDim2.fromOffset(2, arm) } do
			frame(well, { Name = "Mark", BackgroundTransparency = 0, BackgroundColor3 = C.dim, Size = size, AnchorPoint = Vector2.new(ax, ay), Position = pos })
		end
	end
	ShopIcons.draw("crew", well, math.floor(math.min(w * 0.62, h * 0.7)), C.silver)
	return well
end

-- A button's word with a chevron before it (BACK) or after it (NEXT); the button's style recolours both.
local function chevronWord(btn: any, word: string, dir: string, ts: number)
	local content = frame(btn, { Name = "Content", Size = UDim2.fromScale(1, 1) })
	list(content, "x", math.floor(ts * 0.45), Enum.HorizontalAlignment.Center, Enum.VerticalAlignment.Center)
	UIKit.chevron(content, dir, math.floor(ts * 1.1), 2, C.silver).LayoutOrder = if dir == "left" then 1 else 3
	label(content, word, ts, F.display, C.silver, { Name = "Word", AutomaticSize = X, Size = UDim2.fromScale(0, 1), LayoutOrder = 2 })
	UIKit.style(btn)
end

-- CREATE on a button: the word, and the cost when crews cost cash (CrewConfig.Create.Cost; 0 = free).
local function createWord(btn: any, ts: number)
	local cost = CrewConfig.Create.Cost or 0
	local content = frame(btn, { Name = "Content", Size = UDim2.fromScale(1, 1) })
	list(content, "x", 8, Enum.HorizontalAlignment.Center, Enum.VerticalAlignment.Center)
	label(content, "CREATE", ts, F.display, C.silver, { Name = "Word", AutomaticSize = X, Size = UDim2.fromScale(0, 1), LayoutOrder = 1 })
	if cost > 0 then
		ShopIcons.money(content, cost, ts, C.silver, nil, nil, { LayoutOrder = 2 })
	end
	UIKit.style(btn)
end

-- [TAG] as words in the crew's colour (color = its CrewConfig.Colors id; CrewConfig.tagRich; was a filled badge until
-- 11-06, then blue brackets: "I dont like the nametag either should be [] brackets in blue")
local function tagLabel(parent: Instance, tag: string, size: number, props: any?, color: any?): any
	local l = label(parent, CrewConfig.tagRich(tag, nil, color), size, F.display, C.silver, {
		Name = "Tag", RichText = true, AutomaticSize = X, Size = UDim2.fromScale(0, 1),
	})
	if props then
		for k, v in props do
			l[k] = v
		end
	end
	return l
end

local function headshot(parent: Instance, userId: any, d: number, props: any?): any
	local img = new("ImageLabel", {
		Name = "Head", BackgroundTransparency = 0.2, BackgroundColor3 = C.charcoal, Size = UDim2.fromOffset(d, d),
		Image = "rbxthumb://type=AvatarHeadShot&id=" .. tostring(userId) .. "&w=48&h=48",
	}, parent)
	corner(img, "full")
	if props then
		for k, v in props do
			img[k] = v
		end
	end
	return img
end

-- A crew's picture on a square tile (the LEADERBOARD rows, the crew headers, the owner's preview): the tag's letters on
-- a dark tile (or the CREW icon without a tag), the picture over them once it has loaded (cropped to the square, the
-- tile's corners). An Image shows its own texture and, if that hasn't loaded in Picture.LoadWait s, its Roblox
-- thumbnail; a Decal its thumbnail (CrewConfig.pictureUri). preview = an id typed but not set yet (its thumbnail: the
-- type isn't known until the server looks it up). Returns the tile.
local function picTile(parent: Instance, c: any, d: number, props: any?, preview: number?): any
	local r = math.clamp(math.floor(d * 0.2), 6, 12)
	local tile = frame(parent, {
		Name = "Pic", BackgroundTransparency = 0, BackgroundColor3 = C.charcoal, Size = UDim2.fromOffset(d, d),
	})
	corner(tile, r)
	centreStroke(UIKit.stroke(tile, shade(C.charcoal, 0.55), 1, 0))
	local tag = if type(c) == "table" and type(c.tag) == "string" then (string.gsub(c.tag, "[^%w]", "")) else ""
	local back: any
	if tag ~= "" then
		back = label(tile, tag, math.max(8, math.floor(d * 0.3)), F.display, C.muted, {
			Name = "Letters", TextScaled = true, Size = UDim2.new(1, -math.floor(d * 0.24), 1, -math.floor(d * 0.24)),
			AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), TextXAlignment = UIKit.CENTER,
		})
		new("UITextSizeConstraint", { MaxTextSize = math.max(8, math.floor(d * 0.32 * UIKit.textK + 0.5)), MinTextSize = 6 }, back)
	else
		back = ShopIcons.draw("crew", tile, math.floor(d * 0.6), C.dim)
	end
	local uri: string? = nil
	local thumb: string? = nil
	if preview then
		uri = CrewConfig.pictureUri(preview, 13) -- (a thumbnail serves either kind)
	elseif type(c) == "table" then
		uri = CrewConfig.pictureUri(c.pic, c.picType)
		thumb = if c.picType == 1 then CrewConfig.pictureUri(c.pic, 1, true) else nil
	end
	if uri then
		local img = new("ImageLabel", {
			Name = "Image", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Image = uri,
			ScaleType = Enum.ScaleType.Crop, ZIndex = 2,
		}, tile)
		corner(img, r)
		local function loaded()
			if back and back.Parent then
				back.Visible = not img.IsLoaded
			end
		end
		img:GetPropertyChangedSignal("IsLoaded"):Connect(loaded)
		loaded()
		if thumb then
			task.delay(CrewConfig.Picture.LoadWait, function()
				if img.Parent and not img.IsLoaded and img.Image == uri then
					img.Image = thumb :: string
				end
			end)
		end
	end
	if props then
		for k, v in props do
			tile[k] = v
		end
	end
	return tile
end

-- The place on the LEADERBOARD as a racing position plate (user, 11-06: "the backdrop for 1 doesnt look good make it
-- look mroe futuristic. or car like"): "P1" on a plate whose ends lean like a timing tower's; 1-3 in gold / silver /
-- bronze metal (a light upper half over a darker lower half with a bright line between, like polished chrome), the
-- rest smoked dark. The leaning ends: a tilted bar cut by the holder's top and bottom (the holder clips it).
local function place(parent: Instance, rank: number, w: number, h: number, size: number, props: any?): any
	local holder = frame(parent, { Name = "Place", Size = UDim2.fromOffset(w, h), ClipsDescendants = true })
	local metal = PLATE_METAL[rank]
	local a = math.rad(PLATE_SLANT)
	local bar = frame(holder, {
		Name = "Plate", BackgroundTransparency = 0, BackgroundColor3 = Color3.new(1, 1, 1),
		Size = UDim2.fromOffset(math.floor((w - h * math.tan(a)) * math.cos(a)), h * 3),
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Rotation = PLATE_SLANT,
	})
	local top = if metal then metal[1] else C.raised
	local low = if metal then metal[2] else C.charcoal
	local shine = if metal then 0.35 else 0.06 -- (the smoked plates only a faint line)
	-- (the bar is three times the holder's height: the middle third shows; the gradient runs straight down the screen)
	new("UIGradient", {
		Rotation = 90 - PLATE_SLANT,
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, top),
			ColorSequenceKeypoint.new(0.47, top:Lerp(Color3.new(1, 1, 1), shine)),
			ColorSequenceKeypoint.new(0.5, top:Lerp(Color3.new(1, 1, 1), shine * 1.6)),
			ColorSequenceKeypoint.new(0.505, low),
			ColorSequenceKeypoint.new(1, shade(low, 0.8)),
		}),
	}, bar)
	label(holder, "P" .. tostring(rank), size, F.display, if metal then C.charcoal else C.silver, {
		Name = "Rank", Size = UDim2.fromScale(1, 1), TextXAlignment = UIKit.CENTER, ZIndex = 2,
	})
	if props then
		for k, v in props do
			holder[k] = v
		end
	end
	return holder
end

function CrewPanel.new(ui: any): any
	local self = setmetatable({}, CrewPanel) :: any
	self.ui = ui
	local P = ui.phone
	local PW = if P then PANEL.phoneW else PANEL.pcW
	self.shell = PanelHost.shell(ui, { name = "Crew", icon = "crew", title = "CREW", w = PW, h = if P then PANEL.phoneH else PANEL.pcH })
	local shell = self.shell
	shell.panel.Active = true -- taps on the panel stay on it (only a tap outside closes it)
	local pd = shell.pd
	local body = shell.body
	local bodyY = body.Position.Y.Offset
	self:clearList(PW)
	local top
	if P then
		-- phones: the tabs sit in the title row, right of CREW and left of the X: one row instead of two (user, 11-06:
		-- "mkae top bar crew smaller on mobile")
		local hh = shell.close.Size.Y.Offset
		local ok, tb = pcall(function()
			return TextService:GetTextSize("CREW", math.floor(15 * UIKit.textK + 0.5), F.display, Vector2.new(400, 100))
		end)
		local x0 = pd + hh + 4 + math.ceil(if ok then tb.X else 60) + 14
		local x1 = PW + shell.close.Position.X.Offset - hh - 8 -- (the X's left edge)
		self.tabH, self.tabW = hh, x1 - x0
		self.tabBar = frame(shell.panel, { Name = "Tabs", Size = UDim2.fromOffset(self.tabW, hh), Position = UDim2.fromOffset(x0, pd) })
		top = bodyY
	else
		-- PC / tablets: the tab row above the scrolling body
		local tabH = ui:_t(38)
		self.tabH, self.tabW = tabH, shell.W + 8
		self.tabBar = frame(shell.panel, { Name = "Tabs", Size = UDim2.new(1, -pd * 2, 0, tabH), Position = UDim2.fromOffset(pd, bodyY) })
		top = bodyY + tabH + 12
	end
	body.Position = UDim2.fromOffset(pd, top)
	body.Size = UDim2.new(1, -pd * 2, 1, -(top + pd))
	self.bodyH = shell.panel.Size.Y.Offset - top - pd -- the body's height on screen (JOIN / CREATE's cards fill it)
	self.crew = nil
	self.loading = true
	self.tab = if player:GetAttribute("CrewId") then "mine" else "join"
	self.step = nil -- making a crew: 1 the name, 2 the tag (nil: the JOIN / CREATE page)
	self.joinCode, self.newName, self.newTag = "", "", ""
	self.newColor = CrewConfig.Color.Default -- making a crew: the colour picked (3/4)
	self.newPicDefault = nil :: number? -- making a crew: a default picture picked (4/4)
	self.picText = "" -- making a crew: the decal id being typed (4/4)
	self.view = nil -- a crew opened from the LEADERBOARD: { id, row = its board row, crew = CrewView's answer?, why? }
	self.viewCache = {} -- crew id -> { at, crew }
	self.openBtn = {} -- crew id -> its LEADERBOARD row's button (the pad's selection back on it)
	self.conns = {
		player:GetAttributeChangedSignal("CrewId"):Connect(function()
			self:fetchInfo()
		end),
	}
	self:render()
	self:fetchInfo()
	return self
end

-- Tablets with Roblox's leaderboard on (UI:listCovers): the panel moves left until its right edge clears the list (the
-- shell only moves the X; this panel is wide enough for the list to cover JOIN). Where the left side has no room for
-- all of it, the X still keeps left of the list, as the shell does it.
function CrewPanel:clearList(PW: number)
	local ui, shell = self.ui, self.shell
	local rootW = ui.root.Size.X.Offset
	if rootW <= 100 or not (ui.listCovers and ui:listCovers()) then
		return
	end
	local cut = ui:listCut()
	local free = rootW / 2 - cut - 10 -- room right of the screen's middle before the list
	local shift = math.ceil(math.clamp(PW / 2 - free, 0, math.max(0, rootW / 2 - PW / 2 - 10)))
	if shift <= 0 then
		return
	end
	shell.panel.Position = UDim2.new(0.5, -shift, 0.5, 0)
	local closeRight = math.max(shell.pd, math.ceil(cut - ((rootW - PW) / 2 + shift)))
	shell.close.Position = UDim2.new(1, -closeRight, 0, shell.pd)
end

function CrewPanel:destroy()
	self.dead = true
	for _, c in self.conns or {} do
		c:Disconnect()
	end
	self.shell.panel:Destroy()
end

-- Gamepad (PanelHost hands the panel's keys here): B goes a step back while making a crew, else closes; L1 / R1 change
-- the tab.
function CrewPanel:onKey(kc: Enum.KeyCode)
	if self.confirmBox then
		-- the question is up: B = CANCEL, the tabs wait
		if kc == Enum.KeyCode.ButtonB then
			self:closeConfirm()
		end
		return
	end
	if kc == Enum.KeyCode.ButtonB then
		if self.view then
			self:closeCrew()
		elseif self.step then
			self:back()
		else
			PanelHost.close()
		end
	elseif kc == Enum.KeyCode.ButtonL1 or kc == Enum.KeyCode.ButtonR1 then
		local tabs = self:tabs()
		local i = table.find(tabs, self.tab) or 1
		i += if kc == Enum.KeyCode.ButtonR1 then 1 else -1
		self:select(tabs[(i - 1) % #tabs + 1])
	end
end

function CrewPanel:tabs(): { string }
	if self.crew or (self.loading and player:GetAttribute("CrewId")) then
		return { "mine", "top" }
	end
	return { "join", "top" }
end

-- A tab press (JOIN / CREATE again from inside the steps = back to its first page; what was typed is kept).
function CrewPanel:select(tab: string)
	if self.dead then
		return
	end
	self.tab = tab
	self.step = nil
	self.view = nil
	self.answerText = nil
	self.leaveAt = nil
	if tab == "top" or tab == "mine" then
		self:fetchTop(false)
	end
	self:render()
end

-- The crew as the server has it now (on open, and whenever CrewId changes).
function CrewPanel:fetchInfo()
	if self.fetching then
		self.fetchAgain = true
		return
	end
	self.fetching = true
	task.spawn(function()
		local res
		for tries = 1, 3 do
			res = Net.invoke("CrewInfo")
			if self.dead or (type(res) == "table" and res.ok) then
				break
			end
			task.wait(1.2 * tries)
		end
		self.fetching = false
		if self.dead then
			return
		end
		local had = self.crew
		self.loading = false
		if type(res) == "table" and res.ok then
			self.crew = res.crew
		end
		if self.crew and self.tab == "join" then
			self.tab = "mine"
			self.step = nil
		elseif not self.crew and self.tab == "mine" then
			self.tab = "join"
		end
		-- (a redraw would drop the focus of a box being typed in: only when something changed)
		if had ~= nil or self.crew ~= nil or self.tab == "mine" or self.tab == "top" then
			self:render()
		end
		if self.crew then
			self:fetchTop(false)
		end
		if self.fetchAgain then
			self.fetchAgain = false
			self:fetchInfo()
		end
	end)
end

function CrewPanel:fetchTop(force: boolean)
	if self.topLoading or (not force and self.topAt and os.clock() - self.topAt < TOP_FRESH) then
		return
	end
	self.topLoading = true
	task.spawn(function()
		local res = Net.invoke("CrewTop")
		self.topLoading = false
		if self.dead then
			return
		end
		if type(res) == "table" and res.ok and type(res.rows) == "table" then
			self.topRows = res.rows
			self.topAt = os.clock()
		elseif not self.topRows then
			self.topRows = {}
			self.topFailed = true
		end
		if self.tab == "top" or self.tab == "mine" then
			self:render()
		end
	end)
end

-- A LEADERBOARD row pressed: that crew's page (the row's name, tag and total at once; the members once CrewView answers).
function CrewPanel:openCrew(r: any)
	if self.dead or type(r) ~= "table" or type(r.id) ~= "string" then
		return
	end
	self.topScroll = self.shell.body.CanvasPosition
	local c = self.viewCache[r.id]
	self.view = { id = r.id, row = r, crew = if c and os.clock() - c.at < VIEW_FRESH then c.crew else nil }
	self.answerText = nil
	self:render()
	self.shell.body.CanvasPosition = Vector2.zero
	if not self.view.crew then
		self:fetchView(r.id)
	end
end

-- Back from a crew's page to the LEADERBOARD, scrolled where it was, the pad's selection on that crew's row.
function CrewPanel:closeCrew()
	local v = self.view
	if self.dead or not v then
		return
	end
	self.view = nil
	self:render()
	if self.topScroll then
		self.shell.body.CanvasPosition = self.topScroll
	end
	local b = self.openBtn[v.id]
	if self.ui.input == "Gamepad" and b and b.Parent then
		pcall(function()
			GuiService.SelectedObject = b
		end)
	end
end

-- One crew's members (CrewView); one ask at a time (a crew opened meanwhile is asked for next).
function CrewPanel:fetchView(id: string)
	if self.viewLoading then
		self.viewWant = id
		return
	end
	self.viewLoading = true
	self.viewWant = nil
	task.spawn(function()
		local res
		for tries = 1, 2 do
			res = Net.invoke("CrewView", id)
			if self.dead or (type(res) == "table" and (res.ok or res.why == "gone")) then
				break
			end
			if tries < 2 then
				task.wait(1.5)
			end
		end
		self.viewLoading = false
		if self.dead then
			return
		end
		local v = self.view
		local ok = type(res) == "table" and res.ok and type(res.crew) == "table"
		if ok then
			self.viewCache[id] = { at = os.clock(), crew = res.crew }
		end
		if v and v.id == id then
			v.crew = if ok then res.crew else v.crew
			v.why = if ok then nil else (type(res) == "table" and res.why or "try")
			if self.tab == "top" then
				self:render()
			end
		end
		local want = self.viewWant
		self.viewWant = nil
		local now = self.view
		if want and now and now.id == want and not now.crew then
			self:fetchView(want)
		end
	end)
end

-- The red line on the page (no redraw: a box keeps its focus).
function CrewPanel:showAnswer(text: string?)
	self.answerText = text
	local a = self.answerLabel
	if a and a.Parent then
		a.Text = text or ""
	end
end

function CrewPanel:done(res: any)
	if type(res) == "table" and res.ok then
		self.crew = res.crew
		self.loading = false
		self.joinCode, self.newName, self.newTag = "", "", ""
		self.newColor, self.newPicDefault, self.picText = CrewConfig.Color.Default, nil, ""
		self.answerText = nil
		self.step = nil
		self.tab = if self.crew then "mine" else "join"
		self.topAt = nil -- the board changed
		-- (no "confirm" here since 11-07: the button's own click is the sound; "use default")
		self:fetchTop(true)
		self:render()
		return true
	end
	UIKit.sound("error")
	local why = type(res) == "table" and res.why or "try"
	local text = WHY[why] or WHY.try
	-- a refused part of a new crew: back to its step, the reason on it
	local back = if why == "name" or why == "taken" then 1 elseif why == "tag" then 2 elseif why == "color" then 3
		elseif why == "picid" or why == "pictype" or why == "picnone" then 4 else nil
	if self.step and back and back ~= self.step then
		self.step = back
		self.answerText = text
		self:render()
		self:focusBox()
	else
		self:showAnswer(text)
	end
	return false
end

function CrewPanel:join()
	local code = CrewConfig.cleanCode(self.joinCode)
	if not code then
		UIKit.sound("error")
		self:showAnswer(WHY.code)
		return
	end
	if self.acting then
		return
	end
	self.acting = true
	self:showAnswer(nil)
	task.spawn(function()
		local res = Net.invoke("CrewJoin", code)
		self.acting = false
		if not self.dead then
			self:done(res)
		end
	end)
end

-- Making a crew: to a step (1 the name, 2 the tag, 3 the colour, 4 the picture; nil = back to the JOIN / CREATE page).
function CrewPanel:toStep(n: number?)
	if self.dead then
		return
	end
	self.step = n
	self.answerText = nil
	self:render()
	self:focusBox()
end

function CrewPanel:back()
	local n = self.step
	if n then
		self:toStep(if n > 1 then n - 1 else nil)
	end
end

-- NEXT: the name (1) and the tag (2) must pass first; the colour (3) always has one
function CrewPanel:nextStep()
	local n = self.step
	if n == 1 and not CrewConfig.cleanName(self.newName) then
		UIKit.sound("error")
		self:showAnswer(WHY.name)
		return
	elseif n == 2 and not CrewConfig.cleanTag(self.newTag) then
		UIKit.sound("error")
		self:showAnswer(WHY.tag)
		return
	end
	if n and n < #STEP_WORD then
		self:toStep(n + 1)
	end
end

-- On a keyboard the step's box takes the typing at once (not on a pad or a touch screen: no keyboard pops up unasked).
function CrewPanel:focusBox()
	if self.ui.input ~= "Keyboard" or not self.step then
		return
	end
	if self.step ~= 1 and self.step ~= 2 then
		return -- (the colour and picture steps: nothing to type first)
	end
	local f = self.shell.panel:FindFirstChild(if self.step == 1 then "Create_Name" else "Create_Tag", true)
	local box = f and f:FindFirstChild("Box")
	if box and box:FindFirstAncestorOfClass("PlayerGui") then
		task.defer(function()
			if box.Parent then
				pcall(function()
					(box :: any):CaptureFocus()
				end)
			end
		end)
	end
end

function CrewPanel:create()
	local name = CrewConfig.cleanName(self.newName)
	local tag = CrewConfig.cleanTag(self.newTag)
	if not name then
		UIKit.sound("error")
		self.step = 1
		self.answerText = WHY.name
		self:render()
		return
	end
	if not tag then
		UIKit.sound("error")
		self.step = 2
		self.answerText = WHY.tag
		self:render()
		return
	end
	if self.acting then
		return
	end
	-- the colour, and the picture: a default pick, a typed decal id, or 0 (none)
	local color = CrewConfig.colorId(self.newColor)
	local pic = self.newPicDefault or CrewConfig.pictureId(self.picText) or 0
	self.acting = true
	self:showAnswer(nil)
	task.spawn(function()
		local res = Net.invoke("CrewCreate", name, tag, color, pic)
		self.acting = false
		if not self.dead then
			self:done(res)
		end
	end)
end

function CrewPanel:leave(btn: any)
	local now = os.clock()
	if not self.leaveAt or now - self.leaveAt > LEAVE_ARM then
		-- first press: SURE? for a moment
		self.leaveAt = now
		local lbl = btn:FindFirstChild("Label")
		if lbl then
			lbl.Text = "SURE?"
		end
		task.delay(LEAVE_ARM, function()
			if self.leaveAt == now and lbl and lbl.Parent then
				self.leaveAt = nil
				lbl.Text = "LEAVE"
			end
		end)
		return
	end
	if self.acting then
		return
	end
	self.acting = true
	self.leaveAt = nil
	task.spawn(function()
		local res = Net.invoke("CrewLeave")
		self.acting = false
		if self.dead then
			return
		end
		if type(res) == "table" and res.ok then
			self.crew = nil
			self.tab = "join"
			self.step = nil
			self.answerText = nil
			self.topAt = nil
			UIKit.sound("back")
			self:render()
		else
			UIKit.sound("error")
			self:showAnswer(WHY[type(res) == "table" and res.why or "try"] or WHY.try)
		end
	end)
end

-- A press on a member's crown / X (the leader's options): the question first (CrewPanel:confirm), its answer does it.
function CrewPanel:manage(kind: string, m: any, _btn: any)
	self:confirm(kind, m)
end

-- Does it (the question's KICK / MAKE LEADER).
function CrewPanel:manageNow(kind: string, m: any)
	if self.acting then
		return
	end
	self.acting = true
	task.spawn(function()
		local res = Net.invoke(if kind == "kick" then "CrewKick" else "CrewLeader", m.id)
		self.acting = false
		if self.dead then
			return
		end
		local ok = type(res) == "table" and res.ok == true
		if type(res) == "table" and type(res.crew) == "table" then
			self.crew = res.crew -- (a refusal carries the crew as it is now too)
		end
		self.answerText = if ok then nil else (WHY[type(res) == "table" and res.why or "try"] or WHY.try)
		if ok then
			self.topAt = nil
		else
			UIKit.sound("error")
		end
		self:render()
	end)
end

-- The question over the panel: "ARE YOU SURE YOU WANT TO KICK NAME?" / "... MAKE NAME LEADER?" with the member's picture (a
-- small red X / gold crown on its corner), CANCEL and the red KICK / gold MAKE LEADER. The panel behind is dimmed and takes no
-- press (a press on the dim = CANCEL); on a pad the selection starts on CANCEL and stays on the two buttons, B = CANCEL.
function CrewPanel:confirm(kind: string, m: any)
	self:closeConfirm(true)
	local ui, P = self.ui, self.ui.phone
	local panel = self.shell.panel
	local PW, PH = panel.Size.X.Offset, panel.Size.Y.Offset
	local T = CONFIRM[kind]
	local dim = new("TextButton", {
		Name = "ConfirmDim", Text = "", AutoButtonColor = false, BorderSizePixel = 0, Selectable = false, Active = true,
		BackgroundColor3 = C.black, BackgroundTransparency = 0.4, Size = UDim2.fromScale(1, 1), ZIndex = 20,
	}, panel)
	corner(dim, 14)
	dim.Activated:Connect(function()
		UIKit.sound("back")
		self:closeConfirm()
	end)
	local pad = if P then 14 else 18
	local headD = if P then 44 else 56
	local askH, lineH = if P then 14 else 16, if P then 22 else 26
	local bh = ui:_t(if P then 38 else 44)
	local w = math.min(PW - 40, if P then 360 else 420)
	local h = pad + headD + (if P then 8 else 10) + askH + 2 + lineH + (if P then 12 else 16) + bh + pad
	local box = card(dim, "Confirm", math.floor((PW - w) / 2), math.floor((PH - h) / 2 - 2), w, h)
	box.Active = true -- (a press on the card isn't a press on the dim)
	local head = headshot(box, m.id, headD, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, pad) })
	-- what is about to happen, on the picture's lower right corner
	local bd = math.floor(headD * 0.46)
	local badge = UIKit.circle(head, bd, { Name = "Badge", BackgroundTransparency = 0, BackgroundColor3 = C.charcoal, Position = UDim2.new(1, -bd * 0.2, 1, -bd * 0.2) })
	centreStroke(UIKit.stroke(badge, shade(if kind == "kick" then C.red else GOLD, 0.6), 1, 0))
	if kind == "kick" then
		UIKit.cross(badge, math.floor(bd * 0.46), math.max(2, math.floor(bd * 0.12)), C.red)
	else
		UIKit.crownIcon(badge, math.floor(bd * 0.66), GOLD)
	end
	local y = pad + headD + (if P then 8 else 10)
	label(box, T.ask, if P then 10 else 12, F.label, C.muted, {
		Name = "Ask", Size = UDim2.new(1, -pad * 2, 0, askH), Position = UDim2.fromOffset(pad, y), TextXAlignment = UIKit.CENTER,
	})
	y += askH + 2
	-- (a long name: the line's letters shrink so it stays whole on its one line)
	local line = label(box, string.format(T.line, string.upper(tostring(m.display or m.name or ""))), if P then 15 else 18, F.display, C.white, {
		Name = "Line", Size = UDim2.new(1, -pad * 2, 0, lineH), Position = UDim2.fromOffset(pad, y), TextXAlignment = UIKit.CENTER,
	})
	local okW, tw = pcall(function()
		return TextService:GetTextSize(line.Text, line.TextSize, line.Font, Vector2.new(4000, 100)).X
	end)
	if okW and tw > w - pad * 2 - 2 then
		line.TextSize = math.max(7, math.floor(line.TextSize * (w - pad * 2 - 2) / tw))
	end
	y += lineH + (if P then 12 else 16)
	local g = if P then 10 else 12
	local bw = math.floor((w - pad * 2 - g) / 2)
	local no = self.shell.button(box, {
		name = "ConfirmNo", text = "CANCEL", style = "secondary", font = F.display, textSize = if P then 12 else 14,
		size = UDim2.fromOffset(bw, bh), pos = UDim2.fromOffset(pad, y), radius = 8,
		onActivate = function()
			self:closeConfirm()
		end,
	})
	no:SetAttribute("Sfx", "back")
	local go = self.shell.button(box, {
		name = "ConfirmYes", text = T.go, style = T.style, font = F.display, textSize = if P then 12 else 14,
		size = UDim2.fromOffset(bw, bh), pos = UDim2.fromOffset(pad + bw + g, y), radius = 8,
		onActivate = function()
			self:closeConfirm()
			self:manageNow(kind, m)
		end,
	})
	-- a pad stays on the two buttons
	no.NextSelectionLeft, no.NextSelectionRight, no.NextSelectionUp, no.NextSelectionDown = no, go, no, no
	go.NextSelectionLeft, go.NextSelectionRight, go.NextSelectionUp, go.NextSelectionDown = no, go, go, go
	self.confirmBox = { dim = dim, kind = kind, id = m.id, back = (if kind == "kick" then "Kick_" else "Lead_") .. tostring(m.id) }
	if ui.input == "Gamepad" then
		pcall(function()
			GuiService.SelectedObject = no
		end)
	end
end

-- quiet = no selection put back (another question follows, or the page is drawn again)
function CrewPanel:closeConfirm(quiet: boolean?)
	local c = self.confirmBox
	if not c then
		return
	end
	self.confirmBox = nil
	if c.dim.Parent then
		c.dim:Destroy()
	end
	if not quiet and self.ui.input == "Gamepad" and not self.dead then
		local back = self.shell.panel:FindFirstChild(c.back, true)
		pcall(function()
			GuiService.SelectedObject = back or self.ui.defaultButton
		end)
	end
end

function CrewPanel:render()
	if self.dead then
		return
	end
	-- an open question stays over a redrawn page only while its member is still there to ask about
	local q = self.confirmBox
	if q then
		local there = false
		if self.tab == "mine" and not self.loading and type(self.crew) == "table" and self.crew.owner == player.UserId then
			for _, mm in self.crew.members or {} do
				if tostring(mm.id) == tostring(q.id) then
					there = true
					break
				end
			end
		end
		if not there then
			self:closeConfirm(true)
		end
	end
	local ui, P = self.ui, self.ui.phone
	local body, W = self.shell.body, self.shell.W
	local selName
	local sel = GuiService.SelectedObject
	if sel and sel:IsDescendantOf(self.shell.panel) then
		selName = sel.Name
	end
	for _, c in body:GetChildren() do
		if c:IsA("GuiObject") then
			c:Destroy()
		end
	end
	for _, c in self.tabBar:GetChildren() do
		if c:IsA("GuiObject") then
			c:Destroy()
		end
	end
	self.answerLabel = nil
	local tabs = self:tabs()
	if not table.find(tabs, self.tab) then
		self.tab = tabs[1]
		self.step = nil
	end
	-- the tab row
	local rows: { { any } } = {}
	local tabRow = {}
	local gap = 6
	local tw = (self.tabW - gap * (#tabs - 1)) / #tabs
	for i, t in tabs do
		local b = self.shell.button(self.tabBar, {
			name = "Tab_" .. t, text = TAB_WORD[t], style = if t == self.tab then "tabOn" else "tab", font = F.display,
			textSize = if P then 10 else 12, size = UDim2.fromOffset(tw, self.tabH), pos = UDim2.fromOffset((i - 1) * (tw + gap), 0), radius = 8,
			onActivate = function()
				self:select(t)
			end,
		})
		table.insert(tabRow, b)
	end
	UIKit.linkH(tabRow)
	table.insert(rows, tabRow)
	local y = 4
	if self.loading and self.tab == "mine" then
		label(body, "LOADING", if P then 12 else 14, F.display, C.muted, { Size = UDim2.fromOffset(W, 60), Position = UDim2.fromOffset(4, y), TextXAlignment = UIKit.CENTER })
		y += 60
	elseif self.tab == "join" then
		y = if self.step then self:renderCreate(y, rows) else self:renderStart(y, rows)
	elseif self.tab == "mine" then
		y = self:renderMine(y, rows)
	elseif self.view then
		y = self:renderView(y, rows)
	else
		y = self:renderTop(y, rows)
	end
	body.CanvasSize = UDim2.fromOffset(0, y)
	-- gamepad: rows link up / down (the first control of each row)
	for i, r in rows do
		for _, b in r do
			b.NextSelectionUp = if rows[i - 1] then rows[i - 1][1] else self.shell.close
			b.NextSelectionDown = if rows[i + 1] then rows[i + 1][1] else nil
		end
	end
	self.shell.close.NextSelectionDown = rows[1] and rows[1][1]
	ui.defaultButton = (rows[2] and rows[2][1]) or rows[1][1]
	if ui.input == "Gamepad" and not (self.confirmBox and selName and string.sub(selName, 1, 7) == "Confirm") then
		local target = (selName and self.shell.panel:FindFirstChild(selName, true)) or ui.defaultButton
		pcall(function()
			GuiService.SelectedObject = target
		end)
	end
end

-- the red answer line (one per tab), at y; returns the next y
function CrewPanel:answerLine(y: number): number
	local P = self.ui.phone
	local h = if P then 22 else 26
	self.answerLabel = label(self.shell.body, self.answerText or "", if P then 11 else 13, F.display, C.red, {
		Name = "Answer", Size = UDim2.fromOffset(self.shell.W, h), Position = UDim2.fromOffset(4, y), TextXAlignment = UIKit.CENTER,
	})
	return y + h + 6
end

-- JOIN / CREATE's two cards: the left card's width, the gap, the right card's x and width, their padding and gaps
function CrewPanel:columns(): any
	local P, W = self.ui.phone, self.shell.W
	local leftW = if P then 190 else 220
	local gap = if P then 10 else 14
	return { leftW = leftW, gap = gap, rightX = 4 + leftW + gap, rightW = W - leftW - gap, pad = if P then 10 else 14, g = if P then 8 else 10 }
end

-- the cards fill the body's height on screen (nothing to scroll), and are at least `need` tall
function CrewPanel:cardH(y: number, need: number): number
	return math.max(need, self.bodyH - y - 3 - 4) -- (3: a card's lip under it; 4: room under that)
end

-- JOIN / CREATE: the create card (left) and the join card (right), side by side
function CrewPanel:renderStart(y: number, rows: { { any } }): number
	local ui, P = self.ui, self.ui.phone
	local body = self.shell.body
	local L = self:columns()
	local pad, g = L.pad, L.g
	local bh = ui:_t(if P then 40 else 46)
	local lineH = if P then 32 else 38
	local stripH = if P then 30 else 36
	local rowH = ui:_t(if P then 40 else 48)
	local headH, subH, ansH = if P then 22 else 26, if P then 18 else 20, if P then 22 else 26
	local gapRow = if P then 10 else 16
	local block = headH + 2 + subH + gapRow + rowH + 6 + ansH -- the join card's middle
	local cardH = self:cardH(y, math.max(pad * 2 + (if P then 84 else 120) + g * 2 + lineH + bh, stripH + block + pad * 2))
	-- the create card: the emblem, CREATE YOUR OWN CREW, CREATE
	local left = card(body, "CreateCard", 4, y, L.leftW, cardH)
	local innerL = L.leftW - pad * 2
	local wellH = cardH - pad * 2 - g * 2 - lineH - bh
	emblemWell(left, pad, pad, innerL, wellH, P)
	label(left, "CREATE YOUR OWN CREW", if P then 11 else 13, F.display, C.silver, {
		Name = "CreateLine", TextWrapped = true, Size = UDim2.fromOffset(innerL, lineH), Position = UDim2.fromOffset(pad, pad + wellH + g),
	})
	local start = self.shell.button(left, {
		name = "Create_Start", style = "primary", size = UDim2.fromOffset(innerL, bh), pos = UDim2.fromOffset(pad, cardH - pad - bh), radius = 8,
		onActivate = function()
			self:toStep(1)
		end,
	})
	createWord(start, if P then 12 else 14)
	-- the join card: JOIN A CREW; in its middle the invite code box and JOIN
	local right = card(body, "JoinCard", L.rightX, y, L.rightW, cardH)
	header(right, "JOIN A CREW", L.rightW, stripH, P)
	local innerR = L.rightW - pad * 2
	local by = stripH + math.max(pad, math.floor((cardH - stripH - block) / 2))
	label(right, "GOT AN INVITE CODE?", if P then 13 else 16, F.display, C.silver, {
		Name = "JoinLine", Size = UDim2.fromOffset(innerR, headH), Position = UDim2.fromOffset(pad, by), TextXAlignment = UIKit.CENTER,
	})
	by += headH + 2
	label(right, "Ask a crew member for their code", if P then 11 else 13, F.body, C.muted, {
		Name = "JoinSub", Size = UDim2.fromOffset(innerR, subH), Position = UDim2.fromOffset(pad, by), TextXAlignment = UIKit.CENTER,
	})
	by += subH + gapRow
	local fw = math.min(innerR, if P then 340 else 380)
	local bw = if P then 96 else 124
	local row = frame(right, { Name = "JoinRow", Size = UDim2.fromOffset(fw, rowH), Position = UDim2.fromOffset(pad + math.floor((innerR - fw) / 2), by) })
	local go: any = nil
	local field = TextField.new(self.shell.button, row, {
		name = "Join_Code", size = UDim2.fromOffset(fw - bw - 8, rowH), placeholder = "INVITE CODE", text = self.joinCode,
		textSize = if P then 15 else 18,
		filter = function(t: string): string
			return CrewConfig.typing("code", t)
		end,
		onChange = function(t: string)
			self.joinCode = t
			self:showAnswer(nil)
			if go and go.Parent then
				UIKit.style(go, if CrewConfig.cleanCode(t) then "primary" else "disabled")
			end
		end,
		onEnter = function()
			self:join()
		end,
	})
	go = self.shell.button(row, {
		name = "Join_Go", text = "JOIN", style = if CrewConfig.cleanCode(self.joinCode) then "primary" else "disabled",
		font = F.display, textSize = if P then 12 else 14, size = UDim2.fromOffset(bw, rowH),
		anchor = Vector2.new(1, 0), pos = UDim2.new(1, 0, 0, 0), radius = 8,
		onActivate = function()
			self:join()
		end,
	})
	UIKit.linkH({ start, field.root, go })
	table.insert(rows, { start, field.root, go })
	by += rowH + 6
	self.answerLabel = label(right, self.answerText or "", if P then 11 else 13, F.display, C.red, {
		Name = "Answer", Size = UDim2.fromOffset(innerR, ansH), Position = UDim2.fromOffset(pad, by), TextXAlignment = UIKit.CENTER,
	})
	return y + cardH + 3 + 4
end

-- Making a crew, step 1 (the name) or 2 (the tag): the preview card (left) and the step card (right)
function CrewPanel:renderCreate(y: number, rows: { { any } }): number
	local ui, P = self.ui, self.ui.phone
	local body = self.shell.body
	local L = self:columns()
	local pad, g = L.pad, L.g
	local step = self.step
	local isName, isTag, isColor, isPic = step == 1, step == 2, step == 3, step == 4
	local innerR = L.rightW - pad * 2
	local titleH = if P then 24 else 30
	local boxH = ui:_t(if P then 40 else 48)
	local ruleH = if P then 18 else 22
	local ansH = if P then 22 else 26
	local bh = ui:_t(if P then 38 else 44)
	local tagSize = if P then 15 else 19
	local chipH = if P then 24 else 30 -- (the tag line's height)
	local nameH = if P then 22 else 28
	local overH = if P then 22 else 26
	-- the colour step's swatches and the picture step's tiles: two rows of six / one row of six
	local sd = ui:_t(if P then 30 else 34)
	local sgap = if P then 6 else 8
	local scols = math.ceil(#CrewConfig.Colors / 2)
	sd = math.min(sd, math.floor((innerR - (scols - 1) * sgap) / scols))
	local defaults = CrewConfig.Picture.Defaults
	local td = ui:_t(if P then 36 else 42)
	local tgap = if P then 6 else 8
	td = math.min(td, math.floor((innerR - (#defaults - 1) * tgap) / #defaults))
	local formH = if isColor then sd * 2 + sgap
		elseif isPic then td + g + boxH
		else boxH + 6 + ruleH
	local cardH = self:cardH(y, math.max(
		pad * 2 + (if P then 70 else 100) + g * 3 + chipH + nameH + overH, -- the preview
		pad * 2 + titleH + g + formH + g + ansH + 4 + bh -- the step
	))
	-- the preview: the emblem (from the colour step on, the crew's picture tile), [TAG], the crew's name; at the bottom
	-- your name as it shows over you and your car
	local left = card(body, "Preview", 4, y, L.leftW, cardH)
	local innerL = L.leftW - pad * 2
	local wellH = cardH - pad * 2 - g * 3 - chipH - nameH - overH
	local tileHolder: any = nil
	if isColor or isPic then
		tileHolder = frame(left, { Name = "PicWell", Size = UDim2.fromOffset(innerL, wellH), Position = UDim2.fromOffset(pad, pad) })
	else
		emblemWell(left, pad, pad, innerL, wellH, P)
	end
	local ly = pad + wellH + g
	local tagLine = label(left, "", tagSize, F.display, C.silver, {
		Name = "TagLine", RichText = true, Size = UDim2.fromOffset(innerL, chipH), Position = UDim2.fromOffset(pad, ly),
		TextXAlignment = UIKit.CENTER,
	})
	ly += chipH + g
	local nameSize = if P then 15 else 19
	local crewName = label(left, "", nameSize, F.display, C.silver, {
		Name = "CrewName", TextScaled = true, Size = UDim2.fromOffset(innerL, nameH), Position = UDim2.fromOffset(pad, ly),
		TextXAlignment = UIKit.CENTER,
	})
	new("UITextSizeConstraint", { MaxTextSize = math.max(8, math.floor(nameSize * UIKit.textK + 0.5)), MinTextSize = 8 }, crewName)
	-- (your name over you and your car: "[TAG] Name" in the nametag's colours, centred; a long one cut with "..."; the
	-- car icon before it went: user, 11-06, "tag make it centered, not sure what this icon is delete it")
	local overName = label(left, "", if P then 11 else 13, F.label, C.silver, {
		Name = "OverName", RichText = true, Size = UDim2.fromOffset(innerL, overH), Position = UDim2.fromOffset(pad, cardH - pad - overH),
		TextXAlignment = UIKit.CENTER, TextStrokeColor3 = Color3.fromRGB(14, 15, 18), TextStrokeTransparency = 0.35,
	})
	-- the display name cut by hand to fit after the tag (Roblox's own TextTruncate drops all of it after a coloured part)
	local function fitName(tagPlain: string): string
		local name = player.DisplayName
		local function width(s: string): number
			local ok, v = pcall(function()
				return TextService:GetTextSize(s, overName.TextSize, overName.Font, Vector2.new(4000, 100)).X
			end)
			return if ok then v else 0
		end
		local room = innerL - 4
		if width(tagPlain .. name) <= room then
			return name
		end
		local starts = {}
		local okU = pcall(function()
			for p in utf8.codes(name) do
				table.insert(starts, p)
			end
		end)
		if not okU then
			starts = {}
			for i = 1, #name do
				starts[i] = i
			end
		end
		for k = #starts - 1, 1, -1 do
			local cut = string.sub(name, 1, starts[k + 1] - 1) .. "..."
			if width(tagPlain .. cut) <= room then
				return cut
			end
		end
		return "..."
	end
	-- the picture the crew will have: a default pick (an Image: its texture) or a typed decal id (its thumbnail)
	local function previewTile()
		if not tileHolder then
			return
		end
		local old = tileHolder:FindFirstChild("Pic")
		if old then
			old:Destroy()
		end
		local d = math.min(innerL, wellH)
		local c = { tag = CrewConfig.cleanTag(self.newTag) or "", pic = nil :: number?, picType = nil :: number? }
		local typed: number? = nil
		if self.newPicDefault then
			c.pic, c.picType = self.newPicDefault, 1
		else
			typed = CrewConfig.pictureId(self.picText)
		end
		picTile(tileHolder, c, d, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5) }, typed)
	end
	local function preview()
		local tag = CrewConfig.cleanTag(self.newTag)
		local name = CrewConfig.cleanName(self.newName)
		local shown = tag or string.rep("-", CrewConfig.Tag.Max)
		local letters = if tag then nil else DIM_HEX
		tagLine.Text = CrewConfig.tagRich(shown, letters, self.newColor)
		crewName.Text = name or "CREW NAME"
		crewName.TextColor3 = if name then C.silver else C.dim
		overName.Text = CrewConfig.tagRich(shown, letters, self.newColor) .. " " .. CrewConfig.richEscape(fitName("[" .. shown .. "] "))
		previewTile()
	end
	preview()
	-- the step card: its title and the step marks (n/4), the step's controls, the red line, BACK and NEXT / CREATE
	local right = card(body, "StepCard", L.rightX, y, L.rightW, cardH)
	local marksW = if P then 92 else 116
	label(right, STEP_WORD[step], if P then 13 else 16, F.display, C.silver, {
		Name = "StepTitle", Size = UDim2.fromOffset(innerR - marksW - 6, titleH), Position = UDim2.fromOffset(pad, pad),
	})
	local marks = frame(right, {
		Name = "Steps", Size = UDim2.fromOffset(marksW, titleH), AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -pad, 0, pad),
	})
	list(marks, "x", 5, Enum.HorizontalAlignment.Right, Enum.VerticalAlignment.Center)
	label(marks, tostring(step) .. "/" .. tostring(#STEP_WORD), if P then 10 else 12, F.display, C.muted, {
		Name = "Count", AutomaticSize = X, Size = UDim2.fromScale(0, 1), LayoutOrder = 1,
	})
	for i = 1, #STEP_WORD do
		local m = frame(marks, {
			Name = "Mark" .. i, BackgroundTransparency = 0, BackgroundColor3 = if i == step then C.cyan elseif i < step then C.silver else C.dim,
			Size = UDim2.fromOffset(if P then 10 else 14, 4), LayoutOrder = 1 + i,
		})
		corner(m, 2)
	end
	-- (the step's controls sit in the middle of the room between the title and the red line)
	local byBottom = cardH - pad - bh
	local ansY = byBottom - 4 - ansH
	local top0 = pad + titleH + g
	local by = top0 + math.max(0, math.floor((ansY - g - top0 - formH) / 2))
	local go: any = nil
	local tick: any = nil
	local ruleText: any = nil
	local function refresh()
		local ok = if isName then CrewConfig.cleanName(self.newName) ~= nil elseif isTag then CrewConfig.cleanTag(self.newTag) ~= nil else true
		if go and go.Parent then
			UIKit.style(go, if ok then "primary" else "disabled")
		end
		if tick then
			tick.Visible = ok
		end
		if ruleText then
			ruleText.TextColor3 = if ok then C.cyan else C.muted
		end
	end
	local field: any = nil
	if isName or isTag then
		-- (the tag's box narrower, centred like the rule under it)
		local boxW = if isName then innerR else math.min(innerR, if P then 150 else 180)
		field = TextField.new(self.shell.button, right, {
			name = if isName then "Create_Name" else "Create_Tag",
			size = UDim2.fromOffset(boxW, boxH), pos = UDim2.fromOffset(pad + math.floor((innerR - boxW) / 2), by),
			placeholder = if isName then "CREW NAME" else "TAG",
			text = if isName then self.newName else self.newTag,
			textSize = if isName then (if P then 15 else 18) else (if P then 17 else 21),
			filter = function(t: string): string
				return CrewConfig.typing(if isName then "name" else "tag", t)
			end,
			onChange = function(t: string)
				if isName then
					self.newName = t
				else
					self.newTag = t
				end
				self:showAnswer(nil)
				preview()
				refresh()
			end,
			onEnter = function()
				self:nextStep()
			end,
		})
		by += boxH + 6
		local rule = frame(right, { Name = "Rule", Size = UDim2.fromOffset(innerR, ruleH), Position = UDim2.fromOffset(pad, by) })
		list(rule, "x", 6, Enum.HorizontalAlignment.Center, Enum.VerticalAlignment.Center)
		tick = ShopIcons.draw("check", rule, if P then 14 else 16, C.cyan)
		tick.LayoutOrder = 1
		ruleText = label(rule, RULE[if isName then "name" else "tag"], if P then 11 else 13, F.body, C.muted, {
			Name = "RuleText", AutomaticSize = X, Size = UDim2.fromScale(0, 1), LayoutOrder = 2,
		})
		table.insert(rows, { field.root })
	elseif isColor then
		-- a round swatch per colour (filled, outlined a darker shade of itself; the one picked ringed): their own sound
		local gx = pad + math.floor((innerR - (scols * sd + (scols - 1) * sgap)) / 2)
		local line: { any } = {}
		local swatches: { [string]: any } = {}
		local function rings()
			for id, b in swatches do
				local r = b:FindFirstChild("Ring")
				if r then
					r.Visible = id == CrewConfig.colorId(self.newColor)
				end
			end
		end
		for i, c in CrewConfig.Colors do
			local col, ln = (i - 1) % scols, (i - 1) // scols
			local fill = Color3.fromHex(c.hex)
			local b = self.shell.button(right, {
				name = "Colour_" .. c.id, style = "swatch", size = UDim2.fromOffset(sd, sd), radius = "full",
				pos = UDim2.fromOffset(gx + col * (sd + sgap), by + ln * (sd + sgap)),
				onActivate = function()
					self.newColor = c.id
					self:showAnswer(nil)
					rings()
					preview()
				end,
			})
			b:SetAttribute("Sfx", "swatch")
			b.BackgroundColor3 = fill
			-- (its outline a darker shade of its own fill; renamed so the button's restyles leave it alone)
			local st = b:FindFirstChild("Stroke")
			if st then
				st.Name = "Edge"
				st.Color = shade(fill, 0.55)
				st.Thickness = 1.5
				st.Transparency = 0
				centreStroke(st)
			end
			local ring = frame(b, {
				Name = "Ring", Size = UDim2.new(1, 7, 1, 7), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
			})
			corner(ring, "full")
			UIKit.stroke(ring, C.silver, 2, 0)
			swatches[c.id] = b
			table.insert(line, b)
			if col == scols - 1 or i == #CrewConfig.Colors then
				UIKit.linkH(line)
				table.insert(rows, line)
				line = {}
			end
		end
		rings()
	else
		-- the picture: a few of the game's own emblems to pick (a press again takes it off), or a decal id typed; none =
		-- the tag's letters on the tile
		local gx = pad + math.floor((innerR - (#defaults * td + (#defaults - 1) * tgap)) / 2)
		local tiles: { any } = {}
		local function rings()
			for _, t in tiles do
				local r = t:FindFirstChild("Ring")
				if r then
					r.Visible = t:GetAttribute("PicId") == self.newPicDefault
				end
			end
		end
		local box: any = nil
		for i, id in defaults do
			local b = self.shell.button(right, {
				name = "PicDefault_" .. i, style = "ghost", size = UDim2.fromOffset(td, td), radius = 8,
				pos = UDim2.fromOffset(gx + (i - 1) * (td + tgap), by),
				onActivate = function()
					self.newPicDefault = if self.newPicDefault == id then nil else id
					self.picText = ""
					if box and box.Parent then
						box.Text = ""
					end
					self:showAnswer(nil)
					rings()
					preview()
				end,
			})
			b:SetAttribute("PicId", id)
			new("ImageLabel", {
				Name = "Image", BackgroundTransparency = 1, Size = UDim2.new(1, -6, 1, -6), AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5), Image = CrewConfig.pictureUri(id, 1) or "", ScaleType = Enum.ScaleType.Fit,
			}, b)
			local ring = frame(b, {
				Name = "Ring", Size = UDim2.new(1, 7, 1, 7), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
			})
			corner(ring, 12)
			UIKit.stroke(ring, C.silver, 2, 0)
			table.insert(tiles, b)
		end
		UIKit.linkH(tiles)
		table.insert(rows, tiles)
		local boxW = math.min(innerR, if P then 220 else 260)
		field = TextField.new(self.shell.button, right, {
			name = "Create_Pic", size = UDim2.fromOffset(boxW, boxH), pos = UDim2.fromOffset(pad + math.floor((innerR - boxW) / 2), by + td + g),
			placeholder = "DECAL ID", text = self.picText, textSize = if P then 13 else 15,
			filter = function(t: string): string
				return CrewConfig.pictureTyping(t)
			end,
			onChange = function(t: string)
				if t == self.picText then
					return
				end
				self.picText = t
				if t ~= "" then
					self.newPicDefault = nil
				end
				self:showAnswer(nil)
				rings()
				preview()
			end,
			onEnter = function()
				self:create()
			end,
		})
		box = field.box
		rings()
		table.insert(rows, { field.root })
	end
	self.answerLabel = label(right, self.answerText or "", if P then 11 else 13, F.display, C.red, {
		Name = "Answer", Size = UDim2.fromOffset(innerR, ansH), Position = UDim2.fromOffset(pad, ansY), TextXAlignment = UIKit.CENTER,
	})
	local bw = if P then 112 else 136
	local ts = if P then 11 else 13
	local back = self.shell.button(right, {
		name = "Create_Back", style = "ghost", size = UDim2.fromOffset(bw, bh), pos = UDim2.fromOffset(pad, byBottom), radius = 8,
		onActivate = function()
			self:back()
		end,
	})
	back:SetAttribute("Sfx", "back")
	chevronWord(back, "BACK", "left", ts)
	go = self.shell.button(right, {
		name = if isPic then "Create_Go" else "Create_Next", style = "disabled",
		size = UDim2.fromOffset(if isPic then bw + (if P then 24 else 34) else bw, bh),
		anchor = Vector2.new(1, 0), pos = UDim2.new(1, -pad, 0, byBottom), radius = 8,
		onActivate = function()
			if isPic then
				self:create()
			else
				self:nextStep()
			end
		end,
	})
	if isPic then
		createWord(go, ts)
	else
		chevronWord(go, "NEXT", "right", ts)
	end
	refresh()
	UIKit.linkH({ back, go })
	table.insert(rows, { go, back }) -- (down from the controls lands on NEXT / CREATE)
	return y + cardH + 3 + 4
end

-- A crew's header card (MY CREW, and a crew opened from the LEADERBOARD): [TAG] name; members, total Best Chase, its
-- LEADERBOARD place (rank). onBack = a round back chevron at its left, the X's size (the opened crew). Returns the
-- next y and that button.
function CrewPanel:crewHeader(y: number, c: any, rank: number?, onBack: (() -> ())?): (number, any)
	local ui, P = self.ui, self.ui.phone
	local body, W = self.shell.body, self.shell.W
	local cardH = if P then 78 else 96
	local head = card(body, "Header", 4, y, W, cardH)
	local back: any = nil
	if onBack then
		local hh = ui:_t(if P then 36 else 42)
		back = self.shell.button(head, {
			name = "View_Back", style = "ghost", size = UDim2.fromOffset(hh, hh), radius = hh // 2,
			anchor = Vector2.new(0, 0.5), pos = UDim2.new(0, if P then 12 else 16, 0.5, 0),
			onActivate = onBack,
		})
		UIKit.chevron(back, "left", math.floor(hh * 0.5), 2, C.silver)
		UIKit.style(back)
		back:SetAttribute("Sfx", "back")
	end
	-- the crew's picture at its left (right of the back chevron)
	local pd = if P then 9 else 11
	local px = if back then back.Position.X.Offset + back.Size.X.Offset + (if P then 10 else 12) else (if P then 12 else 16)
	picTile(head, c, cardH - pd * 2, { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, px, 0.5, 0) })
	local line1 = frame(head, {
		Name = "Line1", AutomaticSize = X, Size = UDim2.fromOffset(0, if P then 30 else 38),
		AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, if P then 8 else 11),
	})
	list(line1, "x", 8, Enum.HorizontalAlignment.Center, Enum.VerticalAlignment.Center)
	tagLabel(line1, tostring(c.tag or ""), if P then 15 else 19, { LayoutOrder = 1 }, c.color)
	label(line1, tostring(c.name or ""), if P then 15 else 19, F.display, C.silver, { Name = "CrewName", AutomaticSize = X, Size = UDim2.fromScale(0, 1), LayoutOrder = 2 })
	local line2 = frame(head, {
		Name = "Line2", AutomaticSize = X, Size = UDim2.fromOffset(0, if P then 22 else 26),
		AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -(if P then 9 else 12)),
	})
	list(line2, "x", if P then 12 else 18, Enum.HorizontalAlignment.Center, Enum.VerticalAlignment.Center)
	local ts = if P then 12 else 14
	local members = frame(line2, { Name = "Members", AutomaticSize = X, Size = UDim2.fromScale(0, 1), LayoutOrder = 1 })
	list(members, "x", 4, nil, Enum.VerticalAlignment.Center)
	ShopIcons.draw("crew", members, ts + 6, C.silver).LayoutOrder = 1
	label(members, tostring(c.count or 0) .. "/" .. tostring(c.max or CrewConfig.MaxMembers), ts, F.display, C.silver, {
		AutomaticSize = X, Size = UDim2.fromScale(0, 1), LayoutOrder = 2,
	})
	ShopIcons.money(line2, tonumber(c.total) or 0, ts, C.silver, nil, nil, { LayoutOrder = 2 })
	if rank then
		place(line2, rank, if P then 36 else 42, if P then 20 else 24, if P then 10 else 12, { LayoutOrder = 3 })
	end
	-- the two lines stay centred on the card, unless a very wide name would reach the picture: then that line moves right
	-- just enough to clear it (kept inside the card's right edge). AbsoluteSize is screen px under the panel's UIScale.
	local clearX = px + (cardH - pd * 2) + (if P then 10 else 12)
	local function clear(line: any)
		local k = if head.Size.X.Offset > 0 then head.AbsoluteSize.X / head.Size.X.Offset else 0
		if k <= 0 then
			return
		end
		local half = line.AbsoluteSize.X / k / 2
		local shift = math.max(0, clearX + half - W / 2)
		shift = math.min(shift, math.max(0, W / 2 - 10 - half))
		line.Position = UDim2.new(0.5, math.ceil(shift), line.Position.Y.Scale, line.Position.Y.Offset)
	end
	for _, line in { line1, line2 } do
		line:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
			clear(line)
		end)
		clear(line)
	end
	return y + cardH + 3 + (if P then 8 else 12), back
end

-- The members, best Best Chase first (MY CREW, an opened crew): place, headshot, name (the owner starred), Best Chase;
-- you striped. rows = each card selectable on a pad (an opened crew: the pad scrolls down the list). manage = MY CREW
-- as its leader (11-12): the pad's rows, each other member's crown (make leader) and X (kick) added to them.
function CrewPanel:memberRows(y: number, members: { any }, rows: { { any } }?, manage: { { any } }?): number
	local P = self.ui.phone
	local body, W = self.shell.body, self.shell.W
	local rowH = if P then 42 else 50
	local d = if P then 28 else 34
	local you = tostring(player.UserId)
	-- (the leader's two discs: MANAGE's size on every device, so the same share of the row everywhere; on touch each has an
	-- unseen press area of the touch floor round it: hitW across, hitH tall (never taller than a row and the gap to the next),
	-- and the discs stand far enough apart that the two areas don't meet; every row keeps the same columns)
	local bs = if manage then (if P then MANAGE.phone else MANAGE.pc) else 0
	local minT = self.ui.minT or 0
	local hitW = if minT > bs then minT else 0
	local hitH = if hitW > 0 then math.min(minT, rowH + 3 + (if P then 5 else 7)) else 0
	local bgap = math.max(MANAGE.gap, hitW - bs)
	local bedge = math.max(MANAGE.edge, math.ceil((hitW - bs) / 2))
	local manageW = if manage then bs * 2 + bgap + bedge else 0
	local function hitArea(btn: any)
		if hitW <= 0 then
			return
		end
		local hit = new("TextButton", {
			Name = "Hit", Text = "", BackgroundTransparency = 1, AutoButtonColor = false, Selectable = false,
			Size = UDim2.fromOffset(hitW, hitH), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), ZIndex = 5,
		}, btn)
		hit.Activated:Connect(function()
			UIKit.activate(btn)
		end)
	end
	for i, m in members do
		local isYou = tostring(m.id) == you
		local r = card(body, "Member_" .. tostring(m.id), 4, y, W, rowH, isYou)
		if rows then
			r.Selectable = true
			r.SelectionImageObject = UIKit.blank
			local focus = frame(r, {
				Name = "Focus", Size = UDim2.new(1, 8, 1, 8), Position = UDim2.fromScale(0.5, 0.5),
				AnchorPoint = Vector2.new(0.5, 0.5), Visible = false,
			})
			corner(focus, 14)
			UIKit.stroke(focus, C.cyan, 2)
			r.SelectionGained:Connect(function()
				focus.Visible = true
			end)
			r.SelectionLost:Connect(function()
				focus.Visible = false
			end)
			table.insert(rows, { r })
		end
		label(r, tostring(i), if P then 11 else 13, F.display, C.muted, {
			Size = UDim2.fromOffset(if P then 22 else 26, rowH), Position = UDim2.fromOffset(14, 0), TextXAlignment = UIKit.CENTER,
		})
		local hx = 14 + (if P then 24 else 30)
		headshot(r, m.id, d, { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, hx, 0.5, 0) })
		local nx = hx + d + 10
		local moneyW = if P then 110 else 140
		local namesW = W - (nx + moneyW + 14 + manageW)
		local starD = if P then 16 else 18 -- (the leader's crown beside their name)
		local names = frame(r, { Name = "Names", Size = UDim2.new(1, -(nx + moneyW + 14 + manageW), 1, 0), Position = UDim2.fromOffset(nx, 0) })
		list(names, "x", 6, nil, Enum.VerticalAlignment.Center)
		local disp = label(names, tostring(m.display or m.name or ""), if P then 12 else 14, F.label, C.silver, {
			Name = "Display", AutomaticSize = X, Size = UDim2.fromScale(0, 1), LayoutOrder = 1, TextTruncate = Enum.TextTruncate.AtEnd,
		})
		-- a tester: "[TESTER]" right after the name, in the flowing greens
		local testerW = 0
		if Roles.testerShown(m.id) then
			local tl = Roles.flow(label(names, "", if P then 12 else 14, F.label, C.silver, {
				Name = "Tester", AutomaticSize = X, Size = UDim2.fromScale(0, 1), LayoutOrder = 2,
			}))
			local ok, v = pcall(function()
				return TextService:GetTextSize(Roles.Tester.Text, tl.TextSize, tl.Font, Vector2.new(4000, 100)).X
			end)
			testerW = (if ok then math.ceil(v) else 70) + 6
		end
		-- (a long name stops short of the [TESTER], the crown and the money: cut with "...")
		new("UISizeConstraint", { MaxSize = Vector2.new(math.max(40, namesW - testerW - (if m.owner then starD + 6 else 0)), math.huge) }, disp)
		if m.owner then
			UIKit.crownIcon(names, starD, GOLD).LayoutOrder = 3
		end
		ShopIcons.money(r, tonumber(m.best) or 0, if P then 12 else 14, C.silver, nil, nil, {
			AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -14 - manageW, 0.5, 0),
		})
		if manage and not isYou then
			-- the leader's options on this member: make them the leader (crown), kick them (X)
			local lead: any, out: any = nil, nil
			lead = self.shell.button(r, {
				name = "Lead_" .. tostring(m.id), style = "crewLead", size = UDim2.fromOffset(bs, bs), anchor = Vector2.new(1, 0.5),
				pos = UDim2.new(1, -(bedge + bs + bgap), 0.5, 0), radius = "full",
				onActivate = function()
					self:manage("lead", m, lead)
				end,
			})
			UIKit.crownIcon(lead, math.floor(bs * MANAGE.crown), GOLD)
			UIKit.style(lead)
			hitArea(lead)
			out = self.shell.button(r, {
				name = "Kick_" .. tostring(m.id), style = "danger", size = UDim2.fromOffset(bs, bs), anchor = Vector2.new(1, 0.5),
				pos = UDim2.new(1, -bedge, 0.5, 0), radius = "full",
				onActivate = function()
					self:manage("kick", m, out)
				end,
			})
			UIKit.cross(out, math.floor(bs * MANAGE.cross), math.max(2, math.floor(bs * MANAGE.thick)), C.red)
			UIKit.style(out)
			hitArea(out)
			UIKit.linkH({ lead, out })
			table.insert(manage, { lead, out })
		end
		y += rowH + 3 + (if P then 5 else 7)
	end
	return y
end

function CrewPanel:renderMine(y: number, rows: { { any } }): number
	local ui, P = self.ui, self.ui.phone
	local body, W = self.shell.body, self.shell.W
	local crew = self.crew
	-- the header: [TAG] name; members, total Best Chase, LEADERBOARD place
	local rank
	for _, r in self.topRows or {} do
		if r.id == crew.id then
			rank = r.rank
			break
		end
	end
	y = self:crewHeader(y, crew, rank)
	local codeH = if P then 50 else 60
	-- (the crew's picture and colour are asked once, in CREATE; MY CREW only shows them)
	-- the invite code (a box you can select the code in, to copy it)
	local cc = card(body, "Invite", 4, y, W, codeH)
	label(cc, "INVITE CODE", if P then 10 else 12, F.label, C.muted, {
		Size = UDim2.new(0.45, -16, 1, 0), Position = UDim2.fromOffset(16, 0), TextXAlignment = UIKit.LEFT,
	})
	local code = new("TextBox", {
		Name = "Code", BackgroundTransparency = 1, Text = tostring(crew.code or ""), TextEditable = false, ClearTextOnFocus = false,
		Font = F.display, TextSize = math.floor((if P then 18 else 22) * UIKit.textK + 0.5), TextColor3 = C.cyan,
		TextXAlignment = UIKit.RIGHT, Size = UDim2.new(0.55, -16, 1, 0), AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -16, 0, 0),
		Selectable = false,
	}, cc)
	local _ = code
	y += codeH + 3 + (if P then 8 else 12)
	-- the members, best Best Chase first
	-- (the leader, with anyone else in the crew: a star and an X on each of them, 11-12)
	local members = crew.members or {}
	y = self:memberRows(y, members, nil, if crew.owner == player.UserId and #members > 1 then rows else nil)
	-- LEAVE (twice)
	local bh = ui:_t(if P then 38 else 44)
	local bw = math.min(W, if P then 170 else 200)
	y += 4
	local leaveBtn: any = nil
	leaveBtn = self.shell.button(body, {
		name = "Leave", text = "LEAVE", style = "danger", font = F.display, textSize = if P then 12 else 14,
		size = UDim2.fromOffset(bw, bh), anchor = Vector2.new(0.5, 0), pos = UDim2.fromOffset(4 + W / 2, y), radius = 8,
		onActivate = function()
			self:leave(leaveBtn)
		end,
	})
	table.insert(rows, { leaveBtn })
	y += bh + 8
	return self:answerLine(y)
end

-- A crew opened from the LEADERBOARD: its header (the back chevron at its left), then its members like MY CREW's.
-- Until CrewView answers the header shows the board row's numbers and LOADING stands for the list.
function CrewPanel:renderView(y: number, rows: { { any } }): number
	local P = self.ui.phone
	local body, W = self.shell.body, self.shell.W
	local v = self.view
	local row, crew = v.row, v.crew
	local c = crew or {
		tag = row.tag, name = row.name, count = row.n, max = CrewConfig.MaxMembers, total = row.total, pic = row.pic,
		picType = row.picType, color = row.color,
	}
	local back
	y, back = self:crewHeader(y, c, row.rank, function()
		self:closeCrew()
	end)
	table.insert(rows, { back })
	if crew then
		return self:memberRows(y, crew.members or {}, rows)
	end
	local text, color = "LOADING", C.muted
	if v.why then
		text, color = WHY[v.why] or WHY.try, C.red
	end
	label(body, text, if P then 12 else 14, F.display, color, {
		Name = if v.why then "Answer" else "Loading", Size = UDim2.fromOffset(W, 60), Position = UDim2.fromOffset(4, y),
		TextXAlignment = UIKit.CENTER,
	})
	return y + 60
end

function CrewPanel:renderTop(y: number, rows: { { any } }): number
	local P = self.ui.phone
	local body, W = self.shell.body, self.shell.W
	local list_ = self.topRows
	if not list_ then
		label(body, "LOADING", if P then 12 else 14, F.display, C.muted, { Size = UDim2.fromOffset(W, 60), Position = UDim2.fromOffset(4, y), TextXAlignment = UIKit.CENTER })
		return y + 60
	end
	if #list_ == 0 then
		label(body, if self.topFailed then WHY.try else "NO CREWS YET", if P then 12 else 14, F.display, C.muted, {
			Size = UDim2.fromOffset(W, 60), Position = UDim2.fromOffset(4, y), TextXAlignment = UIKit.CENTER,
		})
		return y + 60
	end
	local mine = self.crew and self.crew.id
	local rowH = if P then 52 else 62
	local ts = if P then 12 else 14
	table.clear(self.openBtn)
	for _, r in list_ do
		local f = card(body, "Gang_" .. tostring(r.rank), 4, y, W, rowH, r.id == mine)
		-- the whole row opens that crew (openCrew): a button under the row's words, seen only on hover / the pad's ring
		local open = self.shell.button(f, {
			name = "Open_" .. tostring(r.rank), style = "tab", size = UDim2.fromScale(1, 1), radius = 10,
			onActivate = function()
				self:openCrew(r)
			end,
		})
		self.openBtn[r.id] = open
		table.insert(rows, { open })
		local stripe = f:FindFirstChild("Stripe")
		if stripe then
			stripe.ZIndex = 2 -- (over the button's hover)
		end
		-- "#1" (was the P1 plate until 11-07: "on leaderboard it shows #1 -> then the image and the name and [] abbreviation
		-- under it"); 1-3 in the plates' gold / silver / bronze
		local rw = if P then 38 else 46
		local metal = PLATE_METAL[r.rank]
		label(f, "#" .. tostring(r.rank), ts + 1, F.display, if metal then metal[1] else C.muted, {
			Name = "Rank", Size = UDim2.fromOffset(rw, rowH), Position = UDim2.fromOffset(14, 0), TextXAlignment = UIKit.CENTER,
		})
		local d = rowH - (if P then 14 else 16)
		local px = 14 + rw + (if P then 6 else 8)
		picTile(f, r, d, { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, px, 0.5, 0) })
		local tx = px + d + (if P then 10 else 12)
		local rightW = if P then 166 else 210
		-- the crew's name, its [TAG] under it (the brackets blue); a long name stops short of the members and the total,
		-- cut with "..."
		local nameH, tagH = ts + 6, ts + 4
		local ny = math.floor((rowH - nameH - tagH) / 2)
		label(f, tostring(r.name or ""), ts, F.label, C.silver, {
			Name = "Name", Size = UDim2.new(1, -(tx + rightW + 12), 0, nameH), Position = UDim2.fromOffset(tx, ny),
			TextTruncate = Enum.TextTruncate.AtEnd,
		})
		label(f, CrewConfig.tagRich(r.tag, nil, r.color), ts - 1, F.display, C.silver, {
			Name = "Tag", RichText = true, Size = UDim2.new(1, -(tx + rightW + 12), 0, tagH), Position = UDim2.fromOffset(tx, ny + nameH),
		})
		local right = frame(f, {
			Name = "Right", AutomaticSize = X, Size = UDim2.fromOffset(0, rowH), AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -14, 0.5, 0),
		})
		list(right, "x", if P then 10 else 14, Enum.HorizontalAlignment.Right, Enum.VerticalAlignment.Center)
		local n = frame(right, { Name = "Members", AutomaticSize = X, Size = UDim2.fromScale(0, 1), LayoutOrder = 1 })
		list(n, "x", 3, nil, Enum.VerticalAlignment.Center)
		ShopIcons.draw("crew", n, ts + 4, C.muted).LayoutOrder = 1
		label(n, tostring(r.n or 0), ts, F.display, C.muted, { AutomaticSize = X, Size = UDim2.fromScale(0, 1), LayoutOrder = 2 })
		ShopIcons.money(right, tonumber(r.total) or 0, ts, C.silver, nil, nil, { LayoutOrder = 2 })
		UIKit.chevron(right, "right", ts, 2, C.muted).LayoutOrder = 3 -- (the row opens)
		y += rowH + 3 + (if P then 5 else 7)
	end
	return y
end

return CrewPanel
