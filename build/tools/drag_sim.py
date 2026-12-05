"""1D drag-race model of the Roadster drivetrain: the old 4-speed (Sport feel, Stock tier) vs
the single-speed constant-power motor, to pick CarFeelConfig.Gearbox.BaseShare. No tyre slip /
TCS (both share those losses); pedal ramp, shift cuts, limiter hold and bog are modelled."""
import math

DT = 1 / 240
REDLINE = 8000
TRANS = 5200
RL_TQ = 0.74
B = 0.84


def old_curve(rpm):
    x = rpm / 1000
    m, p = TRANS / 1000, REDLINE / 1000
    n, q, M = 1.0, RL_TQ, 1.0
    inner = (q - n) / (B ** p - B ** m) * (B ** x - B ** m) + n
    f = min(max(M - inner, 0), M)
    return 1.0 - f


def run_old(top, accel, tier_shift=1.1, stutter=0.85, ratios=(2.4, 1.65, 1.25, 1.0)):
    vrl = top * 1.02  # speed at redline in top gear (ratio 1)
    a0 = accel * 1.84  # launch accel in 1st
    v, t, gear, ped = 0.0, 0.0, 0, 0.0
    shift_until, last_shift, up_since, lim_hits = -1, -9, None, 0
    lim_cut_until, lim_on_until = -1, -1
    bog_dur = 0.2 * stutter
    bog_until = bog_dur
    times = {}
    while t < 12:
        ped = min(1.0, ped + 7.2 * DT)
        r = ratios[gear]
        rpm = v / vrl * REDLINE * r
        # shifting
        drive = 1.0
        if t < shift_until:
            drive = 0.0
        else:
            if gear < len(ratios) - 1:
                up = 0.98 * REDLINE
                if rpm > up:
                    up_since = up_since if up_since is not None else t
                else:
                    up_since = None
                hold = lim_hits < 1 and (t - (up_since if up_since is not None else t)) < 0.2
                if rpm > up and not hold and t - last_shift > 0.35:
                    shift_until = t + 0.15 * tier_shift
                    last_shift = t
                    gear += 1
                    lim_hits = 0
                    up_since = None
                    drive = 0.0
                # limiter (below top gear)
                if drive and rpm >= REDLINE - 40 and t >= lim_on_until:
                    lim_cut_until = t + 0.04
                    lim_on_until = lim_cut_until + 0.07
                    lim_hits += 1
                if t < lim_cut_until:
                    drive = 0.0
        tq = old_curve(min(rpm, REDLINE)) if rpm < REDLINE else (old_curve(REDLINE) if gear == len(ratios) - 1 else 0)
        a = a0 * (r / ratios[0]) * tq * ped * drive
        if t < bog_until:
            a *= 1 - 0.3 * stutter * (bog_until - t) / bog_dur
        vmax = vrl / r  # the hinge's target speed in this gear
        if v >= vmax:
            a = min(a, 0)
        v = min(v + a * DT, vmax) if a > 0 else v
        t += DT
        for k in (48, 80, 118):
            if k not in times and v >= k:
                times[k] = t
    times["top"] = v
    return times


def run_new(top, accel, share, fall=1.0):
    vrl = top * 1.02
    a0 = accel * 1.84
    vb = share * vrl
    v, t, ped = 0.0, 0.0, 0.0
    times = {}
    while t < 12:
        ped = min(1.0, ped + 7.2 * DT)
        tq = min(1.0, (vb / max(v, 1e-6)) ** fall)
        a = a0 * tq * ped
        v = min(v + a * DT, vrl)
        t += DT
        for k in (48, 80, 118):
            if k not in times and v >= k:
                times[k] = t
    times["top"] = v
    return times


def fmt(d):
    return " / ".join(f"{d.get(k, float('nan')):.2f}" for k in (48, 80, 118)) + f"  top {d['top']:.1f}"


if __name__ == "__main__":
    for name, top, accel, ts, st in (("Stock", 120, 38, 1.1, 0.85), ("Hyper", 140, 48, 0.7, 1.4), ("maxed Hyper", 180, 63, 0.7, 1.4)):
        o = run_old(top, accel, ts, st)
        print(f"{name:12s} old 4-speed   {fmt(o)}")
        for share in (0.2, 0.22, 0.24, 0.26, 0.28):
            n = run_new(top, accel, share)
            err = sum(((n[k] - o[k]) / o[k]) ** 2 for k in (48, 80, 118))
            print(f"{'':12s} share {share:.2f}  {fmt(n)}   err {err:.4f}")
        for fall in (0.8, 0.9):
            for share in (0.2, 0.22, 0.24):
                n = run_new(top, accel, share, fall)
                err = sum(((n[k] - o[k]) / o[k]) ** 2 for k in (48, 80, 118))
                print(f"{'':12s} share {share:.2f} fall {fall}  {fmt(n)}   err {err:.4f}")
