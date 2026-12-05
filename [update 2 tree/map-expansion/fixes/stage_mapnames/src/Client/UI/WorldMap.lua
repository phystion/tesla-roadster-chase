--!strict
-- WorldMap (heist, MAP): the full map, in the game's Midnight Chrome panel look (UI/QuestsPanel's: a title row with
-- the icon, the word and an X drawn from bars). The same ground and roads as the minimap (UI/MapLayers) with the
-- street and highway names written along them (UI/MapRoadNames, like Apple Maps), the district names, every
-- UI/MapMarkers marker whose kind UI/MinimapPOI.Marks has on (people, the active objective, your waypoint; the course
-- starts are off since 2026-11-21, user: "only mark important things like bank, interactive npcs, garage"), the places
-- of MinimapPOI.PLACES (Home, the tuning shop's garage, the walk-in garage, the bank), police / other players / your
-- parked car, and you (the navigation arrow).
-- 2026-11-06 round 3 (user, after a play test): "lets keep map more simple", "For places with a quest, make them
-- have a color, ones with out one make them grey" (UI/MinimapPOI.lit decides; grey ones are smaller and under the
-- coloured ones), "Some things like locations no need to have icons for them just text" (districts are names only;
-- Home and Garage are places like the rest, grey), "for streets and highways add text like apple maps", "make it
-- so clicking on a map icon you can do and directs you to that place" (a tap on a person, a place or a district name
-- puts your waypoint ON it: UI/MapPing then guides you there), "Scale top of map better for mobile view" (phones: a
-- slim title row, the X keeps a 44 px tap area), "for map opening it should automatically open cursor on
-- console/cconmtroller" (Roblox's gamepad virtual cursor, below).
-- Round 4 (user: "make it so for each location on map add click effects and ability to click on them to go to them"):
-- every place answers. Hovered (PC mouse, or the pad's cursor over it) it grows a little and brightens (a district
-- name gets a soft highlight behind it) with the hover tick; pressed it shrinks; released it pops (the pad's A: a
-- quick shrink and the pop) and your waypoint goes on it (UI/MapPing guides you there). The waypoint landing: the
-- pin drops in with a small bounce and a ring ripples out at the spot. Touch has no hover: the press, the pop, the
-- drop and the ripple. Your parked car (on foot) is a place too now: a tap puts the waypoint exactly on it.
-- Open: click / tap the minimap, M (keyboard: grep found nothing on M since MENU lost it on 2026-10-24) or D-pad right
-- (gamepad; free outside the POLICE picker / radio, which take it while open). Close: the X, a tap outside the panel
-- (never a tap on it), Esc, B or the same key / button; it also closes when a panel opens (PanelHost), a talk starts
-- (TalkActive) or the HUD goes (menu, garage). It doesn't open during a talk or the tutorial (TutorialActive).
-- Pan: drag (mouse / one finger) or the right stick. Zoom: the wheel, a pinch, LB / RB or the + / - buttons.
-- The arrow button brings the view back to you. A tap on the open map puts your waypoint there; a tap on a place,
-- person or name puts it on that place; a tap on the waypoint (or on the place it is on) removes it; a tap on a
-- pinned place's chip at the window's edge brings the view to it.
-- Gamepad: opened with a pad (the last input), the virtual cursor comes on over the map (PanelHost.cursorAt, so
-- PanelHost counts it as its own and doesn't move it to SHOP) and goes off when the map closes (unless it was on
-- before: the HUD's cursor). Left stick: the cursor; A: picks the place under it (each place gets a Selectable hit
-- area while the cursor is on: the cursor slows over it and a cyan ring shows) or puts the waypoint where it is
-- (UserInputService:GetMouseLocation follows the virtual cursor), the X / zoom / re-centre buttons click as usual;
-- A over the dim outside the panel closes, like a tap there. Right stick pans, LB / RB zoom, D-pad down / Select turn
-- the cursor off / on, B / D-pad right close. Without the cursor (Roblox declines it when no pad is connected) A puts
-- the waypoint at the cross in the middle, as before.
-- Its own two ScreenGuis: the dim (ScreenInsets None, edge to edge) at DisplayOrder 60 and the panel (safe area,
-- scaled like the HUD) at 61: above the HUD (50) and the panels (52 / 53), below PurchaseScreen (70).
-- API: WorldMap.open(), WorldMap.close(), WorldMap.toggle(), WorldMap.isOpen() -> boolean
-- Built on the first open and kept (hidden) for the next; rebuilt when the device class or the screen changes.
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local ContextActionService = game:GetService("ContextActionService")
local RunService = game:GetService("RunService")
local TextChatService = game:GetService("TextChatService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local GuiService = game:GetService("GuiService")
local GamepadService = game:GetService("GamepadService")
local TweenService = game:GetService("TweenService")
local TextService = game:GetService("TextService")

local UIKit = require(script.Parent:WaitForChild("UIKit"))
local MapIcons = require(script.Parent:WaitForChild("MapIcons"))
local MapMarkers = require(script.Parent:WaitForChild("MapMarkers"))
local MapLayers = require(script.Parent:WaitForChild("MapLayers"))
local MapRoadNames = require(script.Parent:WaitForChild("MapRoadNames"))
local MinimapPOI = require(script.Parent:WaitForChild("MinimapPOI"))
local Minimap = require(script.Parent:WaitForChild("Minimap"))
local CopView = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("CopView"))

local C, F = UIKit.C, UIKit.F
local frame, label, corner, stroke, new = UIKit.frame, UIKit.label, UIKit.corner, UIKit.stroke, UIKit.new

local WorldMap = {}
WorldMap.debugPose = nil :: any -- (edit-mode previews: { position, look })
WorldMap.debugParent = nil :: any -- (edit-mode previews: where the ScreenGuis go; no keys bound then)
WorldMap.debugScreen = nil :: any -- (edit-mode previews: the screen size to lay out for, px)
WorldMap.debugParked = nil :: any -- (edit-mode previews: where "your parked car" is)

