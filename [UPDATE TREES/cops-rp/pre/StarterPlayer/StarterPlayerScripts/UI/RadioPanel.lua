--!strict
-- RadioPanel: station colour bar, station name, song name, and four controls
-- (previous station, power, skip song, next station). Reads the car attributes
-- RadioOn / RadioStation / RadioSong on workspace.Cars.Roadster_<UserId>; sends
-- RadioStation(n), RadioSong(-1 | 1), RadioPower(bool). Opens from the HUD radio button (R and
-- D-pad up only turn the radio on and off: togglePower(); a gamepad opens it from the controller focus) and
-- folds away after a few idle seconds. Under the controls a long MUSIC volume bar (user:
-- "music adjustment should be a bar in the radio popup"): live while dragging
-- (SettingsController.preview), saved on release (setting radioVolume).
local UIKit = require(script.Parent:WaitForChild("UIKit"))
local Slider = require(script.Parent:WaitForChild("Slider"))
local ShopIcons = require(script.Parent:WaitForChild("ShopIcons"))
local C, F = UIKit.C, UIKit.F
local frame, label, corner, stroke, list, pad = UIKit.frame, UIKit.label, UIKit.corner, UIKit.stroke, UIKit.list, UIKit.pad
local X = UIKit.X

local IDLE_CLOSE = 8

local RadioPanel = {}
RadioPanel.__index = RadioPanel

function RadioPanel.new(ui: any, parent: Instance, order: number): any
	local self = setmetatable({}, RadioPanel) :: any
	self.ui = ui
	self.Config = ui.Config
	local P = ui.phone
	-- wide enough for the five round controls at touch size (44 px targets) plus the padding
	local W = math.max(if P then 250 else 290, 4 * ui:_t(if P then 36 else 40) + 3 * (if P then 6 else 8) + 2 * (if P then 10 else 12))
	local root = frame(parent, {
		Name = "Radio", Size = UDim2.fromOffset(W, 0), AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = order,
		BackgroundTransparency = 0.2, BackgroundColor3 = C.charcoal, Visible = false,
	})
	corner(root, 10)
	stroke(root, C.hair, 1, 0.2)
	pad(root, if P then 10 else 12, if P then 10 else 12, if P then 8 else 10, if P then 8 else 10)
	list(root, "y", if P then 6 else 8)
	self.root = root

	local head = frame(root, { Size = UDim2.new(1, 0, 0, if P then 34 else 40), LayoutOrder = 1 })
	self.colorBar = frame(head, { BackgroundTransparency = 0, BackgroundColor3 = C.cyan, Size = UDim2.new(0, 4, 1, 0) })
	corner(self.colorBar, 2)
	self.station = label(head, "", if P then 13 else 15, F.display, C.silver, {
		Position = UDim2.fromOffset(14, 0), Size = UDim2.new(1, -14, 0.55, 0), TextTruncate = Enum.TextTruncate.AtEnd,
	})
	self.song = label(head, "", if P then 13 else 15, F.body, C.muted, {
		Position = UDim2.new(0, 14, 0.55, 0), Size = UDim2.new(1, -14, 0.45, 0), TextTruncate = Enum.TextTruncate.AtEnd,
	})

	local h = ui:_t(if P then 36 else 40)
	local gap = if P then 6 else 8
	-- controls (user: "for the left and right arrows in radio, make them change song in the specific
	-- genre, and the double arrow changes the genre"; then "no need to add a << button"):
	-- < song, power, > song, >> next station (cycles through all and wraps)
	local row = frame(root, { Size = UDim2.new(1, 0, 0, h), LayoutOrder = 2 })
	list(row, "x", gap, Enum.HorizontalAlignment.Center)
	self.activate = {}
	local function control(name: string, order: number, draw: (any) -> (), fn: () -> ()): any
		local b
		b = UIKit.button(row, {
			name = name, style = "ghost", size = UDim2.fromOffset(h, h), radius = h // 2, selectable = false,
			onActivate = function()
				self:poke()
				fn()
			end,
		})
		b.LayoutOrder = order
		draw(b)
		UIKit.style(b)
		self.activate[b] = function()
			self:poke()
			UIKit.sound("click")
			fn()
		end
		return b
	end
	local isz = math.floor(h * 0.42)
	local function double(b: any, dir: string)
		local o = isz * 0.22
		UIKit.chevron(b, dir, isz, 2, C.silver, UDim2.new(0.5, -o, 0.5, 0))
		UIKit.chevron(b, dir, isz, 2, C.silver, UDim2.new(0.5, o, 0.5, 0))
	end
	control("PrevSong", 2, function(b)
		UIKit.chevron(b, "left", isz, 2, C.silver)
	end, function()
		pcall(ui.Net.send, "RadioSong", -1)
	end)
	self.power = control("Power", 3, function(b)
		UIKit.powerIcon(b, isz + 2, C.silver)
	end, function()
		pcall(ui.Net.send, "RadioPower", not self.on)
	end)
	self.prevSong = row:FindFirstChild("PrevSong")
	self.nextSong = control("NextSong", 4, function(b)
		UIKit.chevron(b, "right", isz, 2, C.silver)
	end, function()
		pcall(ui.Net.send, "RadioSong", 1)
	end)
	self.nextStation = control("NextStation", 5, function(b)
		double(b, "right")
	end, function()
		self:station_(1)
	end)
	-- music volume (user: "fix level bar so its positioned better length wise, clicking on the
	-- icon should mute it"): exactly as wide as the controls row above, the speaker button at its
	-- left end (tap = mute / unmute, saved as setting radioMuted; the volume is kept), the bar
	-- filling the rest
	local rowW = 4 * h + 3 * gap
	local vrow = frame(root, { Name = "Volume", Size = UDim2.new(1, 0, 0, h), LayoutOrder = 3 })
	local inner = frame(vrow, { Size = UDim2.fromOffset(rowW, h), AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0) })
	local SC = nil
	pcall(function()
		SC = require(script.Parent.Parent:WaitForChild("Controllers"):WaitForChild("SettingsController") :: any)
	end)
	self.SC = SC
	local mute = UIKit.button(inner, {
		name = "Mute", style = "ghost", size = UDim2.fromOffset(h, h), radius = h // 2, selectable = false,
		onActivate = function()
			self:poke()
			if SC then
				SC.set("radioMuted", not (SC.get("radioMuted") == true))
			end
			self:showMute()
		end,
	})
	ShopIcons.draw("music", mute, math.floor(h * 0.5), C.silver)
	local slash = frame(mute, {
		Name = "Slash", BackgroundTransparency = 0, BackgroundColor3 = C.red, Size = UDim2.fromOffset(3, math.floor(h * 0.62)),
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Rotation = 45, Visible = false, ZIndex = 3,
	})
	corner(slash, "full")
	UIKit.style(mute)
	self.mute, self.slash = mute, slash
	self.activate[mute] = function()
		self:poke()
		UIKit.sound("click")
		if SC then
			SC.set("radioMuted", not (SC.get("radioMuted") == true))
		end
		self:showMute()
	end
	local vol = (SC and SC.get("radioVolume")) or 1
	self.volume = Slider.new(inner, {
		name = "MusicVolume", size = UDim2.new(1, -(h + gap), 0, h), pos = UDim2.fromOffset(h + gap, 0), value = vol, steps = 20,
		onChange = function(x: number)
			self:poke()
			if SC and SC.preview then
				if SC.get("radioMuted") == true then
					SC.set("radioMuted", false) -- dragging the bar brings the sound back
				end
				SC.preview("radioVolume", x)
			end
			self:showMute()
		end,
		onCommit = function(x: number)
			self:poke()
			if SC then
				SC.set("radioVolume", x)
			end
		end,
	})
	self:showMute()
	self.on = false
	self.index = 1
	self:refresh()
	return self
end

-- The speaker: a red slash and a dimmed bar while muted.
function RadioPanel:showMute()
	local muted = self.SC ~= nil and self.SC.get("radioMuted") == true
	if self.slash then
		self.slash.Visible = muted
	end
	local fill = self.volume and self.volume.root:FindFirstChild("Fill", true)
	if fill and fill:IsA("Frame") then
		fill.BackgroundTransparency = if muted then 0.7 else 0
	end
end

function RadioPanel:car(): Instance?
	local cars = self.ui:_cars()
	local player = self.ui.player
	return cars and player and cars:FindFirstChild("Roadster_" .. player.UserId)
end

function RadioPanel:station_(step: number)
	local count = #self.Config.Radio
	if count == 0 then
		return
	end
	local n = (self.index - 1 + step) % count + 1
	pcall(self.ui.Net.send, "RadioStation", n)
end

function RadioPanel:poke()
	self.lastTouch = os.clock()
end

function RadioPanel:setOpen(open: boolean)
	self.root.Visible = open
	if open then
		self:poke()
		self:refresh()
	else
		self:padFocus(false)
	end
end

-- Gamepad (console): opened from the controller focus (RADIO + A), the popup takes the D-pad, A and B until closed:
-- D-pad moves a highlight over  < song | power | > song | >> station  /  mute | volume bar,
-- A presses, left / right on the bar change the volume, B (or D-pad up) closes. Driving's A
-- (FLY) is held off only while this is open.
local PAD_KEYS = { Enum.KeyCode.DPadLeft, Enum.KeyCode.DPadRight, Enum.KeyCode.DPadUp, Enum.KeyCode.DPadDown, Enum.KeyCode.ButtonA, Enum.KeyCode.ButtonB }
function RadioPanel:padItems(): { { any } }
	return {
		{ self.prevSong, self.power, self.nextSong, self.nextStation },
		{ self.mute, self.volume },
	}
end

function RadioPanel:padShow()
	local rows = self:padItems()
	for r, row in rows do
		for c, item in row do
			local on = self.padOn == true and r == self.padRow and c == self.padCol
			if type(item) == "table" and item.focus then
				item.focus(on)
			elseif typeof(item) == "Instance" then
				item:SetAttribute("Selected", on)
				UIKit.style(item)
			end
		end
	end
end

function RadioPanel:padFocus(on: boolean)
	local CAS = game:GetService("ContextActionService")
	if on == (self.padOn == true) then
		return
	end
	self.padOn = on
	-- the HUD's own keys stay off meanwhile (UIController reads UI.modal)
	if on then
		self.ui.modal = true
	else
		self.padClosedAt = os.clock()
		local okPH, PH = pcall(function()
			return require(script.Parent:WaitForChild("PanelHost") :: any)
		end)
		if not (okPH and PH and PH.current and PH.current()) then
			self.ui.modal = false
		end
	end
	if on then
		self.padRow, self.padCol = 1, 2 -- power
		CAS:BindActionAtPriority("RoadsterRadioPad", function(_, state, input)
			if state ~= Enum.UserInputState.Begin then
				return Enum.ContextActionResult.Sink
			end
			self:poke()
			local kc = input.KeyCode
			local rows = self:padItems()
			local item = rows[self.padRow][self.padCol]
			if kc == Enum.KeyCode.ButtonB then
				self:setOpen(false)
			elseif kc == Enum.KeyCode.DPadUp then
				if self.padRow == 1 then
					self:setOpen(false)
				else
					self.padRow, self.padCol = 1, math.min(self.padCol + 1, 4)
				end
			elseif kc == Enum.KeyCode.DPadDown then
				if self.padRow == 1 then
					self.padRow, self.padCol = 2, if self.padCol <= 1 then 1 else 2
				end
			elseif kc == Enum.KeyCode.DPadLeft or kc == Enum.KeyCode.DPadRight then
				local dir = if kc == Enum.KeyCode.DPadRight then 1 else -1
				if type(item) == "table" and item.step and not (dir < 0 and item.get() <= 0 and false) then
					if dir < 0 and self.padCol == 2 and item.get() <= 0 then
						self.padCol = 1
					else
						item.step(dir)
					end
				else
					self.padCol = math.clamp(self.padCol + dir, 1, #rows[self.padRow])
				end
			elseif kc == Enum.KeyCode.ButtonA then
				if typeof(item) == "Instance" and item:IsA("GuiButton") then
					local fn = self.activate and self.activate[item]
					if fn then
						fn()
					end
				end
			end
			self:padShow()
			return Enum.ContextActionResult.Sink
		end, false, Enum.ContextActionPriority.High.Value + 57, table.unpack(PAD_KEYS))
	else
		CAS:UnbindAction("RoadsterRadioPad")
	end
	self:padShow()
end

function RadioPanel:toggle()
	self:setOpen(not self.root.Visible)
end

-- On / off without the popup (a controller's D-pad up; an open popup just shows the change). Not
-- "power": self.power is the popup's power button. The extra true tells RadioService it came from
-- the controller's radio key: that radio moves on to the next station after a station's last song.
function RadioPanel:togglePower()
	local car = self:car()
	if not car then
		return
	end
	pcall(self.ui.Net.send, "RadioPower", car:GetAttribute("RadioOn") ~= true, true)
	if self.root.Visible then
		self:poke()
	end
end

function RadioPanel:songName(station: any, song: any): string
	if type(song) == "string" and tonumber(song) == nil then
		return song
	end
	local id = tonumber(song)
	if id and station then
		for _, s in station.songs or {} do
			if s.id == id then
				return s.name
			end
		end
	end
	return ""
end

-- Reads the car attributes (HUD calls this at ~5 Hz, and on open).
function RadioPanel:refresh()
	local car = self:car()
	local on = car and car:GetAttribute("RadioOn") == true or false
	local index = tonumber(car and car:GetAttribute("RadioStation")) or self.index
	local count = #self.Config.Radio
	if count > 0 then
		index = math.clamp(math.floor(index), 1, count)
	end
	self.on, self.index = on, index
	local station = self.Config.Radio[index]
	local color = if station and station.color then UIKit.colorOf(station.color) else C.cyan
	local ui = self.ui
	ui:_put(self.colorBar, "BackgroundColor3", if on then color else C.dim)
	ui:_put(self.station, "Text", if station then string.upper(station.name) else "RADIO")
	ui:_put(self.station, "TextColor3", if on then C.silver else C.muted)
	ui:_put(self.song, "Text", if on then self:songName(station, car and car:GetAttribute("RadioSong")) else "OFF")
	if self.powerOn ~= on then
		self.powerOn = on
		UIKit.style(self.power, if on then "on" else "ghost")
	end
	if self.root.Visible and os.clock() - (self.lastTouch or 0) > IDLE_CLOSE then
		self.root.Visible = false
		self:padFocus(false)
	end
end

function RadioPanel:destroy()
	self:padFocus(false)
	self.root:Destroy()
end

return RadioPanel
