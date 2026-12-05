--!strict
-- LoadingScreen (ReplicatedFirst LocalScript; the one sanctioned extra client entry point:
-- only ReplicatedFirst runs before the game has replicated, so it alone can cover the join).
-- User, 2026-10-21: "lets actually have a menu for this game and clean loading screens".
-- Full screen at once (ScreenInsets None + IgnoreGuiInset, above everything): the dark
-- gradient, the TESLA ROADSTER CHASE wordmark (or ProgressConfig.Branding.logo once a Codex logo
-- is uploaded), a slim progress bar driven by real work and one short rotating tip:
--   1. the game loaded (game:IsLoaded)                                    0.00 - 0.35
--   2. key UI images / sounds preloaded (ContentProvider:PreloadAsync)     0.35 - 0.55
--   3. your character spawned and the map streamed in around it            0.55 - 0.85
--   4. the first screen is up and loaded: the main menu, or the world by your car for the join-flow
--      A/B test's Direct arm (LocalPlayer attribute MenuReady; MenuController.firstScreen waits for the
--      profile, your car, the world round it and downloads what the screen shows; its attribute
--      MenuLoad 0..1 moves the bar)                                        0.85 - 0.93
--   5. the lighting: the sky's faces downloaded, a moment to re-light        0.93 - 1.00
-- Every step has a timeout and the whole screen gives up after MAX_WAIT, so it never hangs.
-- Then it fades out over the menu (or the world) and removes itself.
local Players = game:GetService("Players")
local ReplicatedFirst = game:GetService("ReplicatedFirst")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ContentProvider = game:GetService("ContentProvider")
local TweenService = game:GetService("TweenService")
local Lighting = game:GetService("Lighting")
local RunService = game:GetService("RunService")

local MAX_WAIT = 45 -- (30 until 2026-10-28: step 4 now also waits for the first screen's downloads)
-- step 5: the sky's faces may take up to LIGHT_WAIT s more; then at least LIGHT_SETTLE s and
-- LIGHT_FRAMES frames for the engine to re-light the scene (never more than LIGHT_SETTLE_MAX s)
local LIGHT_WAIT = 6
local LIGHT_SETTLE, LIGHT_FRAMES, LIGHT_SETTLE_MAX = 0.5, 20, 2
local SKY_FACES = { "SkyboxBk", "SkyboxDn", "SkyboxFt", "SkyboxLf", "SkyboxRt", "SkyboxUp" }
local UserInputService = game:GetService("UserInputService")
-- tips name the controls of the device you are on (touch / gamepad / keyboard)
local COMMON = { "WALL RIDES AND LOOPS PAY CASH", "PICK POLICE FOR A CHASE", "CRATES DROP RARE RIMS" }
local TIPS = if UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled then { "HOLD FLY TO TAKE OFF", "HOLD BOOST FOR SPEED" }
	elseif UserInputService.GamepadEnabled and not UserInputService.KeyboardEnabled then { "HOLD A TO FLY", "HOLD B TO BOOST" }
	else { "HOLD SPACE TO FLY", "SHIFT = BOOST" }
for _, t in COMMON do
	table.insert(TIPS, t)
end

pcall(function()
	ReplicatedFirst:RemoveDefaultLoadingScreen()
end)

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
local started = os.clock()

local SILVER = Color3.fromRGB(230, 233, 237)
local TIP = Color3.fromRGB(150, 158, 170)
local HAIR = Color3.fromRGB(120, 128, 140)
local RED = Color3.fromRGB(224, 49, 59)
local GLASS = Color3.fromRGB(14, 18, 26)
local TIP_FACE = Font.new("rbxasset://fonts/families/GothamSSm.json", Enum.FontWeight.Bold)

local function make(class: string, props: { [string]: any }, parent: Instance?): any
	local o: any = Instance.new(class :: any)
	for k, v in props do
		o[k] = v
	end
	if parent then
		o.Parent = parent
	end
	return o
end

local gui = make("ScreenGui", {
	Name = "RoadsterLoading", ResetOnSpawn = false, DisplayOrder = 1000, IgnoreGuiInset = true,
	ScreenInsets = Enum.ScreenInsets.None, ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
})
-- a plain Frame, not a CanvasGroup: a full-screen CanvasGroup renders into a capped texture
-- and blurs every letter on big screens (user: "loading screen i cant read any of that")
-- 2026-10-21 late (user: "make loading screen more simple nothing complex image wise make it
-- simple dark grey, black colors", then "remove texture in loading screens" and "remove lines in
-- the loading screen just make sure its all centered and looks good"): a charcoal-to-black
-- gradient with softly darkened sides, and ONE centred group: the logo a little above the middle,
-- the smoked-glass bar with its red tail-light fill under it, one short tip under that. Sizes
-- follow the screen height (phone to 4K), spacing is proportional. No photo, art, pattern or lines.
local bg = make("Frame", { Name = "Screen", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0 }, gui)
make("UIGradient", {
	Rotation = 90,
	Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(34, 35, 39)), ColorSequenceKeypoint.new(0.5, Color3.fromRGB(19, 20, 23)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(5, 5, 6)),
	}),
}, bg)
-- softly darkened left / right edges
for _, side in { 0, 1 } do
	local edge = make("Frame", {
		Name = "Edge", BackgroundColor3 = Color3.new(0, 0, 0), BorderSizePixel = 0, AnchorPoint = Vector2.new(side, 0),
		Position = UDim2.fromScale(side, 0), Size = UDim2.fromScale(0.22, 1),
	}, bg)
	make("UIGradient", {
		Rotation = if side == 0 then 0 else 180,
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(1, 1) }),
	}, edge)
