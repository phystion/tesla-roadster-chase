"""Picture sheets for the Cyclone cabin job (system Python + PIL, no Blender).

python -I sheets.py outside|why|fp
"""
import json
import os
import sys

from PIL import Image, ImageDraw, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
CAR = os.path.dirname(HERE)
WORK = os.path.join(CAR, "renders", "work")
REN = os.path.join(CAR, "renders")


def font(size):
    for name in ("arial.ttf", "segoeui.ttf", "DejaVuSans.ttf"):
        try:
            return ImageFont.truetype(name, size)
        except OSError:
            pass
    return ImageFont.load_default()


def label(d, xy, text, size=22, fill=(255, 255, 255), bg=(0, 0, 0)):
    f = font(size)
    x, y = xy
    b = d.textbbox((x, y), text, font=f)
    d.rectangle((b[0] - 6, b[1] - 4, b[2] + 6, b[3] + 4), fill=bg)
    d.text((x, y), text, font=f, fill=fill)


def outside(tag=""):
    views = ("front3q", "side", "rear3q", "top")
    W, H = 640, 360
    after = "after_opaque" if tag == "opaque" else "after"
    sheet = Image.new("RGB", (W * 4, H * 2 + 60), (20, 20, 22))
    d = ImageDraw.Draw(sheet)
    for i, v in enumerate(views):
        for j, s in enumerate(("before", after)):
            im = Image.open(os.path.join(WORK, "out_%s_%s.png" % (s, v))).convert("RGB").resize((W, H), Image.LANCZOS)
            sheet.paste(im, (i * W, 60 + j * H))
    label(d, (12, 14), "BEFORE (top): today's uploaded meshes, glass opaque as today.   AFTER (bottom): "
          + ("the new set with the glass drawn OPAQUE (proof: the outside is unchanged)" if tag == "opaque"
             else "the new set, glass at Transparency 0.3 (the cabin shows through)"), 20)
    out = os.path.join(REN, "outside_before_after%s.png" % ("_glass_opaque" if tag == "opaque" else ""))
    sheet.save(out)
    print("wrote", out)


def diff(tag="opaque"):
    """Pixel difference of the before and the after (glass opaque) outside renders."""
    import numpy as np
    out = {}
    for v in ("front3q", "side", "rear3q", "top"):
        a = np.asarray(Image.open(os.path.join(WORK, "out_before_%s.png" % v)).convert("RGB"), dtype=np.int16)
        b = np.asarray(Image.open(os.path.join(WORK, "out_after_opaque_%s.png" % v)).convert("RGB"), dtype=np.int16)
        dd = np.abs(a - b).max(2)
        out[v] = {"pixels": int(dd.size), "differ_over_8": int((dd > 8).sum()), "differ_over_24": int((dd > 24).sum()),
                  "max": int(dd.max())}
        mask = Image.fromarray(((dd > 8) * 255).astype("uint8"))
        mask.save(os.path.join(WORK, "diff_%s.png" % v))
    print(json.dumps(out))
    with open(os.path.join(CAR, "measure", "outside_pixel_diff.json"), "w") as f:
        json.dump(out, f, indent=1)


