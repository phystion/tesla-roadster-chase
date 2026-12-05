-- check_overlaps.lua: flat coplanar overlaps in the tuning shop (edit mode). The test of build/map/overlaps.lua, on this
-- one model and its Upgrade neighbours: faces looking the same way, under 0.03 apart, sharing MinArea or more. Parts with
-- Transparency >= 0.99 don't draw, so they don't count (overlaps.lua skips them too). Changes nothing.
local shop = workspace.Map.Upgrade.TuningShop
local MinSep, MinArea = 0.03, 0.01

local list = {}
for _, d in shop:GetDescendants() do
	if d:IsA("Part") and d.Shape == Enum.PartType.Block and d.Transparency < 0.99 then
		table.insert(list, d)
	end
end

local function faces(p: Part)
	local out = {}
	local cf, h = p.CFrame, p.Size / 2
	for axis = 1, 3 do
		for _, s in { -1, 1 } do
			local n = ({ cf.RightVector, cf.UpVector, cf.LookVector * -1 })[axis] * s
			local u = ({ cf.UpVector, cf.RightVector, cf.RightVector })[axis]
			local v = ({ cf.LookVector, cf.LookVector, cf.UpVector })[axis]
			local du = ({ h.Y, h.X, h.X })[axis]
			local dv = ({ h.Z, h.Z, h.Y })[axis]
			local d = ({ h.X, h.Y, h.Z })[axis]
			table.insert(out, { c = cf.Position + n * d, n = n, u = u, v = v, du = du, dv = dv, part = p })
		end
	end
	return out
end

-- area shared by two rectangles in nearly one plane (a's axes; b's corners projected, both axis aligned when the parts
-- are; a rotated rod only ever matches itself)
local function shared(a, b)
	local function range(axis)
		local c = (b.c - a.c):Dot(axis)
		local e = math.abs(b.u:Dot(axis)) * b.du + math.abs(b.v:Dot(axis)) * b.dv
		return c - e, c + e
	end
	local u0, u1 = range(a.u)
	local v0, v1 = range(a.v)
	local w = math.min(a.du, u1) - math.max(-a.du, u0)
	local h = math.min(a.dv, v1) - math.max(-a.dv, v0)
	if w <= 0 or h <= 0 then
		return 0, 0, 0
	end
	return w * h, w, h
end

local hits = {}
local F = {}
for i, p in list do
	F[i] = faces(p)
end
for i = 1, #list do
	for j = i + 1, #list do
		local a, b = list[i], list[j]
		for _, fa in F[i] do
			for _, fb in F[j] do
				if fa.n:Dot(fb.n) > 0.9995 then
					local sep = math.abs((fb.c - fa.c):Dot(fa.n))
					if sep < MinSep then
						local area, w, h = shared(fa, fb)
						if area >= MinArea then
							table.insert(hits, { area = area, text = string.format("%s / %s  n(%.0f,%.0f,%.0f) sep %.3f area %.2f (%.2f x %.2f) at (%.1f,%.1f,%.1f)", a.Name, b.Name, fa.n.X, fa.n.Y, fa.n.Z, sep, area, w, h, fa.c.X, fa.c.Y, fa.c.Z) })
						end
					end
				end
			end
		end
	end
end
table.sort(hits, function(x, y)
	return x.area > y.area
end)
local out = { string.format("%d parts, %d coplanar overlaps", #list, #hits) }
for i, h in hits do
	if i <= 60 then
		table.insert(out, h.text)
	end
end
return table.concat(out, "\n")
