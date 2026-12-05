--!strict
-- RaceAlerts (ui agent, races local copy 2026-11-06): the race cards over the HUD, at the top centre in the slot of the
-- HUD's "being caught" bar (Hud.centreTop: under the top row on phones; racers and invitees are never in a chase):
--   * the scheduled heads-up, 30 s before a scheduled race (RaceController "soon"): over the track's screenshot, NEXT RACE
--     and the track's name, a big m:ss countdown and JOIN (RaceJoin true; fourth pass: the scheduled races are opt-in, user:
--     "dont make the race automatic ... make it not skip but Join"). Joined: the heading reads JOINED (green), the card's edge
--     turns green and the button is LEAVE. A refused JOIN shows its reason in the heading for a moment
--     (RaceController.joinNoText). The state follows RaceController.joined, checked with the countdown (10 Hz). Gone at
--     "soonGone" / "count". An X on its top left corner (2026-11-11, user: "add an x top left of the race popup ever 15
--     minutes, make sure it pops up every 15 minutes") closes this race's card only: a joined player stays joined, and the
--     next race's card comes as always (the server sends one 30 s before every slot, RaceSchedule.tick).
--   * invites (RaceController "invite"): over the invited track's screenshot, the host's headshot, INVITE + the host's name,
--     the track's name; JOIN (pearl) / X (two rounded bars); a slim bar along the bottom runs out with the 20 s.
--     Newest on top, at most MAX_INVITES.
-- Redesign 2026-11-06 (user: "dont use icons -> use actual low opacity screenshots as backdrop for each map ... make it look
-- cleaner and more presentible"): no kind / helmet icons, the screenshot instead, the menu's type and buttons.
-- Readouts and two small buttons, never near the touch controls (those sit in the bottom corners). Shown only in the
-- world HUD (not over the garage / menu). Driven by Controllers/RaceController (RaceAlerts.invite / inviteGone / soon /
-- soonGone / clearInvites).
local UIKit = require(script.Parent:WaitForChild("UIKit"))
local RaceKit = require(script.Parent:WaitForChild("RaceKit"))
local RaceUIConfig = require(UIKit.Shared:WaitForChild("Race"):WaitForChild("RaceUIConfig"))

local RC = RaceUIConfig.Color
local TS = RaceUIConfig.TrackShots
local frame, list, corner = UIKit.frame, UIKit.list, UIKit.corner
local X, Y = Enum.AutomaticSize.X, Enum.AutomaticSize.Y

local RaceAlerts = {}

-- An Admin Abuse film has this client's screen (CineDirector: LocalPlayer attribute AdminCine, ClientMode "AdminCine").
local function filmOn(): boolean
	local p = game:GetService("Players").LocalPlayer
	return p ~= nil and (p:GetAttribute("AdminCine") ~= nil or p:GetAttribute("ClientMode") == "AdminCine")
end
-- ... and a card that is up when one starts goes (hooked once, on the first card)
local filmHooked = false
local function hookFilm()
	if filmHooked then
		return
	end
	filmHooked = true
	local p = game:GetService("Players").LocalPlayer
	if p then
		p:GetAttributeChangedSignal("AdminCine"):Connect(function()
			if p:GetAttribute("AdminCine") ~= nil then
				pcall(function()
					RaceAlerts.soonGone()
				end)
			end
		end)
	end
end

local MAX_INVITES = 3 -- (phones 2: three cards reach half way down the screen)
local stack: Frame? = nil
local soonCard: any = nil -- { holder, timer, at }
local soonClosed: number? = nil -- the slot (its start time) whose heads-up the player closed with the X: not shown again
local inviteCards: { [string]: any } = {} -- [lobby id] = { holder, bar, at, total }
local order = 0
local ticking = false

local function metrics(): any
	local P = RaceKit.phone()
	local btn = RaceKit.t(if P then 34 else 40) -- (touch: never under UIController's 44 px floor)
	return {
		P = P, w = if P then RaceUIConfig.Size.alertW.phone else RaceUIConfig.Size.alertW.pc,
		h = math.max(if P then 58 else 78, btn + 16), pad = if P then 9 else 13, caps = if P then 8 else 10,
		name = if P then 15 else 20, timer = if P then 19 else 26, btn = btn, actW = if P then 86 else 92, joinW = if P then 88 else 88,
		radius = if P then 11 else 13,
	}
end

-- Top of the stack (UI units): the HUD's caught-bar slot, else the HUD's top margin.
local function topY(): number
	local hud = RaceKit.hud()
	local y = hud and tonumber(hud.centreTop)
	if y then
		return y
	end
	return if RaceKit.phone() then 64 else 14
end

local function ensureStack(): Frame
	if stack and stack.Parent then
		return stack
	end
	local root = RaceKit.layer("RoadsterRace", 51)
	local s = frame(root, {
		Name = "Alerts", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, topY()),
		AutomaticSize = Enum.AutomaticSize.XY, Size = UDim2.fromOffset(0, 0), ZIndex = 5,
	})
	list(s, "y", 10, Enum.HorizontalAlignment.Center, Enum.VerticalAlignment.Top)
	stack = s
	return s
end

local function visibleNow(): boolean
	local ui = RaceKit.ui()
	if ui and ui.mode and ui.mode ~= "HUD" then
		return false
	end
	return true
end

local function pop(holder: Frame)
	local sc = Instance.new("UIScale")
	sc.Scale = 0.6
	sc.Parent = holder
	UIKit.tween(sc, 0.32, { Scale = 1 }, Enum.EasingStyle.Back)
end

local setSoonState: (boolean, string?) -> ()

local function tick()
	local rc = RaceKit.rc()
	local now = if rc then rc.now() else workspace:GetServerTimeNow()
	if stack then
		stack.Visible = visibleNow()
		local y = topY()
		if stack.Position.Y.Offset ~= y then
			stack.Position = UDim2.new(0.5, 0, 0, y)
		end
	end
	if soonCard then
		local left = soonCard.at - now
		soonCard.timer.Text = RaceUIConfig.clock(left)
		if left <= -1 then
			RaceAlerts.soonGone()
		else
			setSoonState(if rc then rc.joined(soonCard.at) else soonCard.joined == true, rc and rc.joinNoText())
		end
	end
	for id, c in inviteCards do
		local left = c.at - now
		local k = math.clamp(left / c.total, 0, 1)
		c.bar.Size = UDim2.new(k, 0, 1, 0)
		local col = if left < 5 then RC.police else RC.green
		if c.bar.BackgroundColor3 ~= col then
			c.bar.BackgroundColor3 = col
		end
		if left <= 0 then
			RaceAlerts.inviteGone(id)
		end
	end
end

local function startTicking()
	if ticking then
		return
	end
	ticking = true
	task.spawn(function()
		while soonCard or next(inviteCards) do
			pcall(tick)
			task.wait(0.1)
		end
		ticking = false
	end)
end

-- A card in the stack: a transparent holder (the stack's slot) with the track's screenshot on it, and a soft shadow under
-- it when `shadow` is set: the invites only. The NEXT RACE heads-up has none (user, 2026-11-06: "dont make the top next
-- race drop shadow ed").
local function cardOver(s: Frame, name: string, m: any, track: any, layoutOrder: number, shadow: boolean?): (Frame, Frame)
	local holder = frame(s, { Name = name, Size = UDim2.fromOffset(m.w, m.h), LayoutOrder = layoutOrder, ZIndex = 5 })
	if shadow then
		RaceKit.dropShadow(holder, m.radius, 4)
	end
	local shot = RaceKit.trackShot(holder, track, { radius = m.radius, transparency = TS.banner, scrim = "left", ZIndex = 6 })
	RaceKit.catchLight(shot, m.radius, 8)
	return holder, shot
end

-- Lines centred vertically at x (AutomaticSize Y).
local function textBlock(parent: Instance, x: number, w: number, gap: number): Frame
	local b = frame(parent, {
		Name = "Text", AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, x, 0.5, 0), Size = UDim2.fromOffset(w, 0), AutomaticSize = Y, ZIndex = 9,
	})
	list(b, "y", gap, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Top)
	return b
end

-- The heads-up's join state: the heading (NEXT RACE blue / JOINED green / a refused JOIN's reason, red), the card's edge
-- (green while joined) and the button (JOIN / LEAVE). Only what changed is written.
setSoonState = function(joined: boolean, reason: string?)
	local c = soonCard
	if not c then
		return
	end
	if c.joined == joined and c.reason == reason then
		return
	end
	c.joined, c.reason = joined, reason
	c.head.Text = if reason then reason elseif joined then "JOINED" else "NEXT RACE"
	c.head.TextColor3 = if reason then RC.police elseif joined then RC.green else RC.blue
	c.join.Visible = not joined
	c.leave.Visible = joined
	if c.edge then
		c.edge.Color = if joined then RC.green else c.edgeColor
	end
end

-- The scheduled heads-up. data = { at, track, joined? }
function RaceAlerts.soon(data: any)
	if type(data) ~= "table" or type(data.at) ~= "number" then
		return
	end
	-- (2026-11-14, user: "race popped up during animation no races should pop up": never over an Admin Abuse film)
	if filmOn() then
		return
	end
	hookFilm()
	RaceAlerts.soonGone()
	if soonClosed and math.abs(soonClosed - data.at) < 1 then
		return -- closed with the X (the server sends it again to a player who was busy for a moment)
	end
	soonClosed = nil
	local rc = RaceKit.rc()
	local tr = rc and rc.track(data.track)
	local m = metrics()
	local s = ensureStack()
	order += 1
	local holder, shot = cardOver(s, "Soon", m, tr or data.track, -1000 + order % 100)
	local timerW = if m.P then 56 else 74
	local right = m.pad + m.actW + 10 + timerW
	local blk = textBlock(shot, m.pad + 2, m.w - m.pad - 2 - right - 6, if m.P then 0 else 2)
	local head = RaceKit.caps(blk, "NEXT RACE", m.caps, RC.blue, {
		Name = "Head", Size = UDim2.new(1, 0, 0, m.caps + 4), LayoutOrder = 1, ZIndex = 9, TextTruncate = Enum.TextTruncate.AtEnd,
	}, true)
	RaceKit.title(blk, string.upper(tr and tr.name or tostring(data.track or "")), m.name, RC.text, {
		Name = "Track", Size = UDim2.new(1, 0, 0, m.name + 5), LayoutOrder = 2, ZIndex = 9, TextTruncate = Enum.TextTruncate.AtEnd,
	}, true)
	local timer = RaceKit.title(shot, RaceUIConfig.clock(data.at - (if rc then rc.now() else 0)), m.timer, RC.text, {
		Name = "Timer", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -(m.pad + m.actW + 10), 0.5, 0),
		Size = UDim2.fromOffset(timerW, m.timer + 6), TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 9,
	}, true)
	-- JOIN (pearl) / LEAVE (smoked) in one place; the tick shows the one that fits the state
	local join = RaceKit.chromeButton(shot, {
		name = "Join", kind = "primary", text = "JOIN", size = UDim2.fromOffset(m.actW, m.btn), anchor = Vector2.new(1, 0.5),
		pos = UDim2.new(1, -m.pad, 0.5, 0), zIndex = 10, sfx = "confirm",
		onPress = function()
			if rc then
				rc.join(true)
			end
			pcall(tick)
		end,
	})
	local leave = RaceKit.chromeButton(shot, {
		name = "Leave", kind = "secondary", text = "LEAVE", size = UDim2.fromOffset(m.actW, m.btn), anchor = Vector2.new(1, 0.5),
		pos = UDim2.new(1, -m.pad, 0.5, 0), zIndex = 10, sfx = "back",
		onPress = function()
			if rc then
				rc.join(false)
			end
			pcall(tick)
		end,
	})
	leave.Visible = false
	-- the X: a small disc on the card's top left corner (clear of the text), inside a touch-sized hit area
	local at = data.at
	local function close()
		soonClosed = at
		RaceAlerts.soonGone()
	end
	local xs = if m.P then 20 else 24
	local hitS = RaceKit.t(xs)
	local hit = Instance.new("TextButton")
	hit.Name = "Close"
	hit.Text = ""
	hit.AutoButtonColor = false
	hit.BackgroundTransparency = 1
	hit.BorderSizePixel = 0
	hit.Selectable = false
	hit.AnchorPoint = Vector2.new(0.5, 0.5)
	hit.Position = UDim2.fromOffset(xs * 0.2, xs * 0.2)
	hit.Size = UDim2.fromOffset(hitS, hitS)
	hit.ZIndex = 11
	hit.Parent = holder
	hit.Activated:Connect(close)
	local x = RaceKit.roundButton(hit, "X", xs, RC.cardHi, RC.text, nil, close, UDim2.fromScale(0.5, 0.5), Vector2.new(0.5, 0.5))
	RaceKit.z(x, 12)
	local edge = shot:FindFirstChild("Stroke") :: UIStroke?
	pop(holder)
	soonCard = {
		holder = holder, timer = timer, at = data.at, head = head, join = join, leave = leave, edge = edge,
		edgeColor = if edge then edge.Color else nil, joined = nil, reason = nil,
	}
	-- the first state: the controller's (my press, the server's RaceJoined), else the message's `joined`
	setSoonState(if rc then rc.joined(data.at) else data.joined == true, rc and rc.joinNoText())
	RaceKit.play("alert")
	startTicking()
