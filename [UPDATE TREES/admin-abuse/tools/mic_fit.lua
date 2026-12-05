-- The presenter's microphone grip, by numbers (11-06, user: "for intro the guy holding the mic turn his hand so hes holding it right"): the REAL
-- Shared/IntroCast from disk builds the real presenter in memory (as tools/intro_cast_sim.lua does; nothing is parented into the place), then for
-- each of Cinematic's right-hand targets reads, by forward kinematics: the forearm, the mic's axis (its handle's middle to its head), where its head
-- is against his mouth, the wrist's roll and tilt, the elbow. Edit mode, no test.
--   local HS = game:GetService("HttpService")
--   return HS:JSONEncode(loadstring(HS:GetAsync("http://127.0.0.1:58761/%5BUPDATE%20TREES/admin-abuse/tools/mic_fit.lua", true))()())
-- opts.src: another IntroCast file (e.g. the backup) to read the same numbers from.
local HS = game:GetService("HttpService")
local BASE = "http://127.0.0.1:58761/%5BUPDATE%20TREES/admin-abuse/"
local V3 = Vector3.new

local TARGETS = {
	{ "R_MIC", V3(0.45, 0.75, -0.75), V3(1, -1, 0) },
	{ "R_LOW", V3(0.95, 0.05, -0.9), V3(1, -1, 0.3) },
	{ "R_DROP", V3(1.6, -0.75, -0.6), V3(0.6, -1, 0.6) },
}

local function r3(v: Vector3): { number }
	return { math.floor(v.X * 100 + 0.5) / 100, math.floor(v.Y * 100 + 0.5) / 100, math.floor(v.Z * 100 + 0.5) / 100 }
end

local function deg(a: number): number
	return math.floor(math.deg(a) * 10 + 0.5) / 10
end

local function angle(a: Vector3, b: Vector3): number
	return deg(math.acos(math.clamp(a.Unit:Dot(b.Unit), -1, 1)))
end

return function(opts)
	opts = opts or {}
	local src = opts.src or "src/ReplicatedStorage/Shared/IntroCast.luau"
	local IntroCast = loadstring((string.gsub(HS:GetAsync(BASE .. src, true), "\r", "")), "=IntroCast")()
	local stage = { model = Instance.new("Model"), presenter = { k = 1.25, model = Instance.new("Model") }, crowd = {} }
	stage.presenter.model.Parent = stage.model
	IntroCast.warm()
	if not IntroCast.attach(stage) or not stage.presenter.r15 then
		return { error = "no presenter" }
	end
	local pr = stage.presenter.r15
	local j = pr.rig.joints
	local function chain(rootCF, names)
		local cf = rootCF
		for _, n in names do
			local m = j[n]
			cf = cf * m.C0 * m.Transform * m.C1:Inverse()
		end
		return cf
	end
	local model = pr.rig.model
	local headPart = model:FindFirstChild("Head") :: BasePart
	local weldOf = function(n)
		local p = model:FindFirstChild(n)
		local w = p and p:FindFirstChildOfClass("Weld")
		return w and w.C0
	end
	local handleC0, headC0 = weldOf("MicHandle"), weldOf("MicHead")
	local out = { rows = {}, shift = pr.micShift and r3(pr.micShift) or nil }
	for _, tg in TARGETS do
		local pose = { armL = { hand = V3(-1.6, -1.2, -0.3), bend = V3(-0.3, 0, 1) }, armR = { hand = tg[2], bend = tg[3] } }
		local rootCF = IntroCast.pose(pr, CFrame.identity, pose)
		local ut = chain(rootCF, { "Root", "Waist" })
		local elbow = chain(rootCF, { "Root", "Waist", "RightShoulder" }) * j.RightElbow.C0.Position
		local wristP = chain(rootCF, { "Root", "Waist", "RightShoulder", "RightElbow" }) * j.RightWrist.C0.Position
		local hand = chain(rootCF, { "Root", "Waist", "RightShoulder", "RightElbow", "RightWrist" })
		local headCF = chain(rootCF, { "Root", "Waist", "Neck" })
		local mouth = headCF * V3(0, -0.25 * headPart.Size.Y, -0.5 * headPart.Size.Z)
		local forearm = wristP - elbow
		local row = { target = tg[1] }
		if handleC0 and headC0 then
			local a, b = (hand * handleC0).Position, (hand * headC0).Position
			row.micToMouthDeg = angle(b - a, mouth - a) -- the mic's axis against the line from its handle to his mouth
			row.micHeadToMouth = math.floor((b - mouth).Magnitude * 100 + 0.5) / 100
			row.micToForearmDeg = angle(b - a, forearm)
			row.micHeadFromMouth = r3(headCF:PointToObjectSpace(b) - headCF:PointToObjectSpace(mouth)) -- head space: x right, y up, z back
		end
		local rx, ry, rz = j.RightWrist.Transform:ToEulerAnglesYXZ()
		row.wristRollDeg, row.wristTiltDeg, row.wristOtherDeg = deg(ry), deg(rx), deg(rz)
		row.forearmUT = r3(ut:VectorToObjectSpace(forearm.Unit)) -- UpperTorso space: x right, y up, z back
		row.elbowUT = r3(ut:PointToObjectSpace(elbow))
		row.handUT = r3(ut:PointToObjectSpace(hand.Position))
		row.mouthUT = r3(ut:PointToObjectSpace(mouth))
		table.insert(out.rows, row)
	end
	return out
end
