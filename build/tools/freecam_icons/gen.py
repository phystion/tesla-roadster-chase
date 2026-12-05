"""Generate the FREE CAM strip icons' raw art with Codex (Astra), ONE at a time (parallel codex exec runs fail).

    python -I build/tools/freecam_icons/gen.py [name ...]        (no names = all six)
    python -I build/tools/freecam_icons/gen.py --suffix _b freecam_hide   (a redo: raw/freecam_hide_b.png)

Uses build/tools/codex_ref_image.py (the set's recipe: assets/icons/settings.png as a STYLE ONLY reference,
--stroke none; the 34 px #101318 outline is added afterwards by build/tools/finish_set_icon.py).
Stops at the first failure and prints the tail of Codex's log (a usage limit shows there).
"""
import os
import re
import subprocess
import sys

ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", ".."))
REF_TOOL = os.path.join(ROOT, "build", "tools", "codex_ref_image.py")
REF = os.path.join(ROOT, "assets", "icons", "settings.png")
RAW = os.path.join(ROOT, "assets", "icons", "raw")

NOTE = ("house style sample from the same icon set: copy ONLY its material (glossy brushed chrome / silver steel "
        "with bevelled edges), its palette (silver, dark gunmetal, one glowing cyan accent, soft blue rim light) "
        "and its chunky simplicity. Do NOT copy its subject (a gear), and do NOT draw its dark outline or the "
        "dark halo round it.")

STYLE = ("premium racing-game HUD icon: one glossy brushed-chrome / silver steel object with bevelled edges, dark "
         "gunmetal recesses, one glowing cyan accent and a soft blue rim light; a bold, thick, very simple shape "
         "seen straight on, readable when shrunk to 28 px; no text, no letters, no numbers, no drop shadow, no "
         "glow or halo outside the object, no background shapes or frame")

ICONS = {
    "freecam_speed": (
        "a round speedometer gauge seen straight on: a thick chrome bezel ring, a dark gunmetal dial face with a "
        "few thick chrome tick marks round the upper half (no numbers, no letters), and one bold thick glowing "
        "cyan needle pointing to the upper right from a chrome centre hub. Chunky and simple."),
    "freecam_zoom": (
        "a magnifying glass seen straight on, tilted so its handle points to the lower right: a thick chrome "
        "ring, a lens of pale glowing cyan glass with one soft highlight, and a short thick chrome handle. "
        "Nothing inside the lens (no plus sign, no text)."),
    "freecam_reset": (
        "a single thick circular arrow (the reset / go-back symbol): one chunky brushed-chrome band curving "
        "round about 300 degrees into an open loop and ending in one big bold arrowhead, with a thin glowing "
        "cyan line along the band. Only the arrow: the middle of the loop is empty and transparent."),
    "freecam_hide": (
        "the 'hidden' symbol: a simple bold eye (a thick chrome almond-shaped rim, a round glowing cyan iris "
        "with a dark pupil) crossed out by one thick straight chrome bar running diagonally from the upper left "
        "to the lower right through the eye. The bar is joined to the eye, all one shape."),
    "freecam_exit": (
        "the 'exit' symbol: a chunky chrome door frame with its door swung open and a dark doorway, and one big "
        "bold glowing cyan arrow pointing to the right, coming out of the doorway and overlapping the frame so "
        "everything is one joined shape. No sign, no text."),
    "freecam_fast": (
        "the fast-forward mark: two thick chunky chevrons pointing to the right, side by side, the second "
        "overlapping the first a little so the two join into one shape; brushed chrome with bevelled edges and "
        "a thin glowing cyan edge line. Only the two chevrons."),
}


# ---- Round 2: the three zoom buttons, one family (the same glass, only the mark in the lens differs). ----
# Each entry: (subject, [(reference image, note), ...]). zoomin is made first from freecam_zoom's raw; the others
# take zoomin's raw as "the same glass" so the three match.
ZOOM_RAW = os.path.join(RAW, "freecam_zoom.png")
ZOOMIN_RAW = os.path.join(RAW, "freecam_zoomin.png")
GLASS = ("a magnifying glass seen straight on, its handle pointing to the lower right at 45 degrees: a thick "
         "brushed-chrome ring round a LARGE round lens of pale glowing cyan glass (the lens fills most of the "
         "icon) and a SHORT thick chrome handle. ")
