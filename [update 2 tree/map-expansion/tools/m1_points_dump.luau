-- m1_points_dump.luau (contract M1, "just map points"): runs the REAL staged UI/MinimapPOI (its point()) and today's
-- UI/MapIcons (the bank / home / garage badges, unchanged) on the stand-ins of m1_env.luau and writes every frame they
-- make (place, size, turn, corner, fill, stroke, gradient) as JSON, so m1_points_picture.py draws the points and the
-- badges beside them from the numbers the code itself uses.
-- Run: lune run m1_points_dump.luau <project root> <stage root> <out.json>
local fs = require("@lune/fs")
local process = require("@lune/process")
local serde = require("@lune/serde")
local roblox = require("@lune/roblox") :: any
local Env = require("./m1_env")

local ROOT, STAGE, OUT = process.args[1], process.args[2], process.args[3]
local UDim2, Color3 = roblox.UDim2, roblox.Color3

local E = Env.new({
	root = ROOT,
	ui = {
		UIKit = "src/Client/UI/UIKit.lua",
		MapIcons = "src/Client/UI/MapIcons.lua",
		MapMarkers = "src/Client/UI/MapMarkers.lua",
		MinimapPOI = STAGE .. "/src/Client/UI/MinimapPOI.lua",
		MapData = "src/Client/UI/MapData.lua",
	},
	shared = { BankHeist = "src/Shared/BankHeist.lua", Activities = "src/Shared/Activities.lua" },
})
local MapIcons = E.ui("MapIcons")
local POI = E.ui("MinimapPOI")
local screen = E.screen(6000, 6000)

local function c3(c: any): { number }
	return { c.R, c.G, c.B }
end

local function gradientOf(o: any): any
	local g = o:FindFirstChildOfClass("UIGradient")
	if not g then
		return nil
	end
	local out: any = { rot = g.Rotation }
	local tr = g.Transparency
	if tr then
		out.tr = {}
		for _, k in tr.Keypoints do
			table.insert(out.tr, { k.Time, k.Value })
		end
	end
	local col = g.Color
	if col then
		out.col = {}
		for _, k in col.Keypoints do
			table.insert(out.col, { k.Time, k.Value.R, k.Value.G, k.Value.B })
		end
	end
	return out
end

-- every gui thing under `top`, in paint order, with the turns of the frames it sits in
local function dump(top: any): { any }
	local nodes = {}
	local function walk(o: any, chain: { any })
		local x, y, w, h = Env.rect(o)
		local mine = chain
		if o.Rotation ~= 0 then
			mine = table.clone(chain)
			table.insert(mine, { x + w / 2, y + h / 2, o.Rotation })
		end
		if o.Visible then
			local n: any = { name = o.Name, x = x, y = y, w = w, h = h, chain = mine }
			local cr = o:FindFirstChildOfClass("UICorner")
			if cr then
				n.corner = { cr.CornerRadius.Scale, cr.CornerRadius.Offset }
			end
			if o.BackgroundTransparency < 1 then
				n.fill = { c = c3(o.BackgroundColor3), a = 1 - o.BackgroundTransparency, grad = gradientOf(o) }
			end
			local st = o:FindFirstChildOfClass("UIStroke")
			if st then
				n.stroke = {
					c = c3(st.Color), t = st.Thickness, a = 1 - st.Transparency, grad = gradientOf(st),
					center = st.BorderStrokePosition ~= nil and tostring(st.BorderStrokePosition) == "Enum.BorderStrokePosition.Center",
					miter = st.LineJoinMode ~= nil and tostring(st.LineJoinMode) == "Enum.LineJoinMode.Miter",
				}
			end
			if n.fill or n.stroke then
				table.insert(nodes, n)
			end
			local kids = {}
			for i, c in o:GetChildren() do
				if Env.isInst(c) and c:IsA("GuiObject") then
					table.insert(kids, { c, c.ZIndex, i })
				end
			end
			table.sort(kids, function(a, b)
				if a[2] ~= b[2] then
					return a[2] < b[2]
				end
				return a[3] < b[3]
			end)
			for _, k in kids do
				walk(k[1], mine)
			end
		end
	end
	walk(top, {})
	return nodes
end

local items = {}
local n = 0
local function at(): any
	n += 1
	return UDim2.fromOffset(200 + (n % 20) * 260, 200 + (n // 20) * 260)
end
local function centre(pos: any): { number }
	return { pos.X.Offset, pos.Y.Offset }
end

local BANK = Color3.fromRGB(60, 205, 115)
local GREY, GREY_INK = POI.GREY, POI.GREY_INK

-- the standing badges (today's UI/MapIcons): the bank lit and grey, Home and the garage grey, at the sizes both maps use
-- and large (120; a point beside it is 60)
for _, spec in {
	{ "bank", true, { 120, 22, 19, 18, 17 } }, { "bank", false, { 120, 18, 16, 15, 14 } },
	{ "home", false, { 120, 18, 16, 15, 14 } }, { "garage", false, { 120, 18, 16, 15, 14 } },
} do
	local name, lit = spec[1], spec[2]
	for _, d in spec[3] do
		local pos = at()
		local b = MapIcons.badge(screen, d, name, if lit then BANK else GREY, pos, if lit then nil else GREY_INK)
		table.insert(items, { kind = "badge", name = name, size = d, lit = lit, centre = centre(pos), nodes = dump(b) })
	end
end
-- the points (the staged UI/MinimapPOI.point): a store's lit and grey, a thing to do's; at half each lit badge size
-- (MinimapPOI.pointSize) and large
local sizes = { 60 }
for _, dM in { 22, 19, 18, 17 } do
	local d = POI.pointSize(dM)
	if not table.find(sizes, d) then
		table.insert(sizes, d)
	end
end
for _, spec in { { "store", true, POI.STORE_COLOR }, { "store", false, GREY }, { "activity", true, POI.ACTIVITY_COLOR } } do
	for _, d in sizes do
		local pos = at()
		local b = POI.point(screen, d, spec[3], pos)
		table.insert(items, { kind = "point", name = spec[1], size = d, lit = spec[2], centre = centre(pos), color = c3(spec[3]), nodes = dump(b) })
	end
end

local data = {
	items = items, warnings = E.warnings,
	sizes = { point = POI.POINT, miniPC = POI.pointSize(18), miniPhone = POI.pointSize(17), worldPC = POI.pointSize(22), worldPhone = POI.pointSize(19) },
	colors = { store = c3(POI.STORE_COLOR), activity = c3(POI.ACTIVITY_COLOR), grey = c3(GREY), bank = c3(BANK) },
}
fs.writeFile(OUT, serde.encode("json", data))
print(string.format("m1_points_dump: %d items written to %s (%d warnings); point sizes: minimap %d / %d, world map %d / %d", #items, OUT, #E.warnings,
	data.sizes.miniPC, data.sizes.miniPhone, data.sizes.worldPC, data.sizes.worldPhone))
