"""Finish the GLIDER tab's raw Astra images like the rest of the shop set and build the sheet to look at (2026-11-28).

    python -I build/tools/finish_glider_art.py [name=raw_path ...]

For each of the ten (icon + nine cards): the newest raw (assets/icons/raw/glider*.png, raw/cardart/glider_<id>*.png, or the
path given as name=path) -> build/tools/finish_set_icon.py (1024 square, the set's 34 px #101318 outline) ->
  the tab icon: assets/icons/glider.png (1024) + glider_512.png
  a card:       assets/icons/cardart/glider_<id>.png (512, as the newest car cards) + raw/cardart/glider_<id>_fin1024.png
Then assets/icons/cardart/sheet_gliders.jpg: every image large on grey, and small (90 px) on the shop card's own colour.
"""
import glob
import os
import subprocess
import sys

from PIL import Image, ImageDraw, ImageFont

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
ICONS = os.path.join(ROOT, "assets", "icons")
RAW = os.path.join(ICONS, "raw")
FIN = os.path.join(ROOT, "build", "tools", "finish_set_icon.py")
NAMES = ["icon", "classic", "dome", "para", "kite", "delta", "twin", "checker", "neon", "admin"]
LABEL = {"icon": "TAB ICON", "classic": "CLASSIC", "dome": "SUNSET DOME", "para": "PARAGLIDER", "kite": "DIAMOND KITE",
         "delta": "DELTA WING", "twin": "TWIN ARC", "checker": "CHECKER", "neon": "NEON PULSE", "admin": "ADMIN GLIDER"}


def newest(name: str) -> str:
    pat = os.path.join(RAW, "glider.png") if name == "icon" else os.path.join(RAW, "cardart", "glider_%s.png" % name)
    stem = pat[:-4]
    c = [p for p in [pat] + glob.glob(stem + "-v*.png") if os.path.exists(p)]
    return max(c, key=os.path.getmtime) if c else ""


def main() -> None:
    pick = dict(a.split("=", 1) for a in sys.argv[1:])
    done = []
    for n in NAMES:
        raw = pick.get(n) or newest(n)
        if not raw:
            print(n, "NO RAW")
            continue
        if n == "icon":
            big, small = os.path.join(ICONS, "glider.png"), os.path.join(ICONS, "glider_512.png")
        else:
            big = os.path.join(RAW, "cardart", "glider_%s_fin1024.png" % n)
            small = os.path.join(ICONS, "cardart", "glider_%s.png" % n)
        subprocess.run([sys.executable, "-I", FIN, raw, big], check=True, stdout=subprocess.DEVNULL)
        im = Image.open(big).convert("RGBa").resize((512, 512), Image.LANCZOS).convert("RGBA")
        im.save(small, optimize=True)
        box = im.getchannel("A").getbbox()
        print("%-8s raw %s -> %s  box %s  %d bytes" % (n, os.path.basename(raw), os.path.relpath(small, ROOT), box,
                                                      os.path.getsize(small)))
        done.append((n, im))
    S, cols = 320, 5
    rows = (len(done) + cols - 1) // cols
    strip = 130
    sheet = Image.new("RGB", (S * cols, rows * (S + 26) + strip), (188, 193, 200))
    dr = ImageDraw.Draw(sheet)
    try:
        font = ImageFont.truetype("C:/Windows/Fonts/segoeuib.ttf", 18)
    except OSError:
        font = ImageFont.load_default()
    for i, (n, im) in enumerate(done):
        x, y = (i % cols) * S, (i // cols) * (S + 26)
        t = im.resize((S, S), Image.LANCZOS)
        sheet.paste(t, (x, y), t)
        dr.text((x + S // 2, y + S + 2), LABEL[n], fill=(20, 23, 27), font=font, anchor="ma")
    y0 = rows * (S + 26)
    dr.rectangle([0, y0, sheet.width, sheet.height], fill=(12, 14, 18))
    for i, (n, im) in enumerate(done):
        x = 30 + i * 150
        dr.rounded_rectangle([x, y0 + 12, x + 106, y0 + 118], 10, fill=(22, 26, 33), outline=(58, 64, 73))
        t = im.resize((90, 90), Image.LANCZOS)
        sheet.paste(t, (x + 8, y0 + 20), t)
    out = os.path.join(ICONS, "cardart", "sheet_gliders.jpg")
    sheet.save(out, quality=90)
    print("sheet", out)


if __name__ == "__main__":
    main()
