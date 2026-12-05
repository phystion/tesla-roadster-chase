--!strict
-- SkydiveHud (SKYDIVE 2026-11-22, contract V): the skydive's one small readout (PS 7: no new button, minimal text). Reads
-- Controllers/SkydiveController.state() each frame.
--   * While diving: a down chevron and the height over the sea in the game's metre ("350 m", MapPing's metre: 2.5 studs);
--     outside the quest also a ring and the rings passed ("3/10": in the quest MissionHud's tracker counts them).
--   * After a landing on the islet, for SkydiveConfig.Hud.EndHold s: the ring and the rings passed, the target and the metres
--     from the bull's-eye, and the score (a crown when it is a new best).
--   * The first dive ever: one hint (UI/Notice "skyOpen": SkydiveController shows it).
-- Its own ScreenGui (DisplayOrder 48, under MissionHud's 49), top centre a quarter down the screen (clear of the HUD's top
-- row, the quest ping's arrow at the bottom centre and the touch controls in the bottom corners); hidden during a talk.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local UIKit = require(script.Parent:WaitForChild("UIKit"))
local SkydiveConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("SkydiveConfig"))

local C, F = UIKit.C, UIKit.F
local frame, label, corner = UIKit.frame, UIKit.label, UIKit.corner
local K = SkydiveConfig

local SkydiveHud = {}
local player = Players.LocalPlayer
local PHONE = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled

local gui: ScreenGui? = nil
local pill: Frame? = nil
local parts: any = {}

-- SKYDIVE review: found once, not two FindFirstChild + a require every frame
local controllerMod: any = nil
local function controller(): any
	if controllerMod then
		return controllerMod
	end
	local f = script.Parent.Parent:FindFirstChild("Controllers")
	local m = f and f:FindFirstChild("SkydiveController")
	if not m then
		return nil
	end
	local ok, mod = pcall(require, m)
	controllerMod = if ok then mod else nil
	return controllerMod
end

-- a ring glyph (a circle's outline) / a target glyph (two outlines and a dot)
local function ringGlyph(parent: Instance, s: number, order: number): Frame
	local h = frame(parent, { Size = UDim2.fromOffset(s, s), LayoutOrder = order })
	local c = frame(h, { Size = UDim2.fromOffset(s - 4, s - 4), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5) })
	corner(c, "full")
	UIKit.stroke(c, C.cyan, math.max(2, math.floor(s * 0.12)))
	return h
end
local function targetGlyph(parent: Instance, s: number, order: number): Frame
	local h = ringGlyph(parent, s, order)
	local dot = frame(h, { Size = UDim2.fromOffset(math.floor(s * 0.3), math.floor(s * 0.3)), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
		BackgroundTransparency = 0, BackgroundColor3 = C.red })
	corner(dot, "full")
	return h
end

local function build()
	if gui and gui.Parent then
		return
	end
	local g = Instance.new("ScreenGui")
	g.Name = "SkydiveHud"
	g.DisplayOrder = 48
	g.ResetOnSpawn = false
	g.IgnoreGuiInset = false
	local size = if PHONE then K.Hud.PhoneText else K.Hud.Text
	local p = frame(g, {
		Name = "Pill", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.25), AutomaticSize = UIKit.X,
		Size = UDim2.fromOffset(0, size + 16), BackgroundTransparency = 0.25, BackgroundColor3 = C.charcoal, Visible = false,
	})
	corner(p, "full")
	UIKit.stroke(p, C.hair, 1.5)
	UIKit.pad(p, 14, 14, 0, 0)
	UIKit.list(p, "x", 8, Enum.HorizontalAlignment.Center, Enum.VerticalAlignment.Center)
	local glyph = size - 4
	-- diving: the height
	local down = frame(p, { Name = "Down", Size = UDim2.fromOffset(glyph, glyph), LayoutOrder = 1 })
	UIKit.chevron(down, "down", glyph, math.max(2, math.floor(glyph * 0.14)), C.cyan, UDim2.fromScale(0.5, 0.5))
	local height = label(p, "", size, F.display, C.silver, { Name = "Height", AutomaticSize = UIKit.X, Size = UDim2.fromScale(0, 1), LayoutOrder = 2 })
	-- the rings
	local ring = ringGlyph(p, glyph, 3)
	local rings = label(p, "", size, F.display, C.silver, { Name = "Rings", AutomaticSize = UIKit.X, Size = UDim2.fromScale(0, 1), LayoutOrder = 4 })
	-- after a landing: the bull's-eye and the score
	local target = targetGlyph(p, glyph, 5)
	local dist = label(p, "", size, F.display, C.silver, { Name = "Dist", AutomaticSize = UIKit.X, Size = UDim2.fromScale(0, 1), LayoutOrder = 6 })
	local crownHolder = frame(p, { Name = "Best", Size = UDim2.fromOffset(glyph, glyph), LayoutOrder = 7 })
	pcall(UIKit.crownIcon, crownHolder, glyph, C.cyan, UDim2.fromScale(0.5, 0.5))
	local score = label(p, "", size, F.display, C.cyan, { Name = "Score", AutomaticSize = UIKit.X, Size = UDim2.fromScale(0, 1), LayoutOrder = 8 })
	g.Parent = player:WaitForChild("PlayerGui")
	gui, pill = g, p
	parts = { down = down, height = height, ring = ring, rings = rings, target = target, dist = dist, best = crownHolder, score = score }
end

local function set(o: GuiObject, visible: boolean)
	if o.Visible ~= visible then
		o.Visible = visible
	end
end
local function text(o: TextLabel, s: string)
	if o.Text ~= s then
		o.Text = s
	end
end

local function step()
	local SC = controller()
	local v = SC and SC.state and SC.state()
	local p = pill
	if not p or not v then
		return
	end
	local talk = player:GetAttribute("TalkActive") == true
	local last = v.last
	local ending = not v.diving and type(last) == "table" and last.result == "islet" and os.clock() - (v.lastAt or 0) < K.Hud.EndHold
	set(p, (v.diving or ending) and not talk)
	if v.diving then
		set(parts.down, true)
		set(parts.height, true)
		text(parts.height, UIKit.commas(v.height or 0) .. " m")
		local showRings = not v.quest
		set(parts.ring, showRings)
		set(parts.rings, showRings)
		if showRings then
			text(parts.rings, ("%d/%d"):format(math.floor(v.rings or 0), math.floor(v.total or 0)))
		end
		set(parts.target, false)
		set(parts.dist, false)
		set(parts.best, false)
		set(parts.score, false)
	elseif ending then
		set(parts.down, false)
		set(parts.height, false)
		set(parts.ring, true)
		set(parts.rings, true)
		text(parts.rings, ("%d/%d"):format(math.floor(tonumber(last.rings) or 0), math.floor(tonumber(last.total) or 0)))
		set(parts.target, true)
		set(parts.dist, true)
		text(parts.dist, UIKit.commas(tonumber(last.dist) or 0) .. " m")
		set(parts.best, last.newBest == true)
		set(parts.score, true)
		text(parts.score, UIKit.commas(tonumber(last.score) or 0))
	end
end

function SkydiveHud:Init() end

function SkydiveHud:Start()
	build()
	player.CharacterAdded:Connect(function()
		task.defer(build)
	end)
	RunService.RenderStepped:Connect(function()
		local ok, err = pcall(step)
		if not ok then
			warn("[SkydiveHud]", err)
		end
	end)
end

return SkydiveHud
