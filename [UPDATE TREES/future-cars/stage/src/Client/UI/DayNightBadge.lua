--!strict
-- DayNightBadge: a small sun / moon badge under the HUD minimap that shows whether it is day
-- or night (user: "have somewhere hud which displays night or day -> use icons with faded
-- backdrop behind it ... and then have a visual transition between the two").
-- It follows DayNightController.isNight(). When that flips, the old icon sinks and fades out
-- of a round clip while the new one rises in, and the backdrop's tint shifts from warm amber
-- to night blue (or back): a little sunset / moonrise. No text.
-- It mounts itself into the HUD beside the Minimap frame and re-mounts whenever the HUD is
-- rebuilt (phone/desktop switch, role change), so the HUD code needs no hook for it.
-- Shown only while this player's world plays the cycle (DayNightController.cycling()).
local Players = game:GetService("Players")

local UIKit = require(script.Parent:WaitForChild("UIKit"))
local DayNight = require(script.Parent.Parent:WaitForChild("Controllers"):WaitForChild("DayNightController"))

local C = UIKit.C
local frame, corner, stroke, new, tween = UIKit.frame, UIKit.corner, UIKit.stroke, UIKit.new, UIKit.tween

local DayNightBadge = {}

local SUN = Color3.fromRGB(255, 198, 92)
local MOON = Color3.fromRGB(222, 230, 255)
local MOON_SHADOW = Color3.fromRGB(24, 30, 50)
local DAY_TINT = Color3.fromRGB(196, 132, 48)
local NIGHT_TINT = Color3.fromRGB(46, 74, 168)
local GAP = 8 -- below the minimap
local SINK = 0.62 -- how far (in clip heights) an icon sinks out of view
local SWAP_TIME = 1.1
local POLL = 0.25
local QUIET_AFTER_MOUNT = 3 -- the first reading after (re)mounting snaps instead of animating

local player = Players.LocalPlayer
local badge: any = nil -- { root, minimap, sun, moon, glow, night }
local mountedAt = 0
local previewUntil = 0

local function sunIcon(parent: Instance, s: number): any
	local h = new("CanvasGroup", {
		Name = "Sun", Size = UDim2.fromOffset(s, s), AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5), BackgroundTransparency = 1, BorderSizePixel = 0,
	}, parent)
	local core = UIKit.circle(h, math.floor(s * 0.46), { BackgroundTransparency = 0, BackgroundColor3 = SUN })
	core.Name = "Core"
	local thick = math.max(2, math.floor(s * 0.09 + 0.5))
	local len = math.max(3, math.floor(s * 0.16 + 0.5))
	local r = s * 0.39
	for i = 0, 7 do
		local a = math.rad(i * 45)
		local ray = frame(h, {
			Name = "Ray", BackgroundTransparency = 0, BackgroundColor3 = SUN, Size = UDim2.fromOffset(thick, len),
			AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, math.sin(a) * r, 0.5, -math.cos(a) * r), Rotation = i * 45,
		})
		corner(ray, "full")
	end
	return h
end

-- A crescent: a pale disc with a dark disc slid over it, clipped to the moon's round edge
-- by the CanvasGroup (the shadow lets a little earthshine through).
local function moonIcon(parent: Instance, s: number): any
	local dm = math.floor(s * 0.66)
	local disc = new("CanvasGroup", {
		Name = "Moon", Size = UDim2.fromOffset(dm, dm), AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5), BackgroundTransparency = 0, BackgroundColor3 = MOON, BorderSizePixel = 0,
	}, parent)
	corner(disc, "full")
	local shadow = frame(disc, {
		Name = "Shadow", BackgroundTransparency = 0.08, BackgroundColor3 = MOON_SHADOW, Size = UDim2.fromOffset(dm, dm),
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, math.floor(dm * 0.36), 0.5, -math.floor(dm * 0.2)),
	})
	corner(shadow, "full")
	return disc
end

-- right-aligned just under the minimap (offsets are design pixels: the HUD root carries the UIScale);
-- just ABOVE a minimap anchored at its bottom (tablets since 2026-10-29: Hud.placeTabletMap, the
-- joystick is under it; DailyButton stacks the same way)
local function place(b: any)
	local mm = b.minimap
	local pos, anchor = mm.Position, mm.AnchorPoint
	local right = pos.X.Offset + (1 - anchor.X) * mm.Size.X.Offset
	local above = anchor.Y >= 1
	local top = pos.Y.Offset - anchor.Y * mm.Size.Y.Offset
	local ay = if above then 1 else 0
	if b.root.AnchorPoint.Y ~= ay then
		b.root.AnchorPoint = Vector2.new(1, ay)
	end
	b.root.Position = UDim2.new(pos.X.Scale, right, pos.Y.Scale, if above then top - GAP else top + mm.Size.Y.Offset + GAP)
