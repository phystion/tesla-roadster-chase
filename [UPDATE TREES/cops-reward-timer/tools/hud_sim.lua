-- Chase HUD layout check (cops reward timer + community + crew local copy, 2026-11-06). The REAL Hud and EscapeBar from this folder's files and
-- the copy's own UIKit / TouchControls / ShopIcons (Studio's modules), built in a ScreenGui in CoreGui at each device's real size (screen px,
-- Roblox's topbar inset and buttons, the safe area, the HUD's UI scale as UIController works it out), with a NORMAL chase on (2 stars), then
-- measured in HUD units: the chase panel (the collected cash), the escape bar and the Roadster riding it, the top-right row, the minimap,
-- the columns, the air multiplier, the caught bar, the popups, Roblox's buttons and leaderboard. Any overlap fails. The minimap, the radio
-- panel and the panel host are stand-ins (nothing of theirs is measured but the minimap's box). Nothing in the place changes: the ScreenGui is
-- removed at the end, unless opts.stopAt names a device key (left on screen for a picture of the Studio window; part = "clear" removes it).
-- Edit mode, with execute_luau:
--   local HS = game:GetService("HttpService")
--   return loadstring(HS:GetAsync("http://127.0.0.1:58761/%5BUPDATE%20TREES/cops-reward-timer/tools/hud_sim.lua", true))()({})
-- opts.only = "<key>" runs one device; opts.mode = "Hard" etc. for the chase shown (default NORMAL).
local HS = game:GetService("HttpService")
local RS = game:GetService("ReplicatedStorage")
local CoreGui = game:GetService("CoreGui")
local HERE = "http://127.0.0.1:58761/%5BUPDATE%20TREES/cops-reward-timer/"
local G = getfenv()

local function fetch(rel: string): string
	return (string.gsub(HS:GetAsync(HERE .. rel, true), "\r", ""))
end

-- screen px w / h, Roblox's topbar (GetGuiInset().Y), the safe area's insets (left, right, bottom), the right edge of Roblox's own buttons
-- in the topbar (TopbarInset.Min.X, px from the screen's left), input, ten-foot, small-screen text, Roblox's leaderboard on
local DEVICES = {
	{ key = "iphone17", name = "iPhone 17 Pro (Studio's view)", w = 749, h = 381, top = 58, l = 0, r = 0, b = 0, core = 164, input = "Touch" },
	{ key = "iphone17real", name = "iPhone 17 Pro", w = 874, h = 402, top = 58, l = 62, r = 62, b = 21, core = 226, input = "Touch" },
	{ key = "iphonese", name = "iPhone SE (16:9)", w = 667, h = 375, top = 58, l = 0, r = 0, b = 0, core = 164, input = "Touch", textK = 0.88 },
	-- (a phone whose topbar band isn't free on the right: the top row stays under it, so the bar goes under it too)
	{ key = "noband", name = "iPhone 17 Pro, Roblox's buttons across the band", w = 749, h = 381, top = 58, l = 0, r = 0, b = 0, core = 164, input = "Touch", noBand = true },
	{ key = "a06", name = "Galaxy A06", w = 800, h = 360, top = 58, l = 0, r = 0, b = 0, core = 164, input = "Touch", textK = 0.88 },
	{ key = "ipad", name = "iPad 10th gen", w = 1180, h = 820, top = 58, l = 0, r = 0, b = 0, core = 164, input = "Touch", list = true },
	{ key = "tab", name = "Android tablet 16:10", w = 1280, h = 800, top = 58, l = 0, r = 0, b = 0, core = 164, input = "Touch", list = true },
	{ key = "pc", name = "PC 1920 x 1080", w = 1920, h = 1080, top = 58, l = 0, r = 0, b = 0, core = 164, input = "Keyboard", list = true },
	{ key = "pcsmall", name = "PC 1280 x 720", w = 1280, h = 720, top = 58, l = 0, r = 0, b = 0, core = 164, input = "Keyboard", list = true },
	{ key = "console", name = "Console 1080p", w = 1920, h = 1080, top = 0, l = 0, r = 0, b = 0, core = 0, input = "Gamepad", ten = true },
}

return function(opts: any?)
	opts = opts or {}
	local function clear(): boolean
		local h = _G.ClaudeHudSimHud
		_G.ClaudeHudSimHud = nil
		if h then
			pcall(h.destroy, h)
		end
		local g = CoreGui:FindFirstChild("ClaudeHudSim")
		if g then
			g:Destroy()
		end
		return g ~= nil
	end
	if opts.part == "clear" then
		return if clear() then "cleared" else "nothing to clear"
	end
	clear()
	local out, fails, passes = {}, 0, 0
	local function check(ok: any, what: string)
		if ok then
			passes += 1
		else
			fails += 1
			table.insert(out, "FAIL " .. what)
		end
	end
	local function note(s: string)
		table.insert(out, s)
	end

	local realUI = game:GetService("StarterPlayer").StarterPlayerScripts:WaitForChild("UI")
	local UIKit = require(realUI:WaitForChild("UIKit")) :: any
	local savedTextK = UIKit.textK

	-- ChaseConfig from the file (the escape marks): Studio's module may be older, and edit mode keeps a module's first source
	local CC = (function()
		local fn = assert(loadstring(fetch("src/ReplicatedStorage/Shared/ChaseConfig.lua"), "=ChaseConfig"))
		setfenv(fn, setmetatable({ script = { Parent = RS.Shared } }, { __index = G }))
		return fn()
	end)()
	local hudSrc = fetch("src/StarterPlayer/StarterPlayerScripts/UI/Hud.lua")
	local ebSrc = fetch("src/StarterPlayer/StarterPlayerScripts/UI/EscapeBar.lua")

	-- tokens: fake instances that `require` turns into a module
	local function token(name: string, mod: any?, kids: { [string]: any }?, fallback: Instance?): any
		local t: any = { Name = name, __mod = mod, kids = kids or {} }
		function t:WaitForChild(n: string): any
			local k = self.kids[n]
			if k ~= nil then
				return k
			end
			if fallback then
				return fallback:WaitForChild(n, 5)
			end
			error("sim: no " .. n .. " under " .. name)
		end
		function t:FindFirstChild(n: string): any
			local k = self.kids[n]
			if k ~= nil then
				return k
			end
			return if fallback then fallback:FindFirstChild(n) else nil
		end
		for _, k in t.kids do
			if type(k) == "table" then
				k.Parent = t
			end
		end
		return t
	end
	local function fakeRequire(x: any): any
		if type(x) == "table" and x.__mod ~= nil then
			return x.__mod
		end
		return require(x)
	end
	local function noop() end
	local function fakeSignal(): any
		return { Connect = function()
			return { Disconnect = noop }
		end }
	end
	local realUIS = game:GetService("UserInputService")
	local uisProxy = setmetatable({
		WindowFocused = fakeSignal(), WindowFocusReleased = fakeSignal(), InputBegan = fakeSignal(), InputEnded = fakeSignal(),
	}, { __index = function(_, k)
		return (realUIS :: any)[k]
	end })

	-- stand-ins: the minimap (a box of its size where the HUD puts it), the radio panel, the panel host, the result screens
	local MinimapStub = {}
	function MinimapStub.new(_ui: any, parent: Instance, size: number, pos: UDim2, anchor: Vector2): any
		local f = Instance.new("Frame")
		f.Name = "Minimap"
		f.Size = UDim2.fromOffset(size, size)
		f.Position = pos
		f.AnchorPoint = anchor
		f.BackgroundColor3 = Color3.fromRGB(18, 20, 24)
		f.BackgroundTransparency = 0.25
		f.BorderSizePixel = 0
		local c = Instance.new("UICorner")
		c.CornerRadius = UDim.new(0, 14)
		c.Parent = f
		f.Parent = parent
		return { root = f, size = size, update = noop, destroy = function()
			f:Destroy()
		end }
	end
	local RadioStub = {}
	function RadioStub.new(_ui: any, parent: Instance, order: number): any
		local f = Instance.new("Frame")
		f.Name = "RadioPanel"
		f.BackgroundTransparency = 1
		f.Size = UDim2.fromOffset(0, 0)
		f.Visible = false
		f.LayoutOrder = order
		f.Parent = parent
		return { root = f, refresh = noop, toggle = noop, togglePower = noop, setOpen = noop, destroy = function()
			f:Destroy()
		end }
	end
	local PHStub = { adopt = noop, open = noop, openDaily = noop, close = noop, cursorAt = noop, cursorOff = noop }
	local OFStub = { actions = function()
		return {}
	end, press = noop }
	local SCStub = { get = function()
		return nil
	end, set = noop }

	local gui = Instance.new("ScreenGui")
	gui.Name = "ClaudeHudSim"
	gui.IgnoreGuiInset = true
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.DisplayOrder = 100
	gui.Enabled = false
	gui.Parent = CoreGui

	local function rectStr(r: { number }): string
		return string.format("(%d,%d)-(%d,%d)", math.floor(r[1] + 0.5), math.floor(r[2] + 0.5), math.floor(r[3] + 0.5), math.floor(r[4] + 0.5))
	end
	local function overlap(a: { number }?, b: { number }?, m: number?): boolean
		if not a or not b then
			return false
		end
		local g = m or 0
		return a[1] < b[3] - g and b[1] < a[3] - g and a[2] < b[4] - g and b[2] < a[4] - g
	end
	local function union(a: { number }?, b: { number }?): { number }?
		if not a then
			return b
		end
		if not b then
			return a
		end
		return { math.min(a[1], b[1]), math.min(a[2], b[2]), math.max(a[3], b[3]), math.max(a[4], b[4]) }
	end

	local stopped = nil
	local okRun, errRun = pcall(function()
		for _, dev in DEVICES do
			if opts.only and opts.only ~= dev.key then
				continue
			end
			-- UIController's rules (_resize)
			local abs = Vector2.new(dev.w - dev.l - dev.r, dev.h - dev.top - dev.b)
			local phone = math.min(abs.X, abs.Y) < 520
			local design = if phone then Vector2.new(844, 390) else Vector2.new(1280, 720)
			local s = math.clamp(math.min(abs.X / design.X, abs.Y / design.Y), 0.5, 3.2)
			if dev.ten and not phone then
				s = math.min(3.2, s * 1.15)
			end
			local touch = dev.input == "Touch"
			local tablet = touch and not phone
			UIKit.textK = dev.textK or 1

			-- the device: the screen, Roblox's topbar (its buttons) and leaderboard drawn for the picture, the safe area, the HUD's root
			local dv = Instance.new("Frame")
			dv.Name = "Device_" .. dev.key
			dv.Position = UDim2.fromOffset(8, 8)
			dv.Size = UDim2.fromOffset(dev.w, dev.h)
			dv.BackgroundColor3 = Color3.fromRGB(74, 84, 96)
			dv.BorderSizePixel = 0
			dv.ClipsDescendants = true
			dv.Parent = gui
			local preview = Instance.new("UIScale")
			preview.Parent = dv
			if dev.top > 0 then
				local core = Instance.new("Frame")
				core.Name = "RobloxButtons"
				core.Position = UDim2.fromOffset(dev.l + 8, 6)
				core.Size = UDim2.fromOffset(math.max(0, dev.core - dev.l - 16), dev.top - 12)
				core.BackgroundColor3 = Color3.fromRGB(10, 10, 12)
				core.BackgroundTransparency = 0.35
				core.BorderSizePixel = 0
				local cc = Instance.new("UICorner")
				cc.CornerRadius = UDim.new(1, 0)
				cc.Parent = core
				core.Parent = dv
			end
			local listRect = nil
			if dev.list then
				local lw = if tablet then 245 else 245
				local lf = Instance.new("Frame")
				lf.Name = "RobloxLeaderboard"
				lf.Position = UDim2.fromOffset(dev.w - dev.r - lw - 4, 62)
				lf.Size = UDim2.fromOffset(lw, math.floor(dev.h / 2 + 20 - 62))
				lf.BackgroundColor3 = Color3.fromRGB(20, 22, 26)
				lf.BackgroundTransparency = 0.4
				lf.BorderSizePixel = 0
				lf.Parent = dv
			end
			local safe = Instance.new("Frame")
			safe.Name = "Safe"
			safe.BackgroundTransparency = 1
			safe.Position = UDim2.fromOffset(dev.l, dev.top)
			safe.Size = UDim2.fromOffset(abs.X, abs.Y)
			safe.Parent = dv
			local root = Instance.new("Frame")
			root.Name = "Root"
			root.BackgroundTransparency = 1
			root.Size = UDim2.fromOffset(abs.X / s, abs.Y / s)
			local us = Instance.new("UIScale")
			us.Scale = s
			us.Parent = root
			root.Parent = safe
			local screen = Instance.new("Frame")
			screen.Name = "Screen"
			screen.BackgroundTransparency = 1
			screen.Size = UDim2.fromScale(1, 1)
			screen.Parent = root

			-- the chase: NORMAL (2 stars), 0:42 in, 1,234 collected, 125 at stake, the first level's timer running
			local attrs: { [string]: any } = {
				ClientMode = "Driving", Heat = 1, ChaseDifficulty = opts.mode or "Normal", ChaseTime = 42, ChaseEarned = 1234, ChaseFine = 125,
				PoliceMode = opts.mode or "Normal", EscapeTime = 12, EscapeStage = 0,
			}
			local sigs: { [string]: { any } } = {}
			local player: any = { Name = "Sim", UserId = 1 }
			function player:GetAttribute(n: string): any
				return attrs[n]
			end
			function player:SetAttribute(n: string, v: any)
				attrs[n] = v
				for _, f in sigs[n] or {} do
					f()
				end
			end
			function player:GetAttributeChangedSignal(n: string): any
				sigs[n] = sigs[n] or {}
				local lst = sigs[n]
				return { Connect = function(_, f: any): any
					table.insert(lst, f)
					return { Disconnect = function()
						local i = table.find(lst, f)
						if i then
							table.remove(lst, i)
						end
					end }
				end }
			end
			local state = { speed = 60, forward = 60, gear = 2, boostMeter = 1, flyMeter = 1, camera = "Third" }
			local cache = {}
			local ui: any = {
				Config = require(RS.Shared:WaitForChild("Config")),
				phone = phone, tablet = tablet, tabletK = if tablet then 1.5 else 1, input = dev.input, scale = s,
				minT = if touch then math.ceil(44 / s) else 0, width = abs.X / s, height = abs.Y / s,
				screen = screen, gui = { AbsoluteSize = abs }, backGui = dv,
				player = player, profile = { cash = 12345, levels = {}, equipped = {}, owned = {}, passes = {}, settings = {} },
				Net = { send = noop, invoke = noop }, cache = cache, glyphSlots = {}, LIST_CLEAR = 260, LIST_CUT_INSET = 73,
			}
			function ui:_put(o: any, prop: string, v: any)
				local c = cache[o]
				if not c then
					c = {}
					cache[o] = c
				end
				if c[prop] ~= v then
					c[prop] = v
					o[prop] = v
				end
			end
			function ui:_t(h: number): number
				return math.max(h, self.minT)
			end
			function ui:_anim() end
			function ui:_glyphSlot(parent: Instance, action: string, h: number, props: any?): any
				local f = Instance.new("Frame")
				f.Name = "Glyph_" .. action
				f.BackgroundTransparency = 1
				f.Size = UDim2.fromOffset(0, h)
				f.AutomaticSize = Enum.AutomaticSize.X
				for k, v in props or {} do
					(f :: any)[k] = v
				end
				f.Parent = parent
				pcall(UIKit.fillGlyph, f, action, h, self.input)
				return f
			end
			function ui:_refreshGlyphs() end
			function ui:_drive(method: string): any
				return if method == "state" then state else nil
			end
			function ui:listCovers(): boolean
				return self.tablet and dev.list == true
			end
			function ui:listCut(): number
				return self.LIST_CLEAR / math.max(0.01, self.scale) + self.LIST_CUT_INSET
			end
			function ui:_vignette() end

			-- Roblox's services as this device has them (px in the shared space: the device frame's corner is the screen's)
			local d0 = dv.AbsolutePosition
			local fakeGS: any = {
				TopbarInset = if dev.top <= 0 then Rect.new(0, 0, 0, 0)
					elseif dev.noBand then Rect.new(d0.X + dev.core, 0, d0.X + dev.w * 0.6, dev.top)
					else Rect.new(d0.X + dev.core, 0, d0.X + dev.w, dev.top),
			}
			function fakeGS:GetGuiInset(): (Vector2, Vector2)
				return Vector2.new(0, dev.top), Vector2.new(0, 0)
			end
			function fakeGS:IsTenFootInterface(): boolean
				return dev.ten == true
			end
			local fakeSG: any = {}
			function fakeSG:GetCoreGuiEnabled(t: any): boolean
				return t == Enum.CoreGuiType.PlayerList and dev.list == true
			end
			local svc = { GuiService = fakeGS, StarterGui = fakeSG, UserInputService = uisProxy }
			local fakeGame = { GetService = function(_, n: string): any
				return svc[n] or game:GetService(n)
			end }

			-- the escape bar: the file's module, its ChaseConfig the file's
			local kit = setmetatable({ optional = function(n: string): any
				if n == "ChaseConfig" then
					return CC
				end
				return UIKit.optional(n)
			end }, { __index = UIKit })
			local ebUI = token("UI", nil, { UIKit = token("UIKit", kit) }, realUI)
			local ebFn = assert(loadstring(ebSrc, "=EscapeBar"))
			setfenv(ebFn, setmetatable({ script = { Name = "EscapeBar", Parent = ebUI }, require = fakeRequire, game = fakeGame }, { __index = G }))
			local EB = ebFn()
			-- the HUD
			local controllers = token("Controllers", nil, {
				OnFootController = token("OnFootController", OFStub), SettingsController = token("SettingsController", SCStub),
			})
			local sps = token("StarterPlayerScripts", nil, { Controllers = controllers })
			local hudUI = token("UI", nil, {
				Minimap = token("Minimap", MinimapStub), RadioPanel = token("RadioPanel", RadioStub), PanelHost = token("PanelHost", PHStub),
				BustedScreen = token("BustedScreen", { preload = noop, play = noop }), PurchaseScreen = token("PurchaseScreen", { preload = noop }),
				RobuxPrices = token("RobuxPrices", { load = noop }), EscapeBar = token("EscapeBar", EB),
			}, realUI)
			hudUI.Parent = sps
			local hudFn = assert(loadstring(hudSrc, "=Hud"))
			setfenv(hudFn, setmetatable({ script = { Name = "Hud", Parent = hudUI }, require = fakeRequire, game = fakeGame }, { __index = G }))
			local Hud = hudFn()
			local hud = Hud.new(ui)
			-- (the screen's centre in HUD units, as Hud:step works it out from the full screen; set here, not read from fake px)
			hud.centreUnits = (dev.h / 2 - dev.top) / s
			hud.centreXUnits = (dev.w / 2 - dev.l) / s
			hud.tabletEnterY = (dev.h * 0.8 - dev.top) / s
			hud.centreAt = math.huge
			if hud.escapeBar then
				hud.escapeBar.player = player
			end
			local function steps(n: number)
				for _ = 1, n do
					if hud.escapeBar then
						hud.escapeBar.attrAt = -math.huge
						hud.escapeBar.acc = 1
						hud.escapeBar.placeAt = nil
					end
					hud.attrAt = -math.huge
					hud.textAt = -math.huge
					hud:step(os.clock(), 1 / 60)
					task.wait()
				end
			end
			steps(4)

			-- measure (HUD units, from the HUD root's corner)
			local r0, unit = hud.root.AbsolutePosition, hud.root.AbsoluteSize.X / ui.width
			local function rectOf(o: GuiObject?): { number }?
				if not o then
					return nil
				end
				local ap, as = o.AbsolutePosition, o.AbsoluteSize
				return { (ap.X - r0.X) / unit, (ap.Y - r0.Y) / unit, (ap.X + as.X - r0.X) / unit, (ap.Y + as.Y - r0.Y) / unit }
			end
			local W, H = ui.width, ui.height
			local eb = hud.escapeBar
			local bu = eb and eb.ui
			local bar = bu and union(rectOf(bu.root), bu.car and rectOf(bu.car))
			local panel = rectOf(hud.panel)
			local row = rectOf(hud.topRight and hud.topRight:FindFirstChild("Buttons") :: any)
			local map = rectOf(hud.minimap and hud.minimap.root)
			local side = rectOf(hud.side)
			local ab = hud.airBar
			local air = ab and { W / 2 - ab.root.Size.X.Offset / 2, ab.y, W / 2 + ab.root.Size.X.Offset / 2, ab.y + ab.root.Size.Y.Offset }
			local cp = hud.caught.Position
			local cy, cxm = cp.Y.Offset, cp.X.Scale * W + cp.X.Offset
			local caught = { cxm - hud.caught.Size.X.Offset / 2, cy, cxm + hud.caught.Size.X.Offset / 2, cy + hud.caught.Size.Y.Offset }
			-- the popups: their column's middle, the widest one (a trick with its cash and chase badge: ~190 wide on phones, ~240 elsewhere)
			local pp = hud.popCol.Position
			local py, pxm = pp.Y.Offset, pp.X.Scale * W + pp.X.Offset
			local half = if phone then 95 else 120
			local pops = { pxm - half, py, pxm + half, py + 30 }
			local core = if dev.top > 0 then { (0 - dev.l) / s, -dev.top / s, (dev.core - dev.l) / s, 0 } else nil
			if dev.list then
				local x0 = if tablet then W - ui:listCut() else (dev.w - dev.r - 245 - 4 - dev.l) / s
				listRect = { x0, (62 - dev.top) / s, W, (dev.h / 2 + 20 - dev.top) / s }
			end
			local screenRect = { -dev.l / s, -dev.top / s, (dev.w - dev.l) / s, (dev.h - dev.top) / s }
			note(("%s: scale %.3f, HUD %d x %d units%s"):format(dev.name, s, math.floor(W + 0.5), math.floor(H + 0.5),
				if phone then ", phone" elseif tablet then ", tablet" else ""))
			note("   chase panel " .. (if panel then rectStr(panel) else "-") .. "   escape bar " .. (if bar then rectStr(bar) else "-")
				.. (if bu then (" (track " .. bu.W .. ")") else "") .. "   top row " .. (if row then rectStr(row) else "-"))
			note("   columns " .. (if side then rectStr(side) else "-") .. "   minimap " .. (if map then rectStr(map) else "-")
				.. "   air x " .. (if air then rectStr(air) else "-") .. "   caught bar " .. rectStr(caught) .. "   popups from y " .. py)
			check(bar ~= nil, dev.key .. ": the escape bar shows")
			check(panel and panel[3] - panel[1] > 20, dev.key .. ": the chase panel shows")
			local function none(a: { number }?, aName: string, b: { number }?, bName: string)
				check(not overlap(a, b), ("%s: %s clear of %s  %s / %s"):format(dev.key, aName, bName, if a then rectStr(a) else "-", if b then rectStr(b) else "-"))
			end
			none(bar, "escape bar", panel, "chase panel")
			none(bar, "escape bar", row, "top row")
			none(bar, "escape bar", map, "minimap")
			none(bar, "escape bar", side, "columns")
			none(bar, "escape bar", core, "Roblox's buttons")
			none(bar, "escape bar", listRect, "Roblox's leaderboard")
			none(bar, "escape bar", air, "air multiplier")
			none(bar, "escape bar", caught, "caught bar")
			none(bar, "escape bar", pops, "popups")
			none(panel, "chase panel", side, "columns")
			none(panel, "chase panel", row, "top row")
			none(panel, "chase panel", map, "minimap")
			none(panel, "chase panel", air, "air multiplier")
			none(panel, "chase panel", caught, "caught bar")
			none(panel, "chase panel", pops, "popups")
			none(panel, "chase panel", core, "Roblox's buttons")
			if bar then
				check(bar[1] >= screenRect[1] and bar[3] <= screenRect[3] and bar[2] >= screenRect[2], dev.key .. ": the escape bar is on the screen " .. rectStr(bar))
			end
			-- the collected cash, whole inside the panel; no stars, timer or fine row any more (2026-11-06)
			check(hud.heatRow == nil and hud.fineRow == nil and hud.chaseTime == nil, dev.key .. ": no stars / timer / fine rows")
			local rows = { hud.earnRow }
			local lastY = -math.huge
			for i, rw in rows do
				local rr = rectOf(rw)
				check(rr and panel and rr[1] >= panel[1] - 0.5 and rr[3] <= panel[3] + 0.5 and rr[2] >= lastY - 0.5,
					dev.key .. ": panel row " .. i .. " in order " .. (if rr then rectStr(rr) else "-"))
				if rr then
					lastY = rr[4]
				end
			end
			if phone and bar and row then
				note(("   bar top %d, top row top %d"):format(math.floor(bar[2] + 0.5), math.floor(row[2] + 0.5)))
			end
			-- the amounts under the circles never touch, also with the biggest ones (INSANE, x3 cash passes)
			if eb and opts.amounts ~= false then
				for _, m in { { "Normal", nil }, { "Insane", nil }, { "Insane", 3 } } do
					attrs.ChaseDifficulty, attrs.CashMulti = m[1], m[2]
					steps(2)
					local uu = eb.ui
					if uu then
						-- (TextBounds: the drawn text in screen px, after the UI scale (/ s = the HUD's units); an amount squeezed by its box draws
						-- smaller than its TextSize)
						local smallest, size = math.huge, 0
						for i = 2, #uu.slots do
							local a, b = uu.slots[i - 1], uu.slots[i]
							local xa, xb = uu.marks[i - 1].at / uu.total * uu.W, uu.marks[i].at / uu.total * uu.W
							local wa, wb = a.amt.TextBounds.X / s, b.amt.TextBounds.X / s
							local da, db = a.disc.Size.X.Offset, b.disc.Size.X.Offset
							check(xb - xa >= (da + db) / 2 + 2, ("%s %s: circles %d-%d apart %.0f"):format(dev.key, m[1], i - 1, i, xb - xa))
							check(xb - xa >= (wa + wb) / 2 + 2, ("%s %s x%s: amounts %s / %s fit (%.0f >= %.0f)"):format(dev.key, m[1], tostring(m[2] or 1),
								a.amt.Text, b.amt.Text, xb - xa, (wa + wb) / 2 + 2))
							smallest = math.min(smallest, a.amt.TextBounds.Y, b.amt.TextBounds.Y)
							size = a.amt.TextSize
						end
						check(smallest >= 6, ("%s %s x%s: amounts still readable (%.1f px tall)"):format(dev.key, m[1], tostring(m[2] or 1), smallest))
						-- on a big screen they draw as tall as their units say (the HUD's scale), not at the constraint's screen px
						if s > 1 and m[2] == nil then
							check(smallest >= size * s - 1, ("%s %s: amounts full size on a big screen (%.1f px, %.1f wanted)"):format(dev.key, m[1], smallest, size * s))
						end
						local t = {}
						for _, sl in uu.slots do
							table.insert(t, sl.amt.Text)
						end
						note(("   %s x%d: amounts %s, drawn %.1f px tall at the smallest (%.1f units; full %d units)"):format(m[1], m[2] or 1,
							table.concat(t, " "), smallest, smallest / s, size))
					end
				end
				attrs.ChaseDifficulty, attrs.CashMulti = opts.mode or "Normal", nil
				steps(2)
			end
			if opts.stopAt == dev.key then
				local vp = workspace.CurrentCamera.ViewportSize
				preview.Scale = math.min(1, (vp.X - 16) / dev.w, (vp.Y - 16) / dev.h)
				gui.Enabled = true
				stopped = dev.key
				_G.ClaudeHudSimHud = hud -- (part = "clear" takes it down: its touch controls' connections too)
				note(("   left on screen at preview scale %.3f: the device at (8, 8), %d x %d px drawn"):format(preview.Scale, math.floor(dev.w * preview.Scale),
					math.floor(dev.h * preview.Scale)))
				break
			end
			hud:destroy()
			dv:Destroy()
		end
	end)
	UIKit.textK = savedTextK
	if not okRun then
		note("ERROR " .. tostring(errRun))
		fails += 1
	end
	if not stopped then
		gui:Destroy()
	end
	table.insert(out, 1, ("hud_sim: %d passed, %d failed"):format(passes, fails))
	return table.concat(out, "\n")
end
