"""Generate ONE transparent PNG with Codex's built-in image tool, with SUBJECT reference images.

    python -I build/tools/codex_ref_image.py --out assets/icons/raw/cardart/glow.png --prompt "..." \
        --ref ref1.png --note "OUR car: copy its exact body shape" --ref ref2.png --note "house style" \
        [--style "..."] [--stroke none|PX] [--size 1024] [--effort medium]

The codex-images skill's codex_image.py takes one --ref and tells Codex to match its STYLE, not its
subject. The garage card art needs our own car as the subject (plus a style sample), so this variant
attaches several images and says what each one is for. Everything else is the skill's own machinery
(imported from ~/.claude/skills/codex-images/scripts): the user's mandatory line "make in png format
with a transparent background", the outline / one-shape rules, the newest desktop Codex binary, the
never-overwrite copy (name-v2.png ...) and the check line.
"""

import argparse
import glob
import os
import shutil
import subprocess
import sys
import tempfile
import time

SKILL = os.path.join(os.path.expanduser("~"), ".claude", "skills", "codex-images", "scripts")
sys.path.insert(0, SKILL)
import codex_image as ci  # noqa: E402
from check_png import check  # noqa: E402


def build_prompt(a, refs, notes, out_name: str) -> str:
    lines = [
        "Generate ONE image with your built-in image generation tool (image_gen). Do not write code to draw it.",
        ci.MANDATORY,
        f"Subject: {a.prompt}",
    ]
    if refs:
        lines.append("Attached reference images, in order:")
        for i, (r, n) in enumerate(zip(refs, notes), 1):
            lines.append(f"  {i}. {os.path.basename(r)}: {n}")
    lines += [
        f"Canvas: square {a.size}x{a.size} px; the subject centred with roughly an 8% empty transparent margin "
        "on every side (nothing touches or crosses the edges).",
        f"Outline: {ci.stroke_rule(a)}",
        f"Style: {a.style or ci.DEFAULT_STYLE}",
        "Keep the generated alpha channel: real transparency, never a white, grey or checkerboard background.",
        f"When it is done, copy the final PNG into the current working directory as '{out_name}' and reply "
        "with only that file name.",
    ]
    return "\n".join(lines)


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--out", required=True)
    ap.add_argument("--prompt", required=True)
    ap.add_argument("--ref", action="append", default=[])
    ap.add_argument("--note", action="append", default=[])
    ap.add_argument("--stroke", default="none")
    ap.add_argument("--stroke-ratio", type=float, default=None)
    ap.add_argument("--stroke-color", default="000000")
    ap.add_argument("--size", type=int, default=1024)
    ap.add_argument("--style", default=None)
    ap.add_argument("--effort", default="medium")
    ap.add_argument("--timeout", type=int, default=900)
    a = ap.parse_args()
    if len(a.note) != len(a.ref):
        sys.exit("give one --note per --ref")

    out = ci.free_path(os.path.abspath(a.out))
    os.makedirs(os.path.dirname(out), exist_ok=True)
    work = tempfile.mkdtemp(prefix="codex_img_")
    name = "image.png"
    prompt = build_prompt(a, a.ref, a.note, name)
    cmd = [ci.find_codex(), "exec", "-C", work, "--skip-git-repo-check", "--approve-for-me",
           "-c", f'model_reasoning_effort="{a.effort}"', "-o", os.path.join(work, "reply.txt")]
    for r in a.ref:
        cmd += ["-i", os.path.abspath(r)]
    cmd.append("-")
    started = time.time()
    with open(os.path.join(work, "log.txt"), "w", encoding="utf-8") as log:
        proc = subprocess.run(cmd, input=prompt, text=True, encoding="utf-8", stdout=log, stderr=subprocess.STDOUT,
                              timeout=a.timeout)
    produced = os.path.join(work, name)
    if not os.path.exists(produced):
        pngs = sorted(glob.glob(os.path.join(work, "*.png")), key=os.path.getmtime, reverse=True)
        produced = pngs[0] if pngs else ""
    if proc.returncode != 0 or not produced:
        print(f"FAILED (codex exit {proc.returncode}); log: {os.path.join(work, 'log.txt')}")
        return 1
    shutil.copyfile(produced, out)
    print(f"saved {out} ({time.time() - started:.0f} s)")
    print("prompt:\n" + prompt)
    print("check: " + check(out))
    return 0


if __name__ == "__main__":
    sys.exit(main())
