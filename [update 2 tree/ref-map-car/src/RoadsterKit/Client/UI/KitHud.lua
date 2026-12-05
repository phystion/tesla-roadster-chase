--!nonstrict
-- KitHud (RoadsterKit): the driving pieces of the game's HUD and nothing else, drawn with the game's own UIKit and
-- TouchControls and the game's sizes and positions (src/Client/UI/Hud.lua: gauge, buildBottom, setGauge, buildGears,
-- the speed / gauge part of step; src/Client/UI/UIController.lua: the 1280 x 720 / 844 x 390 scale, phone / tablet,
-- the input kind):
--   keyboard / gamepad: the speed dial (MPH, R N D) bottom right, FLY and BOOST rings with their key pills
--   touch: the steering pad (the flight joystick while flying), GAS / BRAKE, FLY and BOOST over them, the speed pill
--   RESPAWN (the kit's own, top left): back to the spawn (the RespawnKey setting / D-pad down / a tap)
-- No cash, police, minimap, radio, side column, popups or panels. Shown while LocalPlayer.ClientMode is "Driving"
-- and the kit setting Hud is on; a gauge whose ability is off (settings Boost / Fly) is hidden.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local UIKit = require(script.Parent:WaitForChild("UIKit"))
local TouchControls = require(script.Parent:WaitForChild("TouchControls"))
local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local KitSettings = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("KitSettings"))

local C, F = UIKit.C, UIKit.F
local new, frame, label, corner, stroke, list, pad, tween = UIKit.new, UIKit.frame, UIKit.label, UIKit.corner, UIKit.stroke, UIKit.list, UIKit.pad, UIKit.tween
local X = UIKit.X

local player = Players.LocalPlayer

local KitHud = {}

local HOLDS = { boost = "Boost", fly = "Fly" }
local WORDS = { boost = "BOOST", fly = "FLY" }
local FLY_JOY_K = 1.15 * 1.3 -- the round flight joystick's largest diameter, in steering-pad heights
local EMULATED = RunService:IsStudio()
local FOCUS_TAP = 0.35
local focusedAt = -math.huge
UserInputService.WindowFocused:Connect(function()
	focusedAt = os.clock()
end)

local DriveController: any = nil
local KitClient: any = nil
local gui: any = nil
local hud: any = nil -- the built HUD (rebuilt when the device class or the input kind changes)
local ui: any = { phone = false, scale = 1, tablet = false, tabletK = 1, input = "Keyboard", cache = {} }

function ui:_drive(method: string, ...: any): any
	local fn = DriveController and DriveController[method]
	if type(fn) == "function" then
		local ok, result = pcall(fn, ...)
		if ok then
			return result
		end
	end
	return nil
end

function ui:_put(obj: any, prop: string, value: any)
	local c = self.cache[obj]
	if not c then
		c = {}
		self.cache[obj] = c
	end
	if c[prop] ~= value then
		c[prop] = value
		obj[prop] = value
	end
end

local function classify(t: Enum.UserInputType?): string?
	if t == nil then
		return nil
	end
	local n = t.Name
	if n:find("Gamepad") then
		return "Gamepad"
	elseif t == Enum.UserInputType.Touch then
		return "Touch"
	elseif t == Enum.UserInputType.Keyboard or n:find("Mouse") then
		return "Keyboard"
	end
	return nil
end

local function touchFirst(): boolean
	return UserInputService.TouchEnabled and (not UserInputService.KeyboardEnabled or RunService:IsStudio())
end

local function num(v: any): number
	return if type(v) == "number" then v else 0
end

---------------------------------------------------------------------------------------------
-- Build (Hud:gauge, Hud:buildGears, Hud:buildBottom)
---------------------------------------------------------------------------------------------
local function kick(scale: any, k: number)
	scale.Scale = k
	tween(scale, 0.18, { Scale = 1 }, Enum.EasingStyle.Back)
end

