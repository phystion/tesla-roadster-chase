"""ui2 agent (races local copy, 2026-11-06): draws a picture from a tools/ui_dump.lua JSON (the race screens exactly as
Studio laid them out: absolute rects, colours, gradients, strokes, corners, text), offline. Uses Studio's own fonts
(Montserrat stands in for Gotham, a cloud font), the menu's real 9-slice button art (build/upload/menu_btn_*.png) and the
cash icon; avatars and other images are grey placeholders, the 3D checkpoint marker isn't drawn.
APPROXIMATE: for layout / colour review while the races window can't show the edit view. Not a capture.
  python -I ui_render.py dump.json out.png [--bg backdrop.png] [--dim 0.45] [--ss 2]
"""
import glob
import json
import math
import os
import re
import sys

import numpy as np
from PIL import Image, ImageChops, ImageDraw, ImageFont

ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", ".."))
VERS = sorted(glob.glob(os.path.join(os.environ.get("LOCALAPPDATA", ""), "Roblox", "Versions", "version-*", "content", "fonts")),
              key=os.path.getmtime)
FONTS = VERS[-1] if VERS else ""
IMAGES = {
    "87147648342482": os.path.join(ROOT, "build", "upload", "menu_btn_primary.png"),
    "135292939159108": os.path.join(ROOT, "build", "upload", "menu_btn_secondary.png"),
    "135386857438502": os.path.join(ROOT, "build", "upload", "menu_bar_fill.png"),
    "116757469597173": os.path.join(ROOT, "assets", "icons", "cash.png"),
}
WEIGHTS = {"Thin": 100, "ExtraLight": 200, "Light": 300, "Regular": 400, "Medium": 500, "SemiBold": 600, "Bold": 700,
           "ExtraBold": 800, "Heavy": 900}
_img_cache = {}
_font_cache = {}
_face_cache = {}
unknown_images = set()


def face_file(family, weight, style):
    """the local font file nearest to a FontFace (weight, style); (path, synth_italic)"""
    key = (family, weight, style)
    if key in _face_cache:
        return _face_cache[key]
    w = WEIGHTS.get(weight, 400)
    italic = style == "Italic"
    fam = family.lower()
    out = None
    if "gotham" in fam:  # a cloud font: Montserrat is the closest local geometric sans
        name = "Montserrat-Black.ttf" if w >= 800 else "Montserrat-Bold.ttf" if w >= 600 else "Montserrat-Medium.ttf" if w >= 500 else "Montserrat-Regular.ttf"
        out = (os.path.join(FONTS, name), italic)
    else:
        m = re.search(r"families/([^/]+)\.json", family)
        jpath = os.path.join(FONTS, "families", m.group(1) + ".json") if m else ""
        best = None
        if jpath and os.path.exists(jpath):
            with open(jpath, encoding="utf-8") as fh:
                faces = json.load(fh).get("faces", [])
            for f in faces:
                aid = f.get("assetId", "")
                if not aid.startswith("rbxasset://fonts/"):
                    continue
                p = os.path.join(FONTS, aid[len("rbxasset://fonts/"):])
                if not os.path.exists(p):
                    continue
                score = abs(f.get("weight", 400) - w) + (0 if (f.get("style") == "italic") == italic else 250)
                if best is None or score < best[0]:
                    best = (score, p, f.get("style") == "italic")
        if best:
            out = (best[1], italic and not best[2])
        else:
            out = (os.path.join(FONTS, "Arimo-Bold.ttf" if w >= 600 else "Arimo-Regular.ttf"), italic)
    _face_cache[key] = out
    return out


def font(path, px):
    px = max(1, int(round(px)))
    key = (path, px)
    if key not in _font_cache:
        _font_cache[key] = ImageFont.truetype(path, px)
    return _font_cache[key]


def load_image(asset):
    m = re.search(r"(\d{5,})", asset or "")
    if asset and asset.startswith("rbxthumb"):
        return "avatar"
    if not m:
        return None
    aid = m.group(1)
    if aid not in IMAGES:
        unknown_images.add(asset)
        return None
    if aid not in _img_cache:
        _img_cache[aid] = Image.open(IMAGES[aid]).convert("RGBA")
    return _img_cache[aid]


