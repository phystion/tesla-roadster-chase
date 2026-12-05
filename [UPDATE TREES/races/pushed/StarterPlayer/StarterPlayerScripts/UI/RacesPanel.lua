--!strict
-- RacesPanel (ui agent, races local copy 2026-11-06): the RACES panel, opened by the HUD's RACES button
-- (PanelHost.open("Races")).
-- Redesign 2026-11-06 (user: "for races -> dont use icons -> use actual low opacity screenshots as backdrop for each map.
-- Overall for the ui in game and hud for racing make it look cleaner and more presentible", then "for races stop using icons as
-- much and use the screenshots i told you about. For the layout of races ui, make it so theres a menu -> next race in: and
-- timer -> then a way to Invite to Race option each shoulkd have their own uis i dont like this current layout"):
-- a small hub and one screen per job, every track shown by its screenshot (RaceKit.trackShot), no icons, the menu's Midnight
-- Chrome look (smoked panel, chrome catch light, the police light bar under the title, the pearl buttons with the red strip).
--   menu    the hub, left to right (user, 2026-11-06: "make next race in on left side fastest times middle and invite all the
--           way right"): NEXT RACE IN + the live m:ss over the next scheduled track's screenshot (-> next), LEADERBOARDS /
--           FASTEST TIMES (-> boards), INVITE TO RACE (-> pick; -> lobby when you are in one). A pending invite shows on top
--           (the host's headshot, the track, JOIN / X).
--           In a race: IN A RACE + LEAVE (RaceLeave) under them.
--   next    the scheduled race (ReplicatedStorage.RaceState NextAt / NextTrack): the track big, NEXT RACE IN and the countdown,
--           JOIN (RaceJoin true), or JOINED + LEAVE once in (fourth pass: the scheduled races are opt-in, user: "dont make the
--           race automatic ... make it not skip but Join"; JOIN greyed while in a lobby / race), then LATER: the next three
--           tracks of the rotation (every 15 minutes, by order) with their countdowns. The hub's NEXT RACE IN tile shows JOINED
--           too.
--   pick    PICK A MAP: the 15 tracks as screenshot cards (SKY / GROUND, NEXT on the next scheduled one); pick one, CREATE
--           (RaceCreate) = your lobby, then -> invite. From the lobby, MAP comes here to change it (the host's RaceCreate
--           again changes the lobby's track), CHANGE confirms.
--   invite  INVITE: the lobby's track and racers on top, everyone else in the server (friends first, FRIEND under the name),
--           INVITE per row (RaceInvite userId; INVITED once sent, RACING while busy), INVITE ALL (RaceInvite 0 = random free
--           players in the lobby), DONE -> lobby.
--   lobby   LOBBY: the track over its screenshot, RACERS n/max and the headshots (HOST on the host's, empty places shown),
--           INVITE (-> invite), MAP (host, -> pick), LEAVE (RaceLeave), START (host: RaceStart).
--   boards  LEADERBOARDS (third pass, user: "add leaderboards for fastest time for each map"): every map as a screenshot card:
--           its name, the record (the holder's headshot, the time, the holder's name where it fits) and my best (a YOU tag,
--           gold when the record is mine); tap one -> board.
--   board   LEADERBOARD: one map's ten fastest (place, headshot, name, time m:ss.mmm; my row lit) in two columns of five, the
--           open places as faint rings; under them my best and place when I'm not in the ten.
-- A round < goes back (next / pick / boards -> menu, invite -> lobby, lobby -> menu, board -> boards); X closes. The panel
-- follows the server: a lobby that appears (CREATE, or an invite accepted from its popup) opens invite / lobby, one that goes
-- takes you back to the menu, and the panel closes itself when a race counts in (RACE IN 3, 2, 1 must be seen).
-- Also third pass: the NEXT RACE screen shows the map's record and my best, the PICK A MAP footer the picked map's record;
-- players who turned race invites off (Player attribute RaceInvites = false) read INVITES OFF in the INVITE list.
-- User, 2026-11-06: "races can also be custom races with friends or inviting random people in the lobby. Players can turn
-- this off in settings."
local Players = game:GetService("Players")
local GuiService = game:GetService("GuiService")

local UIKit = require(script.Parent:WaitForChild("UIKit"))
local PanelHost = require(script.Parent:WaitForChild("PanelHost"))
local RaceKit = require(script.Parent:WaitForChild("RaceKit"))
local RaceUIConfig = require(UIKit.Shared:WaitForChild("Race"):WaitForChild("RaceUIConfig"))

local RC = RaceUIConfig.Color
local TS = RaceUIConfig.TrackShots
local frame, list, corner, new = UIKit.frame, UIKit.list, UIKit.corner, UIKit.new
local X, Y = Enum.AutomaticSize.X, Enum.AutomaticSize.Y
local CENTER, RIGHT = Enum.TextXAlignment.Center, Enum.TextXAlignment.Right
local MID = Enum.VerticalAlignment.Center

local RacesPanel = {}
RacesPanel.__index = RacesPanel

local RACING = { Count = true, Grid = true, Racing = true, Finished = true }
local RERENDER = {
	lobby = true, invite = true, inviteGone = true, attr = true, join = true, joinNo = true, friends = true, soon = true,
	soonGone = true, grid = true, ["end"] = true, tracks = true,
}
-- the best-time lists that came in (RaceController "boards" = every map's record, "board" = one map's): only the screens
-- that show them redraw
local USES_BOARDS = { boards = true, next = true, pick = true }
local TITLE = {
	menu = "RACES", next = "NEXT RACE", pick = "PICK A MAP", invite = "INVITE", lobby = "LOBBY", boards = "LEADERBOARDS",
	board = "LEADERBOARD",
}
local BACK = { next = "menu", pick = "menu", invite = "lobby", lobby = "menu", boards = "menu", board = "boards" }

-- sizes (UI units); touch targets never under UIController's 44 px floor (ui:_t)
local function M(P: boolean, ui: any): any
	local function t(h: number): number
		return if ui and ui._t then ui:_t(h) else h
	end
	local btnH = t(if P then 36 else 46)
	local small = t(if P then 30 else 36)
	return {
		P = P,
		gap = if P then 6 else 12,
		pad = if P then 9 else 16,
		inset = if P then 6 else 9,
		radius = if P then 9 else 11,
		radiusBig = if P then 11 else 14,
		caps = if P then 9 else 11,
		tag = if P then 8 else 10,
		name = if P then 13 else 17,
		sub = if P then 9 else 10,
		hero = if P then 17 else 26,
		big = if P then 19 else 30, -- the next screen's track name
		timer = if P then 21 else 32,
		bigTimer = if P then 32 else 52,
		btnH = btnH,
		smallBtn = small,
		footer = btnH + (if P then 4 else 10),
		avatar = if P then 36 else 52,
		listRow = math.max(if P then 42 else 52, small + 8),
		rowText = if P then 12 else 15,
	}
end

---------------------------------------------------------------------------------------------
-- The panel frame
---------------------------------------------------------------------------------------------
-- Smoked glass with a gentle gradient, the chrome catch light along the top, the title in the menu's heavy italic with the
-- police light bar under it, a round < (back) and X (close), both drawn from rounded bars. Its size follows the screen
-- (RacesPanel:fit). Returns { panel, body, close, back, title, W, pd, hh, bodyY, button }.
local function buildShell(ui: any, P: boolean, onBack: () -> ()): any
	local pd = if P then 12 else 20
	local panel = frame(ui.screen, {
		Name = "Races", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(600, 300),
		BackgroundTransparency = 0.03, BackgroundColor3 = Color3.new(1, 1, 1),
	})
	corner(panel, 16)
	new("UIGradient", { Name = "Tone", Rotation = 90, Color = ColorSequence.new(RC.panelTop, RC.panelBottom) }, panel)
	RaceKit.stroke(panel, RaceUIConfig.shade(RC.panelBottom, 0.4), 1.5)
	RaceKit.catchLight(panel, 16)
	local fitScale = new("UIScale", { Name = "Fit" }, panel)
	local hh = if ui._t then ui:_t(if P then 36 else 42) else (if P then 36 else 42)
	local titleS = if P then 20 else 26
	local head = frame(panel, { Name = "Head", Position = UDim2.fromOffset(pd, pd), Size = UDim2.new(1, -pd * 2, 0, hh) })
	local back = RaceKit.roundButton(head, "Back", hh, RC.cardHi, RC.sub, function(p, sz, col)
		return UIKit.chevron(p, "left", math.floor(sz * 0.95), math.max(2, math.floor(sz * 0.16)), col)
	end, onBack, UDim2.fromOffset(0, 0), Vector2.zero, ui.register)
	back:SetAttribute("Sfx", "back")
	local title = RaceKit.title(head, "RACES", titleS, RC.text, { Name = "Title", Size = UDim2.new(1, -hh * 2 - 20, 1, -2), Position = UDim2.fromOffset(0, -2) })
	local bar = RaceKit.lightBar(head, if P then 40 else 56, 2, { Position = UDim2.fromOffset(2, math.floor(hh / 2 + titleS * 0.42 + (if P then 2 else 4))) })
	local close = RaceKit.roundButton(head, "Close", hh, RC.cardHi, RC.sub, nil, function()
		PanelHost.close()
	end, UDim2.fromScale(1, 0), Vector2.new(1, 0), ui.register)
	close:SetAttribute("Sfx", "back")
	local bodyY = pd + hh + (if P then 8 else 14)
	local body = frame(panel, { Name = "Body", Position = UDim2.fromOffset(pd, bodyY), Size = UDim2.new(1, -pd * 2, 1, -(bodyY + pd)) })
	return {
		panel = panel, body = body, close = close, back = back, title = title, bar = bar, head = head, fit = fitScale,
		W = 600 - pd * 2 - 8, pd = pd, hh = hh, bodyY = bodyY, titleS = titleS,
		button = function(parent: Instance, o: any): any
			return PanelHost.button(ui, parent, o)
		end,
	}
end

function RacesPanel.new(ui: any): any
	local self = setmetatable({}, RacesPanel) :: any
	self.ui = ui
	self.alive = true
	self.conns = {}
	local P = ui.phone == true
	self.P = P
	-- the round <: one handler, it reads the current screen (next / pick -> menu, invite -> lobby, lobby -> menu)
	self.shell = buildShell(ui, P, function()
		local to = BACK[self.view]
		if to then
			self:show(to)
		end
	end)
	self.rc = RaceKit.rc()
	self.view = "menu"
	local rc = self.rc
	if rc then
		local lobby = rc.state.lobby
		if type(lobby) == "table" and lobby.id then
			self.view = "lobby"
		end
		table.insert(self.conns, rc.on(function(kind: string, data: any)
			if kind == "count" then
				-- a race counts in: RACE IN 3, 2, 1 must be seen (the panel draws over it)
				task.defer(function()
					if self.alive and PanelHost.current() == "Races" then
						PanelHost.close()
					end
				end)
				return
			end
			if RERENDER[kind] then
				self:queue()
			elseif kind == "boards" and USES_BOARDS[self.view] then
				self:queue()
			elseif kind == "board" and self.view == "board" and data == self.boardTrack then
				self:queue()
			end
		end))
	end
	local backGui = ui.backGui
	if backGui then
		table.insert(self.conns, backGui:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
			self:centre()
		end))
	end
	table.insert(self.conns, Players.PlayerAdded:Connect(function()
		self:queue()
	end))
	table.insert(self.conns, Players.PlayerRemoving:Connect(function()
		self:queue()
	end))
	self.showcase = nil -- the INVITE TO RACE card's screenshot: one track per opening
	self:render()
	task.spawn(function()
		while self.alive do
			pcall(self.tick, self)
			task.wait(0.25)
		end
	end)
	return self
end

-- Centred on the whole screen, as DailyPanel does (the panel's root sits in the safe area under the top bar).
function RacesPanel:centre()
	local ui = self.ui
	local panel = self.shell.panel
	local back, scr = ui.backGui, ui.screen
	if not (back and scr and panel.Parent) then
		return
	end
	local s = math.max(0.01, ui.scale or 1)
	local bp, bs = back.AbsolutePosition, back.AbsoluteSize
	local sp, ss = scr.AbsolutePosition, scr.AbsoluteSize
	if bs.X < 10 or ss.X < 10 then
		return
	end
	local k = self.shell.fit.Scale
	local dx = ((bp.X + bs.X / 2) - (sp.X + ss.X / 2)) / s
	local dy = ((bp.Y + bs.Y / 2) - (sp.Y + ss.Y / 2)) / s
	local ps = panel.Size
	local roomX = math.max(0, (ss.X / s - ps.X.Offset * k) / 2 - 4)
	local roomY = math.max(0, (ss.Y / s - ps.Y.Offset * k) / 2 - 4)
	panel.Position = UDim2.new(0.5, math.floor(math.clamp(dx, -roomX, roomX) + 0.5), 0.5, math.floor(math.clamp(dy, -roomY, roomY) + 0.5))
end

-- Sizes the panel for a body of w x h (UI units) and scales it down as a whole when the view is smaller.
function RacesPanel:fit(w: number, h: number)
	local sh = self.shell
	local W = w + sh.pd * 2
	local H = sh.bodyY + h + sh.pd
	sh.panel.Size = UDim2.fromOffset(W, H)
	sh.W = W - sh.pd * 2 - 8
	local root = self.ui.root
	local rootW, rootH = root.Size.X.Offset, root.Size.Y.Offset
	local k = 1
	if rootW > 100 and rootH > 100 then
		k = math.min(1, (rootW - (if self.P then 12 else 40)) / W, (rootH - (if self.P then 12 else 40)) / H)
	end
	sh.fit.Scale = math.max(0.5, k)
	self:centre()
end

function RacesPanel:destroy()
	self.alive = false
	for _, c in self.conns do
		c:Disconnect()
	end
	self.conns = {}
	self.shell.panel:Destroy()
end

function RacesPanel:setProfile(_p: any)
	local rc = self.rc
	local on = rc and rc.racesOn()
	local best = if rc and rc.bestKey then rc.bestKey() else ""
	if on ~= self.lastOn or (best ~= self.lastBest and (USES_BOARDS[self.view] or self.view == "board")) then
		self:queue()
	end
end

function RacesPanel:queue()
	if self.queued or not self.alive then
		return
	end
	self.queued = true
	task.defer(function()
		self.queued = false
		if self.alive then
			self:render()
		end
	end)
end

-- the body's size (UI units)
function RacesPanel:bodySize(): (number, number)
	local sh = self.shell
	local ps = sh.panel.Size
	return ps.X.Offset - sh.pd * 2, ps.Y.Offset - sh.bodyY - sh.pd
end

function RacesPanel:button(parent: Instance, o: any): any
	return self.shell.button(parent, o)
end

-- Go to a screen (menu, next, pick, invite, lobby).
function RacesPanel:show(view: string)
	if TITLE[view] then
		self.view = view
		self:render()
	end
end

-- Gamepad keys PanelHost hands over (A presses the selected control and Y closes in PanelHost itself): B steps back a screen,
-- and on the hub closes the panel, as before.
function RacesPanel:onKey(kc: Enum.KeyCode)
	if kc == Enum.KeyCode.ButtonB then
		local to = BACK[self.view]
		if to then
			UIKit.sound("back")
			self:show(to)
		else
			PanelHost.close()
		end
	end
end

---------------------------------------------------------------------------------------------
-- Render
---------------------------------------------------------------------------------------------
function RacesPanel:render()
	local sh = self.shell
	local body = sh.body
	-- a redraw of the same screen keeps the gamepad's selection on the same control (the boards redraw when their lists come in)
	local selName: string? = nil
	local sel = GuiService.SelectedObject
	if sel and sel:IsDescendantOf(sh.panel) then
		selName = sel.Name
	end
	local viewBefore = self.view
	for _, c in body:GetChildren() do
		if c:IsA("GuiObject") then
			c:Destroy()
		end
	end
	self.timers, self.defaultBtn = {}, nil
	self.timer, self.timerAt = nil, nil
	local rc = self.rc
	if not rc then
		return
	end
	self.lastOn = rc.racesOn()
	self.lastBest = if rc.bestKey then rc.bestKey() else ""
	self.lastNext = tostring(rc.nextAt()) .. ":" .. tostring(rc.nextTrack())
	-- follow the server: a lobby appearing / going changes the screen
	local lobby = rc.state.lobby
	local inLobby = type(lobby) == "table" and lobby.id ~= nil
	if inLobby and not self.hadLobby then
		if self.view == "pick" and self.creating then
			self.view = "invite" -- CREATE -> invite players next
		elseif self.view ~= "pick" and self.view ~= "invite" then
			self.view = "lobby" -- (an invite accepted from its popup, or reopening the panel in a lobby)
		end
	elseif not inLobby and (self.view == "invite" or self.view == "lobby" or (self.view == "pick" and self.changing)) then
		self.view = "menu"
	end
	if inLobby and self.view == "pick" and self.changing and self.changeFrom and lobby.track ~= self.changeFrom then
		self.view = "lobby" -- the map changed
	end
	if inLobby and self.view == "pick" and self.creating and self.hadLobby then
		-- CREATE while already hosting = a new map: back to the lobby once the server answers
		if lobby.track == self.picked then
			self.view = "lobby"
		end
	end
	self.hadLobby = inLobby
	if self.view ~= "pick" then
		self.creating, self.changing, self.changeFrom = false, false, nil
	end
	local view = self.view
	sh.title.Text = TITLE[view] or "RACES"
	local hasBack = BACK[view] ~= nil
	sh.back.Visible = hasBack
	local shift = if hasBack then sh.hh + 12 else 0
	sh.title.Position = UDim2.fromOffset(shift, -2)
	sh.bar.Position = UDim2.fromOffset(shift + 2, sh.bar.Position.Y.Offset)
	local m = M(self.P, self.ui)
	if view == "next" then
		self:nextView(body, m)
	elseif view == "pick" then
		self:pickView(body, m)
	elseif view == "invite" and inLobby then
		self:inviteView(body, m, lobby)
	elseif view == "lobby" and inLobby then
		self:lobbyView(body, m, lobby)
	elseif view == "boards" then
		self:boardsView(body, m)
	elseif view == "board" and type(self.boardTrack) == "string" then
		self:boardView(body, m, self.boardTrack)
	else
		self.view = "menu"
		sh.title.Text = TITLE.menu
		sh.back.Visible = false
		sh.title.Position = UDim2.fromOffset(0, -2)
		sh.bar.Position = UDim2.fromOffset(2, sh.bar.Position.Y.Offset)
		self:menuView(body, m)
	end
	local ui = self.ui
	ui.defaultButton = self.defaultBtn or sh.close
	if ui.input == "Gamepad" then
		local keep: Instance? = nil
		if selName and self.view == viewBefore then
			keep = sh.panel:FindFirstChild(selName, true)
			if keep and not (keep:IsA("GuiObject") and keep.Selectable and keep.Visible) then
				keep = nil
			end
		end
		pcall(function()
			GuiService.SelectedObject = keep or ui.defaultButton
		end)
	end
end

function RacesPanel:tick()
	local rc = self.rc
	if not rc then
		return
	end
	local key = tostring(rc.nextAt()) .. ":" .. tostring(rc.nextTrack())
	if key ~= self.lastNext then
		self:render()
		return
	end
	local now = rc.now()
	for _, t in self.timers do
		if t.label.Parent then
			t.label.Text = RaceUIConfig.clock(t.at - now)
		end
	end
end

local function addTimer(self: any, label: TextLabel, at: number?)
	if at then
		table.insert(self.timers, { label = label, at = at })
	end
end

---------------------------------------------------------------------------------------------
-- Pieces
---------------------------------------------------------------------------------------------
-- A column of lines centred vertically at x in `parent` (AutomaticSize Y): add children with LayoutOrder.
local function textBlock(parent: Instance, x: number, w: number, gap: number, z: number, anchorY: number?): Frame
	local ay = anchorY or 0.5
	local b = frame(parent, {
		Name = "Text", AnchorPoint = Vector2.new(0, ay), Position = UDim2.new(0, x, ay, 0), Size = UDim2.fromOffset(w, 0),
		AutomaticSize = Y, ZIndex = z,
	})
	list(b, "y", gap, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Top)
	return b
end

-- A big tappable tile over a track's screenshot (menu options, track cards): hover / gamepad selection brighten the
-- screenshot and light the edge; picked = a cyan edge. o = { name, size, pos, track (or tracks = several side by side),
-- radius, scrim, rest, lit, picked, disabled, onPress }. Returns the button and the screenshot frame (put text on it,
-- ZIndex 5+).
local function tile(self: any, parent: Instance, o: any): (TextButton, Frame)
	local btn = new("TextButton", {
		Name = o.name, Text = "", AutoButtonColor = false, BackgroundTransparency = 1, BorderSizePixel = 0,
		Size = o.size, Position = o.pos or UDim2.new(), AnchorPoint = o.anchor or Vector2.zero, Selectable = o.disabled ~= true,
	}, parent)
	btn.SelectionImageObject = UIKit.blank
	btn:SetAttribute("Disabled", o.disabled == true)
	local rest = if o.disabled then TS.dim elseif o.picked then TS.picked else (o.rest or TS.transparency)
	local shot = if type(o.tracks) == "table" and #o.tracks > 0
		then RaceKit.trackCollage(btn, o.tracks, { radius = o.radius, transparency = rest, scrim = o.scrim or "bottom" })
		else RaceKit.trackShot(btn, o.track, { radius = o.radius, transparency = rest, scrim = o.scrim or "bottom" })
	local st = shot:FindFirstChild("Stroke") :: UIStroke?
	local restColor = if st then st.Color else Color3.new()
	if o.picked and st then
		st.Color, st.Thickness = RC.cyan, 2.5
	end
	local function look(lit: boolean)
		if o.picked or o.disabled or not st then
			return
		end
		RaceKit.setShot(shot, if lit then (o.lit or TS.hover) else rest)
		st.Color = if lit then RC.sub else restColor
		st.Thickness = if lit then 2 else 1.5
	end
	if not o.disabled then
		local press = function()
			UIKit.sound("click")
			if o.onPress then
				o.onPress()
			end
		end
		if self.ui.register then
			self.ui.register(btn, press)
		else
			btn.Activated:Connect(press)
		end
		btn.SelectionGained:Connect(function()
			look(true)
			UIKit.sound("hover", true)
		end)
		btn.SelectionLost:Connect(function()
			look(false)
		end)
		btn.MouseEnter:Connect(function()
			look(true)
			UIKit.sound("hover")
		end)
		btn.MouseLeave:Connect(function()
			look(false)
		end)
	end
	return btn, shot
end

-- The newest pending invite as a strip: the host's headshot, INVITE + the host's name, the track; JOIN / X.
function RacesPanel:inviteStrip(parent: Instance, w: number, h: number, m: any, inv: any)
	local rc, ui = self.rc, self.ui
	local pad = m.pad
	local tr = rc.track(inv.track)
	local kind = if tr then tr.kind else RaceUIConfig.kindOf(inv.track)
	local holder = frame(parent, { Name = "Invite", Size = UDim2.fromOffset(w, h) })
	local shot = RaceKit.trackShot(holder, tr or inv.track, { radius = m.radiusBig, transparency = TS.banner, scrim = "left" })
	local avS = math.min(h - pad * 2, if m.P then 46 else 60)
	local av = RaceKit.avatar(shot, tonumber(inv.from) or 0, avS, RaceUIConfig.kindColor(kind), UDim2.fromOffset(pad + avS / 2, h / 2))
	RaceKit.z(av, 5)
	local x0 = pad * 2 + avS
	local closeS = m.btnH
	local joinW = if m.P then 92 else 112
	local right = pad + closeS + 8 + joinW + 10
	local blk = textBlock(shot, x0, w - x0 - right, if m.P then 1 else 3, 5)
	local from = frame(blk, { Name = "From", Size = UDim2.new(1, 0, 0, m.caps + 5), LayoutOrder = 1, ZIndex = 5 })
	list(from, "x", 6, nil, MID)
	RaceKit.caps(from, "INVITE", m.caps, RC.blue, { AutomaticSize = X, Size = UDim2.fromScale(0, 1), LayoutOrder = 1, ZIndex = 5 })
	local host = rc.playerById(tonumber(inv.from) or 0)
	if host then
		local t = RaceKit.text(from, host.DisplayName, m.caps + 2, RC.sub, {
			Name = "Host", AutomaticSize = X, Size = UDim2.fromScale(0, 1), LayoutOrder = 2, ZIndex = 5, TextTruncate = Enum.TextTruncate.AtEnd,
		})
		t.FontFace = RaceKit.F.body
	end
	RaceKit.title(blk, string.upper(tr and tr.name or tostring(inv.track)), m.hero, RC.text, {
		Name = "Track", Size = UDim2.new(1, 0, 0, m.hero + 6), LayoutOrder = 2, ZIndex = 5, TextTruncate = Enum.TextTruncate.AtEnd,
	}, true)
	local id = inv.id
	local yes = RaceKit.chromeButton(shot, {
		name = "Accept", kind = "primary", text = "JOIN", size = UDim2.fromOffset(joinW, m.btnH), anchor = Vector2.new(1, 0.5),
		pos = UDim2.new(1, -(pad + closeS + 8), 0.5, 0), zIndex = 6, register = ui.register, sfx = "confirm",
		onPress = function()
			rc.reply(id, true)
		end,
	})
	local no = RaceKit.roundButton(shot, "Decline", closeS, RC.cardHi, RC.text, nil, function()
		rc.reply(id, false)
	end, UDim2.new(1, -pad, 0.5, 0), Vector2.new(1, 0.5), ui.register)
	no:SetAttribute("Sfx", "back")
	RaceKit.z(no, 6)
	return yes
end

-- A time in the boards' type (GothamSSm Bold upright: steadier digits than the heavy italic), outlined over screenshots.
local function timeLabel(parent: Instance, str: string, size: number, color: Color3, props: { [string]: any }, outline: boolean?): TextLabel
	local t = RaceKit.text(parent, str, size, color, props, outline)
	t.FontFace = RaceKit.F.time
	return t
end

local function myId(): number
	local lp = Players.LocalPlayer
	return if lp then lp.UserId else 0
end

-- A map's record and my best as a small right-aligned stack on smoked glass (the NEXT RACE screen: the right side of a
-- screenshot is its brightest): RECORD, the time, the holder; then YOU and my time when the record isn't mine. Nothing when
-- there is neither. pos = the box's top-right corner.
function RacesPanel:recordBlock(parent: Instance, m: any, rec: any, mine: number?, pos: UDim2, dim: boolean?): Frame?
	if not rec and not mine then
		return nil
	end
	local P = self.P
	local box = RaceKit.glass(parent, {
		Name = "Record", AnchorPoint = Vector2.new(1, 0), Position = pos, AutomaticSize = Enum.AutomaticSize.XY, Size = UDim2.new(),
		ZIndex = 5,
	}, if P then 8 else 10, RC.glass, 0.3)
	local blk = frame(box, { Name = "Content", AutomaticSize = Enum.AutomaticSize.XY, Size = UDim2.new(), ZIndex = 6 })
	UIKit.pad(blk, if P then 8 else 12, if P then 8 else 12, if P then 4 else 7, if P then 5 else 8)
	list(blk, "y", if P then 0 else 2, Enum.HorizontalAlignment.Right, Enum.VerticalAlignment.Top)
	local recMine = rec ~= nil and tonumber(rec.userId) == myId()
	local function line(order: number, h: number): Frame
		local l = frame(blk, { Name = "Line" .. order, AutomaticSize = X, Size = UDim2.fromOffset(0, h), LayoutOrder = order, ZIndex = 5 })
		list(l, "x", if P then 4 else 6, Enum.HorizontalAlignment.Right, MID)
		return l
	end
	if rec then
		if P then
			-- phones: RECORD and the time on one line (the box stays clear of SKIP, which the touch floor makes tall)
			local head = line(1, 19)
			RaceKit.caps(head, "RECORD", m.caps, if dim then RC.faint else RC.blue, {
				Name = "Head", AutomaticSize = X, Size = UDim2.fromScale(0, 1), LayoutOrder = 1, ZIndex = 5,
			}, true)
			timeLabel(head, RaceUIConfig.boardTime(rec.ms), 15, if dim then RC.faint else RC.text, {
				Name = "Time", AutomaticSize = X, Size = UDim2.fromScale(0, 1), LayoutOrder = 2, ZIndex = 5,
			}, true)
		else
			RaceKit.caps(blk, "RECORD", m.caps, if dim then RC.faint else RC.blue, {
				Name = "Head", AutomaticSize = X, Size = UDim2.fromOffset(0, m.caps + 5), LayoutOrder = 1, ZIndex = 5, TextXAlignment = RIGHT,
			}, true)
			timeLabel(blk, RaceUIConfig.boardTime(rec.ms), 26, if dim then RC.faint else RC.text, {
				Name = "Time", AutomaticSize = X, Size = UDim2.fromOffset(0, 30), LayoutOrder = 2, ZIndex = 5, TextXAlignment = RIGHT,
			}, true)
		end
		local who = line(3, m.sub + 8)
		local avS = m.sub + 7
		local av = RaceKit.avatar(who, tonumber(rec.userId) or 0, avS, if recMine then RC.record else nil)
		av.LayoutOrder = 1
		av.AnchorPoint = Vector2.zero
		RaceKit.z(av, 5)
		local nm = RaceKit.text(who, if recMine then "YOU" else tostring(rec.name or ""), m.sub + 1, if recMine then RC.record elseif dim then RC.faint else RC.sub, {
			Name = "Holder", AutomaticSize = X, Size = UDim2.fromOffset(0, m.sub + 8), LayoutOrder = 2, ZIndex = 5,
		}, true)
		nm.FontFace = RaceKit.F.body
		local cap = Instance.new("UISizeConstraint")
		cap.MaxSize = Vector2.new(if P then 120 else 180, math.huge)
		cap.Parent = nm
		nm.TextTruncate = Enum.TextTruncate.AtEnd
	end
	if mine and not recMine then
		local you = line(4, m.sub + 8)
		if rec then
			you.Size = UDim2.fromOffset(0, m.sub + (if P then 10 else 14))
		end
		RaceKit.caps(you, "YOU", m.tag, if dim then RC.faint else RC.best, {
			Name = "You", AutomaticSize = X, Size = UDim2.fromScale(0, 1), LayoutOrder = 1, ZIndex = 5,
		}, true)
		timeLabel(you, RaceUIConfig.boardTime(mine), m.sub + 3, if dim then RC.faint else RC.best, {
			Name = "Best", AutomaticSize = X, Size = UDim2.fromScale(0, 1), LayoutOrder = 2, ZIndex = 5,
		}, true)
	end
	return box
end

---------------------------------------------------------------------------------------------
-- menu: NEXT RACE IN / LEADERBOARDS (FASTEST TIMES) / INVITE TO RACE
---------------------------------------------------------------------------------------------
-- A few tracks for a backdrop (one pick per opening): `n` of them, none of `avoid`.
local function pickTracks(rc: any, n: number, avoid: { [string]: boolean }): { any }
	local all = rc.tracks()
	local pool = {}
	for _, t in all do
		if not avoid[t.id] then
			table.insert(pool, t)
		end
	end
	if #pool < n then
		pool = table.clone(all)
	end
	local out = {}
	while #out < n and #pool > 0 do
		table.insert(out, table.remove(pool, math.random(1, #pool)))
	end
	return out
end

function RacesPanel:menuView(body: Instance, m: any)
	local rc = self.rc
	local P = self.P
	local W = RaceUIConfig.Size.panelW.menu[if P then "phone" else "pc"] - self.shell.pd * 2
	local gap = if P then 8 else 14
	local cardH = if P then 140 else 200
	local inviteH = math.max(if P then 60 else 84, m.btnH + (if P then 14 else 24))
	local racing = RACING[rc.attr("RaceState")] == true
	local newest = nil
	for _, inv in rc.state.invites do
		if not newest or (tonumber(inv.expires) or 0) > (tonumber(newest.expires) or 0) then
			newest = inv
		end
	end
	local stripH = math.max(if P then 52 else 60, m.btnH + 8)
	local H = cardH + (if newest then inviteH + gap else 0) + (if racing then stripH + gap else 0)
	self:fit(W, H)
	local y = 0
	if newest then
		self.defaultBtn = self:inviteStrip(body, W, inviteH, m, newest)
		y += inviteH + gap
	end
	-- three options side by side (the third pass added LEADERBOARDS)
	local cardW = math.floor((W - gap * 2) / 3)
	local lastW = W - (cardW + gap) * 2
	local pad = m.pad
	local textW = cardW - pad * 2 - 4
	local bottomY = -(if P then 9 else 14)
	local wordS = m.hero + 2 -- the options' words (two lines on a tile)
	-- NEXT RACE IN, the left tile (LEADERBOARDS / FASTEST TIMES the middle one, INVITE TO RACE the right one)
	local at = rc.nextAt()
	local nextId = rc.nextTrack()
	local tr = rc.track(nextId)
	-- (not dimmed when RACE NOTIFICATION is off: that setting only stops the heads-up, the race can still be joined)
	local joined = rc.joined(at)
	local nb, ns = tile(self, body, {
		name = "MenuNext", size = UDim2.fromOffset(cardW, cardH), pos = UDim2.fromOffset(0, y), track = tr or nextId,
		radius = m.radiusBig, scrim = "left", rest = TS.banner,
		onPress = function()
			self:show("next")
		end,
	})
	local blk = textBlock(ns, pad + 2, textW, if P then 0 else 2, 5, 0)
	blk.Position = UDim2.fromOffset(pad + 2, if P then 10 else 16)
	RaceKit.caps(blk, "NEXT RACE IN", m.caps, RC.blue, { Name = "Head", Size = UDim2.new(1, 0, 0, m.caps + 5), LayoutOrder = 1, ZIndex = 5 }, true)
	local timer = RaceKit.title(blk, if at then RaceUIConfig.clock(at - rc.now()) else "-:--", m.bigTimer, RC.text, {
		Name = "Timer", Size = UDim2.new(1, 0, 0, m.bigTimer + 8), LayoutOrder = 2, ZIndex = 5,
	}, true)
	addTimer(self, timer, at)
	local foot = textBlock(ns, pad + 2, textW, if P then 0 else 2, 5, 1)
	foot.Position = UDim2.new(0, pad + 2, 1, bottomY)
	RaceKit.title(foot, if tr then string.upper(tr.name) elseif type(nextId) == "string" then string.upper(nextId) else "", m.hero, RC.text, {
		Name = "Track", Size = UDim2.new(1, 0, 0, m.hero + 6), LayoutOrder = 1, ZIndex = 5, TextTruncate = Enum.TextTruncate.AtEnd,
	}, true)
	if joined then
		RaceKit.pill(ns, "JOINED", RC.green, m.tag, {
			Name = "State", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -m.inset - 2, 0, m.inset + 2), ZIndex = 5,
		})
	end
	if tr then
		local line = RaceKit.detailLine(foot, tr, m.sub, RC.sub, { LayoutOrder = 2 }, true)
		RaceKit.z(line, 5)
	end
	-- INVITE TO RACE, the right tile (your lobby when you are in one; not while racing)
	local lobby = rc.state.lobby
	local inLobby = type(lobby) == "table" and lobby.id ~= nil
	local showTrack: any
	if inLobby then
		showTrack = rc.track(lobby.track) or lobby.track
	else
		if not self.showcase then
			local one = pickTracks(rc, 1, { [nextId or ""] = true })
			self.showcase = if one[1] then one[1].id else nil
		end
		showTrack = (self.showcase and rc.track(self.showcase)) or "CityPark"
	end
	local _, is = tile(self, body, {
		name = "MenuInvite", size = UDim2.fromOffset(lastW, cardH), pos = UDim2.fromOffset((cardW + gap) * 2, y), track = showTrack,
		radius = m.radiusBig, scrim = "left", rest = TS.banner, disabled = racing,
		onPress = function()
			self:show(if inLobby then "lobby" else "pick")
		end,
	})
	local iblk = textBlock(is, pad + 2, lastW - pad * 2 - 4, if P then 1 else 3, 5, 1)
	iblk.Position = UDim2.new(0, pad + 2, 1, bottomY)
	if inLobby then
		local members = if type(lobby.members) == "table" then #lobby.members else 1
		RaceKit.caps(iblk, string.format("YOUR LOBBY  %d/%d", members, tonumber(lobby.max) or 8), m.caps, RC.blue, {
			Size = UDim2.new(1, 0, 0, m.caps + 5), LayoutOrder = 1, ZIndex = 5,
		}, true)
	else
		RaceKit.caps(iblk, "CUSTOM RACE", m.caps, if racing then RC.faint else RC.blue, { Size = UDim2.new(1, 0, 0, m.caps + 5), LayoutOrder = 1, ZIndex = 5 }, true)
	end
	-- (as tall as its lines: two on these tiles; the caption sits right on top)
	local inviteWord = RaceKit.title(iblk, "INVITE TO RACE", wordS, if racing then RC.faint else RC.text, {
		Name = "Word", Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Y, LayoutOrder = 2, ZIndex = 5, TextWrapped = true,
	}, not racing)
	inviteWord.LineHeight = 0.95
	-- LEADERBOARDS / FASTEST TIMES, the middle tile: every map's fastest times, over three maps' screenshots side by side
	if not self.boardShowcase then
		local avoid = { [nextId or ""] = true, [self.showcase or ""] = true }
		local trio = pickTracks(rc, 3, avoid)
		if #trio > 0 then
			self.boardShowcase = {}
			for _, t in trio do
				table.insert(self.boardShowcase, t.id)
			end
		end
	end
	local collage = {}
	for _, id in self.boardShowcase or {} do
		table.insert(collage, rc.track(id) or id)
	end
	if #collage == 0 then
		collage = { "SkyHalo", "CityRing", "SkyCoaster" }
	end
	local _, bs = tile(self, body, {
		name = "MenuBoards", size = UDim2.fromOffset(cardW, cardH), pos = UDim2.fromOffset(cardW + gap, y), tracks = collage,
		radius = m.radiusBig, scrim = "left", rest = TS.banner,
		onPress = function()
			self:show("boards")
		end,
	})
	local bblk = textBlock(bs, pad + 2, textW, if P then 1 else 3, 5, 1)
	bblk.Position = UDim2.new(0, pad + 2, 1, bottomY)
	RaceKit.caps(bblk, "LEADERBOARDS", m.caps, RC.blue, { Size = UDim2.new(1, 0, 0, m.caps + 5), LayoutOrder = 1, ZIndex = 5 }, true)
	local boardsWord = RaceKit.title(bblk, "FASTEST TIMES", wordS, RC.text, {
		Name = "Word", Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Y, LayoutOrder = 2, ZIndex = 5, TextWrapped = true,
	}, true)
	boardsWord.LineHeight = 0.95
	y += cardH + gap
	if racing then
		-- in a race: LEAVE (DNF, back to the city)
		local strip = RaceKit.glass(body, { Name = "Racing", Size = UDim2.fromOffset(W, stripH), Position = UDim2.fromOffset(0, y) }, m.radiusBig, RC.glass, 0.1)
		RaceKit.caps(strip, "IN A RACE", m.caps + 1, RC.sub, { Size = UDim2.new(0.5, 0, 1, 0), Position = UDim2.fromOffset(pad + 2, 0), ZIndex = 3 })
		local leave = RaceKit.chromeButton(strip, {
			name = "Leave", kind = "danger", text = "LEAVE", size = UDim2.fromOffset(if P then 100 else 130, m.btnH), anchor = Vector2.new(1, 0.5),
			pos = UDim2.new(1, -math.floor((stripH - m.btnH) / 2) - 2, 0.5, 0), register = self.ui.register, sfx = "back", zIndex = 4,
			onPress = function()
				rc.leave()
			end,
		})
		self.leaveBtn = leave
	end
	self.defaultBtn = self.defaultBtn or nb
end

---------------------------------------------------------------------------------------------
-- next: the scheduled race
---------------------------------------------------------------------------------------------
function RacesPanel:nextView(body: Instance, m: any)
	local rc, ui = self.rc, self.ui
	local P = self.P
	local W = RaceUIConfig.Size.panelW.next[if P then "phone" else "pc"] - self.shell.pd * 2
	local heroH = if P then 150 else 250
	local laterN = 3
	local laterGap = if P then 6 else 12
	local laterH = if P then 58 else 84
	local capH = m.caps + (if P then 4 else 6)
	local H = heroH + (if P then 8 else 14) + capH + (if P then 4 else 6) + laterH
	self:fit(W, H)
	local at = rc.nextAt()
	local id = rc.nextTrack()
	local tr = rc.track(id)
	-- (not dimmed when NEXT RACE NOTIFICATION is off: that setting only stops the heads-up, the race can still be joined)
	local joined = rc.joined(at)
	local busy = rc.attr("RaceState") ~= nil -- in a lobby / race: no JOIN (the server takes nobody busy)
	local pad = m.pad + (if P then 0 else 4)
	local hero = RaceKit.trackShot(body, tr or id, {
		Name = "Track", Size = UDim2.fromOffset(W, heroH), radius = m.radiusBig, transparency = 0.18, scrim = "left",
	})
	-- top left: NEXT RACE IN and the countdown
	local top = textBlock(hero, pad, W * 0.6, if P then 0 else 2, 5, 0)
	top.Position = UDim2.fromOffset(pad, if P then 10 else 18)
	RaceKit.caps(top, "NEXT RACE IN", m.caps + 1, RC.blue, { Name = "Head", Size = UDim2.new(1, 0, 0, m.caps + 6), LayoutOrder = 1, ZIndex = 5 }, true)
	local timer = RaceKit.title(top, if at then RaceUIConfig.clock(at - rc.now()) else "-:--", m.bigTimer + (if P then 4 else 12), RC.text, {
		Name = "Timer", Size = UDim2.new(1, 0, 0, m.bigTimer + (if P then 12 else 22)), LayoutOrder = 2, ZIndex = 5,
	}, true)
	addTimer(self, timer, at)
	self.timer, self.timerAt = timer, at
	-- top right: the map's record and my best (the boards)
	if type(id) == "string" then
		local sum = rc.boards()
		local rec = sum and type(sum.tracks) == "table" and sum.tracks[id] or nil
		self:recordBlock(hero, m, rec, rc.best(id), UDim2.new(1, -pad, 0, if P then 10 else 18))
	end
	-- bottom left: the track
	local foot = textBlock(hero, pad, W * 0.62, if P then 1 else 4, 5, 1)
	foot.Position = UDim2.new(0, pad, 1, -(if P then 10 else 18))
	RaceKit.title(foot, if tr then string.upper(tr.name) elseif type(id) == "string" then string.upper(id) else "", m.big + (if P then 0 else 4), RC.text, {
		Name = "Name", Size = UDim2.new(1, 0, 0, m.big + (if P then 6 else 10)), LayoutOrder = 1, ZIndex = 5, TextTruncate = Enum.TextTruncate.AtEnd,
	}, true)
	if tr then
		local line = RaceKit.detailLine(foot, tr, m.sub + 1, RC.sub, { LayoutOrder = 2 }, true)
		RaceKit.z(line, 5)
	end
	-- bottom right: JOIN, or JOINED and LEAVE (the scheduled races are opt-in: only joined players are taken in); a refused
	-- JOIN shows its reason there for a moment (the server's "joinNo"), then JOIN again
	local actW = if P then 86 else 120
	local bottom = if P then 8 else 16
	local refused = if not joined then rc.joinNoText() else nil
	if refused then
		RaceKit.pill(hero, refused, RC.police, m.tag + 2, {
			Name = "Refused", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -pad, 1, -(bottom + m.btnH / 2)), ZIndex = 6,
		})
	elseif joined then
		self.defaultBtn = RaceKit.chromeButton(hero, {
			name = "Leave", kind = "secondary", text = "LEAVE", size = UDim2.fromOffset(actW, m.btnH), anchor = Vector2.new(1, 1),
			pos = UDim2.new(1, -pad, 1, -bottom), zIndex = 6, register = ui.register, sfx = "back",
			onPress = function()
				rc.join(false)
			end,
		})
		RaceKit.pill(hero, "JOINED", RC.green, m.tag + 2, {
			Name = "State", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -(pad + actW + (if P then 8 else 12)), 1, -(bottom + m.btnH / 2)),
			ZIndex = 6,
		})
	else
		self.defaultBtn = RaceKit.chromeButton(hero, {
			name = "Join", kind = "primary", text = "JOIN", size = UDim2.fromOffset(actW, m.btnH), anchor = Vector2.new(1, 1),
			pos = UDim2.new(1, -pad, 1, -bottom), zIndex = 6, register = ui.register, sfx = "confirm", disabled = busy or at == nil,
			onPress = function()
				if not busy and at ~= nil then
					rc.join(true)
				end
			end,
		})
	end
	-- LATER: the next tracks of the rotation (RaceSchedule: slot k + 1 takes the next track by order), with their countdowns
	local ly = heroH + (if P then 8 else 14)
	RaceKit.caps(body, "LATER", m.caps, RC.sub, { Name = "Later", Position = UDim2.fromOffset(2, ly), Size = UDim2.fromOffset(W, capH) })
	local all = rc.tracks()
	local idx = nil
	for i, t in all do
		if t.id == id then
			idx = i
		end
	end
	local every = rc.schedule().Every
	local joinedAt = rc.joinedAt()
	local cw = math.floor((W - (laterN - 1) * laterGap) / laterN)
	local cy = ly + capH + (if P then 4 else 6)
	for k = 1, laterN do
		local t = if idx and #all > 0 then all[((idx - 1 + k) % #all) + 1] else nil
		local card = RaceKit.trackShot(body, t, {
			Name = "Later" .. k, Size = UDim2.fromOffset(cw, laterH), Position = UDim2.fromOffset((k - 1) * (cw + laterGap), cy), radius = m.radius,
			transparency = TS.transparency, scrim = "left",
		})
		if t then
			local b = textBlock(card, m.inset + 4, cw - m.inset * 2 - 8, 0, 5)
			RaceKit.title(b, string.upper(t.name), m.name, RC.text, {
				Name = "Name", Size = UDim2.new(1, 0, 0, m.name + 4), LayoutOrder = 1, ZIndex = 5, TextTruncate = Enum.TextTruncate.AtEnd,
			}, true)
			local tl = RaceKit.title(b, if at then RaceUIConfig.clock(at + every * k - rc.now()) else "", m.sub + 2, RC.sub, {
				Name = "Timer", Size = UDim2.new(1, 0, 0, m.sub + 6), LayoutOrder = 2, ZIndex = 5,
			}, true)
			tl.FontFace = RaceKit.F.time
			addTimer(self, tl, if at then at + every * k else nil)
			if at and joinedAt and math.abs(joinedAt - (at + every * k)) < 1 then
				-- joined for this later one (a JOIN after the next one's count-in had begun)
				RaceKit.pill(card, "JOINED", RC.green, m.tag, {
					Name = "Joined", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -m.inset, 0, m.inset), ZIndex = 6,
				})
			end
		end
	end
	self.defaultBtn = self.defaultBtn or self.shell.back
end

---------------------------------------------------------------------------------------------
-- pick: PICK A MAP
---------------------------------------------------------------------------------------------
function RacesPanel:pickView(body: Instance, m: any)
	local rc = self.rc
	local P = self.P
	local W = RaceUIConfig.Size.panelW.pick[if P then "phone" else "pc"] - self.shell.pd * 2
	local gap = m.gap
	local cols = 5
	local tracks = rc.tracks()
	local count = if #tracks > 0 then #tracks else 15
	local rows = math.max(1, math.ceil(count / cols))
	local cw = math.floor((W - (cols - 1) * gap) / cols)
	local ch = math.floor(cw * (if P then 0.58 else 0.78))
	local gridH = rows * ch + (rows - 1) * gap
	local H = gridH + gap + m.footer
	self:fit(W, H)
	local lobby = rc.state.lobby
	local inLobby = type(lobby) == "table" and lobby.id ~= nil
	local isHost = inLobby and tonumber(lobby.host) == (Players.LocalPlayer and Players.LocalPlayer.UserId or 0)
	if self.changing and not self.picked and inLobby then
		self.picked = lobby.track
	end
	local picked = self.picked and rc.track(self.picked) or nil
	if not picked then
		self.picked = nil
	end
	local x0 = math.floor((W - (cols * cw + (cols - 1) * gap)) / 2)
	local nextId = rc.nextTrack()
	local cards = {}
	if #tracks == 0 then
		-- not read yet: quiet empty cards where the tracks will be
		for i = 1, count do
			local c0, r0 = (i - 1) % cols, (i - 1) // cols
			local e = frame(body, {
				Name = "Empty" .. i, BackgroundTransparency = 0.55, BackgroundColor3 = RC.card, Size = UDim2.fromOffset(cw, ch),
				Position = UDim2.fromOffset(x0 + c0 * (cw + gap), r0 * (ch + gap)),
			})
			corner(e, m.radius)
			RaceKit.stroke(e, RaceUIConfig.shade(RC.card, 0.55), 1)
		end
	end
	for i, tr in tracks do
		local c0, r0 = (i - 1) % cols, (i - 1) // cols
		local id = tr.id
		local btn, shot = tile(self, body, {
			name = "Track_" .. id, size = UDim2.fromOffset(cw, ch), pos = UDim2.fromOffset(x0 + c0 * (cw + gap), r0 * (ch + gap)), track = tr,
			radius = m.radius, scrim = "bottom", picked = self.picked == id,
			onPress = function()
				self.picked = if self.picked == id then nil else id
				self:render()
			end,
		})
		RaceKit.kindTag(shot, tr.kind, m.tag, { Position = UDim2.fromOffset(m.inset, m.inset), ZIndex = 5 })
		if id == nextId then
			RaceKit.pill(shot, "NEXT", RC.blue, m.tag, { Name = "Next", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -m.inset, 0, m.inset), ZIndex = 5 })
		end
		local detailH = math.ceil(m.sub * 1.4)
		RaceKit.title(shot, string.upper(tr.name), m.name, RC.text, {
			Name = "Name", AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, m.inset + 1, 1, -(m.inset - 3 + detailH)),
			Size = UDim2.new(1, -(m.inset * 2 + 2), 0, m.name + 4), ZIndex = 5, TextTruncate = Enum.TextTruncate.AtEnd,
		}, true)
		local line = RaceKit.detailLine(shot, tr, m.sub, RC.sub, { AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, m.inset + 1, 1, -(m.inset - 3)) })
		RaceKit.z(line, 5)
		cards[i] = btn
	end
	-- footer: the picked map, CREATE (CHANGE when changing the lobby's map)
	local fy = gridH + gap
	local foot = RaceKit.glass(body, { Name = "Footer", Size = UDim2.fromOffset(W, m.footer), Position = UDim2.fromOffset(0, fy) }, m.radiusBig, RC.glass, 0.12)
	local actW = if P then 130 else 190
	-- the picked map's record (and my best when the record isn't mine), right of its name
	local rec, mineBest = nil, nil
	if picked then
		local sum = rc.boards()
		rec = sum and type(sum.tracks) == "table" and sum.tracks[picked.id] or nil
		mineBest = rc.best(picked.id)
		if rec and tonumber(rec.userId) == myId() then
			mineBest = nil
		end
	end
	local recW = if rec or mineBest then (if P then 118 else 168) else 0
	local fblk = textBlock(foot, m.pad + 2, W - actW - m.pad * 3 - recW, 0, 3)
	if rec or mineBest then
		local insetB = math.floor((m.footer - m.btnH) / 2) + 2
		local rb = frame(foot, {
			Name = "Record", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -(insetB + actW + (if P then 10 else 18)), 0.5, 0),
			AutomaticSize = Enum.AutomaticSize.XY, Size = UDim2.new(), ZIndex = 3,
		})
		list(rb, "y", if P then 0 else 2, Enum.HorizontalAlignment.Right, Enum.VerticalAlignment.Top)
		local function row(order: number, word: string, ms: number, col: Color3, timeCol: Color3)
			local l = frame(rb, { Name = word, AutomaticSize = X, Size = UDim2.fromOffset(0, m.sub + 8), LayoutOrder = order, ZIndex = 3 })
			list(l, "x", if P then 5 else 7, Enum.HorizontalAlignment.Right, MID)
			RaceKit.caps(l, word, m.tag, col, { AutomaticSize = X, Size = UDim2.fromScale(0, 1), LayoutOrder = 1, ZIndex = 3 })
			timeLabel(l, RaceUIConfig.boardTime(ms), m.sub + 4, timeCol, { Name = "Time", AutomaticSize = X, Size = UDim2.fromScale(0, 1), LayoutOrder = 2, ZIndex = 3 })
		end
		if rec then
			row(1, "RECORD", rec.ms, RC.blue, if tonumber(rec.userId) == myId() then RC.record else RC.text)
		end
		if mineBest then
			row(2, "YOU", mineBest, RC.best, RC.best)
		end
	end
	if picked then
		RaceKit.caps(fblk, if self.changing then "NEW MAP" else "MAP", m.tag, RC.blue, { Size = UDim2.new(1, 0, 0, m.tag + 4), LayoutOrder = 1, ZIndex = 3 })
		RaceKit.title(fblk, string.upper(picked.name), m.name + 2, RC.text, {
			Size = UDim2.new(1, 0, 0, m.name + 6), LayoutOrder = 2, ZIndex = 3, TextTruncate = Enum.TextTruncate.AtEnd,
		})
	else
		RaceKit.caps(fblk, "TAP A MAP", m.caps, RC.sub, { Size = UDim2.new(1, 0, 0, m.caps + 6), LayoutOrder = 1, ZIndex = 3 })
	end
	local changing = self.changing == true and inLobby and isHost
	local same = changing and picked ~= nil and lobby.track == picked.id
	local act = RaceKit.chromeButton(foot, {
		name = "Create", kind = if picked and not same then "primary" else "secondary", disabled = picked == nil or same,
		text = if changing then "CHANGE" else "CREATE",
		size = UDim2.fromOffset(actW, m.btnH), anchor = Vector2.new(1, 0.5), pos = UDim2.new(1, -math.floor((m.footer - m.btnH) / 2) - 2, 0.5, 0),
		register = self.ui.register, sfx = "confirm", zIndex = 4,
		onPress = function()
			if self.picked then
				if changing then
					self.changeFrom = lobby.track
				else
					self.creating = true
				end
				rc.create(self.picked)
			end
		end,
	})
	self.createBtn = act
	if picked then
		self.defaultBtn = act
	end
	self.defaultBtn = self.defaultBtn or cards[1]
end

---------------------------------------------------------------------------------------------
-- invite: INVITE players into my lobby
---------------------------------------------------------------------------------------------
-- The lobby's track as a slim summary: its screenshot, the name, RACERS n/max.
local function lobbySummary(parent: Instance, rc: any, lobby: any, w: number, h: number, m: any): Frame
	local tr = rc.track(lobby.track)
	local s = RaceKit.trackShot(parent, tr or lobby.track, { Name = "Summary", Size = UDim2.fromOffset(w, h), radius = m.radiusBig, transparency = TS.banner, scrim = "left" })
	local blk = textBlock(s, m.pad + 2, w * 0.6, 0, 5)
	RaceKit.caps(blk, "CUSTOM RACE", m.tag, RC.blue, { Size = UDim2.new(1, 0, 0, m.tag + 4), LayoutOrder = 1, ZIndex = 5 }, true)
	RaceKit.title(blk, string.upper(tr and tr.name or tostring(lobby.track or "")), m.name + (if m.P then 1 else 4), RC.text, {
		Size = UDim2.new(1, 0, 0, m.name + (if m.P then 5 else 8)), LayoutOrder = 2, ZIndex = 5, TextTruncate = Enum.TextTruncate.AtEnd,
	}, true)
	local members = if type(lobby.members) == "table" then #lobby.members else 1
	local right = frame(s, { Name = "Count", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -(m.pad + 2), 0.5, 0), AutomaticSize = X, Size = UDim2.fromOffset(0, m.name + 8), ZIndex = 5 })
	list(right, "x", 8, Enum.HorizontalAlignment.Right, MID)
	RaceKit.caps(right, "RACERS", m.tag, RC.sub, { AutomaticSize = X, Size = UDim2.fromScale(0, 1), LayoutOrder = 1, ZIndex = 5 }, true)
	RaceKit.title(right, string.format("%d/%d", members, tonumber(lobby.max) or 8), m.name + 2, RC.text, {
		AutomaticSize = X, Size = UDim2.fromScale(0, 1), LayoutOrder = 2, ZIndex = 5,
	}, true)
	return s
end

function RacesPanel:inviteView(body: Instance, m: any, lobby: any)
	local rc, ui = self.rc, self.ui
	local P = self.P
	local W = RaceUIConfig.Size.panelW.invite[if P then "phone" else "pc"] - self.shell.pd * 2
	local sumH = if P then 44 else 64
	local gap = if P then 6 else 10
	local listH = if P then 150 else 232
	local H = sumH + gap + listH + gap + m.footer
	self:fit(W, H)
	local me = Players.LocalPlayer and Players.LocalPlayer.UserId or 0
	local members = if type(lobby.members) == "table" then lobby.members else {}
	local invited: { [number]: boolean } = {}
	for _, u in (if type(lobby.invited) == "table" then lobby.invited else {}) do
		invited[tonumber(u) or 0] = true
	end
	self.sentInvites = self.sentInvites or {}
	if self.sentFor ~= lobby.id then
		self.sentFor, self.sentInvites = lobby.id, {}
	end
	for u in self.sentInvites do
		invited[u] = true
	end
	local inLobby: { [number]: boolean } = {}
	for _, u in members do
		inLobby[tonumber(u) or 0] = true
	end
	lobbySummary(body, rc, lobby, W, sumH, m)
	-- everyone else in the server, friends first, then who can be invited (not racing, invites on) before who can't
	local others = {}
	local invitable = 0
	local function busyOf(p: any): boolean
		return p:GetAttribute("RaceState") ~= nil
	end
	local function offOf(p: any): boolean
		-- the RACE INVITES setting off (the server: Player attribute RaceInvites = false; a number = invites waiting)
		return p:GetAttribute("RaceInvites") == false
	end
	for _, p in rc.players() do
		if p.UserId ~= me and not inLobby[p.UserId] then
			table.insert(others, p)
			if not busyOf(p) and not offOf(p) then
				invitable += 1
			end
		end
	end
	table.sort(others, function(a, b)
		local fa, fb = rc.isFriend(a.UserId) == true, rc.isFriend(b.UserId) == true
		if fa ~= fb then
			return fa
		end
		local ca, cb = not busyOf(a) and not offOf(a), not busyOf(b) and not offOf(b)
		if ca ~= cb then
			return ca
		end
		return string.lower(a.DisplayName) < string.lower(b.DisplayName)
	end)
	local ly = sumH + gap
	local scroll = new("ScrollingFrame", {
		Name = "Players", BackgroundTransparency = 0.2, BackgroundColor3 = RC.well, BorderSizePixel = 0, Selectable = false,
		Position = UDim2.fromOffset(0, ly), Size = UDim2.fromOffset(W, listH), CanvasSize = UDim2.fromOffset(0, 0),
		ScrollBarThickness = 3, ScrollBarImageColor3 = RC.line, ScrollingDirection = Enum.ScrollingDirection.Y,
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
	}, body)
	corner(scroll, m.radiusBig)
	RaceKit.stroke(scroll, Color3.fromRGB(6, 7, 9), 1.5)
	UIKit.pad(scroll, 6, 6, 6, 6)
	list(scroll, "y", if P then 4 else 6, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Top)
	if #others == 0 then
		RaceKit.caps(body, "NO PLAYERS", m.caps + 1, RC.faint, {
			Name = "Empty", Size = UDim2.fromOffset(W, listH), Position = UDim2.fromOffset(0, ly), TextXAlignment = CENTER, ZIndex = 2,
		})
	end
	local rowH = m.listRow
	local firstInvite = nil
	for i, p in others do
		local r = frame(scroll, {
			Name = "P_" .. p.UserId, BackgroundTransparency = 0, BackgroundColor3 = Color3.new(1, 1, 1), Size = UDim2.new(1, -6, 0, rowH), LayoutOrder = i,
		})
		corner(r, m.radius)
		RaceKit.tone(r, RC.card)
		RaceKit.stroke(r, RaceUIConfig.shade(RC.card, 0.55), 1.2)
		local friend = rc.isFriend(p.UserId) == true
		local avS = math.min(rowH - 12, if P then 40 else 44)
		RaceKit.avatar(r, p.UserId, avS, if friend then RC.green else nil, UDim2.fromOffset(8 + avS / 2, rowH / 2))
		local nameX = avS + 18
		local busy = busyOf(p)
		local off = offOf(p)
		local wasInvited = invited[p.UserId] == true
		local bw = if P then 84 else 110
		local blk = textBlock(r, nameX, W - 12 - nameX - bw - 22, 0, 2)
		local nt = RaceKit.text(blk, p.DisplayName, m.rowText, RC.text, {
			Name = "Name", Size = UDim2.new(1, 0, 0, m.rowText + 4), LayoutOrder = 1, TextTruncate = Enum.TextTruncate.AtEnd,
		})
		nt.FontFace = RaceKit.F.body
		if friend then
			RaceKit.caps(blk, "FRIEND", if P then 8 else 9, RC.green, { Name = "Friend", Size = UDim2.new(1, 0, 0, (if P then 8 else 9) + 4), LayoutOrder = 2 })
		end
		local uid = p.UserId
		if busy then
			RaceKit.pill(r, "RACING", RC.faint, m.tag, { Name = "State", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -10, 0.5, 0) })
		elseif off then
			-- invites turned off in their settings: no INVITE (the server would drop it anyway)
			RaceKit.pill(r, "INVITES OFF", RC.faint, m.tag, { Name = "State", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -10, 0.5, 0) })
		elseif wasInvited then
			RaceKit.pill(r, "INVITED", RC.cyan, m.tag, { Name = "State", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -10, 0.5, 0) })
		else
			local b = RaceKit.chromeButton(r, {
				name = "Invite", kind = "secondary", text = "INVITE", size = UDim2.fromOffset(bw, math.max(m.smallBtn, rowH - 12)), anchor = Vector2.new(1, 0.5),
				pos = UDim2.new(1, -6, 0.5, 0), register = ui.register,
				onPress = function()
					rc.invite(uid)
					self.sentInvites[uid] = true
					self:queue()
				end,
			})
			firstInvite = firstInvite or b
		end
	end
	-- footer: INVITE ALL, DONE -> the lobby
	local fy = ly + listH + gap
	local foot = RaceKit.glass(body, { Name = "Footer", Size = UDim2.fromOffset(W, m.footer), Position = UDim2.fromOffset(0, fy) }, m.radiusBig, RC.glass, 0.12)
	local inset = math.floor((m.footer - m.btnH) / 2) + 2
	local full = #members >= (tonumber(lobby.max) or 8)
	RaceKit.chromeButton(foot, {
		name = "InviteAll", kind = "secondary", text = "INVITE ALL", disabled = invitable == 0 or full,
		size = UDim2.fromOffset(if P then 132 else 180, m.btnH), anchor = Vector2.new(0, 0.5), pos = UDim2.new(0, inset, 0.5, 0),
		register = ui.register, zIndex = 4,
		onPress = function()
			rc.inviteAll()
		end,
	})
	local done = RaceKit.chromeButton(foot, {
		name = "Done", kind = "primary", text = "DONE", size = UDim2.fromOffset(if P then 120 else 170, m.btnH), anchor = Vector2.new(1, 0.5),
		pos = UDim2.new(1, -inset, 0.5, 0), register = ui.register, sfx = "confirm", zIndex = 4,
		onPress = function()
			self:show("lobby")
		end,
	})
	self.defaultBtn = firstInvite or done
