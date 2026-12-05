"""The film's loudness, by numbers (11-06, user: "For the cinematic make it volume leveled a lot better. It starts out REALLY loud ... The dialogue on
average is lower and not needed to adjust lower -> but still some volume is either too low so overall look at the volume and adjust accordingly. the
poliiceman talking volume is perfect for dialogue").

  python -I film_loudness.py plan   <saved dir>            from tools/film_timeline.lua's posts: which 0.1 s blocks of which files the film plays
                                                           -> admin-abuse/measure/plan.json (for tools/film_measure.lua)
  python -I film_loudness.py report <saved dir> [--gains g.json]
                                                           timeline x measured blocks = the film's loudness, 0.4 s windows (momentary,
                                                           K-weighted like LUFS, relative: Roblox's output level is unknown), per shot,
                                                           every voice line against what's under it; --gains: try new levels (name -> x)

Volume is taken as a straight amplitude factor (Sound.Volume 2 = +6 dB), an EqualizerSoundEffect's gains as dB on three bands split at 400 Hz and
4 kHz, every film sound flat (2D, CineAudio). Nothing here hears the sound: it ranks levels, it can't judge a sound.
"""
import json
import math
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
MEASURE = os.path.normpath(os.path.join(HERE, "..", "measure"))
BLOCK = 0.1


def load_timeline(saved):
    head = json.load(open(os.path.join(saved, "timeline_head.json")))
    frames = []
    for k in range(1, head["parts"] + 1):
        frames += json.load(open(os.path.join(saved, f"timeline_frames_{k}.json")))
    return head, frames


def lengths_of(saved):
    out = {}
    for f in sorted(os.listdir(saved)):
        if f.endswith("lengths.json"):
            out.update({int(k): v for k, v in json.load(open(os.path.join(saved, f))).items()})
    return out


def eff_pos(s, pos, length):
    """Where in its file a sound really is: a looped file with no region wraps at its length; a one-shot is silent past its end (None)."""
    if not length:
        return pos
    if s["looped"] and not s.get("region"):
        return pos % length
    if not s["looped"] and pos >= length:
        return None
    return pos


def plan(saved):
    head, frames = load_timeline(saved)
    lens = lengths_of(saved)
    need = {}  # id -> set of block indexes
    for t, row in frames:
        for idx, vol, speed, pos, *_ in row:
            s = head["sounds"][idx - 1]
            if not s["id"]:
                continue
            pos = eff_pos(s, pos, lens.get(s["id"], 0))
            if pos is None:
                continue
            b = int(math.floor(max(0.0, pos) / BLOCK))
            # the frame covers 1/30 s of film = speed/30 s of file
            b2 = int(math.floor(max(0.0, pos + speed / 30) / BLOCK))
            st = need.setdefault(s["id"], set())
            for x in range(b, b2 + 1):
                st.add(x)
    os.makedirs(MEASURE, exist_ok=True)
    if "--missing" in sys.argv:
        # only what no measure file has yet (and every block of an id with no length known)
        have = load_measure(saved)
        for i in list(need):
            got = have.get(i)
            if got:
                need[i] = {b for b in need[i] if str(b) not in got["blocks"] and (not got.get("length") or b * BLOCK < got["length"])}
                if not need[i]:
                    del need[i]
    items = [{"id": i, "blocks": sorted(v)} for i, v in sorted(need.items())]
    json.dump({"block": BLOCK, "items": items}, open(os.path.join(MEASURE, "plan.json"), "w"))
    total = sum(len(i["blocks"]) for i in items)
    print("ids", len(items), "blocks", total)
    for i in sorted(items, key=lambda x: -len(x["blocks"]))[:12]:
        print(" ", i["id"], len(i["blocks"]), "blocks", i["blocks"][0], "..", i["blocks"][-1])


def db(e):
    return 10 * math.log10(e) if e > 1e-15 else -150.0


