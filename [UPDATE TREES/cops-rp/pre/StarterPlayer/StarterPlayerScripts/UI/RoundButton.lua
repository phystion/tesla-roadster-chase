--!strict
-- RoundButton: the round, jump-button-look button of the touch HUD (2026-10-31; TouchControls:pedal draws
-- GAS / BRAKE the same way: Roblox's own jump button, a black disc at 50 %, a thin white ring just inside
-- its edge at 60 %, the words white; pressed, the disc turns white with a dark rim and dark words) as one
-- builder for the other round HUD buttons: DRIFT (UI/DriftButton) and TELEPORT / TO ROAD (UI/RoadButton)
-- (user, 2026-10-31: "add a button in similar style that appears which says Teleport to Road", "add a
-- button for drift"). The words use TouchControls' shared word size share and transparency, so every
-- round button reads alike (user: "make text consistent", "make it proportional remember").
--   RoundButton.new(parent, opts) -> r      opts: name, d (diameter), words { string } (1 or 2 lines),
--       wordSize? (default TouchControls.wordSize(d)), anchor?, pos?, zindex?
--     r.button (TextButton), r:setDown(on) (the pressed look), r:destroy()
--   RoundButton.hold(button, onChange(down)) -> release()   a press held by one finger / the mouse,
--       released when THAT input ends anywhere, the window loses focus or the button leaves the game (the
--       touch BOOST / FLY rule, Hud:gauge); onChange(false) always follows an onChange(true)
--   RoundButton.tap(button, onTap)   a tap / click (Activated), at most one per 0.3 s
local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")

local UIKit = require(script.Parent:WaitForChild("UIKit"))
local C, F = UIKit.C, UIKit.F
local frame, label, corner, stroke = UIKit.frame, UIKit.label, UIKit.corner, UIKit.stroke

local RoundButton = {}
RoundButton.__index = RoundButton

local DARK, LIGHT = Color3.new(0, 0, 0), Color3.fromRGB(248, 248, 248) -- the jump button's two colours (TouchControls)
-- Studio's device emulator: one pointer, and a focusing click can start a touch whose end never arrives
-- (Hud's EMULATED): a held press also ends when any other click / touch starts
local EMULATED = RunService:IsStudio()

local TC: any = nil
local function touchControls(): any
	if TC == nil then
		local ok, mod = pcall(function()
			return require(script.Parent:WaitForChild("TouchControls") :: any)
		end)
		TC = if ok and type(mod) == "table" then mod else false
	end
	return TC or nil
end

-- the shared word size of the round buttons for a ring / button of diameter d (TouchControls.wordSize)
function RoundButton.wordSize(d: number): number
	local tc = touchControls()
	if tc and type(tc.wordSize) == "function" then
		return tc.wordSize(d)
	end
	return math.floor(d * 0.15)
end

local function wordTransparency(): number
	local tc = touchControls()
	return if tc and type(tc.WORD_TRANSPARENCY) == "number" then tc.WORD_TRANSPARENCY else 0.2
end

function RoundButton.new(parent: Instance, opts: any): any
	local d = math.floor(opts.d)
	local btn: any = UIKit.new("TextButton", {
		Name = opts.name or "Round", Text = "", AutoButtonColor = false, Selectable = false, BorderSizePixel = 0,
		BackgroundColor3 = DARK, BackgroundTransparency = 0.5, Size = UDim2.fromOffset(d, d),
		AnchorPoint = opts.anchor or Vector2.new(0.5, 0.5), Position = opts.pos or UDim2.fromScale(0.5, 0.5), ZIndex = opts.zindex or 1,
	}, parent)
	corner(btn, "full")
	-- the jump button's ring: a thin white line just inside the edge (a dark rim at the very edge instead
	-- while pressed)
	local inset = math.max(1, math.floor(d * 0.02 + 0.5))
	local ring = frame(btn, { Name = "Ring", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(1, -2 * inset, 1, -2 * inset) })
	corner(ring, "full")
	local ringStroke = stroke(ring, C.white, math.max(1.5, d * 0.02), 0.6)
	local rim = frame(btn, { Name = "Rim", Size = UDim2.fromScale(1, 1), Visible = false })
	corner(rim, "full")
	stroke(rim, DARK, math.max(1.5, d * 0.022), 0.5)
	-- the words, centred: one line, or two close together (a short second line sits under the first)
	local words = opts.words or {}
	local ws = math.floor(opts.wordSize or RoundButton.wordSize(d))
	local wt = wordTransparency()
	local texts = {}
	local lineH = ws + 4
	local n = #words
	for i, w in words do
		local dy = (i - (n + 1) / 2) * (ws + 3)
		local t = label(btn, w, ws, F.display, C.white, {
			Name = "Word" .. i, TextXAlignment = UIKit.CENTER, AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0.5, 0, 0.5, math.floor(dy + 0.5)), Size = UDim2.new(0.86, 0, 0, lineH),
			TextTransparency = wt, Interactable = false, TextScaled = true,
		})
		-- TextScaled shrinks a long word to the disc's width, never above the shared word size
		local cap = Instance.new("UITextSizeConstraint")
		cap.MaxTextSize = math.max(1, math.floor(t.TextSize))
		cap.MinTextSize = math.max(1, math.floor(ws * 0.6))
		cap.Parent = t
		table.insert(texts, t)
	end
	local self = setmetatable({ button = btn, d = d, down = false }, RoundButton) :: any
	self.look = function(down: boolean)
		if not btn.Parent then
			return
		end
		btn.BackgroundColor3 = if down then LIGHT else DARK
		btn.BackgroundTransparency = if down then 0.6 else 0.5
		ringStroke.Enabled = not down
		rim.Visible = down
		for _, t in texts do
			t.TextColor3 = if down then DARK else C.white
			t.TextTransparency = if down then 0.3 else wt
		end
	end
	return self
end

function RoundButton:setDown(on: boolean)
	on = on == true
	if on ~= self.down then
		self.down = on
		self.look(on)
	end
end

function RoundButton:destroy()
	self.button:Destroy()
end

local function pointer(input: InputObject): boolean
	return input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1
end

function RoundButton.hold(button: GuiButton, onChange: (boolean) -> ()): () -> ()
	local holding: InputObject? = nil
	local watch: { RBXScriptConnection } = {}
	local function release()
		for _, cn in watch do
			cn:Disconnect()
		end
		table.clear(watch)
		if holding then
			holding = nil
			onChange(false)
		end
	end
	local function ends(input: InputObject): boolean
		local h = holding
		return h ~= nil and (input == h or input.UserInputType == Enum.UserInputType.MouseButton1 and h.UserInputType == Enum.UserInputType.MouseButton1)
	end
	button.InputBegan:Connect(function(input: InputObject)
		if not pointer(input) or holding then
			return
		end
		holding = input
		onChange(true)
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
			if not h or h.UserInputState == Enum.UserInputState.End or h.UserInputState == Enum.UserInputState.Cancel or not button:IsDescendantOf(game) then
				release()
			end
		end))
	end)
	button.InputEnded:Connect(function(input: InputObject)
		if ends(input) then
			release()
		end
	end)
	return release
end

function RoundButton.tap(button: GuiButton, onTap: () -> ())
	local last = -math.huge
	button.Activated:Connect(function()
		local now = os.clock()
		if now - last < 0.3 then
			return
		end
		last = now
		onTap()
	end)
end

return RoundButton
