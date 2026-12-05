--!strict
-- BillboardController: BillboardGuis are drawn flat over the screen and snap
-- from pixel to pixel while the camera moves, so their text and outlines jitter.
-- This redraws every Workspace BillboardGui on an invisible camera-facing part
-- (a SurfaceGui is rendered like the rest of the world, so it moves smoothly).
-- The original BillboardGui stays as the controller: Enabled, Adornee, offsets,
-- MaxDistance and Size are still read from it every frame, so server-side
-- changes keep working. Opt out with the NoSmooth attribute.

local RunService = game:GetService("RunService")

local BillboardController = {}

type Board = { bb: BillboardGui, part: Part, sg: SurfaceGui, worldSized: boolean }

local boards: { [BillboardGui]: Board } = {}
local folder: Folder

local SUPERSAMPLE = 2

local function adorneePosition(bb: BillboardGui): Vector3?
	local a = bb.Adornee or bb.Parent
	if not a then
		return nil
	end
	if a:IsA("BasePart") then
		return a.Position
	elseif a:IsA("Attachment") then
		return a.WorldPosition
	elseif a:IsA("Model") then
		return a:GetPivot().Position
	end
	return nil
end

local function hasButtons(bb: BillboardGui): boolean
	for _, d in bb:GetDescendants() do
		if d:IsA("GuiButton") or d:IsA("TextBox") then
			return true
		end
	end
	return false
end

local function convert(bb: BillboardGui)
	if boards[bb] or bb:GetAttribute("NoSmooth") or hasButtons(bb) then
		return
	end
	if not bb:IsDescendantOf(workspace) then
		return
	end
	local part = Instance.new("Part")
	part.Name = "Board_" .. bb.Name
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Transparency = 1
	part.Size = Vector3.new(1, 1, 0.05)
	part.Parent = folder
	local sg = Instance.new("SurfaceGui")
	sg.Name = bb.Name
	sg.Face = Enum.NormalId.Front
	sg.AlwaysOnTop = bb.AlwaysOnTop
	sg.LightInfluence = bb.LightInfluence
	sg.Brightness = bb.Brightness
	sg.ZIndexBehavior = bb.ZIndexBehavior
	sg.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
	sg.Adornee = part
	sg.Parent = folder
	for _, child in bb:GetChildren() do
		child.Parent = sg
	end
	local worldSized = bb.Size.X.Offset == 0 and bb.Size.Y.Offset == 0
	boards[bb] = { bb = bb, part = part, sg = sg, worldSized = worldSized }
	bb.AncestryChanged:Connect(function()
		if not bb:IsDescendantOf(game) then
			local b = boards[bb]
			if b then
				b.part:Destroy()
				b.sg:Destroy()
				boards[bb] = nil
			end
		end
	end)
end

local function update()
	local cam = workspace.CurrentCamera
	if not cam then
		return
	end
	local camCF = cam.CFrame
	local camPos = camCF.Position
	local viewport = cam.ViewportSize
	local tanHalf = math.tan(math.rad(cam.FieldOfView) / 2)
	for bb, b in boards do
		local base = adorneePosition(bb)
		local on = bb.Enabled and base ~= nil
		if on then
			local pos = (base :: Vector3) + bb.StudsOffsetWorldSpace
			pos += camCF.RightVector * bb.StudsOffset.X + camCF.UpVector * bb.StudsOffset.Y + camCF.LookVector * -bb.StudsOffset.Z
			local dist = (pos - camPos).Magnitude
			if dist > bb.MaxDistance then
				on = false
			else
				local w, h, px, py
				if b.worldSized then
					w, h = bb.Size.X.Scale, bb.Size.Y.Scale
					-- canvas resolution: keep TextScaled text at most ~100px tall but sharp
					local ppStud = math.clamp(110 / math.max(h, 0.1), 8, 60)
					px, py = math.floor(w * ppStud), math.floor(h * ppStud)
				else
					local studsPerPixel = (2 * dist * tanHalf) / math.max(viewport.Y, 1)
					w, h = bb.Size.X.Offset * studsPerPixel, bb.Size.Y.Offset * studsPerPixel
					px, py = bb.Size.X.Offset * SUPERSAMPLE, bb.Size.Y.Offset * SUPERSAMPLE
				end
				b.part.Size = Vector3.new(math.max(w, 0.05), math.max(h, 0.05), 0.05)
				b.part.CFrame = CFrame.lookAt(pos, pos + (camPos - pos), camCF.UpVector)
				if b.sg.CanvasSize.X ~= px or b.sg.CanvasSize.Y ~= py then
					b.sg.CanvasSize = Vector2.new(px, py)
				end
			end
		end
		b.sg.Enabled = on
	end
end

function BillboardController:Init() end

function BillboardController:Start()
	folder = Instance.new("Folder")
	folder.Name = "SmoothBillboards"
	folder.Parent = workspace.CurrentCamera
	for _, d in workspace:GetDescendants() do
		if d:IsA("BillboardGui") then
			convert(d)
		end
	end
	workspace.DescendantAdded:Connect(function(d)
		if d:IsA("BillboardGui") then
			task.defer(convert, d)
		end
	end)
	RunService:BindToRenderStep("SmoothBillboards", Enum.RenderPriority.Camera.Value + 2, update)
end

return BillboardController
