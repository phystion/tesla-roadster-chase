-- Draws the real AdminAbusePanel and AdminBanner from disk in this Studio's edit view, for a look at the size they'll have: under
-- CoreGui only, so nothing goes in the place or its undo list. Needs no test (and no test running in this Studio, to see it: the
-- edit view is what's drawn; PrintWindow shows it, capture_screenshot doesn't). Run with execute_luau:
--   local HS = game:GetService("HttpService")
--   local fresh = function() return loadstring(HS:GetAsync("http://127.0.0.1:58761/%5BUPDATE%20TREES/admin-abuse/tools/ui_preview.lua", true))() end
--   return fresh()("show", { text = "...", clock = true })    a fresh() each time: the modules keep their ScreenGui
--   ... fresh()("show", { panel = false, screen = { 749, 323 }, text = "...", clock = true, film = "You guys will get me that car!" })
--       draws for a screen of that size, at its true pixel size, inside a grey frame: the bars and subtitle there are a mock from
--       Config.filmShape, not the film
--   ... fresh()("numbers", { screens = { { name, w, h, fullW, fullH }, ... }, messages = { ... } })    sizes by number on any screen
--   ... fresh()("clear")
local HS = game:GetService("HttpService")
local CoreGui = game:GetService("CoreGui")
local RealPlayers = game:GetService("Players")
local BASE = "http://127.0.0.1:58761/%5BUPDATE%20TREES/admin-abuse/src/"

local function source(path)
	return (string.gsub(HS:GetAsync(BASE .. path .. ".luau", true), "\r", ""))
end

local function noop() end
local function signal()
	return { Connect = function() return { Disconnect = noop } end }
end

local function env(over)
	return setmetatable(over, { __index = getfenv(0) })
end

local cache = {}
local attrs = { ClientMode = "Driving" }
local stateAttrs = {}
local fakePlayer = {
	UserId = 79943553, Name = "Cedar_RB", DisplayName = "Cedar_RB",
	GetAttribute = function(_, k) return attrs[k] end,
	SetAttribute = function(_, k, v) attrs[k] = v end,
	GetAttributeChangedSignal = function() return signal() end,
	WaitForChild = function() return CoreGui end,
	FindFirstChildOfClass = function() return CoreGui end,
}
local fakeUIS = {
	InputChanged = signal(), InputEnded = signal(), InputBegan = signal(),
	GetFocusedTextBox = function() return nil end, MouseIconEnabled = true,
}
local fakeRS = { Heartbeat = signal() }
local function sharedChild(name)
	return { __module = name, WaitForChild = function(self, n) return { __module = self.__module .. "/" .. n } end }
end
local sharedRoot = { __module = "Shared", WaitForChild = function(_, n2) return sharedChild(n2) end }
local fakeState = { Parent = true, GetAttribute = function(_, k) return stateAttrs[k] end }
local fakeReplicated = {
	Shared = sharedRoot,
	WaitForChild = function() return sharedRoot end,
	FindFirstChild = function() return fakeState end,
}
local fakeGame
local UIKitModule = game:GetService("StarterPlayer").StarterPlayerScripts.UI.UIKit

local function load(path, name)
	if cache[name] then
		return cache[name]
	end
	local chunk = assert(loadstring(source(path), name))
	local parent = {
		WaitForChild = function(_, n) return { __module = n } end,
		Parent = { WaitForChild = function(_, n) return { __module = n } end },
	}
	setfenv(chunk, env({
		game = fakeGame, script = { Parent = parent, Name = name },
		require = function(m)
			if m == UIKitModule then return require(m) end
			local n = m.__module
			if n == "UIKit" then return require(UIKitModule) end
			if n == "AdminBanner" then return load("StarterPlayer/StarterPlayerScripts/UI/AdminBanner", "AdminBanner") end
			if n == "Net" then return { send = function(...) print("[preview] send", ...) end, listen = noop } end
			if n == "ProgressConfig" then return { Icons = {} } end
			if n == "AdminAbuse/Config" or n == "Config" then return load("ReplicatedStorage/Shared/AdminAbuse/Config", "Config") end
			if n == "AdminAbuse/State" or n == "State" then return load("ReplicatedStorage/Shared/AdminAbuse/State", "State") end
			error("preview: no module " .. tostring(n))
		end,
	}))
	local out = chunk()
	cache[name] = out
	return out
end

fakeGame = {
	GetService = function(_, n)
		if n == "Players" then
			return setmetatable({ LocalPlayer = fakePlayer }, { __index = function(_, k)
				local v = RealPlayers[k]
				if type(v) == "function" then
					return function(_, ...) return v(RealPlayers, ...) end
				end
				return v
			end })
		elseif n == "ReplicatedStorage" then
			return fakeReplicated
		elseif n == "RunService" then
			return fakeRS
		elseif n == "UserInputService" then
			return fakeUIS
		end
		return game:GetService(n)
	end,
}

local function clear()
	for _, name in { "AdminAbusePanel", "AdminBanner", "AdminAbuseButton", "AA_RenderCheck", "AA_ScreenFrame" } do
		local g = CoreGui:FindFirstChild(name)
		if g then
			g:Destroy()
		end
	end
end