local function glyphSlot(parent: Instance, action: string, h: number, order: number): any
	local f = frame(parent, { Name = "Glyph_" .. action, Size = UDim2.fromOffset(0, h), AutomaticSize = X, LayoutOrder = order })
	list(f, "x", math.max(3, math.floor(h * 0.15)))
	UIKit.fillGlyph(f, action, h, ui.input)
	return f
end

local function gauge(parent: Instance, kind: string, touch: boolean, coreD: number, right: number, bottom: number): any
	local P = ui.phone
	local T = if touch and (ui.tabletK or 1) > 1 then 1.3 else 1
	local ringD = if touch then coreD + math.floor((if P then 14 else 16) * T) else coreD
	local tickH = math.floor((if P then 6 else 8) * T)
	local rowH = if touch then 0 else (if P then 20 else 24)
	local pillW = if kind == "fly" then (if P then 100 else 118) else (if P then 72 else 84)
	local w = if touch then ringD else math.max(ringD, pillW)
	local root = frame(parent, {
		Name = WORDS[kind], AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -right, 1, -bottom),
		Size = UDim2.fromOffset(w, ringD + (if touch then 0 else rowH + 6)),
	})
	local scale = new("UIScale", nil, root)
	local centre = UDim2.new(0.5, 0, 0, ringD / 2)
	local _, ticks = UIKit.tickRing(root, ringD, 24, 3, tickH, centre)
	local cd = if touch then coreD else ringD - 2 * (tickH + 4)
	local core: any = new("TextButton", {
		Name = "Core", Text = "", AutoButtonColor = false, Selectable = false, BorderSizePixel = 0,
		BackgroundColor3 = C.panel, BackgroundTransparency = 0.2, Size = UDim2.fromOffset(cd, cd),
		AnchorPoint = Vector2.new(0.5, 0.5), Position = centre,
	}, root)
	corner(core, "full")
	local coreStroke = stroke(core, C.hair, 1.5)
	local isz = math.floor(cd * (if touch then 0.36 else 0.46))
	local ipos = UDim2.new(0.5, 0, 0.5, if touch then -math.floor(cd * 0.12) else 0)
	local icon = if kind == "boost" then UIKit.boostIcon(core, isz, C.silver, ipos) else UIKit.flyIcon(core, isz, C.silver, ipos)
	local function press(down: boolean)
		ui:_drive("setHold", HOLDS[kind], down)
	end
	local secs = label(core, "", if touch then math.floor((if P then 17 else 19) * T) else (if P then 13 else 16), F.display, C.silver, {
		TextXAlignment = UIKit.CENTER, Visible = false, Size = UDim2.new(1, 0, 0, math.floor(24 * T)), AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 0, 0.5, if touch then -math.floor(cd * 0.08) else 0),
	})
	local word
	if touch then
		local ws = TouchControls.wordSize(ringD)
		word = label(core, WORDS[kind], ws, F.display, C.white, {
			TextXAlignment = UIKit.CENTER, Size = UDim2.new(1, 0, 0, ws + 4), AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 0, 0.5, math.floor(cd * 0.25)),
			TextTransparency = TouchControls.WORD_TRANSPARENCY,
		})
		-- the press follows its own touch: released when THAT touch ends anywhere, or the window loses focus
		local holding: InputObject? = nil
		local heldAt = 0
		local watch: { RBXScriptConnection } = {}
		local function release()
			for _, cn in watch do
				cn:Disconnect()
			end
			table.clear(watch)
			if holding then
				holding = nil
				press(false)
			end
		end
		local function ends(input: InputObject): boolean
			local h = holding
			return h ~= nil and (input == h or input.UserInputType == Enum.UserInputType.MouseButton1 and h.UserInputType == Enum.UserInputType.MouseButton1)
		end
		local function pointer(input: InputObject): boolean
			return input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1
		end
		core.InputBegan:Connect(function(input: InputObject)
			if pointer(input) then
				holding = input
				heldAt = os.clock()
				press(true)
				kick(scale, 0.94)
				if #watch == 0 then
					table.insert(watch, UserInputService.InputEnded:Connect(function(i: InputObject)
						if ends(i) then
							release()
						end
					end))
					table.insert(watch, UserInputService.WindowFocusReleased:Connect(release))
					if EMULATED then
						table.insert(watch, UserInputService.InputBegan:Connect(function(i: InputObject)
							if holding and i ~= holding and pointer(i) then
								release()
							end
						end))
					end
					table.insert(watch, RunService.Heartbeat:Connect(function()
						local h = holding
						if not h or h.UserInputState == Enum.UserInputState.End or h.UserInputState == Enum.UserInputState.Cancel or not core:IsDescendantOf(game)
							or (EMULATED and heldAt - focusedAt < FOCUS_TAP and os.clock() - heldAt > 0.12) then
							release()
						end
					end))
				end
			end
		end)
		core.InputEnded:Connect(function(input: InputObject)
			if ends(input) then
				release()
			end
		end)
	else
		local pill = frame(root, {
			Name = "Key", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.5, 1), AutomaticSize = X,
			Size = UDim2.fromOffset(0, rowH), BackgroundTransparency = 0.3, BackgroundColor3 = C.charcoal,
		})
		corner(pill, "full")
		pad(pill, 4, 10)
		list(pill, "x", 6)
		pill:SetAttribute("AllowKeyChips", true) -- PC: [SHIFT] BOOST / [SPACE] FLY
		glyphSlot(pill, kind, rowH - 6, 1)
		word = label(pill, WORDS[kind], if P then 9 else 10, F.display, C.silver, { AutomaticSize = X, Size = UDim2.fromScale(0, 1), LayoutOrder = 2 })
		core.MouseButton1Down:Connect(function()
			press(true)
		end)
		core.MouseButton1Up:Connect(function()
			press(false)
		end)
		core.MouseLeave:Connect(function()
			press(false)
		end)
	end
	return { root = root, width = w, height = root.Size.Y.Offset, scale = scale, ticks = ticks, core = core, coreStroke = coreStroke, icon = icon, secs = secs, word = word, touch = touch }