def seq_interp(keys, t, channels):
    times = np.array([k[0] for k in keys], dtype=np.float32)
    if channels == 1:
        vals = np.array([k[1] for k in keys], dtype=np.float32)
        return np.interp(t, times, vals).astype(np.float32)
    out = []
    for c in range(channels):
        vals = np.array([k[1][c] for k in keys], dtype=np.float32)
        out.append(np.interp(t, times, vals).astype(np.float32))
    return np.stack(out, axis=-1)


def grad_fields(w, h, grad):
    """per-pixel colour (h, w, 3) 0..255 and transparency (h, w) of a UIGradient on a w x h box (pixel-space rotation)"""
    rot = math.radians(grad.get("rot", 0))
    c, s = math.cos(rot), math.sin(rot)
    ys, xs = np.mgrid[0:h, 0:w].astype(np.float32)
    dx, dy = xs - (w - 1) / 2.0, ys - (h - 1) / 2.0
    length = max(abs(w * c) + abs(h * s), 1e-6)
    t = (dx * c + dy * s) / length + 0.5
    off = grad.get("off", [0, 0])
    t = t - (off[0] * c + off[1] * s)
    t = np.clip(t, 0, 1)
    return seq_interp(grad["cs"], t, 3), seq_interp(grad["ts"], t, 1)


def rr_mask(w, h, r, inset=0.0):
    """rounded-rect coverage mask (L) of a w x h box shrunk by inset on each side"""
    m = Image.new("L", (max(1, w), max(1, h)), 0)
    x0, y0, x1, y1 = inset, inset, w - 1 - inset, h - 1 - inset
    if x1 < x0 or y1 < y0:
        return m
    d = ImageDraw.Draw(m)
    rr = max(0.0, min(r - inset, (x1 - x0) / 2.0, (y1 - y0) / 2.0))
    if rr >= 1:
        d.rounded_rectangle([x0, y0, x1, y1], radius=rr, fill=255)
    else:
        d.rectangle([x0, y0, x1, y1], fill=255)
    return m


def fill_layer(w, h, color, alpha, grad=None, mask=None):
    """RGBA layer: flat colour * gradient, alpha * (1 - gradient transparency) * mask"""
    if grad:
        gc, gt = grad_fields(w, h, grad)
        rgb = gc * (np.array(color, dtype=np.float32) / 255.0)
        a = alpha * (1.0 - gt)
    else:
        rgb = np.broadcast_to(np.array(color, dtype=np.float32), (h, w, 3))
        a = np.full((h, w), alpha, dtype=np.float32)
    if mask is not None:
        a = a * (np.asarray(mask, dtype=np.float32) / 255.0)
    arr = np.dstack([np.clip(rgb, 0, 255), np.clip(a * 255.0, 0, 255)]).astype(np.uint8)
    return Image.fromarray(arr, "RGBA")


def nine_slice(src, w, h, sc, ss):
    W, H = src.size
    l, t, r, b = sc
    if r <= l or b <= t:
        return src.resize((w, h), Image.LANCZOS)
    ml, mt, mr, mb = l * ss, t * ss, (W - r) * ss, (H - b) * ss
    if ml + mr > w:  # (Roblox shrinks the corners when they don't fit)
        k = w / (ml + mr)
        ml, mr = ml * k, mr * k
    if mt + mb > h:
        k = h / (mt + mb)
        mt, mb = mt * k, mb * k
    xs_src = [0, l, r, W]
    ys_src = [0, t, b, H]
    xs_dst = [0, int(round(ml)), int(round(w - mr)), w]
    ys_dst = [0, int(round(mt)), int(round(h - mb)), h]
    out = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    for i in range(3):
        for j in range(3):
            sw, sh = xs_src[i + 1] - xs_src[i], ys_src[j + 1] - ys_src[j]
            dw, dh = xs_dst[i + 1] - xs_dst[i], ys_dst[j + 1] - ys_dst[j]
            if sw <= 0 or sh <= 0 or dw <= 0 or dh <= 0:
                continue
            piece = src.crop((xs_src[i], ys_src[j], xs_src[i + 1], ys_src[j + 1])).resize((dw, dh), Image.LANCZOS)
            out.paste(piece, (xs_dst[i], ys_dst[j]))
    return out


