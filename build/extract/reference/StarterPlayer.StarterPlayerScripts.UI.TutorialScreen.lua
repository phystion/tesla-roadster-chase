--!strict
-- TutorialScreen: Mia's speech bubble during the first ride — one short line per
-- step of the tutorial (the server decides when a step is done), a bouncing finger
-- on the exact button to press, a LET'S GO button on the first one, and SKIP for
-- anyone who already knows the game.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared.Net)
local Config = require(Shared.Config)
local Stops = require(Shared.Stops)

local UIKit = require(script.Parent.UIKit)
local Store = require(script.Parent.Store)

local player = Players.LocalPlayer
local C = UIKit.Colors

local TutorialScreen = {}

local gui: ScreenGui
local root: Frame
local phone = false
local els: { [string]: any } = {}
local dismissed: any = nil -- the tutorial step whose card was closed with GOT IT!

local function lines(step: string, data: any): (string, string?)
	local touch = UIKit.isTouch()
	if step == "intro" then
		return ("Hi! I'm %s! You drive, I do makeup. Then we swap!"):format(Config.TutorialFriend), "LET'S GO!"
	elseif step == "drive" then
		return if touch then "Hold GO to drive!" else "Hold W to drive, A / D to steer!", nil
	elseif step == "stop" then
		return "Follow the pink arrow to Cloud Cafe! First one there wins a bonus!", nil
	elseif step == "radio" then
		return "Turn on the music!", nil
	elseif step == "choose" then
		return "Pick our next stop!", nil
	elseif step == "swap" then
		return "Swap! I drive, you do makeup!", nil
	elseif step == "makeup" then
		local theme = Config.themeById(data and data.theme or "pastel")
		return ("Theme: %s! Paint the face in the mirror, then tap DONE."):format(theme and theme.name or "Pastel Princess"), "GOT IT!"
	elseif step == "show" then
		return "", nil -- the show has its own screen; no bubble over the stage
	end
	return "", nil
end

-- what the finger points at for a step: (target, side) where side is "below",
-- "above" or "right" of the target
local function pointerTarget(step: string): (GuiObject?, string)
	local hud = player.PlayerGui:FindFirstChild("DriveHud")
	local hudRoot = hud and hud:FindFirstChild("Root")
	if not hudRoot or not (hud :: ScreenGui).Enabled then
		return nil, "below"
	end
	if step == "drive" and UIKit.isTouch() then
		return hudRoot:FindFirstChild("Gas", true) :: GuiObject?, "above"
	elseif step == "radio" then
		local card = hudRoot:FindFirstChild("Radio")
		if card and (card :: GuiObject).Visible then
			return card:FindFirstChild("Play", true) :: GuiObject?, "below"
		end
		return hudRoot:FindFirstChild("RadioPill") :: GuiObject?, "below"
	elseif step == "choose" then
		local panel = hudRoot:FindFirstChild("StopsPanel")
		if panel and (panel :: GuiObject).Visible then
			-- phones: a row in the right column below Mia's bubble; PC: the 2nd row of the list
			local stop = Stops.List[if phone then 4 else 2]
			return panel:FindFirstChild(stop.id, true) :: GuiObject?, "right"
		end
		return hudRoot:FindFirstChild("StopsButton") :: GuiObject?, "below"
	end
	return nil, "below"
end

