# s4_economy.py  (contract S4, phase 1, 2026-11-24): THE ADVERSARIAL FARMER with Halo City's bank and two shops added.
# The game's own rules: a robbery pays its quest's reward (a bank $25,000; a shop BankHeist.pay: all N = $7,500) on the
# getaway's clear; a place's wait counts from that CLEAR (Missions/Rules.cooldownLeft: lastAt = the clear's time; bank 1,800 s,
# store 600 s); one robbery at a time (a take is refused while any quest runs). Robbery pay is quest pay: never multiplied
# (Shared/CashBoost: "Quests ... are never multiplied"), so the passes / timed boosts / Admin Abuse's x change nothing here.
# A robbery's cycle = time inside + the getaway (300 / 120 s) + 5 s (S1's model: the drive to the next place inside the
# getaway; a variant charges a drive between cities). The farmer: at every moment the place that is ready and pays the most a
# second of its cycle; nothing ready = he waits for the first. Simulated over 6 hours; the rate is the last 5 hours'.
#   python -I -B s4_economy.py
import json
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
TOOLS = os.path.normpath(os.path.join(HERE, ".."))

BANK_PAY, STORE_PAY = 25000, 7500
BANK_ESC, STORE_ESC = 300, 120
BANK_WAIT, STORE_WAIT = 1800, 600
EXTRA = 5.0
# a bank's time inside: the sidewalk to the lobby's hall door (33 studs), the walker's door-to-item (the course), back out
# through the hall with the beams off (153 studs), into the car (1 s): the walker's mean + 12.6 s at 16 studs/s
BANK_WALK = 2.1 + 9.5 + 1.0
CITY = {"downtown": "Downtown", "jackpot": "Jackpot", "coral": "Coral", "neon": "Neon", "summit": "Summit", "halo": "Halo",
        "minimart": "Downtown", "pawn": "Jackpot", "chips": "Jackpot", "surf": "Coral", "fish": "Neon", "electronics": "Neon",
        "ski": "Summit", "jeweler": "Summit", "aviator": "Cloud", "robots": "Halo", "balloons": "Halo"}


def places(include_halo, shop_kind="perfect"):
    bank = json.load(open(os.path.join(HERE, "s4_bank.json")))
    s2 = json.load(open(os.path.join(TOOLS, "s2_data", "s2_results.json")))
    shops = json.load(open(os.path.join(HERE, "s4_shops.json")))
    P = []
    for id_ in ("downtown", "jackpot", "coral", "neon", "summit"):
        P.append({"id": id_, "kind": "bank", "pay": BANK_PAY, "cycle": bank["ref"][id_]["mean"] + BANK_WALK + BANK_ESC + EXTRA, "wait": BANK_WAIT})
    for k, v in s2.items():
        P.append({"id": k, "kind": "store", "pay": STORE_PAY, "cycle": v[shop_kind]["mean"] + STORE_ESC + EXTRA, "wait": STORE_WAIT})
    if include_halo:
        P.append({"id": "halo", "kind": "bank", "pay": BANK_PAY, "cycle": bank["walker"]["mean"] + BANK_WALK + BANK_ESC + EXTRA, "wait": BANK_WAIT})
        for k in ("robots", "balloons"):
            P.append({"id": k, "kind": "store", "pay": STORE_PAY, "cycle": shops["sim"][k][shop_kind]["mean"] + STORE_ESC + EXTRA, "wait": STORE_WAIT})
    return P


def farm(P, hours=6.0, drive=0.0):
    # drive: s added to a cycle when the next place is in another city (the variant: the drive NOT inside the getaway)
    ready = {p["id"]: 0.0 for p in P}
    t, money, log, where = 0.0, 0.0, [], None
    end = hours * 3600
    warm = 3600.0
    earned_after = 0.0
    while t < end:
        best, rate = None, -1
        for p in P:
            if ready[p["id"]] <= t + 1e-9:
                c = p["cycle"] + (drive if (where and CITY[p["id"]] != where) else 0.0)
                r = p["pay"] / c
                if r > rate:
                    best, rate = (p, c), r
        if not best:
            t = min(ready.values())
            continue
        p, c = best
        t += c
        if t > end:
            break
        money += p["pay"]
        if t > warm:
            earned_after += p["pay"]
        ready[p["id"]] = t + p["wait"]
        where = CITY[p["id"]]
        log.append((round(t), p["id"]))
    return earned_after / ((end - warm) / 3600), log


def main():
    out = {}
    for label, inc in (("today", False), ("with Halo City's three", True)):
        for kind in ("perfect", "careful"):
            P = places(inc, kind)
            banks_only = [p for p in P if p["kind"] == "bank"]
            stores_only = [p for p in P if p["kind"] == "store"]
            r_all, log_all = farm(P)
            r_b, _ = farm(banks_only)
            r_s, _ = farm(stores_only)
            r_all_d, _ = farm(P, drive=40.0)
            r_s_d, _ = farm(stores_only, drive=40.0)
            out["%s / %s" % (label, kind)] = {"mixed": r_all, "banks_only": r_b, "stores_only": r_s, "mixed_drive40": r_all_d, "stores_drive40": r_s_d,
                                             "first_hour": log_all[:40]}
            print("%-24s %-8s  banks only $%7.0f/h   stores only $%7.0f/h   both $%7.0f/h   (a 40 s drive between cities: stores $%7.0f, both $%7.0f)" % (
                label, kind, r_b, r_s, r_all, r_s_d, r_all_d))
    # THE HALO-ONLY FARMER: the three alone (within 600 studs of each other: no drive), against the rotations above
    for kind in ("perfect", "careful"):
        P = [p for p in places(True, kind) if CITY[p["id"]] == "Halo"]
        r, log = farm(P)
        out["halo only / %s" % kind] = {"rate": r, "log": log[:30]}
        print("HALO CITY ONLY (%s): $%7.0f/h  cycles %s" % (kind, r, [(p["id"], round(p["cycle"], 1)) for p in P]))
    # the cooldown-bound arithmetic, stated: a bank is ready again 1,800 s after its clear, a store 600 s after
    P = places(True)
    for p in P:
        if p["id"] in ("halo", "robots", "balloons", "downtown", "jeweler"):
            print("  %-9s cycle %5.1f s, ready again %5.0f s after it starts" % (p["id"], p["cycle"], p["cycle"] + p["wait"]))
    with open(os.path.join(HERE, "s4_economy.json"), "w") as f:
        json.dump(out, f)
    print("written s4_economy.json")


if __name__ == "__main__":
    main()
