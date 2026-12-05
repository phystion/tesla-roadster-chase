--!strict
-- Slider: a long, easy-to-drag volume bar (user: "on mobile the slider is too short in
-- settings"; "music adjustment should be a bar in the radio popup"). The whole row height is
-- the touch target: press anywhere on it to jump there, drag (mouse or finger) to slide, the
-- knob follows. onChange runs live while dragging, onCommit once on release (save then).
-- Gamepad: Slider.step(s, dir) nudges by one step (the owning panel maps D-pad left / right).
-- Slider.new(parent, { size: UDim2, pos: UDim2?, anchor: Vector2?, value: number (0..1),
--   steps: number?, color: Color3?, name: string?, onChange: (v) -> ()?, onCommit: (v) -> ()? })
--   -> { root, set(v), get() }
local UserInputService = game:GetService("UserInputService")

local UIKit = require(script.Parent:WaitForChild("UIKit"))

local C = UIKit.C
local frame, corner, stroke, new = UIKit.frame, UIKit.corner, UIKit.stroke, UIKit.new

local Slider = {}

local function pressInput(input: InputObject): boolean
	return input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch
end

function Slider.new(parent: Instance, o: any): any
	local steps = o.steps or 20
	local color = o.color or C.cyan
	local root: any = new("TextButton", {
		Name = o.name or "Slider", Text = "", AutoButtonColor = false, BackgroundTransparency = 1, BorderSizePixel = 0,
		Size = o.size, Position = o.pos or UDim2.new(), AnchorPoint = o.anchor or Vector2.zero, Selectable = true,
	}, parent)
	root.SelectionImageObject = UIKit.blank
	local h = root.Size.Y.Offset
	local kd = math.max(16, math.floor(h * 0.55)) -- knob
	local track = frame(root, {
		Name = "Track", BackgroundTransparency = 0, BackgroundColor3 = C.hair,
		AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, kd / 2, 0.5, 0), Size = UDim2.new(1, -kd, 0, math.max(6, math.floor(h * 0.16))),
	})
	corner(track, "full")
	local fill = frame(track, { Name = "Fill", BackgroundTransparency = 0, BackgroundColor3 = color, Size = UDim2.fromScale(0, 1) })
	corner(fill, "full")
	local knob = UIKit.circle(track, kd, { Name = "Knob", BackgroundTransparency = 0, BackgroundColor3 = C.white, ZIndex = 3 })
	local ks = stroke(knob, color, 2, 0)
	local self: any = { root = root, value = 0 }

	local function show(v: number)
		self.value = v
		fill.Size = UDim2.fromScale(v, 1)
		knob.Position = UDim2.new(v, 0, 0.5, 0)
	end
	local function quantise(v: number): number
		return math.clamp(math.floor(v * steps + 0.5) / steps, 0, 1)
	end
	function self.set(v: number)
		show(quantise(v))
	end
	function self.get(): number
		return self.value
	end
	function self.step(dir: number)
		local v = quantise(self.value + dir / steps)
		if v ~= self.value then
			show(v)
			if o.onChange then
				o.onChange(v)
			end
			if o.onCommit then
				o.onCommit(v)
			end
		end
	end

	local dragging: InputObject? = nil
	local function fromX(x: number)
		local ax, aw = track.AbsolutePosition.X, math.max(1, track.AbsoluteSize.X)
		local v = quantise((x - ax) / aw)
		if v ~= self.value then
			show(v)
			if o.onChange then
				o.onChange(v)
			end
		end
	end
	root.InputBegan:Connect(function(input: InputObject)
		if not pressInput(input) or dragging then
			return
		end
		dragging = input
		ks.Thickness = 3
		fromX(input.Position.X)
	end)
	local conns = {}
	table.insert(conns, UserInputService.InputChanged:Connect(function(input: InputObject)
		local d = dragging
		if not d then
			return
		end
		if input == d or (input.UserInputType == Enum.UserInputType.MouseMovement and d.UserInputType == Enum.UserInputType.MouseButton1) then
			fromX(input.Position.X)
		end
	end))
	table.insert(conns, UserInputService.InputEnded:Connect(function(input: InputObject)
		local d = dragging
		if d and (input == d or (input.UserInputType == Enum.UserInputType.MouseButton1 and d.UserInputType == Enum.UserInputType.MouseButton1)) then
			dragging = nil
			ks.Thickness = 2
			if o.onCommit then
				o.onCommit(self.value)
			end
		end
	end))
	root.Destroying:Connect(function()
		for _, c in conns do
			c:Disconnect()
		end
	end)
	function self.focus(on: boolean)
		ks.Color = if on then C.white else color
		knob.BackgroundColor3 = if on then color else C.white
		ks.Thickness = if on then 3 else 2
	end
	root.SelectionGained:Connect(function()
		self.focus(true)
	end)
	root.SelectionLost:Connect(function()
		self.focus(false)
	end)
	show(quantise(o.value or 0))
	return self
end

return Slider
