# The premiere (the title screen's intro) plays a little faster (2026-11-07, user: "make the intro animation play a little faster same with the
# admin cinematic too"): find / put hunks on the main game's Shared/Cinematic, Shared/IntroAudio and Shared/IntroAudioConfig.
#   python -I intro_rate.py <file root> [--write]     (dry run without --write)
# <file root> holds Cinematic.lua, IntroAudio.lua and IntroAudioConfig.lua (main: src/Shared). Each hunk's find must be in its file exactly once;
# a hunk whose put is there already and whose find isn't counts as done (so a second run changes nothing). Any other state = nothing written.
import sys, os

HUNKS = {
    "Cinematic.lua": [
        (
            "local PICTURE_FADE = 0.9 -- the picture fades to black over the intro's last seconds\n",
            "local PICTURE_FADE = 0.9 -- the picture fades to black over the intro's last seconds\n"
            "-- The premiere plays this much faster than it's cut (11-07, user: \"make the intro animation play a little faster\"): its clock\n"
            "-- (Cinematic:_step), so every pose, cue and subtitle with it, and IntroAudio reads it (director.Rate: every sound that much faster, the\n"
            "-- voice's pitch kept, fades that much shorter). Every time in this file stays the cut's time, Cinematic:duration() too; the real run is\n"
            "-- duration() / Rate. 1 = as cut.\n"
            "Cinematic.Rate = 1.12\n"
            "local RATE = Cinematic.Rate\n",
        ),
        (
            "\t\t\tself:_ui(\"fade\", 1, PICTURE_FADE)\n",
            "\t\t\tself:_ui(\"fade\", 1, PICTURE_FADE/RATE) -- (real seconds: the picture's last PICTURE_FADE s at RATE)\n",
        ),
        (
            "function Cinematic:_step(dt, token)\n"
            "\tself.t = min(self.total, self.t + clamp(dt, 0, 1/15))\n"
            "\tself:_frame(self.t, dt)\n",
            "function Cinematic:_step(dt, token)\n"
            "\t-- the cut's time runs RATE times the real time (Cinematic.Rate)\n"
            "\tself.t = min(self.total, self.t + clamp(dt, 0, 1/15)*RATE)\n"
            "\tself:_frame(self.t, dt*RATE)\n",
        ),
    ],
    "IntroAudio.lua": [
        (
            "local LINEAR = Enum.EasingStyle.Linear\n"
            "local FETCH_OK = Enum.AssetFetchStatus.Success\n",
            "local LINEAR = Enum.EasingStyle.Linear\n"
            "local FETCH_OK = Enum.AssetFetchStatus.Success\n"
            "\n"
            "-- The premiere's speed (Cinematic.Rate, 11-07: \"make the intro animation play a little faster\"): the director's times stay the cut's, so\n"
            "-- every sound plays this much faster and every fade is this much shorter in real time, and they stay on their picture. The voice keeps its\n"
            "-- pitch (the recording through an AudioPitchShifter at 1 / rate; text-to-speech spoken that much faster), and so do the rows with\n"
            "-- `keepPitch` (the fanfare, the crowd); the rest (engines, whooshes, the rig) rise with it.\n"
            "local function rateOf(director): number\n"
            "\tlocal r = director and tonumber(director.Rate)\n"
            "\treturn if r and r >= 0.25 and r <= 4 then r else 1\n"
            "end\n",
        ),
        (
            "\tself.voices = {}\n"
            "\tself.folder = Instance.new(\"Folder\")\n",
            "\tself.voices = {}\n"
            "\tself.rate = 1 -- (the director's Rate, from prepare / start)\n"
            "\tself.folder = Instance.new(\"Folder\")\n",
        ),
        (
            "\ttts.Speed = math.clamp(speed, 0.5, 2)\n",
            "\ttts.Speed = math.clamp(speed*(self.rate or 1), 0.5, 2) -- (x the premiere's rate: spoken faster, the same voice)\n",
        ),
        (
            "\t\tpos = start + length(part.src) + (v.cfg.gap or 0.1)\n",
            "\t\tpos = start + length(part.src)*(self.rate or 1) + (v.cfg.gap or 0.1) -- (the cut's time: played at the premiere's rate)\n",
        ),
        (
            "\tif file then\n"
            "\t\tv.parts = {{src = file, volume = cfg.volume or 2}}\n",
            "\tif file then\n"
            "\t\t-- at the premiere's rate, its pitch kept (Cinematic.Rate)\n"
            "\t\tlocal rate = self.rate or 1\n"
            "\t\tfile.PlaybackSpeed = rate\n"
            "\t\tv.parts = {{src = file, volume = cfg.volume or 2}}\n"
            "\t\tif math.abs(rate - 1) > 0.001 then\n"
            "\t\t\tlocal keep = Instance.new(\"AudioPitchShifter\")\n"
            "\t\t\tkeep.Name = \"KeepPitch\"\n"
            "\t\t\tkeep.Pitch = math.clamp(1/rate, 0.5, 2)\n"
            "\t\t\tkeep.Parent = v.folder\n"
            "\t\t\tv.parts[1].via = keep\n"
            "\t\tend\n",
        ),
        (
            "\tfor _, part in v.parts do wire(part.src, v.entry, v.folder) end\n",
            "\tfor _, part in v.parts do\n"
            "\t\tif part.via then\n"
            "\t\t\twire(part.src, part.via, v.folder)\n"
            "\t\t\twire(part.via, v.entry, v.folder)\n"
            "\t\telse\n"
            "\t\t\twire(part.src, v.entry, v.folder)\n"
            "\t\tend\n"
            "\tend\n",
        ),
        (
            "\t\tif cfg.rolloff then\n"
            "\t\t\ts.RollOffMode = Enum.RollOffMode.InverseTapered\n",
            "\t\tif cfg.keepPitch and math.abs((self.rate or 1) - 1) > 0.001 then\n"
            "\t\t\tlocal keep = Instance.new(\"PitchShiftSoundEffect\")\n"
            "\t\t\tkeep.Name = \"KeepPitch\"\n"
            "\t\t\tkeep.Octave = math.clamp(1/(self.rate or 1), 0.5, 2)\n"
            "\t\t\tkeep.Parent = s\n"
            "\t\tend\n"
            "\t\tif cfg.rolloff then\n"
            "\t\t\ts.RollOffMode = Enum.RollOffMode.InverseTapered\n",
        ),
        (
            "function IntroAudio:prepare(director)\n"
            "\tself:_anchorPart(director)\n",
            "function IntroAudio:prepare(director)\n"
            "\tself.rate = rateOf(director)\n"
            "\tself:_anchorPart(director)\n",
        ),
        (
            "function IntroAudio:start(director)\n"
            "\tself.owner = director\n",
            "function IntroAudio:start(director)\n"
            "\tself.owner = director\n"
            "\tself.rate = rateOf(director)\n",
        ),
        (
            "\t\tself.pitchBase[d.key] = pitch\n"
            "\t\ts.PlaybackSpeed = pitch\n",
            "\t\tlocal rate = self.rate or 1\n"
            "\t\tself.pitchBase[d.key] = pitch*rate\n"
            "\t\ts.PlaybackSpeed = pitch*rate\n",
        ),
        (
            "\t\tif cfg.fadeIn then self:_tween(s, cfg.fadeIn, target) end\n",
            "\t\tif cfg.fadeIn then self:_tween(s, cfg.fadeIn/rate, target) end\n",
        ),
        (
            "\t\t\tself:_tween(s, d.cfg.fadeOut or 0, 0, function()\n",
            "\t\t\tself:_tween(s, (d.cfg.fadeOut or 0)/(self.rate or 1), 0, function()\n",
        ),
        (
            "\t\t\tif cfg.duck and s then self:_tween(s, 0.25, sfxVolume(cfg)*cfg.duck) end\n",
            "\t\t\tif cfg.duck and s then self:_tween(s, 0.25/(self.rate or 1), sfxVolume(cfg)*cfg.duck) end\n",
        ),
        (
            "\t\t\tif cfg.duck and s then self:_tween(s, 0.5, sfxVolume(cfg)) end\n",
            "\t\t\tif cfg.duck and s then self:_tween(s, 0.5/(self.rate or 1), sfxVolume(cfg)) end\n",
        ),
        (
            "\t\t\t\tself:_tween(s, d.BedFade, 0, function()\n",
            "\t\t\t\tself:_tween(s, d.BedFade/(self.rate or 1), 0, function()\n",
        ),
        (
            "\t\tlocal seconds = d.VoiceTailLead\n",
            "\t\tlocal seconds = d.VoiceTailLead/(self.rate or 1)\n",
        ),
        (
            "\t\teng.PlaybackSpeed = pitch\n",
            "\t\teng.PlaybackSpeed = pitch*(self.rate or 1)\n",
        ),
        (
            "\t\t\t\tlocal k = math.clamp(c/(c - math.clamp(closing, -c*0.5, c*0.5)), D.Min or 0.8, D.Max or 1.25)\n"
            "\t\t\t\ts.PlaybackSpeed = (self.pitchBase[key] or cfg.pitch or 1)*k\n",
            "\t\t\t\t-- (closing is per second of the cut's time: x the rate for real seconds; pitchBase has the rate in it)\n"
            "\t\t\t\tlocal rate = self.rate or 1\n"
            "\t\t\t\tlocal k = math.clamp(c/(c - math.clamp(closing*rate, -c*0.5, c*0.5)), D.Min or 0.8, D.Max or 1.25)\n"
            "\t\t\t\ts.PlaybackSpeed = (self.pitchBase[key] or (cfg.pitch or 1)*rate)*k\n",
        ),
    ],
    "IntroAudioConfig.lua": [
        (
            "-- duck = the voice lines pull this loop down to volume x duck while they speak.\n"
            "C.Sfx = {\n",
            "-- duck = the voice lines pull this loop down to volume x duck while they speak.\n"
            "-- keepPitch = at the premiere's faster rate (Cinematic.Rate, 11-07) it keeps its own pitch (the music, the people); the rest rise with it.\n"
            "C.Sfx = {\n",
        ),
        (
            "{ name = \"Horn\", id = id(9043234854), at = { \"start\", 0.4 }, volume = 0.6, ",
            "{ name = \"Horn\", id = id(9043234854), at = { \"start\", 0.4 }, volume = 0.6, keepPitch = true, ",
        ),
        (
            "{ name = \"Murmur\", id = id(9119995636), at = { \"start\", 0.5 }, pos = \"crowd\", loop = true, ",
            "{ name = \"Murmur\", id = id(9119995636), at = { \"start\", 0.5 }, pos = \"crowd\", loop = true, keepPitch = true, ",
        ),
        (
            "{ name = \"Cheer\", id = id(6167954153), at = { \"cheer\", 0 }, pos = \"crowd\", ",
            "{ name = \"Cheer\", id = id(6167954153), at = { \"cheer\", 0 }, pos = \"crowd\", keepPitch = true, ",
        ),
        (
            "{ name = \"Gasp\", id = id(88495424108255), at = { \"recoil\", -0.4 }, timePos = 0.3, pos = \"crowd\", ",
            "{ name = \"Gasp\", id = id(88495424108255), at = { \"recoil\", -0.4 }, timePos = 0.3, pos = \"crowd\", keepPitch = true, ",
        ),
        (
            "{ name = \"GaspLayer\", id = id(88495424108255), at = { \"recoil\", -0.34 }, timePos = 0.3, pos = \"crowd\", ",
            "{ name = \"GaspLayer\", id = id(88495424108255), at = { \"recoil\", -0.34 }, timePos = 0.3, pos = \"crowd\", keepPitch = true, ",
        ),
    ],
}


