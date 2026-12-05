--!strict
--[[
	DoorConfig: the numbers of the swing doors (2026-11-21, user: "make door swing open when you get close to it for all doors
	that are supposed to open"). Read by Controllers/DoorController, which draws the swing on each client for itself (nothing
	is replicated; the server never moves a door).

	A swing door = a Model tagged `Tag` (CollectionService), set up by whoever builds it:
	  * its parts are Anchored and collide with nothing (CanCollide off; the swing never changes that, nor CanQuery);
	  * its PIVOT is the hinge line: the pivot's Y axis is the hinge, upright; its LookVector is the door's normal;
	  * the leaf lies along the pivot's +X or -X (the controller finds which from the bounding box's centre);
	  * the pose it has when a client first sees it is its closed pose.
	It opens when anyone on foot (any player's character, alive, not in a seat) comes within Near of the middle of its leaf
	(measured level, and within Height of it up or down), and closes only once nobody is within Far (Far > Near: no flutter
	at the edge). It swings away from the player who opened it, by Angle degrees over Time s, eased in and out.

	KINDS (2026-11-21, user, in the bank's lobby: "make the door instead a vault door that opens"): a door may name a kind,
	a row of `Kinds`, by the string attribute `DoorKind` on its tagged Model. A row may give Angle, Time, Near, Far, Way,
	Ease; what it leaves out is the default above it.
	  * Way: +1 / -1 = the door only ever opens ONE way, whoever comes and from whichever side: it swings as if its opener
	    stood on the pivot's +Z side (+1: the leaf goes to the side the LookVector points to) or on its -Z side (-1: the
	    leaf goes to the pivot's +Z side, the side behind its LookVector). nil = away from whoever opened it.
	  * Ease: the eased share (sine in and out, 0 .. 1) is raised to this power. 1 = the plain swing; more = slower to get
	    moving and a softer seat when it shuts (a heavy door).
	Per door, optional number attributes on the tagged Model override its kind's row and the defaults: SwingAngle,
	SwingNear, SwingFar, SwingTime, SwingWay, SwingEase. Order: the model's own attribute, then its kind's row, then the
	default. `DoorConfig.read(model)` gives a door's numbers by that order (the controller and the checks read them there).
]]

local DoorConfig = {}

DoorConfig.Tag = "SwingDoor"
DoorConfig.Near = 9 -- studs, level, from the leaf's middle: someone this close opens it
DoorConfig.Far = 11 -- studs: it closes only when nobody is within this
DoorConfig.Height = 8 -- studs up or down from the leaf's middle that still count
DoorConfig.Angle = 100 -- degrees open
DoorConfig.Time = 0.45 -- s to open or to close, eased in and out
DoorConfig.Ease = 1 -- the eased share to this power (1 = the plain sine in and out)
DoorConfig.Active = 140 -- studs: no work at all while the camera is further than this from every door
DoorConfig.Check = 0.1 -- s between the distance checks

export type Kind = { Angle: number?, Time: number?, Near: number?, Far: number?, Way: number?, Ease: number? }
DoorConfig.Kinds = {
	-- the bank's round vault door (the builder's `vaultDoor`: its pivot's LookVector points INTO the vault, the leaf
	-- hangs on the room side of the wall and is bigger than its hole, so it can only swing into the room: Way -1).
	-- Angle, Time, Near, Far: the planning session's (slow and heavy; it starts to open 16 studs away, so it is mostly
	-- open when someone reaches it). Ease 1.4: the builder's (at half time it is 35 degrees open, the plain swing 46).
	Vault = { Angle = 92, Time = 1.4, Near = 16, Far = 19, Way = -1, Ease = 1.4 },
} :: { [string]: Kind }

export type Swing = {
	kind: string?, -- the DoorKind that has a row, or nil
	angle: number, -- degrees
	near: number,
	far: number, -- never under near
	time: number, -- s, never under 0.01
	way: number, -- +1 / -1: it only opens that way; 0: away from whoever opened it
	ease: number, -- > 0
}

-- a door's numbers: its own attribute, then its kind's row, then the default
function DoorConfig.read(m: Instance): Swing
	local name = m:GetAttribute("DoorKind")
	local row: Kind? = if type(name) == "string" then DoorConfig.Kinds[name] else nil
	local function num(attr: string, fromKind: number?, default: number): number
		local v = m:GetAttribute(attr)
		if type(v) == "number" then
			return v
		end
		return if fromKind ~= nil then fromKind else default
	end
	local near = num("SwingNear", row and row.Near, DoorConfig.Near)
	local way = num("SwingWay", row and row.Way, 0)
	local ease = num("SwingEase", row and row.Ease, DoorConfig.Ease)
	return {
		kind = if row then name :: string else nil,
		angle = num("SwingAngle", row and row.Angle, DoorConfig.Angle),
		near = near,
		far = math.max(num("SwingFar", row and row.Far, DoorConfig.Far), near),
		time = math.max(0.01, num("SwingTime", row and row.Time, DoorConfig.Time)),
		way = if way > 0 then 1 elseif way < 0 then -1 else 0,
		ease = if ease > 0 then ease else 1,
	}
end

return DoorConfig
