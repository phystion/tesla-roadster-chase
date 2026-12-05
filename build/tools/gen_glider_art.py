"""The GLIDER shop tab's art (2026-11-28, list: [update 2 tree/map-expansion/reports/V5_art.md): the Codex / Astra prompts
for the tab icon and the nine glider cards, run a few at a time.

    python -I build/tools/gen_glider_art.py [--jobs 4] [name ...]     (no names = all ten; names: icon classic dome ...)

Each image is drawn from a REFERENCE RENDER of the game's own model (assets/icons/raw/cardart/refs/glider_ref_<id>.png: the
parts of Shared/Gliders.model(id) dumped from Studio and drawn by a small software renderer) plus one style sample of the
set it joins, with no outline (build/tools/finish_set_icon.py adds the set's 34 px #101318 one afterwards).
Raw outputs: assets/icons/raw/cardart/glider_<id>.png and assets/icons/raw/glider.png (never overwritten: -v2, -v3 ...).
"""
import concurrent.futures
import os
import subprocess
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
RAW = os.path.join(ROOT, "assets", "icons", "raw")
REFS = os.path.join(RAW, "cardart", "refs")
WRAP = os.path.join(ROOT, "build", "tools", "codex_ref_image.py")
CARD_SAMPLE = os.path.join(ROOT, "assets", "icons", "cardart", "body_devlo.png")
ICON_SAMPLE = os.path.join(ROOT, "assets", "icons", "wing.png")

NOTE_REF = ("OUR glider (the subject): a plain flat-shaded low-poly render of the game's own model, seen from the front and "
            "below. Copy its overall shape, the number of cells or panels and the exact colour pattern; draw it as the "
            "finished object it stands for (inflated fabric cells with stitched seams and soft folds), not as flat blocks, "
            "and not on its grey background.")
NOTE_CARD = ("style sample ONLY (rendering quality, gloss, lighting, level of detail): it is a car with a dark outline; "
             "do NOT draw a car and do NOT draw an outline.")
NOTE_ICON = ("style sample ONLY: the shop's tab icon set (brushed chrome, dark gunmetal, thin glowing cyan edges); match "
             "its materials and lighting; it has a dark outline, do NOT draw an outline.")

VIEW = ("Seen from the front and slightly below at three-quarters, the whole canopy in frame, tilted a little so its "
        "top surface and its front openings both show.")
CORDS = ("Four sturdy dark cords (clearly visible, not hair-thin) run from the canopy down to one small dark harness bar "
         "under its middle, so the whole thing is one connected shape.")
CARD_STYLE = ("semi-realistic glossy 3D product render like premium racing-game shop art and like the style sample: "
              "saturated colours, crisp white highlights on taut glossy fabric, soft shading in the folds, soft studio key "
              "light from the upper left, a bold clean silhouette that still reads at 90 px. No text, no logos, no person, "
              "no ground, no sky, no clouds, no drop shadow, no background, no frame, no loose sparkles or bits.")
ICON_STYLE = ("semi-realistic glossy 3D game icon matching the attached icon set sample: brushed chrome and polished silver "
              "with crisp white highlights, dark gunmetal recesses, thin glowing cyan (#5FE3FF) accent edges and light "
              "lines, soft studio lighting, a bold silhouette that reads at 48 px, no text, no drop shadow, no background "
              "shapes or frame, no person")

RAM = "an arched ram-air glider canopy (a parafoil wing) of nine box cells side by side on a gentle arch"

