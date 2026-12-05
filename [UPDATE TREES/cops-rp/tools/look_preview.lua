-- look_preview.lua (COPS RP, local copy only): a DayNightConfig look on this Studio's EDIT view, to frame a shot by eye: Lighting + its
-- effects + the sky + the clock as DayNightController would set them, the NightLight lamps and windows switched as it would switch them,
-- and the edit camera put where asked. Everything it changes is written down first and put back by "restore" (one undo waypoint each
-- way). Needs no test running; the place's scripts are not touched.
--   local HS = game:GetService("HttpService")
--   local L = loadstring(HS:GetAsync("http://127.0.0.1:58761/%5BUPDATE%20TREES/cops-rp/tools/look_preview.lua?x=" .. os.clock(), true))()
--   L("look", { look = "Night", clock = 23.5, sky = "Night" })   L("lamps", true)   L("cam", { eye = V3, aim = V3, fov = 60 })   L("restore")
local Lighting = game:GetService("Lighting")
local CS = game:GetService("CollectionService")
local CHS = game:GetService("ChangeHistoryService")
local Rep = game:GetService("ReplicatedStorage")

local G = _G.__lookPreview or {}
_G.__lookPreview = G

local EFFECTS = { Atmosphere = "Atmosphere", Bloom = "BloomEffect", SunRays = "SunRaysEffect", ColorCorrection = "ColorCorrectionEffect" }

local function config(): any
	local m = Rep:FindFirstChild("Shared") and Rep.Shared:FindFirstChild("DayNightConfig")
	return require(m :: any)
end

-- write a property, keeping its first value in G.saved[inst][key]
local function put(inst: Instance, key: string, value: any)
	G.saved = G.saved or {}
	local rec = G.saved[inst]
	if not rec then
		rec = {}
		G.saved[inst] = rec
	end
	if rec[key] == nil then
		local ok, old = pcall(function()
			return (inst :: any)[key]
		end)
		if ok then
			rec[key] = { v = old }
		end
	end
	pcall(function()
		(inst :: any)[key] = value
	end)
end

local function waypoint(name: string)
	pcall(CHS.SetWaypoint, CHS, name)
end

return function(what: string, opts: any): any
	opts = opts or {}
	if what == "look" then
		if not G.began then
			G.began = true
			waypoint("Before look preview")
		end
		local C = config()
		local look = C.Looks[opts.look or "Night"]
		assert(look, "no look " .. tostring(opts.look))
		for k, v in look.Lighting do
			put(Lighting, k, v)
		end
		for block, class in EFFECTS do
			local inst = Lighting:FindFirstChildOfClass(class)
			if inst and look[block] then
				for k, v in look[block] do
					put(inst, k, v)
				end
			end
		end
		put(Lighting, "ClockTime", opts.clock or 23.5)
		put(Lighting, "GeographicLatitude", opts.latitude or C.GeographicLatitude)
		local sky = Lighting:FindFirstChildOfClass("Sky")
		if sky and opts.sky then
			for _, set in { C.Sky.Common or {}, C.Sky[opts.sky] or {} } do
				for k, v in set do
					put(sky, k, v)
				end
			end
		end
		return "look " .. tostring(opts.look)
	elseif what == "lamps" then
		if not G.began then
			G.began = true
			waypoint("Before look preview")
		end
		local on = opts == true
		local n = 0
		for _, inst in CS:GetTagged("NightLight") do
			n += 1
			if inst:IsA("Light") then
				put(inst, "Enabled", on)
			elseif inst:IsA("BasePart") then
				if on then
					local okM, mat = pcall(function()
						return (Enum.Material :: any)[inst:GetAttribute("NightMaterial")]
					end)
					put(inst, "Material", if okM and mat and mat ~= Enum.Material.Neon then mat else Enum.Material.SmoothPlastic)
					local c = inst:GetAttribute("NightColor")
					if typeof(c) == "Color3" then
						put(inst, "Color", c)
					end
					local tr = inst:GetAttribute("NightTransparency")
					if type(tr) == "number" then
						put(inst, "Transparency", tr)
					end
				else
					local okM, mat = pcall(function()
						return (Enum.Material :: any)[inst:GetAttribute("DayMaterial")]
					end)
					put(inst, "Material", if okM and mat then mat else Enum.Material.Glass)
					local c = inst:GetAttribute("DayColor")
					if typeof(c) == "Color3" then
						put(inst, "Color", c)
					end
					local dt = inst:GetAttribute("DayTransparency")
					put(inst, "Transparency", if type(dt) == "number" then dt else 0)
				end
			end
		end
		return "lamps " .. tostring(on) .. " on " .. n
	elseif what == "cam" then
		local cam = workspace.CurrentCamera
		if not G.cam then
			G.cam = { cf = cam.CFrame, focus = cam.Focus, fov = cam.FieldOfView, type = cam.CameraType }
		end
		local eye, aim = opts.eye :: Vector3, opts.aim :: Vector3
		cam.CameraType = Enum.CameraType.Scriptable
		cam.FieldOfView = opts.fov or 60
		cam.CFrame = CFrame.lookAt(eye, aim)
		cam.Focus = CFrame.new(aim)
		return "cam at " .. tostring(eye)
	elseif what == "restore" then
		local n = 0
		for inst, rec in G.saved or {} do
			for k, old in rec do
				pcall(function()
					(inst :: any)[k] = old.v
				end)
				n += 1
			end
		end
		G.saved = nil
		local cam = workspace.CurrentCamera
		if G.cam then
			cam.CameraType = G.cam.type
			cam.CFrame = G.cam.cf
			cam.Focus = G.cam.focus
			cam.FieldOfView = G.cam.fov
			G.cam = nil
		end
		if G.began then
			G.began = false
			waypoint("After look preview (restored)")
		end
		return "restored " .. n .. " properties"
	end
	return "what?"
end
