-- ui2 agent (races local copy, 2026-11-06): dumps what tools\ui_preview.lua drew (its CoreGui ScreenGuis) as JSON for
-- tools\ui_render.py, which draws an approximate picture offline (Studio's fonts, gradients, strokes, corners, the menu's
-- 9-slice button art). For when the races window can't show the EDIT view (someone's play test is running): layout and
-- colour review only. Real pictures: tools\ui2_capture.lua.
-- Reads only; writes nothing in the place. The JSON goes to a capture server (tools\shots_server.py, POST /save).
--   local HS = game:GetService("HttpService")
--   local dump = loadstring(HS:GetAsync("http://127.0.0.1:58761/%5BUPDATE%20TREES/races/tools/ui_dump.lua", true))()
--   return dump({ port = 58795, name = "pc_menu.json" })
-- With ui_preview's hidden = true (its ScreenGuis stay disabled, so nothing shows in the viewport) pass assumeEnabled = true.
local HS = game:GetService("HttpService")
local CoreGui = game:GetService("CoreGui")
local GUIS = { "RoadsterRaceEdge", "RoadsterRace", "RacePreview_Panels" }

local function c3(c: Color3)
	return { math.floor(c.R * 255 + 0.5), math.floor(c.G * 255 + 0.5), math.floor(c.B * 255 + 0.5) }
end

local function udim(u: UDim, size: number, s: number): number
	return u.Scale * size + u.Offset * s
end

local function node(o: any, idx: number, parentScale: number): any
	local s = parentScale
	local u = o:FindFirstChildOfClass("UIScale")
	if u then
		s *= u.Scale
	end
	local t: any = {
		c = o.ClassName, n = o.Name, i = idx, v = o.Visible, z = o.ZIndex,
		x = o.AbsolutePosition.X, y = o.AbsolutePosition.Y, w = o.AbsoluteSize.X, h = o.AbsoluteSize.Y,
		r = o.AbsoluteRotation, bg = c3(o.BackgroundColor3), bt = o.BackgroundTransparency, clip = o.ClipsDescendants, s = s,
	}
	for _, k in o:GetChildren() do
		if k:IsA("UICorner") then
			t.corner = udim(k.CornerRadius, math.min(t.w, t.h), s)
		elseif k:IsA("UIStroke") then
			if k.Enabled then
				local st: any = { col = c3(k.Color), th = k.Thickness * s, tr = k.Transparency, mode = k.ApplyStrokeMode.Name }
				pcall(function()
					st.pos = k.BorderStrokePosition.Name
				end)
				t.stroke = st
			end
		elseif k:IsA("UIGradient") then
			if k.Enabled then
				local cs, ts = {}, {}
				for _, kp in k.Color.Keypoints do
					table.insert(cs, { kp.Time, c3(kp.Value) })
				end
				for _, kp in k.Transparency.Keypoints do
					table.insert(ts, { kp.Time, kp.Value })
				end
				t.grad = { cs = cs, ts = ts, rot = k.Rotation, off = { k.Offset.X, k.Offset.Y } }
			end
		elseif k:IsA("UITextSizeConstraint") then
			t.maxTS, t.minTS = k.MaxTextSize, k.MinTextSize
		elseif k:IsA("UIPadding") then
			t.pad = { udim(k.PaddingLeft, t.w, s), udim(k.PaddingRight, t.w, s), udim(k.PaddingTop, t.h, s), udim(k.PaddingBottom, t.h, s) }
		end
	end
	if o:IsA("TextLabel") or o:IsA("TextButton") or o:IsA("TextBox") then
		local ff = o.FontFace
		t.text = {
			s = o.ContentText, col = c3(o.TextColor3), tr = o.TextTransparency, ts = o.TextSize, fam = ff.Family, wt = ff.Weight.Name,
			st = ff.Style.Name, xa = o.TextXAlignment.Name, ya = o.TextYAlignment.Name, scaled = o.TextScaled, wrap = o.TextWrapped,
			trunc = o.TextTruncate.Name, tb = { o.TextBounds.X, o.TextBounds.Y }, scol = c3(o.TextStrokeColor3),
			str = o.TextStrokeTransparency, lh = o.LineHeight,
		}
	end
	if o:IsA("ImageLabel") or o:IsA("ImageButton") then
		t.img = {
			id = o.Image, col = c3(o.ImageColor3), tr = o.ImageTransparency, st = o.ScaleType.Name,
			sc = { o.SliceCenter.Min.X, o.SliceCenter.Min.Y, o.SliceCenter.Max.X, o.SliceCenter.Max.Y }, ss = o.SliceScale,
			ro = { o.ImageRectOffset.X, o.ImageRectOffset.Y }, rs = { o.ImageRectSize.X, o.ImageRectSize.Y },
		}
	end
	if o:IsA("CanvasGroup") then
		t.gt, t.gc = o.GroupTransparency, c3(o.GroupColor3)
	end
	if o:IsA("ScrollingFrame") then
		t.scroll = { o.CanvasPosition.X, o.CanvasPosition.Y, o.ScrollBarThickness * s, c3(o.ScrollBarImageColor3), o.ScrollBarImageTransparency }
		t.clip = true
	end
	local kids = {}
	for j, k in o:GetChildren() do
		if k:IsA("GuiObject") then
			table.insert(kids, node(k, j, s))
		end
	end
	if #kids > 0 then
		t.kids = kids
	end
	return t
end

return function(cfg: any)
	cfg = cfg or {}
	local out = { view = { workspace.CurrentCamera.ViewportSize.X, workspace.CurrentCamera.ViewportSize.Y }, guis = {} }
	local count = 0
	for _, name in cfg.guis or GUIS do
		for _, g in CoreGui:GetChildren() do
			if g.Name == name and g:IsA("ScreenGui") then
				local kids = {}
				for j, k in g:GetChildren() do
					if k:IsA("GuiObject") then
						table.insert(kids, node(k, j, 1))
					end
				end
				table.insert(out.guis, {
					n = g.Name, d = g.DisplayOrder, e = cfg.assumeEnabled == true or g.Enabled, x = g.AbsolutePosition.X, y = g.AbsolutePosition.Y,
					w = g.AbsoluteSize.X, h = g.AbsoluteSize.Y, zb = g.ZIndexBehavior.Name, kids = kids,
				})
				count += 1
			end
		end
	end
	local text = HS:JSONEncode(out)
	if cfg.port then
		HS:PostAsync("http://127.0.0.1:" .. tostring(cfg.port) .. "/save", HS:JSONEncode({ name = cfg.name or "dump.json", text = text }),
			Enum.HttpContentType.ApplicationJson)
	end
	return string.format("%d guis, %d bytes", count, #text)
end