local function build()
	for _, c in root:GetChildren() do
		if not c:IsA("UIScale") then
			c:Destroy()
		end
	end
	els = { finger = els.finger }
	local w = if phone then 300 else 580
	local h = if phone then 100 else 128
	local body = UIKit.panel(root, { Name = "Bubble", Size = UDim2.fromOffset(w, h), AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, if phone then 56 else 136), Radius = 26, Color = Color3.fromRGB(255, 250, 253) })
	els.bubble = body.Parent
	els.bubbleH = h
	local face = UIKit.make("Frame", { BackgroundColor3 = C.Pink, Size = UDim2.fromOffset(if phone then 52 else 72, if phone then 52 else 72), Position = UDim2.new(0, 12, 0.5, 0), AnchorPoint = Vector2.new(0, 0.5), Parent = body })
	UIKit.corner(face, 999)
	UIKit.stroke(face, C.White, 4)
	UIKit.text(face, { Text = string.upper(string.sub(Config.TutorialFriend, 1, 1)), TextSize = if phone then 26 else 36, Color = C.White, XAlign = Enum.TextXAlignment.Center, Size = UDim2.fromScale(1, 1) })
	local x = if phone then 74 else 98
	UIKit.text(body, { Text = string.upper(Config.TutorialFriend), TextSize = if phone then 14 else 18, Color = C.Pink, Position = UDim2.fromOffset(x, 8), Size = UDim2.fromOffset(200, if phone then 18 else 22) })
	els.text = UIKit.text(body, { Text = "", TextSize = if phone then 15 else 19, Font = UIKit.BodyFont, Wrap = true, YAlign = Enum.TextYAlignment.Top, Position = UDim2.fromOffset(x, if phone then 27 else 32), Size = UDim2.new(1, -x - 12, 1, if phone then -32 else -38) })
	els.next = UIKit.button(root, { Name = "Next", Style = "pink", Text = "LET'S GO!", TextSize = if phone then 18 else 24, Size = UDim2.fromOffset(if phone then 150 else 210, if phone then 44 else 58), AnchorPoint = Vector2.new(0.5, 0), OnClick = function()
		local t = Store.get("tutorial")
		if t and t.step == "makeup" then
			-- the makeup card sits over the mirror: GOT IT! just puts it away
			dismissed = t
			TutorialScreen:Refresh()
			return
		end
		Net.send("TutorialStep", "next")
		els.next.Visible = false
	end })
	els.next.Visible = false
	els.skip = UIKit.button(root, { Name = "Skip", Style = "white", Text = "SKIP TUTORIAL", TextSize = if phone then 14 else 17, Size = UDim2.fromOffset(if phone then 140 else 184, if phone then 34 else 42), OnClick = function()
		Net.send("TutorialSkip")
	end })
	TutorialScreen:Refresh()
end

function TutorialScreen:Refresh()
	if not els.text then
		return
	end
	local inTut = player:GetAttribute("InTutorial") == true
	gui.Enabled = inTut
	local t = Store.get("tutorial")
	if not inTut or not t then
		return
	end
	local text, button = lines(t.step, t.data)
	els.text.Text = text
	local phase = Store.get("phase")
	local makeupCard = t.step == "makeup"
	local showBubble = text ~= "" and not (makeupCard and dismissed == t)
	els.bubble.Visible = showBubble
	els.next.Visible = showBubble and button ~= nil
	if button then
		UIKit.setButtonText(els.next, button)
	end
	-- keep clear of the HUD. Driving on a phone the bubble sits right of the
	-- STOPS / Radio pills and their dropdowns; the makeup card is a short note over
	-- the mirror that GOT IT! puts away.
	local bubbleY: number
	local x: number
	if makeupCard then
		x = if phone then -16 else 2 -- over the mirror (phones: it sits 16 left of centre)
		bubbleY = if phone then 112 else 210
	elseif phone then
		x = 80
		bubbleY = 56 -- under the speed pill
	else
		x = 0
		bubbleY = if phase == "makeup" then 70 else 136
	end
	els.bubble.Position = UDim2.new(0.5, x, 0, bubbleY)
	els.next.Position = UDim2.new(0.5, x, 0, bubbleY + els.bubbleH + (if phone then 8 else 12))
	-- SKIP, clear of everything you tap: while driving, under the friend card on phones
	-- and right-side middle on PC, both above the HOLD pointer over the GAS square; on
	-- the makeup screen, bottom left on phones (the colour palettes take the top right)
	-- and top left on PC
	els.skip.Size = if phone then UDim2.fromOffset(if phase == "makeup" then 132 else 136, 32) else UDim2.fromOffset(184, 42)
	if phase == "makeup" then
		els.skip.AnchorPoint = if phone then Vector2.new(0, 1) else Vector2.zero
		els.skip.Position = if phone then UDim2.new(0, 8, 1, -8) else UDim2.fromOffset(20, 22)
	else
		els.skip.AnchorPoint = if phone then Vector2.new(1, 0) else Vector2.new(1, 1)
		els.skip.Position = if phone then UDim2.new(1, -8, 0, 166) else UDim2.new(1, -12, 1, -250)
	end
	els.skip.Visible = phase ~= "show"
	if makeupCard and showBubble and els.autoHideFor ~= t then
		-- nobody should have to paint around the card: it goes away on its own too
		els.autoHideFor = t
		task.delay(14, function()
			if Store.get("tutorial") == t and dismissed ~= t then
				dismissed = t
				TutorialScreen:Refresh()
			end
		end)
	end
