--!strict
-- Shared/ActivityKinds/Holo (contract G2, 2026-11-23): ROADSTER LABS' HOLO RUN, a road in the air that shows only round the
-- cars on it. Its panels (tag HoloTrack: the deck's glass quads and their two lit edge lines, attribute HoloS = how far
-- along the road the piece starts, attribute Activity = the row's id) stand in the place see-through (Transparency 1) and
-- solid for every car all the time; each client shows the pieces near ANY car on it (every player sees every car's
-- stretch), by its own local Transparency. The row's reveal = { ahead, behind } studs along the road from each car.
--   Holo.windows(sList, carS, ahead, behind) -> { [index]: true }   pure: which pieces (by their HoloS) a set of car
--                                             positions along the road shows
--   Holo.nearestS(pieces, pos, reach) -> s?   how far along the road a car is (the nearest piece within reach), nil off it
--   Holo.new(rows) -> state ; Holo.update(state, cars: { Vector3 }, dt)   the client's driver (ActivityController): pieces
--                                             come from the tag (added / removed as they stream), fade in and out
local CollectionService = game:GetService("CollectionService")

local Holo = {}

Holo.TAG = "HoloTrack"
Holo.Show = { Glass = 0.4, Edge = 0 } -- Transparency of a shown piece (the deck's glass, the lit edge lines)
Holo.Fade = 6 -- Transparency per second toward the target
Holo.Reach = 40 -- a car farther than this from every piece is not on the road

function Holo.windows(sList: { number }, carS: { number }, ahead: number, behind: number): { [number]: boolean }
	local out = {}
	for i, s in sList do
		for _, c in carS do
			if s >= c - behind and s <= c + ahead then
				out[i] = true
				break
			end
		end
	end
	return out
end

type Piece = { part: BasePart, s: number, show: number, cur: number }

function Holo.nearestS(pieces: { Piece }, pos: Vector3, reach: number): number?
	local best, bs = reach * reach, nil
	for _, pc in pieces do
		local p = pc.part.Position
		local dx, dy, dz = p.X - pos.X, p.Y - pos.Y, p.Z - pos.Z
		local d2 = dx * dx + dy * dy + dz * dz
		if d2 < best then
			best, bs = d2, pc.s
		end
	end
	return bs
end

export type State = { byId: { [string]: { Piece } }, index: { [BasePart]: string }, rows: { [string]: any }, conns: { RBXScriptConnection } }

function Holo.new(rows: { [string]: any }): State
	local st: State = { byId = {}, index = {}, rows = rows, conns = {} }
	local function add(inst: Instance)
		if not inst:IsA("BasePart") then
			return
		end
		local id = inst:GetAttribute("Activity")
		local s = inst:GetAttribute("HoloS")
		if type(id) ~= "string" or type(s) ~= "number" or st.index[inst] then
			return
		end
		local list = st.byId[id]
		if not list then
			list = {}
			st.byId[id] = list
		end
		local show = if inst.Material == Enum.Material.Neon then Holo.Show.Edge else Holo.Show.Glass
		table.insert(list, { part = inst, s = s, show = show, cur = inst.Transparency })
		st.index[inst] = id
	end
	local function remove(inst: Instance)
		local id = st.index[inst :: any]
		if not id then
			return
		end
		st.index[inst :: any] = nil
		local list = st.byId[id]
		for i = #list, 1, -1 do
			if list[i].part == inst then
				table.remove(list, i)
			end
		end
	end
	for _, inst in CollectionService:GetTagged(Holo.TAG) do
		add(inst)
	end
	table.insert(st.conns, CollectionService:GetInstanceAddedSignal(Holo.TAG):Connect(add))
	table.insert(st.conns, CollectionService:GetInstanceRemovedSignal(Holo.TAG):Connect(remove))
	return st
end

-- every frame (or a few times a second): cars = every car's chassis position near the labs
function Holo.update(st: State, cars: { Vector3 }, dt: number)
	for id, list in st.byId do
		local row = st.rows[id]
		local rv = row and row.reveal or { ahead = 110, behind = 40 }
		local carS = {}
		for _, pos in cars do
			local s = Holo.nearestS(list, pos, Holo.Reach)
			if s then
				table.insert(carS, s)
			end
		end
		local k = Holo.Fade * dt
		for _, pc in list do
			local want = 1
			for _, c in carS do
				if pc.s >= c - rv.behind and pc.s <= c + rv.ahead then
					want = pc.show
					break
				end
			end
			if pc.cur ~= want then
				pc.cur = if pc.cur < want then math.min(want, pc.cur + k) else math.max(want, pc.cur - k)
				pc.part.Transparency = pc.cur
			end
		end
	end
end

function Holo.stop(st: State)
	for _, c in st.conns do
		c:Disconnect()
	end
	table.clear(st.conns)
end

return Holo