end

---------------------------------------------------------------------------------------------
-- lobby: the custom race's lobby
---------------------------------------------------------------------------------------------
function RacesPanel:lobbyView(body: Instance, m: any, lobby: any)
	local rc, ui = self.rc, self.ui
	local P = self.P
	local W = RaceUIConfig.Size.panelW.lobby[if P then "phone" else "pc"] - self.shell.pd * 2
	local heroH = if P then 84 else 150
	local gap = if P then 6 else 12
	local hdrH = m.caps + (if P then 8 else 10)
	local maxN = math.max(1, tonumber(lobby.max) or 8)
	local perRow = math.min(8, maxN)
	local cellGap = if P then 6 else 10
	local cellW = math.floor((W - (perRow - 1) * cellGap) / perRow)
	local nameH = if P then 11 else 15
	local av = math.min(m.avatar, cellW - 8)
	local cellH = av + nameH + 4
	local rowsN = math.ceil(maxN / perRow)
	local membersH = rowsN * cellH + (rowsN - 1) * 4
	local H = heroH + gap + hdrH + (if P then 6 else 10) + membersH + gap + 2 + m.footer
	self:fit(W, H)
	local me = Players.LocalPlayer and Players.LocalPlayer.UserId or 0
	local isHost = tonumber(lobby.host) == me
	local members = if type(lobby.members) == "table" then lobby.members else {}
	-- the track over its screenshot
	local tr = rc.track(lobby.track)
	local hero = RaceKit.trackShot(body, tr or lobby.track, { Name = "Track", Size = UDim2.fromOffset(W, heroH), radius = m.radiusBig, transparency = 0.24, scrim = "left" })
	local blk = textBlock(hero, m.pad + 4, W * 0.7, if P then 1 else 3, 5, 1)
	blk.Position = UDim2.new(0, m.pad + 4, 1, -(if P then 8 else 16))
	RaceKit.caps(blk, "CUSTOM RACE", m.caps, RC.blue, { Name = "Head", Size = UDim2.new(1, 0, 0, m.caps + 5), LayoutOrder = 1, ZIndex = 5 }, true)
	RaceKit.title(blk, string.upper(tr and tr.name or tostring(lobby.track or "")), m.big + (if P then 0 else 4), RC.text, {
		Name = "Name", Size = UDim2.new(1, 0, 0, m.big + (if P then 6 else 10)), LayoutOrder = 2, ZIndex = 5, TextTruncate = Enum.TextTruncate.AtEnd,
	}, true)
	if tr then
		local line = RaceKit.detailLine(blk, tr, m.sub + 1, RC.sub, { LayoutOrder = 3 }, true)
		RaceKit.z(line, 5)
	end
	-- RACERS n/max, a hairline, the headshots (HOST on the host's), the empty places as faint rings
	local hy = heroH + gap
	local hdr = frame(body, { Name = "Racers", Size = UDim2.fromOffset(W, hdrH), Position = UDim2.fromOffset(0, hy) })
	RaceKit.caps(hdr, "RACERS", m.caps, RC.sub, { Size = UDim2.fromScale(0.5, 1), Position = UDim2.fromOffset(2, 0) })
	RaceKit.title(hdr, string.format("%d/%d", #members, maxN), m.caps + 4, RC.text, {
		Name = "Count", AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0), Size = UDim2.fromScale(0.5, 1), TextXAlignment = RIGHT,
	})
	frame(body, { Name = "Rule", BackgroundTransparency = 0, BackgroundColor3 = RC.line, Size = UDim2.fromOffset(W, 1), Position = UDim2.fromOffset(0, hy + hdrH + 1) })
	local my = hy + hdrH + (if P then 6 else 10)
	local x0 = math.floor((W - (perRow * cellW + (perRow - 1) * cellGap)) / 2)
	for i = 1, maxN do
		local c0, r0 = (i - 1) % perRow, (i - 1) // perRow
		local cell = frame(body, { Name = "Member" .. i, Size = UDim2.fromOffset(cellW, cellH), Position = UDim2.fromOffset(x0 + c0 * (cellW + cellGap), my + r0 * (cellH + 4)) })
		local u = members[i]
		if u then
			local uid = tonumber(u) or 0
			local host = uid == tonumber(lobby.host)
			RaceKit.avatar(cell, uid, av, if host then RC.gold elseif uid == me then RC.cyan else nil, UDim2.new(0.5, 0, 0, av / 2))
			if host then
				RaceKit.pill(cell, "HOST", RC.gold, if P then 7 else 9, { Name = "Host", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0, av - (if P then 6 else 8)), ZIndex = 4 })
			end
			local p = rc.playerById(uid)
			local t = RaceKit.text(cell, if p then p.DisplayName else "", if P then 9 else 11, if uid == me then RC.text else RC.sub, {
				Size = UDim2.new(1, 0, 0, nameH), Position = UDim2.new(0, 0, 0, av + 4), TextXAlignment = CENTER, TextTruncate = Enum.TextTruncate.AtEnd,
			})
			t.FontFace = RaceKit.F.body
		else
			local ring = frame(cell, {
				Name = "Open", BackgroundTransparency = 0.6, BackgroundColor3 = RC.well, Size = UDim2.fromOffset(av, av),
				AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0),
			})
			corner(ring, "full")
			RaceKit.stroke(ring, RaceUIConfig.shade(RC.line, 0.8), 1.5)
		end
	end
	-- footer: INVITE, MAP (host) ... LEAVE, START (host)
	local fy = my + membersH + gap + 2
	local foot = RaceKit.glass(body, { Name = "Footer", Size = UDim2.fromOffset(W, m.footer), Position = UDim2.fromOffset(0, fy) }, m.radiusBig, RC.glass, 0.12)
	local inset = math.floor((m.footer - m.btnH) / 2) + 2
	local bgap = if P then 6 else 10
	local inviteW, mapW = if P then 96 else 130, if P then 76 else 104
	local leaveW, startW = if P then 92 else 124, if P then 116 else 160
	local full = #members >= maxN
	local inv = RaceKit.chromeButton(foot, {
		name = "InvitePlayers", kind = "secondary", text = "INVITE", disabled = full, size = UDim2.fromOffset(inviteW, m.btnH),
		anchor = Vector2.new(0, 0.5), pos = UDim2.new(0, inset, 0.5, 0), register = ui.register, zIndex = 4,
		onPress = function()
			self:show("invite")
		end,
	})
	if isHost then
		RaceKit.chromeButton(foot, {
			name = "Map", kind = "secondary", text = "MAP", size = UDim2.fromOffset(mapW, m.btnH), anchor = Vector2.new(0, 0.5),
			pos = UDim2.new(0, inset + inviteW + bgap, 0.5, 0), register = ui.register, zIndex = 4,
			onPress = function()
				self.changing, self.picked = true, lobby.track
				self:show("pick")
			end,
		})
	end
	local leaveX = if isHost then -(inset + startW + bgap) else -inset
	RaceKit.chromeButton(foot, {
		name = "Leave", kind = "danger", text = "LEAVE", size = UDim2.fromOffset(leaveW, m.btnH), anchor = Vector2.new(1, 0.5),
		pos = UDim2.new(1, leaveX, 0.5, 0), register = ui.register, sfx = "back", zIndex = 4,
		onPress = function()
			rc.leave()
		end,
	})
	if isHost then
		self.defaultBtn = RaceKit.chromeButton(foot, {
			name = "Start", kind = "primary", text = "START", size = UDim2.fromOffset(startW, m.btnH), anchor = Vector2.new(1, 0.5),
			pos = UDim2.new(1, -inset, 0.5, 0), register = ui.register, sfx = "confirm", zIndex = 4,
			onPress = function()
				rc.start()
			end,
		})
	else
		self.defaultBtn = inv
		-- (a racer who isn't the host: the race starts when the host presses START)
		local gx0, gx1 = inset + inviteW + bgap, W - inset - leaveW - bgap
		if gx1 - gx0 > 60 then
			RaceKit.caps(foot, "WAITING FOR HOST", m.caps, RC.faint, {
				Name = "Waiting", Size = UDim2.new(0, gx1 - gx0, 1, 0), Position = UDim2.fromOffset(gx0, 0), TextXAlignment = CENTER, ZIndex = 4,
			})
		end
	end
end

---------------------------------------------------------------------------------------------
-- boards: LEADERBOARDS (every map's record and my best)
---------------------------------------------------------------------------------------------
-- The record on a card: the holder's headshot and the time, with the holder's name under the time (showName: PC / tablets;
-- the headshot spans both lines); no record = a faint dashed time. The same height either way, so the names on a row of
-- cards line up.
local function recordLine(parent: Instance, rec: any, w: number, size: number, z: number, showName: boolean): Frame
	local lineH = size + 6
	local nameS = size - 3
	local h = if showName then lineH + nameS + 1 else lineH
	local row = frame(parent, { Name = "Record", Size = UDim2.fromOffset(w, h), ZIndex = z })
	if not rec then
		timeLabel(row, RaceUIConfig.boardTime(nil), size, RC.faint, { Name = "Time", Size = UDim2.new(1, 0, 0, lineH), ZIndex = z }, true)
		return row
	end
	local mine = tonumber(rec.userId) == myId()
	local avS = if showName then h - 2 else lineH
	local av = RaceKit.avatar(row, tonumber(rec.userId) or 0, avS, if mine then RC.record else nil, UDim2.fromOffset(avS / 2, h / 2))
	RaceKit.z(av, z)
	local tx = avS + (if showName then 6 else 4)
	timeLabel(row, RaceUIConfig.boardTime(rec.ms), size, if mine then RC.record else RC.text, {
		Name = "Time", Position = UDim2.fromOffset(tx, 0), Size = UDim2.new(1, -tx, 0, lineH), ZIndex = z,
	}, true)
	if showName then
		local nm = RaceKit.text(row, if mine then "YOU" else tostring(rec.name or ""), nameS, if mine then RC.record else RC.sub, {
			Name = "Holder", Position = UDim2.fromOffset(tx, lineH - 3), Size = UDim2.new(1, -tx, 0, nameS + 4), ZIndex = z,
			TextTruncate = Enum.TextTruncate.AtEnd,
		}, true)
		nm.FontFace = RaceKit.F.body
	end
	return row
end

function RacesPanel:boardsView(body: Instance, m: any)
	local rc = self.rc
	local P = self.P
	local W = RaceUIConfig.Size.panelW.boards[if P then "phone" else "pc"] - self.shell.pd * 2
	local gap = m.gap
	local cols = 5
	local tracks = rc.tracks()
	local count = if #tracks > 0 then #tracks else 15
	local rows = math.max(1, math.ceil(count / cols))
	local cw = math.floor((W - (cols - 1) * gap) / cols)
	local ch = math.floor(cw * (if P then 0.66 else 0.8))
	local H = rows * ch + (rows - 1) * gap
	self:fit(W, H)
	local x0 = math.floor((W - (cols * cw + (cols - 1) * gap)) / 2)
	local sum = rc.boards()
	local recs = if sum and type(sum.tracks) == "table" then sum.tracks else {}
	local me = myId()
	local first, back = nil, nil
	if #tracks == 0 then
		-- not read yet: quiet empty cards where the maps will be
		for i = 1, count do
			local c0, r0 = (i - 1) % cols, (i - 1) // cols
			local e = frame(body, {
				Name = "Empty" .. i, BackgroundTransparency = 0.55, BackgroundColor3 = RC.card, Size = UDim2.fromOffset(cw, ch),
				Position = UDim2.fromOffset(x0 + c0 * (cw + gap), r0 * (ch + gap)),
			})
			corner(e, m.radius)
			RaceKit.stroke(e, RaceUIConfig.shade(RC.card, 0.55), 1)
		end
	end
	local inset = m.inset
	local textW = cw - inset * 2 - 2
	local recS = if P then 11 else 14
	for i, tr in tracks do
		local c0, r0 = (i - 1) % cols, (i - 1) // cols
		local id = tr.id
		local btn, shot = tile(self, body, {
			name = "Board_" .. id, size = UDim2.fromOffset(cw, ch), pos = UDim2.fromOffset(x0 + c0 * (cw + gap), r0 * (ch + gap)), track = tr,
			radius = m.radius, scrim = "bottom",
			onPress = function()
				self.boardTrack = id
				self:show("board")
			end,
		})
		first = first or btn
		if id == self.boardTrack then
			back = btn
		end
		-- my best (top left): YOU and my time; gold when the record is mine
		local rec = recs[id]
		local mine = rc.best(id)
		if mine then
			local holder = rec ~= nil and tonumber(rec.userId) == me
			RaceKit.pill(shot, "YOU " .. RaceUIConfig.boardTime(mine), if holder then RC.record else RC.best, m.tag + (if P then 1 else 0), {
				Name = "Best", Position = UDim2.fromOffset(inset, inset), ZIndex = 5,
			})
		end
		-- bottom: the name, the record
		local blk = textBlock(shot, inset + 1, textW, if P then 0 else 1, 5, 1)
		blk.Position = UDim2.new(0, inset + 1, 1, -(inset - 2))
		RaceKit.title(blk, string.upper(tr.name), m.name, RC.text, {
			Name = "Name", Size = UDim2.new(1, 0, 0, m.name + 4), LayoutOrder = 1, ZIndex = 5, TextTruncate = Enum.TextTruncate.AtEnd,
		}, true)
		-- (phones: the holder's headshot only; a name at that size would be unreadable, the map's board has it)
		local line = recordLine(blk, rec, textW, recS, 5, not P)
		line.LayoutOrder = 2
	end
	-- coming back from a map's board: the selection stays on that map
	self.defaultBtn = back or first or self.shell.back
end

---------------------------------------------------------------------------------------------
-- board: one map's fastest times
---------------------------------------------------------------------------------------------
-- One place on a map's board: the place (gold / silver / bronze / white), the headshot, the name, the time; mine lit. row =
-- nil: an open place (a faint ring; `note` in faint caps where the name goes).
function RacesPanel:boardRow(parent: Instance, x: number, y: number, w: number, h: number, m: any, place: number?, row: any, mine: boolean, note: string?): Frame
	local P = self.P
	local r = frame(parent, {
		Name = "Row" .. tostring(place or "Me"), BackgroundTransparency = 0, BackgroundColor3 = Color3.new(1, 1, 1),
		Size = UDim2.fromOffset(w, h), Position = UDim2.fromOffset(x, y),
	})
	corner(r, m.radius)
	RaceKit.tone(r, if mine then RC.cardHi else RC.card)
	RaceKit.stroke(r, if mine then RC.cyan else RaceUIConfig.shade(RC.card, 0.55), if mine then 1.5 else 1)
	local posW = if P then 38 else 52
	local textS = if P then 12 else 15
	local empty = row == nil
	local placeCol = if empty and not mine then RC.faint elseif place then RaceUIConfig.posColor(place) else RC.faint
	RaceKit.title(r, if place then RaceUIConfig.ordinal(place) else "-", textS + 1, placeCol, {
		Name = "Place", Size = UDim2.fromOffset(posW, h), Position = UDim2.fromOffset(3, 0), TextXAlignment = CENTER,
	})
	local avS = h - (if P then 8 else 10)
	local ax = 3 + posW + 4
	local timeW = if P then 70 else 96
	local nameX = ax + avS + (if P then 8 else 10)
	local nameW = w - nameX - timeW - (if P then 10 else 14)
	if empty and not mine then
		local ring = frame(r, {
			Name = "Open", BackgroundTransparency = 0.6, BackgroundColor3 = RC.well, Size = UDim2.fromOffset(avS, avS),
			AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(ax + avS / 2, h / 2),
		})
		corner(ring, "full")
		RaceKit.stroke(ring, RaceUIConfig.shade(RC.line, 0.8), 1.5)
		if note then
			RaceKit.caps(r, note, m.caps, RC.faint, { Name = "Note", Size = UDim2.fromOffset(nameW + timeW, h), Position = UDim2.fromOffset(nameX, 0) })
		end
		return r
	end
	local uid = if row then tonumber(row.userId) or 0 else myId()
	RaceKit.avatar(r, uid, avS, if place == 1 and row then RC.gold elseif mine then RC.cyan else nil, UDim2.fromOffset(ax + avS / 2, h / 2))
	local name = if row then tostring(row.name or "") else (if Players.LocalPlayer then Players.LocalPlayer.DisplayName else "")
	local nm = RaceKit.text(r, name, textS, if mine then RC.text else RC.sub, {
		Name = "Name", Size = UDim2.fromOffset(nameW, h), Position = UDim2.fromOffset(nameX, 0), TextTruncate = Enum.TextTruncate.AtEnd,
	})
	nm.FontFace = RaceKit.F.body
	local ms = if row then row.ms else nil
	timeLabel(r, RaceUIConfig.boardTime(ms), textS, if ms then RC.text else RC.faint, {
		Name = "Time", Size = UDim2.fromOffset(timeW, h), Position = UDim2.new(1, -(timeW + (if P then 8 else 12)), 0, 0), TextXAlignment = RIGHT,
	})
	return r
end

function RacesPanel:boardView(body: Instance, m: any, id: string)
	local rc = self.rc
	local P = self.P
	local W = RaceUIConfig.Size.panelW.board[if P then "phone" else "pc"] - self.shell.pd * 2
	local heroH = if P then 60 else 100
	local gap = if P then 6 else 12
	local rowH = if P then 30 else 40
	local rowGap = if P then 4 else 6
	local colGap = if P then 8 else 12
	local perCol = 5
	local listH = perCol * rowH + (perCol - 1) * rowGap
	local data, fresh = rc.board(id)
	local rows = if data and type(data.rows) == "table" then data.rows else {}
	local me = myId()
	local inTop = false
	for _, row in rows do
		if tonumber(row.userId) == me then
			inTop = true
		end
	end
	local meRank = if data and type(data.me) == "table" then tonumber(data.me.rank) else nil
	local meMs = rc.best(id) or (data and type(data.me) == "table" and tonumber(data.me.ms)) or nil
	local showMe = not inTop
	local meH = rowH + (if P then 2 else 4)
	local H = heroH + gap + listH + (if showMe then gap + meH else 0)
	self:fit(W, H)
	-- the map over its screenshot
	local tr = rc.track(id)
	local hero = RaceKit.trackShot(body, tr or id, { Name = "Track", Size = UDim2.fromOffset(W, heroH), radius = m.radiusBig, transparency = 0.24, scrim = "left" })
	local blk = textBlock(hero, m.pad + 4, W * 0.7, if P then 0 else 3, 5, 0.5)
	RaceKit.title(blk, string.upper(tr and tr.name or id), m.big + (if P then 0 else 4), RC.text, {
		Name = "Name", Size = UDim2.new(1, 0, 0, m.big + (if P then 6 else 10)), LayoutOrder = 1, ZIndex = 5, TextTruncate = Enum.TextTruncate.AtEnd,
	}, true)
	if tr then
		local line = RaceKit.detailLine(blk, tr, m.sub + 1, RC.sub, { LayoutOrder = 2 }, true)
		RaceKit.z(line, 5)
	end
	-- the ten fastest: 1-5 down the left, 6-10 down the right
	local colW = math.floor((W - colGap) / 2)
	local ly = heroH + gap
	for slot = 1, RaceUIConfig.Board.Rows do
		local col, ri = (slot - 1) // perCol, (slot - 1) % perCol
		local row = rows[slot]
		-- no times: NO TIMES YET once the server has read the list (LOADING until then: a map whose list isn't read yet may
		-- well have times)
		local note = if slot == 1 and #rows == 0 then (if data == nil or not fresh then "LOADING" else "NO TIMES YET") else nil
		self:boardRow(body, col * (colW + colGap), ly + ri * (rowH + rowGap), colW, rowH, m, slot, row, row ~= nil and tonumber(row.userId) == me, note)
	end
	-- my best and place when I'm not in the ten (place "-" when I'm further down than the server keeps, or have no time yet)
	if showMe then
		local my = ly + listH + gap
		local mrow = self:boardRow(body, 0, my, W, meH, m, meRank, if meMs then { userId = me, name = (if Players.LocalPlayer then Players.LocalPlayer.DisplayName else ""), ms = meMs } else nil, true, nil)
		mrow.Name = "Me"
	end
	self.defaultBtn = self.shell.back
end

return RacesPanel