end

function RaceAlerts.soonGone()
	if soonCard then
		soonCard.holder:Destroy()
		soonCard = nil
	end
end

-- An invite. data = { id, from, track, expires }
function RaceAlerts.invite(data: any)
	if filmOn() then
		return -- (never over an Admin Abuse film)
	end
	if type(data) ~= "table" or type(data.id) ~= "string" then
		return
	end
	RaceAlerts.inviteGone(data.id)
	local rc = RaceKit.rc()
	local now = if rc then rc.now() else workspace:GetServerTimeNow()
	local total = RaceUIConfig.Time.InviteFallback
	local at = tonumber(data.expires)
	if not at or at <= now + 0.5 or at > now + 120 then
		at = now + total
	else
		total = math.max(1, at - now)
	end
	-- at most MAX_INVITES: the oldest goes
	local count, oldestId, oldestAt = 0, nil, math.huge
	for id, c in inviteCards do
		count += 1
		if c.at < oldestAt then
			oldestId, oldestAt = id, c.at
		end
	end
	if count >= (if RaceKit.phone() then MAX_INVITES - 1 else MAX_INVITES) and oldestId then
		RaceAlerts.inviteGone(oldestId)
	end
	local tr = rc and rc.track(data.track)
	local kind = if tr then tr.kind else RaceUIConfig.kindOf(data.track)
	local m = metrics()
	local s = ensureStack()
	order += 1
	local holder, shot = cardOver(s, "Invite_" .. data.id, m, tr or data.track, -order, true)
	-- the host's headshot
	local avS = m.h - m.pad * 2 - 4
	local av = RaceKit.avatar(shot, tonumber(data.from) or 0, avS, RaceUIConfig.kindColor(kind), UDim2.fromOffset(m.pad + avS / 2, m.h / 2 - 1))
	RaceKit.z(av, 9)
	local x0 = m.pad * 2 + avS
	local right = m.pad + m.btn + 6 + m.joinW + 8
	local blk = textBlock(shot, x0, m.w - x0 - right, if m.P then 0 else 2)
	local from = frame(blk, { Name = "From", Size = UDim2.new(1, 0, 0, m.caps + 4), LayoutOrder = 1, ZIndex = 9 })
	list(from, "x", 5, nil, Enum.VerticalAlignment.Center)
	RaceKit.caps(from, "INVITE", m.caps, RC.blue, { AutomaticSize = X, Size = UDim2.fromScale(0, 1), LayoutOrder = 1, ZIndex = 9 }, true)
	local host = if rc then rc.playerById(tonumber(data.from) or 0) else nil
	if host then
		local t = RaceKit.text(from, host.DisplayName, m.caps + 2, RC.sub, {
			Name = "Host", AutomaticSize = X, Size = UDim2.fromScale(0, 1), LayoutOrder = 2, ZIndex = 9, TextTruncate = Enum.TextTruncate.AtEnd,
		}, true)
		t.FontFace = RaceKit.F.body
	end
	RaceKit.title(blk, string.upper(tr and tr.name or tostring(data.track or "")), m.name, RC.text, {
		Name = "Track", Size = UDim2.new(1, 0, 0, m.name + 5), LayoutOrder = 2, ZIndex = 9, TextTruncate = Enum.TextTruncate.AtEnd,
	}, true)
	local id = data.id
	local yes = RaceKit.chromeButton(shot, {
		name = "Accept", kind = "primary", text = "JOIN", size = UDim2.fromOffset(m.joinW, m.btn), anchor = Vector2.new(1, 0.5),
		pos = UDim2.new(1, -(m.pad + m.btn + 6), 0.5, -1), zIndex = 10, sfx = "confirm",
		onPress = function()
			if rc then
				rc.reply(id, true)
			end
			RaceAlerts.inviteGone(id)
		end,
	})
	local _ = yes
	local no = RaceKit.roundButton(shot, "Decline", m.btn, RC.cardHi, RC.text, nil, function()
		if rc then
			rc.reply(id, false)
		end
		RaceAlerts.inviteGone(id)
	end, UDim2.new(1, -m.pad, 0.5, -1), Vector2.new(1, 0.5))
	no:SetAttribute("Sfx", "back")
	RaceKit.z(no, 10)
	-- the time left: a slim bar along the bottom edge, inside the corners
	local track = frame(shot, {
		Name = "Time", BackgroundTransparency = 0.4, BackgroundColor3 = RC.ink, AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -3), Size = UDim2.new(1, -m.radius * 2, 0, 3), ZIndex = 9,
	})
	corner(track, "full")
	local bar = frame(track, { Name = "Fill", BackgroundTransparency = 0, BackgroundColor3 = RC.green, Size = UDim2.fromScale(1, 1), ZIndex = 10 })
	corner(bar, "full")
	pop(holder)
	inviteCards[id] = { holder = holder, bar = bar, at = at, total = total }
	RaceKit.play("alert")
	startTicking()
	pcall(tick)
end

function RaceAlerts.inviteGone(id: string)
	local c = inviteCards[id]
	if c then
		c.holder:Destroy()
		inviteCards[id] = nil
	end
end

function RaceAlerts.clearInvites()
	for id in inviteCards do
		RaceAlerts.inviteGone(id)
	end
end

function RaceAlerts.clear()
	RaceAlerts.soonGone()
	RaceAlerts.clearInvites()
end

-- The preview tool: the stack frame (rect checks).
function RaceAlerts.debugStack(): Frame?
	return stack
end

return RaceAlerts
