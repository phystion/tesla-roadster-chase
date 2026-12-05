# tools/v2_patch_src.py (contract V2, 2026-11-23): the SMALL changes to scripts the skydive rework only touches, made the
# same way every time: each file is read from today's src\, copied byte for byte to fixes\stage_skydive2\pre\src\, the
# marked edits below are applied (each `old` text must be there exactly once, or the run stops: src moved), and the result
# is written to fixes\stage_skydive2\src\. The scripts written whole for V2 (SkydiveConfig, Skydive, SkydiveView,
# SkydiveService, SkydiveController, SkydiveCamController, SkydiveHud) are not touched here; their pre copies are refreshed.
#   python -I tools/v2_patch_src.py          (run again right before the hand-over: pre = src of that moment)
import os, shutil, sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.normpath(os.path.join(HERE, "..", "..", ".."))
SRC = os.path.join(ROOT, "src")
ST = os.path.normpath(os.path.join(HERE, "..", "fixes", "stage_skydive2"))
M = "SKYDIVE 2 2026-11-23"

EDITS = {}


def edit(path, old, new):
    EDITS.setdefault(path, []).append((old, new))


# ---------------------------------------------------------------- Shared/NetDefs
edit("Shared/NetDefs.lua",
     '''		-- SKYDIVE 2026-11-22 (Cloud Nine's skydive, SkydiveService): my dive's client says "open" (JUMP: the canopy) or "land" (it
		-- touched something: judged at once). The bail-out itself is the game's own ExitCar.
		Skydive = { rate = 4, args = { "string" } },
''',
     '''		-- SKYDIVE 2026-11-22 (Cloud Nine's skydive, SkydiveService): my dive's client says "open" (the canopy) or "land" (it
		-- touched something: judged at once). The old bail-out is the game's own ExitCar.
		-- ''' + M + ''' (contract V2): + "cut" (THE SWITCH pressed again: the canopy cut away, back to free fall) and "buy" (the
		-- launch pad's card: buy the parachute and launch); rate 4 -> 6 (a switch and a landing can fall in one second).
		Skydive = { rate = 6, args = { "string" } },
''')
edit("Shared/NetDefs.lua",
     '''		-- "ground" | "judge" | "area" | "time" | "stuck", rings, total, dist?, score?, best?, newBest? }) the dive is over
		"Skydive",
''',
     '''		-- "ground" | "judge" | "area" | "time" | "stuck", rings, total, dist?, score?, best?, newBest? }) the dive is over
		-- ''' + M + ''' (contract V2): + ("offer", { price, pad }) armed on a launch pad without a parachute: the pad's card;
		-- ("launch", { pad, t0, off, time, hint }) the ascent began (the client flies its own car up Skydive.ascent's timetable);
		-- "start" adds auto (thrown out at the apex); a "ring" is now the word to boost; "end" result adds "ride"
		"Skydive",
''')

# ---------------------------------------------------------------- Server/Services/CharacterService
edit("Server/Services/CharacterService.lua",
     '''local function diving(player: Player): boolean
	return player:GetAttribute("Skydive") ~= nil
end
''',
     '''local function diving(player: Player): boolean
	-- (''' + M + ''': the ascent too, attribute SkyRide)
	return player:GetAttribute("Skydive") ~= nil or player:GetAttribute("SkyRide") ~= nil
end
''')
edit("Server/Services/CharacterService.lua",
     '''	if not r or pending[player] or blocked(player) or racing(player) then
		return
	end
	-- SKYDIVE 2026-11-22: the driver in the air inside Cloud Nine's jump zone''',
     '''	if not r or pending[player] or blocked(player) or racing(player) then
		return
	end
	-- ''' + M + ''' (contract V2): on the skydive's ascent (SkydiveService: player attribute SkyRide) nobody gets out: the car
	-- can't be stopped, and at the top the service takes the driver out itself
	if player:GetAttribute("SkyRide") ~= nil then
		return
	end
	-- SKYDIVE 2026-11-22: the driver in the air inside Cloud Nine's jump zone''')

# ---------------------------------------------------------------- Server/Services/ChaseService
edit("Server/Services/ChaseService.lua",
     '''	if player:GetAttribute("Skydive") ~= nil then -- SKYDIVE chase-hole 2026-11-22: no chase starts mid-dive''',
     '''	if player:GetAttribute("Skydive") ~= nil or player:GetAttribute("SkyRide") ~= nil then -- (''' + M + ''': nor on the ascent, SkyRide) SKYDIVE chase-hole 2026-11-22: no chase starts mid-dive''')
