--!strict
-- HeistDevPanel (heist copy, coordinator, 2026-11-06): STUDIO ONLY. A small TELEPORT row at the bottom of the screen
-- in the user's play tests: one button per person in WHO, which puts you on foot next to them, facing them
-- (Services.HeistDevService). The user asked for it to decide who stays inside: "teleport me to each person and ill
-- tell you". Since their answer it lists the six they judged (Margo, Marv and Rosa moved outside, Sal and Theo stay
-- inside, Kenji's feet fixed), so they can check each one. Nothing is made outside Studio.
local HeistDevPanel = {}

-- who gets a button, and a readable name for their spot (else the spot's district)
local WHO = { "kenji", "margo", "marv", "rosa", "sal", "theo" }
local PLACE = {
	spot_tuning = "TUNING SHOP",
	spot_piercafe = "PIER CAFE",
	spot_fishmarket = "FISH MARKET",
	spot_parking = "PARKING GARAGE",
	spot_showroom = "SHOWROOM",
	spot_cornershop = "CORNER SHOP",
}

function HeistDevPanel:Start()
	local RunService = game:GetService("RunService")
	if not RunService:IsStudio() then
		return
	end
	local Players = game:GetService("Players")
	local ReplicatedStorage = game:GetService("ReplicatedStorage")
	local missions = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Missions")
	local Config = require(missions:WaitForChild("Config") :: ModuleScript) :: any
	local Places = require(missions:WaitForChild("Places") :: ModuleScript) :: any
	local remote = ReplicatedStorage:WaitForChild("HeistDevTeleport", 30) :: RemoteEvent?
	if not remote then
		return
	end

	local list = {}
	for _, id in WHO do
		local p = Config.People[id]
		local spot = p and Places.Spots[p.spot]
		if spot then
			table.insert(list, { id = id, name = p.name, place = PLACE[p.spot] or string.upper(spot.district or ""), color = p.color })
		end
	end
	table.sort(list, function(a, b)
		return a.name < b.name
	end)
	if #list == 0 then
		return
	end

	local gui = Instance.new("ScreenGui")
	gui.Name = "HeistDevPanel"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 55
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling

	local row = Instance.new("Frame")
	row.Name = "Row"
	row.AnchorPoint = Vector2.new(0.5, 1)
	row.Position = UDim2.new(0.5, 0, 1, -10)
	row.AutomaticSize = Enum.AutomaticSize.XY
	row.BackgroundColor3 = Color3.fromRGB(12, 13, 18)
	row.BackgroundTransparency = 0.25
	row.Parent = gui
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 10)
	corner.Parent = row
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft, pad.PaddingRight = UDim.new(0, 8), UDim.new(0, 8)
	pad.PaddingTop, pad.PaddingBottom = UDim.new(0, 6), UDim.new(0, 6)
	pad.Parent = row
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.VerticalAlignment = Enum.VerticalAlignment.Center
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0, 6)
	layout.Parent = row
	local scale = Instance.new("UIScale")
	scale.Parent = row

	local title = Instance.new("TextLabel")
	title.LayoutOrder = 0
	title.AutomaticSize = Enum.AutomaticSize.X
	title.Size = UDim2.fromOffset(0, 34)
	title.BackgroundTransparency = 1
	title.Font = Enum.Font.GothamBold
	title.TextSize = 12
	title.TextColor3 = Color3.fromRGB(150, 156, 170)
	title.Text = "TELEPORT\n(Studio)"
	title.Parent = row

	for i, e in list do
		local b = Instance.new("TextButton")
		b.Name = "TP_" .. e.id
		b.LayoutOrder = i
		b.AutomaticSize = Enum.AutomaticSize.X
		b.Size = UDim2.fromOffset(0, 34)
		b.BackgroundColor3 = Color3.fromRGB(28, 30, 38)
		b.AutoButtonColor = true
		b.Font = Enum.Font.GothamBold
		b.TextSize = 13
		b.TextColor3 = Color3.new(1, 1, 1)
		b.RichText = true
		b.Text = string.format('%s  <font size="11" color="#A0A6B4">%s</font>', e.name, e.place)
		local bc = Instance.new("UICorner")
		bc.CornerRadius = UDim.new(0, 8)
		bc.Parent = b
		local bp = Instance.new("UIPadding")
		bp.PaddingLeft, bp.PaddingRight = UDim.new(0, 10), UDim.new(0, 10)
		bp.Parent = b
		local stroke = Instance.new("UIStroke")
		stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		stroke.Color = e.color or Color3.fromRGB(95, 227, 255)
		stroke.Thickness = 1.5
		stroke.Parent = b
		b.Activated:Connect(function()
			(remote :: RemoteEvent):FireServer(e.id)
		end)
		b.Parent = row
	end

	-- never wider than the screen (phones): shrink the whole row to fit
	local function fit()
		local w = gui.AbsoluteSize.X
		local content = row.AbsoluteSize.X / math.max(scale.Scale, 0.01)
		if w > 0 and content > 0 then
			local s = math.clamp((w - 24) / content, 0.45, 1)
			if math.abs(s - scale.Scale) > 0.01 then
				scale.Scale = s
			end
		end
	end
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
	row:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	task.defer(fit)
end

return HeistDevPanel
