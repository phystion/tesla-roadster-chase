-- tracker_check (heist, MISSION): MissionHud's quest card (the tracker) against the REAL HUD, each device at its real
-- size, in a frame in CoreGui (nothing goes into the place). The harness is MAP's tools/ping_check.lua (copied, the
-- MapPing parts taken out): the Studio's own Hud (with its hooks), UIKit / TouchControls / RoundButton / ShopIcons,
-- a `ui` with UIController's rules, Roblox's topbar inset and safe area per device; MissionHud is the Studio's own,
-- placed against that HUD (MissionHud.debugHudRoot). Checks (user, play test 2026-11-06: "adjust the quests so its
-- under the map"): PC / phones right-aligned with the minimap's right edge, just under it (or just under whatever
-- stands under it: the DAILY cell, POLICE moved there in a chase quest, ENTER), covering nothing the HUD draws, inside
-- the safe area; tablets right of their bottom-left map, its bottom on the map's.
-- Run (heist Studio, edit mode):
--   local HS = game:GetService("HttpService")
--   return loadstring(HS:GetAsync("http://127.0.0.1:58761/%5BUPDATE%20TREES/heist/tools/tracker_check.lua", true))()(opts)
-- opts: only = "<device key>"
local HS = game:GetService("HttpService")
local RS = game:GetService("ReplicatedStorage")
local CoreGui = game:GetService("CoreGui")
local SES = game:GetService("ScriptEditorService")
local CHS = game:GetService("ChangeHistoryService")
local SP = game:GetService("StarterPlayer")
local G0 = getfenv()
local MAPBASE = "http://127.0.0.1:58761/%5BUPDATE%20TREES/heist/src/StarterPlayer/StarterPlayerScripts/UI/"

assert(game.Name == "heist.rbxl" and game.PlaceId == 0, "tracker check refused: not heist.rbxl")

local realUI = SP.StarterPlayerScripts:WaitForChild("UI")
local UIKitModule = realUI:WaitForChild("UIKit")
local PREFIX = "MISSIONCHECK_"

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
	{ key = "drive", note = "driving", attrs = { ClientMode = "Driving" } },
	{ key = "fly", note = "flying (touch: the pad is the joystick)", attrs = { ClientMode = "Driving" }, state = { flying = true, airborne = true } },
	{ key = "enter", note = "on foot by the car (ENTER)", attrs = { ClientMode = "OnFoot" }, acts = { enter = true } },
	{ key = "callcar", note = "on foot, far from the car (CALL CAR)", attrs = { ClientMode = "OnFoot", CarFar = true } },
	{ key = "daily", note = "driving, the Direct arm's DAILY cell under the minimap", attrs = { ClientMode = "Driving" }, daily = true },
	{ key = "dailyenter", note = "on foot by the car, the DAILY cell and ENTER", attrs = { ClientMode = "OnFoot" }, acts = { enter = true }, daily = true },
	{ key = "police", note = "a chase quest's POLICE moved under the minimap (phones), a DELIVER waiting for its talk", attrs = { ClientMode = "Driving", MissionChase = true }, police = true },
}

