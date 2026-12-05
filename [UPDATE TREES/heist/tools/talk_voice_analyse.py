"""TALK tool: the numbers behind TalkPanel.VOICE, measured from the four voice sounds (user, 2026-11-06: "just use a
reverb, higher pitched, faster sfx of the 4 sounds i gave you", after "These vocal chops sound so weird and are so fast":
the sounds play WHOLE, one after another; then "i dont like the super higher pitched voice, slightly higher pitch use for
girls and slightly lower pitch use for guys": two voices, each sound at PlaybackSpeed = the voice's pitch x its own
factor, so the pace follows the pitch; then "make girl npcs pitched higher then they are now and guy npcs should be
pitched like the girl ones are": women x1.25, men x1.1).

Input: a folder with voice_<id>.txt files from tools/talk_voice_export.lua (Studio: AudioPlayer:GetWaveformAsync, 32 kHz).

Per sound:
  * its length, and its quiet lead-in and tail (the smoothed 5 ms RMS under EDGE_DB of its loudest moment; PRE s kept
    before the first sound, POST s after the last for its decay): `from` / `to`, the part played. The sound is otherwise
    whole, except where CUT starts one later (5646714647 at 0.390 s: its first syllables glide down from ~299 Hz, an
    octave over the rest of it, and at its factor they squeaked ~7 semitones over the other sounds; coordinator,
    2026-11-06). (Their lead-ins and tails are room noise and breath at -28 .. -38 dB, up to 0.48 s: kept, they put pauses
    of up to 0.43 s between two sounds, which reads as the voice stopping mid-line.)
  * its loudness: RMS over 50 ms windows (12.5 ms hop) of that part, gated (windows under -50 dBFS dropped, then those
    10 dB under the mean of the rest), so every sound can be levelled: Volume = level / rms;
  * its natural pitch: per syllable (5 ms RMS envelope, peaks over 32 % of its loudest, split at the valleys) the YIN
    pitch (30 ms window, 2.5 ms hop, 90 - 650 Hz) of its voiced frames, the octave settled by subharmonic summation on the
    syllable's spectrum (YIN alone takes some of these an octave off); the sound's pitch = the median over its syllables
    weighted by length x loudness (p10 / p90 too), and its syllables a second;
  * as heard in each voice (speed = the voice's pitch x the sound's factor): length / speed, pitch x speed (per syllable
    too), syllables a second x speed, and its brightness: the spectral centroid and the share of energy above 2.5 kHz
    as heard (40 ms Hann frames every 5 ms, energy-weighted over the frames within 30 dB of its loudest; the whole part
    played, its first 0.2 s and its last 0.25 s). A speed scales every frequency, so a sound sped up ~2x (5646714647
    at its factor 1.94) doubles its formants: it was the bright, piercing one (52 % of its energy over 2.5 kHz for
    women at x1.1 against 2 - 11 % for the others) and is switched off (OFF; TalkPanel `off = true`).
Then the reference (110943912384377, the user's earlier "like" sound) for comparison, and per voice renders of 5 typical
lines the way TalkPanel plays them (each line opens on the next sound in turn, the sounds one after another, each
starting `join` s before the last one ends, everything faded over `fade` once the line is fully shown), dry: how much of
the reveal is silent (10 ms windows under -12 dB of the level: the sounds' own gaps between words count), the longest
silence, each sound's loudness as played (spread, dB re the level).
Usage: python -I talk_voice_analyse.py <folder> [--pitch f=1.25,m=1.1] [--factor 5646714647=1.94]
       [--cut 5646714647=0.39] [--off 5646714647 | --off none] [--values out.py]   (out.py: PITCH, FACTOR, CUT, OFF, FILES)
"""
import glob
import math
import os
import sys

import numpy as np

VOICE_IDS = [117138471132867, 78566355879660, 136969027013552, 5646714647]
REF_ID = 110943912384377
YIN_THR = 0.12
FMIN, FMAX = 90.0, 650.0
EDGE_DB = -24.0  # the quiet lead-in / tail: the smoothed 5 ms RMS under this re the sound's loudest moment
PRE, POST = 0.015, 0.04  # s kept before the first sound over EDGE_DB and after the last one
LEVEL = 0.085  # RMS every sound is levelled to (TalkPanel.VOICE.level)
JOIN = 0.03  # s (as heard): the next sound starts this long before the last one ends (TalkPanel.VOICE.join)
FADE = 0.08  # s: the voice's fade once a line is fully shown (TalkPanel.VOICE.fade)
PITCH = {"f": 1.25, "m": 1.1}  # the voices (TalkPanel.VOICE.pitch): women's and men's PlaybackSpeed x the recordings
FACTOR = {5646714647: 1.94}  # a sound's own factor on top (TalkPanel.VOICE.files[i].factor; missing = 1)
CUT = {5646714647: 0.390}  # a sound that starts later than its quiet lead-in (s): its octave-high opening never plays
OFF = {5646714647}  # sounds switched off (TalkPanel `off = true`): measured, never in a render
SPLIT = 2500.0  # Hz (as heard): the brightness share is the energy above this
VOICE_NAME = {"f": "women", "m": "men"}
CPS = 44.0
PAUSE = {",": 0.11, ";": 0.14, ":": 0.14, ".": 0.24, "!": 0.24, "?": 0.24}
LINES = [
    "So you're the one who took The Boss's Roadster. Bold move!",
    "Cops are on every road, so skip them. Hop my pads, grab every token!",
    "Key. Kenji. Garage roof. Go.",
    "Impossible! Beaten by my own invention! And a little by Nova.",
    "A thousand cars parked, never one this famous. Wow, that paint!",
]


def load(path):
    with open(path, "r", encoding="ascii") as f:
        rate = int(f.readline())
        length = float(f.readline())
        n = int(f.readline())
        data = np.array([int(v) for v in f.read().strip().split(",")], dtype=np.float64) / 32767.0
    assert len(data) == n, (path, len(data), n)
    return rate, length, data


def envelope(x, rate):
    hop = int(rate * 0.005)
    n = len(x) // hop
    env = np.sqrt(np.mean(x[: n * hop].reshape(n, hop) ** 2, axis=1))
    sm = np.convolve(np.pad(env, 1, mode="edge"), np.ones(3) / 3, mode="valid")
    return env, sm, hop


def edges(x, rate):
    """the part played: from the first smoothed 5 ms window over EDGE_DB of the loudest (less PRE) to the last (plus POST)"""
    env, sm, hop = envelope(x, rate)
    thr = env.max() * 10 ** (EDGE_DB / 20)
    on = np.where(sm > thr)[0]
    a = max(0.0, on[0] * hop / rate - PRE)
    b = min(len(x) / rate, (on[-1] + 1) * hop / rate + POST)
    return a, b


def gated_rms(y, rate):
    win, hop = int(rate * 0.05), int(rate * 0.0125)
    if len(y) <= win:
        return float(np.sqrt(np.mean(y ** 2)))
    pw = np.array([np.mean(y[i : i + win] ** 2) for i in range(0, len(y) - win + 1, hop)])
    pw = pw[pw > 10 ** (-50 / 10)]
    if len(pw) == 0:
        return float(np.sqrt(np.mean(y ** 2)))
    pw = pw[pw > pw.mean() * 10 ** (-10 / 10)]
    return float(np.sqrt(pw.mean()))


def syllables(sm, hop, rate):
    mx = sm.max()
    peaks = [i for i in range(1, len(sm) - 1) if sm[i] >= sm[i - 1] and sm[i] > sm[i + 1] and sm[i] > mx * 0.32]
    merged = []
    for p in peaks:
        if merged and (p - merged[-1]) * hop / rate < 0.035:
            if sm[p] > sm[merged[-1]]:
                merged[-1] = p
        else:
            merged.append(p)
    out = []
    for k, p in enumerate(merged):
        if k > 0:
            a = merged[k - 1] + int(np.argmin(sm[merged[k - 1] : p + 1]))
        else:
            a = p
            while a > 0 and sm[a - 1] < sm[a] and sm[a] > mx * 0.1:
                a -= 1
        if k + 1 < len(merged):
            b = p + int(np.argmin(sm[p : merged[k + 1] + 1]))
        else:
            b = p
            while b < len(sm) - 1 and sm[b + 1] < sm[b] and sm[b] > mx * 0.1:
                b += 1
        out.append({"a": a * hop / rate, "b": (b + 1) * hop / rate, "peak": float(sm[p] / mx)})
    return out


def yin_track(x, rate, hop_s=0.0025, win_s=0.03):
    W = int(rate * win_s)
    hop = int(rate * hop_s)
    tmin, tmax = int(rate / FMAX), int(rate / FMIN)
    frames = []
    for start in range(0, len(x) - W - tmax, hop):
        seg = x[start : start + W + tmax]
        base = seg[:W]
        e = float(np.sqrt(np.mean(base ** 2)))
        if e < 1e-5:
            frames.append({"t": (start + W / 2) / rate, "e": e, "f0": 0.0, "ap": 1.0})
            continue
        d = np.empty(tmax + 1)
        d[0] = 0.0
        for tau in range(1, tmax + 1):
            diff = base - seg[tau : tau + W]
            d[tau] = np.dot(diff, diff)
        cum = np.cumsum(d[1:])
        dn = np.ones(tmax + 1)
        with np.errstate(divide="ignore", invalid="ignore"):
            dn[1:] = np.where(cum > 0, d[1:] * np.arange(1, tmax + 1) / cum, 1.0)
        pick = None
        for tau in range(tmin, tmax):
            if dn[tau] < YIN_THR:
                while tau + 1 < tmax and dn[tau + 1] < dn[tau]:
                    tau += 1
                pick = tau
                break
        if pick is None:
            pick = tmin + int(np.argmin(dn[tmin:tmax]))
        a, b, c = dn[pick - 1], dn[pick], dn[pick + 1]
        den = a - 2 * b + c
        off = float(np.clip(0.5 * (a - c) / den, -0.5, 0.5)) if abs(den) > 1e-12 else 0.0
        frames.append({"t": (start + W / 2) / rate, "e": e, "f0": rate / (pick + off), "ap": float(dn[pick])})
    return frames


def wmedian(vals, weights):
    order = np.argsort(vals)
    v, w = np.asarray(vals)[order], np.asarray(weights)[order]
    c = np.cumsum(w)
    return float(v[np.searchsorted(c, c[-1] / 2)])


def wpercentile(vals, weights, q):
    order = np.argsort(vals)
    v, w = np.asarray(vals)[order], np.asarray(weights)[order]
    c = np.cumsum(w)
    return float(v[min(len(v) - 1, np.searchsorted(c, c[-1] * q))])


def spectrum(x, rate, t0, t1):
    seg = x[int(t0 * rate) : int(t1 * rate)]
    N = 1 << 15
    mag = np.abs(np.fft.rfft(seg * np.hanning(len(seg)), n=N))
    return mag, rate / N


def shs_score(mag, df, f):
    s = 0.0
    for h in range(1, 9):
        fh = h * f
        if fh > 5000:
            break
        lo, hi = int(fh * 0.98 / df), int(fh * 1.02 / df) + 1
        s += 0.84 ** (h - 1) * float(mag[lo:hi].max())
    return s


def settle_octave(x, rate, t0, t1, f0):
    """the octave of f0 by subharmonic summation: f0, f0 / 2 or 2 f0, whichever the spectrum's harmonics fit best"""
    mag, df = spectrum(x, rate, t0, t1)
    cands = [c for c in (f0, f0 / 2, f0 * 2) if FMIN <= c <= FMAX]
    scores = {c: shs_score(mag, df, c) for c in cands}
    return max(cands, key=lambda c: scores[c])


def pitch_of(x, rate, a, b):
    """(pitch, p10, p90, syllables a second, [(t0, t1, f0)]): per syllable inside a..b"""
    _, sm, hop = envelope(x, rate)
    syl = [s for s in syllables(sm, hop, rate) if s["b"] > a and s["a"] < b]
    frames = yin_track(x, rate)
    emax = max(fr["e"] for fr in frames) if frames else 1.0
    got = []
    for sy in syl:
        # (only frames inside the part played: a syllable a cut runs through counts from the cut)
        vf = [fr for fr in frames if max(sy["a"], a) <= fr["t"] <= min(sy["b"], b) and fr["ap"] < 0.2 and fr["e"] > emax * 0.2]
        if len(vf) < 4:
            continue
        m0 = wmedian([fr["f0"] for fr in vf], [fr["e"] ** 2 for fr in vf])
        clean = []
        for fr in vf:
            f0 = fr["f0"]
            r = f0 / m0
            if 1.75 < r < 2.3:
                f0 /= 2
            elif 0.43 < r < 0.57:
                f0 *= 2
            if abs(f0 / m0 - 1) < 0.25:
                clean.append(dict(fr, f0=f0))
        if len(clean) < 4:
            continue
        m = wmedian([fr["f0"] for fr in clean], [fr["e"] ** 2 for fr in clean])
        f0 = settle_octave(x, rate, sy["a"], sy["b"], m)
        got.append((sy["a"], sy["b"], f0, (sy["b"] - sy["a"]) * sy["peak"]))
    if not got:
        return 0.0, 0.0, 0.0, 0.0, []
    vals, ws = [g[2] for g in got], [g[3] for g in got]
    return (wmedian(vals, ws), wpercentile(vals, ws, 0.1), wpercentile(vals, ws, 0.9), len(syl) / max(b - a, 1e-6),
            [(g[0], g[1], g[2]) for g in got])


def brightness(x, rate, a, b, speed):
    """as heard at `speed`: {whole, first, last} -> (centroid Hz, share of energy above SPLIT); 40 ms Hann frames every
    5 ms of the part a..b (natural time), energy-weighted over the frames within 30 dB of its loudest; first = the first
    0.2 s heard, last = the last 0.25 s heard"""
    hop, w, N = int(rate * 0.005), int(rate * 0.04), 4096
    win = np.hanning(w)
    fl = np.fft.rfftfreq(N, 1.0 / rate) * speed  # heard frequencies
    keep, hi = fl > 50, fl > SPLIT
    rows = []
    for start in range(int(a * rate), max(int(a * rate), int(b * rate) - w), hop):
        seg = x[start : start + w]
        P = np.abs(np.fft.rfft(seg * win, n=N)) ** 2 * keep
        tot = P.sum()
        if tot <= 0:
            continue
        tau = ((start + w / 2) / rate - a) / speed
        rows.append((tau, float(np.mean(seg ** 2)), float((P * fl).sum() / tot), float(P[hi].sum() / tot)))
    if not rows:
        return {}
    e = np.array([r[1] for r in rows])
    loud = e > e.max() * 10 ** (-30 / 10)
    taus = np.array([r[0] for r in rows])
    heard = (b - a) / speed
    out = {}
    for name, sel in (("whole", loud), ("first", loud & (taus <= 0.2)), ("last", loud & (taus >= heard - 0.25))):
        if sel.any():
            ww = e[sel]
            out[name] = (float(np.sum(np.array([r[2] for r in rows])[sel] * ww) / ww.sum()),
                         float(np.sum(np.array([r[3] for r in rows])[sel] * ww) / ww.sum()))
    return out


def letter_times(text):
    """when each letter shows (TalkPanel's Typer: a letter every 1 / CPS, a punctuation's pause before the next)"""
    per = 1.0 / CPS
    t, out = 0.0, []
    for i, ch in enumerate(text):
        t += per
        out.append((t, ch))
        if ch in PAUSE and i < len(text) - 1:
            t += PAUSE[ch]
    return out


def played(x, rate, a, b, speed):
    """the part a..b as heard at `speed` (resampled)"""
    n = int((b - a) / speed * rate)
    pos = a * rate + np.arange(n) * speed
    return np.interp(pos, np.arange(len(x)), x)


def render(text, files, info, pitch, opening):
    lt = letter_times(text)
    t_first = next(t for (t, ch) in lt if ch.isalnum())
    t_end = lt[-1][0]
    rate = files[VOICE_IDS[0]][0]
    out = np.zeros(int((t_end + 0.5) * rate) + 1)
    sounds = []
    ids = [f for f in VOICE_IDS if f not in OFF]  # (the sounds that play, in turn)
    k, t = opening, t_first
    while t < t_end:
        fid = ids[k % len(ids)]
        inf = info[fid]
        y = played(files[fid][2], rate, inf["from"], inf["to"], pitch * FACTOR.get(fid, 1.0)) * min(10.0, LEVEL / inf["rms"])
        i0 = int(t * rate)
        n = min(len(y), len(out) - i0)
        out[i0 : i0 + n] += y[:n]
        sounds.append((t, fid, y))
        t += len(y) / rate - JOIN
        k += 1
    i_end = int(t_end * rate)
    nf = int(FADE * rate)
    tail = out[i_end : i_end + nf]
    out[i_end : i_end + len(tail)] *= np.cos(np.arange(len(tail)) / nf * math.pi / 2)
    out[i_end + nf :] = 0.0
    return out, sounds, t_first, t_end, rate


def measure(out, sounds, t_first, t_end, rate):
    win = int(rate * 0.01)
    seg = out[int(t_first * rate) : int(t_end * rate)]
    n = len(seg) // win
    w = np.sqrt(np.mean(seg[: n * win].reshape(n, win) ** 2, axis=1))
    silent = w < LEVEL * 10 ** (-12 / 20)
    longest, run = 0, 0
    for s in silent:
        run = run + 1 if s else 0
        longest = max(longest, run)
    louds = [20 * math.log10(max(gated_rms(y, rate), 1e-9) / LEVEL) for (_, _, y) in sounds if len(y) > rate * 0.06]
    return dict(silent=float(silent.mean()), longest=longest * 10, louds=louds, n=len(sounds))


def parse_map(arg, key):
    out = {}
    for part in arg.split(","):
        k, v = part.split("=")
        out[key(k.strip())] = float(v)
    return out


def main():
    folder = sys.argv[1]
    if "--pitch" in sys.argv:
        PITCH.clear()
        PITCH.update(parse_map(sys.argv[sys.argv.index("--pitch") + 1], str))
    if "--factor" in sys.argv:
        FACTOR.clear()
        FACTOR.update(parse_map(sys.argv[sys.argv.index("--factor") + 1], int))
    if "--cut" in sys.argv:
        CUT.clear()
        CUT.update(parse_map(sys.argv[sys.argv.index("--cut") + 1], int))
    if "--off" in sys.argv:
        arg = sys.argv[sys.argv.index("--off") + 1]
        OFF.clear()
        if arg != "none":
            OFF.update(int(v) for v in arg.split(","))
    values_out = sys.argv[sys.argv.index("--values") + 1] if "--values" in sys.argv else None
    files = {}
    for path in glob.glob(os.path.join(folder, "voice_*.txt")):
        files[int(os.path.basename(path)[6:-4])] = load(path)
    lines, info = [], {}
    for fid in VOICE_IDS + [REF_ID]:
        rate, length, x = files[fid]
        if fid == REF_ID:
            x = x[: int(rate * 4.4)]  # (the reference: its first 4.4 s, the part like a line)
            length = len(x) / rate
        a, b = edges(x, rate)
        lead = "quiet lead-in %.0f ms" % (a * 1000)
        if fid in CUT:
            lead = "cut at %.3f s (its quiet lead-in ends at %.3f)" % (CUT[fid], a)
            a = CUT[fid]
        rms = gated_rms(x[int(a * rate) : int(b * rate)], rate)
        p, p10, p90, sps, syl = pitch_of(x, rate, a, b)
        info[fid] = {"from": a, "to": b, "rms": rms, "pitch": p, "p10": p10, "p90": p90, "sps": sps, "len": length, "syl": syl, "x": x, "rate": rate}
        lines.append("%s %d: %.3f s long, played %.3f - %.3f (%s, tail %.0f ms skipped), rms %.4f (Volume x%.2f), pitch %.0f Hz (p10 %.0f, p90 %.0f; syllables %s), %.1f syllables a second%s"
                     % ("reference" if fid == REF_ID else "sound", fid, length, a, b, lead, (length - b) * 1000, rms, min(10.0, LEVEL / rms), p, p10, p90,
                        " ".join("%.0f@%.2f" % (s[2], s[0]) for s in syl), sps, "" if fid == REF_ID else "; factor %.2f" % FACTOR.get(fid, 1.0)))
    voice = [info[f] for f in VOICE_IDS]
    lo = min(v["pitch"] for v in voice)
    hi = max(v["pitch"] for v in voice)
    lines.append("the four sounds' natural pitches: %s Hz; widest gap %.0f semitones (%s)"
                 % (" / ".join("%.0f" % v["pitch"] for v in voice), 12 * math.log2(hi / lo),
                    "; ".join("%d vs %d: %+.0f semitones" % (VOICE_IDS[i], VOICE_IDS[j], 12 * math.log2(voice[j]["pitch"] / voice[i]["pitch"]))
                              for i in range(4) for j in range(i + 1, 4))))
    for g, pitch in PITCH.items():
        name = VOICE_NAME.get(g, g)
        heard = []
        for fid in VOICE_IDS:
            v, sp = info[fid], pitch * FACTOR.get(fid, 1.0)
            if fid not in OFF:
                heard.append(v["pitch"] * sp)
            br = brightness(v["x"], v["rate"], v["from"], v["to"], sp)

            def bfmt(k):
                return "%.0f Hz / %.1f %%" % (br[k][0], br[k][1] * 100) if k in br else "-"

            lines.append("  %s (x%.2f): %d%s at x%.3f: %.3f s, %.0f Hz (p10 %.0f, p90 %.0f; syllables %s), %.1f syllables a second; brightness (centroid / share over %.1f kHz) whole %s, first 0.2 s %s, last 0.25 s %s"
                         % (name, pitch, fid, " (OFF)" if fid in OFF else "", sp, (v["to"] - v["from"]) / sp, v["pitch"] * sp, v["p10"] * sp, v["p90"] * sp,
                            " ".join("%.0f" % (s[2] * sp) for s in v["syl"]), v["sps"] * sp, SPLIT / 1000, bfmt("whole"), bfmt("first"), bfmt("last")))
        lines.append("  %s (x%.2f): the ones that play as heard %s Hz, widest gap %.1f semitones%s"
                     % (name, pitch, " / ".join("%.0f" % h for h in heard), 12 * math.log2(max(heard) / min(heard)),
                        "; off: " + ", ".join(str(f) for f in sorted(OFF)) if OFF else ""))
        res = []
        for li, text in enumerate(LINES):
            for opening in range(4):
                out, sounds, t0, t1, rate = render(text, files, info, pitch, opening + li)
                res.append(measure(out, sounds, t0, t1, rate))
        silent = np.array([r["silent"] for r in res]) * 100
        longest = np.array([r["longest"] for r in res])
        louds = np.concatenate([r["louds"] for r in res])
        lines.append("  %s renders (5 lines x 4 openings, join %.2f s, fade %.2f s): %.1f sounds a line, silent %.1f %% of the reveal (the sounds' own gaps; worst %.1f %%), longest silence %.0f ms (worst %.0f), loudness as played %.1f .. %.1f dB re the level (sd %.1f)"
                     % (name, JOIN, FADE, np.mean([r["n"] for r in res]), silent.mean(), silent.max(), longest.mean(), longest.max(), louds.min(), louds.max(), louds.std()))
    print("\n".join(lines))
    block = []
    for fid in VOICE_IDS:
        v = info[fid]
        fac = FACTOR.get(fid, 1.0)
        heard = ", ".join("%s %.2f s, %.0f Hz" % (VOICE_NAME.get(g, g), (v["to"] - v["from"]) / (p * fac), v["pitch"] * p * fac) for g, p in PITCH.items())
        block.append("\t\t{ id = %d, from = %.3f, to = %.3f, rms = %.4f%s%s }, -- %.2f s, %.0f Hz (%.0f - %.0f) -> %s"
                     % (fid, v["from"], v["to"], v["rms"], "" if fac == 1.0 else ", factor = %.2f" % fac, ", off = true" if fid in OFF else "",
                        v["len"], v["pitch"], v["p10"], v["p90"], heard))
    print("files = {")
    print("\n".join(block))
    print("},")
    if values_out:
        with open(values_out, "w", encoding="utf-8") as f:
            f.write("PITCH = %r\nFACTOR = %r\nCUT = %r\nOFF = %r\nFILES = %r\n" % (PITCH, FACTOR, CUT, OFF, "\n".join(block)))


if __name__ == "__main__":
    main()