def load_measure(saved):
    """Every measure file's blocks, merged by sound id (a later file adds blocks, it doesn't replace the id)."""
    m = {}
    for f in sorted(os.listdir(saved)):
        if "measure_" in f and f.endswith(".json"):
            for it in json.load(open(os.path.join(saved, f))):
                cur = m.setdefault(it["id"], {"id": it["id"], "length": it.get("length", 0), "blocks": {}})
                cur["length"] = it.get("length") or cur["length"]
                cur["blocks"].update(it.get("blocks") or {})
    return m


def block_energy(meas, s, pos, eq):
    """K-weighted mean square of sound s's file at file time pos (0 past a one-shot's end), its 3 bands through the EQ gains (dB); None = unmeasured."""
    sid = s["id"]
    it = meas.get(sid)
    if not it:
        return None
    pos = eff_pos(s, pos, it.get("length") or 0)
    if pos is None:
        return 0.0
    b = str(int(math.floor(max(0.0, pos) / BLOCK)))
    e = it["blocks"].get(b)
    if e is None:
        return None
    lo, mid, hi = e
    gl, gm, gh = eq
    return lo * 10 ** (gl / 10) + mid * 10 ** (gm / 10) + hi * 10 ** (gh / 10)


def report(saved, gains=None, quiet=False):
    head, frames = load_timeline(saved)
    meas = load_measure(saved)
    names = [s["name"] for s in head["sounds"]]
    voice_keys = {v[1] for v in head["voices"]}
    gains = gains or {}
    missing = set()
    # per frame (30/s): total energy, the voices' energy, the rest's, and who's loudest
    shot_list = sorted(head["shots"], key=lambda x: x[1])

    def shot_at(t):
        cur = shot_list[0][0]
        for sid, st, *_ in shot_list:
            if st <= t + 1e-9:
                cur = sid
        return cur

    per = []
    for t, row in frames:
        tot = vo = bed = 0.0
        top = []
        sg = gains.get("shot:" + shot_at(t), 1.0)
        for idx, vol, speed, pos, gl, gm, gh in row:
            s = head["sounds"][idx - 1]
            name = s["name"]
            g = gains.get(name, 1.0) * (1.0 if name in voice_keys else sg)
            e = block_energy(meas, s, pos, (gl, gm, gh))
            if e is None:
                missing.add(s["id"])
                continue
            e *= (vol * g) ** 2
            tot += e
            if name in voice_keys:
                vo += e
            else:
                bed += e
            top.append((e, name))
        top.sort(reverse=True)
        per.append((t, tot, vo, bed, top[:3]))
    # momentary: 0.4 s windows (12 frames), every 0.2 s
    def window(i, k):
        seg = per[max(0, i - 11): i + 1]
        return sum(x[k] for x in seg) / max(1, len(seg))
    shots = head["shots"]
    starts = [s[1] for s in shots] + [head["length"]]
    out = {"missing": sorted(missing)}
    rows = []
    for i in range(11, len(per), 6):
        t = per[i][0]
        rows.append((t, db(window(i, 1)), db(window(i, 2)), db(window(i, 3)), per[i][4]))
    out["momentary"] = rows
    # per shot: the loudest moment (momentary max) of everything and of the bed, the bed's average
    shot_rows = []
    for k, s in enumerate(shots):
        a, b = starts[k], starts[k + 1]
        ws = [r for r in rows if a <= r[0] - 0.2 < b]
        if not ws:
            continue
        shot_rows.append((s[0], a, b - a, max(r[1] for r in ws), max(r[3] for r in ws),
                          db(sum(10 ** (r[3] / 10) for r in ws) / len(ws))))
    out["shots"] = shot_rows
    # each voice line: its own level while it speaks (the loud half of its frames) and the bed under it
    vrows = []
    for at, which in head["voiceAt"]:
        v = head["voices"][which - 1]
        key, length = v[1], v[4]
        es, bs = [], []
        for t, row in frames:
            if at <= t < at + length:
                ev = 0.0
                eb = 0.0
                for idx, vol, speed, pos, gl, gm, gh in row:
                    s = head["sounds"][idx - 1]
                    e = block_energy(meas, s, pos, (gl, gm, gh))
                    if e is None:
                        continue
                    e *= (vol * gains.get(s["name"], 1.0)) ** 2
                    if s["name"] == key:
                        ev += e
                    elif s["name"] not in voice_keys:
                        eb += e
                es.append(ev)
                bs.append(eb * gains.get("shot:" + shot_at(t), 1.0) ** 2)
        if not es:
            continue
        loud = sorted(es, reverse=True)[: max(1, len(es) // 2)]
        speech = db(sum(loud) / len(loud))
        under = db(sum(bs) / len(bs))
        vrows.append((which, key, round(at, 2), v[2][:44], round(speech, 1), round(under, 1), round(speech - under, 1)))
    out["voices"] = vrows
    if not quiet:
        print("missing ids:", out["missing"])
        print("\nvoices (speech level while it talks, the bed under it, gap):")
        for r in vrows:
            print("  %d %-10s t%6.2f  %-46s speech %6.1f  bed %6.1f  gap %5.1f" % r)
        print("\nshots (len, momentary max all / bed, bed average):")
        for r in shot_rows:
            print("  %-10s t%6.2f len %4.2f  max %6.1f  bedmax %6.1f  bedavg %6.1f" % r)
    return out


def level(saved, ref_key="CopBoss", peak=-10.5, avg=-14.0, avg_from=1.2, gap=7.0):
    """Gains that level the film: every voice line up to the reference line's speech level (never down), every shot's bed (all but the voices)
    down so its momentary max stays under `peak` and, for shots of avg_from s or more, its average under `avg`; under a line the bed at least
    `gap` dB below the speech. Printed as JSON (name -> x, "shot:<id>" -> x), then the report with them."""
    base = report(saved, None, quiet=True)
    ref = [v for v in base["voices"] if v[1] == ref_key][0][4]
    gains = {}
    for which, key, at, text, speech, under, g in base["voices"]:
        if speech < ref - 0.3:
            gains[key] = round(10 ** ((ref - speech) / 20), 3)
    head, _ = load_timeline(saved)
    for sid, a, length, mx, bedmax, bedavg in base["shots"]:
        need = min(0.0, peak - bedmax)
        if length >= avg_from:
            need = min(need, avg - bedavg)
        if need < -0.2:
            gains["shot:" + sid] = round(10 ** (need / 20), 3)
    # the bed under each line: gap dB under the line's (new) speech level
    shot_list = sorted(head["shots"], key=lambda x: x[1])
    for which, key, at, text, speech, under, g in base["voices"]:
        new_speech = max(speech, ref)
        sid = [s[0] for s in shot_list if s[1] <= at + 1e-9][-1]
        cur = gains.get("shot:" + sid, 1.0)
        under_now = under + 20 * math.log10(cur)
        if under_now > new_speech - gap:
            want = cur * 10 ** ((new_speech - gap - under_now) / 20)
            gains["shot:" + sid] = round(want, 3)
    print(json.dumps(gains, indent=1, sort_keys=True))
    return gains


def main():
    cmd = sys.argv[1]
    saved = sys.argv[2]
    if cmd == "plan":
        plan(saved)
    elif cmd == "level":
        g = level(saved)
        json.dump(g, open(os.path.join(saved, "level_gains.json"), "w"), indent=1, sort_keys=True)
        print()
        report(saved, g)
    elif cmd == "report":
        gains = None
        if "--gains" in sys.argv:
            gains = json.load(open(sys.argv[sys.argv.index("--gains") + 1]))
        out = report(saved, gains)
        if "--momentary" in sys.argv:
            print("\nmomentary (t, all, voices, bed, top 3):")
            for t, a, v, b, top in out["momentary"]:
                print("  %6.2f %6.1f %6.1f %6.1f  %s" % (t, a, v, b, ", ".join("%s %.1f" % (n, db(e)) for e, n in top)))


if __name__ == "__main__":
    main()
