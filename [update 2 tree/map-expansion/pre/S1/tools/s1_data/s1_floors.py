# s1_floors.py  (contract S1, phase 1, 2026-11-23): THE RULES' NUMBERS and the floors the plan picture shows, as data.
# One source for s1_sim.py (the guard, the sight, the scripted thieves), s1_plan.py (the picture) and the design note
# (reports/S1_design.md states the same numbers). Phase 2 turns FLOORS into Shared/BankHeist.Store.Shops rows and
# store_floors.lua rows (the builder's), and RULES into BankHeist.Guard / BankHeist.Rules.store.
#
# THE FRAME (every store's, unchanged): u across the shop, to the right of someone facing the door from the street;
# d into the shop from the sidewalk's inner edge; heights over the shop's floor. Angles in degrees: 0 = +u, 90 = +d.
# WHOSE: every number in this file is the S1 agent's unless a line says otherwise.

ROOM_D0 = 4.0  # the front wall's inner face (the kit's wall plane is d 2, the wall behind it d 3 .. 4: as today)

RULES = {
    # the user's (2026-11-21 / 11-23): a store pays Reward, all N items pay FullBonus x Reward, fewer the same share each
    "reward": 5000, "full_bonus": 1.5, "escape": 120, "cooldown": 600,
    # the body (Shared/BankHeist.Body, today's) and a player's walk (Roblox's 16; the heist walker's)
    "body_radius": 0.9, "body_tall": 5.3, "player_speed": 16.0,
    # THE ROOM
    "ceiling": 16.5,  # clear height over the floor (the contract: at least 16; today 10)
    "tall": 6.5,  # a block this tall or taller hides a body and stops his sight (shelves are 7.5; counters 3.25 do not)
    "shelf": 7.5,
    # TAKING
    "take_reach": 4.0,  # studs from the item's spot the prompt shows within (the server allows take_server)
    "take_server": 6.5,
    "take_all": 24.0,  # s of holding for ALL of a store's items: one item's hold = take_all / N (N 8: 3 s)
    "take_hold": 3.0,  # (set per floor by the sim: take_all / N)
    "take_gap_share": 0.8,  # the server refuses a take sooner than this share of the hold after the last one
    # THE GUARD
    "guard_tall": 7.06,  # the game's people (Robloxian 2.0 x 1.3)
    "guard_walk": 6.0,  # studs/s on his round (the game's pedestrians walk 7)
    "guard_run": 21.0,  # studs/s in a chase (a player runs 16)
    "guard_carry": 12.0,  # studs/s with a player over his shoulder
    "turn_rate": 150.0,  # degrees/s at a stop
    "fillet": 2.0,  # studs: the corners of his round are rounded this much
    "sight_range": 26.0,  # studs: the torch's cone
    "sight_half_angle": 32.0,  # degrees either side of where the torch points (a 64 degree cone)
    "sweep_amp": 20.0,  # degrees: the torch swings this far either side of his way as he walks...
    "sweep_period": 3.2,  # ...there and back in this many seconds (never at a stop)
    "near_radius": 5.0,  # studs: all round him, with a clear line (nobody tails him at arm's length)
    "notice": 0.6,  # s in his sight (while carrying) before the "!"
    "notice_drain": 1.2,  # s for a full meter to empty once out of sight
    "alert": 0.5,  # s the "!" stands before he runs
    "chase_sight": 45.0,  # studs: in a chase a clear line is enough, whichever way he faces
    "lost": 3.0,  # s without a clear line before he gives up
    "catch_reach": 3.5,  # studs (flat) to grab
    "catch_up": 9.0,  # studs: a body up to this far over his feet is still caught (no shelf top is safe)
    "high_feet": 4.5,  # studs: feet this far over the floor (on a shelf, at the top of a jump) are seen over shelves
    "grab": 0.6,  # s to lift the player onto his shoulder
    "put_down": 0.5,  # s to set them down outside the door
    "put_down_d": -2.0,  # where: on the sidewalk, this d in front of the door (the shop's box starts at d 2)
    "server_near": 120.0,  # studs from a store's frame: the server steps its guard only with a player this near
    "draw_behind": 0.12,  # s: clients draw a chasing guard this far behind the server (the fast-NPC note)
    "front_top": 18.5,  # the shop front's top over the floor (the kit's 15 + the sign band)
    "light_range": 12.0,  # studs: the one real SpotLight in his hand, at most (the lit fan is drawn, not a light)
    "fan_beams": 14,  # the lit fan: this many flat beams, each cut where his sight is cut
    # the scripted thieves (s1_sim.thief): name -> (s, studs) kept clear of the light. "perfect" = the quickest there
    # is (a tick and a stud to spare); "careful" = someone who wants a second and a half and two studs to spare
    "thieves": {"perfect": (0.14, 1), "careful": (1.5, 2)},
    "thief_max_s": 150.0, "phases": 8,
}


def blk(name, u0, u1, d0, d1, h=7.5, kind="shelf", **kw):
    b = {"name": name, "u0": u0, "u1": u1, "d0": d0, "d1": d1, "h": h, "kind": kind}
    b.update(kw)
    return b


def item(name, u, d, n):
    return {"name": name, "u": u, "d": d, "n": n}


def wp(u, d, look=None):
    w = {"u": u, "d": d}
    if look is not None:
        w["look"] = look
    return w


FLOORS = {}

# ---------------------------------------------------------------------------------------------------------------
# MINI MART (downtown1, Downtown): THE AISLES. Three gondolas front to back, four aisles, a cross aisle at the
# front (the counter and its till by the door) and one at the back (the coolers along the back wall). The middle
# gondola has a gap. The guard walks the aisles in turn, up one and down the next, and back along the front.
# ---------------------------------------------------------------------------------------------------------------
FLOORS["minimart"] = {
    "id": "downtown1", "name": "MINI MART", "city": "Downtown", "trade": "groceries",
    "U": 20.5, "D": 38.0, "door": (-6.25, -2.25), "kit": "M",
    "outer": {"u": 22.5, "d1": 39.0},
    "blocks": [
        blk("WallShelfL", -20.5, -19.3, 14, 30, kind="wallshelf"),
        blk("Gondola1", -12.5, -10.5, 14, 29),
        blk("Gondola2a", -1, 1, 14, 20),
        blk("Gondola2b", -1, 1, 23, 29),
        blk("Gondola3", 10.5, 12.5, 14, 29),
        blk("FridgeR", 19.3, 20.5, 14, 30, kind="fridge"),
        blk("Coolers", -14, 14, 36.6, 38, h=9.0, kind="fridge"),
        blk("Counter", 8, 19, 6.5, 9, h=3.25, kind="counter"),
        blk("Stand", -16, -13, 5.5, 8, h=3.0, kind="low"),
    ],
    "items": [
        item("soda", -19.3, 24, (1, 0)),
        item("crisps", -12.5, 18, (-1, 0)),
        item("cereal", -10.5, 26, (1, 0)),
        item("tins", -1, 16.5, (-1, 0)),
        item("sweets", 1, 26, (1, 0)),
        item("coffee", 10.5, 18, (-1, 0)),
        item("milk", 4, 36.6, (0, -1)),
        item("juice", 19.3, 22, (-1, 0)),
    ],
    "route": [
        wp(-15.9, 11.5, look=[(0, 0.8)]),
        wp(-15.9, 32.8),
        wp(-5.75, 32.8),
        wp(-5.75, 11.5, look=[(-90, 1.0)]),
        wp(5.75, 11.5),
        wp(5.75, 32.8, look=[(180, 0.8)]),
        wp(15.9, 32.8),
        wp(15.9, 11.5, look=[(90, 0.8)]),
    ],
    "piers": [(-8, -7), (7, 8)],
    "lot": {"u0": -32.6, "u1": 29.4, "d0": 0.0, "d1": 43.0, "note": "the old walk-in garage's lot (0 parts in it, 11-21)"},
    "today": {"u": 15.6, "d0": 0.15, "d1": 27.0},
}

# ---------------------------------------------------------------------------------------------------------------
# CHIP EXCHANGE (jackpot2, Jackpot City): THE WHEEL. One big room round the cashier's cage in its middle (tall: it
# hides a body); banks of slot machines stand out from both side walls and make bays; prize shelves along the back.
# The guard walks round the cage and stops to look into a bay on each side. Ten items, most of them in the bays.
# ---------------------------------------------------------------------------------------------------------------
FLOORS["chips"] = {
    "id": "jackpot2", "name": "CHIP EXCHANGE", "city": "Jackpot City", "trade": "casino chips, prizes",
    "U": 28.0, "D": 45.0, "door": (-6.25, -2.25), "kit": "M",
    "outer": {"u": 30.0, "d1": 46.0},
    "blocks": [
        blk("Cage", -7, 7, 18, 30, h=9.0, kind="cage"),
        blk("Ledge", -7, 7, 16.5, 18, h=3.25, kind="counter"),
        blk("SlotsL1", -28, -21, 14, 16.5, kind="slots"),
        blk("SlotsL2", -28, -21, 24.5, 27, kind="slots"),
        blk("SlotsL3", -28, -21, 35, 37.5, kind="slots"),
        blk("SlotsR1", 21, 28, 11, 13.5, kind="slots"),
        blk("SlotsR2", 21, 28, 21.5, 24, kind="slots"),
        blk("SlotsR3", 21, 28, 32, 34.5, kind="slots"),
        blk("Prizes", -16, 16, 43.6, 45, h=9.0, kind="wallshelf"),
        blk("TableL", -19, -14, 6.5, 10.5, h=3.2, kind="low"),
        blk("TableR", 13, 18, 6.5, 10.5, h=3.2, kind="low"),
    ],
    "items": [
        item("chip rack", -28, 9, (1, 0)),
        item("dice", -24.5, 16.5, (0, 1)),
        item("card deck", -28, 31, (1, 0)),
        item("token bucket", -24.5, 37.5, (0, 1)),
        item("gold 7", -8, 43.6, (0, -1)),
        item("trophy", 10, 43.6, (0, -1)),
        item("chip rack", 28, 28, (-1, 0)),
        item("dice", 24.5, 21.5, (0, -1)),
        item("card deck", 28, 7, (-1, 0)),
        item("cash tray", 7, 24, (1, 0)),
    ],
    "route": [
        wp(-14, 12.5),
        wp(-14, 20.5, look=[(180, 0.8)]),
        wp(-14, 37),
        wp(14, 37),
        wp(14, 28, look=[(0, 0.8)]),
        wp(14, 12.5),
    ],
    "piers": [(-23, -22), (-8, -7), (7, 8), (22, 23)],
    "lot": {"u0": -44.5, "u1": 44.5, "d0": 6.0, "d1": 95.0, "note": "the lot of FillJ.J_069 (89 x 89)"},
    "today": {"u": 15.6, "d0": 0.15, "d1": 31.5},
}

# ---------------------------------------------------------------------------------------------------------------
# JEWELER (summit2, Summit City): THE SHOWROOM. An open room: low glass cases in a U (they stop nobody's eyes), the
# staff lanes behind them, four pillars and a tall showcase as the only cover inside the U, wall cabinets at the
# back. The guard walks the floor inside the U, then round behind the cases. Six items on the cases, each a longer take.
# ---------------------------------------------------------------------------------------------------------------
FLOORS["jeweler"] = {
    "id": "summit2", "name": "JEWELER", "city": "Summit City", "trade": "jewellery",
    "U": 20.5, "D": 36.0, "door": (-6.25, -2.25), "kit": "M",
    "outer": {"u": 22.5, "d1": 37.0},
    "blocks": [
        blk("CaseL", -15, -12.5, 11, 28, h=3.25, kind="case"),
        blk("CaseB", -15, 15, 28, 30.5, h=3.25, kind="case"),
        blk("CaseR", 12.5, 15, 11, 28, h=3.25, kind="case"),
        blk("Pillar1", -7.5, -5, 11.75, 14.25, h=16.5, kind="pillar"),
        blk("Pillar2", 5, 7.5, 11.75, 14.25, h=16.5, kind="pillar"),
        blk("Pillar3", -7.5, -5, 21.25, 23.75, h=16.5, kind="pillar"),
        blk("Pillar4", 5, 7.5, 21.25, 23.75, h=16.5, kind="pillar"),
        blk("Showcase", -2, 2, 16.5, 19, h=7.5, kind="shelf"),
        blk("Cabinets", -10, 10, 34.8, 36, h=9.0, kind="wallshelf"),
    ],
    "items": [
        item("ring box", -13.75, 15, (0, 0)),
        item("necklace", -13.75, 24, (0, 0)),
        item("watch", -6, 29.25, (0, 0)),
        item("tiara", 6, 29.25, (0, 0)),
        item("bracelet", 13.75, 24, (0, 0)),
        item("gem", 13.75, 15, (0, 0)),
    ],
    "route": [
        wp(-10, 8.5),
        wp(-10, 25.5),
        wp(10, 25.5, look=[(90, 0.8)]),
        wp(10, 8.5),
        wp(17.75, 8.5),
        wp(17.75, 32.65),
        wp(-17.75, 32.65),
        wp(-17.75, 8.5, look=[(0, 0.8)]),
    ],
    "piers": [(-8, -7), (7, 8)],
    "lot": {"u0": -33.0, "u1": 33.0, "d0": 6.0, "d1": 72.0, "note": "the lot of FillEE.EE_045 (66 x 66)"},
    "today": {"u": 15.6, "d0": 0.15, "d1": 33.5},
}