end

local function show(b: any, night: boolean, animate: boolean)
	b.night = night
	local inIcon = if night then b.moon else b.sun
	local outIcon = if night then b.sun else b.moon
	local tint = if night then NIGHT_TINT else DAY_TINT
	local centre = UDim2.fromScale(0.5, 0.5)
	local below = UDim2.fromScale(0.5, 0.5 + SINK)
	if not animate then
		inIcon.Position, inIcon.GroupTransparency = centre, 0
		outIcon.Position, outIcon.GroupTransparency = below, 1
		b.glow.BackgroundColor3 = tint
		return
	end
	-- the old body sets, the new one rises a beat later, the sky tint follows
	tween(outIcon, SWAP_TIME * 0.6, { Position = below, GroupTransparency = 1 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	inIcon.Position, inIcon.GroupTransparency = below, 1
	task.delay(SWAP_TIME * 0.4, function()
		if b.night == night and inIcon.Parent then
			tween(inIcon, SWAP_TIME * 0.6, { Position = centre, GroupTransparency = 0 }, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
		end
	end)
	tween(b.glow, SWAP_TIME, { BackgroundColor3 = tint }, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
end

local function build(minimap: Frame): any
	local s = minimap.Size.X.Offset
	local d = math.clamp(math.floor(s * 0.24), 30, 44)
	local root = frame(minimap.Parent, { Name = "DayNight", Size = UDim2.fromOffset(d, d), AnchorPoint = Vector2.new(1, 0) })
	-- faded backdrop: translucent charcoal, with the tint glowing up from the bottom edge
	local back = frame(root, { Name = "Backdrop", BackgroundTransparency = 0.35, BackgroundColor3 = C.charcoal, Size = UDim2.fromScale(1, 1) })
	corner(back, "full")
	stroke(back, C.hair, 1.5, 0.2)
	local glow = frame(root, { Name = "Glow", BackgroundTransparency = 0, BackgroundColor3 = DAY_TINT, Size = UDim2.fromScale(1, 1) })
	corner(glow, "full")
	new("UIGradient", {
		Rotation = 90,
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.45, 0.88), NumberSequenceKeypoint.new(1, 0.55) }),
	}, glow)
	-- the icons slide inside a round clip so they vanish at the badge's edge
	local clip = new("CanvasGroup", {
		Name = "Clip", Size = UDim2.new(1, -4, 1, -4), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
		BackgroundTransparency = 1, BorderSizePixel = 0,
	}, root)
	corner(clip, "full")
	local iconSize = math.floor(d * 0.66)
	local b = { root = root, minimap = minimap, glow = glow, sun = sunIcon(clip, iconSize), moon = moonIcon(clip, iconSize), night = false }
	place(b)
	return b
end

local function findMinimap(): Frame?
	local gui = player:FindFirstChildOfClass("PlayerGui")
	if not gui then
		return nil
	end
	for _, d in gui:GetDescendants() do
		if d.Name == "Minimap" and d:IsA("Frame") and d.Parent and d.Parent.Name == "HUD" then
			return d :: Frame
		end
	end
	return nil
end

local function tick()
	if badge and not (badge.minimap.Parent and badge.root.Parent) then
		badge.root:Destroy()
		badge = nil
	end
	if not badge then
		local mm = findMinimap()
		if not mm then
			return
		end
		badge = build(mm)
		mountedAt = os.clock()
		show(badge, DayNight.isNight(), false)
		return
	end
	place(badge)
	-- only while this player's world plays the cycle (not while SETTINGS holds it at day or night, or
	-- DayNightConfig.FixedClock pins it for everyone)
	badge.root.Visible = DayNight.cycling()
	local night = DayNight.isNight()
	if night ~= badge.night and os.clock() >= previewUntil then
		show(badge, night, os.clock() - mountedAt > QUIET_AFTER_MOUNT)
	end
end

-- tests: play the real transition to a state and hold it for a few seconds
function DayNightBadge.preview(night: boolean, hold: number?)
	if badge then
		previewUntil = os.clock() + (hold or 5)
		show(badge, night, true)
	end
end

function DayNightBadge:Start()
	while true do
		local ok, err = pcall(tick)
		if not ok then
			warn("[DayNightBadge]", err)
		end
		task.wait(POLL)
	end
end

return DayNightBadge
