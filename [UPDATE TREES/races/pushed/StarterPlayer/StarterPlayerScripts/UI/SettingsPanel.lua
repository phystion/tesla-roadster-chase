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
-- Races local copy 2026-11-06: NEXT RACE NOTIFICATION (key races) and RACE INVITES (key raceInvites) rows; labels wrap /
-- shrink to fit their box (never larger than before).
local GuiService = game:GetService("GuiService")
local UserInputService = game:GetService("UserInputService")

local UIKit = require(script.Parent:WaitForChild("UIKit"))
local ShopIcons = require(script.Parent:WaitForChild("ShopIcons"))
local PanelHost = require(script.Parent:WaitForChild("PanelHost"))
local Slider = require(script.Parent:WaitForChild("Slider"))
local ProgressConfig = require(UIKit.Shared:WaitForChild("ProgressConfig"))

local C, F = UIKit.C, UIKit.F
local frame, label = UIKit.frame, UIKit.label

local SettingsPanel = {}
SettingsPanel.__index = SettingsPanel

local WORD = {
	sfxVolume = "SOUND", camera = "CAMERA", fov = "FOV", blur = "BLUR", graphics = "GRAPHICS", hideHud = "HIDE HUD",
	radioVolume = "MUSIC", hints = "HINTS", buttonSize = "BUTTONS", vibration = "VIBRATION", flyBoost = "FLY BOOST",
	-- races local copy 2026-11-06 (user: "for races in settings add option for Race Invites, and also Next Race Notification
	-- -> put that over Race Invites"; then "make next race notification in settings say Race Notification"): `races` is the
	-- scheduled races' row, `raceInvites` the invites' row under it
	races = "RACE NOTIFICATION", raceInvites = "RACE INVITES",
}
SettingsPanel.debugGamepad = nil :: boolean? -- Studio tests: true / false forces "a controller is connected"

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

function SettingsPanel:destroy()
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

return SettingsPanel
