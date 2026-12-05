-- Edit-mode look at the REAL map at night, nothing saved: the film's Night look on Lighting, lamps on, then back. Non-archivable overrides only.
--   _G.__real.on()        apply; _G.__real.cam(eye, at, fov)   move the edit camera; _G.__real.off()   put everything back
local Lighting = game:GetService("Lighting")
local CS = game:GetService("CollectionService")
local RS = game:GetService("ReplicatedStorage")
local M = {}
local saved
local function cfg()
	-- a fresh copy of the pushed module, so it doesn't sit in the require cache
	local src = RS.Shared.AdminAbuse.Config.Source
	return loadstring(src)()
end
function M.on()
	if saved then
		return "already on"
	end
	local C = cfg()
	local L = C.Night.Look.Lighting
	saved = { lighting = {}, parts = {}, cam = workspace.CurrentCamera.CFrame, focus = workspace.CurrentCamera.Focus, fov = workspace.CurrentCamera.FieldOfView, effects = {} }
	for k, v in L do
		saved.lighting[k] = Lighting[k]
		Lighting[k] = v
	end
	saved.lighting.ClockTime = Lighting.ClockTime
	Lighting.ClockTime = C.Night.Clock
	local atm = Lighting:FindFirstChildOfClass("Atmosphere")
	if atm then
		saved.effects.atm = {}
		for k, v in C.Night.Look.Atmosphere do
			saved.effects.atm[k] = atm[k]
			atm[k] = v
		end
	end
	local sky = Lighting:FindFirstChildOfClass("Sky")
	saved.sky = sky
	if sky then
		sky.Parent = nil
	end
	for _, inst in CS:GetTagged("NightLight") do
		if inst:IsA("Light") then
			table.insert(saved.parts, { inst, "Enabled", inst.Enabled })
			inst.Enabled = true
		elseif inst:IsA("BasePart") then
			local night = inst:GetAttribute("NightTransparency") or 0
			table.insert(saved.parts, { inst, "Transparency", inst.Transparency })
			inst.Transparency = night
		end
	end
	return "on: " .. #saved.parts .. " tagged"
end
function M.cam(eye, at, fov)
	local c = workspace.CurrentCamera
	c.CameraType = Enum.CameraType.Scriptable
	c.CFrame = CFrame.lookAt(eye, at)
	c.Focus = CFrame.new(at)
	if fov then
		c.FieldOfView = fov
	end
end
function M.off()
	if not saved then
		return "not on"
	end
	for k, v in saved.lighting do
		Lighting[k] = v
	end
	local atm = Lighting:FindFirstChildOfClass("Atmosphere")
	if atm and saved.effects.atm then
		for k, v in saved.effects.atm do
			atm[k] = v
		end
	end
	if saved.sky then
		saved.sky.Parent = Lighting
	end
	for _, r in saved.parts do
		r[1][r[2]] = r[3]
	end
	local c = workspace.CurrentCamera
	c.CameraType = Enum.CameraType.Fixed
	c.CFrame = saved.cam
	c.Focus = saved.focus
	c.FieldOfView = saved.fov
	saved = nil
	return "off"
end
return M
