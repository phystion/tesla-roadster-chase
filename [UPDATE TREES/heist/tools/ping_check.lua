-- MAP check (heist): the ping's on-screen indicator (UI/MapPing round 5, 2026-11-06: bottom centre, no backdrop, the
-- arrow with the metres under it) against the REAL HUD, built at each device's real size in a frame in CoreGui (nothing
-- goes into the place; the marker's folder stays out of the world). Only for heist.rbxl. Through execute_luau:
--   local HS = game:GetService("HttpService")
--   return loadstring(HS:GetAsync("http://127.0.0.1:58761/%5BUPDATE%20TREES/heist/tools/ping_check.lua", true))()(opts)
-- opts: only = "<device key>", see = { device = key, state = name, fit = px } leaves that one on screen over the live
-- edit view (no device fill: the 3D world shows behind it) for a picture, part = "clear" removes it and frees the view.
-- The technique is the cops-reward-timer copy's tools/hud_sim.lua (another agent's): the Hud from THIS Studio (with its
-- hooks), UIKit / TouchControls / RoundButton / ShopIcons the Studio's own modules, a `ui` with UIController's fields
-- and rules (_resize: scale, phone, tablet, minT, textK; SettingsController.applyButtonSize: phones' drive layer x0.85),
-- Roblox's topbar inset and the safe area's insets per device, stand-ins for the minimap / radio panel / panel host.
-- RoadButton (TELEPORT TO ROAD) and MissionHud (its banner and tracker) are the Studio's own modules, mounted by their
-- own code; MapPing and the MAP modules come from disk (heist/src). Hud:step runs with a stand-in player (the states
-- below), so the HUD lays itself out as in play: the flight joystick (planFlight), first person, ENTER (tablets: the
-- screen's middle at 80 % down), CALL CAR.
-- Every state: the indicator's box, its text's ink and the arrow's view; checked against every piece the HUD and
-- MissionHud draw (a deep scan of what is visible and inked: fills, images, text, strokes), the safe area, the middle.
local HS = game:GetService("HttpService")
local RS = game:GetService("ReplicatedStorage")
local CoreGui = game:GetService("CoreGui")
local SES = game:GetService("ScriptEditorService")
local CHS = game:GetService("ChangeHistoryService")
local SP = game:GetService("StarterPlayer")
local G0 = getfenv()
local MAPBASE = "http://127.0.0.1:58761/%5BUPDATE%20TREES/heist/src/StarterPlayer/StarterPlayerScripts/UI/"

assert(game.Name == "heist.rbxl" and game.PlaceId == 0, "ping check refused: not heist.rbxl")

local realUI = SP.StarterPlayerScripts:WaitForChild("UI")
local UIKitModule = realUI:WaitForChild("UIKit")
local PREFIX = "MAPPREVIEW_"

-- screen px, Roblox's topbar (GetGuiInset().Y), the safe area's insets, the right end of Roblox's top-left buttons
local DEVICES = {
	{ key = "pc1080", name = "PC 1920 x 1080", w = 1920, h = 1080, top = 58, l = 0, r = 0, b = 0, core = 164, input = "Keyboard", list = true },
	{ key = "pc720", name = "PC 1280 x 720", w = 1280, h = 720, top = 58, l = 0, r = 0, b = 0, core = 164, input = "Keyboard", list = true },
	{ key = "phone844", name = "phone 844 x 390 (iPhone 14: notch 47 each side, home bar 21)", w = 844, h = 390, top = 58, l = 47, r = 47, b = 21, core = 211, input = "Touch" },
	{ key = "phone667", name = "phone 667 x 375 (iPhone 7 / SE: no insets)", w = 667, h = 375, top = 58, l = 0, r = 0, b = 0, core = 164, input = "Touch", textK = 0.88 },
	{ key = "tablet", name = "tablet 1180 x 820 (iPad 10th gen: home bar 20, leaderboard on)", w = 1180, h = 820, top = 58, l = 0, r = 0, b = 20, core = 164, input = "Touch", list = true },
	{ key = "tabletNoList", name = "tablet 1180 x 820, leaderboard off", w = 1180, h = 820, top = 58, l = 0, r = 0, b = 20, core = 164, input = "Touch" },
}

-- the states: player attributes, the drive state, what the on-foot controller says, extras
local STATES = {
	{ key = "drive", note = "driving, third person", attrs = { ClientMode = "Driving" } },
	{ key = "road", note = "driving, TELEPORT TO ROAD showing", attrs = { ClientMode = "Driving" }, road = true },
	{ key = "fly", note = "flying (touch: the pad is the joystick)", attrs = { ClientMode = "Driving" }, state = { flying = true, airborne = true } },
	{ key = "first", note = "driving, first person", attrs = { ClientMode = "Driving" }, state = { camera = "First" } },
	{ key = "enter", note = "on foot by the car (ENTER)", attrs = { ClientMode = "OnFoot" }, acts = { enter = true } },
	{ key = "callcar", note = "on foot, far from the car (CALL CAR)", attrs = { ClientMode = "OnFoot", CarFar = true }, jump = true },
	{ key = "banner", note = "TELEPORT TO ROAD + a mission banner (TIME'S UP)", attrs = { ClientMode = "Driving" }, road = true, banner = true },
	{ key = "call", note = "a call card open (HeistCall)", attrs = { ClientMode = "Driving" }, call = true, expectHidden = true },
	{ key = "talk", note = "in a talk (TalkActive)", attrs = { ClientMode = "Driving", TalkActive = true }, expectHidden = true },
	{ key = "hidehud", note = "HIDE HUD", attrs = { ClientMode = "Driving", SettingHideHud = true }, expectHidden = true },
}

return function(opts: any?): string
	opts = opts or {}
	local function clearAll(): boolean
		local found = false
		for _, g in CoreGui:GetChildren() do
			if g.Name == PREFIX .. "PingCheck" then
				g:Destroy()
				found = true
			end
		end
		local v = workspace:GetAttribute("HeistView")
		if type(v) == "string" and string.sub(v, 1, 4) == "MAP|" then
			CHS:SetWaypoint("Before MAP view unlock")
			workspace:SetAttribute("HeistView", nil)
			CHS:SetWaypoint("MAP view unlock")
		end
		return found
	end
	if opts.part == "clear" then
		return if clearAll() then "cleared" else "nothing to clear"
	end
	-- the view lock (the device frames are drawn in CoreGui while they are measured)
	do
		local v = workspace:GetAttribute("HeistView")
		if type(v) == "string" and v ~= "" then
			local who, exp = string.match(v, "^(%w+)|(%d+)$")
			if who and who ~= "MAP" and tonumber(exp) and tonumber(exp) > os.time() then
				return "NOT RUN: view held by " .. v
			end
		end
		CHS:SetWaypoint("Before MAP view lock")
		workspace:SetAttribute("HeistView", "MAP|" .. (os.time() + 300))
		CHS:SetWaypoint("MAP view lock")
	end
	for _, g in CoreGui:GetChildren() do
		if g.Name == PREFIX .. "PingCheck" then
			g:Destroy()
		end
	end

	local out, fails, passes = {}, 0, 0
	local function check(ok: any, what: string)
		if ok then
			passes += 1
		else
			fails += 1
			table.insert(out, "  FAIL " .. what)
		end
	end
	local function note(s: string)
		table.insert(out, s)
	end

	local UIKit = require(UIKitModule) :: any
	local savedTextK = UIKit.textK
	local function noop() end
	local function fakeSignal(): any
		return { Connect = function()
			return { Disconnect = noop }
		end }
	end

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
			error("ping check: no " .. n .. " under " .. name)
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
	local stubbed: { [Instance]: any } = {}
	local function fakeRequire(x: any): any
		if type(x) == "table" and x.__mod ~= nil then
			return x.__mod
		end
		if typeof(x) == "Instance" and stubbed[x] ~= nil then
			return stubbed[x]
		end
		return require(x)
	end
	local function studioSource(name: string): string
		return SES:GetEditorSource(realUI:WaitForChild(name) :: any)
	end
	local function loadWith(src: string, name: string, env: { [string]: any }): any
		local fn = assert(loadstring(src, "=" .. name))
		setfenv(fn, setmetatable(env, { __index = G0 }))
		return fn()
	end

	-- the MAP modules from disk (MapIcons, MapMarkers, MinimapPOI and theirs), their UIKit the Studio's
	local mapLoaded: { [string]: any } = {}
	local mapUI: any
	local function loadMap(name: string): any
		if mapLoaded[name] ~= nil then
			return mapLoaded[name]
		end
		local src = string.gsub(HS:GetAsync(MAPBASE .. name .. ".luau", true), "\r", "")
		local m = loadWith(src, name, { script = { Name = name, Parent = mapUI }, require = fakeRequire })
		mapLoaded[name] = m
		return m
	end
	-- (plain functions, no __index: a metamethod can't yield, and loading a module fetches it over HTTP)
	local function mapKid(n: string): any
		if n == "UIKit" then
			return UIKitModule
		end
		if n == "UIController" or n == "WorldMap" then
			return nil
		end
		return token(n, loadMap(n))
	end
	mapUI = {
		Name = "UI",
		WaitForChild = function(_, n: string): any
			local k = mapKid(n)
			if k == nil then
				error("ping check: no " .. n)
			end
			return k
		end,
		FindFirstChild = function(_, n: string): any
			return mapKid(n)
		end,
		Parent = { FindFirstChild = function()
			return nil
		end },
	}

	-- stand-ins: the minimap (a box of its size where the HUD puts it), the radio panel, the panel host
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
	local acts: { [string]: any } = {}
	local OFStub = { actions = function()
		return acts
	end, press = noop }
	local SCStub = { get = function()
		return nil
	end, set = noop }
	-- RoadButton's server / car pieces: never reached while it is only mounted and shown
	local Shared = RS:WaitForChild("Shared")
	for _, n in { "Net", "CopView", "CarPhysics" } do
		local m = Shared:FindFirstChild(n)
		if m then
			stubbed[m] = { send = noop, listen = noop, invoke = noop, shows = function()
				return true
			end, inWater = function()
				return false
			end }
		end
	end

	local realUIS = game:GetService("UserInputService")
	local uisProxy = setmetatable({
		WindowFocused = fakeSignal(), WindowFocusReleased = fakeSignal(), InputBegan = fakeSignal(), InputEnded = fakeSignal(),
		InputChanged = fakeSignal(), TouchEnded = fakeSignal(), LastInputTypeChanged = fakeSignal(),
	}, { __index = function(_, k)
		return (realUIS :: any)[k]
	end })

	local hudSrc = studioSource("Hud")
	local rbSrc = studioSource("RoadButton")
	do -- RoadButton: expose its own mount, the layout key and the mounted pieces
		local a = string.find(rbSrc, "\nreturn RoadButton%s*$")
		assert(a, "RoadButton: no final return")
		rbSrc = string.sub(rbSrc, 1, a) .. "\nRoadButton._mount = mount\nRoadButton._layoutKey = layoutKey\nRoadButton._cur = function() return cur end\nreturn RoadButton\n"
	end
	local mhSrc = studioSource("MissionHud")
	do -- MissionHud: expose its own build and the module's hud slot (preview() draws through it)
		local a = string.find(mhSrc, "\nreturn MissionHud%s*$")
		assert(a, "MissionHud: no final return")
		mhSrc = string.sub(mhSrc, 1, a) .. "\nMissionHud._build = build\nMissionHud._set = function(h) hud = h end\nreturn MissionHud\n"
	end

	local gui = Instance.new("ScreenGui")
	gui.Name = PREFIX .. "PingCheck"
	gui.IgnoreGuiInset = true
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.DisplayOrder = 500
	gui.Parent = CoreGui

	local function rectStr(r: { number }?): string
		if not r then
			return "-"
		end
		return string.format("(%d,%d)-(%d,%d)", math.floor(r[1] + 0.5), math.floor(r[2] + 0.5), math.floor(r[3] + 0.5), math.floor(r[4] + 0.5))
	end
	local function overlap(a: { number }, b: { number }): boolean
		return a[1] < b[3] and b[1] < a[3] and a[2] < b[4] and b[2] < a[4]
	end

	-- what is drawn: visible all the way up to `top`, not in a fully see-through CanvasGroup, and inked
	local function inked(o: GuiObject): boolean
		if o.BackgroundTransparency < 0.98 then
			return true
		end
		if (o:IsA("ImageLabel") or o:IsA("ImageButton")) and (o :: any).Image ~= "" and (o :: any).ImageTransparency < 0.98 then
			return true
		end
		if (o:IsA("TextLabel") or o:IsA("TextButton")) and (o :: any).Text ~= "" and (o :: any).TextTransparency < 0.98 then
			return true
		end
		if o:IsA("ViewportFrame") then
			return true
		end
		for _, c in o:GetChildren() do
			if c:IsA("UIStroke") and c.Enabled and c.Transparency < 0.98 then
				return true
			end
		end
		return false
	end
	local function shown(o: GuiObject, top: Instance): boolean
		local cur: Instance? = o
		while cur and cur ~= top do
			if cur:IsA("GuiObject") then
				if not cur.Visible then
					return false
				end
				if cur:IsA("CanvasGroup") and cur.GroupTransparency >= 0.99 then
					return false
				end
			end
			cur = cur.Parent
		end
		return cur == top
	end
	local function drawn(top: Instance, origin: Vector2): { { any } }
		local list = {}
		for _, d in top:GetDescendants() do
			if d:IsA("GuiObject") and shown(d, top) and inked(d) then
				local p, z = d.AbsolutePosition - origin, d.AbsoluteSize
				if z.X > 0.5 and z.Y > 0.5 then
					table.insert(list, { { p.X, p.Y, p.X + z.X, p.Y + z.Y }, d })
				end
			end
		end
		return list
	end

	local seeKey = opts.see and opts.see.device
	local seeState = opts.see and opts.see.state
	local MP: any = nil
	local MM: any = nil
	local okRun, errRun = pcall(function()
		MM = loadMap("MapMarkers")
		MP = loadMap("MapPing")
		for _, dev in DEVICES do
			if opts.only and opts.only ~= dev.key then
				continue
			end
			if seeKey and seeKey ~= dev.key then
				continue
			end
			-- UIController's rules (_resize)
			local abs = Vector2.new(dev.w - dev.l - dev.r, dev.h - dev.top - dev.b)
			local phone = math.min(abs.X, abs.Y) < 520
			local design = if phone then Vector2.new(844, 390) else Vector2.new(1280, 720)
			local s = math.clamp(math.min(abs.X / design.X, abs.Y / design.Y), 0.5, 3.2)
			local touch = dev.input == "Touch"
			local tablet = touch and not phone
			UIKit.textK = dev.textK or 1
			note(("%s: scale %.3f, safe area %d x %d px at (%d, %d)%s"):format(dev.name, s, abs.X, abs.Y, dev.l, dev.top,
				if phone then ", phone layout" elseif tablet then ", tablet layout" else ""))

			for _, st in STATES do
				if seeState and seeState ~= st.key then
					continue
				end
				if st.key == "fly" and not touch then
					continue
				end
				-- the device: the screen (px), its safe area, the HUD's root (UIScale = the HUD's scale)
				local dv = Instance.new("Frame")
				dv.Name = "Device_" .. dev.key .. "_" .. st.key
				dv.Position = UDim2.fromOffset(0, 0)
				dv.Size = UDim2.fromOffset(dev.w, dev.h)
				dv.BackgroundColor3 = Color3.fromRGB(74, 84, 96)
				dv.BackgroundTransparency = if seeKey then 1 else 0
				dv.BorderSizePixel = 0
				dv.ClipsDescendants = true
				dv.Parent = gui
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
				-- the player's guis that MapPing looks into (MissionHud, Roblox's TouchGui, HeistCall)
				local pg = Instance.new("Folder")
				pg.Name = "PlayerGuiStandIn"
				pg.Parent = safe

				local attrs: { [string]: any } = table.clone(st.attrs)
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
				function player:FindFirstChildOfClass(c: string): any
					return if c == "PlayerGui" then pg else nil
				end
				function player:WaitForChild(n: string): any
					return if n == "PlayerGui" then pg else nil
				end
				local driveState = { speed = 60, forward = 60, gear = 1, boostMeter = 1, flyMeter = 1, camera = "Third" }
				for k, v in st.state or {} do
					driveState[k] = v
				end
				table.clear(acts)
				for k, v in st.acts or {} do
					acts[k] = v
				end
				local cache = {}
				local ui: any = {
					Config = require(Shared:WaitForChild("Config")),
					phone = phone, tablet = tablet, tabletK = if tablet then 1.5 else 1, input = dev.input, scale = s,
					minT = if touch then math.ceil(44 / s) else 0, width = abs.X / s, height = abs.Y / s,
					screen = screen, gui = safe, backGui = dv, mode = "HUD",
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
				function ui:_t(hh: number): number
					return math.max(hh, self.minT)
				end
				function ui:_anim() end
				function ui:_glyphSlot(parent: Instance, action: string, hh: number, props: any?): any
					local f = Instance.new("Frame")
					f.Name = "Glyph_" .. action
					f.BackgroundTransparency = 1
					f.Size = UDim2.fromOffset(0, hh)
					f.AutomaticSize = Enum.AutomaticSize.X
					for k, v in props or {} do
						(f :: any)[k] = v
					end
					f.Parent = parent
					pcall(UIKit.fillGlyph, f, action, hh, self.input)
					return f
				end
				function ui:_refreshGlyphs() end
				function ui:_drive(method: string): any
					return if method == "state" then driveState else nil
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
					TopbarInset = Rect.new(d0.X + dev.core, d0.Y, d0.X + dev.w, d0.Y + dev.top),
				}
				function fakeGS:GetGuiInset(): (Vector2, Vector2)
					return Vector2.new(0, dev.top), Vector2.new(0, 0)
				end
				function fakeGS:IsTenFootInterface(): boolean
					return false
				end
				local fakeSG: any = {}
				function fakeSG:GetCoreGuiEnabled(t: any): boolean
					return t == Enum.CoreGuiType.PlayerList and dev.list == true
				end
				local fakePlayers: any = setmetatable({ LocalPlayer = player }, { __index = function(_, k)
					return (game:GetService("Players") :: any)[k]
				end })
				local svc = { GuiService = fakeGS, StarterGui = fakeSG, UserInputService = uisProxy, Players = fakePlayers }
				local fakeGame = setmetatable({ GetService = function(_, n: string): any
					return svc[n] or game:GetService(n)
				end }, { __index = function(_, k)
					return (game :: any)[k]
				end })

				-- the HUD (Studio's), its stand-ins
				local controllers = token("Controllers", nil, {
					OnFootController = token("OnFootController", OFStub), SettingsController = token("SettingsController", SCStub),
				})
				local sps = token("StarterPlayerScripts", nil, { Controllers = controllers })
				local hudUI = token("UI", nil, {
					Minimap = token("Minimap", MinimapStub), RadioPanel = token("RadioPanel", RadioStub), PanelHost = token("PanelHost", PHStub),
					BustedScreen = token("BustedScreen", { preload = noop, play = noop }), PurchaseScreen = token("PurchaseScreen", { preload = noop }),
					RobuxPrices = token("RobuxPrices", { load = noop }),
				}, realUI)
				hudUI.Parent = sps
				local Hud = loadWith(hudSrc, "Hud", { script = { Name = "Hud", Parent = hudUI }, require = fakeRequire, game = fakeGame })
				local hud = Hud.new(ui)
				ui.hud = hud
				-- SettingsController.applyButtonSize: phones' touch layer x0.85 about the screen
				if touch and phone and hud.driveLayer then
					local k = 0.85
					local sc = Instance.new("UIScale")
					sc.Name = "SettingScale"
					sc.Scale = k
					sc.Parent = hud.driveLayer
					hud.driveLayer.Size = UDim2.fromScale(1 / k, 1 / k)
				end
				-- (the screen's centre in HUD units, as Hud:step works it out from the full screen)
				hud.centreUnits = (dev.h / 2 - dev.top) / s
				hud.centreXUnits = (dev.w / 2 - dev.l) / s
				hud.tabletEnterY = (dev.h * 0.8 - dev.top) / s
				hud.centreAt = math.huge
				local function steps(n: number)
					for _ = 1, n do
						hud.attrAt = -math.huge
						hud.textAt = -math.huge
						hud:step(os.clock(), 1 / 60)
						task.wait()
					end
				end
				steps(3)
				if st.state and st.state.flying then
					task.wait(0.3) -- (the pad's 0.22 s morph into the joystick)
					steps(1)
				end

				-- TELEPORT TO ROAD: RoadButton's own mount on this HUD, then shown
				local rbHolder: any = nil
				if st.road then
					local rbUI = token("UI", nil, { UIController = token("UIController", ui) }, realUI)
					local RB = loadWith(rbSrc, "RoadButton", { script = { Name = "RoadButton", Parent = rbUI }, require = fakeRequire, game = fakeGame })
					local key = RB._layoutKey(hud)
					RB._mount(hud, key)
					local cur = RB._cur()
					rbHolder = cur and cur.holder
					if rbHolder then
						rbHolder.Visible = true
					end
				end
				-- MissionHud: its own build (its ScreenGui's Root moved into a stand-in frame over the safe area, sized and
				-- scaled as its step does), its tracker card, and a TIME'S UP banner at full size
				local mhLayer: any = nil
				do
					local mhUI = token("UI", nil, {}, realUI)
					local MH = loadWith(mhSrc, "MissionHud", { script = { Name = "MissionHud", Parent = mhUI }, require = fakeRequire, game = fakeGame })
					local h = MH._build()
					local sg = h.gui
					mhLayer = Instance.new("Frame")
					mhLayer.Name = "MissionHud"
					mhLayer.BackgroundTransparency = 1
					mhLayer.Size = UDim2.fromScale(1, 1)
					mhLayer.Parent = pg
					h.root.Parent = mhLayer
					sg:Destroy()
					h.scale.Scale = s
					h.root.Size = UDim2.fromOffset(abs.X / s, abs.Y / s)
					MH._set(h)
					if st.banner then
						MH.preview(nil, { kind = "fail", data = { id = "losethem", reason = "time" } })
						task.wait(0.6)
						h.bannerScale.Scale = 1
						h.banner.GroupTransparency = 0
					end
				end
				-- Roblox's jump button on foot (touch): its PlayerModule spot (TouchJump: 70 px on small screens, else 120)
				if st.jump and touch then
					local tg = Instance.new("Frame")
					tg.Name = "TouchGui"
					tg.BackgroundTransparency = 1
					tg.Size = UDim2.fromScale(1, 1)
					tg.Parent = pg
					local tcf = Instance.new("Frame")
					tcf.Name = "TouchControlFrame"
					tcf.BackgroundTransparency = 1
					tcf.Size = UDim2.fromScale(1, 1)
					tcf.Parent = tg
					local small = math.min(dev.w, dev.h) <= 500
					local js = if small then 70 else 120
					local jb = Instance.new("ImageButton")
					jb.Name = "JumpButton"
					jb.BackgroundTransparency = 1
					jb.Image = "rbxasset://textures/ui/Input/TouchControlsSheetV2.png"
					jb.Size = UDim2.fromOffset(js, js)
					jb.Position = if small then UDim2.new(1, -(js * 1.5 - 10), 1, -js - 20) else UDim2.new(1, -(js * 1.5 - 10), 1, -js * 1.75)
					jb.Parent = tcf
				end
				if st.call then
					local call = Instance.new("ScreenGui")
					call.Name = "HeistCall"
					call.Enabled = true
					call.Parent = pg
				end

				-- the ping: MapPing's own code, in this screen's safe area (no ScreenGui: a frame), its marker out of the world
				MP.debugPlayer = player
				MP.debugInstant = true
				local camCF = CFrame.lookAt(Vector3.new(0, 10, 0), Vector3.new(0, 10, -100))
				MP.debugForce = { from = Vector3.new(0, 10, 0), cam = camCF }
				MM.setWaypoint(Vector3.new(380, 10, -2400), true)
				local g = MP.debug.build(safe, ui, { frame = true })
				MP.debug.step(1 / 60)
				MP.debug.step(1 / 60)
				task.wait()

				local origin = dv.AbsolutePosition
				local function rel(o: GuiObject): { number }
					local p, z = o.AbsolutePosition - origin, o.AbsoluteSize
					return { p.X, p.Y, p.X + z.X, p.Y + z.Y }
				end
				local safeR = rel(safe)
				local tag = dev.key .. " / " .. st.key
				-- (the stand-in layers lie over the safe area: a Folder passes layout through)
				local mr = mhLayer and rel(mhLayer)
				check(mr ~= nil and math.abs(mr[1] - safeR[1]) < 0.5 and math.abs(mr[2] - safeR[2]) < 0.5 and math.abs(mr[3] - safeR[3]) < 0.5,
					tag .. ": MissionHud's layer over the safe area " .. rectStr(mr))
				local ind = g.ind
				if st.expectHidden then
					check(not ind.Visible, tag .. ": hidden (" .. st.note .. ")")
					note(("   %-8s %s: hidden"):format(st.key, st.note))
				else
					local everything = {}
					for _, e in drawn(hud.root, origin) do
						table.insert(everything, e)
					end
					if mhLayer then
						for _, e in drawn(mhLayer, origin) do
							table.insert(everything, e)
						end
					end
					local tgi = pg:FindFirstChild("TouchGui")
					if tgi then
						for _, e in drawn(tgi, origin) do
							table.insert(everything, e)
						end
					end
					if not ind.Visible then
						-- no room (allowed only in the crowded banner case): nothing over anything
						check(st.banner == true, tag .. ": shown (it hid for lack of room)")
						note(("   %-8s %s: hidden for lack of room"):format(st.key, st.note))
					else
						local ir = rel(ind)
						local vr = rel(g.view)
						local at = MP.spot()
						check(at ~= nil and math.abs(at.X - origin.X - (ir[1] + ir[3]) / 2) <= 1 and math.abs(at.Y - origin.Y - ir[4]) <= 1,
							tag .. ": the indicator stands where MapPing put it (its bottom centre on the spot, with its scale)")
						local lb = g.dist
						local lp_, ls = lb.AbsolutePosition - origin, lb.AbsoluteSize
						local tb = lb.TextBounds
						local lcx, lcy = lp_.X + ls.X / 2, lp_.Y + ls.Y / 2
						local ink = { lcx - tb.X / 2 - 2, lcy - tb.Y / 2 - 2, lcx + tb.X / 2 + 2, lcy + tb.Y / 2 + 2 } -- (+ the 2 px outline)
						-- nothing drawn by the HUD / MissionHud / Roblox's controls under any of it
						local hits = {}
						for _, e in everything do
							if overlap(ir, e[1]) then
								table.insert(hits, e[2]:GetFullName():gsub("^.*Device_[%w_]+%.", "") .. " " .. rectStr(e[1]))
							end
						end
						check(#hits == 0, tag .. ": the indicator " .. rectStr(ir) .. " covers nothing (" .. table.concat(hits, "; ") .. ")")
						check(ink[1] >= safeR[1] and ink[3] <= safeR[3] and ink[2] >= safeR[2] and ink[4] <= safeR[4],
							tag .. ": the distance " .. rectStr(ink) .. " inside the safe area " .. rectStr(safeR))
						check(ir[1] >= safeR[1] - 0.5 and ir[3] <= safeR[3] + 0.5 and ir[4] <= safeR[4] + 0.5, tag .. ": the indicator inside the safe area")
						local mid = dev.w / 2
						check(math.abs((ir[1] + ir[3]) / 2 - mid) <= 1, ("%s: centred across (%.1f vs %.1f)"):format(tag, (ir[1] + ir[3]) / 2, mid))
						check(math.abs((vr[1] + vr[3]) / 2 - (ink[1] + ink[3]) / 2) <= 1.5, tag .. ": the arrow and the distance share a centre")
						check(vr[4] >= ink[2] - 2 and vr[2] < ink[2], tag .. ": the distance right under the arrow")
						-- the lowest spot: nothing between its bottom and the safe area's bottom in its column, unless it sits
						-- right above something
						local under = nil
						for _, e in everything do
							local r = e[1]
							if r[1] < ir[3] and r[3] > ir[1] and r[2] >= ir[4] - 0.5 then
								if not under or r[2] < under[1][2] then
									under = e
								end
							end
						end
						local gapBelow = if under then under[1][2] - ir[4] else safeR[4] - ir[4]
						check(gapBelow <= 14 * s + 1, ("%s: as low as it goes (%.1f px over %s)"):format(tag, gapBelow,
							if under then under[2].Name else "the safe area's bottom"))
						-- TELEPORT TO ROAD showing: right above it (never in a gap under it)
						if rbHolder then
							local rr = rel(rbHolder)
							check(ir[4] <= rr[2] and rr[2] - ir[4] <= 12 * s + 1,
								("%s: right above TELEPORT TO ROAD (%.1f px over its top %s)"):format(tag, rr[2] - ir[4], rectStr(rr)))
						end
						note(("   %-8s %s: indicator %s, arrow %s, text \"%s\" ink %s, %.0f px over %s"):format(st.key, st.note, rectStr(ir),
							rectStr(vr), lb.Text, rectStr(ink), gapBelow, if under then (under[2].Name .. " " .. rectStr(under[1])) else "the safe bottom"))
						-- the widest distance fits its box
						local saved = lb.Text
						lb.Text = "9,990 m"
						task.wait()
						check(lb.TextBounds.X + 4 <= ls.X, ("%s: \"9,990 m\" fits (%.0f of %.0f px)"):format(tag, lb.TextBounds.X + 4, ls.X))
						lb.Text = saved
					end
				end
				-- the bottom pieces, named (the report)
				if st.key == "drive" or st.key == "road" or st.key == "enter" or st.key == "first" or st.key == "fly" then
					local parts = {}
					for _, n in { "steer", "gas", "brake", "boost", "fly", "speed", "cash", "enter", "callcar" } do
						local el = hud:getElement(n)
						if el and shown(el, hud.root) then
							table.insert(parts, n .. " " .. rectStr(rel(el)))
						end
					end
					if rbHolder then
						table.insert(parts, "toRoad " .. rectStr(rel(rbHolder)))
					end
					note("            " .. table.concat(parts, "  "))
				end

				MP.debug.destroy()
				MM.setWaypoint(nil)
				MP.debugPlayer, MP.debugForce, MP.debugInstant = nil, nil, false
				if seeKey then
					-- (left on screen: fit it to the edit view, no device fill)
					local fit = opts.see.fit or 700
					local k = math.min(1, fit / dev.w)
					local sc = Instance.new("UIScale")
					sc.Scale = k
					sc.Parent = dv
					local mark = Instance.new("Frame")
					mark.Name = "Mark"
					mark.BackgroundColor3 = Color3.fromRGB(255, 0, 255)
					mark.BorderSizePixel = 0
					mark.Size = UDim2.fromOffset(2, 2)
					mark.Parent = gui
					-- MapPing's own pieces were destroyed with it: build them again for the picture
					MP.debugPlayer = player
					MP.debugInstant = true
					MP.debugForce = { from = Vector3.new(0, 10, 0), cam = camCF }
					MM.setWaypoint(Vector3.new(380, 10, -2400), true)
					MP.debug.build(safe, ui, { frame = true })
					MP.debug.step(1 / 60)
					MP.debug.step(1 / 60)
				else
					pcall(hud.destroy, hud)
					dv:Destroy()
				end
			end
		end
	end)
	-- an exact waypoint keeps its real height (MISSION's quest objectives up in the air: setWaypoint(pos, true, tag)):
	-- the metres, the arrow's aim and the world marker; a tap on the open map (not exact) uses the flat distance and
	-- stands its marker on the ground found under it
	if okRun and not seeKey and not opts.only then
		local okE, errE = pcall(function()
			local pg = Instance.new("Folder")
			local player: any = { Name = "Sim", UserId = 1 }
			function player:GetAttribute(n: string): any
				return if n == "ClientMode" then "Driving" else nil
			end
			function player:FindFirstChildOfClass(): any
				return pg
			end
			local box = Instance.new("Frame")
			box.Size = UDim2.fromOffset(800, 400)
			box.Parent = gui
			local ui = { phone = false, scale = 1, mode = "HUD", input = "Keyboard" }
			local from = Vector3.new(0, 10, 0)
			local camCF = CFrame.lookAt(from, Vector3.new(0, 10, -100))
			MP.debugPlayer, MP.debugInstant = player, true
			MP.debugForce = { from = from, cam = camCF }
			local g = MP.debug.build(box, ui, { frame = true })
			-- a token 290 studs up, 141 across: 322.5 studs = 129 m -> "130 m"
			local token = Vector3.new(100, 300, -100)
			MM.setWaypoint(token, true, "quest:firstflight")
			for _ = 1, 8 do
				MP.debug.step(1) -- (the arrow eases 75 % of the way each step)
			end
			check(g.dist.Text == MP.metres((token - from).Magnitude), "exact, up in the air: the metres count its height (" .. g.dist.Text .. ")")
			check(math.abs(g.anchor.Position.Y - (token.Y + 1.5)) < 0.01, ("exact: the world marker at its own height (y %.1f, the token's %.1f)"):format(g.anchor.Position.Y, token.Y))
			check(g.ground == token.Y, "exact: never the ground under it")
			local aim = MP.direction(camCF, token)
			check((g.dir - aim).Magnitude < 0.05 and g.dir.Y > 0.5, ("exact: the arrow tilts up at it (%.2f, %.2f, %.2f)"):format(g.dir.X, g.dir.Y, g.dir.Z))
			check(MM.waypointBy() == "quest:firstflight", "the quest tag stays with the waypoint (MapMarkers.waypointBy)")
			-- the same spot tapped on the open map (not exact): flat metres, the ground under it
			local tap = Vector3.new(100, 0, -100)
			MM.setWaypoint(tap, false)
			MP.debug.step(1)
			check(g.dist.Text == MP.metres(math.sqrt(100 * 100 + 100 * 100)), "a map tap: the flat distance (" .. g.dist.Text .. ")")
			local ray = workspace:Raycast(Vector3.new(100, 900, -100), Vector3.new(0, -1300, 0))
			check(g.ground ~= nil and ray ~= nil and math.abs(g.ground - ray.Position.Y) < 0.01, ("a map tap: its marker on the ground under it (y %s)"):format(tostring(g.ground)))
			-- arrived: within 40 flat and 30 up of an exact one (the quest's next objective is MISSION's to set)
			MM.setWaypoint(Vector3.new(20, 35, -20), true, "quest:firstflight")
			MP.debug.step(1)
			check(MM.waypoint() == nil, "exact: arrived within 40 flat and 30 up clears it")
			MM.setWaypoint(Vector3.new(20, 60, -20), true, "quest:firstflight")
			MP.debug.step(1)
			check(MM.waypoint() ~= nil, "exact: 50 studs above you is not arrived")
			MP.debug.destroy()
			MM.setWaypoint(nil)
			box:Destroy()
			note("exact waypoints: a token 290 up -> " .. MP.metres((token - from).Magnitude) .. ", its marker at its own height; a map tap -> flat metres, its marker on the ground")
		end)
		if not okE then
			table.insert(out, "ERROR (exact section) " .. tostring(errE))
		end
	end
	if not seeKey then
		if MP then
			pcall(MP.debug.destroy)
			MP.debugPlayer, MP.debugForce, MP.debugInstant = nil, nil, false
		end
		if MM then
			pcall(MM.setWaypoint, nil)
		end
		clearAll()
	end
	UIKit.textK = savedTextK
	if not okRun then
		table.insert(out, 1, "ERROR " .. tostring(errRun))
	end
	table.insert(out, 1, ("ping check: %d passed, %d failed%s"):format(passes, fails, if seeKey then " (left on screen)" else ""))
	return table.concat(out, "\n")
end
