--!strict
-- BillboardController (heist copy, TALK agent): smooth world billboards, OPT-IN by the CollectionService tag
-- "WorldBillboard" (user: "any billboard guis used make sure ... they look smooth when moving"). Ported from DONT FART's
-- BillboardController (2026-10-31; originally Dive For Eggs' WorldBillboard + BillboardSmooth).
-- Why: a BillboardGui is drawn flat over the screen; while you walk, drive or turn it snaps from pixel to pixel and a
-- studs-sized one re-fits its text every frame, so letters and outlines jitter. A tagged BillboardGui is drawn IN the
-- 3D world instead: its contents move onto a SurfaceGui on an invisible part that turns to face the camera every frame,
-- so it moves and scales with the world, smoothly.
--   * Sizing: in studs (UDim2 scale) = that size, its contents laid out in scale + TextScaled; in pixels (UDim2 offset)
--     = laid out at its own pixels, drawn 2x supersampled, and as wide in the world as its `StudsWidth` attribute says
--     (else PX_PER_STUD pixels per stud). Either way it shrinks with distance like a real sign.
--   * In the world: walls and models hide it, unless the billboard's own AlwaysOnTop is on (then the board draws over
--     the world, as the talk prompt's does: user, "make it so the open task hud popup keybind is over parts in world
--     since its sometimes getting covered"); its own LightInfluence / Brightness copied over, AlwaysOnTop followed.
--   * Fades over the last FADE_BAND of its MaxDistance (DEFAULT_MAX without one); past it, not drawn.
--   * The BillboardGui stays where it was, empty, as the controller: whoever made it keeps changing Enabled / Adornee /
--     StudsOffset / StudsOffsetWorldSpace / SizeOffset / MaxDistance / Size; children added later move onto the board.
--     They are the same instances, so other scripts' changes and tweens on them still show.
--   * Opt-in only: the game's other billboards are untouched. The tag's added / removed signals also catch tagged
--     billboards that stream in and out (a streamed-back one is a new instance with the tag). Untagging one puts its
--     children back. Left alone even when tagged: one with a GuiButton inside (a board in the world can't be clicked),
--     unless the billboard's attribute `Tappable` is true: then the board takes taps / clicks (its SurfaceGui moves into
--     PlayerGui, Adornee kept: the only place a world surface gets input; its part CanQuery on, which Roblox needs for
--     that), and its buttons work like any GUI button (the input is the GUI's: the camera and the thumbstick skip it).
--     Followed live (the talk prompt's board is tappable on touch only).
-- Bound at Camera + 21: after every camera writer (CameraController +1 ... OnFoot +10, SeatedBodyVisibility +11,
-- TalkController's talk camera +20), so boards never lag a frame behind the camera.
-- API: BillboardController:Content(gui) -> the instance that now holds the billboard's children (nil = not converted):
--      look labels up there, `(BillboardController:Content(gui) or gui):FindFirstChild("Text")`.
local RunService = game:GetService("RunService")
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")

local BillboardController = {}

local TAG = "WorldBillboard"
local PIXELS_PER_STUD_HEIGHT = 40 -- a studs-sized board is laid out at 40 px per stud of height...
local MIN_CANVAS, MAX_CANVAS_HEIGHT = 160, 600 -- ...between these many pixels tall
local MAX_CANVAS = 1024 -- the biggest side a board is laid out at
local MAX_TEXT = 100 -- TextScaled never goes past this: labels are kept at most this tall
local SUPERSAMPLE = 2 -- pixel-sized boards are drawn at twice their pixels
local PX_PER_STUD = 22 -- pixel-sized boards without a StudsWidth: this many of their pixels per stud
local DEFAULT_MAX = 300 -- fade distance for billboards without a MaxDistance
local FADE_BAND = 0.18 -- fade over the last 18 % of the max distance

type Saved = { [Instance]: { [string]: number } }
type Board = {
	part: Part,
	gui: SurfaceGui,
	content: Frame?, -- pixel-sized: the children go in here, laid out at their own pixels
	target: Instance, -- where the children live now
	width: number,
	height: number,
	fit: boolean, -- studs-sized: its TextScaled labels still need checking once laid out
	fade: number, -- 0 = fully visible, 1 = gone
	saved: Saved?, -- original transparencies while fading
	shown: boolean,
	last: CFrame?, -- last CFrame written
	connections: { RBXScriptConnection },
}

local boards: { [BillboardGui]: Board } = {}
local folder: Folder? = nil
local started = false

local FADE_PROPS: { [string]: { string } } = {
	TextLabel = { "TextTransparency", "TextStrokeTransparency", "BackgroundTransparency" },
	TextBox = { "TextTransparency", "TextStrokeTransparency", "BackgroundTransparency" },
	ImageLabel = { "ImageTransparency", "BackgroundTransparency" },
	Frame = { "BackgroundTransparency" },
	UIStroke = { "Transparency" },
}

local function canvasFor(height: number): number
	return math.clamp(height * PIXELS_PER_STUD_HEIGHT, MIN_CANVAS, MAX_CANVAS_HEIGHT)
end

local function inStuds(size: UDim2): boolean
	return size.X.Scale > 0 or size.Y.Scale > 0
end

local function resize(b: Board, width: number, height: number)
	b.width, b.height = math.max(width, 0.01), math.max(height, 0.01)
	b.part.Size = Vector3.new(b.width, b.height, 0.05)
	b.gui.PixelsPerStud = math.min(canvasFor(height) / b.height, MAX_CANVAS / math.max(b.width, b.height))
	b.fit = true
end

-- pixel-sized: a world size from its pixels (StudsWidth, else PX_PER_STUD), laid out at its own pixels x SUPERSAMPLE
local function resizePixels(b: Board, gui: BillboardGui)
	local size = gui.Size
	local w, h = math.max(size.X.Offset, 1), math.max(size.Y.Offset, 1)
	local sw = gui:GetAttribute("StudsWidth")
	local pxPerStud = if type(sw) == "number" and sw > 0 then w / sw else PX_PER_STUD
	b.width, b.height = w / pxPerStud, h / pxPerStud
	b.part.Size = Vector3.new(b.width, b.height, 0.05)
	local ss = math.min(SUPERSAMPLE, MAX_CANVAS / math.max(w, h))
	b.gui.PixelsPerStud = pxPerStud * ss
	local content = b.content :: Frame
	content.Size = UDim2.fromOffset(w, h)
	local scale = content:FindFirstChildOfClass("UIScale")
	if scale then
		scale.Scale = ss
	end
end

-- once laid out: a TextScaled label taller than TextScaled can fill shrinks the whole board's canvas a little
local function fitText(b: Board): boolean
	local tallest = 0
	for _, d in b.gui:GetDescendants() do
		if d:IsA("TextLabel") and d.TextScaled then
			tallest = math.max(tallest, d.AbsoluteSize.Y)
		end
	end
	if tallest <= 0 then
		return false -- (not laid out yet, or nothing scaled)
	end
	if tallest > MAX_TEXT then
		b.gui.PixelsPerStud *= MAX_TEXT / tallest
	end
	return true
end

-- fade --------------------------------------------------------------------------------------------------------------
local function restore(b: Board)
	local saved = b.saved
	if not saved then
		return
	end
	b.saved = nil
	for inst, props in saved do
		if inst.Parent then
			for prop, v in props do
				(inst :: any)[prop] = v
			end
		end
	end
end

local function setFade(b: Board, f: number)
	f = math.floor(f * 20 + 0.5) / 20 -- 5 % steps: no writes every frame
	if f == b.fade then
		return
	end
	b.fade = f
	if f <= 0 then
		restore(b)
		return
	end
	local saved = b.saved
	if not saved then
		saved = {}
		b.saved = saved
	end
	local s = saved :: Saved
	for _, d in b.gui:GetDescendants() do
		local props = FADE_PROPS[d.ClassName]
		if props then
			local orig = s[d]
			if not orig then
				orig = {}
				for _, prop in props do
					orig[prop] = (d :: any)[prop]
				end
				s[d] = orig
			end
			for prop, v in orig do
				(d :: any)[prop] = v + (1 - v) * f
			end
		end
	end
end

-- boards ------------------------------------------------------------------------------------------------------------
local function maxDistance(gui: BillboardGui): number
	local m = gui.MaxDistance
	return if m > 0 and m < math.huge then m else DEFAULT_MAX
end

-- where the billboard is in the world, the way Roblox places it (nil = not drawn)
local function anchorOf(gui: BillboardGui, camCF: CFrame): Vector3?
	if not gui.Enabled then
		return nil
	end
	local a = gui.Adornee or gui.Parent
	local p: Vector3
	if a and a:IsA("Attachment") then
		p = a.WorldPosition
	elseif a and a:IsA("BasePart") then
		p = a.Position
	elseif a and a:IsA("Model") then
		p = a:GetPivot().Position
	else
		return nil
	end
	return p + gui.StudsOffsetWorldSpace + camCF:VectorToWorldSpace(gui.StudsOffset)
end

local function unconvert(gui: BillboardGui)
	local b = boards[gui]
	if not b then
		return
	end
	boards[gui] = nil
	for _, c in b.connections do
		c:Disconnect()
	end
	restore(b)
	-- still alive (only the tag went): its children go back where they were
	if gui.Parent then
		for _, c in b.target:GetChildren() do
			if not (b.content and c:IsA("UIScale") and c.Parent == b.content) then
				c.Parent = gui
			end
		end
	end
	b.gui:Destroy() -- (a tappable board's SurfaceGui lives in PlayerGui, not under its part)
	b.part:Destroy()
end

-- a Tappable billboard's board takes taps: its SurfaceGui in PlayerGui (Adornee = its part), the part CanQuery on
BillboardController.playerGui = nil :: Instance? -- (tests: where a tappable board's SurfaceGui goes)
local function setTappable(b: Board, gui: BillboardGui)
	local on = gui:GetAttribute("Tappable") == true
	local pg: Instance? = BillboardController.playerGui
	if not pg then
		local lp = Players.LocalPlayer
		pg = lp and lp:FindFirstChildOfClass("PlayerGui")
	end
	local parent: Instance = if on and pg then pg else b.part
	b.part.CanQuery = on and pg ~= nil
	if b.gui.Parent ~= parent then
		b.gui.Parent = parent
	end
end

local function convert(gui: BillboardGui)
	if boards[gui] or not gui:IsDescendantOf(game) or not CollectionService:HasTag(gui, TAG) then
		return
	end
	if gui:FindFirstChildWhichIsA("GuiButton", true) and gui:GetAttribute("Tappable") ~= true then
		return -- (a surface in the world can't be clicked like a billboard: unless it's Tappable)
	end
	local part = Instance.new("Part")
	part.Name = gui.Name
	part.Anchored = true
	part.CanCollide, part.CanQuery, part.CanTouch = false, false, false
	part.CastShadow = false
	part.Transparency = 1
	part.TopSurface, part.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	local surface = Instance.new("SurfaceGui")
	surface.Name = gui.Name
	surface.Face = Enum.NormalId.Front
	surface.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	surface.LightInfluence = gui.LightInfluence
	surface.Brightness = gui.Brightness
	surface.AlwaysOnTop = gui.AlwaysOnTop -- (off: in the world, geometry hides it; on: drawn over the world)
	surface.ClipsDescendants = gui.ClipsDescendants
	surface.ZIndexBehavior = gui.ZIndexBehavior
	surface.MaxDistance = math.huge -- (the billboard's own MaxDistance is checked every frame)
	surface.Adornee = part
	surface.Enabled = false -- (until it has a place)
	surface.ResetOnSpawn = false -- (a tappable board's lives in PlayerGui: a respawn mustn't take it)
	surface.Parent = part
	part.Parent = folder

	local b: Board = {
		part = part,
		gui = surface,
		content = nil,
		target = surface,
		width = 1,
		height = 1,
		fit = false,
		fade = 0,
		saved = nil,
		shown = false,
		last = nil,
		connections = {},
	}
	if inStuds(gui.Size) then
		resize(b, gui.Size.X.Scale, gui.Size.Y.Scale)
	else
		local content = Instance.new("Frame")
		content.Name = "Content"
		content.BackgroundTransparency = 1
		content.BorderSizePixel = 0
		local scale = Instance.new("UIScale")
		scale.Scale = SUPERSAMPLE
		scale.Parent = content
		content.Parent = surface
		b.content = content
		b.target = content
		resizePixels(b, gui)
	end
	boards[gui] = b
	for _, c in gui:GetChildren() do
		c.Parent = b.target
	end

	local conns = b.connections
	-- added to the billboard later: onto the board
	table.insert(conns, gui.ChildAdded:Connect(function(c)
		task.defer(function()
			if c.Parent == gui and boards[gui] == b then
				restore(b)
				b.fade = 0
				c.Parent = b.target
			end
		end)
	end))
	table.insert(conns, gui:GetPropertyChangedSignal("Size"):Connect(function()
		local s = gui.Size
		if b.content then
			if not inStuds(s) then
				resizePixels(b, gui)
			end
		elseif inStuds(s) then
			resize(b, s.X.Scale, s.Y.Scale)
		end
	end))
	table.insert(conns, gui:GetPropertyChangedSignal("AlwaysOnTop"):Connect(function()
		surface.AlwaysOnTop = gui.AlwaysOnTop
	end))
	table.insert(conns, gui:GetAttributeChangedSignal("StudsWidth"):Connect(function()
		if b.content then
			resizePixels(b, gui)
		end
	end))
	setTappable(b, gui)
	table.insert(conns, gui:GetAttributeChangedSignal("Tappable"):Connect(function()
		setTappable(b, gui)
	end))
	-- gone (destroyed, or streamed out): so is its board
	table.insert(conns, gui.AncestryChanged:Connect(function()
		if not gui:IsDescendantOf(game) then
			unconvert(gui)
		end
	end))
end

local bulkParts: { BasePart } = {}
local bulkCFrames: { CFrame } = {}

local function step()
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	local camCF = camera.CFrame
	local camPos = camCF.Position
	-- front toward the camera, upright on the screen (flat to it, like a billboard)
	local facing = camCF.Rotation * CFrame.Angles(0, math.pi, 0)
	local right, up = camCF.RightVector, camCF.UpVector
	local n = 0
	for gui, b in boards do
		local p = anchorOf(gui, camCF)
		local fade = 0
		if p then
			local maxD = maxDistance(gui)
			local d = (p - camPos).Magnitude
			if d > maxD then
				p = nil
			else
				local band = maxD * FADE_BAND
				fade = math.clamp((d - (maxD - band)) / band, 0, 1)
			end
		end
		if p then
			local so = gui.SizeOffset
			p += right * (so.X * b.width) + up * (so.Y * b.height)
			local cf = CFrame.new(p) * facing
			if cf ~= b.last then
				b.last = cf
				n += 1
				bulkParts[n] = b.part
				bulkCFrames[n] = cf
			end
			if not b.shown then
				b.shown = true
				b.gui.Enabled = true
			end
			setFade(b, fade)
			if b.fit and fitText(b) then
				b.fit = false
			end
		elseif b.shown then
			b.shown = false
			b.gui.Enabled = false
		end
	end
	if n > 0 then
		for i = #bulkParts, n + 1, -1 do
			bulkParts[i] = nil
			bulkCFrames[i] = nil
		end
		workspace:BulkMoveTo(bulkParts, bulkCFrames, Enum.BulkMoveMode.FireCFrameChanged)
	end
end

function BillboardController:Content(gui: BillboardGui): Instance?
	local b = boards[gui]
	return if b then b.target else nil
end

-- tests: how many boards, how many drawn
function BillboardController.state(): any
	local total, shown = 0, 0
	for _, b in boards do
		total += 1
		if b.shown then
			shown += 1
		end
	end
	return { boards = total, shown = shown }
end

function BillboardController:Init() end

function BillboardController:Start()
	if started then
		return
	end
	started = true
	local f = Instance.new("Folder")
	f.Name = "WorldBillboards"
	f.Parent = workspace
	folder = f
	RunService:BindToRenderStep("WorldBillboards", Enum.RenderPriority.Camera.Value + 21, function()
		local ok, err = pcall(step)
		if not ok then
			warn("[BillboardController]", err)
		end
	end)
	CollectionService:GetInstanceAddedSignal(TAG):Connect(function(inst)
		if inst:IsA("BillboardGui") then
			task.defer(convert, inst) -- (after whatever made it has finished building it)
		end
	end)
	CollectionService:GetInstanceRemovedSignal(TAG):Connect(function(inst)
		if inst:IsA("BillboardGui") then
			unconvert(inst)
		end
	end)
	for _, inst in CollectionService:GetTagged(TAG) do
		if inst:IsA("BillboardGui") then
			task.defer(convert, inst)
		end
	end
end

return BillboardController