end
local center = make("Frame", { Name = "Center", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1) }, bg)
local LOGO_ASPECT = 1024 / 462 -- the TESLA ROADSTER CHASE logo image (MenuKit.Art.logo)
local word = make("Frame", { Name = "Wordmark", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0) }, center)
local function line(text: string, y: number)
	local l = make("TextLabel", {
		BackgroundTransparency = 1, Text = text, Font = Enum.Font.Michroma, TextColor3 = SILVER, TextScaled = true,
		Size = UDim2.fromScale(1, 0.42), Position = UDim2.fromScale(0, y), TextXAlignment = Enum.TextXAlignment.Center,
	}, word)
	make("UITextSizeConstraint", { MaxTextSize = 64 }, l)
end
line("TESLA ROADSTER", 0.04)
line("CHASE", 0.5)
local logo = make("ImageLabel", { Name = "Logo", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0), ScaleType = Enum.ScaleType.Fit, Visible = false }, center)
local rule = make("Frame", { Name = "Rule", BackgroundColor3 = RED, BorderSizePixel = 0, AnchorPoint = Vector2.new(0.5, 0), Size = UDim2.fromOffset(56, 4) }, center)

-- progress bar: smoked-glass track; the red tail-light fill is full width inside a clipping frame
-- whose width is the progress, so 9-slice art is revealed, never squashed
local TRACK_PX, TRACK_SLICE = 185, Rect.new(56, 50, 968, 136) -- MenuKit.Art.secondary (NC_RE_Menu_BtnSecondary)
local FILL_PX, FILL_SLICE = 0, Rect.new(0, 0, 0, 0) -- set below from Branding.barFillPx / barFillSlice
local track = make("Frame", { Name = "Track", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0) }, center)
local trackDrawn = make("Frame", { Name = "Glass", BackgroundColor3 = GLASS, BackgroundTransparency = 0.25, BorderSizePixel = 0, Size = UDim2.fromScale(1, 1) }, track)
make("UICorner", { CornerRadius = UDim.new(0, 4) }, trackDrawn)
make("UIStroke", { Color = HAIR, Transparency = 0.35, Thickness = 1 }, trackDrawn)
local trackArt = make("ImageLabel", {
	Name = "GlassArt", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ScaleType = Enum.ScaleType.Slice,
	SliceCenter = TRACK_SLICE, Visible = false,
}, track)
local inner = make("Frame", { Name = "Inner", BackgroundTransparency = 1, Position = UDim2.fromOffset(3, 3), Size = UDim2.new(1, -6, 1, -6), ZIndex = 2 }, track)
local clip = make("Frame", { Name = "Clip", BackgroundTransparency = 1, ClipsDescendants = true, Size = UDim2.fromScale(0, 1) }, inner)
local fill = make("Frame", { Name = "Fill", BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0, Size = UDim2.fromScale(1, 1) }, clip)
make("UICorner", { CornerRadius = UDim.new(0, 3) }, fill)
make("UIGradient", {
	Rotation = 90,
	Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(150, 14, 24)), ColorSequenceKeypoint.new(0.5, Color3.fromRGB(255, 120, 120)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(150, 14, 24)),
	}),
}, fill)
local fillArt = make("ImageLabel", {
	Name = "FillArt", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ScaleType = Enum.ScaleType.Slice, Visible = false,
}, clip)
local tip = make("TextLabel", {
	Name = "Tip", BackgroundTransparency = 1, Text = TIPS[math.random(1, #TIPS)], TextColor3 = TIP,
	TextScaled = true, AnchorPoint = Vector2.new(0.5, 0),
}, center)
tip.FontFace = TIP_FACE
make("UITextSizeConstraint", { MinTextSize = 11, MaxTextSize = 20 }, tip)

-- one centred group, sized from the screen: logo, bar, tip with proportional gaps
local function layout()
	local size = bg.AbsoluteSize
	local W, H = size.X, size.Y
	if W < 2 or H < 2 then
		return
	end
	local logoH = math.clamp(H * 0.3, 80, 300)
	local logoW = math.min(logoH * LOGO_ASPECT, W * 0.78)
	logoH = logoW / LOGO_ASPECT
	local gap1 = math.clamp(H * 0.055, 16, 60)
	local barW = logoW * 0.82
	local barH = math.clamp(math.floor(H * 0.022), 12, 24)
	local gap2 = math.clamp(H * 0.024, 9, 26)
	local tipH = math.clamp(math.floor(H * 0.03), 15, 26)
	local total = logoH + gap1 + barH + gap2 + tipH
	local top = math.floor(H * 0.5 - total / 2 - H * 0.03) -- the group sits a touch above the middle
	for _, o in { logo, word } do
		o.Size = UDim2.fromOffset(logoW, logoH)
		o.Position = UDim2.new(0.5, 0, 0, top)
	end
	rule.Position = UDim2.new(0.5, 0, 0, top + logoH - 6)
	track.Size = UDim2.fromOffset(barW, barH)
	track.Position = UDim2.new(0.5, 0, 0, top + logoH + gap1)
	tip.Size = UDim2.fromOffset(barW * 1.2, tipH)
	tip.Position = UDim2.new(0.5, 0, 0, top + logoH + gap1 + barH + gap2)
end
bg:GetPropertyChangedSignal("AbsoluteSize"):Connect(layout)
layout()
gui.Parent = playerGui

-- progress: the bar eases toward the target the steps set
local target, shown = 0.04, 0
local function setTarget(v: number)
	target = math.max(target, math.clamp(v, 0, 1))
end
local alive = true
task.spawn(function()
	local lastTip = os.clock()
	while alive do
		local dt = task.wait()
		shown += (target - shown) * math.min(1, dt * 5)
		clip.Size = UDim2.fromScale(shown, 1)
		-- the fill keeps the full inner width inside the clip; 9-slice corners follow the height
		local a = inner.AbsoluteSize
		fill.Size = UDim2.fromOffset(a.X, a.Y)
		fillArt.Size = fill.Size
		if FILL_PX > 0 and a.Y > 1 then
			fillArt.SliceScale = a.Y / FILL_PX
		end
		local th = track.AbsoluteSize.Y
		if th > 1 then
			trackArt.SliceScale = th / TRACK_PX
		end
		if os.clock() - lastTip > 3.5 then
			lastTip = os.clock()
			tip.Text = TIPS[math.random(1, #TIPS)]
		end
	end
end)

local function timeLeft(): number
	return MAX_WAIT - (os.clock() - started)
end

-- 1. the game
if not game:IsLoaded() then
	local t0 = os.clock()
	while not game:IsLoaded() and os.clock() - t0 < math.min(15, timeLeft()) do
		setTarget(0.05 + 0.3 * math.min(1, (os.clock() - t0) / 8))
		task.wait(0.1)
	end
end
setTarget(0.35)

-- branding images from config, once ReplicatedStorage has arrived
local preload: { any } = {}
local okPC, PC = pcall(function()
	local shared = ReplicatedStorage:WaitForChild("Shared", math.max(1, math.min(8, timeLeft())))
	local m = shared and shared:FindFirstChild("ProgressConfig")
	return if m then require(m :: ModuleScript) else nil
end)
if okPC and type(PC) == "table" then
	local b = PC.Branding or {}
	if type(b.logo) == "string" and b.logo ~= "" then
		logo.Image = b.logo
		logo.Visible = true
		word.Visible = false
		rule.Visible = false -- the logo carries its own red tail-light bar
		table.insert(preload, logo)
	end
	if type(b.barTrack) == "string" and b.barTrack ~= "" then
		trackArt.Image = b.barTrack
		trackArt.Visible = true
		trackDrawn.Visible = false
		table.insert(preload, trackArt)
	end
	local fs = b.barFillSlice
	if type(b.barFill) == "string" and b.barFill ~= "" and type(b.barFillPx) == "number" and b.barFillPx > 0 and type(fs) == "table" then
		FILL_PX, FILL_SLICE = b.barFillPx, Rect.new(fs[1] or 0, fs[2] or 0, fs[3] or 0, fs[4] or 0)
		fillArt.Image = b.barFill
		fillArt.SliceCenter = FILL_SLICE
		fillArt.Visible = true
		fill.Visible = false
		table.insert(preload, fillArt)
	end
	for _, id in PC.Icons or {} do
		if type(id) == "string" and id ~= "" then
			table.insert(preload, id)
		end
	end
end

-- the lobby's and the day's sky faces start downloading now, in the background (step 5 waits
-- for the sky before the fade)
do
	local okDN, DN = pcall(function()
		local shared = ReplicatedStorage:FindFirstChild("Shared")
		local m = shared and shared:FindFirstChild("DayNightConfig")
		return if m then require(m :: ModuleScript) else nil
	end)
	local ids: { string } = {}
	if okDN and type(DN) == "table" and type(DN.Sky) == "table" then
		-- (+ Night since 2026-11-20: the day / night cycle runs again, so 8 of every 20 minutes a player joins at night)
		for _, name in { "Lobby", "Day", "Night" } do
			local set = DN.Sky[name]
			for _, key in SKY_FACES do
				local id = type(set) == "table" and set[key]
				if type(id) == "string" and id ~= "" and not table.find(ids, id) then
					table.insert(ids, id)
				end
			end
		end
	end
	if #ids > 0 then
		task.spawn(function()
			pcall(function()
				ContentProvider:PreloadAsync(ids)
			end)
		end)
	end
end

-- 2. key images
if #preload > 0 then
	local total, done = #preload, 0
	task.spawn(function()
		pcall(function()
			ContentProvider:PreloadAsync(preload, function()
				done += 1
				setTarget(0.35 + 0.2 * done / total)
			end)
		end)
		done = total
	end)
	local t0 = os.clock()
	while done < total and os.clock() - t0 < math.min(6, timeLeft()) do
		task.wait(0.1)
	end
end
setTarget(0.55)

-- 3. character + the map around it
do
	local t0 = os.clock()
	local char = player.Character
	while not char and os.clock() - t0 < math.min(10, timeLeft()) do
		char = player.Character
		task.wait(0.1)
	end
	setTarget(0.7)
	local root = char and char:WaitForChild("HumanoidRootPart", math.max(0.1, math.min(5, timeLeft())))
	if root and workspace.StreamingEnabled then
		pcall(function()
			player:RequestStreamAroundAsync((root :: BasePart).Position, math.max(1, math.min(8, timeLeft())))
		end)
	end
	setTarget(0.85)
end

-- 4. the first screen (the menu, or the world for the Direct arm), loaded
do
	local t0 = os.clock()
	while player:GetAttribute("MenuReady") ~= true and os.clock() - t0 < math.max(0, timeLeft()) do
		setTarget(0.85 + 0.08 * math.clamp(tonumber(player:GetAttribute("MenuLoad")) or 0, 0, 1))
		task.wait(0.1)
	end
	setTarget(0.93)
end

-- 5. the menu's lighting (2026-10-25, user: "for loading screen wait until the proper lighting is
-- loaded"): MenuController writes the lobby look before MenuReady, but the sky's faces may still
-- be downloading (the sky, and the light the scene takes from it, are wrong until they arrive),
-- and the engine re-lights the scene over a few frames after a look change
do
	local sky = Lighting:FindFirstChildOfClass("Sky")
	if sky then
		local done = false
		task.spawn(function()
			pcall(function()
				ContentProvider:PreloadAsync({ sky })
			end)
			done = true
		end)
		local t0 = os.clock()
		while not done and os.clock() - t0 < math.min(LIGHT_WAIT, math.max(0, timeLeft())) do
			task.wait(0.1)
		end
	end
	local t0, frames = os.clock(), 0
	while (frames < LIGHT_FRAMES or os.clock() - t0 < LIGHT_SETTLE) and os.clock() - t0 < LIGHT_SETTLE_MAX do
		RunService.RenderStepped:Wait()
		frames += 1
	end
	setTarget(1)
	task.wait(0.35)
end

-- out
-- (no CanvasGroup, so every piece fades on its own)
local fade = TweenInfo.new(0.6, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
TweenService:Create(bg, fade, { BackgroundTransparency = 1 }):Play()
for _, d in bg:GetDescendants() do
	if d:IsA("TextLabel") then
		TweenService:Create(d, fade, { TextTransparency = 1 }):Play()
	elseif d:IsA("ImageLabel") then
		TweenService:Create(d, fade, { ImageTransparency = 1 }):Play()
	elseif d:IsA("Frame") and d.BackgroundTransparency < 1 then
		TweenService:Create(d, fade, { BackgroundTransparency = 1 }):Play()
	end
end
task.wait(0.6)
alive = false
gui:Destroy()
