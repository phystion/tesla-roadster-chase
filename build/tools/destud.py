"""Remove the baked lego-stud marks from a CarPack colour atlas.

Usage: python -I destud.py <in.png> <out.png> [mask.png]
The studs are ~15 px square shading marks (shadow on the left and bottom edge) on a
~32.75 px grid (1024 atlas). Every stud has the same baked shape, so they are found by
normalised cross-correlation with a stud template (stud_template.npy, built from the
Korolla atlas by build_template()). Only the matched stud boxes change: they are filled
from a guided period-average (the mean of a 33x33 window - one full grid period, which
cancels the lattice - over pixels of the same region on a median guide). Wheels, facets,
lights and trim keep their original pixels.
"""
import os
import sys

import numpy as np
from PIL import Image, ImageFilter
from scipy import ndimage
from scipy.signal import fftconvolve

HERE = os.path.dirname(os.path.abspath(__file__))
TEMPLATE = os.path.join(HERE, "stud_template.npy")
PERIOD = 33
STEP = 3
RANGE_SIGMA = 7.0
GUIDE_SIZE = 15
T = 21  # template size
MATCH = 0.45  # NCC needed for a stud
MIN_STD = 2.0  # levels of local contrast needed (flat areas never match)
BOX = 16  # half-size of the box replaced around a stud centre (a full period: boxes merge)
FILL_GUIDE, FILL_SIGMA = 21, 11.0  # second fill pass


def lum_of(src):
    return src.mean(2)


def guide_of(img):
    return np.asarray(img.filter(ImageFilter.MedianFilter(GUIDE_SIZE)), np.float64)


def ncc(resid, tpl):
    t = tpl - tpl.mean()
    t /= np.linalg.norm(t) + 1e-9
    n = t.size
    num = fftconvolve(resid, t[::-1, ::-1], mode="same")
    s1 = ndimage.uniform_filter(resid, T) * n
    s2 = ndimage.uniform_filter(resid * resid, T) * n
    var = np.maximum(s2 - s1 * s1 / n, 1e-9)
    score = num / np.sqrt(var)
    score[np.sqrt(var / n) < MIN_STD] = 0
    return score


def peaks(score, thr):
    mx = ndimage.maximum_filter(score, 17)
    ys, xs = np.nonzero((score == mx) & (score > thr))
    return ys, xs


def residual(img):
    rgb = img.convert("RGB")
    src = np.asarray(rgb, np.float64)
    guide = guide_of(rgb)
    return src, guide, lum_of(src) - lum_of(guide)


def build_template(path, cx, cy):
    """Bootstrap the template from one stud at (cx, cy), then average the best matches."""
    _, _, resid = residual(Image.open(path))
    h = T // 2
    tpl = resid[cy - h:cy + h + 1, cx - h:cx + h + 1].copy()
    for _ in range(3):
        score = ncc(resid, tpl)
        ys, xs = peaks(score, 0.6)
        order = np.argsort(-score[ys, xs])[:300]
        patches = [resid[y - h:y + h + 1, x - h:x + h + 1] for y, x in zip(ys[order], xs[order])
                   if h <= y < resid.shape[0] - h and h <= x < resid.shape[1] - h]
        tpl = np.mean(patches, 0)
    np.save(TEMPLATE, tpl)
    return tpl, len(patches)


def fill_of(src, guide, sigma=RANGE_SIGMA):
    glum = lum_of(guide)
    h, w = glum.shape
    half = PERIOD // 2
    sp = np.pad(src, ((half, half), (half, half), (0, 0)), mode="edge")
    gp = np.pad(glum, half, mode="edge")
    acc = np.zeros_like(src)
    wsum = np.zeros((h, w))
    for dy in range(-half, half + 1, STEP):
        for dx in range(-half, half + 1, STEP):
            gs = gp[half + dy:half + dy + h, half + dx:half + dx + w]
            wt = np.exp(-((gs - glum) ** 2) / (2 * sigma ** 2))
            acc += sp[half + dy:half + dy + h, half + dx:half + dx + w] * wt[..., None]
            wsum += wt
    return acc / wsum[..., None]


def destud(img):
    tpl = np.load(TEMPLATE)
    src, guide, resid = residual(img)
    # Some atlases were baked with the light from the other side: bright L, dark inside.
    score = ncc(resid, tpl)
    ys, xs = peaks(np.maximum(score, -score), MATCH)
    mask = np.zeros(resid.shape)
    for y, x in zip(ys, xs):
        mask[max(y - BOX, 0):y + BOX + 1, max(x - BOX, 0):x + BOX + 1] = 1
    soft = ndimage.uniform_filter(ndimage.maximum_filter(mask, 3), 3)[..., None]
    out = soft * fill_of(src, guide) + (1 - soft) * src
    # second pass inside the stud boxes: a coarser guide and wider range so the faint dome
    # dots the first pass leaves on flat panels average out too (edges are outside the boxes)
    guide2 = np.asarray(Image.fromarray(np.clip(out, 0, 255).astype(np.uint8)).filter(ImageFilter.MedianFilter(FILL_GUIDE)), np.float64)
    out = soft * fill_of(out, guide2, FILL_SIGMA) + (1 - soft) * src
    return Image.fromarray(np.clip(np.rint(out), 0, 255).astype(np.uint8)), mask, len(ys)


def main():
    if sys.argv[1] == "--template":
        tpl, n = build_template(sys.argv[2], int(sys.argv[3]), int(sys.argv[4]))
        print("template from", n, "studs")
        return
    out, mask, n = destud(Image.open(sys.argv[1]))
    out.save(sys.argv[2])
    if len(sys.argv) > 3:
        Image.fromarray((mask * 255).astype(np.uint8)).save(sys.argv[3])
    print(os.path.basename(sys.argv[1]), "studs", n)


if __name__ == "__main__":
    main()
