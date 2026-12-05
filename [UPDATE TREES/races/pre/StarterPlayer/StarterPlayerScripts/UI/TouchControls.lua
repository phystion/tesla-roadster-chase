--!strict
-- TouchControls: analog steering pad (bottom-left) and the round GAS / BRAKE buttons (bottom-right).
-- Each finger is tracked by its own InputObject, released on End, Cancel, TouchEnded and
-- window focus loss. Feeds DriveController.setTouch(throttle, steer, stickY, true) whenever a
-- value changes (the last argument: touch controls are on, Arcade's TouchAir in the air). The action
-- buttons (BOOST, FLY) are HUD gauges (Hud.lua).
-- While the car flies the pad morphs into a round 2D joystick (user: "make it when user flys the
-- left side turns into a normal joystick"): up (with GAS) leans the car a little forward and pushes it
-- forward; down (with BRAKE) and the sides fly it as on a keyboard / gamepad (nose up, bank and turn),
-- fed to DriveController.setTouch(throttle, steer, stickY); Hud:step
-- calls setFlight(on) when the car starts flying and setFlight(false) on landing.
-- GAS / BRAKE (2026-10-31, user: "on mobile and tablet, we want to change break and gas pedals to
-- circular up arrow and back arrow buttons kind of like in the referenced image. Make them similar
-- style to jump buttons but add text to them. Then obviously on touch make them highlight like a
-- native jump button would. Make sure its properly scaled for mobile and tablet"): drawn like Roblox's
-- own jump button (textures/ui/Input/JumpButtonRegular / Pressed: a black disc at 50 %, a thin white
-- ring at 40 % just inside its edge, the glyph white; pressed, the disc turns white at 40 % with a
-- black rim and a black glyph), an arrow + one word inside: GAS (up, the big one) and BRAKE (down; it reads
-- REVERSE while the car stands still or rolls backward: setBrakeWord).
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")

local UIKit = require(script.Parent:WaitForChild("UIKit"))
local C, F = UIKit.C, UIKit.F
local frame, label, corner, stroke = UIKit.frame, UIKit.label, UIKit.corner, UIKit.stroke

local TouchControls = {}
TouchControls.__index = TouchControls

local function pressInput(input: InputObject): boolean
	return input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1
end

-- GAS / BRAKE are sized from the round BOOST / FLY buttons above them (their ring's outer diameter), in
-- the same proportions on every device (user, 2026-10-31: "make the gas and brake buttons bigger
-- especially on tablet make it proportional"): GAS 1.45x, BRAKE 1.12x the ring (GAS ~1.3x BRAKE, as in the
-- user's reference). iPhone 17 Pro ~100 / 77 px under 68 px rings; iPad 10th gen ~184 / 142 px under
-- 128 px rings. (Their first round sizes, 118 / 92 phone units and 120 / 94 x 1.3 elsewhere, were 1.22x /
-- 0.94x the rings on phones but only 1.12x / 0.88x on tablets. Until 2026-10-31 they were tall pedals:
-- phones 1.35x, tablets 1.3 x 1.5 after "brake and gas are so small", "too big", "just a little too big".)
TouchControls.GAS_K, TouchControls.BRAKE_K = 1.45, 1.12
-- One word size for GAS, BRAKE, BOOST and FLY (user: "for fly and boost make text consistent to brake
-- and gas"): this share of the ring; the look is shared too (white at 20 %, dark while pressed / burning).
-- 0.15 since the user's "make sure boost text isnt too big where it clips" (0.17, then 0.19, put "BOOST"'s
-- lower corners over its core's edge; Hud:gauge also lifts the word a little)
TouchControls.WORD_K = 0.15
TouchControls.WORD_TRANSPARENCY = 0.2

-- The BOOST / FLY ring diameter Hud draws on touch: Hud.buildBottom's core (84 phones / 92, 1.3x on
-- tablets) + Hud:gauge's tick band (14 / 16, same 1.3x). Hud passes the real one (opts.ring).
function TouchControls.ringFor(ui: any): number
	local TB = if (ui.tabletK or 1) > 1 then 1.3 else 1
	return math.floor((if ui.phone then 84 else 92) * TB) + math.floor((if ui.phone then 14 else 16) * TB)
end

function TouchControls.wordSize(ring: number): number
	return math.floor(ring * TouchControls.WORD_K)
end

-- Sizes of the steering pad and the GAS / BRAKE buttons: pw, ph (pad), then GAS and BRAKE as width,
-- height (the round buttons: both their diameter). ring = the BOOST / FLY ring (default ringFor).
-- Phones: the pad 1.2x; tablets: the pad 1.5x (ui.tabletK).
function TouchControls.sizes(ui: any, ring: number?): (number, number, number, number, number, number)
	local P = ui.phone
	local k = if P then 1.2 else 1
	local pw = math.max(math.floor((if P then 230 else 260) * k), math.ceil(100 / ui.scale))
	local ph = math.max(math.floor((if P then 110 else 120) * k), math.ceil(100 / ui.scale))
	local T = ui.tabletK or 1
	if T ~= 1 then
		pw, ph = math.floor(pw * T), math.floor(ph * T)
	end
	local r = ring or TouchControls.ringFor(ui)
	local gd, bd = math.floor(r * TouchControls.GAS_K), math.floor(r * TouchControls.BRAKE_K)
	return pw, ph, gd, gd, bd, bd
end

-- opts: padBottom (the pad's distance from the bottom: the cash bar sits under it on phones),
--       mR (right margin of GAS / BRAKE: phones hug the safe-area edge), ring (the BOOST / FLY ring
--       diameter: GAS / BRAKE and the words are sized from it)
function TouchControls.new(ui: any, parent: Instance, m: number, opts: any?): any
	local padBottom = (opts and opts.padBottom) or m
	local mR = (opts and opts.mR) or m
	local ring = (opts and opts.ring) or TouchControls.ringFor(ui)
	local self = setmetatable({}, TouchControls) :: any
	self.ui = ui
	self.conns = {}
	self.steer, self.gas, self.brake = 0, false, false
	self.stickY = 0
	self.flight = false
	self.sent = { 0, 0, 0 }
	self.wordSize = TouchControls.wordSize(ring)
	local P = ui.phone

	-- Steering pad.
	local pw, ph, gw, gh, bw, bh = TouchControls.sizes(ui, ring)
	local padBtn: any = UIKit.new("TextButton", {
		Name = "SteerPad", Text = "", AutoButtonColor = false, Selectable = false, BorderSizePixel = 0,
		BackgroundColor3 = C.panel, BackgroundTransparency = 0.35, Size = UDim2.fromOffset(pw, ph),
		-- anchored on its CENTRE (= the ball's rest point), so the flight joystick grows and shrinks
		-- around the ball and the thumb never jumps at the switch (user: "the middle of the joystick
		-- when player is flying ... needs to be exactly where the left and right ball is")
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0, m + pw / 2, 1, -(padBottom + ph / 2)),
	}, parent)
	self.cx, self.cyB = m + pw / 2, padBottom + ph / 2 -- the ball's centre: from the left / from the bottom
	self.padCorner = corner(padBtn, 22)
	self.padStroke = stroke(padBtn, C.hair, 1.5)
	-- the left / right pad's own marks (faded out while it is the flight joystick)
	local deco = frame(padBtn, { Name = "PadMarks", Size = UDim2.fromScale(1, 1) })
	frame(deco, { BackgroundTransparency = 0, BackgroundColor3 = C.hair, Size = UDim2.new(1, -ph, 0, 2), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5) })
	UIKit.chevron(deco, "left", math.floor(ph * 0.3), if P then 4 else 5, C.muted, UDim2.new(0, math.floor(ph * 0.28), 0.5, 0))
	UIKit.chevron(deco, "right", math.floor(ph * 0.3), if P then 4 else 5, C.muted, UDim2.new(1, -math.floor(ph * 0.28), 0.5, 0))
	self.padMarks = deco
	-- the joystick's own marks: a ring and four small ticks (hidden until flying)
	local joy = frame(padBtn, { Name = "JoyMarks", Size = UDim2.fromScale(1, 1), Visible = false })
	local ring = UIKit.circle(joy, 10, { Size = UDim2.fromScale(0.78, 0.78) })
	stroke(ring, C.hair, 1.5, 0.2)
	for i = 0, 3 do
		local a = math.rad(i * 90)
		frame(joy, {
			BackgroundTransparency = 0.2, BackgroundColor3 = C.muted, Size = UDim2.fromOffset(6, 6), AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5 + math.sin(a) * 0.45, 0.5 - math.cos(a) * 0.45),
		})
	end
	self.joyMarks = joy
	self.pw, self.ph = pw, ph
	local thumb = UIKit.circle(padBtn, math.floor(ph * 0.62), { BackgroundTransparency = 0.05, BackgroundColor3 = C.raised, ZIndex = 2 })
	self.thumbStroke = stroke(thumb, C.silver, 2, 0.2)
	self.thumb, self.pad, self.padW = thumb, padBtn, pw
	self.thumbTravel = (pw - ph) / 2

	padBtn.InputBegan:Connect(function(input: InputObject)
		if not pressInput(input) or self.steerInput then
			return
		end
		self.steerInput = input
		self:steerFrom(input)
		self:watchEnd(input, function()
			if self.steerInput == input then
				self.steerInput = nil
				if self.flight then
					self:setStick(0, 0) -- springs back
				else
					self:setSteer(0)
				end
			end
		end)
	end)
	table.insert(self.conns, UserInputService.InputChanged:Connect(function(input: InputObject)
		if input == self.steerInput or (self.steerInput and input.UserInputType == Enum.UserInputType.MouseMovement and self.steerInput.UserInputType == Enum.UserInputType.MouseButton1) then
			self:steerFrom(input)
		end
	end))

	-- GAS (the big one, in the corner) and BRAKE beside it, bottoms level.
	self.gasBtn = self:pedal(parent, "GAS", gw, UDim2.new(1, -mR, 1, -m), "gas")
	local pg = math.floor(10 * (ui.tabletK or 1)) -- the gap between the two
	self.brakeBtn = self:pedal(parent, "BRAKE", bw, UDim2.new(1, -(mR + gw + pg), 1, -m), "brake")
	self.padH = ph
	self.clusterW = gw + pg + bw
	self.gasH, self.brakeH, self.pedalW = gh, bh, gw

	table.insert(self.conns, UserInputService.TouchEnded:Connect(function(input: InputObject)
		self:ended(input)
	end))
	self:push() -- tells DriveController the touch controls are on (level flight)
	return self
end

-- the user's arrow (decal 302248703 = image 302248702, also the tutorial's): a white triangle with a
-- wide base pointing DOWN at Rotation 0, filling 88 % x 45 % of its square, centred
local ARROW_IMAGE = "rbxassetid://302248702"
TouchControls.ARROW_IMAGE = ARROW_IMAGE
local DARK, LIGHT = Color3.new(0, 0, 0), Color3.fromRGB(248, 248, 248) -- the jump button's two colours

-- One round button (d = diameter, pos = its bottom-right corner). GAS: an up arrow, BRAKE: a down
-- arrow ("back"), the word under it.
function TouchControls:pedal(parent: Instance, word: string, d: number, pos: UDim2, key: string): any
	local btn: any = UIKit.new("TextButton", {
		Name = "Pedal_" .. word, Text = "", AutoButtonColor = false, Selectable = false, BorderSizePixel = 0,
		BackgroundColor3 = DARK, BackgroundTransparency = 0.5, Size = UDim2.fromOffset(d, d), AnchorPoint = Vector2.new(1, 1), Position = pos,
	}, parent)
	corner(btn, "full")
	-- the jump button's ring: a thin white line just inside the edge (gone when pressed, when a dark rim
	-- runs round the very edge instead)
	local inset = math.max(1, math.floor(d * 0.02 + 0.5))
	local ring = frame(btn, { Name = "Ring", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(1, -2 * inset, 1, -2 * inset) })
	corner(ring, "full")
	local ringStroke = stroke(ring, C.white, math.max(1.5, d * 0.02), 0.6)
	local rim = frame(btn, { Name = "Rim", Size = UDim2.fromScale(1, 1), Visible = false })
	corner(rim, "full")
	stroke(rim, DARK, math.max(1.5, d * 0.022), 0.5)
	-- the arrow: the image stretched a little taller than its own shape (~1 : 0.75, closer to the
	-- reference's arrows than its flat 2 : 1), its middle 40 % down the disc
	local arrow = UIKit.new("ImageLabel", {
		Name = "Arrow", BackgroundTransparency = 1, Image = ARROW_IMAGE, ImageColor3 = C.white, ImageTransparency = 0.35,
		ScaleType = Enum.ScaleType.Stretch, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.4),
		Size = UDim2.fromScale(0.34, 0.5), Rotation = if key == "gas" then 180 else 0, Interactable = false,
	}, btn)
	local text = label(btn, word, self.wordSize, F.display, C.white, {
		Name = "Word", TextXAlignment = UIKit.CENTER, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.71),
		Size = UDim2.new(0.84, 0, 0, self.wordSize + 4), TextTransparency = TouchControls.WORD_TRANSPARENCY, Interactable = false,
	})
	self[key .. "Word"] = text
	if key == "brake" then
		-- BRAKE / REVERSE (setBrakeWord): the longer word shrinks to the disc if it must, never past the shared size
		local cap = Instance.new("UITextSizeConstraint")
		cap.MaxTextSize = math.max(1, math.floor(text.TextSize))
		cap.Parent = text
		text.TextScaled = true
	end
	-- pressed: the jump button's pressed look (white disc, dark rim and glyph)
	local function look(down: boolean)
		if not btn.Parent then
			return
		end
		btn.BackgroundColor3 = if down then LIGHT else DARK
		btn.BackgroundTransparency = if down then 0.6 else 0.5
		ringStroke.Enabled = not down
		rim.Visible = down
		arrow.ImageColor3 = if down then DARK else C.white
		arrow.ImageTransparency = if down then 0.45 else 0.35
		text.TextColor3 = if down then DARK else C.white
		text.TextTransparency = if down then 0.3 else TouchControls.WORD_TRANSPARENCY
	end
	self[key .. "Look"] = look
	btn.InputBegan:Connect(function(input: InputObject)
		if not pressInput(input) then
			return
		end
		self[key .. "Input"] = input
		self[key] = true
		look(true)
		self:push()
		self:watchEnd(input, function()
			if self[key .. "Input"] == input then
				self[key .. "Input"] = nil
				self[key] = false
				look(false)
				self:push()
			end
		end)
	end)
	return btn
end

-- BRAKE's word: REVERSE while the car stands still or rolls backward (Hud:step, from DriveController.state().forward;
-- 2026-10-31, user: "brake text should change to Reverse when stationary/reversing")
function TouchControls:setBrakeWord(reverse: boolean)
	reverse = reverse == true
	local w = self.brakeWord
	if w and self.brakeReverse ~= reverse then
		self.brakeReverse = reverse
		w.Text = if reverse then "REVERSE" else "BRAKE"
	end
end

function TouchControls:watchEnd(input: InputObject, onEnd: () -> ())
	local conn: RBXScriptConnection
	conn = input:GetPropertyChangedSignal("UserInputState"):Connect(function()
		local s = input.UserInputState
		if s == Enum.UserInputState.End or s == Enum.UserInputState.Cancel then
			conn:Disconnect()
			onEnd()
		end
	end)
	table.insert(self.conns, conn)
	self.enders = self.enders or {}
	self.enders[input] = onEnd
end

function TouchControls:ended(input: InputObject)
	local fn = self.enders and self.enders[input]
	if fn then
		self.enders[input] = nil
		fn()
	end
end

function TouchControls:steerFrom(input: InputObject)
	if self.flight then
		-- joystick: both axes, clamped to a circle
		local c = self.pad.AbsolutePosition + self.pad.AbsoluteSize / 2
		local travel = math.max(1, self.thumbTravel * self.ui.scale)
		local v = (Vector2.new(input.Position.X, input.Position.Y) - c) / travel
		if v.Magnitude > 1 then
			v = v.Unit
		end
		self:setStick(v.X, v.Y)
		return
	end
	local centre = self.pad.AbsolutePosition.X + self.pad.AbsoluteSize.X / 2
	local travel = math.max(1, self.thumbTravel * self.ui.scale)
	self:setSteer(math.clamp((input.Position.X - centre) / travel, -1, 1))
end

-- Flight joystick position (x right, y DOWN, -1..1): steer = x, stickY = -y (up = forward: on touch
-- the car moves, level, instead of nosing down like the gamepad's left stick does), the thumb follows.
function TouchControls:setStick(x: number, y: number)
	if math.abs(x) < 0.08 then
		x = 0
	end
	if math.abs(y) < 0.08 then
		y = 0
	end
	self.steer, self.stickY = x, -y
	self.thumb.Position = UDim2.new(0.5, x * self.thumbTravel, 0.5, y * self.thumbTravel)
	self.thumbStroke.Color = if x ~= 0 or y ~= 0 then C.cyan else C.silver
	self:push()
end

-- Morph between the left / right pad and the round flight joystick (0.22 s). Every held input on
-- the pad is let go first, so nothing stays stuck across the switch.
function TouchControls:setFlight(on: boolean, joyD: number?)
	on = on == true
	if on == self.flight then
		return
	end
	-- a finger already down on the pad keeps working across the switch (user: "if they switch to
	-- fly and dont take their thumb off the joystick should still be active"): the same touch
	-- drives the joystick from where it is now (and the pad again after landing); its end handler
	-- (watchEnd) reads self.flight when it lets go, so it springs back in whichever mode it ends
	local held = self.steerInput
	self.flight = on
	self.steer, self.stickY = 0, 0
	local pw, ph = self.pw, self.ph
	-- the joystick's size comes from Hud (room round the ball: column, cash bar, screen edges);
	-- user: "make the overall joystick bigger" (was ph * 1.15)
	local D = math.floor(joyD or ph * 1.5)
	local thumbD = if on then math.floor(D * 0.42) else math.floor(ph * 0.62)
	self.thumbTravel = if on then (D - thumbD) / 2 else (pw - ph) / 2
	self.thumb.Position = UDim2.fromScale(0.5, 0.5)
	self.thumbStroke.Color = C.silver
	local info = TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	TweenService:Create(self.thumb, info, { Size = UDim2.fromOffset(thumbD, thumbD) }):Play()
	TweenService:Create(self.pad, info, { Size = if on then UDim2.fromOffset(D, D) else UDim2.fromOffset(pw, ph) }):Play()
	if self.padCorner then
		TweenService:Create(self.padCorner, info, { CornerRadius = if on then UDim.new(0.5, 0) else UDim.new(0, 22) }):Play()
	end
	self.padMarks.Visible = not on
	self.joyMarks.Visible = on
	if held and (held.UserInputState == Enum.UserInputState.Begin or held.UserInputState == Enum.UserInputState.Change) then
		self:steerFrom(held)
	else
		self:push()
	end
end

function TouchControls:setSteer(v: number)
	if math.abs(v) < 0.06 then
		v = 0
	end
	self.steer = v
	self.thumb.Position = UDim2.new(0.5, v * self.thumbTravel, 0.5, 0)
	self.thumbStroke.Color = if v ~= 0 then C.cyan else C.silver
	self:push()
end

function TouchControls:push()
	local throttle = (if self.gas then 1 else 0) - (if self.brake then 1 else 0)
	local steer = math.floor(self.steer * 100 + 0.5) / 100
	local stickY = math.floor((self.stickY or 0) * 100 + 0.5) / 100
	if throttle ~= self.sent[1] or steer ~= self.sent[2] or stickY ~= self.sent[3] or self.sent[4] ~= true then
		self.sent = { throttle, steer, stickY, true }
		self.ui:_drive("setTouch", throttle, steer, stickY, true)
	end
end

function TouchControls:release()
	if self.enders then
		local fns = {}
		for _, fn in self.enders do
			table.insert(fns, fn)
		end
		self.enders = {}
		for _, fn in fns do
			fn()
		end
	end
	self.steerInput, self.gasInput, self.brakeInput = nil, nil, nil
	self.gas, self.brake = false, false
	if self.flight then
		self:setStick(0, 0)
	else
		self:setSteer(0)
	end
end

function TouchControls:destroy()
	self:release()
	for _, c in self.conns do
		c:Disconnect()
	end
	self.conns = {}
	self.ui:_drive("setTouch", 0, 0, 0, false) -- (and no touch controls: tilt control in the air again)
	self.pad:Destroy()
	self.gasBtn:Destroy()
	self.brakeBtn:Destroy()
end

return TouchControls