def why():
    body = json.load(open(os.path.join(CAR, "measure", "body.json")))
    W, H = 1640, 610
    im = Image.new("RGB", (W, H), (250, 250, 248))
    d = ImageDraw.Draw(im)
    # ---- left panel: side profile at the driver's line x = -1.30 (nose to the left), z -6.0 .. 3.0, y 0 .. 4.4
    zmin, zmax, ymin, ymax = -6.0, 3.0, 0.0, 4.4
    s = 100.0
    px0, py0 = 30, 140
    ph = (ymax - ymin) * s

    def P(z, y):
        return (px0 + (z - zmin) * s, py0 + ph - (y - ymin) * s)
    d.rectangle((P(zmin, ymax), P(zmax, ymin)), outline=(180, 180, 180))
    for yy in (1, 2, 3, 4):
        d.line((P(zmin, yy), P(zmax, yy)), fill=(225, 225, 225))
        d.text((P(zmin, yy)[0] + 4, P(zmin, yy)[1] - 16), "y %d" % yy, font=font(14), fill=(140, 140, 140))
    rows = [r for r in body["profiles"]["-1.30"] if zmin <= r["z"] <= zmax]
    col = {"Paint": (40, 140, 220), "Trim": (60, 60, 66), "Glass": (120, 200, 210)}
    for a, b in zip(rows, rows[1:]):
        for key, rk in (("top_y", "top_role"), ("from_inside_up_y", "up_role")):
            if a[key] is not None and b[key] is not None and abs(a[key] - b[key]) < 0.5:
                d.line((P(a["z"], a[key]), P(b["z"], b[key])), fill=col.get(a[rk], (0, 0, 0)), width=4)
    # the seated head (box), the cushion, the head-top line
    hb = body["seat_fit"]["driver"]["head_box"]
    d.rectangle((P(hb["z"][0], hb["y"][1]), P(hb["z"][1], hb["y"][0])), outline=(230, 110, 40), width=3)
    d.line((P(-2.3, 3.83), P(2.6, 3.83)), fill=(230, 110, 40), width=1)
    d.text((P(1.75, 3.83)[0], P(1.75, 3.83)[1] - 22), "head top 3.83", font=font(17), fill=(200, 90, 30))
    d.line((P(-0.42, 0.88), P(1.3, 0.88)), fill=(230, 110, 40), width=3)
    d.text((P(-0.42, 0.88)[0], P(-0.42, 0.88)[1] + 6), "seat cushion 0.88 (hips at z 0.60)", font=font(15), fill=(200, 90, 30))
    # the eyes, labelled below the drawing with leader lines
    for k, (z, y, txt, c) in enumerate(((0.85, 3.22, "proposed eye (-1.30, 3.22, 0.85): 0.30 under the headliner", (20, 150, 60)),
                                        (1.05, 3.45, "the Roadster's eye height 3.45: 0.09 under this roof's inner skin", (130, 130, 130)),
                                        (-5.47, 3.02, "today's eye (0, 3.02, -5.47): outside, over the bonnet", (200, 40, 40)))):
        x0, y0 = P(z, y)
        d.ellipse((x0 - 7, y0 - 7, x0 + 7, y0 + 7), fill=c)
        ty = P(zmin, 1.55)[1] + k * 24
        d.line(((x0, y0 + 7), (x0, ty + 8)), fill=c, width=1)
        if k < 2:                       # (right-aligned at the leader: these eyes sit near the panel's right edge)
            w = d.textbbox((0, 0), txt, font=font(16))[2]
            d.text((x0 - 6 - w, ty), txt, font=font(16), fill=c)
        else:
            d.text((x0 + 6, ty), txt, font=font(16), fill=c)
    t = ["SIDE at x = -1.30 (the driver's head line), nose to the left; measured on the uploaded meshes",
         "blue = the roof's paint, two skins 0.18 apart (outer, inner); teal = glass; dark = trim (engine cover)",
         "over the seated head (z 1.05): outer skin 3.72, inner skin 3.54; the head's top: 3.83",
         "-> a seated head stands 0.11 over the OUTER skin and 0.29 over the inner one",
         "the windscreen: base y 2.50 .. 2.62 at z -4.5 .. -5.0 (5.7 ahead of the eye), top y 3.55 .. 3.63 at z -1.9 .. -2.0"]
    for i, line in enumerate(t):
        d.text((px0, 14 + i * 20), line, font=font(16 if i else 19), fill=(30, 30, 30))
    # ---- right panel: the cross-section at z 1.05 (the head's station), seen from behind
    xmin, xmax = -3.3, 3.3
    s2 = 88.0
    qx0, qy0 = 1000, py0 + ph - (ymax - ymin) * s2

    def Q(x, y):
        return (qx0 + (x - xmin) * s2, qy0 + (ymax - y) * s2)
    d.rectangle((Q(xmin, ymax), Q(xmax, ymin)), outline=(180, 180, 180))
    sec = body["sections"]["1.05"]
    for a, b in zip(sec, sec[1:]):
        for key in ("outL", "inL", "inR", "outR"):
            if a[key] and b[key] and abs(a[key][0] - b[key][0]) < 0.4:
                d.line((Q(a[key][0], a["y"]), Q(b[key][0], b["y"])), fill=col.get(a[key][1], (0, 0, 0)), width=4)
    # the roof's inner skin across x at z 1.0 (rays up from y 2.6: cabin.json), and the outer skin from above
    cab = json.load(open(os.path.join(CAR, "measure", "cabin.json")))
    pts = sorted((r["x"], r["up_opaque"][1]) for r in cab["roof"] if abs(r["z"] - 1.0) < 1e-6 and r["up_opaque"]
                 and r["up_opaque"][3] == "Paint" and r["up_opaque"][1] > 3.3)
    for (xa, ya), (xb, yb) in zip(pts, pts[1:]):
        d.line((Q(xa, ya), Q(xb, yb)), fill=(40, 140, 220), width=4)
    for sxn in (-1, 1):
        x0 = sxn * 1.30
        d.rectangle((Q(x0 - 0.55, 3.83), Q(x0 + 0.55, 2.73)), outline=(230, 110, 40), width=3)
        d.rectangle((Q(x0 - 1.0, 2.6), Q(x0 + 1.0, 1.1)), outline=(240, 170, 120), width=2)
    d.line((Q(-3.0, 3.83), Q(3.0, 3.83)), fill=(230, 110, 40), width=1)
    x0, y0 = Q(-1.30, 3.22)
    d.ellipse((x0 - 7, y0 - 7, x0 + 7, y0 + 7), fill=(20, 150, 60))
    for i, line in enumerate(["SECTION at z 1.05 (the head), seen from behind",
                              "the game's seats are fixed at x -1.30 / +1.30; the roof is a",
                              "narrow dome: inner skin 3.54 at x -1.30 (3.69 only at x 0)",
                              "orange: head boxes (1.1 wide, top 3.83) and torsos; the",
                              "shoulders fit inside the glass (0 sample points out)"]):
        d.text((qx0, 14 + i * 20), line, font=font(16 if i else 19), fill=(30, 30, 30))
    out = os.path.join(REN, "why_roof_vs_seat.png")
    im.save(out)
    print("wrote", out)


