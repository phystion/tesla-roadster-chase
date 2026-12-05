-- Garage / shop fit probe (menu agent, 2026-10-23). PASTE the whole file into eval_client_runtime in
-- a play client (loadstring and HttpService are not available on the client) -> _G.GarageProbe
-- _G.GarageProbe.run(g) walks every tab of an open Garage object g and reports, per tab, every
-- selectable button that is NOT fully visible: clipped by a scrolling frame and unreachable by
-- scrolling, clipped by a non-scrolling ancestor, or outside the safe area / the physical screen.
local GuiService = game:GetService("GuiService")
local P = {}

local function rect(g)
	local a, s = g.AbsolutePosition, g.AbsoluteSize
	return { a.X, a.Y, a.X + s.X, a.Y + s.Y }
end

local function inside(r, box, m)
	m = m or 0
	return r[1] >= box[1] + m - 0.5 and r[2] >= box[2] + m - 0.5 and r[3] <= box[3] - m + 0.5 and r[4] <= box[4] - m + 0.5
end

local function fmt(r)
	return string.format("%d,%d..%d,%d", r[1], r[2], r[3], r[4])
end

-- a button's problems: walk the ancestors up to the panel
function P.check(btn, panel, safe, full)
	local r = rect(btn)
	local issues = {}
	local a = btn.Parent
	while a and a ~= panel.Parent do
		if a:IsA("ScrollingFrame") then
			-- reachable by scrolling? position in canvas space must fit the canvas
			local fr = rect(a)
			local cp = a.CanvasPosition
			local cs = a.AbsoluteCanvasSize
			local cx0 = r[1] - fr[1] + cp.X
			local cy0 = r[2] - fr[2] + cp.Y
			local w, h = r[3] - r[1], r[4] - r[2]
			local winW, winH = a.AbsoluteWindowSize.X, a.AbsoluteWindowSize.Y
			if a.ScrollingDirection ~= Enum.ScrollingDirection.X then
				if cy0 + h > math.max(cs.Y, winH) + 0.5 or h > winH + 0.5 then
					table.insert(issues, "scrollY " .. a.Name .. string.format(" bottom %d > canvas %d (win %d)", cy0 + h, math.max(cs.Y, winH), winH))
				end
			elseif r[2] < fr[2] - 0.5 or r[4] > fr[2] + winH + 0.5 then
				table.insert(issues, "clipY " .. a.Name .. string.format(" card %d..%d window %d..%d", r[2], r[4], fr[2], fr[2] + winH))
			end
			if a.ScrollingDirection ~= Enum.ScrollingDirection.Y then
				if cx0 + w > math.max(cs.X, winW) + 0.5 then
					table.insert(issues, "scrollX " .. a.Name)
				end
			elseif r[1] < fr[1] - 0.5 or r[3] > fr[1] + winW + 0.5 then
				table.insert(issues, "clipX " .. a.Name)
			end
			-- the scrolling frame's own window must be on screen
			local win = { fr[1], fr[2], fr[1] + winW, fr[2] + winH }
			if not inside(win, safe) then
				table.insert(issues, "window " .. a.Name .. " " .. fmt(win) .. " outside safe " .. fmt(safe))
			end
			r = nil -- position inside a scroller is judged by the scroller
			break
		elseif a:IsA("GuiObject") and a.ClipsDescendants then
			local fr = rect(a)
			if not inside(r, fr) then
				table.insert(issues, "clip " .. a.Name .. " " .. fmt(r) .. " in " .. fmt(fr))
			end
		end
		a = a.Parent
	end
	if r then
		if not inside(r, safe) then
			table.insert(issues, "safe " .. fmt(r) .. " vs " .. fmt(safe))
		end
		if not inside(r, full) then
			table.insert(issues, "screen " .. fmt(r))
		end
	end
	return issues
end

function P.report(g, safe, full)
	local out = {}
	for _, d in g.panel:GetDescendants() do
		if d:IsA("GuiButton") and d.Visible and d.Selectable and d.AbsoluteSize.X > 4 then
			-- only buttons whose ancestors are all visible
			local vis = true
			local a = d.Parent
			while a and a ~= g.panel.Parent do
				if a:IsA("GuiObject") and not a.Visible then
					vis = false
					break
				end
				a = a.Parent
			end
			if vis then
				local iss = P.check(d, g.panel, safe, full)
				if #iss > 0 then
					table.insert(out, d.Name .. ": " .. table.concat(iss, "; "))
				end
			end
		end
	end
	return out
end

-- safe = the panel's ScreenGui area (CoreUISafeInsets), full = the physical screen (in the same
-- absolute space: AbsolutePosition carries no inset, so the screen starts at -inset)
function P.areas(g, ui)
	local sg = g.panel:FindFirstAncestorOfClass("ScreenGui")
	local root = sg and sg:FindFirstChildWhichIsA("Frame")
	local safe = rect(root or g.panel)
	local bg = ui.backGui
	local full = rect(bg)
	return safe, full
end

function P.run(g, ui, tabs)
	local res = {}
	local safe, full = P.areas(g, ui)
	table.insert(res, "safe " .. fmt(safe) .. " full " .. fmt(full))
	for _, id in tabs do
		g:selectTab(id, true)
		task.wait(0.35)
		local iss = P.report(g, safe, full)
		local items = g.items
		local ir = rect(items)
		table.insert(res, string.format("%s: items %s (%s) %s", id, fmt(ir), items.Visible and "vis" or "hidden",
			#iss == 0 and "OK" or ("\n    " .. table.concat(iss, "\n    "))))
	end
	return table.concat(res, "\n")
end

_G.GarageProbe = P
return "probe ready"