def apply(text, hunks, name):
    report = []
    for i, (find, put) in enumerate(hunks, 1):
        n = text.count(find)
        if n == 1:
            text = text.replace(find, put, 1)
            report.append(f"{name} #{i}: applied")
        elif n == 0 and put in text:
            report.append(f"{name} #{i}: already there")
        else:
            raise SystemExit(f"{name} #{i}: find appears {n} times (put {'there' if put in text else 'not there'}): nothing written")
    return text, report


def main():
    if len(sys.argv) < 2:
        raise SystemExit(__doc__ or "usage: intro_rate.py <file root> [--write]")
    root = sys.argv[1]
    write = "--write" in sys.argv[2:]
    out = {}
    for name, hunks in HUNKS.items():
        path = os.path.join(root, name)
        with open(path, "r", encoding="utf-8", newline="") as f:
            text = f.read()
        if "\r\n" in text:
            raise SystemExit(f"{name}: CRLF line ends, not handled")
        new, report = apply(text, hunks, name)
        print("\n".join(report))
        out[path] = (text, new)
    if write:
        for path, (old, new) in out.items():
            if new != old:
                with open(path, "w", encoding="utf-8", newline="") as f:
                    f.write(new)
                print("wrote", path)
    else:
        print("dry run: nothing written")


if __name__ == "__main__":
    main()
