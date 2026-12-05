--!strict
--[[
	SafeZone (2026-10-21, user: "make the spawn parking lot the player spawns in a safezone").
	Config + geometry for the safe zones (server and client read the same data).

	Inside a zone:
	  - no car hits or ragdolls you (PedHitController + RagdollService)
	  - the police work as anywhere else (2026-11-01, user: "make the safe zone not disable police"):
	    a chase starts, carries on and pays in here, and you can be pulled over and arrested here.
	    With StopsPolice = true (as until then):
	      - no chase starts (ChaseService:startChase waits until you leave)
	      - nobody is pulled over, cuffed or busted (ArrestService)
	      - an active chase: ChaseInZone = "End" ends it (no reward, no fine, the cops drive off,
	        PoliceMode back to NO POLICE); "Wait" pauses it (no pot, no pull-over) while the cops wait
	        EdgeMargin studs outside the edge (PoliceService)
	Traffic and patrols never enter the Home lot: no road edge crosses it. Cops never spawn or land in
	it, and a cruiser driving off after a chase fades away in it (PoliceService).

	Each zone is a box taken from a real map part (`part` = path under workspace), with
	`fallback` numbers (the same part's bounds) for clients that have not streamed it in.
	Add a lot by adding a row to Zones.

	API
	  SafeZone.at(pos) -> string?               zone name at a world point, or nil
	  SafeZone.stopsPolice(pos) -> string?      the same, but only while the zones stop the police
	                                            (StopsPolice); the chase / arrest / police code asks this
	  SafeZone.edgePoint(name, from, margin?) -> Vector3?
	                                            ground point `margin` studs outside the zone's
	                                            edge, nearest to `from`
	Server publishes player attribute SafeZone = name while the player (car or on foot) is inside.
]]

local SafeZone = {}

SafeZone.Config = {
	StopsPolice = false, -- (true until 2026-11-01; see above)
	ChaseInZone = "End", -- with StopsPolice: "End" | "Wait" (see above)
	EdgeMargin = 14, -- "Wait": cops stop this far outside the edge
	Zones = {
		{
			name = "Home",
			part = { "Map", "Home", "HomeLot", "LotSurface" },
			-- LotSurface bounds (2026-10-21): 122 x 150, unrotated, X -142..-20, Z 445..595
			fallback = { center = Vector3.new(-81, -0.14, 520), size = Vector3.new(122, 1, 150) },
			pad = 0, -- extra studs around the footprint
			below = 10, -- studs below the lot surface still inside
			above = 40, -- studs above it (flying low over the lot counts)
		},
	},
}

type Box = { cf: CFrame, half: Vector3, below: number, above: number, z: any }

local boxes: { [string]: Box } = {}
local partOf: { [string]: BasePart } = {}
local lookAt: { [string]: number } = {}

local function resolve(z: any): Box
	local part = partOf[z.name]
	if (not part or not part.Parent) and os.clock() - (lookAt[z.name] or -math.huge) > 1 then
		lookAt[z.name] = os.clock()
		local cur: Instance? = workspace
		for _, n in z.part do
			cur = cur and cur:FindFirstChild(n)
		end
		part = if cur and cur:IsA("BasePart") then cur else nil
		partOf[z.name] = part :: any
		boxes[z.name] = nil
	end
	local b = boxes[z.name]
	if b then
		return b
	end
	local cf, size
	if part and part.Parent then
		cf, size = part.CFrame, part.Size
	else
		cf, size = CFrame.new(z.fallback.center), z.fallback.size
	end
	local top = size.Y / 2
	b = {
		cf = cf,
		half = Vector3.new(size.X / 2 + (z.pad or 0), top, size.Z / 2 + (z.pad or 0)),
		below = top + (z.below or 10),
		above = top + (z.above or 40),
		z = z,
	}
	boxes[z.name] = b
	return b
end

function SafeZone.at(pos: Vector3): string?
	for _, z in SafeZone.Config.Zones do
		local b = resolve(z)
		local q = b.cf:PointToObjectSpace(pos)
		if math.abs(q.X) <= b.half.X and math.abs(q.Z) <= b.half.Z and q.Y >= -b.below and q.Y <= b.above then
			return z.name
		end
	end
	return nil
end

function SafeZone.stopsPolice(pos: Vector3): string?
	if not SafeZone.Config.StopsPolice then
		return nil
	end
	return SafeZone.at(pos)
end

function SafeZone.edgePoint(name: string, from: Vector3, margin: number?): Vector3?
	for _, z in SafeZone.Config.Zones do
		if z.name == name then
			local b = resolve(z)
			local m = margin or SafeZone.Config.EdgeMargin
			local q = b.cf:PointToObjectSpace(from)
			local hx, hz = b.half.X, b.half.Z
			local x, zz = q.X, q.Z
			if math.abs(x) <= hx and math.abs(zz) <= hz then
				-- inside: out through the nearest side
				if hx - math.abs(x) < hz - math.abs(zz) then
					x = (if x >= 0 then 1 else -1) * (hx + m)
				else
					zz = (if zz >= 0 then 1 else -1) * (hz + m)
				end
			else
				local cx, cz = math.clamp(x, -hx, hx), math.clamp(zz, -hz, hz)
				local dx, dz = x - cx, zz - cz
				local d = math.sqrt(dx * dx + dz * dz)
				x, zz = cx + dx / d * m, cz + dz / d * m
			end
			return b.cf:PointToWorldSpace(Vector3.new(x, b.half.Y, zz))
		end
	end
	return nil
end

return SafeZone
