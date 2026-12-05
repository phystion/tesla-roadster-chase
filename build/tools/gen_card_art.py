"""Garage card art (2026-10-21, user: "glow assets look really poor ... how do you know thats a under
glow"): the Codex prompts for the two-layer item cards and the upgrade icons, run in parallel.

    python -I build/tools/gen_card_art.py [name ...]     (no names = all)

Card art (glow, jets, trail, tint, cabin): our Roadster (or its seat) in neutral liquid silver with the
item's effect painted in KEY MAGENTA #FF00FF, so build/tools/split_card_art.py can cut the effect into a
white layer the UI tints per item (like the paint bucket). Upgrade icons (handling, speed): single
images in the shop icon set's style (chrome + cyan), outline added afterwards (ratio 0.035, #101318).
Raw outputs: assets/icons/raw/cardart/<name>.png (never overwritten: -v2, -v3 ...), logs beside them.
"""

import os
import subprocess
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
RAW = os.path.join(ROOT, "assets", "icons", "raw", "cardart")
REFS = os.path.join(RAW, "refs")
SKILL = os.path.join(os.path.expanduser("~"), ".claude", "skills", "codex-images", "scripts", "codex_image.py")
WRAP = os.path.join(ROOT, "build", "tools", "codex_ref_image.py")

FRONT = os.path.join(ROOT, "claude-model", "reference-front-hd.png")
REAR = os.path.join(REFS, "sheet_rear34.png")
UNDER = os.path.join(REFS, "sheet_underbody.png")
INTERIOR = os.path.join(ROOT, "claude-model", "reference-interior.png")
BUCKET = os.path.join(ROOT, "assets", "icons", "raw", "paintbucket", "bucket_key.png")
UPGRADES_ICON = os.path.join(ROOT, "assets", "icons", "raw", "upgrades.png")

CAR = ("OUR car: the new Tesla Roadster. Copy its exact body from the car reference: a low razor-wedge nose "
       "with a thin full-width white LED light bar on its very tip, a black front splitter under it, faceted "
       "folded side panels with hard creases and a long diagonal side crease, flared rear haunches, ONE long "
       "dark smoked-glass canopy (windscreen and roof as one piece) with framed side windows, black twisted "
       "five-spoke rims on black tyres. The lower sides are silver body colour (not black); NO rear wing. "
       "Liquid-silver paint.")
KEY = ("KEY COLOUR: {what} painted ONLY in pure key magenta #FF00FF (RGB 255,0,255) and darker shades of that "
       "same magenta for shading and soft falloff, never pink, purple, pastel or any other hue, so it can be cut "
       "out and recoloured later.{white} Nothing else in the image contains magenta, pink or purple.")
CAR_STYLE = ("semi-realistic glossy 3D product render like premium racing-game shop art and like the chrome paint "
             "bucket in the style reference: crisp white specular highlights and soft reflections on the silver "
             "paint, deep black tyres, rims and trim, soft studio key light from the upper left, clean sharp detail "
             "that still reads at 90 px. Neutral colours on everything except the magenta key colour: no blue, cyan, "
             "teal, orange or other accent colours and no coloured rim lights. No text, no logos, no licence-plate "
             "text, no drop shadow, no background, no frame or vignette.")
ICON_STYLE = ("semi-realistic glossy 3D game icon matching the attached icon: brushed chrome and polished silver metal "
              "with crisp white highlights, dark gunmetal recesses, thin glowing cyan (#5FE3FF) accent edges and light "
              "lines, soft studio lighting, a bold silhouette that reads at 48 px, no text, no drop shadow, no "
              "background shapes or frame")

NOTE_CAR = "OUR car (the subject): copy its exact body shape, proportions, nose light bar and rims"
NOTE_BUCKET = ("STYLE ONLY, not the subject: the rendering style of our shop art, and the key-colour technique "
               "(the magenta paint is the part we recolour)")