return function(opts: any?): string
	opts = opts or {}
	local function clearAll(): boolean
		local found = false
		for _, g in CoreGui:GetChildren() do
			if g.Name == PREFIX .. "TrackerCheck" then
				g:Destroy()
				found = true
			end
		end
		local v = workspace:GetAttribute("HeistView")
		if type(v) == "string" and string.sub(v, 1, 4) == "MISSION|" then
			CHS:SetWaypoint("Before MISSION view unlock")
			workspace:SetAttribute("HeistView", nil)
			CHS:SetWaypoint("MISSION view unlock")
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
			if who and who ~= "MISSION" and tonumber(exp) and tonumber(exp) > os.time() then
				return "NOT RUN: view held by " .. v
			end
		end
		CHS:SetWaypoint("Before MISSION view lock")
		workspace:SetAttribute("HeistView", "MISSION|" .. (os.time() + 300))
		CHS:SetWaypoint("MISSION view lock")
	end
	for _, g in CoreGui:GetChildren() do
		if g.Name == PREFIX .. "TrackerCheck" then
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

	-- the mission data from disk (an edit-mode require keeps the copy cached before a push)
	do
		local MF = Shared:WaitForChild("Missions")
		local MB = "http://127.0.0.1:58761/%5BUPDATE%20TREES/heist/src/ReplicatedStorage/Shared/Missions/"
		local function disk(n: string, parent: any): any
			local src = (string.gsub(HS:GetAsync(MB .. n .. ".luau", true), "\r", ""))
			return loadWith(src, n, { script = { Name = n, Parent = parent }, require = fakeRequire })
		end
		local cfg = disk("Config", MF)
		stubbed[MF:WaitForChild("Config")] = cfg
		stubbed[MF:WaitForChild("Rules")] = disk("Rules", MF)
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
	local mhSrc = (string.gsub(HS:GetAsync("http://127.0.0.1:58761/%5BUPDATE%20TREES/heist/src/StarterPlayer/StarterPlayerScripts/UI/MissionHud.luau", true), "\r", "")) -- (MISSION's own, from disk)
	do -- MissionHud: expose its own build and the module's hud slot (preview() draws through it)
		local a = string.find(mhSrc, "\nreturn MissionHud%s*$")
		assert(a, "MissionHud: no final return")
		mhSrc = string.sub(mhSrc, 1, a) .. "\nMissionHud._build = build\nMissionHud._set = function(h) hud = h end\nreturn MissionHud\n"
	end

	local gui = Instance.new("ScreenGui")
	gui.Name = PREFIX .. "TrackerCheck"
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
		local okRun, errRun = pcall(function()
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
				if (st.key == "fly" and not touch) or (st.police and not phone) then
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
				-- the Direct arm's DAILY cell (UI/DailyButton's size and spot: right-aligned 8 under the minimap; tablets: the
				-- 4th slot of the left grid, so not here)
				if st.daily and not tablet then
					local compact = hud.compact == true
					local PCK = if compact then 1 else 1.15
					local cs = math.floor(ui:_t(if compact then 40 else 46) * PCK)
					local labelH = math.floor((if compact then 12 else 14) * PCK)
					local mmr = hud.minimap.root
					local dc = Instance.new("Frame")
					dc.Name = "DailyCell"
					dc.AnchorPoint = Vector2.new(1, 0)
					dc.Size = UDim2.fromOffset(cs, cs + labelH)
					dc.BackgroundColor3 = Color3.fromRGB(30, 34, 40)
					dc.BackgroundTransparency = 0.2
					local right = mmr.Position.X.Offset + (1 - mmr.AnchorPoint.X) * mmr.Size.X.Offset
					local top = mmr.Position.Y.Offset - mmr.AnchorPoint.Y * mmr.Size.Y.Offset
					dc.Position = UDim2.new(mmr.Position.X.Scale, right, mmr.Position.Y.Scale, top + mmr.Size.Y.Offset + 8)
					dc.Parent = hud.root
				end
				steps(1)
				-- MissionHud: its own build (its ScreenGui's Root moved into a stand-in frame over the safe area, sized and
				-- scaled as its step does), placed against this HUD
				local mhLayer: any = nil
				local h: any = nil
				local MHmod: any = nil
				do
					local mhUI = token("UI", nil, { UIController = token("UIController", ui) }, realUI)
					local MH = loadWith(mhSrc, "MissionHud", { script = { Name = "MissionHud", Parent = mhUI }, require = fakeRequire, game = fakeGame })
					h = MH._build()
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
					h.phone = phone
					h.card:FindFirstChild("Size").Scale = if phone then 0.82 else 1
					MH._set(h)
					MH.debugHudRoot = hud.root
					MHmod = MH
					MH.preview({ active = { id = "firstflight", kind = "tokens", count = 2, goal = 8 } })
					task.wait()
					MH._place()
				end
				local origin = dv.AbsolutePosition
				local function rel(o: GuiObject): { number }
					local p, z = o.AbsolutePosition - origin, o.AbsoluteSize
					return { p.X, p.Y, p.X + z.X, p.Y + z.Y }
				end
				local safeR = rel(safe)
				local tag = dev.key .. " / " .. st.key
				local face = h.card:FindFirstChild("Face") :: GuiObject
				local cr = rel(face)
				local mmR = rel(hud.minimap.root)
				local everything = drawn(hud.root, origin)
				local tgi = pg:FindFirstChild("TouchGui")
				if tgi then
					for _, e in drawn(tgi, origin) do
						table.insert(everything, e)
					end
				end
				local hits = {}
				local underIt = nil -- the lowest thing in the card's column between the map and the card
				for _, e in everything do
					local r = e[1]
					if r[1] < cr[3] + 6 * s and cr[1] < r[3] + 6 * s and r[2] < cr[4] + 6 * s and cr[2] < r[4] + 6 * s then
						table.insert(hits, e[2]:GetFullName():gsub("^.*Device_[%w_]+%.", "") .. " " .. rectStr(r))
					end
				end
				check(#hits == 0, tag .. ": the card " .. rectStr(cr) .. " covers nothing, 6 units clear (" .. table.concat(hits, "; ") .. ")")
				check(cr[1] >= safeR[1] - 0.5 and cr[3] <= safeR[3] + 0.5 and cr[2] >= safeR[2] - 0.5 and cr[4] <= safeR[4] + 0.5, tag .. ": inside the safe area")
				if tablet then
					check(cr[1] >= mmR[3] and cr[1] - mmR[3] <= 12 * s and math.abs(cr[4] - mmR[4]) <= 3 * s,
						("%s: right of the map, its bottom on the map's (%.1f px right, bottom %.1f vs %.1f)"):format(tag, cr[1] - mmR[3], cr[4], mmR[4]))
				else
					local besideIt = nil -- (no room on down: left of what stands under the map, its top just under the map)
					for _, e in everything do
						local r = e[1]
						if math.abs(r[2] - (mmR[4] + 8 * s)) <= 2 and r[1] >= cr[3] and r[1] - cr[3] <= 10 * s + 2 and r[1] < mmR[3] then
							besideIt = e[2]
						end
					end
					if besideIt then
						check(math.abs(cr[2] - mmR[4] - 10 * s) <= 2, ("%s: no room on down: beside %s, just under the map"):format(tag, besideIt.Name))
						note(("   %-10s (beside %s)"):format(st.key, besideIt.Name))
					else
					check(math.abs(cr[3] - mmR[3]) <= 1, ("%s: right-aligned with the minimap (%.1f vs %.1f)"):format(tag, cr[3], mmR[3]))
					-- just under the map, or just under the lowest thing between them
					local floorY = mmR[4]
					for _, e in everything do
						local r = e[1]
						if r[1] < cr[3] and cr[1] < r[3] and r[2] >= mmR[4] - 0.5 and r[4] <= cr[2] + 0.5 and r[4] > floorY then
							floorY = r[4]
							underIt = e[2]
						end
					end
					local gap = cr[2] - floorY
					check(gap >= 6 * s - 1 and gap <= 10 * s + 2, ("%s: %.1f px under %s (10 units = %.1f px)"):format(tag, gap, if underIt then underIt.Name else "the minimap", 10 * s))
					end
				end
				if opts.trail and h then
					note("      trail: " .. table.concat(MHmod and MHmod.debugTrail or {}, ", "))
				end
				if opts.column and not tablet then
					local w = cr[3] - cr[1]
					for _, e in everything do
						local r = e[1]
						if r[3] > mmR[3] - w and r[1] < mmR[3] and r[2] >= mmR[4] - 0.5 then
							note("      column: " .. e[2]:GetFullName():gsub("^.*Device_[%w_]+%.", "") .. " " .. rectStr(r))
						end
					end
				end
				note(("   %-10s %s: card %s, minimap %s%s"):format(st.key, st.note, rectStr(cr), rectStr(mmR), if underIt then (", under " .. underIt.Name) else ""))
				pcall(hud.destroy, hud)
				dv:Destroy()
			end
		end
	end)
	clearAll()
	UIKit.textK = savedTextK
	if not okRun then
		table.insert(out, 1, "ERROR " .. tostring(errRun))
	end
	table.insert(out, 1, ("tracker check: %d passed, %d failed"):format(passes, fails))
	return table.concat(out, "\n")
end