edit("Server/Services/ChaseService.lua",
     '''	if not fromProfile and mode ~= "None" and player:GetAttribute("Skydive") ~= nil then -- SKYDIVE chase-hole 2026-11-22: no pick mid-dive''',
     '''	if not fromProfile and mode ~= "None" and (player:GetAttribute("Skydive") ~= nil or player:GetAttribute("SkyRide") ~= nil) then -- (''' + M + ''': nor on the ascent) SKYDIVE chase-hole 2026-11-22: no pick mid-dive''')

# ---------------------------------------------------------------- Server/Services/VehicleService
edit("Server/Services/VehicleService.lua",
     '''	if st.player and st.player:GetAttribute("JetRefill") == true then
		m.value = 1
		return
	end
''',
     '''	if st.player and st.player:GetAttribute("JetRefill") == true then
		m.value = 1
		return
	end
	-- ''' + M + ''' (contract V2): the skydive's ascent (SkydiveService: player attribute SkyRide) burns FLY and BOOST for
	-- show the whole way up (DriveController holds them on, free of their meters): this mirror stays full, so it never
	-- switches the jets off under them
	if st.player and st.player:GetAttribute("SkyRide") ~= nil then
		m.value = 1
		return
	end
''')
edit("Server/Services/VehicleService.lua",
     '''		stepMeter(st, "Boost", now)
		stepMeter(st, "Fly", now)
		if not ch.Parent then
''',
     '''		stepMeter(st, "Boost", now)
		stepMeter(st, "Fly", now)
		-- ''' + M + ''' (contract V2): THE SKYDIVE'S ALLOWANCE. A car on the skydive's ascent (its owner's attribute SkyRide) or
		-- flying on for a moment after its driver was thrown out at the top (Skydive) climbs to y 2,800 at up to 360 studs/s:
		-- over the world's top (WorldMax y 960) and the speed rules here. SkydiveService judges that car against the ascent's
		-- timetable instead; this loop leaves it alone (its last good place kept fresh). Nothing else gains height: the
		-- world's bounds, FLY's ceiling (Arcade.worldTop) and these rules are unchanged for every other car.
		if ch.Parent and (player:GetAttribute("SkyRide") ~= nil or player:GetAttribute("Skydive") ~= nil) then
			st.good = { pos = ch.Position, t = now }
			st.sample = { pos = ch.Position, t = now }
			st.strikes = 0
			st.seaSince = nil
			continue
		end
		if not ch.Parent then
''')

# ---------------------------------------------------------------- Client/Controllers/DriveController
edit("Client/Controllers/DriveController.lua",
     '''local function stepMeters(dt: number, c: Car?, allowed: boolean): boolean
''',
     '''-- ''' + M + ''' (contract V2): sky = the skydive's ascent (step below): both jets burn for show, free of their meters, whatever
-- is held; Arcade's own FLY / BOOST forces stay off (Controllers/SkydiveController flies the car).
local function stepMeters(dt: number, c: Car?, allowed: boolean, sky: boolean?): boolean
''')
edit("Client/Controllers/DriveController.lua",
     '''		local want = held and allowed and c ~= nil and not m.blocked
''',
     '''		local want = held and allowed and c ~= nil and not m.blocked
		if sky then
			want = c ~= nil -- ''' + M + '''
		end
''')
edit("Client/Controllers/DriveController.lua",
     '''		if want and not m.active and m.value >= cfg.MinStart then
			m.active = true
			Net.send("Ability", name, true)
		elseif m.active and (not want or m.value <= 0) then
''',
     '''		if want and not m.active and (sky or m.value >= cfg.MinStart) then -- (''' + M + ''': sky)
			m.active = true
			Net.send("Ability", name, true)
		elseif m.active and (not want or (m.value <= 0 and not sky)) then -- (''' + M + ''': sky)
''')
edit("Client/Controllers/DriveController.lua",
     '''			if not (name == "Fly" and player:GetAttribute("TutorialFly") == true) then
				m.value = math.max(0, m.value - dt / carAttr(name .. "Seconds", cfg.Seconds))
			end
''',
     '''			if not sky and not (name == "Fly" and player:GetAttribute("TutorialFly") == true) then -- (''' + M + ''': sky)
				m.value = math.max(0, m.value - dt / carAttr(name .. "Seconds", cfg.Seconds))
			end
''')
edit("Client/Controllers/DriveController.lua",
     '''	if c then
		Arcade.setBoost(c.arcade, meters.Boost.active or free, if meters.Boost.active then 1 else JETS.Boost.FlyPower)
		Arcade.setFly(c.arcade, meters.Fly.active)
	end
	return flyTap
''',
     '''	if c and sky then -- ''' + M + ''': the look only (DriveController.state): no jet force from Arcade
		Arcade.setBoost(c.arcade, false)
		Arcade.setFly(c.arcade, false)
	elseif c then
		Arcade.setBoost(c.arcade, meters.Boost.active or free, if meters.Boost.active then 1 else JETS.Boost.FlyPower)
		Arcade.setFly(c.arcade, meters.Fly.active)
	end
	return flyTap
''')
edit("Client/Controllers/DriveController.lua",
     '''	if pitch <= -JETS.Flip.DeadZone then
		lastBackAt = os.clock()
	end
	if stepMeters(dt, c, live and not hold) then
''',
     '''	if pitch <= -JETS.Flip.DeadZone then
		lastBackAt = os.clock()
	end
	-- ''' + M + ''' (contract V2): THE SKYDIVE'S ASCENT (SkydiveService: player attribute SkyRide). The car flies itself up
	-- (Controllers/SkydiveController: its own force on this car, along Shared/Skydive.ascent's timetable; it reads the
	-- steering from state().steer): no drivetrain and no Arcade step meanwhile (their forces and air control would fight it;
	-- Arcade.reset leaves them at rest), no pedals, no flip, no jump; the jets burn for show. When it ends the car is this
	-- controller's again from a clean Arcade.
	if player:GetAttribute("SkyRide") ~= nil then
		if not skyRide then
			skyRide = true
			Arcade.reset(c.arcade)
		end
		stepMeters(dt, c, false, true)
		return
	elseif skyRide then
		skyRide = false
		Arcade.reset(c.arcade)
	end
	if stepMeters(dt, c, live and not hold) then
''')
edit("Client/Controllers/DriveController.lua",
     '''local car: Car? = nil
local camera = "Third"
''',
     '''local car: Car? = nil
local skyRide = false -- ''' + M + ''': the skydive's ascent is flying the car (step)
local camera = "Third"
''')