JOBS = {
    "icon": dict(ref="classic", out=os.path.join(RAW, "glider.png"), style=ICON_STYLE, sample=ICON_SAMPLE, note=NOTE_ICON,
                 prompt=("A shop tab icon of a glider: " + RAM + ", its cells alternating polished chrome silver and dark "
                         "gunmetal with thin glowing cyan (#5FE3FF) seams and a cyan leading edge (use the reference only "
                         "for the SHAPE: the colours are the icon set's chrome, gunmetal and cyan, not red and white). "
                         + VIEW + " " + CORDS)),
    "classic": dict(prompt="An item card of a glider: " + RAM + ", the cells alternating red (214, 52, 48) and white "
                    "(240, 240, 236), red at both tips. " + VIEW + " " + CORDS),
    "dome": dict(prompt="An item card of a round parachute: a shallow dome of eight wedge-shaped gores alternating sunset "
                 "orange (236, 108, 38) and white (240, 240, 236), a small orange cap disc at its very top, scalloped "
                 "lower edge. " + VIEW + " " + CORDS),
    "para": dict(prompt="An item card of a paraglider: a very wide, flat, slim elliptical wing of eleven narrow cells "
                 "alternating lime green (120, 220, 80) and deep teal (20, 120, 110), lime at both tips. " + VIEW + " "
                 + CORDS),
    "kite": dict(prompt="An item card of a diamond kite: one flat diamond-shaped sail tipped up at its nose, split into "
                 "four triangles by its two cross spars, the triangles red (214, 40, 46) and yellow (255, 214, 0) in "
                 "turn (top red, right yellow, bottom red, left yellow, as in the reference), thin dark spars along the "
                 "seams, a short wavy yellow tail ribbon attached to its bottom point, and one sturdy dark bridle cord "
                 "from its middle down to a small dark handle. Seen from the front and slightly below at three-quarters. "
                 "One connected shape."),
    "delta": dict(prompt="An item card of a hang-glider (delta wing): a flat swept triangular sail in royal blue "
                  "(35, 107, 237) with white (240, 244, 250) leading-edge tubes along its two front edges, a graphite "
                  "(60, 64, 72) keel tube down its middle and a graphite triangular control frame (A-frame with a base "
                  "bar) hanging under it. Seen from the front and slightly below at three-quarters, nose toward the "
                  "viewer's left, the whole wing in frame. No cords, no pilot. One connected shape."),
    "twin": dict(prompt="An item card of a double glider canopy (a biplane parafoil): two short arched ram-air wings of "
                 "six cells each, one above and a little behind the other, the upper one crimson (180, 30, 50), the "
                 "lower one pearl white (235, 239, 244), joined at their tips by short straps. " + VIEW + " " + CORDS),
    "checker": dict(prompt="An item card of a glider: " + RAM + " in a black (27, 31, 40) and white (240, 240, 236) "
                    "racing chequer: every cell is split into a front half and a back half, and the two colours "
                    "alternate like a chessboard, two rows of nine squares. " + VIEW + " " + CORDS),
    "neon": dict(prompt="An item card of a glider: " + RAM + " whose colour sweeps smoothly across its span from hot "
                 "magenta (255, 60, 200) at one tip through violet (150, 80, 255) in the middle to bright cyan "
                 "(60, 230, 255) at the other tip, the fabric softly luminous with a bright rim of light along the "
                 "seams (glowing fabric, not neon tubes, no glow halo outside the shape). " + VIEW + " " + CORDS),
    # (2026-11-28, later: the Admin Glider became a honeycomb in the game, Shared/Gliders "admin" G6: its card drawn again from
    # glider_ref_admin_hex.png = the new model from above and from below; the striped card is glider_admin_stripes_2026_11_28.png)
    "admin": dict(ref="admin_hex", prompt="An item card of a premium, exclusive glider: an arched ram-air glider canopy (a parafoil "
                  "wing) whose whole surface is a HONEYCOMB of puffy quilted cells in three rows from front to back, each row "
                  "offset by half a cell like a honeycomb or brickwork: most cells polished metallic gold (255, 184, 20), a "
                  "few scattered cells carbon-fibre black (40, 43, 50) exactly where the reference shows them, thin dark seams "
                  "between all cells, and on the middle cell of the middle row one small black shield badge with a gold "
                  "lightning bolt. The reference shows the same canopy twice (from above on the left, from below on the "
                  "right): draw it ONCE. A rich, rare look. " + VIEW + " " + CORDS),
}


def run(name: str) -> str:
    j = JOBS[name]
    ref = os.path.join(REFS, "glider_ref_%s.png" % j.get("ref", name))
    out = j.get("out", os.path.join(RAW, "cardart", "glider_%s.png" % name))
    cmd = [sys.executable, "-I", WRAP, "--out", out, "--prompt", j["prompt"], "--ref", ref, "--note", NOTE_REF,
           "--ref", j.get("sample", CARD_SAMPLE), "--note", j.get("note", NOTE_CARD), "--style", j.get("style", CARD_STYLE),
           "--stroke", "none", "--size", "1024"]
    p = subprocess.run(cmd, capture_output=True, text=True, encoding="utf-8", errors="replace")
    tail = [ln for ln in (p.stdout or "").splitlines() if ln.startswith(("saved", "check", "FAILED"))]
    with open(os.path.join(RAW, "cardart", "glider_%s.log" % name), "w", encoding="utf-8") as f:
        f.write((p.stdout or "") + "\n--- stderr ---\n" + (p.stderr or ""))
    return "%s: exit %d | %s" % (name, p.returncode, " | ".join(tail) or "no output")


def main() -> None:
    args = sys.argv[1:]
    jobs = 4
    if "--jobs" in args:
        i = args.index("--jobs")
        jobs = int(args[i + 1])
        del args[i:i + 2]
    names = args or list(JOBS)
    with concurrent.futures.ThreadPoolExecutor(jobs) as ex:
        for line in ex.map(run, names):
            print(line, flush=True)


if __name__ == "__main__":
    main()
