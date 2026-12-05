-- world_data.lua (heist copy, WORLD agent): everything build_world.lua builds, as data.
-- Returns function(ctx): ctx.add(item) per part / prop / map change, ctx.group(name, info) per group,
-- ctx.course(id, info) registers a course's pads and hops for the reach sim (tools/world_reach.lua).
-- ctx.Places = Shared.Missions.Places (spots are read from it, so a spot moved there moves its dressing).
--
-- Items:  { kind = "part", id, group, class?, shape?, cf, size, color, material, transparency?, collide?, query?,
--           shadow?, light?, decal? ({ texture, face?, color?, transparency? }: one Decal child), name?, parent? (a
--           model path from workspace to build it in instead of the group) }
--         { kind = "prop", id, group, name (ServerStorage.ToolboxProps child), cf (floor point under its bottom
--           centre, turned to face cf.LookVector), rot? (turns the source so its front faces -Z), scale?, collide? }
--         { kind = "mod", id, group, path (parent, from workspace), name, near (where it was), set = { Prop = value } }
-- Style (DESIGN / CLAUDE.md "Direction change"): the dark modern city: dark concrete / asphalt decks, a cool cyan
-- band under every sky deck's edge and white edge lines on top, SmoothPlastic bright colours, never Neon.
-- Original geometry of the shops is written out here (read from the map 2026-11-06), so a re-run computes the same
-- rooms after the bodies were changed.