end

function TutorialScreen:Init()
	gui, _, root = UIKit.screen("TutorialScreen", 25, function(isPhone)
		phone = isPhone
		build()
	end)
	gui.Enabled = false
	-- the finger lives straight in the ScreenGui (not the scaled root) so it can sit
	-- on another screen's button by its AbsolutePosition
	local tag = UIKit.make("TextLabel", {
		Name = "Finger",
		BackgroundColor3 = C.Pink,
		Size = UDim2.fromOffset(58, 28),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Font = UIKit.Font,
		TextSize = 15,
		TextColor3 = C.White,
		Text = "TAP",
		ZIndex = 50,
		Visible = false,
		Parent = gui,
	})
	UIKit.corner(tag, 999)
	UIKit.stroke(tag, C.White, 3)
	els.finger = tag
end

local WORD = { below = "TAP", above = "HOLD", right = "TAP" }

local function updateFinger()
	local finger = els.finger
	if not finger then
		return
	end
	local t = Store.get("tutorial")
	local target, side = nil, "below"
	if gui.Enabled and t then
		target, side = pointerTarget(t.step)
	end
	if not target or not target.Visible or target.AbsoluteSize.X < 2 then
		finger.Visible = false
		return
	end
	local size = if phone then 30 else 38
	local bob = math.sin(os.clock() * 7) * 5
	local pos, abs = target.AbsolutePosition, target.AbsoluteSize
	local x, y
	if side == "right" then
		x, y = pos.X + abs.X + size * 0.6 + bob, pos.Y + abs.Y / 2
	elseif side == "above" then
		x, y = pos.X + abs.X / 2, pos.Y - size * 0.6 + bob
	else
		x, y = pos.X + abs.X / 2, pos.Y + abs.Y + size * 0.6 - bob
	end
	finger.Size = UDim2.fromOffset(size * 1.9, size * 0.95)
	finger.TextSize = math.floor(size * 0.5)
	finger.Text = WORD[side] or "TAP"
	finger.Position = UDim2.fromOffset(x - gui.AbsolutePosition.X, y - gui.AbsolutePosition.Y)
	finger.Visible = true
end

function TutorialScreen:Start()
	RunService.Heartbeat:Connect(updateFinger)
	Store.observe("tutorial", function()
		TutorialScreen:Refresh()
	end)
	Store.observe("phase", function()
		TutorialScreen:Refresh()
	end)
	player:GetAttributeChangedSignal("InTutorial"):Connect(function()
		TutorialScreen:Refresh()
	end)
	Store.observe("arrival", function(a)
		if a and a.tutorial and els.text and player:GetAttribute("InTutorial") then
			els.text.Text = ("WOO! First to %s! +%d"):format(a.name or "the cafe", a.bonus or 0)
			els.bubble.Visible = true
		end
	end)
end

return TutorialScreen
