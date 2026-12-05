-- [UPDATE TREES/car/tools/body_dump.lua: posts the generated body to the local receiver (scratchpad recv.py, port 58762) for the Blender preview. Changes nothing in the place.
local HS = game:GetService("HttpService")
local RS = game:GetService("ReplicatedStorage")
local BASE = "http://127.0.0.1:58761/"
local CAR = "%5BUPDATE%20TREES/car/"
local D = {}

local function fresh(file, scriptParent)
	local text = string.gsub(HS:GetAsync(BASE .. file .. "?x=" .. os.clock(), true), "\r", "")
	local fn = assert(loadstring(text, "=" .. file))
	setfenv(fn, setmetatable({ script = { Parent = scriptParent } }, { __index = getfenv(0) }))
	return fn()
end

local function r4(x) return math.floor(x * 10000 + 0.5) / 10000 end

function D.dump(fileName, geoPath) -- geoPath: another copy of the geometry under the car folder, e.g. "pre_v11/RoadsterGeometry.lua"
	local G = fresh(CAR .. (geoPath or "src/Shared/RoadsterGeometry.lua"), RS.Shared)
	local geo = G.build("hi")
	local out = { groups = {}, P = G.P, strips = {} }
	for name, g in pairs(geo.groups) do
		local used, order = {}, {}
		for _, t in ipairs(g.tris) do
			for k = 1, 3 do
				if not used[t[k]] then
					order[#order + 1] = t[k]
					used[t[k]] = #order - 1
				end
			end
		end
		local verts, normals, tris = table.create(#order * 3), table.create(#order * 3), table.create(#g.tris * 3)
		for _, i in ipairs(order) do
			local v, n = g.verts[i], g.normals and g.normals[i] or Vector3.yAxis
			verts[#verts + 1], verts[#verts + 2], verts[#verts + 3] = r4(v.X), r4(v.Y), r4(v.Z)
			normals[#normals + 1], normals[#normals + 2], normals[#normals + 3] = r4(n.X), r4(n.Y), r4(n.Z)
		end
		for _, t in ipairs(g.tris) do
			tris[#tris + 1], tris[#tris + 2], tris[#tris + 3] = used[t[1]], used[t[2]], used[t[3]]
		end
		out.groups[name] = { verts = verts, normals = normals, tris = tris }
	end
	-- what Visuals adds, near enough for a shape check: the nose's light bar, the tail's lamp band and red bar
	local function add(name, a, b, mat) table.insert(out.strips, { name = name, a = { a.X, a.Y, a.Z }, b = { b.X, b.Y, b.Z }, mat = mat }) end
	local yL = G.NOSE_Y - 0.04
	local xL = G.sideX(yL, G.P.ZNOSE) - 0.02
	local zL = G.endZ(0, yL, true)
	add("LED", Vector3.new(-xL, yL - 0.035, zL - 0.03), Vector3.new(xL, yL + 0.035, zL + 0.03), "white")
	-- the tail: lamp block, red bar, plate
	local zB = G.endZ(0, 3.12, false)
	local xT = G.sideX(3.12, G.P.ZTAIL)
	add("TailBlock", Vector3.new(-xT, 2.95, zB - 0.1), Vector3.new(xT, 3.3, zB + 0.13), "trim")
	add("TailRed", Vector3.new(-xT + 0.01, 3.08, zB + 0.1), Vector3.new(xT - 0.01, 3.14, zB + 0.17), "red")
	local zP = G.endZ(0, 2.36, false) + 0.335
	add("Plate", Vector3.new(-0.56, 2.08, zP), Vector3.new(0.56, 2.64, zP + 0.02), "white")
	for _, b in ipairs(geo.boxes) do
		local h = b.size / 2
		add(b.name, b.cf.Position - h, b.cf.Position + h, b.group == "Trim" and "trim" or "dark")
	end
	local body = HS:JSONEncode(out)
	local reply = HS:PostAsync("http://127.0.0.1:58762/" .. (fileName or "body.json"), body, Enum.HttpContentType.ApplicationJson, false)
	return reply .. " tris " .. geo.counts.total
end

return D