def tint(img, color, transparency):
    arr = np.asarray(img, dtype=np.float32).copy()
    arr[..., :3] *= np.array(color, dtype=np.float32) / 255.0
    arr[..., 3] *= (1.0 - transparency)
    return Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8), "RGBA")


def avatar(w, h):
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    d.rectangle([0, 0, w - 1, h - 1], fill=(86, 92, 104, 255))
    d.ellipse([w * 0.3, h * 0.16, w * 0.7, h * 0.56], fill=(150, 156, 168, 255))
    d.ellipse([w * 0.14, h * 0.6, w * 0.86, h * 1.25], fill=(150, 156, 168, 255))
    return img


def wrap_lines(text, fnt, width, wrap):
    out = []
    for para in text.split("\n"):
        if not wrap:
            out.append(para)
            continue
        words = para.split(" ")
        cur = ""
        for wd in words:
            trial = wd if cur == "" else cur + " " + wd
            if fnt.getlength(trial) <= width or cur == "":
                cur = trial
            else:
                out.append(cur)
                cur = wd
        out.append(cur)
    return out


def text_layer(node, w, h, SS):
    t = node["text"]
    s = node.get("s", 1.0)
    txt = t.get("s") or ""
    if txt == "" or t.get("tr", 0) >= 1:
        return None, 0
    path, synth = face_file(t["fam"], t["wt"], t["st"])
    pad = node.get("pad") or [0, 0, 0, 0]
    pl, pr, pt, pb = [p * SS for p in pad]
    bw, bh = max(1, w - pl - pr), max(1, h - pt - pb)
    lh = t.get("lh", 1) or 1
    size = t["ts"] * s * SS
    wrap = t.get("wrap") or t.get("scaled")
    # Montserrat runs wider than Gotham: start from a typical ratio, then match the width Studio measured (TextBounds)
    kx = 0.84 if "gotham" in t["fam"].lower() else 1.0
    if t.get("scaled"):
        cap = min((node.get("maxTS") or 100) * s * SS, 100 * s * SS)
        lo, hi = 1.0, cap
        for _ in range(16):  # the biggest size that fits, like TextScaled
            mid = (lo + hi) / 2
            f = font(path, mid)
            lines = wrap_lines(txt, f, bw / kx, True)
            tw = max(f.getlength(ln) for ln in lines) * kx
            th = len(lines) * mid * lh
            if tw <= bw and th <= bh:
                lo = mid
            else:
                hi = mid
        size = lo
    f = font(path, size)
    lines = wrap_lines(txt, f, bw / kx, wrap)
    myw = max((f.getlength(ln) for ln in lines), default=0)
    tbw = (t.get("tb") or [0, 0])[0] * SS
    if myw > 0 and tbw > 0 and not t.get("scaled"):  # (TextBounds is the whole text, truncated or not)
        kx = max(0.6, min(1.4, tbw / myw))
    if t.get("trunc") == "AtEnd":
        for i, ln in enumerate(lines):
            if f.getlength(ln) * kx > bw:
                while ln and f.getlength(ln + "...") * kx > bw:
                    ln = ln[:-1]
                lines[i] = ln + "..."
    line_h = size * lh
    block_h = line_h * len(lines)
    stroke = node.get("stroke") if node.get("stroke") and node["stroke"].get("mode") == "Contextual" else None
    sw = int(round(stroke["th"] * SS)) if stroke else 0
    classic = t.get("str", 1) < 1
    cw = int(round(1 * s * SS)) if classic else 0
    m = max(sw, cw) + int(size * 0.5) + 4
    W, H = w + 2 * m, h + 2 * m
    if t.get("ya") == "Top":
        y0 = pt
    elif t.get("ya") == "Bottom":
        y0 = h - pb - block_h
    else:
        y0 = pt + (bh - block_h) / 2
    fill_mask = Image.new("L", (W, H), 0)
    stroke_mask = Image.new("L", (W, H), 0) if (sw or cw) else None
    k = 0.2  # a synthetic slant for italic faces the folder doesn't have: each line about its own middle
    for i, ln in enumerate(lines):
        nat = f.getlength(ln)
        lw = nat * kx
        if t.get("xa") == "Left":
            x = pl
        elif t.get("xa") == "Right":
            x = w - pr - lw
        else:
            x = pl + (bw - lw) / 2
        cy = y0 + line_h * i + line_h / 2
        for target, kw in ((fill_mask, {}), (stroke_mask, {"stroke_width": max(sw, cw), "stroke_fill": 255})):
            if target is None:
                continue
            # the line on its own strip at its natural width, squeezed to Studio's width, slanted, then placed
            sp = m
            strip_w = int(math.ceil(nat)) + 2 * sp
            lm = Image.new("L", (max(1, strip_w), H), 0)
            ImageDraw.Draw(lm).text((sp, cy + m), ln, font=f, fill=255, anchor="lm", **kw)
            if abs(kx - 1) > 0.01:
                lm = lm.resize((max(1, int(round(strip_w * kx))), H), Image.LANCZOS)
            if synth:
                lm = lm.transform(lm.size, Image.AFFINE, (1, k, -k * (cy + m), 0, 1, 0), Image.BICUBIC)
            canvas = Image.new("L", (W, H), 0)
            canvas.paste(lm, (int(round(x + m - sp * kx)), 0))
            target.paste(ImageChops.lighter(target, canvas))
    out = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    if stroke_mask:
        scol = stroke["col"] if stroke else t.get("scol", [0, 0, 0])
        str_ = stroke["tr"] if stroke else t.get("str", 0)
        out.alpha_composite(fill_layer(W, H, scol, (1 - str_) * (1 - t.get("tr", 0)), None, stroke_mask))
    grad = node.get("grad") if node.get("bt", 1) >= 1 else None  # (a text-only label's UIGradient colours its text)
    out.alpha_composite(fill_layer(W, H, t["col"], 1 - t.get("tr", 0), grad if grad else None, fill_mask)
                        if not grad else _grad_text(W, H, m, w, h, t["col"], 1 - t.get("tr", 0), grad, fill_mask))
    return out, m


