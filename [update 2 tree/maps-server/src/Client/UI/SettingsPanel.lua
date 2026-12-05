--!strict
-- SettingsPanel: one row per setting (ProgressConfig.SettingOrder): icon + one word + control at
-- the right, every control the same width. steps = a volume bar (UI/Slider: press anywhere,
-- drag; live while dragging, saved on release), choice = segmented buttons, toggle = a switch
-- (cyan = on). Changes apply at once through SettingsController (saved by the server).
-- 2026-10-21 (user): MUSIC moved to the RADIO popup, HINTS and BUTTONS removed, HIDE HUD added;
-- everything else stays (SOUND, CAMERA, BLUR, GRAPHICS; FOV went 2026-10-27: the driving camera
-- zooms with the wheel / a pinch / R3, CameraController). Opened by PanelHost.
-- Gamepad: D-pad up / down between rows (left / right inside a row), left / right nudge the
-- SOUND bar while it is selected, A presses, B closes.
-- Rows marked gamepadOnly (VIBRATION) show only while a controller is connected.
-- CODES (ported 2026-11-06 from the cops reward timer local copy; user: "add a section in bottom of settings for "Codes"
-- make it say Join Community for Reward Codes!"): under the rows, the word CODES with its icon (three dots), the line
-- "Join Community for Reward Codes!" with the Discord icon before it (just words: no card, nothing to press; user:
-- "Join community should be a discord icon and no card behind it, also dont make it clickable"), a box for the code and
-- REDEEM (CodeService decides), and the answer under them: the cash or crate it gave (green) or why not (red). What is
-- typed stays when the panel redraws (a setting changed). The Discord icon shows only to players Roblox allows a
-- reference to Discord (PolicyService AllowedExternalLinkReferences: none for under-13 accounts and in some
-- countries); for everyone else the line is the words alone. Studio always shows it (2026-11-07, user: "add discord icon
-- next to join community for reward codes": Studio's policy lists no external links at all, so tests never showed it).
-- Races local copy 2026-11-06: NEXT RACE NOTIFICATION (key races) and RACE INVITES (key raceInvites) rows; labels wrap /
-- shrink to fit their box (never larger than before).
local GuiService = game:GetService("GuiService")
local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")

local UIKit = require(script.Parent:WaitForChild("UIKit"))
local ShopIcons = require(script.Parent:WaitForChild("ShopIcons"))
local PanelHost = require(script.Parent:WaitForChild("PanelHost"))
local Slider = require(script.Parent:WaitForChild("Slider"))
local ProgressConfig = require(UIKit.Shared:WaitForChild("ProgressConfig"))
local Net = require(UIKit.Shared:WaitForChild("Net"))
local CodeConfig = require(UIKit.Shared:WaitForChild("CodeConfig"))
local TextField = require(script.Parent:WaitForChild("TextField"))

local C, F = UIKit.C, UIKit.F
local frame, label = UIKit.frame, UIKit.label

local SettingsPanel = {}
SettingsPanel.__index = SettingsPanel

local WORD = {
	sfxVolume = "SOUND", camera = "CAMERA", fov = "FOV", blur = "BLUR", graphics = "GRAPHICS", hideHud = "HIDE HUD",
	radioVolume = "MUSIC", hints = "HINTS", buttonSize = "BUTTONS", vibration = "VIBRATION", flyBoost = "FLY BOOST",
	ballCamKey = "BALL CAM KEY",
	-- races local copy 2026-11-06 (user: "for races in settings add option for Race Invites, and also Next Race Notification
	-- -> put that over Race Invites"; then "make next race notification in settings say Race Notification"): `races` is the
	-- scheduled races' row, `raceInvites` the invites' row under it
	races = "RACE NOTIFICATION", raceInvites = "RACE INVITES",
}
SettingsPanel.debugGamepad = nil :: boolean? -- Studio tests: true / false forces "a controller is connected"
SettingsPanel.debugMode = nil :: string? -- Studio tests: the ClientMode the FREE CAM row reads ("Driving" shows it)

local function gamepadOn(ui: any): boolean
	if SettingsPanel.debugGamepad ~= nil then
		return SettingsPanel.debugGamepad
	end
	return UserInputService.GamepadEnabled or ui.input == "Gamepad"
end
local CHOICE_TEXT = {
	camera = { Third = "3RD", First = "1ST" },
	graphics = { Low = "LOW", Medium = "MED", High = "HIGH" },
	buttonSize = { [0.85] = "S", [1] = "M", [1.15] = "L", [1.3] = "XL" },
}

-- CODES: the Discord icon (Roblox's own, the one an experience page's social links show: nothing uploaded) and the
-- answers' words
local DISCORD_ICON = "rbxasset://textures/ui/LuaApp/ExternalSite/discord@3x.png"
local CODE_WHY = { invalid = "INVALID CODE", used = "ALREADY USED", expired = "EXPIRED", try = "TRY AGAIN" }
local GREEN = Color3.fromRGB(110, 230, 140)
-- what a code gave, in the answer (2026-11-07): each crate kind's art, an item's slot icon (ShopCrates' SLOT_ICON keys)
local CRATE_ICON = { Street = "crate_street", Pro = "crate_pro", Premium = "crate_premium" }
local SLOT_ICON = {
	Paint = "paint", Tint = "tint", Underglow = "underglow", BoostColor = "flame", Trail = "trail",
	Rims = "rims", Interior = "cabin", Engine = "engine", Doors = "doors", Wing = "wing", Body = "car",
}
-- A redeem's popup (2026-11-07, user: "for the codes make it have the popup when you do the police escape reward"): Admin Abuse's
-- ESCAPED reward screen (UI/AdminRunResults.showRewards): REDEEMED over the code, a card per thing it gave (cash, each crate kind xN,
-- the timed x2 cash, the item), popping in with its sounds; OK (or 14 s) closes it. The green answer under the box stays as the
-- panel's record. False where it isn't there (a check's stand-in UI): the plain reward sound then.
local function rewardPopup(code: string, res: any): boolean
	local m = script.Parent:FindFirstChild("AdminRunResults")
	local ok, R = pcall(function(): any
		return if m then require(m :: ModuleScript) else nil
	end)
	if not (ok and type(R) == "table" and type(R.showRewards) == "function") then
		return false
	end
	local items = {}
	local gave = if type(res.gave) == "table" then res.gave else {}
	if #gave == 0 then
		if type(res.cash) == "number" and res.cash > 0 then
			table.insert(gave, { kind = "cash", n = res.cash })
		end
		if type(res.crate) == "string" then
			table.insert(gave, { kind = "crate", id = res.crate, n = res.crates or 1 })
		end
	end
	for _, g in gave do
		if type(g) ~= "table" then
			continue
		end
		if g.kind == "cash" then
			table.insert(items, { kind = "cash", amount = g.n })
		elseif g.kind == "crate" then
			table.insert(items, { kind = "crate", tier = g.id, count = g.n })
		elseif g.kind == "boost" then
			table.insert(items, { kind = "boost", mult = g.mult, seconds = g.seconds })
		elseif g.kind == "item" then
			table.insert(items, { kind = "item", slot = g.slot, id = g.id })
		end
	end
	local shown, gui = pcall(R.showRewards, { title = "REDEEMED", sub = code, items = items })
	return shown and gui ~= nil
end
-- the HUD's timed-boost chip (UI/CashChips), drawn still in the answer; nil where it isn't there (a check's stand-in UI)
local function cashChips(): any
	local m = script.Parent:FindFirstChild("CashChips")
	local ok, mod = pcall(function(): any
		return if m then require(m :: ModuleScript) else nil
	end)
	return if ok and type(mod) == "table" then mod else nil
end
-- May this player see a reference to Discord? Roblox allows it only where PolicyService lists "Discord" in the player's
-- AllowedExternalLinkReferences. Asked once; until it answers, or if asking fails, the icon stays hidden.
-- (SettingsPanel.debugDiscord = true / false overrides it: Studio checks.)
local discord = { known = false, ok = false }
task.spawn(function()
	local ok, info = pcall(function()
		return game:GetService("PolicyService"):GetPolicyInfoForPlayerAsync(game:GetService("Players").LocalPlayer)
	end)
	if ok and type(info) == "table" and type(info.AllowedExternalLinkReferences) == "table" then
		discord.ok = table.find(info.AllowedExternalLinkReferences, "Discord") ~= nil
	end
	discord.known = true
end)

local function controller(): any
	local m = script.Parent.Parent:FindFirstChild("Controllers")
	m = m and m:FindFirstChild("SettingsController")
	local ok, mod = pcall(require, m :: any)
	return if ok then mod else nil
end

function SettingsPanel.new(ui: any): any
	local self = setmetatable({}, SettingsPanel) :: any
	self.ui = ui
	self.shell = PanelHost.shell(ui, { name = "Settings", icon = "settings", title = "SETTINGS" })
	self:render()
	return self
end

-- A "key" setting's row (BALL CAM KEY): its button shows the key; a press makes it wait for the next keyboard key (PRESS A KEY), one of
-- the setting's `keys` is taken, any other shows IN USE for a moment, Escape or a second press of the button calls it off. One wait
-- at a time; it ends when the panel draws again or goes.
local KEY_TEXT = { Zero = "0", One = "1", Two = "2", Three = "3", Four = "4", Five = "5", Six = "6", Seven = "7", Eight = "8", Nine = "9" }
local keyWait: RBXScriptConnection? = nil
local function stopKeyWait()
	if keyWait then
		keyWait:Disconnect()
		keyWait = nil
	end
end

function SettingsPanel:destroy()
	stopKeyWait()
	self.shell.panel:Destroy()
end

-- Only when a setting changed elsewhere (never while the bar is being dragged here).
function SettingsPanel:setProfile(p: any)
	local s = type(p) == "table" and type(p.settings) == "table" and p.settings or {}
	local keys = {}
	for _, k in ProgressConfig.SettingOrder do
		table.insert(keys, tostring(s[k]))
	end
	local sig = table.concat(keys, "|")
	if sig ~= self.sig then
		self.sig = sig
		if not self.holding then
			self:render()
		end
	end
end

function SettingsPanel:value(key: string): any
	local SC = controller()
	local v = SC and SC.get(key)
	if v == nil then
		local s = self.ui.profile.settings
		v = type(s) == "table" and s[key] or nil
	end
	if v == nil then
		v = ProgressConfig.Settings[key].default
	end
	return v
end

function SettingsPanel:set(key: string, v: any)
	local SC = controller()
	if SC then
		SC.set(key, v)
	end
	self:render()
end

-- Gamepad (PanelHost hands the panel's keys here): B closes; left / right nudge the bar.
function SettingsPanel:onKey(kc: Enum.KeyCode)
	if kc == Enum.KeyCode.ButtonB then
		PanelHost.close()
		return
	end
	local sel = GuiService.SelectedObject
	for _, s in self.sliders or {} do
		if sel == s.root then
			if kc == Enum.KeyCode.DPadLeft then
				s.step(-1)
			elseif kc == Enum.KeyCode.DPadRight then
				s.step(1)
			end
			return
		end
	end
	-- elsewhere left / right move along the row (the panel took the D-pad for the bar)
	if sel and (kc == Enum.KeyCode.DPadLeft or kc == Enum.KeyCode.DPadRight) then
		local nxt = if kc == Enum.KeyCode.DPadLeft then sel.NextSelectionLeft else sel.NextSelectionRight
		if nxt then
			pcall(function()
				GuiService.SelectedObject = nxt
			end)
		end
	end
end

function SettingsPanel:render()
	stopKeyWait()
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
	self.sliders = {}
	local SC = controller()
	local rowH = ui:_t(if P then 40 else 48)
	-- every control the same width, right-aligned, inside the panel with room for the scrollbar
	local cw = math.min(if P then 230 else 290, W - rowH - 96)
	local y = 2
	local rows: { { any } } = {}
	-- FREE CAM is the first row (user, 2026-11-14: "in settings put it at top of settings"; it was under the last one)
	y = self:renderFreeCam(body, W, y, rows, rowH, cw)
	y = self:renderMaps(body, W, y, rows, rowH, cw) -- ([MAPS] Testing Server)
	for _, key in ProgressConfig.SettingOrder do
		local def = ProgressConfig.Settings[key]
		if def.gamepadOnly and not gamepadOn(ui) then
			continue
		end
		if def.touchOnly then
			local SC = controller()
			if not (SC and SC.touchDevice()) then
				continue
			end
		end
		if def.keysOnly and not UserInputService.KeyboardEnabled then
			continue -- (a key bind: only where there is a keyboard)
		end
		local row = frame(body, { Name = "Row_" .. key, Size = UDim2.fromOffset(W, rowH), Position = UDim2.fromOffset(4, y) })
		ShopIcons.draw(def.icon, row, if P then 20 else 24, C.silver, UDim2.new(0, rowH / 2, 0.5, 0))
		-- the label box = the row minus the icon and the control; a long label (RACE NOTIFICATION) wraps to two lines and
		-- shrinks if it still doesn't fit, never past today's size (TextScaled under a UITextSizeConstraint)
		local word = label(row, WORD[key] or string.upper(key), if P then 11 else 13, F.label, C.silver, { Size = UDim2.new(1, -(cw + rowH + 10), 1, 0), Position = UDim2.fromOffset(rowH + 2, 0) })
		word.TextWrapped = true
		word.TextScaled = true
		local tsc = Instance.new("UITextSizeConstraint")
		tsc.MaxTextSize = word.TextSize
		tsc.MinTextSize = math.max(6, math.floor(word.TextSize * 0.6))
		tsc.Parent = word
		local ctl = frame(row, { Size = UDim2.fromOffset(cw, rowH), AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -4, 0, 0) })
		local v = self:value(key)
		local buttons = {}
		if def.kind == "steps" then
			local pct = label(ctl, "", if P then 11 else 13, F.display, C.muted, {
				AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, 0, 0.5, 0), Size = UDim2.fromOffset(if P then 40 else 48, rowH), TextXAlignment = UIKit.RIGHT,
			})
			local function showPct(x: number)
				pct.Text = math.floor(x * 100 + 0.5) .. "%"
			end
			showPct(v)
			local s = Slider.new(ctl, {
				name = key .. "_Slider", size = UDim2.new(1, -(if P then 46 else 56), 0, rowH), value = v, steps = def.steps,
				onChange = function(x: number)
					self.holding = true
					showPct(x)
					if key == "radioVolume" and SC and SC.get("radioMuted") == true then
						SC.set("radioMuted", false) -- as on the RADIO popup: moving the bar brings the sound back
					end
					if SC and SC.preview then
						SC.preview(key, x)
					end
				end,
				onCommit = function(x: number)
					self.holding = false
					showPct(x)
					if SC then
						SC.set(key, x)
					end
				end,
			})
			table.insert(self.sliders, s)
			buttons = { s.root }
		elseif def.kind == "choice" then
			local n = #def.options
			local gap = 4
			local bw = (cw - gap * (n - 1)) / n
			for i, opt in def.options do
				local on = opt == v
				local text = (CHOICE_TEXT[key] and CHOICE_TEXT[key][opt]) or tostring(opt)
				local b = self.shell.button(ctl, {
					name = key .. "_" .. tostring(opt), text = text, style = if on then "on" else "ghost", font = F.display,
					textSize = if P then 11 else 13, size = UDim2.fromOffset(bw, rowH), pos = UDim2.fromOffset((i - 1) * (bw + gap), 0), radius = 8,
					onActivate = function()
						self:set(key, opt)
					end,
				})
				table.insert(buttons, b)
			end
		elseif def.kind == "key" then
			local sw = if P then 96 else 124
			local shown = KEY_TEXT[v] or tostring(v)
			local b
			b = self.shell.button(ctl, {
				name = key .. "_Key", text = shown, style = "ghost", font = F.display, textSize = if P then 12 else 14,
				size = UDim2.fromOffset(sw, rowH - 8), radius = 8, anchor = Vector2.new(1, 0.5), pos = UDim2.new(1, 0, 0.5, 0),
				onActivate = function()
					if keyWait then
						stopKeyWait()
						self:render()
						return
					end
					local word = b:FindFirstChildWhichIsA("TextLabel", true)
					local function say(text: string)
						if word then
							word.Text = text
						elseif b:IsA("TextButton") then
							(b :: any).Text = text
						end
					end
					say("PRESS A KEY")
					keyWait = UserInputService.InputBegan:Connect(function(input: InputObject)
						if input.UserInputType ~= Enum.UserInputType.Keyboard then
							return
						end
						if input.KeyCode == Enum.KeyCode.Escape then
							stopKeyWait()
							self:render()
							return
						end
						local ok = ProgressConfig.validSetting(key, input.KeyCode.Name)
						if ok then
							stopKeyWait()
							self:set(key, ok)
						else
							say("IN USE")
							task.delay(0.8, function()
								if keyWait and b.Parent then
									say("PRESS A KEY")
								end
							end)
						end
					end)
				end,
			})
			buttons = { b }
		elseif def.kind == "toggle" then
			local on = v == true
			local sw = if P then 64 else 76
			local b = self.shell.button(ctl, {
				name = key .. "_Toggle", style = if on then "on" else "ghost", size = UDim2.fromOffset(sw, rowH - 8), radius = (rowH - 8) // 2,
				anchor = Vector2.new(1, 0.5), pos = UDim2.new(1, 0, 0.5, 0),
				onActivate = function()
					self:set(key, not on)
				end,
			})
			local kd = rowH - 16
			local knob = UIKit.circle(b, kd, { BackgroundTransparency = 0, BackgroundColor3 = if on then C.cyan else C.muted })
			knob.Position = UDim2.new(if on then 1 else 0, if on then -(kd / 2 + 4) else kd / 2 + 4, 0.5, 0)
			buttons = { b }
		end
		UIKit.linkH(buttons)
		table.insert(rows, buttons)
		y += rowH + (if P then 6 else 10)
	end
	y = self:renderCodes(body, W, y, rows, rowH)
	body.CanvasSize = UDim2.fromOffset(0, y)
	-- gamepad: rows link up / down (first control of each row)
	for i, r in rows do
		for _, b in r do
			b.NextSelectionUp = if rows[i - 1] then rows[i - 1][1] else self.shell.close
			b.NextSelectionDown = if rows[i + 1] then rows[i + 1][1] else nil
		end
	end
	self.shell.close.NextSelectionDown = rows[1] and rows[1][1]
	ui.defaultButton = rows[1] and rows[1][1] or self.shell.close
	if ui.input == "Gamepad" then
		local target = (selName and self.shell.panel:FindFirstChild(selName, true)) or ui.defaultButton
		pcall(function()
			GuiService.SelectedObject = target
		end)
	end
end

-- FREE CAM (2026-11-13, user: "in settings also let players go in free cam"): the first row of the settings (11-14: "put
-- it at top of settings"), the same shape
-- (icon, one word, the control at the right: a button where the switches sit). A press closes the settings and starts
-- the free cam (Controllers/FreeCamController.enter: it closes this panel itself; where it may not run, the panel stays
-- and a notice says why). Only out in the world (FreeCamConfig.Modes): the title screen's settings have no row.
-- Returns the next y.
function SettingsPanel:renderFreeCam(body: Instance, W: number, y: number, rows: { { any } }, rowH: number, cw: number): number
	local ui, P = self.ui, self.ui.phone
	local okC, FC = pcall(function(): any
		return require(UIKit.Shared:WaitForChild("FreeCamConfig") :: any)
	end)
	local player = game:GetService("Players").LocalPlayer
	local mode = SettingsPanel.debugMode or (player and player:GetAttribute("ClientMode")) -- (debugMode: Studio checks)
	if not okC or type(FC) ~= "table" or not FC.Modes[mode or ""] then
		return y
	end
	local row = frame(body, { Name = "Row_freeCam", Size = UDim2.fromOffset(W, rowH), Position = UDim2.fromOffset(4, y) })
	ShopIcons.draw("freecam", row, if P then 20 else 24, C.silver, UDim2.new(0, rowH / 2, 0.5, 0))
	label(row, "FREE CAM", if P then 11 else 13, F.label, C.silver, { Size = UDim2.new(1, -(cw + rowH + 10), 1, 0), Position = UDim2.fromOffset(rowH + 2, 0) })
	local sw = if P then 64 else 76
	local go = self.shell.button(row, {
		name = "freeCam_Go", style = "secondary", size = UDim2.fromOffset(sw, rowH - 8), radius = (rowH - 8) // 2,
		anchor = Vector2.new(1, 0.5), pos = UDim2.new(1, -4, 0.5, 0),
		onActivate = function()
			local m = script.Parent.Parent:FindFirstChild("Controllers")
			m = m and m:FindFirstChild("FreeCamController")
			local ok, mod = pcall(require, m :: any)
			if ok and type(mod) == "table" and mod.enter then
				mod.enter()
			end
		end,
	})
	UIKit.chevron(go, "right", math.floor((rowH - 8) * 0.5), if P then 3 else 4, C.silver)
	UIKit.style(go)
	table.insert(rows, { go })
	return y + rowH + (if P then 6 else 10)
end

-- ([MAPS] Testing Server; user: "make it so it also can change the map", one place per map; "dont make any thing locked") THE
-- MAPS: one row per place the experience has (the ReplicatedStorage attribute MapsPlaces, kept by Services/MapsService): the
-- one you are in is cyan with a tick, each other has a button that sends you there (in Studio a teleport can't run). Nothing
-- is locked: a map that is no place of the experience yet has no row. The same as the bar at the top of the screen
-- (Controllers/MapsBarController). Day / night on every map: the NIGHT row below.
function SettingsPanel:renderMaps(body: Instance, W: number, y: number, rows: { { any } }, rowH: number, cw: number): number
	local P = self.ui.phone
	local okM, Maps = pcall(function(): any
		return require(UIKit.Shared:WaitForChild("MapsServer") :: any)
	end)
	if not okM or type(Maps) ~= "table" or not Maps.Enabled then
		return y
	end
	local RS = game:GetService("ReplicatedStorage")
	local okL, list = pcall(function(): any
		return game:GetService("HttpService"):JSONDecode(RS:GetAttribute("MapsPlaces") :: any)
	end)
	if not okL or type(list) ~= "table" or #list == 0 then
		list = { { id = game.PlaceId, name = game.Name } }
	end
	for _, m in list do
		local id = tonumber(m.id) or 0
		local here = id == game.PlaceId
		local tone = if here then C.cyan else C.silver
		local row = frame(body, { Name = "Row_map_" .. tostring(id), Size = UDim2.fromOffset(W, rowH), Position = UDim2.fromOffset(4, y) })
		ShopIcons.draw("city", row, if P then 20 else 24, tone, UDim2.new(0, rowH / 2, 0.5, 0))
		label(row, Maps.label(id, tostring(m.name)), if P then 11 else 13, F.label, tone, { Size = UDim2.new(1, -(cw + rowH + 10), 1, 0), Position = UDim2.fromOffset(rowH + 2, 0) })
		local sw = if P then 64 else 76
		if here then
			ShopIcons.draw("check", row, if P then 18 else 22, C.cyan, UDim2.new(1, -4 - sw / 2, 0.5, 0))
		else
			local go = self.shell.button(row, {
				name = "map_Go_" .. tostring(id), style = "secondary", size = UDim2.fromOffset(sw, rowH - 8), radius = (rowH - 8) // 2,
				anchor = Vector2.new(1, 0.5), pos = UDim2.new(1, -4, 0.5, 0),
				onActivate = function()
					local remote = RS:FindFirstChild("MapsGo")
					if remote and remote:IsA("RemoteEvent") then
						remote:FireServer(id)
					end
				end,
			})
			UIKit.chevron(go, "right", math.floor((rowH - 8) * 0.5), if P then 3 else 4, C.silver)
			UIKit.style(go)
			table.insert(rows, { go })
		end
		y += rowH + (if P then 6 else 10)
	end
	return y
end

-- CODES, under the setting rows (see the top). Returns the next y.
function SettingsPanel:renderCodes(body: Instance, W: number, y: number, rows: { { any } }, rowH: number): number
	local ui, P = self.ui, self.ui.phone
	y += if P then 4 else 8
	local head = frame(body, { Name = "Row_codes", Size = UDim2.fromOffset(W, rowH), Position = UDim2.fromOffset(4, y) })
	ShopIcons.draw("codes", head, if P then 20 else 24, C.silver, UDim2.new(0, rowH / 2, 0.5, 0))
	label(head, "CODES", if P then 11 else 13, F.label, C.silver, { Size = UDim2.new(1, -(rowH + 10), 1, 0), Position = UDim2.fromOffset(rowH + 2, 0) })
	y += rowH + (if P then 2 else 4)
	-- the community line: the Discord icon (only where Roblox allows it, see the top), then the words; no card behind
	-- it and nothing to press
	local lineH = if P then 30 else 36
	local join = frame(body, { Name = "Codes_Join", Size = UDim2.fromOffset(W, lineH), Position = UDim2.fromOffset(4, y) })
	local group = frame(join, {
		Name = "Group", AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromScale(0, 1),
		AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0),
	})
	UIKit.list(group, "x", 8, Enum.HorizontalAlignment.Center, Enum.VerticalAlignment.Center)
	local function discordShown(): boolean
		local d = SettingsPanel.debugDiscord
		if d ~= nil then
			return d == true
		end
		if RunService:IsStudio() then
			return true -- (Studio's policy allows no external links, see the top: a test always shows it; live players by their policy)
		end
		return discord.ok
	end
	local em = math.floor(lineH * 0.72)
	local icon = UIKit.new("ImageLabel", {
		Name = "Discord", BackgroundTransparency = 1, Size = UDim2.fromOffset(em, em), ScaleType = Enum.ScaleType.Fit,
		Image = DISCORD_ICON, LayoutOrder = 1, Visible = discordShown(),
	}, group)
	if not discord.known and SettingsPanel.debugDiscord == nil then
		-- (the policy hasn't answered yet: show the icon once it does, if allowed)
		task.spawn(function()
			while not discord.known and icon.Parent do
				task.wait(0.2)
			end
			if icon.Parent then
				icon.Visible = discordShown()
			end
		end)
	end
	label(group, CodeConfig.Line, if P then 11 else 13, F.display, C.silver, {
		Name = "Line", AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromScale(0, 1), LayoutOrder = 2,
	})
	y += lineH + (if P then 6 else 10)
	-- the box and REDEEM
	local bw = if P then 104 else 132
	local row = frame(body, { Name = "Codes_Row", Size = UDim2.fromOffset(W, rowH), Position = UDim2.fromOffset(4, y) })
	local field = TextField.new(self.shell.button, row, {
		name = "Codes_Box", size = UDim2.fromOffset(W - bw - 8, rowH), placeholder = "CODE", text = self.codeText or "",
		textSize = if P then 13 else 15,
		filter = function(t: string): string
			return string.sub(string.upper((string.gsub(t, "[^%w_%-]", ""))), 1, CodeConfig.MaxLength)
		end,
		onChange = function(t: string)
			self.codeText = t
		end,
		onEnter = function()
			self:redeem()
		end,
	})
	local redeem = self.shell.button(row, {
		name = "Codes_Redeem", text = "REDEEM", style = "primary", font = F.display, textSize = if P then 11 else 13,
		size = UDim2.fromOffset(bw, rowH), anchor = Vector2.new(1, 0), pos = UDim2.new(1, 0, 0, 0), radius = 8,
		onActivate = function()
			self:redeem()
		end,
	})
	self.codeBox = field.box
	y += rowH + 6
	-- the answer
	local ansH = if P then 20 else 24
	local ans = frame(body, { Name = "Codes_Answer", Size = UDim2.fromOffset(W, ansH), Position = UDim2.fromOffset(4, y) })
	UIKit.list(ans, "x", 10, Enum.HorizontalAlignment.Center, Enum.VerticalAlignment.Center)
	self.codeAnswer = ans
	self:showAnswer(self.codeLast)
	y += ansH + 8
	UIKit.linkH({ field.root, redeem })
	table.insert(rows, { field.root, redeem })
	return y
end

-- The answer under the code box: nil = nothing; { ok = true, gave = { ... } } = what it gave, side by side in green: cash (the cash
-- icon and the amount), each crate kind (its crate and xN), a timed cash boost (the HUD's own chip: its x and time, UI/CashChips), an
-- item (its slot's icon); an answer without `gave` (cash?, crate?, crates?) the same way. { ok = false, why } = why not (red). Kept
-- for redraws.
function SettingsPanel:showAnswer(res: any)
	self.codeLast = res
	local ans = self.codeAnswer
	if not ans or not ans.Parent then
		return
	end
	for _, c in ans:GetChildren() do
		if c:IsA("GuiObject") then
			c:Destroy()
		end
	end
	if type(res) ~= "table" then
		return
	end
	local size = if self.ui.phone then 13 else 15
	if res.ok then
		local gave = res.gave
		if type(gave) ~= "table" then
			gave = {}
			if type(res.cash) == "number" and res.cash > 0 then
				table.insert(gave, { kind = "cash", n = res.cash })
			end
			if type(res.crate) == "string" then
				table.insert(gave, { kind = "crate", id = res.crate, n = res.crates or 1 })
			end
		end
		for i, g in gave do
			if type(g) ~= "table" then
				continue
			end
			if g.kind == "cash" and type(g.n) == "number" then
				local m = ShopIcons.money(ans, g.n, size, GREEN, "+")
				m.LayoutOrder = i
			elseif g.kind == "crate" or g.kind == "item" then
				local box = frame(ans, { Name = "Gave_" .. tostring(g.kind), AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromScale(0, 1), LayoutOrder = i })
				UIKit.list(box, "x", 2, nil, Enum.VerticalAlignment.Center)
				local key = if g.kind == "crate" then (CRATE_ICON[tostring(g.id)] or "crate_street") else (SLOT_ICON[tostring(g.slot)] or "star")
				ShopIcons.draw(key, box, size + 8, GREEN).LayoutOrder = 1
				if g.kind == "crate" then
					label(box, "x" .. tostring(g.n or 1), size, F.display, GREEN, {
						AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromScale(0, 1), LayoutOrder = 2,
					})
				end
			elseif g.kind == "boost" and type(g.mult) == "number" and type(g.seconds) == "number" then
				local CC = cashChips()
				if CC then
					CC.draw(ans, ans.Size.Y.Offset, g.mult, g.seconds, size).LayoutOrder = i
				else
					label(ans, "x" .. tostring(g.mult), size, F.display, GREEN, {
						AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromScale(0, 1), LayoutOrder = i,
					})
				end
			end
		end
	else
		label(ans, CODE_WHY[res.why or "try"] or CODE_WHY.try, size, F.display, C.red, {
			AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromScale(0, 1),
		})
	end
end

function SettingsPanel:redeem()
	local text = self.codeText or ""
	if text == "" then
		UIKit.sound("error")
		return
	end
	if self.redeeming then
		return
	end
	self.redeeming = true
	task.spawn(function()
		local ok, res = pcall(Net.invoke, "RedeemCode", text)
		self.redeeming = false
		if not (ok and type(res) == "table") then
			res = { ok = false, why = "try" }
		end
		if res.ok then
			-- the escape reward's popup shows what it gave, with its own sounds (else the plain reward sound)
			if not rewardPopup(CodeConfig.normalize(text) or text, res) then
				UIKit.sound("reward")
			end
			self.codeText = ""
			if self.codeBox and self.codeBox.Parent then
				self.codeBox.Text = ""
			end
		else
			UIKit.sound("error")
		end
		self:showAnswer(res)
	end)
end

return SettingsPanel