end

local function buildGears(h: any, parent: Instance, size: number)
	list(parent, "x", math.max(3, math.floor(size * 0.3)), Enum.HorizontalAlignment.Center, Enum.VerticalAlignment.Center)
	h.gearCells = {}
	local names = { [-1] = "R", [0] = "N", [1] = "D" } -- single-speed
	for g = -1, 1 do
		local l = label(parent, names[g], size, F.display, C.dim, {
			Name = "Gear" .. g, AutomaticSize = X, Size = UDim2.new(0, 0, 1, 0), LayoutOrder = g + 2, TextXAlignment = UIKit.CENTER,
			TextStrokeColor3 = C.charcoal, TextStrokeTransparency = 1,
		})
		h.gearCells[g] = { label = l, scale = new("UIScale", nil, l) }
	end
	h.gearShown = nil
end

local function setGear(h: any, gear: number)
	gear = math.clamp(gear, -1, 1)
	if not h.gearCells or h.gearShown == gear then
		return
	end
	h.gearShown = gear
	for g, c in h.gearCells do
		local on = g == gear
		c.label.TextColor3 = if on then (if g == -1 then C.red else C.cyan) else C.dim
		c.label.TextStrokeTransparency = if on then 0.6 else 1
		if on then
			c.scale.Scale = 1.5
			tween(c.scale, 0.25, { Scale = 1.2 }, Enum.EasingStyle.Back)
		else
			c.scale.Scale = 1
		end
	end
end

