--!strict
-- TextField: a typing box in the UI kit's look (cops reward timer + community + crew local copy, 2026-11-06): the
-- crew panel's invite code / crew name / tag boxes and SETTINGS > CODES' code box.
-- It is a ghost button holding a TextBox, so gamepad selection and PanelHost's A reach it (A starts typing: PanelHost
-- only presses registered buttons, and a bare TextBox can't be one) while a mouse or a finger types straight into the
-- box. A darker well sits inside the button's outline, the stroke a darker shade of the panel it sits on (UIKit's).
--   TextField.new(makeButton, parent, o) -> { root, box }
--   makeButton = the panel's registering button builder (shell.button); o = { name, size, pos, anchor, placeholder,
--   text, textSize, filter = (text) -> text (cleans what is typed as it is typed), onChange(text), onEnter() }
local UIKit = require(script.Parent:WaitForChild("UIKit"))

local C, F = UIKit.C, UIKit.F
local frame, corner = UIKit.frame, UIKit.corner

local TextField = {}

function TextField.new(makeButton: (Instance, any) -> any, parent: Instance, o: any): any
	local box: TextBox? = nil
	local root = makeButton(parent, {
		name = o.name, style = "ghost", size = o.size, pos = o.pos, anchor = o.anchor, radius = 8,
		onActivate = function()
			if box then
				box:CaptureFocus()
			end
		end,
	})
	local well = frame(root, {
		Name = "Well", BackgroundTransparency = 0.15, BackgroundColor3 = C.charcoal, Size = UDim2.new(1, -4, 1, -4),
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
	})
	corner(well, 7)
	local b = Instance.new("TextBox")
	b.Name = "Box"
	b.BackgroundTransparency = 1
	b.Size = UDim2.new(1, -16, 1, 0)
	b.Position = UDim2.fromOffset(8, 0)
	b.ClearTextOnFocus = false
	b.Font = F.display
	b.TextSize = math.max(8, math.floor((o.textSize or 14) * UIKit.textK + 0.5))
	b.TextColor3 = C.silver
	b.PlaceholderText = o.placeholder or ""
	b.PlaceholderColor3 = C.muted
	b.Text = o.text or ""
	b.TextXAlignment = Enum.TextXAlignment.Center
	b.ClipsDescendants = true
	b.Selectable = false
	b.ZIndex = 2
	b.Parent = root
	box = b
	local fixing = false
	b:GetPropertyChangedSignal("Text"):Connect(function()
		if fixing then
			return
		end
		local t = b.Text
		local f = if o.filter then o.filter(t) else t
		if f ~= t then
			fixing = true
			b.Text = f
			b.CursorPosition = #f + 1
			fixing = false
		end
		if o.onChange then
			o.onChange(b.Text)
		end
	end)
	b.FocusLost:Connect(function(enter: boolean)
		if enter and o.onEnter then
			o.onEnter()
		end
	end)
	return { root = root, box = b }
end

return TextField
