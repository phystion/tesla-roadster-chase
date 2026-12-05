-- m2_badges_dump.luau (contract M2): runs the REAL staged UI/MapIcons (the eight new icons and the standing bank / home /
-- garage ones) and the staged UI/MinimapPOI (its colours, STEP and sizeOf) on the stand-ins of m2_env.luau and writes
-- every frame MapIcons.badge makes (place, size, turn, corner, fill, stroke, gradient) as JSON, so m2_picture.py draws
-- the badges from the numbers the code itself uses.
-- Run: lune run m2_badges_dump.luau <project root> <stage root> <out.json> [<extra size> ...]
local fs = require("@lune/fs")
local process = require("@lune/process")
local serde = require("@lune/serde")
local roblox = require("@lune/roblox") :: any
local Env = require("./m2_env")

local ROOT, STAGE, OUT = process.args[1], process.args[2], process.args[3]
local UDim2, Color3 = roblox.UDim2, roblox.Color3

local E = Env.new({
	root = ROOT,
	ui = {
		UIKit = "src/Client/UI/UIKit.lua",
		MapIcons = STAGE .. "/src/Client/UI/MapIcons.lua",
		MapMarkers = "src/Client/UI/MapMarkers.lua",
		MinimapPOI = STAGE .. "/src/Client/UI/MinimapPOI.lua",
		MapData = "src/Client/UI/MapData.lua",
	},
	shared = { BankHeist = "src/Shared/BankHeist.lua", Activities = "src/Shared/Activities.lua" },
})
local MapIcons = E.ui("MapIcons")
local POI = E.ui("MinimapPOI")
local screen = E.screen(9000, 9000)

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
	return UDim2.fromOffset(200 + (n % 30) * 260, 200 + (n // 30) * 260)
end

local BANK = Color3.fromRGB(60, 205, 115)
local GREY, GREY_INK = POI.GREY, POI.GREY_INK

-- the sizes: large, every size a map draws a badge at (the standing ones lit / grey; the data-made ones by sizeOf)
local sizes: { number } = { 120 }
local function want(d: number)
	if not table.find(sizes, d) then
		table.insert(sizes, d)
	end
end
local minor = { minor = true }
local mapSizes = {}
for _, dM in { 18, 17, 22, 19 } do
	local dQ = math.floor(dM * POI.QUIET + 0.5)
	want(dM)
	want(dQ)
	local dS = POI.sizeOf(minor, true, dM, dQ)
	want(dS)
	want(POI.sizeOf(minor, false, dM, dQ))
	table.insert(mapSizes, { dM = dM, dQ = dQ, dS = dS, dSgrey = POI.sizeOf(minor, false, dM, dQ) })
end
for i = 4, #process.args do
	want(tonumber(process.args[i]) :: number)
end

local specs: { any } = {
	{ "bank", BANK, true }, { "bank", GREY, false }, { "home", GREY, false }, { "garage", GREY, false },
	{ "store", POI.STORE_COLOR, true }, { "store", GREY, false },
}
for _, name in MapIcons.NAMES do
	if string.sub(name, 1, 4) == "act_" then
		table.insert(specs, { name, POI.ACTIVITY_COLOR, true })
	elseif string.sub(name, 1, 6) == "store_" then -- (a candidate while picking)
		table.insert(specs, { name, POI.STORE_COLOR, true })
	end
end
for _, spec in specs do
	local name, color, lit = spec[1], spec[2], spec[3]
	assert(MapIcons.has(name), "no icon " .. name)
	for _, d in sizes do
		local pos = at()
		local quiet = string.sub(name, 1, 4) == "act_" and name ~= "act_orbs"
		local dd = if quiet then math.floor(d * 0.85 + 0.5) else d
		local b = if quiet then MapIcons.mark(screen, dd, name, color, pos, nil) else MapIcons.badge(screen, d, name, color, pos, if lit then nil else GREY_INK)
		table.insert(items, { kind = "badge", name = name, size = d, lit = lit, centre = { pos.X.Offset, pos.Y.Offset }, color = c3(color), nodes = dump(b) })
	end
end
-- the bare icons, large (the sheet's first column), in ink on nothing
local drawn: { [string]: boolean } = {}
for _, spec in specs do
	if not drawn[spec[1]] then
		drawn[spec[1]] = true
		-- (96: the sheet; 10 .. 15: the sizes a badge gives its icon, for m2_icon_metrics.py)
		for _, s in { 96, 10, 11, 12, 13, 15 } do
			local pos = at()
			local ic = MapIcons.draw(spec[1], screen, s, Color3.fromRGB(236, 239, 243), pos)
			table.insert(items, { kind = "icon", name = spec[1], size = s, lit = true, centre = { pos.X.Offset, pos.Y.Offset }, nodes = dump(ic) })
		end
	end
end

local data = {
	items = items, warnings = E.warnings, sizes = sizes, maps = mapSizes, step = POI.STEP, quiet = POI.QUIET,
	colors = { store = c3(POI.STORE_COLOR), activity = c3(POI.ACTIVITY_COLOR), grey = c3(GREY), bank = c3(BANK) },
}
fs.writeFile(OUT, serde.encode("json", data))
print(string.format("m2_badges_dump: %d items written to %s (%d warnings); STEP %s; data badge sizes: minimap %d / %d, world map %d / %d", #items, OUT, #E.warnings,
	tostring(POI.STEP), mapSizes[1].dS, mapSizes[2].dS, mapSizes[3].dS, mapSizes[4].dS))
for _, w in E.warnings do
	print("  warning: " .. w)
end
