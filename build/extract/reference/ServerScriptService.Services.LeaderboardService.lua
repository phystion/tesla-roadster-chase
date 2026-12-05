--!strict
-- LeaderboardService: the two boards in the Glam Station (Top Stars and First to
-- the Stops) and the RECORDS menu. Saved stats (DataService) are the truth; the
-- global OrderedDataStores are a write-only projection refreshed every minute.
-- Where DataStores are unavailable (an unpublished Studio place) the boards show
-- the players in this server instead.

local Players = game:GetService("Players")
local DataStoreService = game:GetService("DataStoreService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CollectionService = game:GetService("CollectionService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared.Net)

local Services = script.Parent
local DataService = require(Services.DataService)

local LeaderboardService = {}

local BOARDS = {
	Stars = { title = "TOP STARS", store = "DivaStars_v1", stat = "Stars", unit = "stars" },
	Speed = { title = "FIRST TO THE STOPS", store = "DivaFirsts_v1", stat = "FirstPlaces", unit = "firsts" },
}
local ORDER = { "Stars", "Speed" }
local ROWS = 8

type Row = { rank: number, name: string, value: number, userId: number }

local stores: { [string]: OrderedDataStore? } = {}
local cache: { [string]: { Row } } = { Stars = {}, Speed = {} }
local dirty: { [Player]: boolean } = {}
local names: { [number]: string } = {}
local online = true

local PINK = Color3.fromRGB(255, 79, 163)
local TEXT = Color3.fromRGB(91, 31, 78)

local function nameOf(userId: number): string
	if names[userId] then
		return names[userId]
	end
	local p = Players:GetPlayerByUserId(userId)
	if p then
		names[userId] = p.DisplayName
		return p.DisplayName
	end
	local ok, n = pcall(function()
		return Players:GetNameFromUserIdAsync(userId)
	end)
	names[userId] = if ok and n then n else "Player"
	return names[userId]
end

local function localRows(stat: string): { Row }
	local list = {}
	for _, p in Players:GetPlayers() do
		local d = DataService:Peek(p)
		if d then
			table.insert(list, { rank = 0, name = p.DisplayName, value = d.Stats[stat] or 0, userId = p.UserId })
		end
	end
	table.sort(list, function(a, b)
		return a.value > b.value
	end)
	for i, r in list do
		r.rank = i
	end
	return list
end

local function buildBoard(part: BasePart, key: string)
	local def = BOARDS[key]
	if not def then
		return
	end
	local old = part:FindFirstChild("BoardGui")
	if old then
		old:Destroy()
	end
	local gui = Instance.new("SurfaceGui")
	gui.Name = "BoardGui"
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 30
	gui.LightInfluence = 0
	gui.Brightness = 1.2
	gui:SetAttribute("NoSmooth", true)
	local bg = Instance.new("Frame")
	bg.Size = UDim2.fromScale(1, 1)
	bg.BackgroundColor3 = Color3.fromRGB(255, 244, 249)
	bg.Parent = gui
	local grad = Instance.new("UIGradient")
	grad.Rotation = 90
	grad.Color = ColorSequence.new(Color3.fromRGB(255, 255, 255), Color3.fromRGB(255, 226, 240))
	grad.Parent = bg
	local title = Instance.new("TextLabel")
	title.Name = "Title"
	title.BackgroundColor3 = PINK
	title.Size = UDim2.new(1, 0, 0.16, 0)
	title.Font = Enum.Font.FredokaOne
	title.TextScaled = true
	title.TextColor3 = Color3.new(1, 1, 1)
	title.Text = def.title
	title.Parent = bg
	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromRGB(184, 22, 106)
	stroke.Thickness = 3
	stroke.Parent = title
	local pad = Instance.new("UIPadding")
	pad.PaddingTop = UDim.new(0.02, 0)
	pad.PaddingBottom = UDim.new(0.02, 0)
	pad.Parent = title
	local list = Instance.new("Frame")
	list.Name = "Rows"
	list.BackgroundTransparency = 1
	list.Position = UDim2.new(0.04, 0, 0.19, 0)
	list.Size = UDim2.new(0.92, 0, 0.79, 0)
	list.Parent = bg
	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0.012, 0)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = list
	for i = 1, ROWS do
		local row = Instance.new("Frame")
		row.Name = "Row" .. i
		row.LayoutOrder = i
		row.Size = UDim2.new(1, 0, 1 / ROWS - 0.013, 0)
		row.BackgroundColor3 = if i % 2 == 1 then Color3.fromRGB(255, 255, 255) else Color3.fromRGB(255, 236, 246)
		row.Parent = list
		local c = Instance.new("UICorner")
		c.CornerRadius = UDim.new(0.3, 0)
		c.Parent = row
		for _, spec in {
			{ "Rank", 0.02, 0.12, Enum.TextXAlignment.Center },
			{ "Name", 0.15, 0.6, Enum.TextXAlignment.Left },
			{ "Value", 0.74, 0.24, Enum.TextXAlignment.Right },
		} do
			local t = Instance.new("TextLabel")
			t.Name = spec[1]
			t.BackgroundTransparency = 1
			t.Position = UDim2.new(spec[2], 0, 0.1, 0)
			t.Size = UDim2.new(spec[3], 0, 0.8, 0)
			t.Font = Enum.Font.FredokaOne
			t.TextScaled = true
			t.TextXAlignment = spec[4]
			t.TextColor3 = if spec[1] == "Rank" then PINK else TEXT
			t.Text = ""
			t.Parent = row
		end
	end
	gui.Parent = part
