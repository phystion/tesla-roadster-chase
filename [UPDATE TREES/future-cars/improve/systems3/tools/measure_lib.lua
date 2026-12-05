-- systems3 (SCREEN 2026-11-24): read-only measuring helpers for the template cars' dashboards, LOCAL COPY cars2 only.
-- Installs _G.S3M. Geometry = the templates' real meshes read back by asset id (AssetService:CreateEditableMeshAsync, FixedSize,
-- never parented; cached in _G.R6_MESHES as preview_check.lua does). Every point is in the car frame (wheels on y 0, -Z nose, +X right).
assert(game.PlaceId == 0 and game.Name == "cars2.rbxl", "cars2 only")
local RS = game:GetService("ReplicatedStorage")
local AS = game:GetService("AssetService")
_G.R6_MESHES = _G.R6_MESHES or {}
local M = {}

-- a template's meshes: { name = { em, c = CFrame (car frame), sc = Vector3 scale, glass = bool, role } }
function M.load(template, folder)
	local tpl = RS.RoadsterAssets[folder or "Bodies"][template]
	local root = tpl.PrimaryPart.CFrame
	local t = {}
	for _, part in tpl:GetDescendants() do
		if part:IsA("MeshPart") then
			local key = part.MeshId
			local em = _G.R6_MESHES[key]
			if not em then
				em = AS:CreateEditableMeshAsync(Content.fromUri(key), { FixedSize = true })
				_G.R6_MESHES[key] = em
			end
			local ms = part.MeshSize
			t[part.Name] = {
				em = em, cf = root:ToObjectSpace(part.CFrame), sc = Vector3.new(part.Size.X / ms.X, part.Size.Y / ms.Y, part.Size.Z / ms.Z),
				glass = part.Material == Enum.Material.Glass, role = part:GetAttribute("KitRole"),
			}
		end
	end
	return t
end

function M.names(T, withGlass)
	local list = {}
	for n, m in T do
		if withGlass or not m.glass then
			list[#list + 1] = n
		end
	end
	table.sort(list)
	return list
end

-- first hit of the segment origin -> origin + dir on the named meshes: point, name, distance (nil = none)
function M.cast(T, names, origin, dir)
	local best, bestName, bestPt = math.huge, nil, nil
	for _, n in names do
		local m = T[n]
		local o = m.cf:PointToObjectSpace(origin) / m.sc
		local d = m.cf:VectorToObjectSpace(dir) / m.sc
		local _, pt = m.em:RaycastLocal(o, d)
		if pt then
			local w = m.cf:PointToWorldSpace(pt * m.sc)
			local dist = (w - origin).Magnitude
			if dist < best then
				best, bestName, bestPt = dist, n, w
			end
		end
	end
	return bestPt, bestName, best
end

-- an ASCII picture from `eye` (camera frame camCF: -Z forward), vertical field vfov degrees, cols x rows, of the first mesh hit:
-- a letter per mesh (its name's first letter) and, in the second picture, the distance (0-9 = 0.5 stud steps, + = further)
function M.view(T, names, camCF, vfov, aspect, cols, rows, reach)
	local th = math.tan(math.rad(vfov / 2))
	local a, b = {}, {}
	for r = 1, rows do
		local la, lb = {}, {}
		for c = 1, cols do
			local u = ((c - 0.5) / cols * 2 - 1) * th * aspect
			local v = (1 - (r - 0.5) / rows * 2) * th
			local dir = camCF:VectorToWorldSpace(Vector3.new(u, v, -1).Unit) * (reach or 30)
			local pt, name, dist = M.cast(T, names, camCF.Position, dir)
			la[c] = if name then string.sub(name, 1, 1) else "."
			lb[c] = if name then (if dist >= 5 then "+" else tostring(math.floor(dist / 0.5))) else "."
		end
		a[r], b[r] = table.concat(la), table.concat(lb)
	end
	return table.concat(a, "\n"), table.concat(b, "\n")
end

-- the game's first-person rest camera at an eye (CameraController: FP_REST_PITCH -5 deg, FP_HFOV 100)
function M.restCam(eye)
	return CFrame.new(eye) * CFrame.Angles(math.rad(-5), 0, 0)
end
function M.vfov(aspect)
	return math.clamp(math.deg(2 * math.atan(math.tan(math.rad(50)) / aspect)), 56, 74)
end

-- a point in the rest camera: yaw (deg, + = right), pitch (deg, + = up, relative to the camera's axis), and its place in the
-- 16:9 picture (-1 .. 1 each way; inside when both are within +-1)
function M.inView(eye, p, aspect)
	local cam = M.restCam(eye)
	local q = cam:PointToObjectSpace(p)
	local th = math.tan(math.rad(M.vfov(aspect) / 2))
	local nx, ny = q.X / -q.Z / (th * aspect), q.Y / -q.Z / th
	return math.deg(math.atan2(q.X, -q.Z)), math.deg(math.atan2(q.Y, -q.Z)), nx, ny, q.Z < 0
end

_G.S3M = M
return "S3M ready"