WorldMap.KEY = Enum.KeyCode.M
WorldMap.PAD = Enum.KeyCode.DPadRight
local ACTION_PAD = "HeistWorldMapOpen"
local ACTION_OPEN = "HeistWorldMapKeys"
local DIM_ORDER, PANEL_ORDER = 60, 61
local PANEL_EDGE = Color3.fromRGB(14, 16, 20) -- a darker shade of the panel
local PANEL_LIP = Color3.fromRGB(9, 11, 14)
local ZOOM_STEP = 1.25
local PAD_PAN = 1.1 -- windows per second at full stick
local PAD_ZOOM = 1.8 -- zoom factor per second while LB / RB is held
local TAP_PX, TAP_TIME = 9, 0.4
local HIT_PAD = 6 -- units round a badge that still pick it (touch: up to half the 44 px touch floor)
local ROADS_SETTLE = 0.12 -- s after the last zoom change before the road names are placed again
-- click feedback (round 4): sizes (x the place's own), the face's step toward white, times
local HOVER_K, PRESS_K, POP_K = 1.15, 0.84, 1.22
local BRIGHTEN = 0.24
local FX_FAST = TweenInfo.new(0.09, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local FX_TAP = TweenInfo.new(0.06, Enum.EasingStyle.Quad, Enum.EasingDirection.Out) -- (the quick shrink before a pop)
local FX_POP = TweenInfo.new(0.08, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local FX_SETTLE = TweenInfo.new(0.22, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
local DROP_FROM = 0.9 -- the pin starts this many of its sizes above its spot
local DROP = TweenInfo.new(0.45, Enum.EasingStyle.Bounce, Enum.EasingDirection.Out)
local RIPPLE = TweenInfo.new(0.55, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local RIPPLE_K = 3.2 -- the ring grows to this many of the pin's sizes
local PULSE = TweenInfo.new(0.55, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true)
local NAME_LIT = Color3.fromRGB(246, 248, 250)

local player = Players.LocalPlayer
local UI: any = nil
local S: any = nil -- the built screen
local opened = false
local modalByMap = false
local stick = Vector2.zero
local zoomHeld = 0
local renderConn: RBXScriptConnection? = nil

local function getUI(): any
	if not UI then
		local ok, mod = pcall(function()
			return require(script.Parent:WaitForChild("UIController") :: any) :: any
		end)
		UI = if ok then mod else nil
	end
	return UI
end

local panelHostMod: any = nil
local function panelHost(): any
	if panelHostMod == nil then
		local ok, mod = pcall(function()
			return require(script.Parent:WaitForChild("PanelHost") :: any) :: any
		end)
		panelHostMod = if ok and type(mod) == "table" then mod else false
	end
	return panelHostMod or nil
end

local function typing(): boolean
	local bar = TextChatService:FindFirstChildOfClass("ChatInputBarConfiguration")
	return UserInputService:GetFocusedTextBox() ~= nil or (bar ~= nil and bar.IsFocused)
end

-- M / D-pad right / a minimap tap that the tutorial stops: say why (UI/Notice, 2026-11-07)
local function whyNot()
	local ui = getUI()
	local hud = ui and ui.hud
	if typeof(player) == "Instance" and player:GetAttribute("TutorialActive") == true and player:GetAttribute("TalkActive") ~= true
		and ui and ui.mode == "HUD" and not (hud and (hud.pickerOpen or (hud.radio and hud.radio.root and hud.radio.root.Visible))) then
		UIKit.why(nil, "tutorial")
	end
end

-- May the map open now? In the world, no panel open, not talking.
local function allowed(): boolean
	local ui = getUI()
	if not ui or ui.mode ~= "HUD" then
		return false
	end
	if typeof(player) == "Instance" and (player:GetAttribute("TalkActive") == true or player:GetAttribute("TutorialActive") == true) then
		return false -- (a talk owns the screen; the tutorial walks the player through the HUD step by step)
	end
	local PH = panelHost()
	return not (PH and PH.current and PH.current() ~= nil)
end

---------------------------------------------------------------------------------------------------------------------
-- View: centre (studs) and zoom (k = HUD units per stud)
---------------------------------------------------------------------------------------------------------------------
local placeMarker: (any) -> () -- (below)
local placeNames: () -> ()

local function canvasPos(x: number, z: number, ox: number?, oz: number?): UDim2
	return UDim2.new((x - S.X0) / S.W, ox or 0, (z - S.Z0) / S.H, oz or 0)
end

local function applyView()
	local v = S.view
	local X0, Z0, W, H = S.X0, S.Z0, S.W, S.H
	local ww, wh = S.winW, S.winH
	v.k = math.clamp(v.k, S.kMin, S.kMax)
	local hw, hh = ww / 2 / v.k, wh / 2 / v.k
	local margin = 60
	if hw * 2 >= W + margin * 2 then
		v.cx = X0 + W / 2
	else
		v.cx = math.clamp(v.cx, X0 - margin + hw, X0 + W + margin - hw)
	end
	if hh * 2 >= H + margin * 2 then
		v.cz = Z0 + H / 2
	else
		v.cz = math.clamp(v.cz, Z0 - margin + hh, Z0 + H + margin - hh)
	end
	local cw, ch = math.max(1, math.floor(W * v.k + 0.5)), math.max(1, math.floor(H * v.k + 0.5))
	local kx, kz = cw / W, ch / H
	S.kx, S.kz = kx, kz
	local size = UDim2.fromOffset(cw, ch)
	if S.canvas.Size ~= size then
		S.canvas.Size = size
	end
	local pos = UDim2.fromOffset(math.floor(ww / 2 - (v.cx - X0) * kx + 0.5), math.floor(wh / 2 - (v.cz - Z0) * kz + 0.5))
	if S.canvas.Position ~= pos then
		S.canvas.Position = pos
	end
	-- the zoom in screen px per stud (the panel's UIScale x the canvas's units per stud; kz: a road's width is its
	-- frame's height), so no road draws under MapLayers.LEAST; the show below writes any change into the tiles in view
	S.layers:zoom(kz * S.scale)
	S.pending = S.layers:show(v.cx - hw - 80, v.cz - hh - 80, v.cx + hw + 80, v.cz + hh + 80, 4)
	S.edgesDirty = true
	if not S.placedK or math.abs(v.k / S.placedK - 1) > 0.25 then
		S.placedK = v.k
		for _, it in S.markers do
			placeMarker(it)
		end
	end
	if not S.wordsK or math.abs(v.k / S.wordsK - 1) > 0.08 then
		S.wordsK = v.k
		placeNames()
	end
	if not S.roadK or math.abs(v.k / S.roadK - 1) > 0.1 then
		S.roadsDirtyAt = os.clock() -- placed again once the zoom settles (step)
	end
end

-- the world spot under a point of the window (HUD units from its top-left)
local function worldAt(px: number, pz: number): (number, number)
	local v = S.view
	return v.cx + (px - S.winW / 2) / S.kx, v.cz + (pz - S.winH / 2) / S.kz
end

-- where a world spot is in the window (HUD units from its top-left)
local function windowAt(x: number, z: number): (number, number)
	local v = S.view
	return S.winW / 2 + (x - v.cx) * S.kx, S.winH / 2 + (z - v.cz) * S.kz
end

-- zoom by f about a point of the window (HUD units)
local function zoomAt(f: number, px: number, pz: number)
	local v = S.view
	local wx, wz = worldAt(px, pz)
	v.k = math.clamp(v.k * f, S.kMin, S.kMax)
	v.cx = wx - (px - S.winW / 2) / v.k
	v.cz = wz - (pz - S.winH / 2) / v.k
	applyView()
end

-- a screen point (input.Position: GUI space) -> HUD units from the window's top-left
local function local2(p: Vector3 | Vector2): (number, number)
	local a = S.window.AbsolutePosition
	local sc = S.scale
	return (p.X - a.X) / sc, (p.Y - a.Y) / sc
end

---------------------------------------------------------------------------------------------------------------------
-- Names: districts (and their spots), roads
---------------------------------------------------------------------------------------------------------------------
-- District names: at the anchor, else just under or over it; left out at this zoom when they'd overlap a shown name
-- or a badge (the badges can be tapped: they win).
placeNames = function()
	local k = S.view.k
	local shown = {}
	local badges = {}
	local minor = {}
	for _, it in S.places do
		-- (MAP POINTS 2026-11-23, contract M1; badges since M2: a store's or a thing-to-do's badge is not one a name is
		-- HIDDEN for: 31 of them crowded city names off the far zooms. Every name is shown or not exactly as without them;
		-- a shown name with such a badge on its letters only changes row when it can: the second pass below.)
		table.insert(if it.minor then minor else badges, { it.pos.X * k, it.pos.Z * k, it.d / 2 })
	end
	for _, it in S.markers do
		table.insert(badges, { it.pos.X * k + (it.ox or 0), it.pos.Z * k + (it.oz or 0), it.d / 2 })
	end
	for _, nm in S.names do
		local half, hh = nm.half, nm.hh
		local x0, z0 = nm.pos.X * k, nm.pos.Z * k
		local at: number? = nil
		-- (MAP NAMES 2026-11-24) a ranked word: not before its rank's zoom; it gives way to the quiet marks too
		local tries = if k < (nm.minK or 0) then {} else { 0, hh * 2 + 6, -(hh * 2 + 6) }
		for _, dz in tries do
			local cx, cz = x0, z0 + dz
			local free = true
			for _, r in shown do
				if cx - half < r[2] and cx + half > r[1] and cz - hh < r[4] and cz + hh > r[3] then
					free = false
					break
				end
			end
			if free then
				for _, list in (if nm.ranked then { badges, minor } else { badges }) :: { any } do
					for _, b in list do
						local nx = math.clamp(b[1], cx - half, cx + half)
						local nz = math.clamp(b[2], cz - hh, cz + hh)
						if (b[1] - nx) ^ 2 + (b[2] - nz) ^ 2 < (b[3] + 2) ^ 2 then
							free = false
							break
						end
					end
					if not free then
						break
					end
				end
			end
			if free then
				at = dz
				table.insert(shown, { cx - half, cx + half, cz - hh, cz + hh })
				break
			end
		end
		local vis = at ~= nil
		if vis and nm.dz ~= at then
			nm.dz = at
			nm.word.Position = canvasPos(nm.pos.X, nm.pos.Z, 0, at)
		end
		if nm.word.Visible ~= vis then
			nm.word.Visible = vis
		end
		nm.rect = if vis then shown[#shown] else nil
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

-- Road names: placed for the whole world at the current zoom (they ride the canvas), clear of the district names
-- and the badges; again whenever the zoom has settled at a new level.
local function placeRoads()
	S.roadsDirtyAt = nil
	local k = S.view.k
	S.roadK = k
	local obs = {}
	for _, nm in S.names do
		local r = nm.rect
		if r then
			table.insert(obs, { r[1] / k, r[3] / k, r[2] / k, r[4] / k })
		end
	end
	local function badge(x: number, z: number, d: number)
		local r = (d / 2 + 2) / k
		table.insert(obs, { x - r, z - r, x + r, z + r })
	end
	for _, it in S.places do
		badge(it.pos.X, it.pos.Z, it.d)
	end
	for _, it in S.markers do
		badge(it.pos.X + (it.ox or 0) / k, it.pos.Z + (it.oz or 0) / k, it.d)
	end
	S.roads:show(k, obs)
end

---------------------------------------------------------------------------------------------------------------------
-- Markers and places
---------------------------------------------------------------------------------------------------------------------
---------------------------------------------------------------------------------------------------------------------
-- Click feedback (round 4)
---------------------------------------------------------------------------------------------------------------------
-- The GuiObject a place is drawn as: a marker's / place's badge, a district name, a pinned marker's edge chip, the
-- parked car's square.
local function objOf(it: any): GuiObject?
	if it.chip then
		return it.chip.edge
	end
	return it.badge or it.word or it.dot
end

-- its effect scale (a pulsing marker's pulse runs on the same one)
local function fxScale(obj: GuiObject): UIScale
	local sc = obj:FindFirstChild("Fx")
	if sc and sc:IsA("UIScale") then
		return sc
	end
	local n = Instance.new("UIScale")
	n.Name = "Fx"
	n.Parent = obj
	return n
end

-- A pulsing marker's pulse (the active objective): stopped while it is hovered / pressed / popping (the effect owns
-- its scale), started again from wherever the scale is (so it never jumps).
local function pulse(it: any, on: boolean)
	if on then
		if it.pulses and not it.tween and it.badge and it.badge.Parent then
			it.tween = TweenService:Create(fxScale(it.badge), PULSE, { Scale = 1.2 })
			it.tween:Play()
		end
	elseif it.tween then
		it.tween:Cancel()
		it.tween = nil
	end
end

-- A place's look: "rest" | "hover" | "press" | "pop" (released: past full size, then it settles back to hover / rest).
-- instant = set at once (code checks and previews: edit mode runs no tweens); settle = the scale eases back with a
-- small overshoot (after a pop).
local function look(it: any, state: string, instant: boolean?, settle: boolean?)
	if not S then
		return
	end
	local obj = objOf(it)
	if not obj or not obj.Parent then
		return
	end
	local was = it.fx
	it.fx = state
	local sc = fxScale(obj)
	if state ~= "rest" then
		pulse(it, false)
	end
	local function to(target: Instance, info: TweenInfo, props: { [string]: any }): Tween?
		if instant then
			for k, v in props do
				(target :: any)[k] = v
			end
			return nil
		end
		local tw = TweenService:Create(target, info, props)
		tw:Play()
		return tw
	end
	-- the face / the name: brighter while hovered, pressed or popping
	local lit = state ~= "rest"
	if it.word then
		local tr = if state == "press" then 0.7 elseif lit then 0.82 else 1
		to(it.word, FX_FAST, { BackgroundTransparency = tr, TextColor3 = if lit then NAME_LIT else MinimapPOI.NAME_COLOR })
	else
		local face = obj:FindFirstChild("Face")
		local base: Color3? = it.color or (it.chip and it.chip.color)
		if face and face:IsA("GuiObject") and base then
			to(face, FX_FAST, { BackgroundColor3 = if lit then base:Lerp(Color3.new(1, 1, 1), BRIGHTEN) else base })
		end
	end
	-- the size
	if state == "pop" then
		it.fxK = POP_K
		local function back()
			if S and it.fx == "pop" then
				look(it, if S.hover == it then "hover" else "rest", false, true)
			end
		end
		local function up()
			local tw = to(sc, FX_POP, { Scale = POP_K })
			if tw then
				tw.Completed:Once(back)
			end
		end
		if was ~= "press" and not instant then
			-- (the pad's A, a click that came without its press look: a quick shrink first)
			local tw = to(sc, FX_TAP, { Scale = PRESS_K })
			if tw then
				tw.Completed:Once(function()
					if S and it.fx == "pop" then
						up()
					end
				end)
			end
		else
			up()
		end
		return
	end
	local k = if state == "hover" then HOVER_K elseif state == "press" then PRESS_K else 1
	it.fxK = k
	to(sc, if settle then FX_SETTLE else FX_FAST, { Scale = k })
	if state == "rest" then
		task.delay(if settle then 0.25 else 0.12, function()
			if S and it.fx == "rest" then
				pulse(it, true)
			end
		end)
	end
end

-- The place under the mouse / the pad's cursor (nil = none): the one before rests, the new one is hovered (with the
-- hover tick, at most every 0.08 s). A pressed or popping place keeps its effect (it settles into hover by itself).
local function setHover(it: any?)
	if not S or S.hover == it then
		return
	end
	local old = S.hover
	S.hover = it
	if old and old.fx == "hover" then
		look(old, "rest")
	end
	if it and (it.fx == nil or it.fx == "rest") then
		look(it, "hover")
		local now = os.clock()
		if now - (S.hoverSoundAt or 0) > 0.08 then
			S.hoverSoundAt = now
			UIKit.sound("hover")
		end
	end
end

-- A ring rippling out from a spot of the map (the waypoint landing).
local function ripple(pos: Vector3, color: Color3, d: number)
	if not S then
		return
	end
	local ring = frame(S.marks, {
		Name = "Ripple", BackgroundTransparency = 0.72, BackgroundColor3 = color, Size = UDim2.fromOffset(d, d),
		AnchorPoint = Vector2.new(0.5, 0.5), Position = canvasPos(pos.X, pos.Z), ZIndex = 18,
	})
	corner(ring, "full")
	local st = stroke(ring, color, 3)
	st.BorderStrokePosition = Enum.BorderStrokePosition.Center
	local big = math.floor(d * RIPPLE_K + 0.5)
	TweenService:Create(ring, RIPPLE, { Size = UDim2.fromOffset(big, big), BackgroundTransparency = 1 }):Play()
	local tw = TweenService:Create(st, RIPPLE, { Transparency = 1, Thickness = 1 })
	tw:Play()
	tw.Completed:Once(function()
		ring:Destroy()
	end)
	S.lastRipple = ring
end

-- The waypoint's pin dropping in with a small bounce; a ring ripples out as it lands. (The drawing slides down inside
-- the badge on a UIPadding: the badge's own place, which placeMarker keeps, is never fought, and AnchorPoint stops
-- at 1.)
local function dropIn(it: any)
	local b = it.badge
	if not b then
		return
	end
	local pad = b:FindFirstChild("Drop")
	if not (pad and pad:IsA("UIPadding")) then
		local n = Instance.new("UIPadding")
		n.Name = "Drop"
		n.Parent = b
		pad = n
	end
	local p = pad :: UIPadding
	local h = math.floor(it.d * DROP_FROM + 0.5)
	p.PaddingTop, p.PaddingBottom = UDim.new(0, -h), UDim.new(0, h)
	TweenService:Create(p, DROP, { PaddingTop = UDim.new(0, 0), PaddingBottom = UDim.new(0, 0) }):Play()
	S.lastDrop = b
	task.delay(0.17, function()
		if S and it.badge == b and b.Parent then
			ripple(it.pos, it.color or MapMarkers.WAYPOINT_COLOR, it.d)
		end
	end)
end

-- A place answered (a tap, the pad's A): the pop, then your waypoint onto it (a pinned place's chip on the window's
-- edge: the view goes to the place). (below: it needs pick and the view)
local activate: (any) -> ()

local lastPick: any, lastPickAt = nil, 0

-- Your waypoint onto a place (a tap / the cursor's A on it); on the place it is already on: removed.
local function pick(it: any)
	local now = os.clock()
	if lastPick == it and now - lastPickAt < 0.3 then
		return -- (one press seen twice: the cursor's own click after ours)
	end
	lastPick, lastPickAt = it, now
	local wp = MapMarkers.waypoint()
	local same = wp ~= nil and Vector2.new(wp.X - it.pos.X, wp.Z - it.pos.Z).Magnitude < 2
	if it.id == MapMarkers.WAYPOINT or same then
		MapMarkers.setWaypoint(nil)
		UIKit.sound("back")
	else
		MapMarkers.setWaypoint(it.pos, it.exact == true)
		UIKit.sound("confirm")
	end
end

-- A Selectable hit area over a place, shown only while the gamepad cursor is on (the cursor clicks only Selectable
-- things and slows over them; a cyan ring shows which one A will pick).
local function makeHit(holder: GuiObject, w: number, h: number, it: any)
	local hit = new("TextButton", {
		Name = "Hit", Text = "", AutoButtonColor = false, BackgroundTransparency = 1, BorderSizePixel = 0,
		Size = UDim2.fromOffset(w, h), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
		Selectable = true, Visible = S.cursorOn == true, ZIndex = holder.ZIndex + 6,
	}, holder)
	hit.SelectionImageObject = UIKit.blank
	local ring = frame(hit, { Name = "Ring", Size = UDim2.fromScale(1, 1), Visible = false, ZIndex = holder.ZIndex + 7 })
	corner(ring, if math.abs(w - h) < 2 then "full" else 8)
	local st = stroke(ring, C.cyan, 2)
	st.BorderStrokePosition = Enum.BorderStrokePosition.Center
	local function on(v: boolean)
		ring.Visible = v
		if v then
			S.hoverHit = it
			setHover(it) -- (the place grows and brightens under the pad's cursor too, with the hover tick)
		else
			if S.hoverHit == it then
				S.hoverHit = nil
			end
			if S.hover == it then
				setHover(nil)
			end
		end
	end
	hit.MouseEnter:Connect(function()
		on(true)
	end)
	hit.MouseLeave:Connect(function()
		on(false)
	end)
	hit.SelectionGained:Connect(function()
		on(true)
	end)
	hit.SelectionLost:Connect(function()
		on(false)
	end)
	hit.Activated:Connect(function()
		if S and opened then
			activate(it)
		end
	end)
	table.insert(S.hits, hit)
	it.hit = hit
end

local function edgeChip(it: any)
	-- a copy on the window's edge for a pinned place out of view, with a pointer toward it
	if it.edge then
		return
	end
	it.edge = MapIcons.badge(S.overlay, it.d, it.icon, it.color, UDim2.fromScale(0.5, 0.5))
	it.edge.ZIndex = 80
	it.edge.Visible = false
	it.ptr = MinimapPOI.pointer(S.overlay, it.d, it.color)
end

local function placeEdges()
	S.edgesDirty = false
	local ww, wh = S.winW, S.winH
	for _, it in S.markers do
		if not it.pinned then
			continue
		end
		local px, pz = windowAt(it.pos.X, it.pos.Z)
		local r = it.d / 2 + 8
		local inside = px >= r and px <= ww - r and pz >= r and pz <= wh - r
		if inside then
			if it.edge then
				it.edge.Visible = false
				it.ptr.Visible = false
			end
			it.chipAt = nil
			continue
		end
		edgeChip(it)
		local cx, cz = ww / 2, wh / 2
		local dx, dz = px - cx, pz - cz
		local sx = if math.abs(dx) > 1e-3 then (cx - r) / math.abs(dx) else math.huge
		local sz = if math.abs(dz) > 1e-3 then (cz - r) / math.abs(dz) else math.huge
		local s = math.min(sx, sz)
		local ex, ez = cx + dx * s, cz + dz * s
		-- (never over the zoom / re-centre column in the bottom-right corner)
		local cw, chh = S.controlsW + 10 + r, S.controlsH + 10 + r
		if ex > ww - cw and ez > wh - chh then
			if ww - ex < wh - ez then
				ez = wh - chh -- on the right edge: above the column
			else
				ex = ww - cw -- on the bottom edge: left of it
			end
		end
		it.edge.Position = UDim2.fromOffset(math.floor(ex + 0.5), math.floor(ez + 0.5))
		it.edge.Visible = true
		it.chipAt = Vector2.new(ex, ez)
		local len = math.max(1, math.sqrt(dx * dx + dz * dz))
		local ux, uz = dx / len, dz / len
		local gap = it.d / 2 + 5
		it.ptr.Position = UDim2.fromOffset(math.floor(ex + ux * gap + 0.5), math.floor(ez + uz * gap + 0.5))
		it.ptr.Rotation = math.floor(math.deg(math.atan2(uz, ux)) + 90 + 0.5)
		it.ptr.Visible = true
	end
end

-- Where a marker's badge goes at this zoom: on its spot; on a place's badge (Home, a garage, the bank): that badge's
-- upper right; the waypoint on any other badge (or your parked car): its upper left (so both show and both can be
-- tapped).
placeMarker = function(it: any)
	local k = S.view.k
	it.ox, it.oz = 0, 0
	local function near(x: number, z: number, d: number, ox: number?, oz: number?): boolean
		local dx = (it.pos.X - x) * k - (ox or 0)
		local dz = (it.pos.Z - z) * k - (oz or 0)
		return dx * dx + dz * dz < ((d + it.d) * 0.5) ^ 2
	end
	local o = 0
	if it.id == MapMarkers.WAYPOINT then
		for _, p in S.places do
			if near(p.pos.X, p.pos.Z, p.d) then
				o = math.floor((p.d + it.d) * 0.36 + 0.5)
				it.ox, it.oz = -o, -o
				break
			end
		end
		local car = S.parkedItem
		if o == 0 and car and car.dot.Visible and near(car.pos.X, car.pos.Z, car.d) then
			-- (on your parked car: its upper left, like on a place)
			o = math.floor((car.d + it.d) * 0.36 + 0.5)
			it.ox, it.oz = -o, -o
		end
		if o == 0 then
			for _, m in S.markers do
				if m ~= it and near(m.pos.X, m.pos.Z, m.d, m.ox, m.oz) then
					o = math.floor((m.d + it.d) * 0.36 + 0.5)
					it.ox, it.oz = (m.ox or 0) - o, (m.oz or 0) - o
					break
				end
			end
		end
	else
		for _, p in S.places do
			if near(p.pos.X, p.pos.Z, p.d) then
				o = math.floor((p.d + it.d) * 0.36 + 0.5)
				it.ox, it.oz = o, -o
				break
			end
		end
	end
	it.badge.Position = canvasPos(it.pos.X, it.pos.Z, it.ox, it.oz)
end

local function dropMarker(id: string)
	local it = S.markers[id]
	if it then
		if it.tween then
			it.tween:Cancel()
		end
		if S.hoverHit == it then
			S.hoverHit = nil
		end
		if S.hover == it or (S.hover and S.hover.chip == it) then
			S.hover = nil
		end
		if S.pressed == it or (S.pressed and S.pressed.chip == it) then
			S.pressed = nil
		end
		local i = table.find(S.hits, it.hit)
		if i then
			table.remove(S.hits, i)
		end
		it.badge:Destroy()
		if it.edge then
			it.edge:Destroy()
			it.ptr:Destroy()
		end
		S.markers[id] = nil
	end
end

local function upsertMarker(id: string)
	if not S then
		return
	end
	local mk = MapMarkers.get(id)
	if not mk or not MinimapPOI.shows(id) then
		dropMarker(id) -- (gone, or a kind MinimapPOI.Marks has off: not drawn, not tappable)
		S.edgesDirty = true
		return
	end
	local lit = MinimapPOI.lit(id, mk)
	local color = if lit then (mk.color or C.silver) else MinimapPOI.GREY
	local target = mk.pulse == true or id == "target"
	local d = if target then S.dT elseif lit then S.dM else S.dQ
	local look = mk.icon .. "|" .. tostring(color) .. "|" .. tostring(mk.pinned) .. "|" .. tostring(mk.pulse) .. "|" .. tostring(mk.z) .. "|" .. tostring(lit)
	local it = S.markers[id]
	if it and it.look ~= look then
		dropMarker(id)
		it = nil
	end
	if not it then
		it = { id = id, look = look, icon = mk.icon, color = color, d = d, pinned = mk.pinned == true, exact = true }
		it.badge = MapIcons.badge(S.marks, d, mk.icon, color, UDim2.fromScale(0, 0), if lit then nil else MinimapPOI.GREY_INK)
		it.badge.Name = "Marker_" .. id
		it.badge.ZIndex = (if lit then 20 else 14) + math.clamp(math.floor(mk.z or 0), -5, 30)
		if mk.pulse then
			it.pulses = true
			pulse(it, true)
		end
		makeHit(it.badge, d + 12, d + 12, it)
		S.markers[id] = it
	end
	it.pos = mk.pos
	placeMarker(it)
	if id == MapMarkers.WAYPOINT then
		-- a new spot while the map is open: the pin drops in, a ring ripples out (round 4)
		local moved = it.landed == nil or (it.landed - mk.pos).Magnitude > 1
		it.landed = mk.pos
		if moved and opened then
			dropIn(it)
		end
	end
	local wp = S.markers[MapMarkers.WAYPOINT]
	if wp and wp ~= it then
		placeMarker(wp) -- (the waypoint may sit on this one)
	end
	S.edgesDirty = true
end

-- The places (UI/MinimapPOI.PLACES: Home, the two garages, the bank), the kinds MinimapPOI.Marks has on: grey, the bank
-- in its colour while its job is ready (MinimapPOI.placeLit). A tap pings the place (exact when it has its real height).
local function dropPlace(id: string)
	local it = S.placeById[id]
	if not it then
		return
	end
	if S.hoverHit == it then
		S.hoverHit = nil
	end
	if S.hover == it then
		S.hover = nil
	end
	if S.pressed == it then
		S.pressed = nil
	end
	local h = table.find(S.hits, it.hit)
	if h then
		table.remove(S.hits, h)
	end
	local i = table.find(S.places, it)
	if i then
		table.remove(S.places, i)
	end
	it.badge:Destroy()
	S.placeById[id] = nil
end

-- (true when something changed)
local function upsertPlace(p: any): boolean
	local at = MinimapPOI.placePos(p)
	local it = S.placeById[p.id]
	if not at or MinimapPOI.Marks[p.kind] ~= true then
		if it then
			dropPlace(p.id)
			return true
		end
		return false
	end
	local lit = MinimapPOI.placeLit(p)
	if it and it.lit == lit then
		return false
	end
	if it then
		dropPlace(p.id)
	end
	-- (MAP BADGES 2026-11-23, contract M2: a place UI/MinimapPOI made from data, a store or a thing to do, is a badge
	-- with its own icon, MinimapPOI.sizeOf across, under the standing badges)
	local d = MinimapPOI.sizeOf(p, lit, S.dM, S.dQ)
	local color = MinimapPOI.placeColor(p, lit)
	it = { id = p.id, kind = p.kind, pos = at, d = d, icon = p.icon, color = color, lit = lit, exact = typeof(p.at) == "Vector3", minor = p.minor }
	it.badge = MinimapPOI.draw(p, S.marks, d, color, canvasPos(at.X, at.Z), if lit then nil else MinimapPOI.GREY_INK) -- (QUIET MARKS 2026-11-24)
	it.badge.Name = "Place_" .. p.id
	it.badge.ZIndex = if p.minor then 11 elseif lit then 13 else 12
	makeHit(it.badge, d + 12, d + 12, it)
	table.insert(S.places, it)
	S.placeById[p.id] = it
	return true
end

-- What a tap at a point of the window (HUD units) is on: a pinned place's chip, the waypoint, a marker, Home /
-- Garage, your parked car, a district name; nil = the open map.
local function hitAt(px: number, pz: number): any?
	for _, it in S.markers do
		local c = it.chipAt
		if c and it.edge and it.edge.Visible and (c.X - px) ^ 2 + (c.Y - pz) ^ 2 < (it.d / 2 + HIT_PAD) ^ 2 then
			it.chipItem = it.chipItem or { chip = it }
			return it.chipItem
		end
	end
	local pad = math.max(HIT_PAD, ((S.minT or 0) - S.dM) / 2)
	local best, bestQ = nil, math.huge
	local function consider(it: any, x: number, z: number, d: number, bias: number)
		local r = d / 2 + pad
		local q = math.sqrt((x - px) ^ 2 + (z - pz) ^ 2) / r - bias
		if q < 1 - bias and q < bestQ then
			best, bestQ = it, q
		end
	end
	for id, it in S.markers do
		local x, z = windowAt(it.pos.X, it.pos.Z)
		consider(it, x + (it.ox or 0), z + (it.oz or 0), it.d, if id == MapMarkers.WAYPOINT then 0.3 elseif it.d > S.dQ then 0.1 else 0)
	end
	for _, it in S.places do
		local x, z = windowAt(it.pos.X, it.pos.Z)
		consider(it, x, z, it.d, 0)
	end
	local car = S.parkedItem
	if car and car.dot.Visible then
		local x, z = windowAt(car.pos.X, car.pos.Z)
		consider(car, x, z, car.d, 0)
	end
	if best then
		return best
	end
	for _, nm in S.names do
		if nm.word.Visible then
			local x, z = windowAt(nm.pos.X, nm.pos.Z)
			z += nm.dz or 0
			if math.abs(px - x) <= nm.half + 4 and math.abs(pz - z) <= nm.hh + 4 then
				return nm
			end
		end
	end
	return nil
end

activate = function(it: any)
	if it.fx ~= "pop" then
		look(it, "pop")
	end
	if it.chip then
		S.view.cx, S.view.cz = it.chip.pos.X, it.chip.pos.Z -- a chip on the edge: look at that place
		applyView()
		UIKit.sound("click")
		return
	end
	pick(it)
end

local function tap(px: number, pz: number)
	local it = hitAt(px, pz)
	if it then
		activate(it)
		return
	end
	local wx, wz = worldAt(px, pz)
	MapMarkers.setWaypoint(Vector3.new(wx, 0, wz), false)
	UIKit.sound("confirm")
end

---------------------------------------------------------------------------------------------------------------------
-- The gamepad's virtual cursor
---------------------------------------------------------------------------------------------------------------------
-- The map's look while the cursor is on: its buttons and places Selectable (the cursor clicks nothing else), no cross.
local function cursorLook(on: boolean)
	if not S then
		return
	end
	S.cursorOn = on
	for _, b in S.buttons do
		b.Selectable = on
	end
	for _, h in S.hits do
		h.Visible = on
	end
	if not on then
		S.hoverHit = nil
		setHover(nil)
	end
end

-- On over the map's window (PanelHost.cursorAt: counted as PanelHost's own, so its watcher leaves it here).
local function startCursor()
	if not S or not opened then
		return
	end
	cursorLook(true)
	S.cursorMine = os.clock()
	local PH = panelHost()
	if PH and PH.cursorAt then
		pcall(PH.cursorAt, S.window)
	else
		pcall(function()
			GamepadService:EnableGamepadCursor(S.window)
		end)
	end
	-- Roblox declines it when no pad is connected (Studio without one): no change event comes, so the look goes back
	task.defer(function()
		if S and not GamepadService.GamepadCursorEnabled then
			cursorLook(false)
		end
	end)
end

local function stopCursor()
	local PH = panelHost()
	if PH and PH.cursorOff then
		pcall(PH.cursorOff)
	else
		pcall(function()
			GamepadService:DisableGamepadCursor()
		end)
	end
	cursorLook(false)
end

-- the virtual cursor in window units (GetMouseLocation follows it; it is in screen px, the GUI starts under the
-- top bar's inset)
local function cursorPoint(): (number, number)
	local m = UserInputService:GetMouseLocation()
	local inset = GuiService:GetGuiInset()
	return local2(Vector2.new(m.X - inset.X, m.Y - inset.Y))
end

-- A with the cursor on: a place under it is picked; the X / zoom / re-centre buttons get the cursor's own click;
-- on the open map the waypoint goes where the cursor is; outside the panel the map closes (like a tap there).
local function cursorClick(): Enum.ContextActionResult
	if S.hoverHit then
		activate(S.hoverHit)
		return Enum.ContextActionResult.Sink
	end
	for _, b in S.buttons do
		if b.Visible and b:GetAttribute("Hover") == true then
			return Enum.ContextActionResult.Pass
		end
	end
	local px, pz = cursorPoint()
	if px >= 0 and pz >= 0 and px <= S.winW and pz <= S.winH then
		tap(px, pz)
		return Enum.ContextActionResult.Sink
	end
	local m = UserInputService:GetMouseLocation()
	local inset = GuiService:GetGuiInset()
	local a, sz = S.panel.AbsolutePosition, S.panel.AbsoluteSize
	local x, y = m.X - inset.X, m.Y - inset.Y
	if x >= a.X and y >= a.Y and x <= a.X + sz.X and y <= a.Y + sz.Y then
		return Enum.ContextActionResult.Sink -- (the title row)
	end
	WorldMap.close()
	return Enum.ContextActionResult.Sink
end

---------------------------------------------------------------------------------------------------------------------
-- Live things: you, police, other players, your parked car (10 Hz while open)
---------------------------------------------------------------------------------------------------------------------
local function worldPos(inst: Instance): Vector3?
	if inst:IsA("BasePart") then
		return inst.Position
	elseif inst:IsA("Model") then
		local ok, cf = pcall(function()
			return inst:GetPivot()
		end)
		return if ok then cf.Position else nil
	end
	return nil
end

local function pose(): (Vector3, Vector3)
	local dp = WorldMap.debugPose
	if dp then
		return dp[1], dp[2] -- (edit-mode previews)
	end
	local ui = getUI()
	local cars = ui and ui:_cars()
	local mine = cars and typeof(player) == "Instance" and cars:FindFirstChild("Roadster_" .. player.UserId)
	local driving = not (typeof(player) == "Instance" and player:GetAttribute("ClientMode") == "OnFoot")
	if mine and mine:IsA("Model") and driving then
		local ok, pivot = pcall(function()
			return mine:GetPivot()
		end)
		if ok then
			return pivot.Position, pivot.LookVector
		end
	end
	if typeof(player) == "Instance" then
		local hrp = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if hrp and hrp:IsA("BasePart") then
			return hrp.Position, hrp.CFrame.LookVector
		end
	end
	local cam = workspace.CurrentCamera
	return if cam then cam.Focus.Position else Vector3.zero, if cam then cam.CFrame.LookVector else Vector3.new(0, 0, -1)
end

local function dot(i: number, color: Color3, d: number, square: boolean): any
	local f = S.dots[i]
	if not f then
		f = frame(S.dyn, { BackgroundTransparency = 0, AnchorPoint = Vector2.new(0.5, 0.5), ZIndex = 61 })
		corner(f, "full")
		local st = stroke(f, C.charcoal, 1.5)
		st.BorderStrokePosition = Enum.BorderStrokePosition.Center
		S.dots[i] = f
	end
	f.BackgroundColor3 = color
	f.Size = UDim2.fromOffset(d, d)
	local cr = f:FindFirstChildOfClass("UICorner")
	if cr then
		cr.CornerRadius = if square then UDim.new(0, 2) else UDim.new(1, 0)
	end
	f.Visible = true
	return f
end

local function refreshLive()
	local here, look = pose()
	S.here = here
	S.arrow.Position = canvasPos(here.X, here.Z)
	S.arrow.Rotation = math.deg(math.atan2(look.X, -look.Z))
	local ui = getUI()
	local P = ui and ui.phone
	local n = 0
	local function put(p: Vector3, color: Color3, d: number, square: boolean?)
		n += 1
		dot(n, color, d, square == true).Position = canvasPos(p.X, p.Z)
	end
	local cars = ui and ui:_cars()
	local driving = not (typeof(player) == "Instance" and player:GetAttribute("ClientMode") == "OnFoot")
	local mine = cars and typeof(player) == "Instance" and cars:FindFirstChild("Roadster_" .. player.UserId)
	local parkedAt: Vector3? = WorldMap.debugParked
	if cars then
		for _, car in cars:GetChildren() do
			if car:IsA("Model") then
				if car:GetAttribute("Police") == true then
					if CopView.shows(car) then
						local p = worldPos(car)
						if p then
							put(p, C.red, if P then 8 else 9)
						end
					end
				elseif car == mine and not driving then
					parkedAt = worldPos(car)
				end
			end
		end
	end
	-- your parked car (on foot): its own square, a place you can tap (round 4)
	local pk = S.parkedItem
	local shown = parkedAt ~= nil
	local moved = parkedAt ~= nil and pk.dot.Visible and (pk.pos - parkedAt).Magnitude > 1
	if parkedAt then
		pk.pos = parkedAt
		pk.dot.Position = canvasPos(parkedAt.X, parkedAt.Z)
	end
	if pk.dot.Visible ~= shown then
		pk.dot.Visible = shown
		if not shown and S.hover == pk then
			setHover(nil)
		end
		moved = true
	end
	if moved then
		local wp = S.markers[MapMarkers.WAYPOINT]
		if wp then
			placeMarker(wp) -- (the waypoint may sit on the car: its upper left)
		end
	end
	if typeof(player) == "Instance" then
		for _, other in Players:GetPlayers() do
			if other ~= player then
				local seatCar = other:GetAttribute("SeatCar")
				local car = cars and seatCar and cars:FindFirstChild("Roadster_" .. tostring(seatCar))
				local p = if car then worldPos(car) else nil
				if not p then
					local hrp = other.Character and other.Character:FindFirstChild("HumanoidRootPart")
					p = if hrp and hrp:IsA("BasePart") then hrp.Position else nil
				end
				if p then
					put(p, C.silver, if P then 7 else 8)
				end
			end
		end
	end
	for i = n + 1, #S.dots do
		S.dots[i].Visible = false
	end
end

---------------------------------------------------------------------------------------------------------------------
-- Build
---------------------------------------------------------------------------------------------------------------------
local function roundButton(parent: Instance, d: number, name: string, draw: (Instance, number) -> (), onActivate: () -> ()): any
	local b = UIKit.button(parent, { name = name, style = "ghost", size = UDim2.fromOffset(d, d), radius = "full", onActivate = onActivate, selectable = false })
	b.BackgroundTransparency = 0.15
	draw(b, d)
	UIKit.style(b)
	return b
end

local function destroyScreen()
	if not S then
		return
	end
	for _, c in S.conns do
		c:Disconnect()
	end
	for id in S.markers do
		dropMarker(id)
	end
	S.roads:destroy()
	S.layers:destroy()
	S.dimGui:Destroy()
	S.gui:Destroy()
	S = nil
end

local function build(ui: any)
	local P = ui.phone == true
	local playerGui: any = WorldMap.debugParent or player:WaitForChild("PlayerGui")
	local s: any = {
		conns = {}, markers = {}, places = {}, names = {}, dots = {}, hits = {}, buttons = {},
		phone = P, minT = ui.minT, scale = math.max(0.01, ui.scale or 1),
	}
	S = s
	local dimGui = new("ScreenGui", { Name = "HeistMapDim", ResetOnSpawn = false, DisplayOrder = DIM_ORDER, IgnoreGuiInset = true, ZIndexBehavior = Enum.ZIndexBehavior.Sibling, Enabled = false })
	dimGui.ScreenInsets = Enum.ScreenInsets.None
	local dim = new("TextButton", {
		Name = "Dim", Text = "", AutoButtonColor = false, BorderSizePixel = 0, Selectable = false, Modal = true,
		BackgroundColor3 = C.black, BackgroundTransparency = 0.42, Size = UDim2.fromScale(1, 1),
	}, dimGui)
	dimGui.Parent = playerGui
	local gui = new("ScreenGui", { Name = "HeistMap", ResetOnSpawn = false, DisplayOrder = PANEL_ORDER, IgnoreGuiInset = false, ZIndexBehavior = Enum.ZIndexBehavior.Sibling, Enabled = false })
	gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	gui.Parent = playerGui
	s.dimGui, s.gui = dimGui, gui
	local abs = WorldMap.debugScreen or gui.AbsoluteSize
	local sc = s.scale
	local root = frame(gui, { Name = "Root", Size = UDim2.fromOffset(abs.X / sc, abs.Y / sc) })
	new("UIScale", { Scale = sc }, root)
	s.rootSize = abs
	local rootW, rootH = abs.X / sc, abs.Y / sc
	local m = if P then 6 else 34
	local W = math.floor(math.min(rootW - 2 * m, if P then 4000 else 1260))
	local H = math.floor(math.min(rootH - 2 * m, if P then 4000 else 760))
	local pd = if P then 6 else 14
	-- the title row: phones keep it slim (user: "Scale top of map better for mobile view": the 44 px touch floor made
	-- it a fifth of the screen's height); the X keeps a 44 px tap area there (below)
	local hh = if P then 26 else ui:_t(40)
	local R = if P then 10 else 14
	-- soft shadow, darker lip, the panel
	for i, tr in { 0.66, 0.8, 0.9 } do
		local sh = frame(root, {
			Name = "Shadow", BackgroundTransparency = tr, BackgroundColor3 = C.black, Size = UDim2.fromOffset(W + i * 4, H + i * 4),
			AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.5, 5), ZIndex = 1,
		})
		corner(sh, R + i * 2)
	end
	local lip = frame(root, {
		Name = "Lip", BackgroundTransparency = 0, BackgroundColor3 = PANEL_LIP, Size = UDim2.fromOffset(W, H),
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.5, 3), ZIndex = 2,
	})
	corner(lip, R)
	local panel = frame(root, {
		Name = "Panel", BackgroundTransparency = 0.04, BackgroundColor3 = C.panel, Size = UDim2.fromOffset(W, H),
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Active = true, ZIndex = 3,
	})
	corner(panel, R)
	new("UIGradient", { Rotation = 90, Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.new(0.82, 0.82, 0.82)) }, panel)
	local ps = stroke(panel, PANEL_EDGE, 1.5)
	ps.BorderStrokePosition = Enum.BorderStrokePosition.Center
	s.panel = panel
	-- title row: icon, MAP, X
	MapIcons.draw("map", panel, if P then 16 else 25, C.silver, UDim2.fromOffset(pd + hh / 2, pd + hh / 2))
	label(panel, "MAP", if P then 12 else 19, F.display, C.silver, { Size = UDim2.fromOffset(200, hh), Position = UDim2.fromOffset(pd + hh + (if P then 2 else 4), pd) })
	local close = UIKit.button(panel, {
		name = "Close", style = "ghost", size = UDim2.fromOffset(hh, hh), radius = hh // 2, anchor = Vector2.new(1, 0),
		pos = UDim2.new(1, -pd, 0, pd), selectable = false, onActivate = function()
			WorldMap.close()
		end,
	})
	close.ZIndex = 7
	UIKit.cross(close, math.floor(hh * 0.4), 2, C.silver)
	UIKit.style(close)
	close:SetAttribute("Sfx", "back")
	s.close = close
	table.insert(s.buttons, close)
	local minT = ui.minT or 0
	if minT > hh then
		-- an invisible touch-sized tap area behind the slim X (taps on the X itself reach it and its press look)
		local hit = new("TextButton", {
			Name = "CloseHit", Text = "", AutoButtonColor = false, BackgroundTransparency = 1, BorderSizePixel = 0, Selectable = false,
			Size = UDim2.fromOffset(minT, minT), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(1, -pd - hh / 2, 0, pd + hh / 2), ZIndex = 6,
		}, panel)
		table.insert(s.conns, hit.Activated:Connect(function()
			UIKit.sound("back")
			WorldMap.close()
		end))
	end
	-- the map window
	local top = pd + hh + (if P then 4 else 10)
	local winW, winH = W - pd * 2, H - top - pd
	s.winW, s.winH = winW, winH
	local window = frame(panel, {
		Name = "Window", BackgroundTransparency = 0, BackgroundColor3 = MapLayers.C.land, Size = UDim2.fromOffset(winW, winH),
		Position = UDim2.fromOffset(pd, top), ClipsDescendants = true, ZIndex = 4,
	})
	corner(window, if P then 6 else 8)
	s.window = window
	local X0, Z0, X1, Z1 = MapLayers.world()
	s.X0, s.Z0, s.W, s.H = X0, Z0, X1 - X0, Z1 - Z0
	s.kMin = math.min(winW / s.W, winH / s.H) * 0.92
	s.kMax = math.max(s.kMin * 6, 0.85)
	s.view = { cx = X0 + s.W / 2, cz = Z0 + s.H / 2, k = math.clamp(winW / 2200, s.kMin, s.kMax) } -- (opens ~2,200 studs across)
	local canvas = frame(window, { Name = "Canvas", Size = UDim2.fromOffset(1, 1), ZIndex = 1 })
	s.canvas = canvas
	s.layers = MapLayers.new(canvas)
	local roadLayer = frame(canvas, { Name = "RoadNames", Size = UDim2.fromScale(1, 1), ZIndex = 30 })
	-- (MAP NAMES 2026-11-24: room for every street name of the new land at the nearest zoom (the old 400 would cut the
	-- shortest streets everywhere, Downtown's among them); `view` = the window, for the new names' cap per window)
	s.roads = MapRoadNames.new(roadLayer, s.X0, s.Z0, s.W, s.H, { phone = P, z = 1, maxLabels = 1200, view = { winW, winH } })
	s.marks = frame(canvas, { Name = "Marks", Size = UDim2.fromScale(1, 1), ZIndex = 40 })
	s.dyn = frame(canvas, { Name = "Live", Size = UDim2.fromScale(1, 1), ZIndex = 60 })
	s.arrow = Minimap.navArrow(s.dyn, if P then 19 else 23)
	-- your parked car (on foot): its own square, a place you can tap (round 4)
	local carD = if P then 9 else 10
	local carDot = frame(s.dyn, {
		Name = "ParkedCar", BackgroundTransparency = 0, BackgroundColor3 = C.white, Size = UDim2.fromOffset(carD, carD),
		AnchorPoint = Vector2.new(0.5, 0.5), Visible = false, ZIndex = 62,
	})
	corner(carDot, 2)
	local carStroke = stroke(carDot, C.charcoal, 1.5)
	carStroke.BorderStrokePosition = Enum.BorderStrokePosition.Center
	s.parkedItem = { id = "parked", pos = Vector3.zero, d = carD + 6, dot = carDot, exact = true }
	-- the input surface: over the map, under the buttons
	local surface = new("TextButton", {
		Name = "Surface", Text = "", AutoButtonColor = false, BackgroundTransparency = 1, BorderSizePixel = 0,
		Size = UDim2.fromScale(1, 1), ZIndex = 65, Selectable = false,
	}, window)
	s.surface = surface
	s.overlay = frame(window, { Name = "Overlay", Size = UDim2.fromScale(1, 1), ZIndex = 70 })
	local shade = frame(window, { Name = "Shade", BackgroundTransparency = 0, BackgroundColor3 = C.black, Size = UDim2.new(1, 0, 0, 10), ZIndex = 72 })
	new("UIGradient", { Rotation = 90, Transparency = NumberSequence.new(0.5, 1) }, shade)
	-- the gamepad's cross (where A puts the waypoint when the virtual cursor is off)
	local cross = frame(window, { Name = "Cross", Size = UDim2.fromOffset(22, 22), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), ZIndex = 74, Visible = false })
	for _, rot in { 0, 90 } do
		local b = frame(cross, { BackgroundTransparency = 0, BackgroundColor3 = C.silver, Size = UDim2.fromOffset(22, 2), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Rotation = rot, ZIndex = 74 })
		local st = stroke(b, C.charcoal, 1)
		st.BorderStrokePosition = Enum.BorderStrokePosition.Center
	end
	s.cross = cross
	-- zoom / re-centre buttons, bottom right of the window
	local bd = ui:_t(if P then 34 else 38)
	local col = frame(window, {
		Name = "Controls", Size = UDim2.fromOffset(bd, bd * 3 + 16), AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, -(if P then 8 else 12), 1, -(if P then 8 else 12)), ZIndex = 76,
	})
	s.controlsW, s.controlsH = bd + (if P then 8 else 12), bd * 3 + 16 + (if P then 8 else 12)
	UIKit.list(col, "y", 8, Enum.HorizontalAlignment.Center)
	local function drawPlus(b: Instance, d: number)
		local t = math.max(2, math.floor(d * 0.08))
		for _, rot in { 0, 90 } do
			local bar = frame(b, { BackgroundTransparency = 0, BackgroundColor3 = C.silver, Size = UDim2.fromOffset(math.floor(d * 0.42), t), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Rotation = rot })
			corner(bar, "full")
			bar:SetAttribute("Icon", true)
		end
	end
	local function drawMinus(b: Instance, d: number)
		local t = math.max(2, math.floor(d * 0.08))
		local bar = frame(b, { BackgroundTransparency = 0, BackgroundColor3 = C.silver, Size = UDim2.fromOffset(math.floor(d * 0.42), t), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5) })
		corner(bar, "full")
		bar:SetAttribute("Icon", true)
	end
	local zin = roundButton(col, bd, "ZoomIn", drawPlus, function()
		zoomAt(ZOOM_STEP, s.winW / 2, s.winH / 2)
	end)
	zin.LayoutOrder = 1
	local zout = roundButton(col, bd, "ZoomOut", drawMinus, function()
		zoomAt(1 / ZOOM_STEP, s.winW / 2, s.winH / 2)
	end)
	zout.LayoutOrder = 2
	local home = roundButton(col, bd, "Recentre", function(b, d)
		MapIcons.draw("nav", b, math.floor(d * 0.5), C.silver)
	end, function()
		local here = s.here or pose()
		s.view.cx, s.view.cz = here.X, here.Z
		applyView()
	end)
	home.LayoutOrder = 3
	for _, b in { zin, zout, home } do
		table.insert(s.buttons, b)
	end

	-- sizes (HUD units): coloured markers, the active objective; grey places / markers x QUIET
	s.dM = if P then 19 else 22
	s.dT = if P then 22 else 26
	s.dQ = math.floor(s.dM * MinimapPOI.QUIET + 0.5)
	-- districts: names only (UI/MinimapPOI.DISTRICTS); the places: UI/MinimapPOI.PLACES (upsertPlace)
	local nameSize = if P then 10 else 12
	s.placeById = {}
	for _, p in MinimapPOI.PLACES do
		upsertPlace(p)
	end
	for order, d in MinimapPOI.DISTRICTS do
		-- (MAP NAMES 2026-11-24, contract M4: a ranked word from its rank's zoom, at its rank's size, after the higher ranks;
		-- a word made from a place's data only while that place stands; the rows without a rank exactly as before)
		local rk = MinimapPOI.rankOf(d)
		local at = if d.place and not MinimapPOI.standing(d.place) then nil else MinimapPOI.anchorOf(d)
		if at then
			if not d.icon then
				local nameSize = if rk then math.floor(nameSize * rk.size * 2 + 0.5) / 2 else nameSize
				local w = MinimapPOI.nameLabel(s.marks, d.label, nameSize, canvasPos(at.X, at.Z), 10)
				-- (its own background: the soft highlight behind the letters while hovered / pressed; none at rest)
				w.BackgroundColor3 = C.silver
				w.BackgroundTransparency = 1
				w.Size = UDim2.fromOffset(0, math.ceil(nameSize * 1.3) + 6)
				corner(w, 6)
				new("UIPadding", { PaddingLeft = UDim.new(0, 7), PaddingRight = UDim.new(0, 7), PaddingTop = UDim.new(0, 3), PaddingBottom = UDim.new(0, 3) }, w)
				local tb = TextService:GetTextSize(d.label, nameSize, F.display, Vector2.new(1000, 100))
				local it = { id = d.id, pos = at, word = w, half = math.max(16, tb.X / 2) + 3, hh = math.ceil(nameSize * 1.3) / 2 + 1, exact = false }
				it.minK, it.ranked, it.order = if rk then rk.k else 0, rk ~= nil, (if rk then rk.order * 10000 else 0) + order
				makeHit(w, tb.X + 16, math.ceil(nameSize * 1.3) + 10, it)
				table.insert(s.names, it)
			end
		end
	end
	table.sort(s.names, function(a: any, b: any): boolean -- (MAP NAMES 2026-11-24: the unranked rows first, as listed; then by rank)
		return a.order < b.order
	end)
	makeHit(carDot, carD + 16, carD + 16, s.parkedItem)
	for id in MapMarkers.all() do
		upsertMarker(id)
	end
	table.insert(s.conns, MapMarkers.Changed:Connect(upsertMarker))
	table.insert(s.conns, MinimapPOI.LitChanged:Connect(function()
		if not S then
			return
		end
		local placesMoved = false
		for _, p in MinimapPOI.PLACES do
			if upsertPlace(p) then
				placesMoved = true
			end
		end
		for id in MapMarkers.all() do
			upsertMarker(id)
		end
		if placesMoved and S.view and S.view.k then
			placeNames() -- (a name gives way to a place's badge, and back)
			S.roadsDirtyAt = os.clock()
		end
	end))

	-- input ---------------------------------------------------------------------------------------------------
	local press: any = nil -- { input, start = Vector2, t, moved }
	local touches: { [InputObject]: Vector2 } = {}
	local pinch: any = nil -- { dist, mid = Vector2 }
	local function pan(dxScreen: number, dzScreen: number)
		s.view.cx -= dxScreen / s.scale / s.kx
		s.view.cz -= dzScreen / s.scale / s.kz
		applyView()
	end
	-- the place under a press shrinks (round 4); a drag lets it go again; a quick release pops it (tap)
	local function pressOn(input: InputObject)
		local px, pz = local2(input.Position)
		local it = hitAt(px, pz)
		s.pressed = it
		if it then
			look(it, "press")
		end
	end
	local function pressOff()
		local it = s.pressed
		s.pressed = nil
		if it and it.fx == "press" then
			look(it, if s.hover == it then "hover" else "rest")
		end
	end
	table.insert(s.conns, surface.InputBegan:Connect(function(input: InputObject)
		if GamepadService.GamepadCursorEnabled then
			return -- (the virtual cursor's A is handled in the key binding)
		end
		local t = input.UserInputType
		if t == Enum.UserInputType.MouseButton1 then
			press = { input = input, start = Vector2.new(input.Position.X, input.Position.Y), last = Vector2.new(input.Position.X, input.Position.Y), t = os.clock(), moved = false }
			pressOn(input)
		elseif t == Enum.UserInputType.Touch then
			setHover(nil) -- (a finger: no hover left over from a mouse)
			local p = Vector2.new(input.Position.X, input.Position.Y)
			touches[input] = p
			local n = 0
			for _ in touches do
				n += 1
			end
			if n == 1 then
				press = { input = input, start = p, last = p, t = os.clock(), moved = false }
				pressOn(input)
			else
				press = nil
				pinch = nil
				pressOff()
			end
		end
	end))
	table.insert(s.conns, surface.MouseLeave:Connect(function()
		setHover(nil)
	end))
	table.insert(s.conns, surface.InputChanged:Connect(function(input: InputObject)
		if input.UserInputType == Enum.UserInputType.MouseWheel then
			local px, pz = local2(input.Position)
			zoomAt(if input.Position.Z > 0 then ZOOM_STEP else 1 / ZOOM_STEP, px, pz)
		end
	end))
	table.insert(s.conns, UserInputService.InputChanged:Connect(function(input: InputObject)
		if not opened then
			return
		end
		local t = input.UserInputType
		if t == Enum.UserInputType.MouseMovement and press and press.input.UserInputType == Enum.UserInputType.MouseButton1 then
			local p = Vector2.new(input.Position.X, input.Position.Y)
			if (p - press.start).Magnitude > TAP_PX and not press.moved then
				press.moved = true
				pressOff()
			end
			local d = p - press.last
			press.last = p
			if press.moved then
				pan(d.X, d.Y)
			end
		elseif t == Enum.UserInputType.MouseMovement and UserInputService.MouseEnabled and not GamepadService.GamepadCursorEnabled then
			-- hover (a mouse: PC, a tablet with one): the place under it grows and brightens; none while over the zoom /
			-- re-centre buttons (touch has no hover)
			local px, pz = local2(input.Position)
			local over: any = nil
			if px >= 0 and pz >= 0 and px <= s.winW and pz <= s.winH then
				over = hitAt(px, pz)
				for _, b in s.buttons do
					if b.Visible and b:GetAttribute("Hover") == true then
						over = nil
						break
					end
				end
			end
			setHover(over)
		elseif t == Enum.UserInputType.Touch and touches[input] then
			local p = Vector2.new(input.Position.X, input.Position.Y)
			local old = touches[input]
			touches[input] = p
			local list = {}
			for _, q in touches do
				table.insert(list, q)
			end
			if #list == 1 then
				if press and press.input == input then
					if (p - press.start).Magnitude > TAP_PX and not press.moved then
						press.moved = true
						pressOff()
					end
					if press.moved then
						pan(p.X - old.X, p.Y - old.Y)
					end
				end
			elseif #list >= 2 then
				local a, b = list[1], list[2]
				local mid = (a + b) / 2
				local dist = (a - b).Magnitude
				if pinch and pinch.dist > 1 then
					local px, pz = local2(mid)
					zoomAt(dist / pinch.dist, px, pz)
					pan(mid.X - pinch.mid.X, mid.Y - pinch.mid.Y)
				end
				pinch = { dist = dist, mid = mid }
			end
		elseif t == Enum.UserInputType.Gamepad1 and input.KeyCode == Enum.KeyCode.Thumbstick2 then
			local v = Vector2.new(input.Position.X, input.Position.Y) -- (stick up = +Y: the view goes north)
			stick = if v.Magnitude < 0.18 then Vector2.zero else v
		end
	end))
	table.insert(s.conns, UserInputService.InputEnded:Connect(function(input: InputObject)
		local t = input.UserInputType
		if t == Enum.UserInputType.Touch then
			touches[input] = nil
			pinch = nil
		end
		if press and press.input == input then
			local quick = os.clock() - press.t < TAP_TIME
			local held = s.pressed
			s.pressed = nil
			if opened and not press.moved and quick then
				local px, pz = local2(input.Position)
				if px >= 0 and pz >= 0 and px <= s.winW and pz <= s.winH then
					tap(px, pz) -- (the place under the release pops)
				end
			end
			if held and held.fx == "press" then
				look(held, if s.hover == held then "hover" else "rest") -- (released off it, or too late for a tap)
			end
			press = nil
		elseif t == Enum.UserInputType.MouseButton1 then
			press = nil
			pressOff()
		end
	end))
	-- a tap OUTSIDE the panel closes (taps on it never do)
	table.insert(s.conns, dim.Activated:Connect(function(input: InputObject?)
		if input and input.Position then
			for _, g in playerGui:GetGuiObjectsAtPosition(input.Position.X, input.Position.Y) do
				if g == panel or g:IsDescendantOf(panel) then
					return
				end
			end
		end
		WorldMap.close()
	end))
	-- the virtual cursor turned on / off while the map is open (its own toggles, a console's, ours)
	table.insert(s.conns, GamepadService:GetPropertyChangedSignal("GamepadCursorEnabled"):Connect(function()
		if not opened or S ~= s then
			return
		end
		if GamepadService.GamepadCursorEnabled then
			cursorLook(true)
			if os.clock() - (s.cursorMine or -math.huge) > 0.5 then
				task.defer(startCursor) -- (turned on by someone else: onto the map)
			end
		else
			cursorLook(false)
		end
		-- PanelHost's watcher (connected before this one) frees UI.modal when the cursor goes off with no panel
		-- open; the map is still open, so the HUD's keys keep resting
		local u = getUI()
		if u and not u.modal then
			u.modal = true
			modalByMap = true
		end
	end))
	-- the screen changed size (a phone turned, a window resized): build again at the same view
	table.insert(s.conns, gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		if S == s and (gui.AbsoluteSize - s.rootSize).Magnitude > 2 then
			local view = s.view
			local was = opened
			destroyScreen()
			if was then
				opened = false
				WorldMap.open(view)
			end
		end
	end))
end

---------------------------------------------------------------------------------------------------------------------
-- Open / close
---------------------------------------------------------------------------------------------------------------------
local function step(dt: number)
	if not opened or not S then
		return
	end
	if not allowed() then
		WorldMap.close()
		return
	end
	local ui = getUI()
	local pad = ui and ui.input == "Gamepad"
	local showCross = pad == true and not S.cursorOn
	if S.cross.Visible ~= showCross then
		S.cross.Visible = showCross
	end
	if stick.Magnitude > 0 then
		S.view.cx += stick.X * PAD_PAN * S.winW / S.view.k * dt
		S.view.cz -= stick.Y * PAD_PAN * S.winH / S.view.k * dt
		applyView()
	end
	if zoomHeld ~= 0 then
		zoomAt(PAD_ZOOM ^ (zoomHeld * dt), S.winW / 2, S.winH / 2)
	end
	if S.pending then
		local v = S.view
		local hw, hh = S.winW / 2 / v.k, S.winH / 2 / v.k
		S.pending = S.layers:show(v.cx - hw - 80, v.cz - hh - 80, v.cx + hw + 80, v.cz + hh + 80, 4)
	end
	local now = os.clock()
	if S.roadsDirtyAt and now - S.roadsDirtyAt >= ROADS_SETTLE then
		placeRoads()
	end
	if now - (S.liveAt or 0) >= 0.1 then
		S.liveAt = now
		refreshLive()
	end
	if S.edgesDirty then
		placeEdges()
	end
end

local function bindKeys(on: boolean)
	if on then
		ContextActionService:BindActionAtPriority(ACTION_OPEN, function(_, state: Enum.UserInputState, input: InputObject)
			local kc = input.KeyCode
			if kc == Enum.KeyCode.ButtonL1 or kc == Enum.KeyCode.ButtonR1 then
				if state == Enum.UserInputState.Begin then
					zoomHeld = if kc == Enum.KeyCode.ButtonR1 then 1 else -1
				elseif state == Enum.UserInputState.End or state == Enum.UserInputState.Cancel then
					zoomHeld = 0
				end
				return Enum.ContextActionResult.Sink
			end
			if state ~= Enum.UserInputState.Begin then
				return Enum.ContextActionResult.Sink
			end
			if kc == Enum.KeyCode.ButtonA then
				if S then
					if GamepadService.GamepadCursorEnabled then
						return cursorClick()
					end
					tap(S.winW / 2, S.winH / 2) -- the cross
				end
			elseif kc == Enum.KeyCode.DPadDown then
				if GamepadService.GamepadCursorEnabled then
					stopCursor()
				else
					startCursor()
				end
			elseif kc == Enum.KeyCode.ButtonSelect then
				-- Select (Xbox View) is a console's own cursor toggle: act only if nothing changed a beat later
				local was = GamepadService.GamepadCursorEnabled
				task.delay(0.15, function()
					if opened and S and GamepadService.GamepadCursorEnabled == was then
						if was then
							stopCursor()
						else
							startCursor()
						end
					end
				end)
			else
				WorldMap.close() -- B, Esc, D-pad right
			end
			return Enum.ContextActionResult.Sink
		end, false, Enum.ContextActionPriority.High.Value + 90, Enum.KeyCode.ButtonB, Enum.KeyCode.ButtonA, Enum.KeyCode.Escape,
			WorldMap.PAD, Enum.KeyCode.ButtonL1, Enum.KeyCode.ButtonR1, Enum.KeyCode.DPadDown, Enum.KeyCode.ButtonSelect)
	else
		ContextActionService:UnbindAction(ACTION_OPEN)
		zoomHeld = 0
		stick = Vector2.zero
	end
end

function WorldMap.isOpen(): boolean
	return opened
end

function WorldMap.open(view: any?)
	if opened or not allowed() then
		if not opened and view == nil then
			whyNot()
		end
		return
	end
	local ui = getUI()
	if S and (S.phone ~= (ui.phone == true) or S.minT ~= ui.minT or math.abs(S.scale - math.max(0.01, ui.scale or 1)) > 1e-3) then
		destroyScreen()
	end
	if not S then
		build(ui)
	end
	opened = true
	if view then
		S.view.cx, S.view.cz, S.view.k = view.cx, view.cz, view.k
	else
		local here = pose()
		S.here = here
		S.view.cx, S.view.cz = here.X, here.Z
	end
	applyView()
	placeRoads()
	refreshLive()
	placeEdges()
	S.dimGui.Enabled = true
	S.gui.Enabled = true
	if WorldMap.debugParent then
		return -- (a preview: no keys, no frame loop)
	end
	if not ui.modal then
		ui.modal = true -- the HUD's keys rest while the map is open (UIController._onKey)
		modalByMap = true
	end
	bindKeys(true)
	if not renderConn then
		renderConn = RunService.RenderStepped:Connect(step)
	end
	-- a pad (the last input) or the HUD's cursor already on: the virtual cursor over the map
	S.cursorWasOn = GamepadService.GamepadCursorEnabled
	if ui.input == "Gamepad" or S.cursorWasOn then
		task.defer(startCursor)
	end
end

function WorldMap.close()
	if not opened then
		return
	end
	opened = false
	if S then
		setHover(nil)
		local held = S.pressed
		S.pressed = nil
		if held and held.fx == "press" then
			look(held, "rest")
		end
		S.dimGui.Enabled = false
		S.gui.Enabled = false
		-- the cursor goes with the map, unless it was on before it opened (the HUD's cursor)
		if GamepadService.GamepadCursorEnabled and not S.cursorWasOn then
			stopCursor()
		else
			cursorLook(false)
		end
	end
	bindKeys(false)
	if renderConn then
		renderConn:Disconnect()
		renderConn = nil
	end
	local ui = getUI()
	-- (a panel that opened over the map, and so closed it, keeps the modal state it set itself)
	local PH = panelHost()
	if modalByMap and ui and not (PH and PH.current and PH.current() ~= nil) and not GamepadService.GamepadCursorEnabled then
		ui.modal = false
	end
	modalByMap = false
	UIKit.sound("back")
end

function WorldMap.toggle()
	if opened then
		WorldMap.close()
	else
		WorldMap.open()
	end
end

function WorldMap:Start()
	-- M (keyboard) toggles; the gamepad's D-pad right opens (while open, the map's own binding closes with it)
	UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
		if input.KeyCode ~= WorldMap.KEY or processed or typing() then
			return
		end
		if opened then
			WorldMap.close()
		elseif allowed() then
			UIKit.sound("click")
			WorldMap.open()
		else
			whyNot()
		end
	end)
	ContextActionService:BindActionAtPriority(ACTION_PAD, function(_, state: Enum.UserInputState)
		if state ~= Enum.UserInputState.Begin or opened then
			return Enum.ContextActionResult.Pass
		end
		local ui = getUI()
		local hud = ui and ui.hud
		-- the POLICE picker and the radio panel use the D-pad while open
		if not allowed() or (hud and (hud.pickerOpen or (hud.radio and hud.radio.root and hud.radio.root.Visible))) then
			whyNot()
			return Enum.ContextActionResult.Pass
		end
		UIKit.sound("click")
		WorldMap.open()
		return Enum.ContextActionResult.Sink
	end, false, Enum.ContextActionPriority.Medium.Value, WorldMap.PAD)
	if typeof(player) == "Instance" then
		player:GetAttributeChangedSignal("TalkActive"):Connect(function()
			if player:GetAttribute("TalkActive") == true then
				WorldMap.close()
			end
		end)
	end
end

-- (edit-mode previews: build and show the map without the HUD around it; debugParent must be set)
function WorldMap.preview(ui: any, view: any?): any
	UI = ui
	if S then
		destroyScreen()
	end
	opened = false
	WorldMap.open(view)
	if S then
		-- every tile in view, the live layer, the edge chips
		local v = S.view
		local hw, hh = S.winW / 2 / v.k, S.winH / 2 / v.k
		S.layers:show(v.cx - hw - 80, v.cz - hh - 80, v.cx + hw + 80, v.cz + hh + 80)
		refreshLive()
		placeEdges()
	end
	return S
end

function WorldMap.debugDestroy()
	opened = false
	destroyScreen()
end

-- (code checks: the view maths without input)
WorldMap.debug = {
	state = function(): any
		return S
	end,
	zoomAt = function(f: number, px: number, pz: number)
		zoomAt(f, px, pz)
	end,
	worldAt = function(px: number, pz: number): (number, number)
		return worldAt(px, pz)
	end,
	windowAt = function(x: number, z: number): (number, number)
		return windowAt(x, z)
	end,
	apply = function()
		applyView()
	end,
	edges = function()
		placeEdges()
	end,
	roads = function()
		placeRoads()
	end,
	hitAt = function(px: number, pz: number): any?
		return hitAt(px, pz)
	end,
	tap = function(px: number, pz: number)
		tap(px, pz)
	end,
	cursorLook = function(on: boolean)
		cursorLook(on)
	end,
	cursorClick = function(): Enum.ContextActionResult
		return cursorClick()
	end,
	-- (round 4: the click feedback)
	hover = function(px: number, pz: number): any?
		local it = hitAt(px, pz)
		setHover(it)
		return it
	end,
	look = function(it: any, state: string, instant: boolean?)
		look(it, state, instant)
	end,
	activate = function(it: any)
		activate(it)
	end,
	fxScale = function(obj: GuiObject): UIScale
		return fxScale(obj)
	end,
	ripple = function(pos: Vector3, color: Color3, d: number)
		ripple(pos, color, d)
	end,
}

return WorldMap
