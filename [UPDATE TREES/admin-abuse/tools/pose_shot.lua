-- A still of the intro's presenter, posed, in this Studio's edit view, for a look (memory roblox-studio-edit-screenshots: posed R15 rigs don't pose in
-- edit mode, so a frozen copy: every part placed down its joints, anchored). The REAL Shared/IntroCast from disk builds him; nothing is saved.
--   local HS = game:GetService("HttpService")
--   local S = loadstring(HS:GetAsync("http://127.0.0.1:58761/%5BUPDATE%20TREES/admin-abuse/tools/pose_shot.lua", true))()
--   S.show({ src = "src/ReplicatedStorage/Shared/IntroCast.luau", at = Vector3.new(0, 600, 0), x = 0, target = "R_MIC", view = "front" })
--   S.clear()   -- every copy gone, the edit camera back as it was
local HS = game:GetService("HttpService")
local BASE = "http://127.0.0.1:58761/%5BUPDATE%20TREES/admin-abuse/"
local V3 = Vector3.new

local TARGETS = {
	R_MIC = { V3(0.45, 0.75, -0.75), V3(1, -1, 0) },
	R_LOW = { V3(0.95, 0.05, -0.9), V3(1, -1, 0.3) },
	R_DROP = { V3(1.6, -0.75, -0.6), V3(0.6, -1, 0.6) },
}

local S = {}
_G.__poseShot = _G.__poseShot or { copies = {} }
local state = _G.__poseShot

local function freeze(model: Model, root: CFrame): Model
	-- each part's CFrame down the joints, from the root part
	local placed: { [BasePart]: CFrame } = {}
	local rootPart = model:FindFirstChild("HumanoidRootPart") :: BasePart
	placed[rootPart] = root
	local joints = {}
	for _, d in model:GetDescendants() do
		if d:IsA("JointInstance") then
			table.insert(joints, d)
		end
	end
	local moved = true
	while moved do
		moved = false
		for _, jn in joints do
			local p0, p1 = jn.Part0, jn.Part1
			if p0 and p1 and placed[p0] and not placed[p1] then
				local t = if jn:IsA("Motor6D") then (jn :: Motor6D).Transform else CFrame.identity
				placed[p1] = placed[p0] * jn.C0 * t * jn.C1:Inverse()
				moved = true
			end
		end
	end
	local copy = model:Clone()
	-- match parts by their path in the model
	local function path(inst: Instance, top: Instance): string
		local s = inst.Name
		local p = inst.Parent
		while p and p ~= top do
			s = p.Name .. "/" .. s
			p = p.Parent
		end
		return s
	end
	local byPath = {}
	for part, cf in placed do
		byPath[path(part, model)] = cf
	end
	for _, d in copy:GetDescendants() do
		if d:IsA("JointInstance") or d:IsA("WeldConstraint") then
			d:Destroy()
		end
	end
	for _, d in copy:GetDescendants() do
		if d:IsA("BasePart") then
			local cf = byPath[path(d, copy)]
			d.Anchored = true
			d.CanCollide, d.CanQuery, d.CanTouch = false, false, false
			if cf then
				d.CFrame = cf
			end
		end
	end
	return copy
end

function S.show(opts)
	opts = opts or {}
	local IntroCast = loadstring((string.gsub(HS:GetAsync(BASE .. (opts.src or "src/ReplicatedStorage/Shared/IntroCast.luau"), true), "\r", "")), "=IntroCast")()
	local stage = { model = Instance.new("Model"), presenter = { k = 1.25, model = Instance.new("Model") }, crowd = {} }
	stage.presenter.model.Parent = stage.model
	IntroCast.warm()
	if not IntroCast.attach(stage) or not stage.presenter.r15 then
		return "no presenter"
	end
	local pr = stage.presenter.r15
	local tg = TARGETS[opts.target or "R_MIC"]
	local pose = { armL = { hand = V3(-1.6, -1.2, -0.3), bend = V3(-0.3, 0, 1) }, armR = { hand = tg[1], bend = tg[2] } }
	local at = opts.at or V3(0, 600, 0)
	local rootCF = IntroCast.pose(pr, CFrame.new(at + V3(opts.x or 0, 0, 0)), pose)
	local copy = freeze(pr.rig.model, rootCF)
	copy.Name = "PoseShot_" .. (opts.label or "copy")
	copy.Parent = workspace
	table.insert(state.copies, copy)
	local cam = workspace.CurrentCamera
	if not state.cam then
		state.cam = { cf = cam.CFrame, focus = cam.Focus, type = cam.CameraType, fov = cam.FieldOfView }
	end
	if opts.eye and opts.look then
		cam.CameraType = Enum.CameraType.Fixed
		cam.FieldOfView = opts.fov or 40
		cam.Focus = CFrame.new(opts.look)
		cam.CFrame = CFrame.lookAt(opts.eye, opts.look)
	end
	local head = copy:FindFirstChild("Head") :: BasePart
	return { head = head and { head.Position.X, head.Position.Y, head.Position.Z }, copies = #state.copies }
end

function S.clear()
	for _, c in state.copies do
		c:Destroy()
	end
	state.copies = {}
	local cam = workspace.CurrentCamera
	if state.cam then
		cam.CameraType = state.cam.type
		cam.FieldOfView = state.cam.fov
		cam.Focus = state.cam.focus
		cam.CFrame = state.cam.cf
		state.cam = nil
	end
	return "cleared"
end

return S