end

local function paintBoards()
	for _, part in CollectionService:GetTagged("LeaderboardBoard") do
		local key = part:GetAttribute("Board")
		local gui = part:FindFirstChild("BoardGui")
		local rowsFrame = gui and gui:FindFirstChild("Rows", true)
		local rows = cache[key]
		if not rowsFrame or not rows then
			continue
		end
		local def = BOARDS[key]
		for i = 1, ROWS do
			local row = rowsFrame:FindFirstChild("Row" .. i)
			local r = rows[i]
			if row then
				(row:FindFirstChild("Rank") :: TextLabel).Text = if r then "#" .. r.rank else ""
				;(row:FindFirstChild("Name") :: TextLabel).Text = if r then r.name else (if i == 1 then "Be the first!" else "")
				;(row:FindFirstChild("Value") :: TextLabel).Text = if r then ("%d %s"):format(r.value, def.unit) else ""
			end
		end
	end
end

local function refresh()
	for _, key in ORDER do
		local def = BOARDS[key]
		local store = stores[key]
		local rows: { Row }? = nil
		if online and store then
			local ok, result = pcall(function()
				local pages = (store :: OrderedDataStore):GetSortedAsync(false, ROWS)
				local out = {}
				for i, entry in pages:GetCurrentPage() do
					local userId = tonumber(entry.key) or 0
					table.insert(out, { rank = i, name = nameOf(userId), value = entry.value, userId = userId })
				end
				return out
			end)
			if ok then
				rows = result
			else
				online = false
			end
		end
		cache[key] = rows or localRows(def.stat)
	end
	paintBoards()
end

local function flush()
	if not online then
		return
	end
	for player in dirty do
		dirty[player] = nil
		local d = DataService:Peek(player)
		if d then
			for _, key in ORDER do
				local store = stores[key]
				local value = d.Stats[BOARDS[key].stat] or 0
				if store and value > 0 then
					pcall(function()
						(store :: OrderedDataStore):SetAsync(tostring(player.UserId), value)
					end)
				end
			end
		end
	end
end

function LeaderboardService:Init()
	for _, key in ORDER do
		local ok, store = pcall(function()
			return DataStoreService:GetOrderedDataStore(BOARDS[key].store)
		end)
		stores[key] = if ok then store else nil
		if not ok then
			online = false
		end
	end
	Net.handle("GetLeaderboards", function(player)
		local d = DataService:Peek(player)
		return {
			boards = { Stars = cache.Stars, Speed = cache.Speed },
			titles = { Stars = BOARDS.Stars.title, Speed = BOARDS.Speed.title },
			me = d and d.Stats or nil,
			global = online,
		}
	end)
	Players.PlayerRemoving:Connect(function(p)
		if dirty[p] then
			dirty[p] = nil
			local d = DataService:Peek(p)
			if d and online then
				for _, key in ORDER do
					local store = stores[key]
					local value = d.Stats[BOARDS[key].stat] or 0
					if store and value > 0 then
						task.spawn(pcall, function()
							(store :: OrderedDataStore):SetAsync(tostring(p.UserId), value)
						end)
					end
				end
			end
		end
	end)
end

function LeaderboardService:Start()
	for _, part in CollectionService:GetTagged("LeaderboardBoard") do
		if part:IsA("BasePart") then
			buildBoard(part, part:GetAttribute("Board") or "Stars")
		end
	end
	DataService:OnChanged(function(player)
		dirty[player] = true
	end)
	task.spawn(function()
		task.wait(3)
		while true do
			flush()
			refresh()
			task.wait(60)
		end
	end)
	-- the local fallback board follows changes quickly
	task.spawn(function()
		while true do
			task.wait(10)
			if not online then
				refresh()
			end
		end
	end)
end

return LeaderboardService