JOBS = {
    "glow": dict(
        refs=[(FRONT, NOTE_CAR), (BUCKET, NOTE_BUCKET)],
        prompt=CAR + " Parked, seen from a three-quarter front-low view like the car reference (camera about knee "
        "height), facing front-left, filling the width of the image. UNDERGLOW: a bright pool of light on the "
        "otherwise invisible ground, spreading out from beneath the whole car, strongest right under the body and "
        "fading softly and evenly outward to about a quarter of the car's width beyond its sides, nose and tail; "
        "its light also washes up onto the inner faces of the tyres, the black splitter and the lower edges of the "
        "body. " + KEY.format(what="the pool of light and its glow on the car are", white="")
        + " The car itself stays neutral liquid silver.",
    ),
    "jets": dict(
        refs=[(FRONT, NOTE_CAR), (UNDER, "how OUR car looks hovering on its four downward jets (one beneath each "
                                         "wheel); ignore its colours"), (BUCKET, NOTE_BUCKET)],
        prompt=CAR + " Hovering in mid-air about half a wheel height above the invisible ground, seen from a "
        "three-quarter front-low view like the car reference, facing front-left, filling the width of the image. "
        "Its jets are firing: four short jet flames shooting straight DOWN from under the car, one beneath each "
        "wheel, each ending in a small flat splash of light where it would meet the ground; and two short SIDE "
        "jets, one at each FRONT corner on the front fender just above the front wheel, firing EXACTLY sideways "
        "and perfectly level (horizontal, not slanted, not angled back): the left one straight out to the car's "
        "left, the right one straight out to the car's right. Each flame is a tight bright tapering jet with a soft "
        "glow; no smoke. " + KEY.format(what="all the flames, their glow and the splashes are",
                                         white=" The very core of each flame may be white-hot.")
        + " The car itself stays neutral liquid silver.",
    ),
    "trail": dict(
        refs=[(FRONT, NOTE_CAR), (REAR, "OUR car's rear (squared tail, ONE straight red light bar across the "
                                        "back, black diffuser with four round outlets); ignore the wing, our base car "
                                        "has none"), (BUCKET, NOTE_BUCKET)],
        prompt=CAR + " Driving away, seen from a three-quarter REAR view from slightly above (rear-left), heading "
        "toward the upper left of the image: its clean squared tail with one thin straight red light bar across "
        "the back and the black diffuser with four round outlets. From the car's two REAR CORNERS stream two "
        "smooth glowing LIGHT RIBBONS (light trails): flat, ribbon-like, trailing behind the car toward the lower "
        "right in a gentle curve, widening a little and fading softly at their far ends. "
        + KEY.format(what="the two ribbons and their glow are", white="")
        + " The car itself stays neutral liquid silver (the red tail light stays red).",
    ),
    "tint": dict(
        refs=[(FRONT, NOTE_CAR), (BUCKET, NOTE_BUCKET)],
        prompt=CAR + " Parked, seen from a three-quarter front view from a little above roof height, facing "
        "front-left, so its long glass canopy (windscreen, roof glass and side windows, one continuous glass "
        "shape) is large and clearly visible. "
        + KEY.format(what="ALL the car's glass (windscreen, roof canopy and side windows) is",
                     white=" Paint the glass as smooth glossy glass: darker magenta for depth and shading, plus a "
                           "few crisp PURE WHITE reflection streaks across it.")
        + " The body stays neutral liquid silver.",
    ),
    "cabin": dict(
        refs=[(INTERIOR, "OUR car's seats (the subject): low sculpted sport seats with integrated headrests, "
                         "white perforated leather and dark inserts; copy their shape"), (BUCKET, NOTE_BUCKET)],
        prompt="ONE sport seat from OUR car's cabin, alone: a low, reclined, sculpted bucket seat with an "
        "integrated headrest, high side bolsters and a perforated leather look, shown in a three-quarter front "
        "view, filling the image. " + KEY.format(
            what="the seat's leather upholstery (backrest, headrest, cushion and bolster faces: the big smooth "
                 "surfaces) is", white="")
        + " The centre inserts are dark charcoal alcantara, the seat frame and base dark graphite with a thin "
        "brushed-silver edge strip.",
    ),
    "doors_gullwing": dict(
        single=True,
        refs=[(FRONT, NOTE_CAR), (BUCKET, "STYLE ONLY, not the subject: the rendering style of our shop art")],
        prompt=CAR + " Parked, seen from a three-quarter front view from slightly above, facing front-left, filling the "
        "width of the image, with BOTH doors open as GULL-WING doors: each door is hinged along the centre of the "
        "roof and has swung straight UP, taking its half of the glass roof with it, so the two doors stand up like "
        "raised wings above the car, showing the white seats inside. Everything neutral: liquid silver body, black "
        "trim and rims, dark glass.",
    ),
    "doors_butterfly": dict(
        single=True,
        refs=[(FRONT, NOTE_CAR), (BUCKET, "STYLE ONLY, not the subject: the rendering style of our shop art")],
        prompt=CAR + " Parked, seen from a three-quarter front view from slightly above, facing front-left, filling the "
        "width of the image, with BOTH doors open as BUTTERFLY doors: each door is hinged at the front, along the "
        "leaning windscreen pillar, and has swung UP and FORWARD and slightly outward, so the doors stand angled up "
        "beside the windscreen like a butterfly's wings, the roof staying in place, showing the white seats inside. "
        "Everything neutral: liquid silver body, black trim and rims, dark glass.",
    ),
    "handling": dict(
        icon=True,
        prompt="HANDLING upgrade icon: a chrome three-spoke sports steering wheel (round rim with a flat bottom, "
        "dark charcoal perforated grips at 9 and 3 o'clock, polished chrome spokes, a plain round centre hub with "
        "NO logo), seen from the front and slightly tilted, with ONE thick bold glowing cyan curved arrow sweeping "
        "around the right side of the wheel in a cornering arc, like a car carving a fast corner, arrowhead "
        "pointing up-left. The arrow is thick and clearly readable at small size.",
    ),
    "speed": dict(
        icon=True,
        prompt="SPEED upgrade icon: a chrome car speedometer gauge, a round dial with a dark face, bold white tick "
        "marks and the last quarter of the scale in red, its thick needle swept all the way into the red zone; "
        "three short glowing cyan speed streaks fly off the right side of the dial (motion lines) to say fast. "
        "No numbers or text on the dial.",
    ),
}


