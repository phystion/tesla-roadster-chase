--!strict
-- FreeRewardPanel: the FREE REWARD popup behind the CASH sheet's FREE REWARD button (user:
-- "in that option add a Free Reward button, if clicked another popup should say [group icon] Join
-- Group, and under that [Like icon] Like The Game , and then a cash reward under that, and a Claim
-- buttoin, if player presses it api call for join group comes up and then if they press claim
-- after already joining group it gives them error saying Like the game to claim reward, and then
-- next click no matter what gives it").
-- Rows: the group's real emblem (GroupService:GetGroupInfoAsync, cached) + JOIN GROUP; the like
-- icon (ProgressConfig.Icons.like, frame-drawn until uploaded) + LIKE THE GAME; + [cash] 2,500;
-- CLAIM. Every CLAIM asks the server (Net function ClaimFreeReward, ShopService decides):
--   "join"    -> Roblox's join-group prompt (GroupService:PromptJoinAsync)
--   "like"    -> the red line "LIKE THE GAME TO CLAIM REWARD" and the like row shakes
--   "granted" -> the panel closes and PurchaseScreen celebrates the cash
--   "claimed" -> closes; "wait" / no answer -> "TRY AGAIN"
local GroupService = game:GetService("GroupService")
local Players = game:GetService("Players")

local UIKit = require(script.Parent:WaitForChild("UIKit"))
local ShopIcons = require(script.Parent:WaitForChild("ShopIcons"))
local PanelHost = require(script.Parent:WaitForChild("PanelHost"))
local ProgressConfig = require(UIKit.Shared:WaitForChild("ProgressConfig"))
local Net = require(UIKit.Shared:WaitForChild("Net"))

local C, F = UIKit.C, UIKit.F
local frame, label, corner, stroke, list = UIKit.frame, UIKit.label, UIKit.corner, UIKit.stroke, UIKit.list
local X = UIKit.X

local CASH_GREEN = Color3.fromRGB(116, 232, 128)
local GOLD = Color3.fromRGB(255, 196, 64)

local FreeRewardPanel = {}
FreeRewardPanel.__index = FreeRewardPanel

-- the group's emblem, fetched once per session
local emblem: string? = nil
local emblemTried = false
local function groupEmblem(): string?
	if emblemTried then
		return emblem
	end
	emblemTried = true
	local def = ProgressConfig.FreeReward
	local ok, info = pcall(function()
		return GroupService:GetGroupInfoAsync(def.group)
	end)
	if ok and type(info) == "table" and type(info.EmblemUrl) == "string" and info.EmblemUrl ~= "" then
		emblem = info.EmblemUrl
	end
	return emblem
end

-- Test log (Studio): the last answers and the join prompt's result.
FreeRewardPanel.log = {}
local function note(s: string)
	table.insert(FreeRewardPanel.log, s)
	if #FreeRewardPanel.log > 20 then
		table.remove(FreeRewardPanel.log, 1)
	end
end