def fp():
    """fp before / after side by side (for the summary)."""
    a = Image.open(os.path.join(REN, "fp_before.png")).convert("RGB").resize((960, 540), Image.LANCZOS)
    b = Image.open(os.path.join(REN, "fp_after.png")).convert("RGB").resize((960, 540), Image.LANCZOS)
    s = Image.new("RGB", (1920, 600), (20, 20, 22))
    s.paste(a, (0, 60))
    s.paste(b, (960, 60))
    d = ImageDraw.Draw(s)
    label(d, (12, 14), "TODAY: eye (0, 3.02, -5.47) over the bonnet", 22)
    label(d, (972, 14), "PROPOSAL: eye at the seated driver's head", 22)
    s.save(os.path.join(REN, "fp_before_after.png"))


def fp_ab():
    """Variant A (left) beside variant B (right), the game's first-person camera (glass hidden), three looks."""
    rows = [("fp_after_%s.png", "rest view: straight ahead, pitch -5"),
            ("fp_after_right_%s.png", "looking right 35"),
            ("view_0_25_%s.png", "looking up 25 (free look)")]
    W, H, top = 960, 540, 96
    s = Image.new("RGB", (2 * W, top + len(rows) * H), (20, 20, 22))
    d = ImageDraw.Draw(s)
    for i, (pat, what) in enumerate(rows):
        for j, v in enumerate(("A", "B")):
            im = Image.open(os.path.join(WORK, pat % v)).convert("RGB").resize((W, H), Image.LANCZOS)
            s.paste(im, (j * W, top + i * H))
        label(d, (12, top + i * H + 10), what, 18)
    label(d, (12, 10), "A: painted roof, dark headliner; eye (-1.30, 3.22, 0.85)", 22)
    label(d, (12, 52), "straight ahead the windscreen is a band 13.7 % of the picture; road 0.091 / 0.135", 18)
    label(d, (W + 12, 10), "B: glass roof (hidden in first person); eye (-1.30, 3.30, 0.85)", 22)
    label(d, (W + 12, 52), "clear 47 % of the picture straight ahead (frame bar 2.5..5.8 up); road 0.114 / 0.165", 18)
    out = os.path.join(REN, "fp_A_vs_B.png")
    s.save(out)
    print("wrote", out)
    im = Image.open(os.path.join(WORK, "fp_after_right_B.png")).convert("RGB")
    d2 = ImageDraw.Draw(im)
    label(d2, (12, 10), "B: looking right 35 from the driver's eye (-1.30, 3.30, 0.85); glass and glass roof hidden", 20)
    out = os.path.join(REN, "fp_B_right.png")
    im.save(out)
    print("wrote", out)


