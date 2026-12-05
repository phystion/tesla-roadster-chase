# [UPDATE TREES\races\tools\server_race_model.py (server agent, 2026-11-06): adversarial race pay model, numbers = RaceConfig.Pay.
# Two friends farm custom races back to back for an hour (they trade wins or not: the pair average of 1st and 2nd), the
# fastest strategy (the longest pay per cycle overhead, a car much faster than AvgSpeed), every multiplier (2x Cash pass).
# Compared with chase pay (CLAUDE.md 11-06 money block: NORMAL ~1.2k / min, HARD ~2.5k / min for a strong player, no pass).
# Run: python -I server_race_model.py
PerMinute, AvgSpeed, MinM, MaxM = 1000, 100, 0.5, 5
Shares = [1, 0.75, 0.6, 0.5, 0.42, 0.36, 0.31, 0.27]
SoloShare, CustomShare, Decay, HalfLife, Floor, Round = 0.6, 0.5, 0.85, 900, 0.15, 10
CountIn, GridHold, ReturnDelay = 3, 2.5, 6
LOBBY = 6  # s: re-create the lobby, invite, accept, START (a practised pair)


def rnd(x):
    return int(x / Round + 0.5) * Round


def pay_minutes(length):
    return min(MaxM, max(MinM, length / AvgSpeed / 60))


def reward(kind, pos, racers, length, mult=1.0):
    share = Shares[pos - 1]
    if kind == "Scheduled":
        if racers <= 1:
            share *= SoloShare
    else:
        if racers < 2:
            return 0
        share *= CustomShare * mult
    return rnd(PerMinute * pay_minutes(length) * share)


def farm(length, speed, hours=1.0, pass_multi=1.0, trade=True):
    """Per player: $ per minute over `hours` of back-to-back custom races between two friends."""
    race_s = length / speed
    cycle = race_s + CountIn + GridHold + ReturnDelay + LOBBY
    t, n, tn, total, races = 0.0, 0.0, 0.0, 0.0, 0
    while t + cycle <= hours * 3600:
        t += cycle
        count = n * 0.5 ** ((t - tn) / HalfLife)
        mult = max(Floor, Decay ** count)
        pos = 1 + (races % 2) if trade else 1
        total += reward("Custom", pos, 2, length, mult) * pass_multi
        n, tn = count + 1, t
        races += 1
    return total / (hours * 60), races, cycle


print("Custom farm, two friends, 1 hour, per player (trading wins), no pass:")
print("  race length  car speed  cycle s  races  $/min   (first race pays 1st / 2nd)")
for length in (3000, 6000, 12000, 30000):
    for speed in (100, 150, 200):
        per_min, races, cycle = farm(length, speed)
        print(f"  {length:>6} st   {speed:>4} st/s  {cycle:6.0f}  {races:>5}  {per_min:6.0f}   ({reward('Custom', 1, 2, length)} / {reward('Custom', 2, 2, length)})")
best = max(((farm(L, s)[0], L, s) for L in range(1000, 40001, 1000) for s in (100, 150, 200, 250)))
print(f"Best custom farm: ${best[0]:.0f}/min (length {best[1]}, speed {best[2]}); x2 Cash pass: ${best[0]*2:.0f}/min")
print("Winner every time (the partner always lets them win):", f"{farm(30000, 250, trade=False)[0]:.0f}/min")
print("Second hour (the count already high):", f"{farm(30000, 250, hours=2)[0]*2 - farm(30000, 250, hours=1)[0]:.0f}/min")
print()
print("Scheduled race (every 15 min, not farmable): 1st / 2nd / solo")
for length in (3000, 6000, 12000):
    w1, w2, solo = reward("Scheduled", 1, 8, length), reward("Scheduled", 2, 8, length), reward("Scheduled", 1, 1, length)
    print(f"  {length:>6} st: {w1} / {w2} / {solo}   over 15 min of play: ${w1/15:.0f}/min for a win")
print()
print("Chase (CLAUDE.md 11-06): NORMAL ~1200 $/min, HARD ~2500 $/min (strong player, no pass)")
