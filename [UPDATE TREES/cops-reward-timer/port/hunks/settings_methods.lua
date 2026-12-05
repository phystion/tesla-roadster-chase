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
	UIKit.list(ans, "x", 6, Enum.HorizontalAlignment.Center, Enum.VerticalAlignment.Center)
	self.codeAnswer = ans
	self:showAnswer(self.codeLast)
	y += ansH + 8
	UIKit.linkH({ field.root, redeem })
	table.insert(rows, { field.root, redeem })
	return y
end

-- The answer under the code box: nil = nothing; { ok = true, cash?, crate?, crates? } = what it gave (green);
-- { ok = false, why } = why not (red). Kept for redraws.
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
		if type(res.cash) == "number" and res.cash > 0 then
			local m = ShopIcons.money(ans, res.cash, size, GREEN, "+")
			m.LayoutOrder = 1
		end
		if type(res.crate) == "string" then
			local key = if string.lower(res.crate) == "pro" then "crate_pro" else "crate_street"
			ShopIcons.draw(key, ans, size + 8, GREEN).LayoutOrder = 2
			label(ans, "x" .. tostring(res.crates or 1), size, F.display, GREEN, {
				AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromScale(0, 1), LayoutOrder = 3,
			})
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
			UIKit.sound("reward")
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