def outside_ab():
    """Variant A over variant B from the four outside cameras (B's glass roof at Transparency 0.2)."""
    views = ("front3q", "side", "rear3q", "top")
    W, H, top = 640, 360, 56
    sheet = Image.new("RGB", (W * 4, top + H * 2), (20, 20, 22))
    d = ImageDraw.Draw(sheet)
    for i, v in enumerate(views):
        for j, s in enumerate(("A", "B")):
            im = Image.open(os.path.join(WORK, "out_%s_%s.png" % (s, v))).convert("RGB").resize((W, H), Image.LANCZOS)
            sheet.paste(im, (i * W, top + j * H))
    label(d, (12, 12), "TOP: A (painted roof, glass Transparency 0.3)    BOTTOM: B (the roof panel over the cabin as dark glass, "
          "Transparency 0.2; the rails and the rear part stay paint; same surfaces, same silhouette)", 19)
    out = os.path.join(REN, "outside_A_vs_B.png")
    sheet.save(out)
    print("wrote", out)


def sil_diff():
    """Today's car and B as black outlines on white (glass opaque): differing pixels per camera."""
    import numpy as np
    out = {}
    for v in ("front3q", "side", "rear3q", "top"):
        a = np.asarray(Image.open(os.path.join(WORK, "out_sil_today_%s.png" % v)).convert("L"), dtype=np.int16)
        b = np.asarray(Image.open(os.path.join(WORK, "out_sil_B_%s.png" % v)).convert("L"), dtype=np.int16)
        dd = np.abs(a - b)
        out[v] = {"pixels": int(dd.size), "car_pixels_today": int((a < 128).sum()), "car_pixels_B": int((b < 128).sum()),
                  "differ_over_8": int((dd > 8).sum()), "differ_over_64": int((dd > 64).sum()), "max": int(dd.max())}
        Image.fromarray(((dd > 8) * 255).astype("uint8")).save(os.path.join(WORK, "sil_diff_%s.png" % v))
    print(json.dumps(out))
    with open(os.path.join(CAR, "measure", "outside_silhouette_today_vs_B.json"), "w") as f:
        json.dump(out, f, indent=1)


