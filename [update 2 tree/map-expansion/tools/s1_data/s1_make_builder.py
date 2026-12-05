# s1_make_builder.py  (contract S1, phase 2): how fixes/stage_stores2/build/build_stores.lua was first put together:
# build_stores.template.lua (this folder) with the original builder's S.styles block spliced in WORD FOR WORD
# (backups/2026-11-20-garage-bank/build_stores.lua, from "S.styles = {" to the line before "local TONES"), so the nine
# looks are exactly the v9 / v10 ones. AFTER THE PLANNING SESSION HAS EDITED THE STAGED build_stores.lua BY HAND (its
# PROPS table), DO NOT RUN THIS AGAIN: it would overwrite those edits ("check" only compares).
#   python -I -B s1_make_builder.py          write the staged builder
#   python -I -B s1_make_builder.py check    say whether the staged builder is still template + styles
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
MX = os.path.normpath(os.path.join(HERE, "..", ".."))
ROOT = os.path.normpath(os.path.join(MX, "..", ".."))
ORIG = os.path.join(ROOT, "backups", "2026-11-20-garage-bank", "build_stores.lua")
OUT = os.path.join(MX, "fixes", "stage_stores2", "build", "build_stores.lua")
MARK = "--@@STYLES@@"

orig = open(ORIG, encoding="utf-8").read().replace("\r\n", "\n")
a = orig.index("\nS.styles = {\n") + 1
b = orig.index("\nlocal TONES = {")
styles = orig[a:b].rstrip("\n")
assert styles.count("S.styles.") == 6 and styles.startswith("S.styles = {"), "the original's styles block is not what it was"
tpl = open(os.path.join(HERE, "build_stores.template.lua"), encoding="utf-8").read()
assert tpl.count(MARK) == 1
out = tpl.replace(MARK, styles)
if len(sys.argv) > 1 and sys.argv[1] == "check":
    cur = open(OUT, encoding="utf-8").read().replace("\r\n", "\n") if os.path.exists(OUT) else ""
    print("the staged builder %s template + styles" % ("==" if cur == out else "IS NOT (hand edits, as intended once PROPS is corrected)"))
else:
    os.makedirs(os.path.dirname(OUT), exist_ok=True)
    open(OUT, "w", encoding="utf-8", newline="\n").write(out)
    print("written %s: %d lines (%d of them the original's styles)" % (OUT, out.count("\n"), styles.count("\n") + 1))