SHAPE_NOTE = ("our existing zoom icon: draw THIS magnifying glass (same angle, handle to the lower right, same "
              "thick chrome ring, same pale glowing cyan lens), but with a bigger lens and a shorter handle, and "
              "add the mark described inside the lens.")
SAME_NOTE = ("the zoom-in icon of this family: redraw EXACTLY this magnifying glass (same size, same angle, same "
             "ring thickness, same lens size and colour, same handle); the ONLY change is the mark inside the "
             "lens: remove the plus sign and draw the mark described instead, in the same dark colour and the "
             "same stroke thickness as the plus sign.")
STYLE2 = ("premium racing-game HUD icon: one glossy brushed-chrome / silver steel object with bevelled edges, a "
          "pale glowing cyan lens and a soft blue rim light; a bold, thick, very simple shape seen straight on; "
          "the one mark inside the lens is flat, very thick and dark (deep navy / gunmetal) so it reads when the "
          "icon is shrunk to 24 px; nothing else inside the lens; no other text, letters or numbers, no drop "
          "shadow, no glow or halo outside the object, no background shapes or frame")
ICONS2 = {
    "freecam_zoomin": (
        GLASS + "Inside the lens, centred: ONE bold PLUS sign in deep navy / dark gunmetal, very thick strokes "
        "with rounded ends, about half the lens wide. Nothing else in the lens.",
        [(ZOOM_RAW, SHAPE_NOTE), (REF, NOTE)]),
    "freecam_zoomout": (
        GLASS + "Inside the lens, centred: ONE bold horizontal MINUS bar in deep navy / dark gunmetal, very "
        "thick with rounded ends, about half the lens wide (exactly the horizontal bar of a plus sign, with no "
        "vertical bar). Nothing else in the lens.",
        [(ZOOMIN_RAW, SAME_NOTE), (REF, NOTE)]),
    "freecam_zoomreset": (
        GLASS + "Inside the lens, centred: ONE bold counter-clockwise circular arrow (the reset symbol) in deep "
        "navy / dark gunmetal: a very thick open ring of about 300 degrees ending in one big clear triangular "
        "arrowhead, about 60% of the lens wide, flat and simple. Nothing else in the lens.",
        [(ZOOMIN_RAW, SAME_NOTE), (REF, NOTE)]),
    "freecam_zoomreset_b": (
        GLASS + "Inside the lens, centred: the two bold characters 1x (the digit one followed by a lowercase "
        "letter x, meaning normal 1x zoom) in deep navy / dark gunmetal, very thick rounded strokes, together "
        "about 60% of the lens wide. Only those two characters, nothing else in the lens.",
        [(ZOOMIN_RAW, SAME_NOTE), (REF, NOTE)]),
}


def run_one(name: str, out: str, subject: str, refs, style: str) -> int:
    cmd = [sys.executable, "-I", REF_TOOL, "--out", out, "--prompt", subject]
    for r, n in refs:
        cmd += ["--ref", r, "--note", n]
    cmd += ["--style", style, "--stroke", "none", "--size", "1024", "--timeout", "900"]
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
    return 0


def main() -> int:
    args = sys.argv[1:]
    plain = list(args)
    if "--extra" in plain:
        i = plain.index("--extra")
        del plain[i:i + 2]
    if plain and all(a.split("=")[0] in ICONS2 for a in plain) and "--suffix" not in args:
        extra2 = ""
        if "--extra" in args:
            i = args.index("--extra")
            extra2 = " " + args[i + 1]
            del args[i:i + 2]
        for item in args:  # name or name=outfile (a redo under another raw name)
            name, _, outname = item.partition("=")
            out = os.path.join(RAW, outname or (name + ".png"))
            if os.path.exists(out):
                print("SKIP (exists):", out, flush=True)
                continue
            subject, refs = ICONS2[name]
            rc = run_one(name, out, subject + extra2, refs, STYLE2)
            if rc:
                return rc
        print("ALL DONE", flush=True)
        return 0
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
