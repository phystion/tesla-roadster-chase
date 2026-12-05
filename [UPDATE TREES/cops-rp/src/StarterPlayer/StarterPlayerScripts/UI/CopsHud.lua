--!strict
--[[
	CopsHud (COPS RP, local copy only, 2026-11-06): one chip in the HUD's top-left column (under the chase panel), in PLAYER CHASE yellow:
	  a cop with a call up: CALL <name> <distance> m (the nearest call: Controllers/CopsController's pings)
	  (a thief's ESCAPE m:ss countdown went with the escape timer, 2026-11-06: a PLAYER CHASE runs until caught, like any chase)
	Hidden otherwise. Mounts itself into the HUD's left column (UI.hud.leftCol) and re-mounts when the HUD is rebuilt (like DailyButton),
	so Hud.lua needs no hook. Hidden with the rest by HIDE HUD (it lives under the HUD root).
]]
local Players = game:GetService("Players")

local UIKit = require(script.Parent:WaitForChild("UIKit"))
local CopsConfig = require(UIKit.Shared:WaitForChild("CopsConfig"))

local C, F = UIKit.C, UIKit.F
local frame, label, corner, stroke, pad, list = UIKit.frame, UIKit.label, UIKit.corner, UIKit.stroke, UIKit.pad, UIKit.list

local CopsHud = {}

local player = Players.LocalPlayer
local YELLOW = CopsConfig.color("ping")
local STUDS_PER_M = 2.5
local UI: any = nil
local chip: any = nil -- { root, word, value, col }
local ctl: any = nil

local function copsCtl(): any
	if not ctl then
		local folder = script.Parent.Parent:FindFirstChild("Controllers")
		local m = folder and folder:FindFirstChild("CopsController")
		if m then
			local ok, mod = pcall(require, m)
			ctl = if ok and type(mod) == "table" then mod else nil
		end
	end
	return ctl
end

local function build(col: Instance, compact: boolean): any
	local root = frame(col, {
		Name = "CopsChip", AutomaticSize = UIKit.XY, Size = UDim2.fromOffset(0, 0), BackgroundTransparency = 0.3,
		BackgroundColor3 = C.charcoal, LayoutOrder = 2, Visible = false,
	})
	corner(root, 10)
	stroke(root, YELLOW, 1.5, 0.35)
	pad(root, if compact then 10 else 14, if compact then 10 else 14, if compact then 5 else 7, if compact then 5 else 7)
	list(root, "x", if compact then 6 else 8, nil, Enum.VerticalAlignment.Center)
	local size = if compact then 13 else 16
	local word = label(root, "", size, F.display, YELLOW, { Name = "Word", AutomaticSize = UIKit.X, Size = UDim2.fromOffset(0, size + 6), LayoutOrder = 1 })
	word:SetAttribute("Fixed", true)
	local value = label(root, "", size, F.display, C.white, { Name = "Value", AutomaticSize = UIKit.X, Size = UDim2.fromOffset(0, size + 6), LayoutOrder = 2 })
	value:SetAttribute("Fixed", true)
	return { root = root, word = word, value = value, col = col }
end

local function setText(l: TextLabel, s: string)
	if l.Text ~= s then
		l.Text = s
	end
end

local function tick()
	local hud = UI and UI.hud
	local col = hud and hud.leftCol
	if chip and (chip.col ~= col or not chip.root.Parent) then
		chip.root:Destroy()
		chip = nil
	end
	if not (col and col.Parent) then
		return
	end
	if not chip then
		chip = build(col, hud.compact == true)
	end
	local show = false
	if player:GetAttribute("Role") == "Cop" then
		local c = copsCtl()
		local pings = c and c.pings and c.pings() or {}
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		local here = if root and root:IsA("BasePart") then root.Position else nil
		local best, bestD = nil, math.huge
		for _, pg in pings do
			local d = if here then Vector3.new(pg.centre.X - here.X, 0, pg.centre.Z - here.Z).Magnitude else 0
			if d < bestD then
				best, bestD = pg, d
			end
		end
		if best then
			setText(chip.word, "CALL")
			setText(chip.value, string.format("%s  %d m", best.name, math.floor(bestD / STUDS_PER_M + 0.5)))
			show = true
		end
	end
	if chip.root.Visible ~= show then
		chip.root.Visible = show
	end
end

function CopsHud.state(): any
	return { mounted = chip ~= nil, visible = chip ~= nil and chip.root.Visible, word = chip and chip.word.Text, value = chip and chip.value.Text }
end

function CopsHud:Start()
	local ok, mod = pcall(require, script.Parent:WaitForChild("UIController"))
	if not ok then
		warn("[CopsHud] UIController missing:", mod)
		return
	end
	UI = mod
	while true do
		local okT, err = pcall(tick)
		if not okT then
			warn("[CopsHud]", err)
		end
		task.wait(0.25)
	end
end

return CopsHud