-- One compact frame, never a scroll (user: "make free reward not as spread apart so player doesnt
-- have to scroll for it just one frame"): every size comes from here, the shell is exactly as tall
-- as its content, and on a short screen everything shrinks together (k) instead of scrolling.
local function metrics(ui: any, k: number): any
	local P = ui.phone
	local t = function(n: number): number
		return math.max(math.floor(n*k + 0.5), math.floor((ui.minT or 0)*k*0.8))
	end
	return {
		rowH = t(if P then 38 else 48), gap = math.floor((if P then 5 else 8)*k), rewardH = math.floor((if P then 30 else 40)*k),
		statusH = math.floor((if P then 15 else 19)*k), btnH = t(if P then 38 else 46), textS = math.floor((if P then 14 else 17)*k),
		moneyS = math.floor((if P then 20 else 26)*k), statusS = math.floor((if P then 12 else 14)*k),
	}
end
local function contentH(m: any): number
	return m.rowH*2 + m.gap*2 + m.rewardH + m.statusH + m.gap + m.btnH + 2
end

function FreeRewardPanel.new(ui: any): any
	local self = setmetatable({}, FreeRewardPanel) :: any
	self.ui = ui
	local P = ui.phone
	local pd = if P then 10 else 18
	local hh = ui:_t(if P then 36 else 42)
	local chrome = pd + hh + (if P then 8 else 14) + pd -- shell padding + title row (PanelHost.shell)
	local avail = (ui.root and ui.root.Size.Y.Offset or 400) - (if P then 16 else 60)
	local k = 1
	local m = metrics(ui, k)
	if avail > 100 and chrome + contentH(m) > avail then
		k = math.max(0.7, (avail - chrome)/contentH(m))
		m = metrics(ui, k)
	end
	self.m = m
	self.shell = PanelHost.shell(ui, { name = "Free", icon = "daily", title = "FREE REWARD", w = if P then 340 else 420, h = chrome + contentH(m) })
	local body = self.shell.body
	body.ScrollingEnabled = false
	body.ScrollBarThickness = 0
	body.ClipsDescendants = false
	self:render()
	return self
end

function FreeRewardPanel:destroy()
	self.dead = true
	self.shell.panel:Destroy()
end

local function stage(profile: any): string
	local fr = type(profile) == "table" and profile.freeReward
	return if type(fr) == "table" and type(fr.stage) == "string" then fr.stage else "new"
end

function FreeRewardPanel:render()
	local ui, P = self.ui, self.ui.phone
	local body = self.shell.body
	local W = self.shell.W + 8 -- the body's full width (no scrollbar here)
	local m = self.m
	local rowH = m.rowH
	local gap = m.gap
	local iconS = math.floor(rowH * 0.8)
	local textS = m.textS
	local y = 0
	local function row(name: string): any
		local r = frame(body, {
			Name = name, BackgroundTransparency = 0.35, BackgroundColor3 = C.raised,
			Size = UDim2.fromOffset(W, rowH), Position = UDim2.fromOffset(0, y),
		})
		corner(r, 10)
		stroke(r, C.hair, 1, 0.3)
		y += rowH + gap
		return r
	end
	local function check(r: any)
		local ic = ShopIcons.draw("check", r, math.floor(rowH * 0.42), CASH_GREEN)
		ic.AnchorPoint = Vector2.new(1, 0.5)
		ic.Position = UDim2.new(1, -12, 0.5, 0)
	end
	local st = stage(ui.profile)

	-- [group emblem] JOIN GROUP
	local g = row("JoinGroup")
	local gIcon = frame(g, { Size = UDim2.fromOffset(iconS, iconS), AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 10, 0.5, 0), BackgroundTransparency = 0.2, BackgroundColor3 = C.charcoal })
	corner(gIcon, 8)
	local img = UIKit.new("ImageLabel", { Name = "Emblem", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ScaleType = Enum.ScaleType.Fit, Image = emblem or "" }, gIcon)
	corner(img, 8)
	if not emblem then
		task.spawn(function()
			local e = groupEmblem()
			if e and img.Parent then
				img.Image = e
			end
		end)
	end
	label(g, "JOIN GROUP", textS, F.display, C.white, { Position = UDim2.fromOffset(iconS + 24, 0), Size = UDim2.new(1, -(iconS + 70), 1, 0) })
	if st ~= "new" then
		check(g) -- the server has seen the membership
	end

	-- [like] LIKE THE GAME
	local l = row("LikeGame")
	local lIcon = ShopIcons.draw("like", l, iconS, C.white)
	lIcon.AnchorPoint = Vector2.new(0, 0.5)
	lIcon.Position = UDim2.new(0, 10, 0.5, 0)
	label(l, "LIKE THE GAME", textS, F.display, C.white, { Position = UDim2.fromOffset(iconS + 24, 0), Size = UDim2.new(1, -(iconS + 70), 1, 0) })
	self.likeRow = l

	-- + [cash] 2,500
	local reward = frame(body, { Name = "Reward", Size = UDim2.fromOffset(W, m.rewardH), Position = UDim2.fromOffset(0, y) })
	ShopIcons.money(reward, ProgressConfig.FreeReward.cash, m.moneyS, CASH_GREEN, "+", nil, {
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
	})
	y += m.rewardH

	-- the server's answer line ("LIKE THE GAME TO CLAIM REWARD")
	self.status = label(body, "", m.statusS, F.display, C.red, {
		Name = "Status", TextXAlignment = UIKit.CENTER, Size = UDim2.fromOffset(W, m.statusH), Position = UDim2.fromOffset(0, y),
	})
	y += m.statusH + gap

	-- CLAIM
	local bh = m.btnH
	local btn = self.shell.button(body, {
		name = "Claim", style = "primary", accent = false, text = "CLAIM", textSize = math.floor((if P then 17 else 20)*(m.btnH/(if P then 38 else 46))),
		size = UDim2.fromOffset(math.min(W, if P then 220 else 260), bh), anchor = Vector2.new(0.5, 0), pos = UDim2.new(0.5, 0, 0, y),
		onActivate = function()
			self:claim()
		end,
	})
	UIKit.style(btn)
	self.claimBtn = btn
	y += bh + 4
	body.CanvasSize = UDim2.fromOffset(0, y)
	ui.defaultButton = btn
