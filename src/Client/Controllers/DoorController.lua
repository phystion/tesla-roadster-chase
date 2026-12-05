--!strict
--[[
	DoorController: doors that swing open as someone walks up to them (2026-11-21, user: "make door swing open when you get
	close to it for all doors that are supposed to open"). Every number is Shared/DoorConfig's; what a door must be is in its
	header (a Model tagged DoorConfig.Tag: anchored parts that collide with nothing, pivot = the upright hinge line, LookVector
	= the door's normal, the leaf along the pivot's +X or -X, first seen closed).

	Drawn here, for this client only (nothing is replicated; the server's doors stay shut, so every client swings its own):
	  * a door opens when anyone on foot (every player's character: alive, not in a seat) is within Near of its leaf's middle,
	    measured level and within Height up or down, and closes once nobody is within Far;
	  * it swings AWAY from the one who opened it: side = +1 when they stood on the pivot's +Z side, -1 on its -Z side;
	    leaf = +1 / -1 for a leaf along +X / -X; open pose = closed * CFrame.Angles(0, side * leaf * Angle, 0) (a turn by
	    +theta about Y carries +X toward -Z). The side is fixed when it starts to open and kept until it is shut again;
	  * a door with a WAY (its kind's row `Way` in DoorConfig.Kinds, or its attribute SwingWay: +1 / -1) never asks where
	    its opener stood: side = its way, every time. The bank's vault door (kind "Vault", way -1) so swings into the lobby
	    for someone in the lobby and for someone coming back out of the hall alike;
	  * the swing is plain math on the frame step (eased in and out over Time s): `model:PivotTo`, only while it moves. A
	    door's `Ease` (its kind's, or SwingEase; 1 for a plain door) is a power on the eased share: a heavy door is slower
	    to get moving and seats softly;
	  * a door's numbers are DoorConfig.read(model): its own Swing* attributes, then its kind's row, then the defaults.
	It never touches CanCollide / CanQuery / CanTouch, uses no physics and no tweens. Doors come and go with streaming
	(CollectionService added / removed); a door destroyed mid-swing is dropped; a part that streams into an open door is put
	where the open door has it. No work at all while the camera is further than Active from every door; a door further than
	that from the camera is not checked or moved (it carries on when the camera comes back).
	API (tests): DoorController.debug() -> { { name, model, open (0..1), side, way, kind } }.
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local DoorConfig = require(Shared:WaitForChild("DoorConfig"))

local DoorController = {}

type Door = {
	model: Model,
	closed: CFrame, -- the pivot as first seen
	mid: Vector3, -- the leaf's middle, closed (world)
	leaf: number, -- +1: the leaf lies along the pivot's +X; -1: along -X
	measured: boolean, -- false until the model has a part
	angle: number, -- radians
	near: number,
	far: number,
	time: number,
	way: number, -- +1 / -1: it only ever opens with that side; 0: away from whoever opened it
	ease: number, -- the eased share to this power (1 = plain)
	kind: string?, -- its DoorConfig.Kinds row's name, if it has one
	open: number, -- 0 shut .. 1 open
	target: number, -- 0 or 1
	side: number, -- +1 / -1, fixed while not shut
	live: boolean, -- within Active of the camera at the last check
	conns: { RBXScriptConnection },
}

local doors: { [Instance]: Door } = {}
local moving: { [Door]: boolean } = {}
local roots: { Vector3 } = {}
local active = false
local acc = 0

local function ease(x: number, power: number): number
	local s = 0.5 - 0.5 * math.cos(math.pi * x)
	if power == 1 then
		return s -- (a plain door: exactly the swing it always had)
	end
	return s ^ power
end

local function pose(door: Door): CFrame
	return door.closed * CFrame.Angles(0, door.side * door.leaf * door.angle * ease(door.open, door.ease), 0)
end

-- the leaf's side and middle, from the parts there are (called only while the door is shut)
local function measure(door: Door)
	if not door.model:FindFirstChildWhichIsA("BasePart", true) then
		door.measured = false
		return
	end
	local box = door.model:GetBoundingBox()
	local p = door.closed:PointToObjectSpace(box.Position)
	door.leaf = if p.X < 0 then -1 else 1
	door.mid = box.Position
	door.measured = true
end

local function remove(inst: Instance)
	local door = doors[inst]
	if not door then
		return
	end
	doors[inst] = nil
	moving[door] = nil
	for _, c in door.conns do
		c:Disconnect()
	end
	-- untagged but still in the world: put it back shut (a destroyed one is simply let go)
	if door.open > 0 and inst.Parent ~= nil then
		pcall(function()
			door.model:PivotTo(door.closed)
		end)
	end
end

local function add(inst: Instance)
	if doors[inst] or not inst:IsA("Model") or not inst:IsDescendantOf(workspace) then
		return
	end
	local m = inst :: Model
	local closed = m:GetPivot()
	local swing = DoorConfig.read(m)
	local door: Door = {
		model = m,
		closed = closed,
		mid = closed.Position,
		leaf = 1,
		measured = false,
		angle = math.rad(swing.angle),
		near = swing.near,
		far = swing.far,
		time = swing.time,
		way = swing.way,
		ease = swing.ease,
		kind = swing.kind,
		open = 0,
		target = 0,
		side = if swing.way ~= 0 then swing.way else 1,
		live = false,
		conns = {},
	}
	doors[m] = door
	measure(door)
	door.conns[1] = m.DescendantAdded:Connect(function(d: Instance)
		if not d:IsA("BasePart") then
			return
		end
		if door.open == 0 then
			measure(door)
		else
			-- streamed in at the shut pose while this client has the door open: carry it along
			local part = d :: BasePart
			part.CFrame = pose(door) * door.closed:ToObjectSpace(part.CFrame)
		end
	end)
end

-- everyone on foot: their roots (reused list)
local function gather()
	table.clear(roots)
	for _, p in Players:GetPlayers() do
		local char = p.Character
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		local root = char and char:FindFirstChild("HumanoidRootPart")
		if hum and hum.Health > 0 and not hum.SeatPart and root and root:IsA("BasePart") then
			roots[#roots + 1] = root.Position
		end
	end
end

local function check()
	local cam = workspace.CurrentCamera
	if not cam then
		active = false
		return
	end
	local at = cam.CFrame.Position
	local reach2 = DoorConfig.Active * DoorConfig.Active
	active = false
	for _, door in doors do
		local v = door.mid - at
		door.live = v:Dot(v) < reach2
		active = active or door.live
	end
	if not active then
		return
	end
	gather()
	local tall = DoorConfig.Height
	for _, door in doors do
		if not door.live or not door.measured then
			continue
		end
		local mid = door.mid
		local best, bestAt = math.huge, nil :: Vector3?
		for _, r in roots do
			if math.abs(r.Y - mid.Y) <= tall then
				local dx, dz = r.X - mid.X, r.Z - mid.Z
				local d2 = dx * dx + dz * dz
				if d2 < best then
					best, bestAt = d2, r
				end
			end
		end
		if door.target == 0 then
			if bestAt and best <= door.near * door.near then
				if door.open == 0 then
					if door.way ~= 0 then
						door.side = door.way -- (a one-way door: the same side whoever comes)
					else
						door.side = if door.closed:PointToObjectSpace(bestAt).Z > 0 then 1 else -1
					end
				end
				door.target = 1
				moving[door] = true
			end
		elseif not bestAt or best > door.far * door.far then
			door.target = 0
			moving[door] = true
		end
	end
end

local function step(dt: number)
	acc += dt
	if acc >= DoorConfig.Check then
		acc = 0
		check()
	end
	if not active or next(moving) == nil then
		return
	end
	for door in moving do
		if not door.live then
			continue
		end
		local m = door.model
		if m.Parent == nil then
			moving[door] = nil
			continue
		end
		local o = door.open
		if door.target > o then
			o = math.min(1, o + dt / door.time)
		else
			o = math.max(0, o - dt / door.time)
		end
		door.open = o
		if o == door.target then
			moving[door] = nil
		end
		m:PivotTo(pose(door))
		if o == 0 then
			measure(door) -- (shut again: parts that came in meanwhile now count)
		end
	end
end

function DoorController.debug(): { any }
	local out = {}
	for _, door in doors do
		out[#out + 1] = { name = door.model.Name, model = door.model, open = door.open, side = door.side, way = door.way, kind = door.kind }
	end
	return out
end

function DoorController:Init() end

function DoorController:Start()
	local tag = DoorConfig.Tag
	CollectionService:GetInstanceAddedSignal(tag):Connect(add)
	CollectionService:GetInstanceRemovedSignal(tag):Connect(remove)
	for _, inst in CollectionService:GetTagged(tag) do
		add(inst)
	end
	RunService.RenderStepped:Connect(step)
end

return DoorController
