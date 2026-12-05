-- Builds the REAL AdminRunBar from disk (this folder's src: its Config too) in this Studio's edit view, under CoreGui only (nothing in the place or
-- its undo list), for a few screen sizes, and reads back the row of labels under the circles (11-06: crate marks say "1 Crate", the paint EXCLUSIVE):
-- each label's text and size, that the text fits its box, that it's over its own circle, the room between neighbours; and the paint's mark (its moving
-- blues: the word's gradient, the ring's and the glow's, that they move from one step to the next, and that the glow stays clear of the bar).
-- Run with execute_luau:
--   local HS = game:GetService("HttpService")
--   return HS:JSONEncode(loadstring(HS:GetAsync("http://127.0.0.1:58761/%5BUPDATE%20TREES/admin-abuse/tools/runbar_check.lua", true))()())
local HS = game:GetService("HttpService")
local CoreGui = game:GetService("CoreGui")
local BASE = "http://127.0.0.1:58761/%5BUPDATE%20TREES/admin-abuse/src/"

local function source(path)
	return (string.gsub(HS:GetAsync(BASE .. path .. ".luau", true), "\r", ""))
end

local function r1(n)
	return math.floor(n * 10 + 0.5) / 10
end

-- opts.screens: { { w, h } ... }; opts.patch: { [plain text in AdminRunBar] = its stand-in } (to try a number without touching the file)
return function(opts)
	opts = opts or {}
	local screens = opts.screens or { { 1280, 720 }, { 1920, 1080 }, { 2560, 1440 }, { 1024, 768 }, { 844, 390 }, { 667, 375 }, { 740, 360 }, { 568, 320 } }
	local cfgChunk = assert(loadstring(source("ReplicatedStorage/Shared/AdminAbuse/Config"), "Config"))
	local Config = cfgChunk()
	local barSource = source("StarterPlayer/StarterPlayerScripts/UI/AdminRunBar")
	for find, put in opts.patch or {} do
		local a, b = string.find(barSource, find, 1, true)
		assert(a, "patch not found: " .. find)
		barSource = string.sub(barSource, 1, a - 1) .. put .. string.sub(barSource, b + 1)
	end
	local uiFolder = game:GetService("StarterPlayer").StarterPlayerScripts:FindFirstChild("UI")
	local attrs = {}
	local fakePlayer = {
		WaitForChild = function()
			return CoreGui
		end,
		SetAttribute = function(_, k, v)
			attrs[k] = v
		end,
		GetAttribute = function(_, k)
			return attrs[k]
		end,
	}
	local fakePlayers = { LocalPlayer = fakePlayer }
	local out = { problems = {}, rows = {} }
	local function problem(s)
		table.insert(out.problems, s)
	end
	for _, sz in screens do
		local chunk = assert(loadstring(barSource, "AdminRunBar"))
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
			require = function(m)
				if typeof(m) == "Instance" and m.Name == "Config" and m.Parent and m.Parent.Name == "AdminAbuse" then
					return Config
				end
				if typeof(m) == "Instance" and m.Name == "UIKit" then
					-- silent: a mark paid in here mustn't play its sound in the user's Studio
					return setmetatable({ sound = function() end }, { __index = require(m) })
				end
				return require(m)
			end,
		}, { __index = getfenv(0) })
		setfenv(chunk, env)
		local name = sz[1] .. "x" .. sz[2]
		local row = { screen = name }
		local ok, err = pcall(function()
			local Bar = chunk()
			Bar.debugScreen = Vector2.new(sz[1], sz[2])
			Bar.show(nil)
			-- nothing paid yet: a mark paid pops (a UIScale tweened back to 1, and tweens don't play in edit), which would change its size here
			Bar.set(30, 0)
			Bar.step(1 / 20)
			task.wait(0.1)
			local g = CoreGui:FindFirstChild("AdminRunBar")
			local track = g and g:FindFirstChild("Track", true)
			local n = #Config.Run.Marks
			local labels = {}
			for i = 1, n do
				local slot = g:FindFirstChild("Reward" .. i, true)
				local cash = slot and slot:FindFirstChild("Cash") :: TextLabel
				local disc = slot and slot:FindFirstChild("Disc")
				if not (cash and disc) then
					problem(name .. ": mark " .. i .. " has no label or circle")
					continue
				end
				local cx = disc.AbsolutePosition.X + disc.AbsoluteSize.X / 2
				local tb = math.min(cash.TextBounds.X, cash.AbsoluteSize.X)
				local mid = cash.AbsolutePosition.X + cash.AbsoluteSize.X / 2
				local l, r = mid - tb / 2, mid + tb / 2
				local it = {
					i = i, text = cash.Text, size = cash.TextSize, fits = cash.TextFits, l = r1(l), r = r1(r), lean = r1(mid - cx),
					over = r1(math.min(cx - l, r - cx)), circle = math.floor(disc.AbsoluteSize.X + 0.5),
				}
				table.insert(labels, it)
				local m = Config.Run.Marks[i]
				local want = if m.paint then Config.Run.PaintLabel elseif m.crate then "1 Crate" else nil
				if want and cash.Text ~= want then
					problem(name .. ": mark " .. i .. " says " .. cash.Text .. ", not " .. want)
				end
				if m.crate and string.find(cash.Text, "K") then
					problem(name .. ": crate mark " .. i .. " still shows cash")
				end
				if cash.Text ~= "" and not cash.TextFits then
					problem(name .. ": mark " .. i .. "'s " .. cash.Text .. " doesn't fit its box")
				end
				if cash.Text ~= "" and it.over < 1.5 then
					problem(name .. ": mark " .. i .. "'s " .. cash.Text .. " isn't over its circle (" .. it.over .. ")")
				end
			end
			-- neighbours: the room between them
			local least = math.huge
			for j = 2, #labels do
				local a, b = labels[j - 1], labels[j]
				if a.text ~= "" and b.text ~= "" then
					local gap = b.l - a.r
					least = math.min(least, gap)
					if gap < 2 then
						problem(name .. ": " .. a.text .. " (" .. a.i .. ") and " .. b.text .. " (" .. b.i .. ") " .. r1(gap) .. " px apart")
					end
				end
			end
			row.leastGap = r1(least)
			row.sizes = {}
			for _, it in labels do
				row.sizes[it.size] = (row.sizes[it.size] or 0) + 1
			end
			row.labels = labels
			-- the paint's mark
			local last = g:FindFirstChild("Reward" .. n, true)
			local disc = last and last:FindFirstChild("Disc")
			local cash = last and last:FindFirstChild("Cash")
			local ringStroke = disc and disc:FindFirstChildOfClass("UIStroke")
			local rg = ringStroke and ringStroke:FindFirstChildOfClass("UIGradient")
			local dg = disc and disc:FindFirstChildOfClass("UIGradient")
			local wg = cash and cash:FindFirstChildOfClass("UIGradient")
			local glows = {}
			for b = 1, 2 do
				local h = last and last:FindFirstChild("Glow" .. b)
				local st = h and h:FindFirstChildOfClass("UIStroke")
				local gg = st and st:FindFirstChildOfClass("UIGradient")
				if not (h and st and gg) then
					problem(name .. ": the paint's glow " .. b .. " missing")
				else
					table.insert(glows, { frame = h, stroke = st, grad = gg })
				end
			end
			if not (rg and dg and wg) then
				problem(name .. ": the paint's mark lacks a gradient (ring " .. tostring(rg ~= nil) .. ", circle " .. tostring(dg ~= nil) .. ", word " .. tostring(wg ~= nil) .. ")")
			end
			local fx = { ring = ringStroke and ringStroke.Thickness, word = cash and cash.TextColor3 == Color3.new(1, 1, 1) }
			if rg and wg then
				local rot0, col0 = rg.Rotation, wg.Color.Keypoints[9].Value
				local gl0 = glows[1] and glows[1].grad.Rotation
				local t0 = glows[1] and glows[1].stroke.Transparency
				for _ = 1, 8 do
					Bar.step(1 / 30)
				end
				fx.ringTurned = r1(rg.Rotation - rot0)
				fx.wordMoved = wg.Color.Keypoints[9].Value ~= col0
				fx.glowWithRing = glows[1] ~= nil and math.abs(glows[1].grad.Rotation - rg.Rotation) < 0.01 and glows[1].grad.Rotation ~= gl0
				fx.glowBreathes = glows[1] ~= nil and glows[1].stroke.Transparency ~= t0
				if fx.ringTurned == 0 or not fx.wordMoved or not fx.glowWithRing or not fx.glowBreathes then
					problem(name .. ": the paint's mark doesn't move (ring " .. fx.ringTurned .. ", word " .. tostring(fx.wordMoved) .. ", glow "
						.. tostring(fx.glowWithRing) .. " / " .. tostring(fx.glowBreathes) .. ")")
				end
			end
			-- the glow: round the circle's middle, out to the bar and no further
			if track and disc and #glows == 2 then
				local barBottom = track.AbsolutePosition.Y + track.AbsoluteSize.Y
				local o = glows[2].frame
				local c = disc.AbsolutePosition + disc.AbsoluteSize / 2
				local oc = o.AbsolutePosition + o.AbsoluteSize / 2
				fx.glowTopOverBar = r1(barBottom - o.AbsolutePosition.Y)
				fx.glowOffCentre = r1((oc - c).Magnitude)
				fx.glowPx = { glows[1].frame.AbsoluteSize.X, o.AbsoluteSize.X, glows[1].stroke.Thickness, glows[2].stroke.Thickness }
				if o.AbsolutePosition.Y < barBottom - 0.5 then
					problem(name .. ": the paint's glow runs " .. fx.glowTopOverBar .. " px over the bar")
				end
				if fx.glowOffCentre > 0.5 then
					problem(name .. ": the paint's glow is " .. fx.glowOffCentre .. " px off the circle's middle")
				end
			end
			row.paint = fx
			-- every state steps without an error: none paid, the paint next, all paid
			for _, p in { 0, n - 1, n } do
				Bar.set(Config.Run.Marks[math.max(1, p)].at + 1, p)
				for _ = 1, 3 do
					Bar.step(1 / 30)
				end
			end
			row.bottom = attrs.AdminRunBottom
			Bar.hide()
		end)
		row.ok = ok
		if not ok then
			row.err = tostring(err)
			problem(name .. ": " .. tostring(err))
		end
		local g = CoreGui:FindFirstChild("AdminRunBar")
		if g then
			g:Destroy()
		end
		table.insert(out.rows, row)
	end
	return out
end
