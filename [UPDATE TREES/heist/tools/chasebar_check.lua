-- chasebar_check (heist, MISSION): builds the REAL UI/MissionChaseBar from disk in this Studio's edit view, under CoreGui
-- only (nothing in the place, nothing in its undo list), for a few screens, against the HUD's top row worked out with
-- Hud.lua's own numbers (the button sizes, gaps, margins, the minimap, phoneTop, UIController's scale), and reads back:
-- centred, clear of every top-row piece by Bar's GAP, the reward circle and quit X inside it, the track wide enough,
-- the caught bar's spot (8 px under), and on phones the POLICE button moved under the minimap.
-- Run (heist Studio, edit mode):
--   local HS = game:GetService("HttpService")
--   return HS:JSONEncode(loadstring(HS:GetAsync("http://127.0.0.1:58761/%5BUPDATE%20TREES/heist/tools/chasebar_check.lua", true))()())
-- The HUD's rects are a model of Hud.lua (read 2026-11-06), not the live HUD: what isn't modelled is said in `notes`.
local HS = game:GetService("HttpService")
local CoreGui = game:GetService("CoreGui")
local TextService = game:GetService("TextService")
local BASE = "http://127.0.0.1:58761/%5BUPDATE%20TREES/heist/src/"

local function source(path)
	return (string.gsub(HS:GetAsync(BASE .. path .. ".luau", true), "\r", ""))
end

