--!strict
-- Notice (2026-11-07): the one place every "why you can't do that" notice shows (user: "Notifications for whenever you
-- can't access stuff. (for example, you can't create a race while you're in a police chase/doing a story quest, so let
-- them know instead of just making the button do nothing so they know why they can't perform that action yet").
--   Notice.show(key, n?) -> boolean   key = a Shared/NoticeConfig.Reasons key, n = the number its words carry ("WAIT 9s").
--                                     The server's Lib/Notices.tell arrives here (the Notice remote). false = not shown
--                                     (an unknown key, or the same one already on screen: that one is nudged).
--   UIKit.why(button) / UIKit.why(nil, key, n?) call it: a disabled button names its reason in its NoticeWhy attribute
--   (UIKit.button, RaceKit.chromeButton and PanelHost's gamepad A show it), anything else passes a key.
-- The look is the refused JOIN's tag (RaceKit.pill: police-red caps on a dark red wash, a darker stroke) a size up, with
-- the reason's Astra icon before the words (NoticeConfig: the padlock, the RACES helmet, the car, the bill, INVITE).
-- One at a time: a new notice takes the place of the one showing (never stacked); the same one again within
-- NoticeConfig.Repeat s only nudges it. On for NoticeConfig.Hold s, then it fades. Nothing to press or select.
-- Where: its own ScreenGui (RaceKit.layer "RoadsterNotice", DisplayOrder 72: over the HUD, the panels and their dim, the
-- tutorial, the crate reveal and the admin panel; under the black fades), top centre: under the HUD's top row
-- (Hud.centreTop, the caught bar's slot) and under whatever is there (Admin Abuse's run bar and a chase quest's bar by
-- their AdminRunBottom / MissionBarBottom, the caught bar, the race cards), placed again 4 times a second while it shows;
-- in the upgrade shop under its tabs (UIController.toastY).
-- Studio: Notice.state() -> { key, text, visible, y } (checks).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local UIKit = require(script.Parent:WaitForChild("UIKit"))
local RaceKit = require(script.Parent:WaitForChild("RaceKit"))
local RaceUIConfig = require(UIKit.Shared:WaitForChild("Race"):WaitForChild("RaceUIConfig"))
local ProgressConfig = require(UIKit.Shared:WaitForChild("ProgressConfig"))
local NoticeConfig = require(UIKit.Shared:WaitForChild("NoticeConfig"))

local frame, corner, new, tween = UIKit.frame, UIKit.corner, UIKit.new, UIKit.tween
local X = Enum.AutomaticSize.X
local TINT = RaceUIConfig.Color.police
local ORDER = 72
local GAP = 8 -- UI units under what sits above it

local Notice = {}

local player = Players.LocalPlayer
local cur: any = nil -- the built notice { holder, pill, stroke, icon, word, scale, phone, fades }
local st = { key = nil :: string?, text = "", at = -math.huge, nudged = -math.huge, token = 0, visible = false, y = 0 }

local function build(): any
	local P = RaceKit.phone()
	if cur and cur.holder.Parent and cur.phone == P then
		return cur
	end
	if cur then
		cur.holder:Destroy()
		cur = nil
	end
	local root = RaceKit.layer("RoadsterNotice", ORDER)
	local h = if P then 32 else 40
	local holder = frame(root, {
		Name = "Notice", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 0), AutomaticSize = X,
		Size = UDim2.fromOffset(0, h), Visible = false, ZIndex = 10,
	})
	local pill = frame(holder, {
		Name = "Pill", AutomaticSize = X, Size = UDim2.fromOffset(0, h), BackgroundTransparency = 0.06,
		BackgroundColor3 = RaceUIConfig.shade(TINT, 0.22), ZIndex = 10,
	})
	corner(pill, "full")
	local stroke = RaceKit.stroke(pill, RaceUIConfig.shade(TINT, 0.12), 1.5)
	UIKit.pad(pill, if P then 10 else 13, if P then 14 else 18, 0, 0)
	UIKit.list(pill, "x", if P then 6 else 8, Enum.HorizontalAlignment.Center, Enum.VerticalAlignment.Center)
	local iconS = if P then 20 else 25
	local icon = new("ImageLabel", {
		Name = "Icon", BackgroundTransparency = 1, Image = "", ScaleType = Enum.ScaleType.Fit,
		Size = UDim2.fromOffset(iconS, iconS), LayoutOrder = 1, ZIndex = 11,
	}, pill)
	local word = RaceKit.caps(pill, "", if P then 13 else 16, TINT, {
		Name = "Word", AutomaticSize = X, Size = UDim2.fromScale(0, 1), LayoutOrder = 2, ZIndex = 11,
	})
	local scale = new("UIScale", { Name = "Pop" }, holder)
	cur = { holder = holder, pill = pill, stroke = stroke, icon = icon, word = word, scale = scale, phone = P, fades = {} }
	return cur
end

-- The notice's top (UI units in its layer): under the HUD's top row, under any bar or card at the top centre.
local function topY(c: any): number
	local ui = RaceKit.ui()
	local P = RaceKit.phone()
	local s = RaceKit.scale()
	local layer = c.holder.Parent
	local layerTop = if layer and layer:IsA("GuiObject") then layer.AbsolutePosition.Y else 0
	local y = if P then 64 else 14
	local hud = RaceKit.hud()
	if ui and ui.mode == "Garage" and tonumber(ui.toastY) then
		y = tonumber(ui.toastY) :: number
	elseif hud and tonumber(hud.centreTop) then
		y = tonumber(hud.centreTop) :: number
	end
	local function under(bottom: any)
		if type(bottom) == "number" and bottom == bottom and bottom < 1e5 then
			y = math.max(y, math.ceil((bottom - layerTop) / s) + GAP)
		end
	end
	if typeof(player) == "Instance" then
		under(player:GetAttribute("AdminRunBottom"))
		under(player:GetAttribute("MissionBarBottom"))
	end
	local caught = hud and hud.caught
	if caught and caught.Visible and caught.Parent then
		under(caught.AbsolutePosition.Y + caught.AbsoluteSize.Y)
	end
	-- the race cards (UI/RaceAlerts' stack in the RoadsterRace layer) while one shows
	local pg = if typeof(player) == "Instance" then player:FindFirstChildOfClass("PlayerGui") else nil
	local rg = pg and pg:FindFirstChild("RoadsterRace")
	local rr = rg and rg:IsA("ScreenGui") and rg.Enabled and rg:FindFirstChild("Root")
	local stack = rr and rr:FindFirstChild("Alerts")
	if stack and stack:IsA("GuiObject") and stack.Visible and stack.AbsoluteSize.Y > 4 then
		under(stack.AbsolutePosition.Y + stack.AbsoluteSize.Y)
	end
	return y
end

local function stopFades(c: any)
	for _, tw in c.fades do
		tw:Cancel()
	end
	table.clear(c.fades)
end

function Notice.show(key: any, n: any): boolean
	local text = NoticeConfig.text(key, n)
	if not text then
		return false
	end
	local okB, c = pcall(build)
	if not okB or not c then
		return false
	end
	local now = os.clock()
	if st.visible and st.key == key and now - st.at < NoticeConfig.Repeat then
		-- the same again (another press, or two hooks answering one press): the words kept fresh, a nudge at most every 0.15 s
		if c.word.Text ~= text then
			c.word.Text = text
			st.text = text
		end
		if now - st.nudged > 0.15 then
			st.nudged = now
			c.scale.Scale = 1.08
			tween(c.scale, 0.2, { Scale = 1 }, Enum.EasingStyle.Quad)
		end
		return false
	end
	st.token += 1
	local token = st.token
	st.key, st.text, st.at, st.nudged, st.visible = key, text, now, now, true
	stopFades(c)
	local r = NoticeConfig.Reasons[key]
	-- (SKYDIVE 2026-11-22: icon "none" = the words alone: a hint, not a refusal)
	local img = if r.icon == "none" then "" else (ProgressConfig.Icons[r.icon or "lock"] or ProgressConfig.Icons.lock)
	-- V5 2026-11-28: a reason whose icon art is "" (not uploaded yet) shows its `fallback` key's art (needGlider: glider -> shop)
	if img == "" and type(r.fallback) == "string" then
		img = ProgressConfig.Icons[r.fallback] or ""
	end
	c.icon.Image = if type(img) == "string" then img else ""
	c.icon.Visible = c.icon.Image ~= ""
	c.word.Text = text
	c.pill.BackgroundTransparency = 0.06
	c.stroke.Transparency = 0
	c.word.TextTransparency = 0
	c.icon.ImageTransparency = 0
	st.y = topY(c)
	c.holder.Position = UDim2.new(0.5, 0, 0, st.y)
	c.holder.Visible = true
	c.scale.Scale = 0.85
	tween(c.scale, 0.22, { Scale = 1 }, Enum.EasingStyle.Back)
	task.spawn(function()
		local untilT = now + NoticeConfig.Hold
		while st.token == token and os.clock() < untilT do
			task.wait(0.25)
			if st.token == token and c.holder.Parent then
				local y = topY(c)
				if y ~= st.y then
					st.y = y
					c.holder.Position = UDim2.new(0.5, 0, 0, y)
				end
			end
		end
		if st.token ~= token or not c.holder.Parent then
			return
		end
		local f = NoticeConfig.Fade
		c.fades = {
			tween(c.pill, f, { BackgroundTransparency = 1 }),
			tween(c.stroke, f, { Transparency = 1 }),
			tween(c.word, f, { TextTransparency = 1 }),
			tween(c.icon, f, { ImageTransparency = 1 }),
		}
		task.wait(f + 0.02)
		if st.token == token then
			st.visible = false
			c.holder.Visible = false
		end
	end)
	return true
end

function Notice.state(): any
	return { key = st.key, text = st.text, visible = st.visible, y = st.y }
end

function Notice:Init() end

function Notice:Start()
	-- the server's notices (Lib/Notices): the remote is waited for here, never in Init (a server without it can't hold up the others)
	local remotes = ReplicatedStorage:WaitForChild("Remotes", 30)
	local r = remotes and remotes:WaitForChild("Notice", 30)
	if r and r:IsA("RemoteEvent") then
		r.OnClientEvent:Connect(function(key: any, n: any)
			Notice.show(key, n)
		end)
	end
end

return Notice
