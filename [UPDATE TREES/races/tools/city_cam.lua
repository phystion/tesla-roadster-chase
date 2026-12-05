-- city agent: points the races.rbxl EDIT camera for a screenshot and puts it back exactly (CFrame, Focus, CameraType,
-- FieldOfView). The first call saves the camera in _G.__cityCamSave; { restore = true } puts it back and clears it.
--   P({ eye = Vector3, target = Vector3, fov = 40 })  /  P({ restore = true })
return function(opts: any)
	local cam = workspace.CurrentCamera
	if opts.restore then
		local s = _G.__cityCamSave
		if not s then
			return "nothing saved"
		end
		cam.CameraType = s.type
		cam.FieldOfView = s.fov
		cam.Focus = s.focus
		cam.CFrame = s.cf
		_G.__cityCamSave = nil
		return string.format("camera restored: %s at (%.0f, %.0f, %.0f) fov %.0f", tostring(s.type), s.cf.X, s.cf.Y, s.cf.Z, s.fov)
	end
	if not _G.__cityCamSave then
		_G.__cityCamSave = { type = cam.CameraType, fov = cam.FieldOfView, focus = cam.Focus, cf = cam.CFrame }
	end
	cam.CameraType = Enum.CameraType.Fixed
	cam.FieldOfView = opts.fov or 40
	cam.Focus = CFrame.new(opts.target)
	local up = if math.abs((opts.target - opts.eye).Unit.Y) > 0.98 then Vector3.new(0, 0, -1) else Vector3.yAxis
	cam.CFrame = CFrame.lookAt(opts.eye, opts.target, up)
	return "camera set"
end
