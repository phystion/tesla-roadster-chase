-- hud agent: measures the left HUD (both side columns, cell by cell, button and word) against everything it
-- must not cover, in the shared GUI space (AbsolutePosition; y 0 = under Roblox's topbar). Paste into
-- eval_client_runtime on the races.rbxl test client (defines _G.hudRects; later calls: return _G.hudRects()).
-- Returns one text block: rects then overlaps (or the error).
_G.hudRects = function() return select(2, pcall(function()
	local P = game:GetService("Players").LocalPlayer
	local PG = P:WaitForChild("PlayerGui")
	local GS = game:GetService("GuiService")
	local UI = require(P.PlayerScripts.UI.UIController)
	local hud = UI.hud
	local out = {}
	local function vis(g)
		local n = g
		while n and n:IsA("GuiObject") do
			if not n.Visible then
				return false
			end
			n = n.Parent
		end
		return true
	end
	local function R(g)
		if not g or not g.Parent or not vis(g) or g.AbsoluteSize.X < 1 then
			return nil
		end
		local p, s = g.AbsolutePosition, g.AbsoluteSize
		return { p.X, p.Y, p.X + s.X, p.Y + s.Y }
	end
	local function fmt(r)
		return string.format("[%d,%d %dx%d]", r[1], r[2], r[3] - r[1], r[4] - r[2])
	end
	local mine, other = {}, {}
	local function add(t, name, g)
		local r = typeof(g) == "table" and g or R(g)
		if r then
			table.insert(t, { name, r })
		end
	end
	local side = hud.side
	for _, col in { "Col1", "Col2" } do
		local c = side:FindFirstChild(col)
		for _, h in (c and c:GetChildren() or {}) do
			if h:IsA("Frame") then
				local b = h:FindFirstChildWhichIsA("TextButton")
				add(mine, h.Name .. ".btn", b)
				-- the word as drawn (TextBounds centred in its box)
				local w = h:FindFirstChild("Word")
				if w and vis(w) then
					local p, s, tb = w.AbsolutePosition, w.AbsoluteSize, w.TextBounds -- (TextBounds: screen px, UIScale included)
					local x0 = p.X + (s.X - tb.X) / 2
					add(mine, h.Name .. ".word", { x0, p.Y, x0 + tb.X, p.Y + s.Y })
				end
			end
		end
	end
	local t = hud.touch
	local g = hud.gauges or {}
	add(other, "cashBar", hud.cashBar)
	add(other, "steerPad", t and t.pad)
	add(other, "gas", t and t.gasBtn)
	add(other, "brake", t and t.brakeBtn)
	add(other, "boost", g.boost and g.boost.root)
	add(other, "fly", g.fly and g.fly.root)
	add(other, "minimap", hud.minimap and hud.minimap.root)
	add(other, "chasePanel", hud.panel)
	add(other, "leftCol", hud.leftCol)
	add(other, "callCar", hud.call and hud.call.root)
	add(other, "enter", hud.enterButton)
	add(other, "topRight", hud.topRight)
	add(other, "speed", hud.speedPill or hud.dial)
	-- the flight joystick's reach (planFlight): a box round its circle at the ball
	if t and hud.planFlight then
		local fp = hud:planFlight()
		if fp then
			local c, r = fp.ball, fp.Dpx / 2
			add(other, "flyJoyReach", { c.X - r, c.Y - r, c.X + r, c.Y + r })
		end
	end
	-- Roblox's own touch controls (on foot)
	local tg = PG:FindFirstChild("TouchGui")
	if tg then
		for _, d in tg:GetDescendants() do
			if d:IsA("GuiObject") and (d.Name == "JumpButton" or d.Name == "ThumbstickFrame" or d.Name == "DynamicThumbstickFrame") then
				add(other, "rbx." .. d.Name, d)
			end
		end
	end
	local inset = GS:GetGuiInset()
	local W = UI.gui and UI.gui.AbsoluteSize.X or workspace.CurrentCamera.ViewportSize.X
	add(other, "topbar", { 0, -inset.Y, W, 0 })
	local listOn = game:GetService("StarterGui"):GetCoreGuiEnabled(Enum.CoreGuiType.PlayerList)
	if listOn then
		local H = workspace.CurrentCamera.ViewportSize.Y
		add(other, "leaderboard~", { W - 260, 62 - inset.Y, W, H / 2 - inset.Y })
	end
	table.insert(out, string.format("vp %s inset %d phone %s tablet %s input %s mode %s tut %s scale %.3f side %s", tostring(workspace.CurrentCamera.ViewportSize), inset.Y, tostring(UI.phone), tostring(UI.tablet), tostring(UI.input), tostring(P:GetAttribute("ClientMode")), tostring(P:GetAttribute("TutorialActive")), UI.scale or 1, fmt(R(side) or { 0, 0, 0, 0 })))
	for _, e in mine do
		table.insert(out, "L " .. e[1] .. " " .. fmt(e[2]))
	end
	for _, e in other do
		table.insert(out, "O " .. e[1] .. " " .. fmt(e[2]))
	end
	local function hit(a, b)
		return a[1] < b[3] and b[1] < a[3] and a[2] < b[4] and b[2] < a[4]
	end
	local n = 0
	for _, a in mine do
		for _, b in other do
			if hit(a[2], b[2]) then
				n += 1
				table.insert(out, "OVERLAP " .. a[1] .. " x " .. b[1])
			end
		end
		-- words / buttons of the side against each other (different cells)
		for _, b in mine do
			if a ~= b and a[1]:match("^[^%.]+") ~= b[1]:match("^[^%.]+") and hit(a[2], b[2]) and a[1] < b[1] then
				n += 1
				table.insert(out, "OVERLAP " .. a[1] .. " x " .. b[1])
			end
		end
	end
	table.insert(out, "overlaps " .. n)
	return table.concat(out, "\n")
end)) end
return _G.hudRects()