local function setGauge(g: any, frac: number, mode: string, secs: number?)
	local count = #g.ticks
	local lit = if mode == "ready" then count else math.max(if mode == "charging" then 0 else 1, math.floor(frac * count + 1e-6))
	local key = mode .. lit
	if g.key ~= key then
		local modeChanged = g.mode ~= mode
		g.key, g.mode = key, mode
		local on = if mode == "ready" or mode == "active" or mode == "partial" then C.cyan elseif mode == "charging" then C.silver else C.dim
		for i, t in g.ticks do
			t.BackgroundColor3 = if i <= lit then on else C.hair
		end
		if modeChanged then
			local active = mode == "active"
			g.core.BackgroundColor3 = if active then C.cyan else C.panel
			g.core.BackgroundTransparency = if active then 0.1 elseif mode == "off" then 0.5 else 0.2
			local usable = mode == "ready" or mode == "partial"
			g.coreStroke.Color = if usable or active then C.cyan else C.hair
			g.coreStroke.Thickness = if mode == "ready" then 2 else 1.5
			g.icon.Visible = mode ~= "charging"
			g.secs.Visible = mode == "charging"
			UIKit.tint(g.icon, if active then C.charcoal elseif usable then C.cyan else C.dim)
			if g.touch then
				g.word.TextColor3 = if active then C.charcoal elseif usable then C.white else C.muted
				g.word.TextTransparency = if usable and not active then TouchControls.WORD_TRANSPARENCY else 0
			else
				g.word.TextColor3 = if usable or active then C.silver else C.muted
			end
		end
	end
	if mode == "charging" and secs then
		ui:_put(g.secs, "Text", if secs >= 9.95 then string.format("%d", math.ceil(secs)) else string.format("%.1f", secs))
	end
end

