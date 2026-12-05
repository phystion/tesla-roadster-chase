# m4_rebase.py (contract M4, MAP NAMES 2026-11-24, round 3): carries contract M4's CODE onto a newer src\ when src\ moved
# under the stage. The code = the difference between the old pre and the old stage with every name taken out (the bare
# skeleton: `lune run m4_emit.luau <root> <old stage> <out> all undo`), as [old, new] pairs grown by whole lines until each
# old text is unique in the old pre; applied to today's file, each old text must stand there EXACTLY ONCE, else it stops
# and says which. MapData has no code (only the names, written by the emitter).
# Run: python -I m4_rebase.py <old pre dir> <old bare dir> <today's UI dir> <out dir>
# Then: lune run m4_emit.luau <root> <out dir> <out dir>   (the names from map_names.lua)
import difflib
import os
import shutil
import sys

old_pre, old_bare, today, out = sys.argv[1:5]


def read(p):
    with open(p, "rb") as f:
        b = f.read()
    assert b"\r" not in b, p
    return b.decode("ascii")


def pairs_for(pre, new):
    a = pre.splitlines(keepends=True)
    b = new.splitlines(keepends=True)
    sm = difflib.SequenceMatcher(a=a, b=b, autojunk=False)
    res = []
    for tag, i1, i2, j1, j2 in sm.get_opcodes():
        if tag == "equal":
            continue
        c = 0
        while True:
            lo, hi = max(0, i1 - c), min(len(a), i2 + c)
            old = "".join(a[lo:hi])
            if old and pre.count(old) == 1:
                break
            c += 1
            assert c < 400
        res.append([lo, hi, j1 - (i1 - lo), j2 + (hi - i2)])
    merged = []
    for h in res:
        if merged and h[0] <= merged[-1][1]:
            m = merged[-1]
            m[1], m[3] = max(m[1], h[1]), max(m[3], h[3])
        else:
            merged.append(h)
    return [["".join(a[lo:hi]), "".join(b[jlo:jhi])] for lo, hi, jlo, jhi in merged]


os.makedirs(out, exist_ok=True)
bad = 0
for name in ("MapRoadNames", "MinimapPOI", "WorldMap"):
    prs = pairs_for(read(os.path.join(old_pre, name + ".lua")), read(os.path.join(old_bare, name + ".lua")))
    text = read(os.path.join(today, name + ".lua"))
    for i, (o, n) in enumerate(prs):
        cnt = text.count(o)
        if cnt != 1:
            bad += 1
            print("  %s pair %d: its old text stands %d times in today's file:\n%s" % (name, i + 1, cnt, o[:400]))
            continue
        text = text.replace(o, n, 1)
    with open(os.path.join(out, name + ".lua"), "wb") as f:
        f.write(text.encode("ascii"))
    print("  %s: %d code pairs carried onto today's file (%d bytes)" % (name, len(prs), len(text)))
shutil.copyfile(os.path.join(today, "MapData.lua"), os.path.join(out, "MapData.lua"))
print("m4_rebase: %d pairs failed" % bad)
sys.exit(1 if bad else 0)
