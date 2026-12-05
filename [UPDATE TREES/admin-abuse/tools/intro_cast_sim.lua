-- The intro's R15 people by code: the REAL Shared/IntroCast from disk builds the real cast (HumanoidDescriptions, CineRig) into a fake stage in
-- memory (nothing is parented into the place), then checks the maths by forward kinematics from the joints: the presenter's hands land on their
-- targets, the microphone at his mouth, every elbow bends forward, everyone's soles on the floor, faces there to move. Edit mode, no test. Run with:
--   local HS = game:GetService("HttpService")
--   return loadstring(HS:GetAsync("http://127.0.0.1:58761/%5BUPDATE%20TREES/admin-abuse/tools/intro_cast_sim.lua", true))()()
local HS = game:GetService("HttpService")
local SRC = "http://127.0.0.1:58761/%5BUPDATE%20TREES/admin-abuse/src/ReplicatedStorage/Shared/IntroCast.luau"

local V3, CF = Vector3.new, CFrame.new

-- Cinematic's presenter targets (rig units, torso space) and bend hints, as in Shared/Cinematic
local TARGETS = {
	{ "L_IDLE", "armL", V3(-1.6, -1.2, -0.3), V3(-0.3, 0, 1) },
	{ "L_WAVE", "armL", V3(-2.3, 2.1, -0.4), V3(-1, -0.6, 0.2) },
	{ "L_TALK", "armL", V3(-1.7, -0.1, -0.95), V3(-0.6, -1, 0.3) },
	{ "L_PRESENT", "armL", V3(-3.25, 1, -1.2), V3(0, -1, 0.5) },
	{ "R_MIC", "armR", V3(0.45, 0.75, -0.75), V3(1, -1, 0) },
	{ "R_LOW", "armR", V3(0.95, 0.05, -0.9), V3(1, -1, 0.3) },
	{ "R_DROP", "armR", V3(1.6, -0.75, -0.6), V3(0.6, -1, 0.6) },
}

return function()
	local fails, oks, notes = {}, 0, {}
	local function ok(cond, label, detail)
		if cond then
			oks += 1
		else
			table.insert(fails, label .. (if detail ~= nil then " (" .. tostring(detail) .. ")" else ""))
		end
	end
	local function note(s)
		table.insert(notes, s)
	end

	local IntroCast = loadstring((string.gsub(HS:GetAsync(SRC, true), "\r", "")), "=IntroCast")()
	ok(type(IntroCast) == "table" and IntroCast.warm and IntroCast.attach, "the module loads")

	-- a stage like Cinematic's buildStage makes: the part presenter, 30 places in 3 rows
	local stage = { model = Instance.new("Model"), presenter = { k = 1.25, model = Instance.new("Model") }, crowd = {} }
	stage.presenter.model.Parent = stage.model
	local r = Random.new(7)
	for row = 1, 3 do
		for col = 1, 10 do
			local m = { rig = { k = 1.08 + 0.14 * r:NextNumber(), model = Instance.new("Model") }, phone = r:NextNumber() < 0.62, base = CF((col - 5.5) * 3.95, 0, 19 + (row - 1) * 4.3) }
			m.rig.model.Parent = stage.model
			table.insert(stage.crowd, m)
		end
	end
	local t0 = os.clock()
	IntroCast.warm()
	IntroCast.warm() -- (a second call while one is building does nothing: Cinematic prepares twice, MenuController warms early)
	ok(IntroCast.state().builds == 1, "two warms, one cast built", IntroCast.state().builds)
	local attached = IntroCast.attach(stage)
	local st = IntroCast.state()
	note(string.format("built in %.2f s: %d avatars, %d failed, %d guests in %d places", os.clock() - t0, st.built or 0, st.failed or 0, st.guests or 0, st.places or 0))
	ok(attached and stage.presenter.r15 ~= nil, "the presenter is an R15")
	ok(stage.presenter.model.Parent == nil, "the part presenter is gone")
	local guests, hidden, phones = 0, 0, 0
	for _, m in stage.crowd do
		if m.r15 then
			guests += 1
			if m.r15.phone then
				phones += 1
			end
		elseif m.hidden then
			hidden += 1
		end
		ok(m.rig.model.Parent == nil, "the part guest is gone")
	end
	ok(guests + hidden == #stage.crowd and guests > 0, "every place has a guest or is empty", guests .. " / " .. hidden)
	-- everyone shown has what they draw with downloaded (clothes, head, hair)
	local CP = game:GetService("ContentProvider")
	local notLoaded = 0
	local function loaded(id)
		return id == "" or CP:GetAssetFetchStatus(id) == Enum.AssetFetchStatus.Success
	end
	for _, m in stage.crowd do
		local g = m.r15
		if g then
			local model = g.rig.model
			local shirt, pants, head = model:FindFirstChildOfClass("Shirt"), model:FindFirstChildOfClass("Pants"), model:FindFirstChild("Head")
			if (shirt and not loaded(shirt.ShirtTemplate)) or (pants and not loaded(pants.PantsTemplate)) or (head and not (loaded(head.MeshId) and loaded(head.TextureID))) then
				notLoaded += 1
			end
		end
	end
	ok(notLoaded == 0, "every guest shown: clothes and head downloaded", notLoaded)

	-- forward kinematics: Part1 = Part0 * C0 * Transform * C1^-1
	local function chain(person, rootCF, names)
		local j = person.rig.joints
		local cf = rootCF
		for _, n in names do
			local m = j[n]
			cf = cf * m.C0 * m.Transform * m.C1:Inverse()
		end
		return cf
	end

	-- the presenter's arms
	local pr = stage.presenter.r15
	if pr then
		local reach = {}
		for _, side in { "Left", "Right" } do
			local arm = if side == "Left" then pr.armL else pr.armR
			-- full reach: the bend at 0
			local K = arm.e:Dot(arm.e) + arm.f:Dot(arm.f) + 2 * arm.e.X * arm.f.X
			local A = arm.e.Y * arm.f.Y + arm.e.Z * arm.f.Z
			local B = arm.e.Z * arm.f.Y - arm.e.Y * arm.f.Z
			reach[side] = math.sqrt(K + 2 * math.sqrt(A * A + B * B))
		end
		note(string.format("presenter: scale %.2f, stands %.2f, arm reach %.2f / %.2f", pr.k, pr.stand, reach.Left, reach.Right))
		for _, tg in TARGETS do
			local pose = { armL = { hand = V3(-1.6, -1.2, -0.3), bend = V3(-0.3, 0, 1) }, armR = { hand = V3(0.45, 0.75, -0.75), bend = V3(1, -1, 0) } }
			pose[tg[2]] = { hand = tg[3], bend = tg[4] }
			local rootCF = IntroCast.pose(pr, CFrame.identity, pose)
			local side = if tg[2] == "armL" then "Left" else "Right"
			local ut = chain(pr, rootCF, { "Root", "Waist" })
			local hand = chain(pr, rootCF, { "Root", "Waist", side .. "Shoulder", side .. "Elbow", side .. "Wrist" })
			local want = IntroCast.mapTarget(pr, tg[3], if side == "Left" then -1 else 1)
			if side == "Right" and pr.micShift then
				want += pr.micShift -- (11-06: the mic hand lower and further forward, IntroCast.Config.MicTarget's note)
			end
			local arm = if side == "Left" then pr.armL else pr.armR
			local dist = (want - arm.S).Magnitude
			local wantWorld = ut * want
			-- the IK places the hand with its wrist straight (the presenter's wrist then turns for the mic)
			local wj = pr.rig.joints[side .. "Wrist"]
			local handStraight = chain(pr, rootCF, { "Root", "Waist", side .. "Shoulder", side .. "Elbow" }) * wj.C0 * wj.C1:Inverse()
			local err = (handStraight.Position - wantWorld).Magnitude
			local bend = select(1, pr.rig.joints[side .. "Elbow"].Transform:ToEulerAnglesXYZ())
			if dist < reach[side] - 0.02 then
				ok(err < 0.05, tg[1] .. ": the hand on its target", string.format("%.3f", err))
			else
				-- out of reach: the arm straight toward it
				local dir = (wantWorld - (ut * arm.S)).Unit
				local got = (hand.Position - (ut * arm.S)).Unit
				ok(dir:Dot(got) > 0.97, tg[1] .. ": out of reach, the arm toward it", string.format("%.3f", dir:Dot(got)))
			end
			ok(bend >= -1e-3 and bend <= 2.61, tg[1] .. ": the elbow bends forward", string.format("%.2f", bend))
			note(string.format("%s: hand %.2f from the shoulder (reach %.2f), off by %.3f, elbow %.0f deg", tg[1], dist, reach[side], err, math.deg(bend)))
			if tg[1] == "R_MIC" then
				local micHead = pr.rig.model:FindFirstChild("MicHead")
				local w = micHead and micHead:FindFirstChildOfClass("Weld")
				local headCF = chain(pr, rootCF, { "Root", "Waist", "Neck" })
				local headPart = pr.rig.model:FindFirstChild("Head")
				if w and headPart then
					local mic = (hand * w.C0).Position
					local mouth = headCF * V3(0, -0.25 * headPart.Size.Y, -0.5 * headPart.Size.Z)
					local off = headCF:PointToObjectSpace(mic) - headCF:PointToObjectSpace(mouth)
					note(string.format("R_MIC: the mic head %.2f from his mouth (head space: x %.2f, y %.2f, z %.2f)", (mic - mouth).Magnitude, off.X, off.Y, off.Z))
					ok((mic - mouth).Magnitude < 1.4, "R_MIC: the mic near his mouth", string.format("%.2f", (mic - mouth).Magnitude))
					-- (11-06: "turn his hand so hes holding it right") held in the fist: the mic points at his mouth, across the forearm, the wrist in reach
					local handle = pr.rig.model:FindFirstChild("MicHandle")
					local hw = handle and handle:FindFirstChildOfClass("Weld")
					if hw then
						local a = (hand * hw.C0).Position
						local axis = (mic - a).Unit
						local toMouth = math.deg(math.acos(math.clamp(axis:Dot((mouth - a).Unit), -1, 1)))
						local elbowP = chain(pr, rootCF, { "Root", "Waist", "RightShoulder" }) * pr.rig.joints.RightElbow.C0.Position
						local wristP = chain(pr, rootCF, { "Root", "Waist", "RightShoulder", "RightElbow" }) * wj.C0.Position
						local toForearm = math.deg(math.acos(math.clamp(axis:Dot((wristP - elbowP).Unit), -1, 1)))
						local tilt = select(1, wj.Transform:ToEulerAnglesYXZ())
						ok(toMouth < 10, "R_MIC: the mic points at his mouth", string.format("%.1f deg", toMouth))
						ok(toForearm > 60 and toForearm < 120, "R_MIC: the mic across his fist, not out of his fingers", string.format("%.1f deg", toForearm))
						ok(math.abs(tilt) <= math.rad(25) + 1e-3, "R_MIC: the wrist tilts no more than a wrist does", string.format("%.1f deg", math.deg(tilt)))
						ok((mic - mouth).Magnitude > 0.25, "R_MIC: the mic's head off his face", string.format("%.2f", (mic - mouth).Magnitude))
						note(string.format("R_MIC: the mic %.1f deg off his mouth, %.1f deg to the forearm, wrist tilt %.1f deg", toMouth, toForearm, math.deg(tilt)))
					end
				end
			end
		end
		ok(pr.rig.fc ~= nil, "the presenter's face can move (FaceControls)")
	end

	-- every guest's soles on the floor at rest, and the poses don't throw
	local worst, faces = 0, 0
	for _, m in stage.crowd do
		local g = m.r15
		if g then
			local rootCF = IntroCast.pose(g, CFrame.identity, { lift = 0, armL = { 2.9, 0.35, 0, 0 }, armR = { 2.25, 0.1, 0, 0 } })
			local foot = chain(g, rootCF, { "Root", "RightHip", "RightKnee", "RightAnkle" })
			local fp = g.rig.model:FindFirstChild("RightFoot")
			local sole = foot.Position.Y - fp.Size.Y / 2
			worst = math.max(worst, math.abs(sole))
			if g.rig.fc then
				faces += 1
			end
			IntroCast.guestFace(g, 1.3, 0.5, 0.2)
		end
	end
	ok(worst < 0.01, "every guest's soles on the floor", string.format("%.4f", worst))
	ok(faces == guests, "every guest's face can move", faces .. " / " .. guests)
	note(string.format("%d guests, %d with a phone, %d places empty", guests, phones, hidden))

	-- what it costs: parts and accessories
	local parts, acc, meshes = 0, 0, 0
	for _, d in stage.model:GetDescendants() do
		if d:IsA("BasePart") then
			parts += 1
			if d:IsA("MeshPart") then
				meshes += 1
			end
		elseif d:IsA("Accessory") then
			acc += 1
		end
	end
	note(string.format("the cast: %d parts (%d meshes), %d accessories", parts, meshes, acc))
	stage.model:Destroy()

	-- a smaller crowd (a phone, Low graphics): the places fill from the middle of every row
	local keep = IntroCast.Config.Guests.High
	IntroCast.Config.Guests.High = 12
	local small = { model = Instance.new("Model"), presenter = { k = 1.25, model = Instance.new("Model") }, crowd = {} }
	for row = 1, 3 do
		for col = 1, 10 do
			table.insert(small.crowd, { rig = { k = 1.15, model = Instance.new("Model") }, phone = false, col = col })
		end
	end
	IntroCast.warm()
	IntroCast.attach(small)
	IntroCast.Config.Guests.High = keep
	local filled, empty, edge = 0, 0, 0
	for _, m in small.crowd do
		if m.r15 then
			filled += 1
			if m.col < 4 or m.col > 7 then
				edge += 1
			end
		elseif m.hidden then
			empty += 1
		end
	end
	ok(filled == 12 and empty == 18, "12 guests: 12 places filled, 18 empty", filled .. " / " .. empty)
	ok(edge == 0, "the 12 stand in the middle four columns", edge)
	small.model:Destroy()
	return { passed = oks, failed = #fails, fails = fails, notes = notes }
end
