--!strict
-- BustedScreen: the moment you are caught (user: "it says 'Busted' in this style text ... and an sfx
-- too for the busted"; reference assets/reference/busted-reference.png, the look only, no logo).
--   * the world freezes into a black-and-white photo: a local ColorCorrection (no colour, more
--     contrast, a touch darker), a heavy dark vignette and a light flickering grain
--   * a big lowercase "busted" in the game's police red with a dark red edge, ~40 % of the
--     screen width, landing with a small punch, on a dark band so it reads on any freeze frame
--     (user: "busted text is too loud and i dont think it should be blue make it red", "the
--     overall layout of it is hard to read")
--   * a stinger: a dramatic hit (APM "Fate Of Doom Big Hit") with a short siren chirp on top,
--     both in the SFX group (RoadsterSfx: the settings' volume; nothing ducks that group)
--   * ~2.8 s hold, then everything fades back; under the word, after a beat, two short lines
--     with icons: "+$120 EARNED" (white) and "-$450 FINE" (red), large enough on phones
-- Its own ScreenGui (IgnoreGuiInset, ScreenInsets None: edge to edge on phones; the word and
-- the money line are sized by the screen, the line stays inside the safe middle).
-- API: BustedScreen.play(evt)   evt = the server's Busted event { earned, fined, net, ... }
local Players = game:GetService("Players")
local Lighting = game:GetService("Lighting")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

local UIKit = require(script.Parent:WaitForChild("UIKit"))

local C = UIKit.C
local num = UIKit.num

local BustedScreen = {}

local RED = Color3.fromRGB(224, 49, 59)
local RED_EDGE = Color3.fromRGB(90, 8, 14)
local HOLD = 2.8
local FADE_IN, FADE_OUT = 0.22, 0.6
local SFX = {
	-- about -10 dB from the first cut (user: "sfx is too loud")
	hit = { id = "rbxassetid://9039276121", volume = 0.42 }, -- APM "Fate Of Doom Big Hit" (loads, 5.9 s)
	siren = { id = "rbxassetid://9112871822", volume = 0.17, length = 0.9 }, -- Config.Sounds.Siren, a chirp
}
local FONT = Font.new("rbxasset://fonts/families/FredokaOne.json", Enum.FontWeight.Bold)

local player = Players.LocalPlayer
local token = 0
local gui: ScreenGui? = nil
local grade: ColorCorrectionEffect? = nil

local function tween(o: Instance, t: number, props: any, style: Enum.EasingStyle?, dir: Enum.EasingDirection?): Tween
	local tw = TweenService:Create(o, TweenInfo.new(t, style or Enum.EasingStyle.Quad, dir or Enum.EasingDirection.Out), props)
	tw:Play()
	return tw
end

local function sfxGroup(): SoundGroup?
	local g = SoundService:FindFirstChild("RoadsterSfx")
	return if g and g:IsA("SoundGroup") then g else nil
end

local function sound(def: any, parent: Instance): Sound
	local s = Instance.new("Sound")
	s.Name = "Busted"
	s.SoundId = def.id
	s.Volume = def.volume
	s.SoundGroup = sfxGroup()
	s.Parent = parent
	return s
end

-- Preloaded once so the first arrest is not silent.
local folder: Folder? = nil
local function sounds(): (Sound, Sound)
	if not folder then
		local f = Instance.new("Folder")
		f.Name = "RoadsterBustedSfx"
		f.Parent = SoundService
		folder = f
		local hit, siren = sound(SFX.hit, f), sound(SFX.siren, f)
		siren.Name = "BustedSiren"
		task.spawn(function()
			pcall(function()
				game:GetService("ContentProvider"):PreloadAsync({ hit, siren })
			end)
		end)
	end
	local f = folder :: Folder
	return f:FindFirstChild("Busted") :: Sound, f:FindFirstChild("BustedSiren") :: Sound
end

local function cleanup()
	if gui then
		gui:Destroy()
		gui = nil
	end
	if grade then
		grade:Destroy()
		grade = nil
	end
end

function BustedScreen.preload()
	sounds()
end

function BustedScreen.play(evt: any)
	token += 1
	local my = token
	cleanup()
	evt = type(evt) == "table" and evt or {}
	-- sound first: it must never be missed
	local hit, siren = sounds()
	hit.SoundGroup, siren.SoundGroup = sfxGroup(), sfxGroup()
	hit.TimePosition = 0
	hit:Play()
	siren.Volume = SFX.siren.volume
	siren.TimePosition = 0
	siren:Play()
	task.delay(SFX.siren.length, function()
		if siren.IsPlaying then
			local tw = tween(siren, 0.25, { Volume = 0 })
			tw.Completed:Once(function()
				siren:Stop()
				siren.Volume = SFX.siren.volume
			end)
		end
	end)
	-- the black-and-white photo
	local cc = Instance.new("ColorCorrectionEffect")
	cc.Name = "BustedGrade"
	cc.Saturation, cc.Contrast, cc.Brightness = 0, 0, 0
	cc.Parent = Lighting
	grade = cc
	tween(cc, FADE_IN, { Saturation = -1, Contrast = 0.45, Brightness = -0.06 })

	local g = Instance.new("ScreenGui")
	g.Name = "RoadsterBusted"
	g.ResetOnSpawn = false
	g.DisplayOrder = 58
	g.IgnoreGuiInset = true
	g.ScreenInsets = Enum.ScreenInsets.None
	g.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui = g
	local fades: { { any } } = {}
	local function fadeable(o: Instance, prop: string, value: number)
		table.insert(fades, { o, prop, value })
	end
	-- vignette: four soft dark edges, heavy
	for _, e in {
		{ UDim2.fromScale(1, 0.42), UDim2.fromScale(0, 0), Vector2.new(0, 0), 90 },
		{ UDim2.fromScale(1, 0.42), UDim2.fromScale(0, 1), Vector2.new(0, 1), 270 },
		{ UDim2.fromScale(0.34, 1), UDim2.fromScale(0, 0), Vector2.new(0, 0), 0 },
		{ UDim2.fromScale(0.34, 1), UDim2.fromScale(1, 0), Vector2.new(1, 0), 180 },
	} do
		local f = Instance.new("Frame")
		f.BorderSizePixel = 0
		f.BackgroundColor3 = Color3.new(0, 0, 0)
		f.BackgroundTransparency = 1
		f.Size, f.Position, f.AnchorPoint = e[1], e[2], e[3]
		local grad = Instance.new("UIGradient")
		grad.Rotation = e[4]
		grad.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.05), NumberSequenceKeypoint.new(0.55, 0.6), NumberSequenceKeypoint.new(1, 1) })
		grad.Parent = f
		f.Parent = g
		fadeable(f, "BackgroundTransparency", 0)
	end
	-- grain: a few hundred tiny specks that jump every couple of frames
	local grainHolder = Instance.new("Frame")
	grainHolder.BackgroundTransparency = 1
	grainHolder.Size = UDim2.fromScale(1, 1)
	grainHolder.Parent = g
	local specks = {}
	local rng = Random.new()
	for i = 1, 110 do
		local s = Instance.new("Frame")
		s.BorderSizePixel = 0
		s.Size = UDim2.fromOffset(2, 2)
		s.BackgroundColor3 = if i % 2 == 0 then Color3.new(1, 1, 1) else Color3.new(0, 0, 0)
		s.BackgroundTransparency = 1
		s.Parent = grainHolder
		table.insert(specks, s)
	end
	task.spawn(function()
		while gui == g and my == token do
			for _, s in specks do
				s.Position = UDim2.fromScale(rng:NextNumber(), rng:NextNumber())
			end
			task.wait(0.05)
		end
	end)
	for _, s in specks do
		fadeable(s, "BackgroundTransparency", 0.8)
	end
	-- a dark band across the middle: the word and the lines read on any freeze frame
	local band = Instance.new("Frame")
	band.Name = "Band"
	band.BorderSizePixel = 0
	band.BackgroundColor3 = Color3.new(0, 0, 0)
	band.BackgroundTransparency = 1
	band.AnchorPoint = Vector2.new(0.5, 0.5)
	band.Position = UDim2.fromScale(0.5, 0.5)
	band.Size = UDim2.fromScale(1, 0.44)
	band.ZIndex = 3
	local bg = Instance.new("UIGradient")
	bg.Rotation = 90
	bg.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.22, 0.25), NumberSequenceKeypoint.new(0.78, 0.25), NumberSequenceKeypoint.new(1, 1),
	})
	bg.Parent = band
	band.Parent = g
	fadeable(band, "BackgroundTransparency", 0)
	-- the word
	local word = Instance.new("TextLabel")
	word.Name = "Word"
	word.BackgroundTransparency = 1
	word.Text = "busted"
	word.FontFace = FONT
	word.TextColor3 = RED
	word.TextTransparency = 1
	word.TextScaled = true
	word.AnchorPoint = Vector2.new(0.5, 0.5)
	word.Position = UDim2.fromScale(0.5, 0.41)
	word.Size = UDim2.fromScale(0.42, 0.19)
	local edge = Instance.new("UIStroke")
	edge.Color = RED_EDGE
	edge.Thickness = 3
	edge.Transparency = 1
	edge.Parent = word
	fadeable(edge, "Transparency", 0)
	word.ZIndex = 5
	local wsc = Instance.new("UIScale")
	wsc.Scale = 1.3
	wsc.Parent = word
	word.Parent = g
	fadeable(word, "TextTransparency", 0)
	-- the money: two short lines under the word, icon + amount + word, high contrast
	local okIcons, ShopIcons = pcall(function()
		return require(script.Parent:WaitForChild("ShopIcons") :: any)
	end)
	local lines = {}
	local function moneyLine(order: number, text: string, color: Color3, icon: string)
		local row = Instance.new("Frame")
		row.Name = "Line" .. order
		row.BackgroundTransparency = 1
		row.AnchorPoint = Vector2.new(0.5, 0)
		row.Position = UDim2.fromScale(0.5, 0.53 + (order - 1) * 0.075)
		row.Size = UDim2.fromScale(0.6, 0.06)
		row.ZIndex = 5
		local lay = Instance.new("UIListLayout")
		lay.FillDirection = Enum.FillDirection.Horizontal
		lay.HorizontalAlignment = Enum.HorizontalAlignment.Center
		lay.VerticalAlignment = Enum.VerticalAlignment.Center
		lay.Padding = UDim.new(0, 10)
		lay.SortOrder = Enum.SortOrder.LayoutOrder
		lay.Parent = row
		local ic = Instance.new("Frame")
		ic.BackgroundTransparency = 1
		ic.Size = UDim2.fromScale(0, 1)
		ic.SizeConstraint = Enum.SizeConstraint.RelativeYY
		ic.Size = UDim2.fromScale(1, 1)
		ic.LayoutOrder = 1
		ic.ZIndex = 5
		ic.Parent = row
		local l = Instance.new("TextLabel")
		l.BackgroundTransparency = 1
		l.FontFace = Font.new("rbxasset://fonts/families/GothamSSm.json", Enum.FontWeight.Heavy)
		l.Text = text
		l.TextColor3 = color
		l.TextScaled = true
		l.AutomaticSize = Enum.AutomaticSize.X
		l.Size = UDim2.fromScale(0, 1)
		l.TextTransparency = 1
		l.LayoutOrder = 2
		l.ZIndex = 5
		local cap = Instance.new("UITextSizeConstraint")
		cap.MaxTextSize = 34
		cap.MinTextSize = 18 -- never small, phones included
		cap.Parent = l
		l.Parent = row
		row.Parent = g
		task.defer(function()
			-- icons size from the row's real height
			local h = math.max(18, math.floor(row.AbsoluteSize.Y))
			if okIcons and ShopIcons then
				local d = ShopIcons.draw(icon, ic, math.floor(h * 0.8), color)
				for _, x in d:GetDescendants() do
					if x:IsA("GuiObject") then
						x.ZIndex = 5
					end
				end
			end
		end)
		table.insert(lines, l)
	end
	-- the dollar icon instead of "$" (user): icon, then "+120  EARNED" / "-450  FINE"
	if not evt.mission then -- (heist MISSION: a chase quest's catch shows no money lines: no pot, no fine)
		moneyLine(1, "+" .. UIKit.commas(math.floor(num(evt.earned) + 0.5)) .. "  EARNED", Color3.new(1, 1, 1), "cash")
		moneyLine(2, "-" .. UIKit.commas(math.floor(num(evt.fined) + 0.5)) .. "  FINE", RED, "cash")
	end
	g.Parent = player:WaitForChild("PlayerGui")

	for _, f in fades do
		if f[1] ~= word then
			tween(f[1], FADE_IN, { [f[2]] = f[3] })
		end
	end
	word.TextTransparency = 0
	edge.Transparency = 0
	tween(wsc, 0.35, { Scale = 1 }, Enum.EasingStyle.Back)
	task.delay(0.6, function()
		if gui == g then
			for _, l in lines do
				tween(l, 0.3, { TextTransparency = 0 })
			end
		end
	end)
	task.delay(HOLD, function()
		if my ~= token or gui ~= g then
			return
		end
		for _, f in fades do
			tween(f[1], FADE_OUT, { [f[2]] = 1 })
		end
		for _, l in lines do
			tween(l, FADE_OUT, { TextTransparency = 1 })
		end
		tween(cc, FADE_OUT, { Saturation = 0, Contrast = 0, Brightness = 0 })
		task.delay(FADE_OUT + 0.05, function()
			if my == token then
				cleanup()
			end
			-- (no cash top-up offer after the fine any more: 2026-10-29, user: "stop adding top up popup
			-- when getting caught by police"; it opened PanelHost.offerCash for fines of 1,500+)
		end)
	end)
end

return BustedScreen