-- A grey frame the size of the screen being drawn for, top centre; bars and subtitle as the film would have them.
local function screenFrame(Config, w, h, full, line)
	local g = Instance.new("ScreenGui")
	g.Name = "AA_ScreenFrame"
	g.DisplayOrder = 40
	g.IgnoreGuiInset = true
	local f = Instance.new("Frame")
	f.BackgroundColor3 = Color3.fromRGB(96, 110, 124)
	f.BorderSizePixel = 0
	f.AnchorPoint = Vector2.new(0.5, 0)
	f.Position = UDim2.new(0.5, 0, 0, 0)
	f.Size = UDim2.fromOffset(w, h)
	f.Parent = g
	if line then
		local fw, fh = full and full[1] or w, full and full[2] or h
		f.Size = UDim2.fromOffset(fw, fh)
		local bar, _, text = Config.filmShape(fw, fh)
		for _, top in { true, false } do
			local b = Instance.new("Frame")
			b.BackgroundColor3 = Color3.new(0, 0, 0)
			b.BorderSizePixel = 0
			b.Size = UDim2.new(1, 0, 0, math.floor(bar * fh))
			b.Position = if top then UDim2.fromScale(0, 0) else UDim2.new(0, 0, 1, -math.floor(bar * fh))
			b.Parent = f
			if not top then
				local t = Instance.new("TextLabel")
				t.BackgroundTransparency = 1
				t.Size = UDim2.fromScale(1, 1)
				t.Font = Enum.Font.BuilderSansBold
				t.TextSize = text
				t.TextColor3 = Color3.fromRGB(245, 245, 240)
				t.Text = line
				t.Parent = b
			end
		end
	end
	g.Parent = CoreGui
end

return function(what, opts)
	opts = opts or {}
	clear()
	if what == "clear" then
		return "cleared"
	end
	local Config = load("ReplicatedStorage/Shared/AdminAbuse/Config", "Config")
	local Banner = load("StarterPlayer/StarterPlayerScripts/UI/AdminBanner", "AdminBanner")
	local Panel = load("StarterPlayer/StarterPlayerScripts/UI/AdminAbusePanel", "AdminAbusePanel")
	local TS = game:GetService("TextService")

	if what == "numbers" then
		local rows = {}
		for _, sc in opts.screens do
			local name, w, h, fw, fh = sc[1], sc[2], sc[3], sc[4] or sc[2], sc[5] or sc[3]
			Banner.debugScreen = Vector2.new(w, h)
			stateAttrs.CountdownUntil = workspace:GetServerTimeNow() + 76000
			clear()
			Banner.step()
			local row = { screen = name, safe = w .. "x" .. h, full = fw .. "x" .. fh }
			task.wait()
			local g = CoreGui:FindFirstChild("AdminBanner")
			local cd = g and g.Stack:FindFirstChild("Countdown")
			if cd then
				local title, num
				for _, c in cd:GetChildren() do
					if c:IsA("TextLabel") then
						if c.Text == "ADMIN ABUSE" then title = c else num = c end
					end
				end
				row.timer = string.format("%d / %d px, %d x %d, %d%% of the height", title.TextSize, num.TextSize, cd.AbsoluteSize.X, cd.AbsoluteSize.Y, cd.AbsoluteSize.Y / h * 100)
			end
			row.messages = {}
			for _, text in opts.messages or {} do
				Banner.announce(79943553, "Cedar_RB", text)
				task.wait()
				local r = nil
				for _, c in g.Stack:GetChildren() do
					if c.Name == "Row" then r = c end
				end
				if r then
					local msg = r.Inner.Words.Text
					table.insert(row.messages, string.format("%d chars: %d x %d (%d%% wide, %d%% high), text %d px, %s", #text, r.Size.X.Offset, r.Size.Y.Offset, r.Size.X.Offset / w * 100, r.Size.Y.Offset / h * 100, msg.TextSize, if msg.TextFits then "fits" else "OVER"))
					r:Destroy()
				end
			end
			local bar, fovK, textSize = Config.filmShape(fw, fh)
			local widest = TS:GetTextSize("You idiots still haven't got that car!", textSize, Enum.Font.BuilderSansBold, Vector2.new(100000, 100000))
			row.film = string.format("bars %d px (%.1f%%), picture %.2f:1, lens x %.2f, subtitle %d px, its longest line %d px of %d", bar * fh, bar * 100, fw / (fh * (1 - 2 * bar)), fovK, textSize, widest.X, fw * 0.9)
			local s = Panel.scaleFor(Vector2.new(fw, fh))
			row.panel = string.format("x %.2f: %d x %d px, %d%% of the height; button %d px tall, button text %.1f px", s, 440 * s, 406 * s, 406 * s / fh * 100, 30 * s, 11 * s)
			table.insert(rows, row)
		end
		stateAttrs.CountdownUntil = nil
		Banner.debugScreen = nil
		clear()
		return rows
	end

	local out = {}
	if opts.screen then
		Banner.debugScreen = Vector2.new(opts.screen[1], opts.screen[2])
		screenFrame(Config, opts.screen[1], opts.screen[2], opts.full, opts.film)
	end
	if opts.panel ~= false then
		Panel.open()
		task.wait(0.2)
		local g = CoreGui:FindFirstChild("AdminAbusePanel")
		local root = g and g:FindFirstChild("Panel")
		if root then
			if opts.dragTo then
				out.dragged = tostring(Panel.debugDragTo(opts.dragTo[1], opts.dragTo[2]))
				task.wait(0.05)
			end
			out.screen = tostring(g.AbsoluteSize)
			out.panelPos, out.panelSize = tostring(root.AbsolutePosition), tostring(root.AbsoluteSize)
			out.scale = root:FindFirstChildOfClass("UIScale").Scale
		end
	end
	if opts.clock then
		stateAttrs.CountdownUntil = workspace:GetServerTimeNow() + 76000
		Banner.step()
	end
	if opts.text then
		Banner.announce(79943553, "Cedar_RB", opts.text)
		out.announced = true
	end
	return out
end
