"""MONEY RUN event: the top bar's clock icon candidates, raw art from Codex (Astra), ONE at a time (parallel codex exec runs fail).

    python -I build/tools/money_run_art/gen_clock.py [name ...] [--suffix _b] [--extra "one more sentence"]

The FREE CAM set's recipe (build/tools/freecam_icons/gen.py): build/tools/codex_ref_image.py with assets/icons/settings.png as a
STYLE ONLY reference, --stroke none; the 34 px #101318 outline is added afterwards (finish_clock.py -> build/tools/finish_set_icon.py).
Raw files: assets/event/money_run/raw/<name><suffix>.png (never overwritten: an existing one is skipped). Nothing is uploaded.
"""
import os
import re
import subprocess
import sys

ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", ".."))
REF_TOOL = os.path.join(ROOT, "build", "tools", "codex_ref_image.py")
REF = os.path.join(ROOT, "assets", "icons", "settings.png")
RAW = os.path.join(ROOT, "assets", "event", "money_run", "raw")

NOTE = ("house style sample from the same icon set: copy ONLY its material (glossy brushed chrome / silver steel "
        "with bevelled edges), its palette (silver, dark gunmetal, one glowing cyan accent, soft blue rim light) "
        "and its chunky simplicity. Do NOT copy its subject (a gear), and do NOT draw its dark outline or the "
        "dark halo round it.")

STYLE = ("premium racing-game HUD icon: one glossy brushed-chrome / silver steel object with bevelled edges, dark "
         "gunmetal recesses, one glowing cyan accent and a soft blue rim light; a bold, thick, very simple shape "
         "seen straight on, readable when shrunk to 24 px; no text, no letters, no numbers, no drop shadow, no "
         "glow or halo outside the object, no background shapes or frame")

ICONS = {
    "clock_stopwatch": (
        "a stopwatch seen straight on: a very thick bright chrome ring (the case), one chunky chrome crown button "
        "on a short stem at the top centre and one small chrome push button at the upper right, both joined to the "
        "case; a flat dark gunmetal dial with NO tick marks and no numbers; one single bold, thick, glowing cyan "
        "hand from a chrome centre hub pointing to the upper right (about 2 o'clock). Chunky and simple: the ring "
        "is about a fifth of the radius thick so it still reads as a bright ring when tiny."),
    "clock_face": (
        "a round wall clock face seen straight on: a very thick bright chrome bezel ring; a flat dark gunmetal "
        "face with only four short thick chrome tick marks at 12, 3, 6 and 9 (no numbers, no letters); two bold "
        "thick glowing cyan hands from a chrome centre hub: a long one pointing straight up to 12 and a shorter "
        "one pointing to 4, so they make a clear open angle. Perfectly round, no buttons, no stand, no bells. "
        "Chunky and simple: the bezel is about a fifth of the radius thick so it still reads as a bright ring "
        "when tiny."),
}


def main() -> int:
    args = sys.argv[1:]
    suffix = ""
    if "--suffix" in args:
        i = args.index("--suffix")
        suffix = args[i + 1]
        del args[i:i + 2]
    extra = ""
    if "--extra" in args:
        i = args.index("--extra")
        extra = " " + args[i + 1]
        del args[i:i + 2]
    names = args or list(ICONS)
    os.makedirs(RAW, exist_ok=True)
    for name in names:
        out = os.path.join(RAW, name + suffix + ".png")
        if os.path.exists(out):
            print("SKIP (exists):", out, flush=True)
            continue
        cmd = [sys.executable, "-I", REF_TOOL, "--out", out, "--prompt", ICONS[name] + extra, "--ref", REF,
               "--note", NOTE, "--style", STYLE, "--stroke", "none", "--size", "1024", "--timeout", "900"]
        print("=== ", name, flush=True)
        try:
            p = subprocess.run(cmd, capture_output=True, text=True, encoding="utf-8", errors="replace", timeout=960)
        except subprocess.TimeoutExpired:
            print("TIMEOUT:", name, flush=True)
            return 2
        print(p.stdout.encode("ascii", "replace").decode(), flush=True)
        if p.stderr.strip():
            print("stderr:", p.stderr[-1500:].encode("ascii", "replace").decode(), flush=True)
        if p.returncode != 0:
            m = re.search(r"log: (.+)", p.stdout)
            if m and os.path.exists(m.group(1).strip()):
                with open(m.group(1).strip(), encoding="utf-8", errors="replace") as f:
                    tail = f.read()[-3000:]
                print("--- codex log tail ---\n" + tail.encode("ascii", "replace").decode(), flush=True)
            print("STOPPED at", name, flush=True)
            return 1
    print("ALL DONE", flush=True)
    return 0


if __name__ == "__main__":
    sys.exit(main())