-- RESPAWN (the kit's own): a small pill top left: the car icon, the word, the key
local function buildRespawn(h: any, root: Instance)
	local P = ui.phone
	local T = if ui.input == "Touch" then (ui.tabletK or 1) else 1
	local H = math.floor((if P then 30 else 34) * (if T > 1 then 1.3 else 1))
	local btn: any = new("TextButton", {
		Name = "Respawn", Text = "", AutoButtonColor = false, Selectable = false, BorderSizePixel = 0,
		BackgroundColor3 = C.panel, BackgroundTransparency = 0.25, AutomaticSize = X, Size = UDim2.fromOffset(0, H),
		Position = UDim2.fromOffset(h.m, if P then 20 else 14),
	}, root)
	corner(btn, "full")
	stroke(btn, C.hair, 1.5)
	pad(btn, math.floor(H * 0.4), math.floor(H * 0.4))
	list(btn, "x", math.floor(H * 0.25), nil, Enum.VerticalAlignment.Center)
	local ic = frame(btn, { Size = UDim2.fromOffset(math.floor(H * 0.7), H), LayoutOrder = 1 })
	UIKit.carIcon(ic, math.floor(H * 0.62), C.silver)
	label(btn, "RESPAWN", math.floor(H * 0.34), F.display, C.silver, { AutomaticSize = X, Size = UDim2.fromScale(0, 1), LayoutOrder = 2 })
	if ui.input == "Keyboard" then
		local slot = frame(btn, { Size = UDim2.fromOffset(0, H), AutomaticSize = X, LayoutOrder = 3 })
		list(slot, "x", 3, nil, Enum.VerticalAlignment.Center)
		local kc = if KitClient and KitClient.respawnKey then KitClient.respawnKey() else Enum.KeyCode.R
		UIKit.keycap(slot, string.upper(kc.Name), math.floor(H * 0.6), 1)
	elseif ui.input == "Gamepad" then
		local slot = frame(btn, { Size = UDim2.fromOffset(0, H), AutomaticSize = X, LayoutOrder = 3 })
		list(slot, "x", 3, nil, Enum.VerticalAlignment.Center)
		UIKit.padImage(slot, Enum.KeyCode.DPadDown, math.floor(H * 0.7), 1)
	end
	btn.Activated:Connect(function()
		if KitClient and KitClient.respawn then
			KitClient.respawn()
		end
	end)
	h.respawn = btn
end

local function build()
	local P = ui.phone
	local root = frame(gui, { Name = "Root", Size = UDim2.fromOffset(ui.width, ui.height) })
	new("UIScale", { Scale = ui.scale }, root)
	local h: any = { root = root, gauges = {}, m = if P then 12 else 20 }
	h.mR = if P then 4 else h.m
	local m = h.m
	buildRespawn(h, root)
	if ui.input == "Touch" then
		local mR = h.mR
		local T = ui.tabletK or 1
		local TB = if T > 1 then 1.3 else 1
		local fc = math.floor((if P then 84 else 92) * TB)
		local fly = gauge(root, "fly", true, fc, 0, 0)
		local boost = gauge(root, "boost", true, fc, 0, 0)
		local tc = TouchControls.new(ui, root, m, { padBottom = m, mR = mR, ring = boost.width })
		h.touch = tc
		local gapV, gapH = math.floor(10 * T), math.floor(10 * T)
		local pg = math.floor(10 * T)
		-- BOOST: centred over the GAS pedal (right-most), just above its top
		local boostRight = math.max(mR, mR + (tc.pedalW - boost.width) / 2)
		local boostBottom = m + tc.gasH + gapV
		boost.root.Position = UDim2.new(1, -boostRight, 1, -boostBottom)
		h.gauges = { boost = boost, fly = fly }
		-- FLY: just above BRAKE's top, right beside BOOST
		local brakeW = tc.clusterW - tc.pedalW - pg
		local fy = m + tc.brakeH + gapV
		local fx = boostRight + boost.width + gapH
		local overlapsBoostY = fy < boostBottom + boost.height and fy + fly.height > boostBottom
		if not overlapsBoostY then
			fx = mR + tc.pedalW + pg + (brakeW - fly.width) / 2
		end
		fly.root.Position = UDim2.new(1, -fx, 1, -fy)
		-- Compact speed readout, bottom centre (tablets: just left of the pedals).
		local sp: any = frame(root, {
			Name = "Speed", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -(if P then 6 else 10)),
			AutomaticSize = X, Size = UDim2.fromOffset(0, math.floor((if P then 34 else 40) * T)), BackgroundTransparency = 0.35, BackgroundColor3 = C.charcoal,
		})
		corner(sp, "full")
		if ui.tablet then
			sp.AnchorPoint = Vector2.new(1, 1)
			sp.Position = UDim2.new(1, -(mR + tc.clusterW + math.floor(16 * T)), 1, -10)
		end
		pad(sp, 14, 14)
		list(sp, "x", 6, nil, Enum.VerticalAlignment.Center)
		h.speedLabel = label(sp, "0", math.floor((if P then 22 else 26) * T), F.display, C.silver, { AutomaticSize = X, Size = UDim2.fromScale(0, 1), LayoutOrder = 1 })
		label(sp, "MPH", math.floor((if P then 9 else 10) * T), F.label, C.muted, { AutomaticSize = X, Size = UDim2.fromScale(0, 1), LayoutOrder = 2 })
		local strip = frame(sp, { Name = "Gears", AutomaticSize = X, Size = UDim2.fromScale(0, 1), LayoutOrder = 3 })
		buildGears(h, strip, math.floor((if P then 12 else 14) * T))
	else
		local D = if P then 112 else 150
		local dial = frame(root, { Name = "Speedometer", AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -h.mR, 1, -m), Size = UDim2.fromOffset(D, D) })
		local disc = UIKit.circle(dial, D - 6, { BackgroundTransparency = 0.35, BackgroundColor3 = C.charcoal })
		disc.ZIndex = 0
		local _, ticks = UIKit.tickRing(dial, D, 36, if P then 3 else 4, if P then 8 else 11, nil, -135, 135)
		h.dialTicks = ticks
		h.speedLabel = label(dial, "0", if P then 30 else 42, F.display, C.silver, { TextXAlignment = UIKit.CENTER, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.5, -4), Size = UDim2.new(1, 0, 0, if P then 34 else 48) })
		label(dial, "MPH", if P then 9 else 11, F.label, C.muted, { TextXAlignment = UIKit.CENTER, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0.5, if P then 14 else 20), Size = UDim2.new(1, 0, 0, 14) })
		local strip = frame(dial, {
			Name = "Gears", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, if P then -6 else -10),
			AutomaticSize = X, Size = UDim2.fromOffset(0, if P then 16 else 20),
		})
		buildGears(h, strip, if P then 12 else 15)
		local fc, bc = if P then 62 else 76, if P then 54 else 64
		local x = h.mR + D + 14
		for _, kind in { "fly", "boost" } do
			local g = gauge(root, kind, false, if kind == "fly" then fc else bc, x, m)
			h.gauges[kind] = g
			x += g.width + 6
		end
	end
	return h