# ---------------------------------------------------------------- Server/Services/RadioService
edit("Server/Services/RadioService.lua",
     '''		task.delay(0, function()
			if radios[car] == r and car:GetAttribute("RadioOn") == true and not sound.IsPlaying then
				advance(r)
			end
		end)
''',
     '''		task.delay(0, function()
			-- (''' + M + ''': r.car, not the car it was made in: a radio that went with a skydiver has a stand-in there)
			if radios[r.car] == r and r.car:GetAttribute("RadioOn") == true and not sound.IsPlaying then
				advance(r)
			end
		end)
''')
edit("Server/Services/RadioService.lua",
     '''local function ownCar(player: Player): Radio?
''',
     '''-- ''' + M + ''' (contract V2, the user: "music raido should follow"): THE RADIO GOES WITH A SKYDIVER. It used to stop because
-- the song is a Sound in the car's chassis and a bail-out takes the car away. RadioService:carry(player) (SkydiveService
-- calls it at the bail, before the car goes): if that player's car radio is on, its Sound moves into the character's
-- root part (still positional for everyone near; attribute Radio = it stays in the radio volume group, Carried = the
-- owner's RadioController plays its 2D copy from it) and the radio lives on under a stand-in for the car (a Model that
-- only holds the attributes), so songs still follow one another and the watchdog still guards it. The player's next car
-- (onCar: the islet's, the put-back's) takes it back: same station, song and second (carryOn). RadioService:uncarry
-- (player) ends it without a car (the dive was dropped). Nothing is carried when the radio is off; no new sound.
local carried: { [number]: Radio } = {}

local ownCar: (player: Player) -> Radio?

function RadioService:carry(player: Player): boolean
	local r = ownCar(player)
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not r or r.car:GetAttribute("RadioOn") ~= true or not root or not root:IsA("BasePart") or carried[player.UserId] then
		return false
	end
	local holder = Instance.new("Model")
	holder.Name = "RadioCarry"
	for _, name in { "Owner", "RadioOn", "RadioStation", "RadioSong", "RadioNext" } do
		holder:SetAttribute(name, r.car:GetAttribute(name))
	end
	radios[r.car] = nil -- (the car's Destroying -> detach then finds nothing: no carryOn row, no Stop)
	r.car = holder
	radios[holder] = r
	carried[player.UserId] = r
	r.sound:SetAttribute("Radio", true)
	r.sound:SetAttribute("Carried", true)
	r.sound.Parent = root
	return true
end

function RadioService:uncarry(player: Player, keep: boolean?)
	local r = carried[player.UserId]
	if not r then
		return
	end
	carried[player.UserId] = nil
	radios[r.car] = nil
	if r.conn then
		r.conn:Disconnect()
	end
	if keep ~= false and r.car:GetAttribute("RadioOn") == true and Players:GetPlayerByUserId(player.UserId) then
		carryOn[player.UserId] = { station = r.station, index = r.index, at = r.sound.TimePosition, nextGenre = r.nextGenre }
	end
	pcall(function()
		r.sound:Stop()
		r.sound:Destroy()
	end)
	r.car:Destroy()
end

function ownCar(player: Player): Radio?
''')
edit("Server/Services/RadioService.lua",
     '''	local function onCar(player: Player, car: Model)
''',
     '''	local function onCar(player: Player, car: Model)
		-- ''' + M + ''': a radio that went with this player on a skydive comes back into the new car (carryOn, below)
		if carried[player.UserId] then
			self:uncarry(player)
		end
''')
edit("Server/Services/RadioService.lua",
     '''	Players.PlayerRemoving:Connect(function(player)
		carryOn[player.UserId] = nil -- a new session starts with the radio off
''',
     '''	Players.PlayerRemoving:Connect(function(player)
		self:uncarry(player, false) -- (''' + M + ''')
		carryOn[player.UserId] = nil -- a new session starts with the radio off
''')