return function(ctx)
	local V3, CF = Vector3.new, CFrame.new
	local rgb = Color3.fromRGB
	local M = Enum.Material
	local add, Places = ctx.add, ctx.Places

	local C = {
		deck = rgb(46, 50, 57), -- sky deck concrete
		road = rgb(36, 39, 44), -- asphalt strips
		accent = rgb(95, 227, 255), -- UIKit cyan
		line = rgb(236, 240, 245),
		metal = rgb(42, 46, 52),
		steel = rgb(70, 76, 84),
		wood = rgb(120, 92, 66),
		woodDark = rgb(84, 64, 46),
		floorTile = rgb(196, 192, 184),
		floorDark = rgb(58, 60, 64),
		panel = rgb(242, 244, 246),
		padRed = rgb(214, 60, 64),
	}

	local function item(kind: string, id: string, group: string, t: any): any
		t.kind = kind
		t.id = id
		t.group = group
		add(t)
		return t
	end

	local function part(id: string, group: string, t: any): any
		return item("part", id, group, t)
	end

	local function prop(id: string, group: string, name: string, cf: CFrame, extra: any?): any
		local t = extra or {}
		t.name = name
		t.cf = cf
		return item("prop", id, group, t)
	end

	-- feet-level frame at p looking level toward (tx, tz)
	local function face(p: Vector3, tx: number, tz: number): CFrame
		return CFrame.lookAt(p, V3(tx, p.Y, tz))
	end

	local function yaw(x: number, y: number, z: number, deg: number): CFrame
		return CF(x, y, z) * CFrame.Angles(0, math.rad(deg), 0)
	end

	-- prop turns found from the lineup (each source model's front turned to -Z, standing up)
	local ROT = {
		ToolChest = CFrame.identity,
		CafeCounter = CFrame.identity,
		FishStall = CFrame.identity,
		FishCrates = CFrame.identity,
		ClubDoor = CFrame.Angles(0, math.rad(90), 0), -- the source frame stands across X
		VelvetRope = CFrame.Angles(math.rad(90), 0, 0), -- the source lies on its side (posts along -Z)
		ValetPodium = CFrame.Angles(0, math.pi, 0), -- its open (reader's) side was its -Z
		ReceptionDesk = CFrame.identity,
		FrontDesk = CFrame.identity,
		GlassPodium = CFrame.identity, -- the reading plate slopes down to +Z (the speaker's side): its front is -Z
		Easel = CFrame.identity,
		Workbench = CFrame.Angles(0, math.pi, 0), -- drawers were on its +Z
		TrafficCone = CFrame.identity,
		-- (2026-11-07, main's asset audit: FishCrates' and VelvetRope's mesh and texture are private to their creators, "User
		-- is not authorized to access Asset", so they drew nothing; these two are all Parts, nothing to fetch)
		FishCrateWood = CFrame.identity, -- 2721543869 "fish crate" (coolspaceman800): upright, its long side along X
		VelvetRopeBrass = CFrame.Angles(0, math.rad(90), 0), -- 4607514855 "Velvet Rope" (JackTheOfficeWorker): upright, the rope along Z
	}
	local function dress(id: string, group: string, name: string, cf: CFrame, extra: any?): any
		local t = extra or {}
		t.rot = t.rot or ROT[name]
		return prop(id, group, name, cf, t)
	end

	--------------------------------------------------------------------------------------------------------------
	-- sky deck recipe: top = frame on the TOP surface's centre (yaw only), w along its X, l along its Z
	--   body (driven on: CanCollide + CanQuery, the wheels' rays and FLY's height ray hit it; casts a shadow so a
	--   player under it sees where it is), a cyan band just under the top edge (0.2 proud all round), white lines
	--   0.06 proud along the four edges (CanCollide / CanQuery off: tyres roll on the body). 6 parts.
	-- (2026-11-07, climbs agent; user: "Make it so you can climb on side of platforms") o.ride = { right, left, back,
	--   front = true }: those sides of the body can be wall-ridden like a building's (AChassis/WallRide: CollectionService
	--   "RideWall" + attribute RideFaces). A car driving into one at speed, or jumping / flying into it (a hop that comes
	--   up short), rolls onto it and climbs onto the top. The faces are the body's own box, exact, in its frame (WallFaces'
	--   format: a side's base-line centre 1 out from it (BuildingRide.StandOff), its outward normal, half width, height =
	--   the thickness, gap 0, low = under 22 tall); RideFacesFixed tells build/map/ridewalls.lua to keep them as they are.
	--   Sides: right = +X, left = -X, back = +Z (behind the way on), front = -Z (the way on).
	--------------------------------------------------------------------------------------------------------------
	local HS = game:GetService("HttpService")
	local function rideFaces(w: number, T: number, l: number, sides: any): string
		local f = {}
		local function side(cx: number, cz: number, nx: number, nz: number, hw: number)
			table.insert(f, { cx, -T / 2, cz, nx, 0, nz, hw, T, 0, if T < 22 then 1 else 0 })
		end
		if sides.right then
			side(w / 2 + 1, 0, 1, 0, l / 2)
		end
		if sides.left then
			side(-(w / 2 + 1), 0, -1, 0, l / 2)
		end
		if sides.back then
			side(0, l / 2 + 1, 0, 1, w / 2)
		end
		if sides.front then
			side(0, -(l / 2 + 1), 0, -1, w / 2)
		end
		return HS:JSONEncode({ v = 1, f = f })
	end

	local function deck(id: string, group: string, top: CFrame, w: number, l: number, o: any?): { any }
		o = o or {}
		local T = o.thick or 3
		local out = {}
		table.insert(out, part(id .. ".body", group, {
			name = o.name or "Deck", cf = top * CF(0, -T / 2, 0), size = V3(w, T, l),
			color = o.color or C.deck, material = o.material or M.Concrete, shadow = o.shadow ~= false,
			tags = if o.ride then { "RideWall" } else nil,
			attrs = if o.ride then { RideFaces = rideFaces(w, T, l, o.ride), RideFacesFixed = true } else nil,
		}))
		if o.rim ~= false then
			table.insert(out, part(id .. ".rim", group, {
				name = "Rim", cf = top * CF(0, -0.75, 0), size = V3(w + 0.4, 0.9, l + 0.4),
				color = o.rimColor or C.accent, material = M.SmoothPlastic, collide = false, query = false,
			}))
		end
		if o.lines ~= false then
			local lw, inset, h = 0.8, 0.3, 0.06
			local x = w / 2 - inset - lw / 2
			local z = l / 2 - inset - lw / 2
			local longL = l - 2 * inset
			local shortL = w - 2 * inset - 2 * lw
			for i, s in { -1, 1 } do
				table.insert(out, part(id .. ".lineX" .. i, group, {
					name = "EdgeLine", cf = top * CF(s * x, h / 2, 0), size = V3(lw, h, longL),
					color = C.line, material = M.SmoothPlastic, collide = false, query = false,
				}))
				table.insert(out, part(id .. ".lineZ" .. i, group, {
					name = "EdgeLine", cf = top * CF(0, h / 2, s * z), size = V3(shortL, h, lw),
					color = C.line, material = M.SmoothPlastic, collide = false, query = false,
				}))
			end
		end
		return out
	end

	-- a ramp rising from foot (on the ground) to the top of a deck along dir (flat unit), width w
	local function ramp(id: string, group: string, foot: Vector3, top: Vector3, w: number)
		local d = Vector3.new(top.X - foot.X, 0, top.Z - foot.Z)
		local len = d.Magnitude
		local rise = top.Y - foot.Y
		local centre = Vector3.new((foot.X + top.X) / 2, foot.Y + rise / 2, (foot.Z + top.Z) / 2)
		-- WedgePart: low at its -Z end, high at +Z: +Z points along d (LookVector = -d)
		part(id .. ".wedge", group, {
			name = "Ramp", class = "WedgePart", cf = CFrame.lookAt(centre, centre - d.Unit), size = V3(w, rise, len),
			color = C.road, material = M.Asphalt, shadow = false,
		})
	end

	-- (2026-11-07, climbs agent) Places pads with via = "gramp": the 12 deg ground ramp from the run's ground pad (prev:
	-- its top 0.4 under the foot, so the slope comes out of the ground with no lip) up to the middle of this pad's back edge,
	-- along its way on, 24 wide
	local function groundRampEnds(prev: any, p: any): (Vector3, Vector3)
		local back = p.cf * CFrame.new(0, 0, p.size.Z / 2) -- the back edge's middle, on the top
		local away = -p.cf.LookVector
		local rise = back.Position.Y - (prev.cf.Position.Y - 0.4)
		local foot = back.Position + away * (rise / math.tan(math.rad(12)))
		return V3(foot.X, back.Position.Y - rise, foot.Z), back.Position
	end
	local function groundRamp(id: string, group: string, prev: any, p: any)
		local foot, top = groundRampEnds(prev, p)
		ramp(id, group, foot, top, 24)
	end

	-- (2026-11-07, climbs agent; user: "add some wall rides going up, or ramps in air that are flat and you can drive up so
	-- theres less low platform jumps") Places pads with via = "ramp": a SKY RAMP, one straight slab (1.6 thick, rampW wide,
	-- default 28) from the previous pad's top, rampInset (2) in from its front edge's middle (the slab rises out of that
	-- deck with no lip; its end goes down into that deck's body), to this pad's back edge's middle, its top edge there a
	-- hair (0.004) under this pad's top (no step up; the slab's end leans into this pad's body, nothing open under it).
	-- The two pads share their bearing and stand on the ramp's line (Places checks it). Asphalt like the ground ramps,
	-- the decks' white edge lines along both sides (1 short of each end). 3 parts.
	local function skyRamp(id: string, group: string, prev: any, p: any)
		local inset = p.rampInset or 2
		local W = p.rampW or 28
		local A = (prev.cf * CF(0, 0, -(prev.size.Z / 2 - inset))).Position
		local B = (p.cf * CF(0, 0, p.size.Z / 2)).Position - V3(0, 0.004, 0)
		local d = B - A
		local dir = d.Unit
		local up = (Vector3.yAxis - dir * dir.Y).Unit
		local T = 1.6
		local mid = (A + B) / 2
		local cf = CFrame.lookAt(mid, mid + dir, up) -- on the slab's top face, along the slope
		part(id .. ".slab", group, {
			name = "SkyRamp", cf = cf * CF(0, -T / 2, 0), size = V3(W, T, d.Magnitude),
			color = C.road, material = M.Asphalt, shadow = true,
		})
		for i, s in { -1, 1 } do
			part(id .. ".line" .. i, group, {
				name = "EdgeLine", cf = cf * CF(s * (W / 2 - 0.7), 0.03, 0), size = V3(0.8, 0.06, d.Magnitude - 2),
				color = C.line, material = M.SmoothPlastic, collide = false, query = false,
			})
		end
	end

	--------------------------------------------------------------------------------------------------------------
	-- ARROWS (2026-11-07, climbs agent; user: "add blue arrow decals on the platforms up so players know where to go"): one
	-- blue chevron per spot, a Decal (NC_TRC_Decal_Arrow 137390522097209, North & Co. Games: 512 px, the tip at the image's
	-- top; the chevron itself is 0.90 S across and 0.65 S along of an S x S image) on the Front face of an invisible carrier
	-- (S x S x 0.05, Transparency 1, no collision / queries / touches / shadow), its face ARROW_GAP (0.1) off the surface, so
	-- nothing lies in its plane. On a top: the face up, the image's top along the way to go; on a wall: the face out, the
	-- image's top up the wall; on a ramp: the face off the slope, the image's top up it.
	--------------------------------------------------------------------------------------------------------------
	local ARROW = "rbxassetid://137390522097209"
	local ARROW_T, ARROW_GAP = 0.05, 0.1
	local ARROW_ACROSS, ARROW_ALONG = 0.896, 0.652
	-- the carrier: `at` on the surface, `n` the surface's outward normal, `up` the image's top (perpendicular to n)
	local function arrowPart(id: string, group: string, at: Vector3, n: Vector3, up: Vector3, S: number, gap: number?)
		local c = at + n * ((gap or ARROW_GAP) - ARROW_T / 2)
		part(id, group, {
			name = "Arrow", cf = CFrame.lookAt(c, c + n, up), size = V3(S, S, ARROW_T), color = C.accent,
			material = M.SmoothPlastic, transparency = 1, collide = false, query = false,
			decal = { texture = ARROW, face = Enum.NormalId.Front, name = "Arrow" },
		})
	end
	-- on pad p's top (p.cf = the top's centre looking along the way on, p.size = (w across, 0, l along)), pointing flat at
	-- `to`: on the line from the top's centre toward `to`, as far out as the chevron fits inside the top less 1.5 all round
	-- (the white edge lines lie 0.3 .. 1.1 in), its front o.front further in (a sky ramp's start, the tower a runway runs
	-- into); o.at = the point for the arrow's centre instead (it points from there at `to`)
	local function deckArrow(id: string, group: string, p: any, to: Vector3, S: number, o: any?)
		o = o or {}
		local c = p.cf.Position
		local from = o.at or c
		local d = V3(to.X - from.X, 0, to.Z - from.Z).Unit
		local at = o.at
		if not at then
			local L, R = p.cf.LookVector, p.cf.RightVector
			local dx, dz = d:Dot(R), d:Dot(L)
			local hp, ha = ARROW_ALONG / 2 * S, ARROW_ACROSS / 2 * S
			local ex = hp * math.abs(dx) + ha * math.abs(dz)
			local ez = hp * math.abs(dz) + ha * math.abs(dx)
			local kx = if math.abs(dx) > 1e-6 then (p.size.X / 2 - 1.5 - ex) / math.abs(dx) else math.huge
			local fz = if dz > 0 then (o.front or 0) else 0
			local kz = if math.abs(dz) > 1e-6 then (p.size.Z / 2 - 1.5 - fz - ez) / math.abs(dz) else math.huge
			local k = math.min(kx, kz)
			assert(k > 0, id .. ": the arrow doesn't fit on " .. tostring(p.id))
			at = c + d * k
		end
		arrowPart(id, group, V3(at.X, c.Y, at.Z), Vector3.yAxis, d, S)
	end
	-- up a wall: `base` = the face point under the arrow's middle at its carrier's bottom, `n` = the face's outward normal
	local function wallArrow(id: string, group: string, base: Vector3, n: Vector3, S: number, gap: number?)
		arrowPart(id, group, base + Vector3.yAxis * (S / 2), n, Vector3.yAxis, S, gap)
	end
	-- up a ground ramp (its slope from `foot`, 0.4 in the ground, to `top`): the chevron's back 3 up the slope from where it
	-- comes out of the ground
	local function rampArrow(id: string, group: string, foot: Vector3, top: Vector3, S: number)
		local u = (top - foot).Unit
		local n = (Vector3.yAxis - u * u.Y).Unit
		local s = 0.4 / math.max(u.Y, 0.05) + 3 + ARROW_ALONG / 2 * S
		arrowPart(id, group, foot + u * s, n, u, S)
	end
	-- a run's arrows from its pads (Places order): a hop = an arrow on the pad pointing at the next pad's centre; a sky ramp
	-- next = an arrow on the pad pointing up the ramp, short of its start; a wall next = an arrow on the runway pointing at
	-- the wall, short of it, and one up the wall (centred on the runway's line, its carrier from 2 over the runway's top);
	-- a ground ramp next = one on the ramp. Nothing on a ground pad, nothing on the last pad. o: S (decks, 14), runwayS (16),
	-- wallS (16), rampS (S), at = { [pad id] = Vector3 } (o.at for that pad)
	local function runArrows(g: string, list: { any }, o: any?)
		o = o or {}
		local S = o.S or 14
		for i = 1, #list - 1 do
			local p, nxt = list[i], list[i + 1]
			local id = g .. ".arrow." .. p.id
			if nxt.via == "gramp" then
				local foot, top = groundRampEnds(p, nxt)
				rampArrow(g .. ".arrow." .. nxt.id .. ".ramp", g, foot, top, o.rampS or S)
			elseif p.ground then
				continue
			elseif nxt.via == "ramp" then
				deckArrow(id, g, p, (nxt.cf * CF(0, 0, nxt.size.Z / 2)).Position, S, { front = (nxt.rampInset or 2) + 1 })
			elseif nxt.via == "wall" then
				-- where the runway's centre line meets the tower's back face
				local F0 = (nxt.cf * CF(0, 0, nxt.size.Z / 2)).Position
				local nF = -nxt.cf.LookVector
				local P0, Lp = p.cf.Position, p.cf.LookVector
				local t = (F0 - P0):Dot(nF) / Lp:Dot(nF)
				local hitP = P0 + Lp * t
				deckArrow(id, g, p, hitP, o.runwayS or 16, { front = 3 })
				wallArrow(g .. ".arrow." .. nxt.id .. ".wall", g, V3(hitP.X, p.cf.Position.Y + 2, hitP.Z), V3(nF.X, 0, nF.Z).Unit,
					o.wallS or 16)
			else
				deckArrow(id, g, p, nxt.cf.Position, S, { at = o.at and o.at[p.id] })
			end
		end
	end

	-- course registry for the reach sim: pads = { id = { top = CFrame, w, l } }, hops = { { from, to, note } }
	local function course(id: string, info: any)
		if ctx.course then
			ctx.course(id, info)
		end
	end

	-- a run's checkpoint pads from Places (v5: Courses[id].pads, Climbs[id].pads; cf = top centre looking along the way
	-- on, size = (w across, 0, l along)): a deck per pad (not ground / roof / builtBy another group), and the reach sim's
	-- pads and hops (each pad to the next). v7: a pad's `thick` (default 3) and `style` ("steel": diamond plate, the
	-- gantry's grey, for the yard) shape its deck
	-- (2026-11-07, climbs agent) a pad's `via` says how it is reached from the one before (Places v11): "gramp" the ground
	-- ramp, "ramp" a sky ramp (both built here), "wall" a wall ride (this pad is a tower: its back face rises from the pad
	-- before, which runs 1 stud into it; nothing extra to build); none = a hop (FLY / a jump). Driven links are not hops
	-- for the reach sim. A deck RIDE_THICK or thicker gets its sides as wall-ride faces (deck o.ride), all four except a
	-- side a ramp is fixed to (the back of a pad a ramp comes up to, the front of a pad a ramp leaves from) and the front
	-- of a runway that runs into a tower (inside the tower)
	local RIDE_THICK = 8
	local function runPads(g: string, list: { any }): (any, { any })
		local pads, hops = {}, {}
		for i, p in list do
			local w, l = p.size.X, p.size.Z
			pads[p.id] = { top = p.cf, w = w, l = l, ground = p.ground, roof = p.roof, thick = p.thick }
			if not (p.ground or p.roof or p.builtBy) then
				local strip = w < 25
				local o = { thick = p.thick or 3, material = if strip then M.Asphalt else M.Concrete,
					color = if strip then C.road else C.deck }
				if p.style == "steel" then
					o.material, o.color = M.DiamondPlate, C.steel
				end
				if o.thick >= RIDE_THICK then
					local nxt = list[i + 1]
					o.ride = {
						right = true,
						left = true,
						back = not (p.via == "ramp" or p.via == "gramp"),
						front = not (nxt ~= nil and (nxt.via == "ramp" or nxt.via == "wall")),
					}
				end
				deck(g .. "." .. p.id, g, p.cf, w, l, o)
			end
			local prev = list[i - 1]
			if prev and p.via == "ramp" then
				skyRamp(g .. "." .. p.id .. ".ramp", g, prev, p)
			elseif prev and p.via == "gramp" then
				groundRamp(g .. "." .. p.id .. ".ramp", g, prev, p)
			end
			if i > 1 and not (p.via == "ramp" or p.via == "gramp" or p.via == "wall") then
				table.insert(hops, { list[i - 1].id, p.id })
			end
		end
		return pads, hops
	end

	--------------------------------------------------------------------------------------------------------------
	-- groups: streaming per group. Free-floating sky pieces are Persistent (few parts; seen from far, they are where
	-- the player is going); anything sitting on an existing building streams with the map (Default), so it never
	-- floats alone where its building has streamed out.
	--------------------------------------------------------------------------------------------------------------
	for _, g in {
		"course_skyline", "struct_skydeck", "course_harbour", "course_cloudring", "climb_nova", "struct_overlook",
	} do
		ctx.group(g, { streaming = "Persistent" })
	end

	local S = Places.Spots

	--------------------------------------------------------------------------------------------------------------
	-- TALK SPOTS
	--------------------------------------------------------------------------------------------------------------
	-- ROSA, outside the TuningShop on its apron (v4; until then inside the drive-in hall by its north wall): her tool chest
	-- (7.3 wide, 5.7 deep, 8.2 tall) with its back to the front wall, 7 north of her (by the building's north-east corner),
	-- facing east like her: from the road it stands behind her left shoulder, and a player who walks round behind her
	-- (TALK's 180-degree case) has room and a clear over-the-shoulder lens. (Its back 0.1 off the window glass, which
	-- stands 0.35 proud of the wall at x -231.65.)
	do
		local g = "spot_tuning"
		local p = S.spot_tuning.cf.Position
		dress("spot_tuning.chest", g, "ToolChest", face(V3(-231.55 + 5.67 / 2, p.Y, p.Z - 7), -150, p.Z - 7))
	end

	-- THEO, PierCafe: the ground floor opened into a room (door on the deck side, under the canopy)
	-- Body (original): 34 (local X = world -Z) x 21 x 20 (local Z = world +X), front = local -Z (world -X)
	local function shopRoom(o: any)
		local g = o.group
		local bcf, bs = o.bodyCF, o.bodySize
		local H, t = o.roomH, o.wall or 1
		local hx, hy, hz = bs.X / 2, bs.Y / 2, bs.Z / 2
		local yc = -hy + H / 2
		local mat, col = o.material, o.color
		-- (walls cast shadows: they are the building's ground floor, its shadow must stay whole; they live IN the
		-- building's model, so the wall ride's facade test (AChassis/WallRide solidFrom: rays that only see the
		-- RideWall building) still finds the facade solid from the ground)
		local function wall(id: string, lp: Vector3, size: Vector3)
			part(id, g, { name = "Wall", cf = bcf * CF(lp), size = size, color = col, material = mat,
				reflectance = o.reflectance, shadow = true, parent = o.path })
		end
		-- body raised off the ground floor (or split, for wide buildings: o.split)
		if not o.split then
			item("mod", g .. ".body", g, {
				path = o.path, name = "Body", near = bcf.Position,
				set = { Size = V3(bs.X, bs.Y - H, bs.Z), CFrame = bcf * CF(0, H / 2, 0) },
			})
		end
		-- walls flush with the old faces (same concrete, so the outside looks as before)
		local fx, fs = o.frontAxis, o.frontSign -- "x" | "z", -1 | 1
		local dw, dh, doff = o.doorW, o.doorH, o.doorOffset or 0
		local function frontWall()
			-- along the other axis, split round the door: two pieces + a lintel
			if fx == "z" then
				local zc = fs * (hz - t / 2)
				local x0, x1 = -hx + (o.sideInset or t), hx - (o.sideInset or t)
				local a0, a1 = doff - dw / 2, doff + dw / 2
				wall(g .. ".front1", V3((x0 + a0) / 2, yc, zc), V3(a0 - x0, H, t))
				wall(g .. ".front2", V3((a1 + x1) / 2, yc, zc), V3(x1 - a1, H, t))
				wall(g .. ".lintel", V3(doff, -hy + dh + (H - dh) / 2, zc), V3(dw, H - dh, t))
			else
				local xc = fs * (hx - t / 2)
				local z0, z1 = -hz + (o.sideInset or t), hz - (o.sideInset or t)
				local a0, a1 = doff - dw / 2, doff + dw / 2
				wall(g .. ".front1", V3(xc, yc, (z0 + a0) / 2), V3(t, H, a0 - z0))
				wall(g .. ".front2", V3(xc, yc, (a1 + z1) / 2), V3(t, H, z1 - a1))
				wall(g .. ".lintel", V3(xc, -hy + dh + (H - dh) / 2, doff), V3(t, H - dh, dw))
			end
		end
		frontWall()
		for _, w in o.walls do -- the other walls: { axis, sign }
			if w[1] == "z" then
				wall(g .. ".wall" .. w[1] .. w[2], V3(0, yc, w[2] * (hz - t / 2)), V3(bs.X - (if w[3] then 0 else 2 * t), H, t))
			else
				wall(g .. ".wall" .. w[1] .. w[2], V3(w[2] * (hx - t / 2), yc, 0), V3(t, H, bs.Z - (if w[3] then 0 else 2 * t)))
			end
		end
		-- floor and a lit ceiling panel
		part(g .. ".floor", g, { name = "Floor", cf = bcf * CF(0, -hy + 0.1, 0), size = V3(bs.X - 2 * t, 0.2, bs.Z - 2 * t),
			color = o.floorColor or C.floorTile, material = o.floorMat or M.SmoothPlastic, shadow = false })
		part(g .. ".light", g, { name = "CeilingLight", cf = bcf * CF(o.lightAt or V3(0, 0, 0)) * CF(0, -hy + H - 0.1, 0),
			size = o.lightSize or V3(8, 0.2, 2), color = C.panel, material = M.SmoothPlastic, collide = false, query = false,
			light = { kind = "Point", range = o.lightRange or 18, brightness = 1.2, color = rgb(255, 244, 228) } })
		-- the shop window over the door, split round it (the old part keeps one side, a new one the other)
		if o.window then
			local w = o.window
			local wcf, ws = w.cf, w.size
			local half = ws.X / 2
			-- window local X runs along wdir (world)
			local wdir = wcf.RightVector
			-- door edges in the window's own X: the door centre projected on it
			local doorWorld = bcf * (if fx == "z" then V3(doff, 0, 0) else V3(0, 0, doff))
			local dc = (doorWorld - wcf.Position):Dot(wdir)
			-- (the glass stops 0.06 short of the door's edges: it is 0.2 thick and sits 0.02 into the wall's face, so a
			-- pane ending exactly at the jamb would share the jamb's plane over that sliver)
			local a0, a1 = dc - dw / 2 - 0.06, dc + dw / 2 + 0.06
			local leftW, rightW = a0 + half, half - a1
			item("mod", g .. ".window", g, {
				path = o.path, name = w.name, near = wcf.Position,
				set = { Size = V3(leftW, ws.Y, ws.Z), CFrame = wcf * CF(-half + leftW / 2, 0, 0) },
			})
			part(g .. ".window2", g, { name = w.name, cf = wcf * CF(half - rightW / 2, 0, 0), size = V3(rightW, ws.Y, ws.Z),
				color = w.color, material = M.Glass, reflectance = w.reflectance, collide = false, query = false })
			if w.top then
				-- a tall pane: the piece over the door stays too (door top .. pane top)
				local wy0 = (bcf * V3(0, -hy + dh, 0)).Y + 0.06
				local paneTop = wcf.Position.Y + ws.Y / 2
				local h2 = paneTop - wy0
				local at = wcf * V3(dc, 0, 0)
				part(g .. ".window3", g, { name = w.name, cf = CF(at.X, wy0 + h2 / 2, at.Z) * wcf.Rotation,
					size = V3(dw + 0.12, h2, ws.Z), color = w.color, material = M.Glass, reflectance = w.reflectance,
					collide = false, query = false })
			end
		end
	end

	-- PierCafe (THEO): door on the west face (local -Z), centred, 6 x 7; room 9 tall (up to the spandrel at 15.0)
	-- (2026-11-06, doors pass: the doors under a shop canopy are 7 tall, not 8: the canopy's edge (7.3 .. 7.9 over the
	-- floor, 4 deep) crossed the top of the opening; now the door ends under it with a band of wall between)
	shopRoom({
		group = "spot_piercafe", path = "Map.Coast.Pier.PierCafe",
		bodyCF = CF(622.3107, 16.5, 2737.0999, -0.0142, 0, 0.9999, 0, 1, 0, -0.9999, 0, -0.0142),
		bodySize = V3(34, 21, 20), roomH = 9, material = M.Concrete, color = rgb(150, 148, 144),
		frontAxis = "z", frontSign = -1, doorW = 6, doorH = 7, doorOffset = 0,
		walls = { { "z", 1 }, { "x", -1, true }, { "x", 1, true } },
		sideInset = 1, floorColor = rgb(176, 140, 104), floorMat = M.WoodPlanks,
		lightAt = V3(0, 0, 1), lightSize = V3(14, 0.2, 2),
		window = { name = "ShopWindow", cf = CF(612.1617, 9.4, 2737.2437, 0.0142, 0, -0.9999, 0, 1, 0, 0.9999, 0, 0.0142),
			size = V3(27, 4.2, 0.12), color = rgb(46, 42, 38), reflectance = 0.25 },
	})
	do
		-- the counter between where THEO stood until v6 and the door, its front toward the door (world -X); v6: THEO stands
		-- outside on the pier head, the counter stays in the room (the cafe keeps its look)
		local p = V3(628, 6.2, 2737) -- THEO's spot in the room until v6
		dress("spot_piercafe.counter", "spot_piercafe", "CafeCounter", face(V3(p.X - 4.6, 6.2, p.Z), p.X - 20, p.Z))
	end

	-- FishMarket (MARV): door on the quay side (+Z, z 2216.4) through the big glass wall; room 9.05 tall
	shopRoom({
		group = "spot_fishmarket", path = "Map.Coast.Harbour.FishMarket",
		bodyCF = CF(2900, 10.85, 2204.4211), bodySize = V3(50, 21, 24), roomH = 9.05,
		material = M.Concrete, color = rgb(110, 108, 106),
		frontAxis = "z", frontSign = 1, doorW = 6, doorH = 8, doorOffset = 0,
		walls = { { "z", -1 }, { "x", -1, true }, { "x", 1, true } },
		sideInset = 1, floorColor = rgb(170, 176, 180), floorMat = M.SmoothPlastic,
		lightAt = V3(0, 0, -2), lightSize = V3(20, 0.2, 2), lightRange = 22,
		window = { name = "Glass", cf = CF(2900, 10.85, 2216.5012), size = V3(47, 17, 0.2), color = rgb(14, 18, 26),
			reflectance = 0.2, top = true },
	})
	do
		-- (coordinator, 2026-11-06: the FishStall prop was 14,242 triangles, more than half of the whole build; now the light
		-- CafeCounter (48) + a fish crate stack (1,472))
		-- v4: MARV stands outside; the counter stays in the room where he stood behind it (the room keeps its shop look)
		local r = V3(2900, 0.55, 2200) -- MARV's spot in the room until v4
		dress("spot_fishmarket.counter", "spot_fishmarket", "CafeCounter", face(V3(r.X, 0.55, r.Z + 4), r.X, r.Z + 30))
		-- his fish crates outside with him: 4.75 to his left, 1.2 behind him, facing his way
		-- (was 4 / 1: TALK's feet check found a foot 0.65 into them; moved 0.78 straight away from him, 0.24 off the glass)
		-- (2026-11-07: FishCrates drew nothing in main, its mesh is private; now FishCrateWood x0.9: 5.3 wide like it, 2.3
		-- tall, 4.0 deep. And MARV faces the water since Places v10, so his left is +X: the crate east of him)
		local cf = S.spot_fishmarket.cf
		local q = cf * V3(-4.75, 0, 1.2)
		dress("spot_fishmarket.crates", "spot_fishmarket", "FishCrateWood",
			face(V3(q.X, cf.Y, q.Z), q.X + cf.LookVector.X * 10, q.Z + cf.LookVector.Z * 10), { scale = 0.9 })
	end

	-- CornerShop (SAL): door on Maple (world +Z, local -Z), centred, 6 x 7 (under the canopy); room 9 tall (spandrel at 9.0)
	shopRoom({
		group = "spot_cornershop", path = "Map.Suburbs.CornerShop.CornerShop",
		bodyCF = CF(-206, 10.5, 1508, -1, 0, 0, 0, 1, 0, 0, 0, -1), bodySize = V3(40, 21, 30), roomH = 9,
		material = M.Concrete, color = rgb(96, 96, 98),
		frontAxis = "z", frontSign = -1, doorW = 6, doorH = 7, doorOffset = 0,
		walls = { { "z", 1 }, { "x", -1, true }, { "x", 1, true } },
		sideInset = 1, floorColor = rgb(188, 190, 186), floorMat = M.SmoothPlastic,
		lightAt = V3(0, 0, 2), lightSize = V3(16, 0.2, 2),
		window = { name = "ShopWindow", cf = CF(-206, 3.4, 1523.15), size = V3(33, 4.2, 0.12), color = rgb(46, 42, 38),
			reflectance = 0.25 },
	})
	do
		-- v6: SAL stands outside on the grass in front; the counter stays in the room where he stood behind it
		local p = V3(-206, 0.2, 1502) -- SAL's spot in the room until v6
		dress("spot_cornershop.counter", "spot_cornershop", "CafeCounter", face(V3(p.X, 0.2, p.Z + 4.6), p.X, p.Z + 30))
	end

	-- Showroom (MARGO): a 40 x 40 x 12 room in the middle of the glass block. The body (150 x 48 x 40, local X =
	-- world -X) is split: it keeps its west part, two new blocks fill the east part and the part over the room.
	do
		local g = "spot_showroom"
		local bcf = CF(-40, 24, -742, -1, 0, 0, 0, 1, 0, 0, 0, -1)
		local glass = rgb(18, 20, 24)
		local H, t = 12, 1
		item("mod", g .. ".body", g, { path = "Map.Venue.Showroom", name = "Body", near = bcf.Position,
			set = { Size = V3(55, 48, 40), CFrame = bcf * CF(47.5, 0, 0) } })
		-- (in the Showroom model, like the shops' walls: the wall ride's facade test sees only the RideWall building)
		local function block(id: string, lp: Vector3, size: Vector3)
			part(id, g, { name = "Body", cf = bcf * CF(lp), size = size, color = glass, material = M.Glass,
				reflectance = 0.14, shadow = true, parent = "Map.Venue.Showroom" })
		end
		block(g .. ".east", V3(-47.5, 0, 0), V3(55, 48, 40))
		block(g .. ".over", V3(0, -24 + H + (48 - H) / 2, 0), V3(40, 48 - H, 40))
		-- back wall (world z -762 = local +Z), front wall (local -Z) round an 8 x 7 door at world x -40
		-- (7 tall since the doors pass, 2026-11-06: at 9 the canopy's edge (7.3 .. 7.9) crossed the opening 1.1 under its top)
		local yc = -24 + H / 2
		block(g .. ".back", V3(0, yc, 20 - t / 2), V3(40, H, t))
		block(g .. ".front1", V3(12, yc, -20 + t / 2), V3(16, H, t)) -- world x -60..-44
		block(g .. ".front2", V3(-12, yc, -20 + t / 2), V3(16, H, t)) -- world x -36..-20
		block(g .. ".lintel", V3(0, -24 + 7 + (H - 7) / 2, -20 + t / 2), V3(8, H - 7, t))
		part(g .. ".floor", g, { name = "Floor", cf = bcf * CF(0, -24 + 0.1, 0), size = V3(40, 0.2, 38), color = rgb(214, 216, 220),
			material = M.SmoothPlastic, reflectance = 0.08, shadow = false })
		-- white linings inside (the blocks' faces are the dark glass of the outside): both sides, the back, the ceiling
		local function lining(id: string, lp: Vector3, size: Vector3)
			part(id, g, { name = "Lining", cf = bcf * CF(lp), size = size, color = C.panel, material = M.SmoothPlastic,
				shadow = false })
		end
		-- (standing on the floor: from 0.2 up, so no face of theirs shares the floor's planes)
		lining(g .. ".liningW", V3(19.9, yc + 0.1, 0), V3(0.2, H - 0.2, 38))
		lining(g .. ".liningE", V3(-19.9, yc + 0.1, 0), V3(0.2, H - 0.2, 38))
		lining(g .. ".liningB", V3(0, yc + 0.1, 18.9), V3(39.6, H - 0.2, 0.2))
		lining(g .. ".liningC", V3(0, -24 + H - 0.1, -0.1), V3(39.6, 0.2, 37.8))
		part(g .. ".light", g, { name = "CeilingLight", cf = bcf * CF(0, -24 + H - 0.3, 2), size = V3(24, 0.2, 3), color = C.panel,
			material = M.SmoothPlastic, collide = false, query = false,
			light = { kind = "Point", range = 26, brightness = 1.3, color = rgb(255, 248, 238) } })
		-- the 143-wide shop window, split round the door (world x -44..-36)
		local wcf = CF(-40, 3.4, -721.85)
		item("mod", g .. ".window", g, { path = "Map.Venue.Showroom", name = "ShopWindow", near = wcf.Position,
			set = { Size = V3(67.5, 4.2, 0.12), CFrame = CF(-77.75, 3.4, -721.85) } })
		part(g .. ".window2", g, { name = "ShopWindow", cf = CF(-2.25, 3.4, -721.85), size = V3(67.5, 4.2, 0.12),
			color = rgb(46, 42, 38), material = M.Glass, reflectance = 0.25, collide = false, query = false })
		-- v4: MARGO stands outside on the plaza; the desk stays in the room where she stood behind it
		local r = V3(-40, 0.2, -748) -- MARGO's spot in the room until v4
		dress("spot_showroom.desk", g, "ReceptionDesk", face(V3(r.X, 0.2, r.Z + 4), r.X, r.Z + 30))
	end

	-- DEX, Downtown: the middle club's front door on its street face (the glass at x 331.2), the rope beside it (Places v15,
	-- 2026-11-07, user: "move dex so hes not in an allyway": both stood on the club's alley face, x 298.9, until then)
	do
		local g = "spot_alley"
		local p = S.spot_alley.cf.Position
		-- (x 0.55: 6.7 tall, 0.55 deep: its back 0.13 off the glass, on the ground strip (y 0) between the club and the
		-- sidewalk, x 331.2 .. 332, so its front stops 0.12 short of the sidewalk's side)
		dress("spot_alley.door", g, "ClubDoor", face(V3(331.6, 0, p.Z), 360, p.Z), { scale = 0.55 })
		-- (2026-11-07: VelvetRope drew nothing in main, its mesh is private; now VelvetRopeBrass x0.97: brass posts and a red
		-- rope, 3.46 tall like it, 4.9 along the wall (it was 7.2)); 3.1 in front of the door as on the alley side
		dress("spot_alley.rope", g, "VelvetRopeBrass", face(V3(334.7, 0.8, p.Z + 6.5), 360, p.Z + 6.5), { scale = 0.97 })
	end

	-- KENJI, ParkingGarage top deck: the valet stand in front of him
	do
		local p = S.spot_parking.cf.Position
		local look = S.spot_parking.cf.LookVector
		dress("spot_parking.podium", "spot_parking", "ValetPodium",
			face(p + look * 2.2, p.X + look.X * 30, p.Z + look.Z * 30))
	end

	-- JUNO, Park gazebo: the easel at her right hand, its canvas turned to her
	-- (was 3 right / 2 ahead: her "think" gesture put a foot 0.25 into it (TALK's feet check); now 0.4 further off,
	-- 1.55 clear of the nearest gazebo post)
	do
		local cf = S.spot_park.cf
		local at = cf * V3(3.35, 0, -2.2)
		dress("spot_park.easel", "spot_park", "Easel", face(at, cf.X, cf.Z))
	end

	-- BIG RAY, Industrial yard: a work station 6 behind him, turned the way he looks (scaled down to person size;
	-- 2026-11-06: was 6 in +X, which was behind him only while he looked down -X)
	do
		local cf = S.spot_yard.cf
		local look = cf.LookVector
		local b = cf.Position - look * 6
		dress("spot_yard.bench", "spot_yard", "Workbench", face(V3(b.X, cf.Position.Y, b.Z), b.X + look.X * 30, b.Z + look.Z * 30),
			{ scale = 0.38 })
	end

	-- VIX, StuntPark plaza: three cones in a short line 4 in front of her, across her view, 4.5 apart (2026-11-07, climbs
	-- agent: turned with her, so they move and turn with her spot; she stood facing -X and they stood at her x - 4, the
	-- same as this gives there; v12 Places put her at the foot of NOVA's climb, facing +X)
	do
		local cf = S.spot_stuntpark.cf
		local p = cf.Position
		local L = V3(cf.LookVector.X, 0, cf.LookVector.Z).Unit
		local R = V3(-L.Z, 0, L.X)
		for i = 1, 3 do
			local q = p + L * 4 + R * (i * 4.5 - 9)
			dress("spot_stuntpark.cone" .. i, "spot_stuntpark", "TrafficCone", face(V3(q.X, p.Y, q.Z), q.X + L.X, q.Z + L.Z))
		end
	end

	-- HANK, ravine lookout: a small timber deck on the south rim with a low rail round the drop
	do
		local g = "spot_ravine"
		local p = S.spot_ravine.cf.Position -- feet on the deck top (0.6)
		local cx, cz = -1102, 84
		part(g .. ".deck", g, { name = "LookoutDeck", cf = CF(cx, 0.6 - 1.25, cz), size = V3(18, 2.5, 16), color = C.wood,
			material = M.WoodPlanks, shadow = false })
		part(g .. ".railN", g, { name = "Rail", cf = CF(cx, 0.6 + 1.5, cz + 7.8), size = V3(18, 3, 0.4), color = C.woodDark,
			material = M.Wood, shadow = false })
		-- (the side rails stop at the north rail's inner face: no shared corner)
		part(g .. ".railW", g, { name = "Rail", cf = CF(cx - 8.8, 0.6 + 1.5, cz + 2.9), size = V3(0.4, 3, 9.4), color = C.woodDark,
			material = M.Wood, shadow = false })
		part(g .. ".railE", g, { name = "Rail", cf = CF(cx + 8.8, 0.6 + 1.5, cz + 2.9), size = V3(0.4, 3, 9.4), color = C.woodDark,
			material = M.Wood, shadow = false })
		local _ = p
	end

	--------------------------------------------------------------------------------------------------------------
	-- STRUCTURES (zones and high spots)
	--------------------------------------------------------------------------------------------------------------
	-- Lighthouse landing deck (IRIS, zone_lighthouse): reaching north from the gallery, top = the gallery's top (49.7), its
	-- south edge 7 from the tower's axis (touching the gallery ring); two struts down to the tower. v7: 60 x 44 (x 2970 ..
	-- 3030; was 40 wide, x 2970 .. 3010), so HARBOUR HOPS' last hop from the east has 60 to land along
	do
		local g = "struct_lighthouse"
		local top = CF(3000, 49.7, 2544)
		deck(g .. ".deck", g, top, 60, 44)
		for i, x in { 2981, 2999 } do
			local a = V3(x, 31, 2568.5) -- on the tower (radius ~6.4 at this height)
			local b = V3(x, 46.7, 2536) -- under the deck
			local mid = (a + b) / 2
			part(g .. ".strut" .. i, g, { name = "Strut", cf = CFrame.lookAt(mid, b), size = V3(1.2, 1.2, (b - a).Magnitude),
				color = C.metal, material = M.Metal, shadow = false })
		end
	end

	-- Penthouse helipad on Uptown K (roof 46 x 39 at y 244.26, x 1250..1295, z -498..-460)
	do
		local g = "struct_penthouse"
		-- layers (bottom up): a cyan base 0.2 (its edge is the band you see), the asphalt top 0.06 inset 0.2, a white
		-- ring, the dark inside, the H. 0.26 of collidable pad over the roof: under Ledge.MinStep 0.3, tyres roll on.
		local y = 244.26
		local c = V3(1272.5, y, -479)
		part(g .. ".base", g, { name = "PadBase", cf = CF(c.X, y + 0.1, c.Z), size = V3(28.4, 0.2, 28.4), color = C.accent,
			material = M.SmoothPlastic, shadow = false })
		part(g .. ".pad", g, { name = "Helipad", cf = CF(c.X, y + 0.23, c.Z), size = V3(28, 0.06, 28), color = C.road,
			material = M.Asphalt, shadow = false })
		part(g .. ".ring", g, { name = "PadRing", shape = Enum.PartType.Cylinder,
			cf = CF(c.X, y + 0.28, c.Z) * CFrame.Angles(0, 0, math.rad(90)), size = V3(0.04, 23, 23),
			color = C.line, material = M.SmoothPlastic, collide = false, query = false })
		part(g .. ".inner", g, { name = "PadInner", shape = Enum.PartType.Cylinder,
			cf = CF(c.X, y + 0.32, c.Z) * CFrame.Angles(0, 0, math.rad(90)), size = V3(0.04, 20.4, 20.4),
			color = C.road, material = M.SmoothPlastic, collide = false, query = false })
		for i, x in { -3.4, 3.4 } do
			part(g .. ".h" .. i, g, { name = "PadH", cf = CF(c.X + x, y + 0.36, c.Z), size = V3(1.8, 0.04, 10),
				color = C.line, material = M.SmoothPlastic, collide = false, query = false })
		end
		part(g .. ".h3", g, { name = "PadH", cf = CF(c.X, y + 0.36, c.Z), size = V3(5, 0.04, 1.8),
			color = C.line, material = M.SmoothPlastic, collide = false, query = false })
	end

	-- Fire tower on the forest mound south of the ravine (peak ~58 at (-1020, 640)): deck top 100 (zone_overlook)
	do
		local g = "struct_overlook"
		local cx, cz, topY = -1020, 640, 100
		deck(g .. ".deck", g, CF(cx, topY, cz), 26, 26, { thick = 1.6, material = M.WoodPlanks, color = C.wood })
		local ground = ctx.ground or function() return 50 end
		local legs = {}
		for i, o in { { -11, -11 }, { 11, -11 }, { 11, 11 }, { -11, 11 } } do
			local x, z = cx + o[1], cz + o[2]
			local gy = ground(x, z) - 3 -- set into the slope
			local h = (topY - 1.6) - gy
			part(g .. ".leg" .. i, g, { name = "Leg", cf = CF(x, gy + h / 2, z), size = V3(1.6, h, 1.6), color = C.metal,
				material = M.Metal, shadow = true })
			legs[i] = { x = x, z = z, gy = gy }
		end
		-- one diagonal brace per side
		for i = 1, 4 do
			local a, b = legs[i], legs[i % 4 + 1]
			local p0 = V3(a.x, math.max(a.gy, b.gy) + 6, a.z)
			local p1 = V3(b.x, topY - 4, b.z)
			local mid = (p0 + p1) / 2
			part(g .. ".brace" .. i, g, { name = "Brace", cf = CFrame.lookAt(mid, p1), size = V3(0.8, 0.8, (p1 - p0).Magnitude),
				color = C.metal, material = M.Metal, shadow = false })
		end
	end

	-- THE SKY DECK (SKYE, zone_skydeck, course_skyline's finish): 90 x 70, top 300
	-- (2026-11-07, climbs agent: its thickness is SKYLINE's "Deck" pad's `thick` in Places, 13 since main's v11 (was 4, still
	-- 4 with an older Places: the heist copy's), and a deck 8+ thick has all four sides wall-rideable: it is SKYLINE's and
	-- THE BOSS's climb's last platform, user: "Make it so you can climb on side of platforms"; top, size and place unchanged;
	-- 13: its bottom stays 4+ under the last deck's top, AChassis/WallRide's BaseTolerance, so no ride is laid across the
	-- last hop's gap)
	do
		local g = "struct_skydeck"
		local T = 4
		for _, p in (Places.Courses.course_skyline and Places.Courses.course_skyline.pads) or {} do
			if p.builtBy == g and p.thick then
				T = p.thick
			end
		end
		deck(g .. ".deck", g, CF(585, 300, -238), 90, 70, {
			thick = T,
			ride = if T >= 8 then { right = true, left = true, back = true, front = true } else nil,
		})
		local p = S.spot_skydeck.cf.Position
		dress("struct_skydeck.booth", g, "ReceptionDesk", face(V3(p.X, 300, p.Z + 3.5), p.X, p.Z + 40))
		-- THE BOSS: a glass lectern 2.5 in front of him, its front to the players (x0.8: reading plate ~3.0 over the deck,
		-- mid-chest on the x1.3 cast, under every talk lens's line to his face)
		local b = S.spot_boss
		if b then
			local L = b.cf.LookVector
			local q = b.cf.Position + Vector3.new(L.X, 0, L.Z).Unit * 2.5
			dress("struct_skydeck.podium", g, "GlassPodium", face(q, q.X + L.X * 10, q.Z + L.Z * 10), { scale = 0.8 })
		end
	end

	--------------------------------------------------------------------------------------------------------------
	-- COURSES
	--------------------------------------------------------------------------------------------------------------
	-- FIRST FLIGHT (beginner, v7): the field at the ramp's foot (Start), a 12 deg ramp up onto P1's back edge, then a
	-- zigzag of 60 x 28 decks 6 up each (Places.Courses.course_firstflight.pads), all in the corridor x -70 .. +30 south of
	-- the Home lot. A fall to the field is a fall now (back to the last deck), so there are no "back up from the field"
	-- hops any more.
	do
		local g = "course_firstflight"
		local list = Places.Courses.course_firstflight and Places.Courses.course_firstflight.pads
		assert(list, "Places v7 needed (Courses.course_firstflight.pads): push Places before building")
		local pads, hops = runPads(g, list)
		-- the ramp: from the field (0.4 under it, so the slope comes out of the ground with no lip) up to the middle of
		-- P1's back edge along P1's way on, 12 deg, 24 wide
		local p1 = list[2]
		local back = p1.cf * CFrame.new(0, 0, p1.size.Z / 2)
		local away = -p1.cf.LookVector
		local rise = back.Position.Y - (list[1].cf.Position.Y - 0.4)
		local foot = back.Position + away * (rise / math.tan(math.rad(12)))
		ramp(g .. ".ramp", g, V3(foot.X, back.Position.Y - rise, foot.Z), back.Position, 24)
		table.remove(hops, 1) -- (Start -> P1 is the ramp: driven, not flown)
		course(g, { pads = pads, hops = hops })
		-- arrows (2026-11-07): up the ramp, then P1 -> P2 -> P3 -> P4 (decks 60 x 28: 12-stud arrows)
		rampArrow(g .. ".arrow.ramp", g, V3(foot.X, back.Position.Y - rise, foot.Z), back.Position, 12)
		runArrows(g, list, { S = 12 })
	end

	-- SKYLINE (v11, 2026-11-07): from Uptown K's roof (the tower at (816, -490): its plain concrete east wall is driven up
	-- from Grand Avenue, its top cap 240.09) up eight 64 x 36 decks 13 thick (their sides wall-rideable) to the Sky Deck
	-- (300); Places.Courses.course_skyline.pads (the first is K's roof, the last the Sky Deck, built by struct_skydeck).
	-- (v5 .. v10: from Downtown I's roof, 144.31)
	do
		local g = "course_skyline"
		local list = Places.Courses.course_skyline and Places.Courses.course_skyline.pads
		assert(list, "Places v5 needed (Courses.course_skyline.pads): push Places before building")
		local pads, hops = runPads(g, list)
		course(g, { pads = pads, hops = hops })
		-- arrows (2026-11-07): K's top cap -> S1, S1 .. S8 -> the next, S8 -> the Sky Deck; and one up K's east wall (main's
		-- v11 Places only: its first pad is K's cap at (835.36, -492.136)), 18 studs, on the wall at x 857.31 between the
		-- street lamp (z -516) and the tree in the planter (its leaves from z -495), its carrier from 4 over the street
		runArrows(g, list)
		local k = list[1]
		if k and k.roof and math.abs(k.cf.Position.X - 835.36) < 0.5 and math.abs(k.cf.Position.Z + 492.136) < 0.5 then
			wallArrow(g .. ".arrow.Kwall", g, V3(857.31, 4, -505), V3(1, 0, 0), 18)
		end
	end

	-- HARBOUR (v7): from the jetty five 88 x 44 decks over the water in a hexagon round the lighthouse, 8.2 up each, onto
	-- IRIS's deck (struct_lighthouse builds it); Places.Courses.course_harbour.pads. (Over the water the FLY ceiling is 60
	-- over the checkpoint deck: FlyFloor.)
	do
		local g = "course_harbour"
		local list = Places.Courses.course_harbour and Places.Courses.course_harbour.pads
		assert(list, "Places v7 needed (Courses.course_harbour.pads): push Places before building")
		local pads, hops = runPads(g, list)
		course(g, { pads = pads, water = true, hops = hops })
	end
	-- ROADBLOCKS (delivery; since 2026-11-07 MARV's FRESH CATCH): the climb to IRIS (Places.Climbs.climb_iris: the shore, the
	-- jetty's last 90 north of her deck, HARBOUR HOPS' H1 .. H5, her deck); nothing to build. The sim flies the jetty straight
	-- up to the deck (49 up: only the straight climb, A; a run-up along the jetty meets the deck's side, and the harbour decks
	-- are the other way up). (Shore -> jetty is the jetty's own way on, unchanged: a hop over the low beach onto its north end.)
	-- Arrows (2026-11-07, arcs agent: the dock arc climbs these again, like every other sky quest's platforms): on the jetty
	-- at H1, on H1 .. H4 at the next deck, on H5 at IRIS's deck; in course_harbour's group (it builds the decks)
	do
		local list = Places.Climbs and Places.Climbs.climb_iris and Places.Climbs.climb_iris.pads
		if list then
			local pads, hops = runPads("climb_iris", list)
			table.remove(hops, 1)
			course("climb_iris", { pads = pads, water = true, hops = hops })
			runArrows("course_harbour", list)
		end
	end

	-- CLOUD RING (v5): NOVA's platform N (150, 88 x 56) over the StuntPark and the two checkpoint decks F1 / F2 under the
	-- ring line (Places.Courses.course_cloudring.pads); the rings are flown, not hopped (no hops). (Places v12, main: N, F1,
	-- F2 and the rings moved west of the Park road with THE ENGINEER's climb)
	do
		local g = "course_cloudring"
		local list = Places.Courses.course_cloudring and Places.Courses.course_cloudring.pads
		assert(list, "Places v5 needed (Courses.course_cloudring.pads): push Places before building")
		local pads = runPads(g, list)
		course(g, { pads = pads, hops = {}, rings = true })
	end

	-- THE CLIMB UP TO NOVA (v11, 2026-11-07, meetnova; user: "add some wall rides going up, or ramps in air that are flat
	-- and you can drive up so theres less low platform jumps. Make it so you can climb on side of platforms"):
	-- Places.Climbs.climb_nova.pads, each with how it is reached (via): the ground ramp onto P1 (a block on the grass),
	-- a sky ramp up to the runway P2, a wall ride up tower T1, three hops (H1 .. H3), a sky ramp up to the runway P3, a
	-- wall ride up NOVA's platform N (course_cloudring builds it, 31 thick since v11). runPads builds the decks, towers
	-- and ramps and registers only the three hops for the reach sim (the rest is driven). (v10: a ramp + 18 hops)
	-- (Places v12, main, 2026-11-07; user: "swap the position of this parkour and the ramps on other side of street": the
	-- same climb moved west of the Park road onto the plaza's west strip, where the mega jump stood; P1 stands on the plaza)
	do
		local g = "climb_nova"
		local list = Places.Climbs and Places.Climbs.climb_nova and Places.Climbs.climb_nova.pads
		assert(list, "Places v5 needed (Climbs.climb_nova.pads): push Places before building")
		local pads, hops = runPads(g, list)
		-- (an older Places, the heist copy's: no `via` on the first deck: the ground ramp onto it as before v11)
		if list[2] and list[2].via == nil and list[1].ground then
			groundRamp(g .. ".ramp", g, list[1], list[2])
			table.remove(hops, 1) -- (Start -> P1 is the ramp: driven, not flown)
		end
		course(g, { pads = pads, hops = hops })
		-- arrows (2026-11-07): up the ground ramp, P1 up the sky ramp, P2 at T1's wall + up it, T1 -> H1 -> H2 -> H3, H3 up
		-- the sky ramp, P3 at N's south face + up it (main's v11+ Places: the `via` links; an older Places gets the hops' only)
		runArrows(g, list)
	end

	-- YARD (CRUSHER, v7): pad to pad, Places.Courses.course_yard.pads: the yard floor by W3 (Start), W3's roof, the steel
	-- step S south of the gantry, the steel catwalk on the gantry (girder top 45.5; 164 long, z -882 .. -718, clear of the
	-- two beacons at z -884 / -716; 20 wide, 8 over the 4-wide girder each side; legs at x -482 / -424), the steel step E3
	-- by the 3-high container stack (x -437, z -768 .. -744, top 26.2), W2's and W1's west strips (x -391 .. -371: the
	-- roof-gap kickers stand at x -368 .. -332), a steel deck on the north tank T3 (its top 22, the domes don't collide).
	-- (The crane-side landing by the catwalk's north end and the floor-to-tank hops are gone: no token needs the floor.)
	do
		local g = "course_yard"
		local list = Places.Courses.course_yard and Places.Courses.course_yard.pads
		assert(list, "Places v7 needed (Courses.course_yard.pads): push Places before building")
		local pads, hops = runPads(g, list)
		-- (Start -> W3 is the drive up W3's west wall: RideWall, driven like a ramp (a FLY straight up works too, A in the
		-- sim); a flight with a run-up from the floor is a wall ride in play, which the sim can't fly)
		table.remove(hops, 1)
		course(g, { pads = pads, hops = hops })
		-- arrows (2026-11-07, 10-stud: the strips are 20 wide): one up W3's west wall (on the dark dock door at the floor pad's
		-- line, z -980: the door's face x -390.35, 12 tall; the arrow stays under the dock lamp at 13.25), W3 -> S -> the
		-- catwalk, along the catwalk to its north end -> E3 (the arrow 10 from that end, on its centre line), E3 -> W2 -> W1
		-- -> T3
		local w3 = list[2]
		if w3 and w3.roof and math.abs(w3.cf.Position.X + 371) < 0.5 and math.abs(w3.cf.Position.Z + 980) < 0.5 then
			wallArrow(g .. ".arrow.W3wall", g, V3(-390.35, 1, -980), V3(-1, 0, 0), 12)
		end
		local cw = nil
		for _, p in list do
			if p.id == "Catwalk" then
				cw = p
			end
		end
		runArrows(g, list, { S = 10, at = if cw then { Catwalk = (cw.cf * CF(0, 0, -(cw.size.Z / 2 - 10))).Position } else nil })
	end
end