def run(name: str, job: dict) -> subprocess.Popen:
    out = os.path.join(RAW, name + ".png")
    log = open(os.path.join(RAW, "logs", name + ".log"), "a", encoding="utf-8")
    if job.get("icon"):
        cmd = [sys.executable, "-I", SKILL, "--out", out, "--prompt", job["prompt"], "--stroke", "none",
               "--ref", UPGRADES_ICON, "--style", ICON_STYLE]
    else:
        style = CAR_STYLE if not job.get("single") else CAR_STYLE.replace(
            "Neutral colours on everything except the magenta key colour", "Neutral colours on everything")
        cmd = [sys.executable, "-I", WRAP, "--out", out, "--prompt", job["prompt"], "--stroke", "none",
               "--style", style]
        for path, note in job["refs"]:
            cmd += ["--ref", path, "--note", note]
    return subprocess.Popen(cmd, stdout=log, stderr=subprocess.STDOUT)


def main() -> None:
    # One job at a time: parallel `codex exec` runs fought over Codex's sandbox lock
    # ("helper_sandbox_lock_failed ... SetNamedSecurityInfoW ... 5"). A usage-limit reply stops the batch.
    os.makedirs(os.path.join(RAW, "logs"), exist_ok=True)
    names = sys.argv[1:] or ["glow", "trail", "tint", "cabin", "jets", "doors_gullwing", "doors_butterfly"]
    for n in names:
        code = run(n, JOBS[n]).wait()
        print(n, "exit", code, flush=True)
        with open(os.path.join(RAW, "logs", n + ".log"), encoding="utf-8", errors="replace") as fh:
            tail = fh.read()[-4000:]
        if code != 0:
            import re
            m = re.search(r"log: (\S+log\.txt)", tail)
            detail = open(m.group(1), encoding="utf-8", errors="replace").read() if m and os.path.exists(m.group(1)) else ""
            if "usage limit" in detail:
                hit = re.search(r"try again at ([^.\"\\]+)", detail)
                print("USAGE LIMIT, stopped" + (": try again at " + hit.group(1) if hit else ""), flush=True)
                break


if __name__ == "__main__":
    main()