def _grad_text(W, H, m, w, h, col, alpha, grad, mask):
    layer = fill_layer(w, h, col, alpha, grad)
    big = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    big.paste(layer, (m, m))
    arr = np.asarray(big, dtype=np.float32).copy()
    arr[..., 3] *= np.asarray(mask, dtype=np.float32) / 255.0
    return Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8), "RGBA")


def node_layer(node, SS):
    """the node's own look (background, image, text, border stroke) as one RGBA layer + its margin"""
    w, h = int(round(node["w"] * SS)), int(round(node["h"] * SS))
    if w <= 0 or h <= 0:
        return None, 0
    r = (node.get("corner") or 0) * SS
    st = node.get("stroke") if node.get("stroke") and node["stroke"].get("mode") != "Contextual" else None
    sm = int(math.ceil(st["th"] * SS)) + 2 if st else 0
    tl, tm = (text_layer(node, w, h, SS) if node.get("text") else (None, 0))
    m = max(sm, tm)
    W, H = w + 2 * m, h + 2 * m
    out = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    drew = False
    if node.get("bt", 1) < 1:
        out.alpha_composite(fill_layer(w, h, node["bg"], 1 - node["bt"], node.get("grad"), rr_mask(w, h, r)), (m, m))
        drew = True
    im = node.get("img")
    if im and im.get("tr", 0) < 1 and (im.get("id") or "") != "":
        src = load_image(im["id"])
        layer = None
        if src == "avatar":
            layer = avatar(w, h)
        elif src is not None:
            ro, rs = im.get("ro", [0, 0]), im.get("rs", [0, 0])
            if rs[0] > 0 and rs[1] > 0:
                src = src.crop((ro[0], ro[1], ro[0] + rs[0], ro[1] + rs[1]))
            stype = im.get("st", "Stretch")
            if stype == "Slice":
                layer = nine_slice(src, w, h, im["sc"], (im.get("ss") or 1) * SS)
            elif stype == "Fit":
                k = min(w / src.width, h / src.height)
                fw, fh = max(1, int(src.width * k)), max(1, int(src.height * k))
                layer = Image.new("RGBA", (w, h), (0, 0, 0, 0))
                layer.paste(src.resize((fw, fh), Image.LANCZOS), ((w - fw) // 2, (h - fh) // 2))
            elif stype == "Crop":
                k = max(w / src.width, h / src.height)
                fw, fh = max(1, int(src.width * k)), max(1, int(src.height * k))
                big = src.resize((fw, fh), Image.LANCZOS)
                layer = big.crop(((fw - w) // 2, (fh - h) // 2, (fw - w) // 2 + w, (fh - h) // 2 + h))
            else:
                layer = src.resize((w, h), Image.LANCZOS)
        else:
            layer = Image.new("RGBA", (w, h), (120, 124, 132, 150))
        if layer is not None:
            layer = tint(layer, im.get("col", [255, 255, 255]), im.get("tr", 0))
            if r >= 1:
                a = np.asarray(layer, dtype=np.float32).copy()
                a[..., 3] *= np.asarray(rr_mask(w, h, r), dtype=np.float32) / 255.0
                layer = Image.fromarray(a.astype(np.uint8), "RGBA")
            out.alpha_composite(layer, (m, m))
            drew = True
    if tl is not None:
        out.alpha_composite(tl, (m - tm, m - tm))
        drew = True
    if st and st.get("tr", 0) < 1:
        th = st["th"] * SS
        pos = st.get("pos", "Outer")
        if pos == "Center":
            outer, inner = th / 2, th / 2
        elif pos == "Inner":
            outer, inner = 0, th
        else:
            outer, inner = th, 0
        ow, oh = int(round(w + 2 * outer)), int(round(h + 2 * outer))
        om = rr_mask(ow, oh, r + outer)
        im_ = rr_mask(ow, oh, r + outer, inset=outer + inner)
        ring = np.clip(np.asarray(om, dtype=np.float32) - np.asarray(im_, dtype=np.float32), 0, 255).astype(np.uint8)
        layer = fill_layer(ow, oh, st["col"], 1 - st["tr"], None, Image.fromarray(ring, "L"))
        out.alpha_composite(layer, (int(round(m - outer)), int(round(m - outer))))
        drew = True
    if not drew:
        return None, 0
    return out, m


class Canvas:
    def __init__(self, w, h, SS):
        self.SS = SS
        self.img = Image.new("RGBA", (w, h), (0, 0, 0, 0))

    def put(self, layer, x, y, clip):
        """alpha-composite layer with its top-left at (x, y), cut to the clip rect (x0, y0, x1, y1)"""
        x, y = int(round(x)), int(round(y))
        cx0, cy0, cx1, cy1 = clip
        lx0, ly0 = max(x, cx0, 0), max(y, cy0, 0)
        lx1, ly1 = min(x + layer.width, cx1, self.img.width), min(y + layer.height, cy1, self.img.height)
        if lx1 <= lx0 or ly1 <= ly0:
            return
        piece = layer.crop((lx0 - x, ly0 - y, lx1 - x, ly1 - y))
        self.img.alpha_composite(piece, (lx0, ly0))


def draw_node(node, canvas, clip, SS):
    if not node.get("v", True) or node["w"] <= 0 or node["h"] <= 0:
        return
    if node.get("gt") is not None:  # CanvasGroup: its subtree as one layer, faded, cut to its bounds
        sub = Canvas(canvas.img.width, canvas.img.height, SS)
        inner = dict(node)
        inner.pop("gt")
        x0, y0 = node["x"] * SS, node["y"] * SS
        gclip = (max(clip[0], int(x0)), max(clip[1], int(y0)), min(clip[2], int(x0 + node["w"] * SS)), min(clip[3], int(y0 + node["h"] * SS)))
        draw_node(inner, sub, gclip, SS)
        a = np.asarray(sub.img, dtype=np.float32).copy()
        a[..., 3] *= (1 - node["gt"])
        canvas.img.alpha_composite(Image.fromarray(a.astype(np.uint8), "RGBA"))
        return
    layer, m = node_layer(node, SS)
    if layer is not None:
        rot = node.get("r", 0) or 0
        cx, cy = (node["x"] + node["w"] / 2) * SS, (node["y"] + node["h"] / 2) * SS
        if abs(rot) > 0.01:
            layer = layer.rotate(-rot, resample=Image.BICUBIC, expand=True)
        canvas.put(layer, cx - layer.width / 2, cy - layer.height / 2, clip)
    kids = sorted(node.get("kids") or [], key=lambda k: (k.get("z", 1), k.get("i", 0)))
    if node.get("clip"):
        x0, y0 = node["x"] * SS, node["y"] * SS
        clip = (max(clip[0], int(math.floor(x0))), max(clip[1], int(math.floor(y0))),
                min(clip[2], int(math.ceil(x0 + node["w"] * SS))), min(clip[3], int(math.ceil(y0 + node["h"] * SS))))
        if clip[2] <= clip[0] or clip[3] <= clip[1]:
            return
    for k in kids:
        draw_node(k, canvas, clip, SS)


def backdrop(w, h, path=None):
    if path and os.path.exists(path):
        src = Image.open(path).convert("RGBA")
        k = max(w / src.width, h / src.height)
        big = src.resize((max(1, int(src.width * k)), max(1, int(src.height * k))), Image.LANCZOS)
        return big.crop(((big.width - w) // 2, (big.height - h) // 2, (big.width - w) // 2 + w, (big.height - h) // 2 + h))
    ys = np.linspace(0, 1, h, dtype=np.float32)[:, None]
    top, mid, bot = np.array([118, 140, 166]), np.array([92, 98, 108]), np.array([38, 41, 47])
    col = np.where(ys < 0.55, top + (mid - top) * (ys / 0.55), mid + (bot - mid) * ((ys - 0.55) / 0.45))
    arr = np.broadcast_to(col[:, None, :], (h, w, 3)) if col.ndim == 2 else np.broadcast_to(col, (h, w, 3))
    arr = np.broadcast_to(col.reshape(h, 1, 3), (h, w, 3))
    rgba = np.dstack([arr, np.full((h, w), 255)]).astype(np.uint8)
    return Image.fromarray(rgba, "RGBA")


def render(dump_path, out_path, bg=None, dim=0.0, SS=2):
    with open(dump_path, encoding="utf-8") as fh:
        d = json.load(fh)
    vw, vh = int(d["view"][0]), int(d["view"][1])
    canvas = Canvas(vw * SS, vh * SS, SS)
    canvas.img.alpha_composite(backdrop(vw * SS, vh * SS, bg))
    if dim > 0:
        canvas.img.alpha_composite(Image.new("RGBA", canvas.img.size, (0, 0, 0, int(255 * dim))))
    for g in sorted(d["guis"], key=lambda g: g.get("d", 0)):
        if not g.get("e", True):
            continue
        clip = (0, 0, canvas.img.width, canvas.img.height)
        for k in sorted(g.get("kids") or [], key=lambda k: (k.get("z", 1), k.get("i", 0))):
            draw_node(k, canvas, clip, SS)
    out = canvas.img.resize((vw, vh), Image.LANCZOS).convert("RGB")
    out.save(out_path)
    return out_path


if __name__ == "__main__":
    args = sys.argv[1:]
    bg, dim, ss = None, 0.0, 2
    if "--bg" in args:
        i = args.index("--bg")
        bg = args[i + 1]
        del args[i:i + 2]
    if "--dim" in args:
        i = args.index("--dim")
        dim = float(args[i + 1])
        del args[i:i + 2]
    if "--ss" in args:
        i = args.index("--ss")
        ss = int(args[i + 1])
        del args[i:i + 2]
    print(render(args[0], args[1], bg, dim, ss))
    if unknown_images:
        print("placeholders for:", ", ".join(sorted(unknown_images)))