end

local function destroy()
	if hud then
		if hud.touch then
			pcall(function()
				hud.touch:release()
				hud.touch:destroy()
			end)
		end
		ui:_drive("setHold", "Boost", false)
		ui:_drive("setHold", "Fly", false)
		hud.root:Destroy()
		hud = nil
	end
	ui.cache = {}
end

-- UI:_resize's rules: phone = short side under 520 px; design 844 x 390 (phone) / 1280 x 720; tablets = touch, not phone
local function measure(): boolean
	local abs = gui.AbsoluteSize
	if abs.X < 10 or abs.Y < 10 then
		return false
	end
	local phone = math.min(abs.X, abs.Y) < 520
	local design = if phone then Vector2.new(844, 390) else Vector2.new(1280, 720)
	local s = math.clamp(math.min(abs.X / design.X, abs.Y / design.Y), 0.5, 3.2)
	local okTen, ten = pcall(function()
		return game:GetService("GuiService"):IsTenFootInterface()
	end)
	if okTen and ten and not phone then
		s = math.min(3.2, s * 1.15)
	end
	local tablet = UserInputService.TouchEnabled and not phone
	local full = workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize or abs
	local shortPts = math.min(full.X, full.Y)
	UIKit.textK = if UserInputService.TouchEnabled and shortPts > 10 and shortPts < 380 then 0.88 else 1
	local changed = phone ~= ui.phone or tablet ~= ui.tablet or math.abs(s - ui.scale) > 1e-3 or abs.X ~= ui.absX or abs.Y ~= ui.absY
	ui.phone, ui.scale, ui.tablet, ui.tabletK = phone, s, tablet, if tablet then 1.5 else 1
	ui.width, ui.height, ui.absX, ui.absY = abs.X / s, abs.Y / s, abs.X, abs.Y
	return changed
end

local function setInput(kind: string?)
	if not kind then
		return
	end
	if kind == "Keyboard" and touchFirst() then
		kind = "Touch"
	end
	if kind ~= ui.input then
		ui.input = kind
		destroy()
	end
end

---------------------------------------------------------------------------------------------
-- Update (the speed / gauge / touch part of Hud:step)
---------------------------------------------------------------------------------------------
local function planFlight(h: any): number?
	local tc = h.touch
	if not tc or not tc.pad or tc.pad.AbsoluteSize.Y <= 0 then
		return nil
	end
	local padBtn = tc.pad
	local k = padBtn.AbsoluteSize.Y / tc.ph
	local sc = ui.scale or 1
	local rootPos, rootSize = h.root.AbsolutePosition, h.root.AbsoluteSize
	local c = padBtn.AbsolutePosition + padBtn.AbsoluteSize / 2
	local edge = math.max(4, h.m * 0.5) * sc
	local Dp = math.min(tc.ph * FLY_JOY_K * k, 2 * (c.X - rootPos.X - edge), 2 * (rootPos.Y + rootSize.Y - c.Y - edge))
	Dp = math.max(padBtn.AbsoluteSize.Y, Dp)
	return math.floor(Dp / k)
end