# ---------------------------------------------------------------- Client/Controllers/RadioController
edit("Client/Controllers/RadioController.lua",
     '''	local seat = hum and hum.SeatPart
	if not seat then
		return nil
	end
''',
     '''	local seat = hum and hum.SeatPart
	if not seat then
		-- ''' + M + ''' (contract V2): on a skydive the radio came along (RadioService:carry: the car's Sound now sits in my
		-- root part, attribute Carried): the same centred copy plays from it, until the next car takes it back
		local root = char and char:FindFirstChild("HumanoidRootPart")
		local s = root and root:FindFirstChild("Music")
		if s and s:IsA("Sound") and s:GetAttribute("Carried") == true then
			return s
		end
		return nil
	end
''')
edit("Client/Controllers/RadioController.lua",
     '''	if muted ~= src then
		release()
		muted = src
''',
     '''	if muted ~= src then
		-- (''' + M + ''': the same song from another Sound (the radio moved from the car to the diver, or back into a car)
		-- keeps the copy playing: no gap at the bail-out)
		if muted and muted.Parent and muted ~= src then
			muted.Volume = mutedVolume
		end
		if not (copy and copy.IsPlaying and copy.SoundId == src.SoundId) then
			release()
		end
		muted = src
''')

# ---------------------------------------------------------------- Server/Services/MissionService
edit("Server/Services/MissionService.lua",
     '''		a.approach = Vector3.new(K.World.Runway.x, K.World.Street, K.World.Runway.z1)
''',
     '''		a.approach = Vector3.new(K.World.Runway.x, K.World.Street, K.World.Runway.z1)
		-- ''' + M + ''' (contract V2): the quest's ping goes to the runway's launch pad (stop on it: the car takes off)
		if K.Launch and K.Launch.Pads and K.Launch.Pads[1] then
			a.approach = K.Launch.Pads[1].pos
		end
''')

WHOLE = [
    "Shared/SkydiveConfig.lua", "Shared/Skydive.lua", "Server/Services/SkydiveService.lua",
    "Client/Controllers/SkydiveController.lua", "Client/UI/SkydiveHud.lua",
]


def main():
    bad = 0
    for rel in WHOLE:
        src = os.path.join(SRC, rel)
        dst = os.path.join(ST, "pre", "src", rel)
        os.makedirs(os.path.dirname(dst), exist_ok=True)
        shutil.copy2(src, dst)
    for rel, edits in EDITS.items():
        src = os.path.join(SRC, rel)
        raw = open(src, "rb").read()
        pre = os.path.join(ST, "pre", "src", rel)
        os.makedirs(os.path.dirname(pre), exist_ok=True)
        open(pre, "wb").write(raw)
        crlf = b"\r\n" in raw
        text = raw.decode("utf-8").replace("\r\n", "\n")
        for old, new in edits:
            n = text.count(old)
            if n != 1:
                print("FAIL %s: an anchor is there %d times: %r" % (rel, n, old[:70]))
                bad += 1
                continue
            text = text.replace(old, new)
        if crlf:
            text = text.replace("\n", "\r\n")
        out = os.path.join(ST, "src", rel)
        os.makedirs(os.path.dirname(out), exist_ok=True)
        open(out, "wb").write(text.encode("utf-8"))
        print("%-46s %7d -> %7d bytes, %d edits" % (rel, len(raw), len(text.encode("utf-8")), len(edits)))
    print("FAILED: %d" % bad if bad else "all anchors found once")
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