end

function FreeRewardPanel:say(text: string, color: Color3?)
	if self.status then
		self.status.Text = text
		self.status.TextColor3 = color or C.red
	end
end

function FreeRewardPanel:claim()
	if self.busy then
		return
	end
	self.busy = true
	self:say("")
	task.spawn(function()
		local ok, res = pcall(Net.invoke, "ClaimFreeReward")
		local state = ok and type(res) == "table" and res.state or nil
		note("claim -> " .. tostring(state))
		if self.dead then
			return
		end
		if state == "join" then
			local def = ProgressConfig.FreeReward
			local okJ, result = pcall(function()
				return (GroupService :: any):PromptJoinAsync(def.group)
			end)
			note("PromptJoinAsync -> " .. tostring(okJ) .. " " .. tostring(result))
		elseif state == "like" then
			self:say("LIKE THE GAME TO CLAIM REWARD", C.red)
			UIKit.sound("error")
			local r = self.likeRow
			if r then
				-- a little shake on the like row (no extra words)
				local base = r.Position
				for i = 1, 6 do
					if not r.Parent then
						break
					end
					r.Position = base + UDim2.fromOffset(if i % 2 == 0 then -5 else 5, 0)
					task.wait(0.04)
				end
				if r.Parent then
					r.Position = base
				end
			end
		elseif state == "granted" then
			local cash = tonumber(res.cash) or ProgressConfig.FreeReward.cash
			PanelHost.close()
			pcall(function()
				require(script.Parent:WaitForChild("PurchaseScreen") :: any).show({ kind = "Free", cash = cash })
			end)
			return
		elseif state == "claimed" then
			PanelHost.close()
			return
		else
			self:say("TRY AGAIN", C.muted)
		end
		task.wait(1.1) -- the remote allows one press a second
		self.busy = false
	end)
end

function FreeRewardPanel:setProfile(profile: any)
	-- the group row's check follows the server's stage
	if self.dead or not self.shell then
		return
	end
	local st = stage(profile)
	if st ~= self.lastStage then
		self.lastStage = st
		local g = self.shell.body:FindFirstChild("JoinGroup")
		if g and st ~= "new" and not g:FindFirstChild("Icon_check") then
			local ic = ShopIcons.draw("check", g, math.floor(g.AbsoluteSize.Y / math.max(0.01, self.ui.scale or 1) * 0.42), CASH_GREEN)
			ic.AnchorPoint = Vector2.new(1, 0.5)
			ic.Position = UDim2.new(1, -12, 0.5, 0)
		end
	end
end

return FreeRewardPanel