local textAt = 0
local function step()
	if not gui then
		return
	end
	local show = player:GetAttribute("ClientMode") == "Driving" and KitSettings.get("Hud") == true
	if gui.Enabled ~= show then
		gui.Enabled = show
		if not show and hud and hud.touch then
			pcall(function()
				hud.touch:release()
			end)
			ui:_drive("setHold", "Boost", false)
			ui:_drive("setHold", "Fly", false)
		end
	end
	if not show then
		return
	end
	if measure() and hud then
		destroy()
	end
	if not hud then
		if not ui.width then
			return
		end
		hud = build()
	end
	local h = hud
	local state = ui:_drive("state")
	if type(state) ~= "table" then
		state = {}
	end
	local now = os.clock()
	local textDue = now - textAt >= 0.1
	if textDue then
		textAt = now
	end
	if h.touch then
		local fl = h.touch.flight
		local want = state.flying == true or (fl == true and state.airborne == true and state.grounded ~= true)
		if want ~= (fl == true) then
			h.flyD = if want then planFlight(h) else h.flyD
			h.touch:setFlight(want, h.flyD)
		end
		if textDue then
			h.touch:setBrakeWord(num(state.forward) < 1.5)
		end
	end
	local speed = math.max(0, num(state.speed))
	if textDue then
		ui:_put(h.speedLabel, "Text", tostring(math.floor(speed * (Config.MphPerStud or 1.25) + 0.5)))
	end
	setGear(h, math.floor(num(state.gear)))
	if h.dialTicks then
		local car = ui:_drive("getCar")
		local top = (car and tonumber(car:GetAttribute("TopSpeed"))) or 120
		local count = #h.dialTicks
		local lit = math.clamp(math.floor(speed / math.max(1, top) * count + 0.5), 0, count)
		local key = lit .. (if state.boostActive then "b" else "")
		if h.dialKey ~= key then
			h.dialKey = key
			local redFrom = math.floor(count * 0.85)
			for i, tk in h.dialTicks do
				tk.BackgroundColor3 = if i > lit then C.hair elseif state.boostActive then C.cyan elseif i > redFrom then C.red else C.silver
			end
		end
	end
	for kind, active in { boost = state.boostBurning == true, fly = state.flying == true } do
		local g = h.gauges[kind]
		if g then
			ui:_put(g.root, "Visible", KitSettings.get(if kind == "boost" then "Boost" else "Fly") == true)
			local meter = math.clamp(if state[kind .. "Meter"] == nil then 1 else num(state[kind .. "Meter"]), 0, 1)
			if active then
				setGauge(g, meter, "active")
			elseif meter >= 0.999 then
				setGauge(g, 1, "ready")
			elseif meter > 0.03 then
				setGauge(g, meter, "partial")
			else
				setGauge(g, meter, "charging")
			end
		end
	end
end

function KitHud.debugState(): any
	return { built = hud ~= nil, input = ui.input, phone = ui.phone, tablet = ui.tablet, scale = ui.scale, shown = gui ~= nil and gui.Enabled }
end

function KitHud:Init() end

function KitHud:Start()
	local folder = script.Parent.Parent:WaitForChild("Controllers")
	local okD, dc = pcall(require, folder:WaitForChild("DriveController"))
	DriveController = if okD then dc else nil
	local okK, kc = pcall(require, folder:WaitForChild("KitClient"))
	KitClient = if okK then kc else nil
	ui.input = classify(UserInputService:GetLastInputType())
		or (UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled and "Touch")
		or (UserInputService.GamepadEnabled and not UserInputService.KeyboardEnabled and "Gamepad")
		or "Keyboard"
	if ui.input == "Keyboard" and touchFirst() then
		ui.input = "Touch"
	end
	gui = new("ScreenGui", { Name = "RoadsterKitHud", ResetOnSpawn = false, DisplayOrder = 50, ZIndexBehavior = Enum.ZIndexBehavior.Sibling, Enabled = false })
	gui.IgnoreGuiInset = false
	gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	gui.Parent = player:WaitForChild("PlayerGui")
	UserInputService.LastInputTypeChanged:Connect(function(t)
		setInput(classify(t))
	end)
	RunService.RenderStepped:Connect(function()
		local ok, err = pcall(step)
		if not ok then
			warn("[RoadsterKit] KitHud:", err)
		end
	end)
end

return KitHud