-- Hud.lua's numbers for one screen: { rects }, the POLICE button's moved rect (phones), the bar's expected top row
local function hudModel(X: number, Y: number, kind: string, moved: boolean)
	local phone = math.min(X, Y) < 520
	local touch = kind ~= "pc"
	local tablet = touch and not phone
	local design = if phone then Vector2.new(844, 390) else Vector2.new(1280, 720)
	local s = math.clamp(math.min(X / design.X, Y / design.Y), 0.5, 3.2)
	local minT = if touch then math.ceil(44 / s) else 0
	local T = if tablet then 1.5 else 1
	local bh = math.floor(math.max(if phone then 38 else 40, minT) * T)
	local wordSize = math.floor((if phone then 11 else 12) * T)
	local UIKit = require(game:GetService("StarterPlayer").StarterPlayerScripts.UI.UIKit) :: any
	local wordW = TextService:GetTextSize("POLICE", wordSize, UIKit.F.display, Vector2.new(1000, 100)).X
	local heatW = math.floor(bh * 0.85) + math.ceil(wordW) + math.floor(bh * 0.4)
	local gap = if phone then 8 else 10
	local mR = if phone then 4 else 20
	local S = if phone then 124 else 190
	local insetY = if kind == "pc" then 58 elseif phone then 36 else 58 -- (Roblox's top bar: the HUD root starts under it)
	-- the row's right edge from the screen's right (HUD units): left of the minimap, clear of Roblox's leaderboard on PC / tablets
	local rx = mR + S + 10
	if not phone then
		rx = math.max(rx, 260 / s)
	end
	local rowTop = if phone or tablet then 6 else math.floor(20 * s) -- screen px (phoneTop: up into the top-bar band)
	local n = if moved then 3 else 4 -- RADIO, EXIT, CAMERA (+ POLICE); EXIT shows while driving
	local rowW = (if moved then 0 else heatW + gap) + bh * 3 + gap * 2
	local rects = {}
	local function add(name, x, y, w, h)
		table.insert(rects, { name = name, x = x, y = y, w = w, h = h })
	end
	add("row", X - (rx + rowW) * s, rowTop, rowW * s, bh * s)
	if not tablet then -- (tablets: the minimap stands over the steering pad, Hud.placeTabletMap)
		add("minimap", X - (mR + S) * s, rowTop, S * s, S * s)
	end
	-- the left column's chase panel (in a chase): top-left, under the top bar
	local top = if phone then 20 elseif touch then 24 else 14
	local m = if phone then 12 else 20
	add("chasePanel", m * s, insetY + top * s, (if phone then 170 else 220) * s, (if phone then 92 else 118) * s)
	add("robloxTopbar", 0, 0, if kind == "pc" then 150 else 120, insetY)
	local police = nil
	if moved then
		police = { name = "policeMoved", x = X - (mR * s) - heatW * s, y = rowTop + S * s + 8 * s, w = heatW * s, h = bh * s }
		table.insert(rects, police)
	end
	return rects, police, { s = s, n = n, rowW = rowW, heatW = heatW, bh = bh }
end

local function overlap(a, b, m: number): boolean
	return a.x < b.x + b.w + m and b.x < a.x + a.w + m and a.y < b.y + b.h + m and b.y < a.y + a.h + m
end

return function(screens)
	screens = screens or {
		{ 1920, 1080, "pc" }, { 1280, 720, "pc" }, { 844, 390, "phone" }, { 667, 375, "phone" }, { 1180, 820, "tablet" },
	}
	local uiFolder = game:GetService("StarterPlayer").StarterPlayerScripts:FindFirstChild("UI")
	local attrs = {}
	local fakePlayer = {
		WaitForChild = function()
			return CoreGui
		end,
		FindFirstChildOfClass = function()
			return nil
		end,
		SetAttribute = function(_, k, v)
			attrs[k] = v
		end,
		GetAttribute = function(_, k)
			return attrs[k]
		end,
		Character = nil,
	}
	local fakePlayers = { LocalPlayer = fakePlayer }
	local out = { notes = "HUD rects modelled from Hud.lua (row, minimap, chase panel, Roblox's top-bar buttons); the device's own notch insets and Roblox's leaderboard width are not modelled" }
	for _, sz in screens do
		local X, Y, kind = sz[1], sz[2], sz[3]
		for _, moved in (if kind == "phone" then { false, true } else { false }) do
			local chunk = assert(loadstring(source("StarterPlayer/StarterPlayerScripts/UI/MissionChaseBar"), "MissionChaseBar"))
			local env = setmetatable({
				game = setmetatable({}, { __index = function(_, k)
					if k == "GetService" then
						return function(_, n)
							if n == "Players" then
								return fakePlayers
							end
							return game:GetService(n)
						end
					end
					return (game :: any)[k]
				end }),
				script = { Parent = uiFolder },
			}, { __index = getfenv(0) })
			setfenv(chunk, env)
			local rects, police, hm = hudModel(X, Y, kind, moved)
			local row = { screen = X .. "x" .. Y .. " " .. kind .. (if moved then " (POLICE moved)" elseif kind == "phone" then " (POLICE in the row)" else "") }
			local ok, err = pcall(function()
				local Bar = chunk()
				Bar.debugScreen = Vector2.new(X, Y)
				Bar.debugObstacles = rects
				Bar.debugValues = { kind = "escape", count = 72, need = 120 }
				Bar.show("highsociety")
				local g = CoreGui:FindFirstChild("MissionChaseBar") :: ScreenGui
				local box = Instance.new("Frame")
				box.Name = "Box"
				box.BackgroundTransparency = 1
				box.Size = UDim2.fromOffset(X, Y)
				box.Parent = g
				local rootF = g:FindFirstChild("Chase") :: Frame
				rootF.Parent = box
				Bar.step(1 / 60)
				task.wait(0.15)
				Bar.step(1 / 60)
				local L = Bar.layout()
				local o = box.AbsolutePosition
				local function rel(r)
					return { x = r.x - o.X, y = r.y - o.Y, w = r.w, h = r.h }
				end
				local root, track, circle, quit, info = rel(L.root), rel(L.track), rel(L.circle), rel(L.quit), rel(L.info)
				row.bar = { x = math.floor(root.x), y = math.floor(root.y), w = math.floor(root.w), h = math.floor(root.h) }
				row.trackW = math.floor(track.w)
				row.centredPx = math.floor((root.x + root.w / 2 - X / 2) * 10) / 10
				row.inside = root.x >= 0 and root.x + root.w <= X and root.y >= 0
				row.circleInside = circle.x >= root.x - 0.5 and circle.x + circle.w <= root.x + root.w + 0.5
				row.quitInside = quit.x >= root.x - 0.5
				row.infoText = (g:FindFirstChild("Info", true) :: TextLabel).Text
				local clear, hit = true, {}
				for _, r in rects do
					if overlap(root, r, 12 - 0.5) then
						clear = false
						table.insert(hit, r.name)
					end
				end
				row.clearOfHud = clear
				row.touches = if #hit > 0 then table.concat(hit, ",") else nil
				row.droppedUnderRow = root.y > 20
				row.compact = L.compact
				row.caughtTop = math.floor(root.y + root.h + 8)
				if police then
					local mm = nil
					for _, r in rects do
						if r.name == "minimap" then
							mm = r
						end
					end
					row.policeMoved = { x = math.floor(police.x), y = math.floor(police.y), w = math.floor(police.w), h = math.floor(police.h) }
					row.policeClearOfMinimap = mm == nil or not overlap(police, mm, 0)
					row.policeRightAligned = mm == nil or math.abs((police.x + police.w) - (mm.x + mm.w)) < 1
					row.policeOnScreen = police.y + police.h <= Y
				end
				row.hudScale = math.floor(hm.s * 100) / 100
				Bar.hide()
			end)
			row.ok = ok
			row.err = if ok then nil else tostring(err)
			local g = CoreGui:FindFirstChild("MissionChaseBar")
			if g then
				g:Destroy()
			end
			table.insert(out, row)
		end
	end
	return out
end