def rear_c():
    """Variant C: the rear of B over C (white body, as the user's car); C's first person; and what the rear deck is."""
    import numpy as np
    W, H, top = 960, 540, 56
    views = (("above_behind", "from above and behind"), ("straight_above", "from straight above"))
    s = Image.new("RGB", (W * 2, top + H * 2), (20, 20, 22))
    d = ImageDraw.Draw(s)
    nums = {}
    for i, (v, what) in enumerate(views):
        a = np.asarray(Image.open(os.path.join(WORK, "rearC_B_%s.png" % v)).convert("RGB"), dtype=np.int16)
        b = np.asarray(Image.open(os.path.join(WORK, "rearC_C_%s.png" % v)).convert("RGB"), dtype=np.int16)
        nums[v] = int((np.abs(a - b).max(2) > 8).sum())
        for j, lab in enumerate(("B", "C")):
            im = Image.open(os.path.join(WORK, "rearC_%s_%s.png" % (lab, v))).convert("RGB").resize((W, H), Image.LANCZOS)
            s.paste(im, (i * W, top + j * H))
            label(d, (i * W + 12, top + j * H + 10), "%s, %s" % (lab, what) + ("" if lab == "B" else
                  ": %d of 921,600 pixels differ from B" % nums[v]), 20)
    label(d, (12, 14), "TOP: B as built.  BOTTOM: C (50 cabin-colour faces seen from outside and from no seat made dark). "
          "The rear deck is the body's own Trim engine lid in both: nothing of it changes.", 19)
    s.save(os.path.join(REN, "rear_glass_B_vs_C.png"))
    print("wrote rear_glass_B_vs_C.png", nums)
    im = Image.open(os.path.join(WORK, "fp_after_C.png")).convert("RGB")
    d2 = ImageDraw.Draw(im)
    label(d2, (12, 10), "C: first person, rest view (eye (-1.30, 3.30, 0.85), glass hidden): the same pixels as B's", 20)
    im.save(os.path.join(REN, "fp_C.png"))
    # what the rear deck is: the user's Roblox stills beside the same views with every surface in a flat colour by what it is
    IMP = os.path.dirname(CAR)
    stills = (os.path.join(IMP, "cyclone1", "stills", "Cyclone_rear3q_high.jpg"),
              os.path.join(IMP, "seats1", "stills", "Cyclone_dummy_above_glass.jpg"))
    ids = (os.path.join(WORK, "rearid_rear3q_high.png"), os.path.join(WORK, "rearid_above_behind.png"))
    W2, H2 = 880, 495
    t = Image.new("RGB", (W2 * 2, 56 + H2 * 2 + 64), (20, 20, 22))
    d3 = ImageDraw.Draw(t)
    for i, (st, idp) in enumerate(zip(stills, ids)):
        a = Image.open(st).convert("RGB")
        w0, h0 = a.size
        hh = int(w0 * 9 / 16)
        a = a.crop((0, (h0 - hh) // 2, w0, (h0 - hh) // 2 + hh)).resize((W2, H2), Image.LANCZOS)
        t.paste(a, (i * W2, 56))
        t.paste(Image.open(idp).convert("RGB").resize((W2, H2), Image.LANCZOS), (i * W2, 56 + H2))
    label(d3, (12, 14), "TOP: the Roblox stills (cyclone1 / seats1).  BOTTOM: the same meshes from about the same place, every "
          "surface in a flat colour by what it is", 19)
    label(d3, (12, 56 + 2 * H2 + 14), "black = Trim (17, 17, 17)   blue = Trim (27, 42, 53)   white = Paint   orange = Interior   "
          "purple = CabinTrim   cyan = glass", 19)
    t.save(os.path.join(REN, "rear_deck_what_is_it.png"))
    print("wrote fp_C.png, rear_deck_what_is_it.png")


if __name__ == "__main__":
    job = sys.argv[1] if len(sys.argv) > 1 else "outside"
    {"outside": outside, "outside_opaque": lambda: outside("opaque"), "diff": diff, "why": why, "fp": fp,
     "fp_ab": fp_ab, "outside_ab": outside_ab, "sil_diff": sil_diff, "rear_c": rear_c}[job]()
