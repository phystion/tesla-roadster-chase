-- shots agent (races local copy, 2026-11-06): screenshots of the 15 race tracks for the RACES cards, in the races.rbxl
-- EDIT view only. Builds one track at a time with the real TrackKit into workspace.RacePreview_shots (from a fresh clone
-- of ReplicatedStorage.Shared, so an edit-mode require cache can't hand back an old TrackKit), lights the place like the
-- game by day (DayNightConfig: what DayNightController writes), points the edit camera and asks tools/shots_server.py
-- (127.0.0.1:58792) to grab the window after each camera move. Everything it changes is saved first and put back by
-- action "restore" (camera CFrame / Focus / CameraType / FieldOfView, every Lighting property and effect it touches, the
-- Sky, Studio's EditQualityLevel). Every edit sits between ChangeHistoryService waypoints. Nothing stays in the place.
--   local P = loadstring(game:GetService("HttpService"):GetAsync(
--       "http://127.0.0.1:58761/%5BUPDATE%20TREES/races/tools/shots_preview.lua", true))()
--   P({ action = "save" }) / P({ action = "light" }) / P({ action = "build", id = "SkyLoop" })
--   P({ action = "shoot", plan = "plan_SkyLoop.json", got = "got_SkyLoop.json" }) / P({ action = "destroy" })
--   P({ action = "restore" })
local HS = game:GetService("HttpService")
local CHS = game:GetService("ChangeHistoryService")
local RS = game:GetService("ReplicatedStorage")
local Lighting = game:GetService("Lighting")
local BASE = "http://127.0.0.1:58761/%5BUPDATE%20TREES/races/"
local SRV = "http://127.0.0.1:58792/"
local FOLDER = "RacePreview_shots"

local LIGHT_PROPS = {
	"ClockTime", "GeographicLatitude", "Brightness", "Ambient", "OutdoorAmbient", "ColorShift_Top",
	"ColorShift_Bottom", "EnvironmentDiffuseScale", "EnvironmentSpecularScale", "ExposureCompensation",
	"ShadowSoftness", "GlobalShadows", "FogStart", "FogEnd", "FogColor",
}
local EFFECT_PROPS = {
	Atmosphere = { "Density", "Offset", "Color", "Decay", "Glare", "Haze" },
	BloomEffect = { "Intensity", "Size", "Threshold", "Enabled" },
	SunRaysEffect = { "Intensity", "Spread", "Enabled" },
	ColorCorrectionEffect = { "Brightness", "Contrast", "Saturation", "TintColor", "Enabled" },
	Sky = {
		"SkyboxBk", "SkyboxDn", "SkyboxFt", "SkyboxLf", "SkyboxRt", "SkyboxUp", "StarCount", "SunAngularSize",
		"MoonAngularSize", "CelestialBodiesShown",
	},
}

local function enc(v: any): any
	local t = typeof(v)
	if t == "Color3" then
		return { "Color3", v.R, v.G, v.B }
	elseif t == "CFrame" then
		return { "CFrame", v:GetComponents() }
	elseif t == "EnumItem" then
		return { "Enum", tostring(v) }
	end
	return v
end

local function snapshot(): any
	local cam = workspace.CurrentCamera
	local s = {
		cam = { type = cam.CameraType, fov = cam.FieldOfView, focus = cam.Focus, cf = cam.CFrame },
		light = {},
		effects = {},
		quality = settings().Rendering.EditQualityLevel,
		selection = #game:GetService("Selection"):Get(),
	}
	for _, p in LIGHT_PROPS do
		s.light[p] = (Lighting :: any)[p]
	end
	for class, props in EFFECT_PROPS do
		local inst = Lighting:FindFirstChildOfClass(class)
		if inst then
			local e = { inst = inst, name = inst.Name, values = {} }
			for _, p in props do
				e.values[p] = (inst :: any)[p]
			end
			s.effects[class] = e
		end
	end
	return s
end

local function describe(s: any): string
	local out = {
		cam = { type = tostring(s.cam.type), fov = s.cam.fov, focus = enc(s.cam.focus), cf = enc(s.cam.cf) },
		light = {},
		effects = {},
		quality = tostring(s.quality),
		selection = s.selection,
	}
	for k, v in s.light do
		out.light[k] = enc(v)
	end
	for class, e in s.effects do
		local vals = {}
		for k, v in e.values do
			vals[k] = enc(v)
		end
		out.effects[class] = { name = e.name, values = vals }
	end
	return HS:JSONEncode(out)
end

local function post(path: string, body: any): any
	local res = HS:PostAsync(SRV .. path, HS:JSONEncode(body), Enum.HttpContentType.ApplicationJson)
	return HS:JSONDecode(res)
end

local function sharedClone(root: Instance): Instance
	local lib = root:FindFirstChild("_SharedClone")
	if not lib then
		lib = RS.Shared:Clone()
		lib.Name = "_SharedClone"
		lib.Parent = root
	end
	return lib :: Instance
end

local function same(a: any, b: any): boolean
	if typeof(a) == "number" and typeof(b) == "number" then
		return math.abs(a - b) < 1e-4
	elseif typeof(a) == "Color3" and typeof(b) == "Color3" then
		return math.abs(a.R - b.R) + math.abs(a.G - b.G) + math.abs(a.B - b.B) < 1e-4
	elseif typeof(a) == "CFrame" and typeof(b) == "CFrame" then
		return (a.Position - b.Position).Magnitude < 1e-3 and a.LookVector:Dot(b.LookVector) > 0.999999
	end
	return a == b
end

local function lookTo(eye: Vector3, target: Vector3, fov: number)
	local cam = workspace.CurrentCamera
	cam.CameraType = Enum.CameraType.Fixed
	cam.FieldOfView = fov
	cam.Focus = CFrame.new(target)
	cam.CFrame = CFrame.lookAt(eye, target)
end

local run
run = function(opts: any?): any
	opts = opts or {}
	if game.PlaceId ~= 0 or not string.find(string.lower(game.Name), "races", 1, true) then
		return "REFUSED: not the races.rbxl local copy"
	end
	if game:GetService("RunService"):IsRunning() then
		return "REFUSED: a play test is running in this DataModel"
	end
	local action = opts.action or "status"

	if action == "status" then
		local cam = workspace.CurrentCamera
		return string.format("saved=%s folder=%s cam=%s fov=%.2f clock=%.2f bright=%.2f vp=%s", tostring(_G.__shotsSave ~= nil),
			tostring(workspace:FindFirstChild(FOLDER) ~= nil), tostring(cam.CFrame.Position), cam.FieldOfView, Lighting.ClockTime,
			Lighting.Brightness, tostring(cam.ViewportSize))
	end

	if action == "save" then
		if _G.__shotsSave then
			return "already saved (not overwritten): " .. describe(_G.__shotsSave):sub(1, 200)
		end
		local s = snapshot()
		_G.__shotsSave = s
		local text = describe(s)
		local ok, err = pcall(post, "save", { name = "state_before.json", text = text })
		return "saved" .. (if ok then " (+ backup on disk)" else " (disk backup failed: " .. tostring(err) .. ")")
	end

	local S = _G.__shotsSave
	if not S and action ~= "destroy" then
		return "REFUSED: run action save first"
	end

	if action == "light" then
		local root = workspace:FindFirstChild(FOLDER)
		local cfgModule = if root and root:FindFirstChild("_SharedClone") then (root :: any)._SharedClone.DayNightConfig else RS.Shared.DayNightConfig
		local Config = require(cfgModule) :: any
		local day = Config.Looks.Day
		CHS:SetWaypoint("Before track shots lighting")
		Lighting.ClockTime = Config.FixedClock or 12.16
		Lighting.GeographicLatitude = Config.DayLatitude or Config.GeographicLatitude
		for k, v in day.Lighting do
			(Lighting :: any)[k] = v
		end
		local function block(class: string, values: any)
			local inst = Lighting:FindFirstChildOfClass(class)
			if inst then
				for k, v in values do
					(inst :: any)[k] = v
				end
			end
		end
		block("Atmosphere", day.Atmosphere)
		block("BloomEffect", day.Bloom)
		block("SunRaysEffect", day.SunRays)
		block("ColorCorrectionEffect", day.ColorCorrection)
		local sky = Lighting:FindFirstChildOfClass("Sky")
		if sky then
			for _, set in { Config.Sky.Common or {}, Config.Sky.Day or {} } do
				for k, v in set do
					pcall(function()
						(sky :: any)[k] = v
					end)
				end
			end
		end
		-- shots only: the sun rays (0.01 by day, invisible) are worked out per screen, so the stitched captures could
		-- disagree where the sun is near a frame edge
		local rays = Lighting:FindFirstChildOfClass("SunRaysEffect")
		if rays and opts.keepRays ~= true then
			rays.Enabled = false
		end
		for k, v in opts.extra or {} do
			(Lighting :: any)[k] = v
		end
		CHS:SetWaypoint("Track shots lighting")
		return string.format("day look: clock %.2f lat %.1f bright %.2f", Lighting.ClockTime, Lighting.GeographicLatitude, Lighting.Brightness)
	end

	if action == "atmosphere" then
		-- shots only: one Atmosphere value for a look test (restore puts the saved one back)
		CHS:SetWaypoint("Before track shots atmosphere")
		local a = Lighting:FindFirstChildOfClass("Atmosphere")
		if a then
			for k, v in opts.values or {} do
				(a :: any)[k] = v
			end
		end
		CHS:SetWaypoint("Track shots atmosphere")
		return "atmosphere set"
	end

	if action == "quality" then
		settings().Rendering.EditQualityLevel = opts.level or Enum.QualityLevel.Level21
		return "edit quality " .. tostring(settings().Rendering.EditQualityLevel)
	end

	if action == "build" then
		CHS:SetWaypoint("Before track shots build")
		local root = workspace:FindFirstChild(FOLDER)
		if not root then
			root = Instance.new("Folder")
			root.Name = FOLDER
			root.Parent = workspace
		end
		local lib = sharedClone(root)
		for _, c in root:GetChildren() do
			if c.Name ~= "_SharedClone" then
				c:Destroy()
			end
		end
		local TrackKit = require((lib :: any).Race.TrackKit)
		local id = opts.id
		local src = HS:GetAsync(BASE .. "src/ReplicatedStorage/Shared/Race/Tracks/" .. id .. ".lua", true)
		local fn = loadstring(src, "=" .. id)
		local track = fn and fn()
		if type(track) ~= "table" then
			CHS:SetWaypoint("Track shots build failed")
			return id .. ": did not load"
		end
		local ok, model = pcall(TrackKit.build, track, root)
		if not ok then
			CHS:SetWaypoint("Track shots build failed")
			return id .. ": build failed: " .. tostring(model)
		end
		local hidden = 0
		if opts.hidePads then
			local c = (model :: Model):FindFirstChild("Catch")
			if c then
				for _, d in c:GetDescendants() do
					if d:IsA("BasePart") then
						d.Transparency = 1
						hidden += 1
					elseif d:IsA("SurfaceGui") or d:IsA("Decal") or d:IsA("Texture") then
						(d :: any).Enabled = false
					elseif d:IsA("Light") then
						d.Enabled = false
					end
				end
			end
		end
		CHS:SetWaypoint("Track shots built " .. id)
		local R = TrackKit.resolve(track)
		local b = R.bounds
		return string.format("%s built: %s parts, pads hidden %d, bounds (%.0f,%.0f,%.0f)-(%.0f,%.0f,%.0f), focus (%.0f,%.0f,%.0f)", id,
			tostring((model :: Model):GetAttribute("Parts")), hidden, b.min.X, b.min.Y, b.min.Z, b.max.X, b.max.Y, b.max.Z,
			R.focus.X, R.focus.Y, R.focus.Z)
	end

	if action == "destroy" then
		local f = workspace:FindFirstChild(FOLDER)
		if not f then
			return "nothing to destroy"
		end
		CHS:SetWaypoint("Before track shots destroy")
		f:Destroy()
		CHS:SetWaypoint("Track shots preview destroyed")
		return FOLDER .. " destroyed"
	end

	if action == "look" then
		lookTo(Vector3.new(table.unpack(opts.eye)), Vector3.new(table.unpack(opts.target)), opts.fov or 45)
		return "camera set"
	end

	if action == "batch" then
		-- several tracks in one call: build each, grab its preview (or every tile of its plan), clear it
		local log = {}
		for _, it in opts.items do
			table.insert(log, run({ action = "build", id = it.id, hidePads = it.hidePads }))
			if it.plan then
				table.insert(log, run({ action = "shoot", plan = it.plan, got = it.got, settle = it.settle, settleFirst = it.settleFirst }))
			else
				table.insert(log, run({ action = "preview", plan = it.pv, name = it.name or ("prev_" .. it.id), settle = it.settle }))
			end
		end
		local root = workspace:FindFirstChild(FOLDER)
		if root and opts.keep ~= true then
			CHS:SetWaypoint("Before track shots clear")
			for _, c in root:GetChildren() do
				if c.Name ~= "_SharedClone" then
					c:Destroy()
				end
			end
			CHS:SetWaypoint("Track shots cleared")
		end
		return table.concat(log, " || ")
	end

	if action == "preview" then
		-- the final 16:9 frame (vertical fov opts.fov) in ONE capture: a wider camera whose width spans the frame's
		-- horizontal angle; the server crops that band (same centre, same angles) and scales it to 640 x 360
		local cam = workspace.CurrentCamera
		local vs = cam.ViewportSize
		local fov = opts.fov or 45
		local th = math.atan(math.tan(math.rad(fov) / 2) * 16 / 9)
		local half = vs.X / 2 - 30
		local ft = half / math.tan(th)
		local tfov = 2 * math.deg(math.atan((vs.Y / 2) / ft))
		if opts.plan then
			local pv = HS:JSONDecode(HS:GetAsync(SRV .. "get/" .. opts.plan, true))
			opts.eye, opts.target, fov = pv.eye, pv.target, pv.fov or fov
			th = math.atan(math.tan(math.rad(fov) / 2) * 16 / 9)
			ft = half / math.tan(th)
			tfov = 2 * math.deg(math.atan((vs.Y / 2) / ft))
		end
		local eye, target = Vector3.new(table.unpack(opts.eye)), Vector3.new(table.unpack(opts.target))
		lookTo(eye, target, tfov)
		task.wait(opts.settle or 1.2)
		local bh = half * 2 * 9 / 16
		local res = post("grab", { name = opts.name or "preview", crop = { vs.X / 2 - half, vs.Y / 2 - bh / 2, half * 2, bh }, rw = opts.rw or 640, rh = opts.rh or 360 })
		return string.format("preview %s: tile fov %.2f, band %.0f x %.0f of %s -> %s", tostring(opts.name), tfov, half * 2, bh, tostring(vs), if res.ok then "ok" else tostring(res.err))
	end

	if action == "shoot" then
		-- every tile of a plan (written by tools/shots_stitch.py and served by shots_server): camera, settle, grab
		local plan = HS:JSONDecode(HS:GetAsync(SRV .. "get/" .. opts.plan, true))
		local eye = Vector3.new(table.unpack(plan.eye))
		local cam = workspace.CurrentCamera
		local got = { id = plan.id, tiles = {} }
		local first = true
		local log = {}
		for _, t in plan.tiles do
			local target = Vector3.new(table.unpack(t.target))
			lookTo(eye, target, t.fov)
			task.wait(if first then (opts.settleFirst or 2.5) else (opts.settle or 0.7))
			first = false
			local cf0 = cam.CFrame
			local res = post("grab", { name = t.name })
			local cf1 = cam.CFrame
			if not same(cf0, cf1) then
				table.insert(log, t.name .. ": camera moved during the grab")
			end
			if not res.ok then
				table.insert(log, t.name .. ": " .. tostring(res.err))
			end
			table.insert(got.tiles, { name = t.name, fov = cam.FieldOfView, cf = { cf0:GetComponents() }, w = res.w, h = res.h, win = res.win, iconic = res.iconic })
		end
		post("save", { name = opts.got, text = HS:JSONEncode(got) })
		return string.format("%d tiles grabbed (%s)%s", #got.tiles, opts.got, if #log > 0 then " | " .. table.concat(log, "; ") else "")
	end

	if action == "restore" then
		CHS:SetWaypoint("Before track shots restore")
		for k, v in S.light do
			(Lighting :: any)[k] = v
		end
		for class, e in S.effects do
			local inst = e.inst
			if inst and inst.Parent == Lighting then
				for k, v in e.values do
					(inst :: any)[k] = v
				end
			end
		end
		CHS:SetWaypoint("Track shots lighting restored")
		settings().Rendering.EditQualityLevel = S.quality
		local cam = workspace.CurrentCamera
		cam.CameraType = S.cam.type
		cam.FieldOfView = S.cam.fov
		cam.Focus = S.cam.focus
		cam.CFrame = S.cam.cf
		-- verify
		local now = snapshot()
		local bad = {}
		for k, v in S.light do
			if not same(v, now.light[k]) then
				table.insert(bad, "Lighting." .. k)
			end
		end
		for class, e in S.effects do
			local n = now.effects[class]
			for k, v in e.values do
				if not n or not same(v, n.values[k]) then
					table.insert(bad, class .. "." .. k)
				end
			end
		end
		if not same(now.cam.cf, S.cam.cf) or not same(now.cam.focus, S.cam.focus) or now.cam.type ~= S.cam.type or not same(now.cam.fov, S.cam.fov) then
			table.insert(bad, "camera")
		end
		if now.quality ~= S.quality then
			table.insert(bad, "EditQualityLevel")
		end
		if #bad == 0 then
			_G.__shotsSave = nil
			return "restored: camera, Lighting, effects, Sky, EditQualityLevel all equal the saved state"
		end
		return "restore MISMATCH (save kept): " .. table.concat(bad, ", ")
	end

	return "unknown action " .. tostring(action)
end

return run
