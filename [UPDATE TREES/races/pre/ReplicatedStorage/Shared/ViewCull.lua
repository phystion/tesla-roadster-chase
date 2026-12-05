--!strict
--[[
	ViewCull (client presentation helper, 2026-10-24 perf pass; user: "on mobile and lower end
	devices its around 20 fps"): could a sphere show in the main camera's view this frame?

	Visual-only movers (TrafficController's cars, PoliceController's bodies) skip their per-frame
	part moves while they are out of view. Moving a part costs the engine a render update whether
	or not anyone sees it, and most of these cars are behind or beside the camera, so this keeps
	the picture identical and drops most of the work.

	  local view = ViewCull.frame()             -- once per frame, after the cameras moved (the
	                                            -- camera writers are bound at Camera+1..+3)
	  if ViewCull.visible(view, pos, radius) then ... end

	radius = the object's own bounding radius + ViewCull.MARGIN (its shadow and light spill and a
	camera shake that lands after the test). Anything within NEAR studs of the camera always counts
	as visible. A caller tests both where the object really is and where its parts were last put,
	so a held body never shows in the wrong place. With no camera, frame() is nil and visible(nil,
	...) is always true.
	ViewCull.always = true makes everything count as visible: CockpitScreenController sets it while
	a live rear-view mirror (real clones of the cars behind you) is on screen.
]]

local ViewCull = {}

ViewCull.MARGIN = 24 -- studs added to every radius: shadow length, light spill, shake
ViewCull.NEAR = 60 -- always visible this close to the camera
ViewCull.always = false

export type View = {
	cf: CFrame,
	pos: Vector3,
	tanH: number,
	tanV: number,
	secH: number,
	secV: number,
}

function ViewCull.frame(): View?
	local cam = workspace.CurrentCamera
	if not cam then
		return nil
	end
	local size = cam.ViewportSize
	local aspect = if size.Y > 0 then size.X / size.Y else 16 / 9
	local tanV = math.tan(math.rad(cam.FieldOfView) / 2)
	local tanH = tanV * aspect
	local cf = cam.CFrame
	return {
		cf = cf,
		pos = cf.Position,
		tanH = tanH,
		tanV = tanV,
		secH = math.sqrt(1 + tanH * tanH),
		secV = math.sqrt(1 + tanV * tanV),
	}
end

function ViewCull.visible(view: View?, pos: Vector3, radius: number): boolean
	if not view or ViewCull.always then
		return true
	end
	local d = pos - view.pos
	if d:Dot(d) < ViewCull.NEAR * ViewCull.NEAR then
		return true
	end
	local rel = view.cf:PointToObjectSpace(pos)
	local depth = -rel.Z
	if depth < -radius then
		return false
	end
	if math.abs(rel.X) - depth * view.tanH > radius * view.secH then
		return false
	end
	if math.abs(rel.Y) - depth * view.tanV > radius * view.secV then
		return false
	end
	return true
end

return ViewCull
