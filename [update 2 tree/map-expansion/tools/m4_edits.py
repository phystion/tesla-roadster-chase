# m4_edits.py (contract M4, MAP NAMES 2026-11-24): the stored copies' edits. ServerStorage.MT2Assets.MapOriginals holds
# StringValue copies of UI/MapRoadNames, UI/MinimapPOI and UI/MapData that later jobs (mt2/mapdata.lua) make the scripts
# again from; they must carry contract M4's code and names too. This makes fixes/stage_mapnames/edits.json: per script,
# [old, new] text pairs, in order, each old text standing EXACTLY ONCE in today's file (pre), made from the difference
# pre -> staged (each hunk grown by whole lines of context until its old text is unique), and PROVES them:
#   1 applied in order to pre they give the staged file byte for byte; 2 backwards (new -> old, last first) give pre;
#   3 each old text stands once in pre at its turn; 4 (MinimapPOI) the same pairs on the stored copy as M2 + M3 left it
#   (tools/m2_stored_copy_after.lua with fixes/stage_mapbadges2/edits_quiet.json applied): each old once, the result
#   compiles is checked by tools/m4_compile.luau on m4_data/stored_MinimapPOI_after.lua; 5 src still equals pre (bytes).
# UI/WorldMap has no stored copy (75_map keeps MapData, MinimapPOI, MapRoadNames).
# Run: python -I m4_edits.py <project root>
import difflib
import json
import os
import sys

ROOT = sys.argv[1]
MX = os.path.join(ROOT, "[update 2 tree", "map-expansion")
ST = os.path.join(MX, "fixes", "stage_mapnames")
passed = failed = 0


def ok(c, what):
    global passed, failed
    if c:
        passed += 1
    else:
        failed += 1
        print("  FAIL", what)


def read(p):
    with open(p, "rb") as f:
        b = f.read()
    assert b"\r" not in b, p
    return b.decode("ascii")


def pairs_for(pre, new):
    a = pre.splitlines(keepends=True)
    b = new.splitlines(keepends=True)
    sm = difflib.SequenceMatcher(a=a, b=b, autojunk=False)
    hunks = [op for op in sm.get_opcodes() if op[0] != "equal"]
    # grow each hunk by context lines until its old text is unique; merge hunks that touch
    out = []
    for tag, i1, i2, j1, j2 in hunks:
        c = 0
        while True:
            lo, hi = max(0, i1 - c), min(len(a), i2 + c)
            old = "".join(a[lo:hi])
            if old and pre.count(old) == 1:
                break
            c += 1
            assert c < 400, "no unique context"
        out.append([lo, hi, j1 - (i1 - lo), j2 + (hi - i2)])
    merged = []
    for h in out:
        if merged and h[0] <= merged[-1][1]:
            m = merged[-1]
            m[1] = max(m[1], h[1])
            m[3] = max(m[3], h[3])
        else:
            merged.append(h)
    res = []
    for lo, hi, jlo, jhi in merged:
        res.append(["".join(a[lo:hi]), "".join(b[jlo:jhi])])
    return res


def apply(text, prs, check_once=True, label=""):
    for i, (o, n) in enumerate(prs):
        cnt = text.count(o)
        if check_once:
            ok(cnt == 1, "%s pair %d: its old text stands %d times" % (label, i + 1, cnt))
        if cnt == 0:
            return None
        text = text.replace(o, n, 1)
    return text


edits = {}
for name in ("MapRoadNames", "MinimapPOI", "MapData"):
    pre = read(os.path.join(ST, "pre", "src", "Client", "UI", name + ".lua"))
    new = read(os.path.join(ST, "src", "Client", "UI", name + ".lua"))
    src = read(os.path.join(ROOT, "src", "Client", "UI", name + ".lua"))
    if name == "MapData":
        # one pair on the anchor every MapData has (the stored copy's districts line differs from the script's)
        key = "\n\tdistricts = {"
        i = new.find(key) + len(key)
        j = new.find("--[[M4", i)
        assert j == i, "MapData: the M4 blocks are not right after districts = {"
        k = i
        while new.startswith("--[[M4", k):
            mark = new[k + 6: new.find("B]]", k)]
            k = new.find("--[[M4" + mark + "E]]", k) + len("--[[M4" + mark + "E]]")
        prs = [[key, key + new[i:k]]]
    else:
        prs = pairs_for(pre, new)
    edits[name] = prs
    got = apply(pre, prs, True, name)
    ok(got == new, "%s: pre + %d pairs = the staged file byte for byte" % (name, len(prs)))
    back = new
    for o, n in reversed(prs):
        back = back.replace(n, o, 1) if back.count(n) >= 1 else back
    ok(back == pre, "%s: backwards gives pre" % name)
    ok(src == pre, "%s: src still equals pre" % name)
    print("  %s: %d pairs, %d -> %d bytes" % (name, len(prs), len(pre), len(new)))

# the stored MinimapPOI as M2 + M3 left it
st = read(os.path.join(MX, "tools", "m2_stored_copy_after.lua"))
quiet = json.load(open(os.path.join(MX, "fixes", "stage_mapbadges2", "edits_quiet.json"), encoding="utf-8"))
for o, n in quiet:
    assert st.count(o) == 1, "edits_quiet does not apply to m2_stored_copy_after"
    st = st.replace(o, n, 1)
ok(len(st) == 35439, "the stored MinimapPOI rebuilt = 35,439 chars as recorded (got %d)" % len(st))
after = apply(st, edits["MinimapPOI"], True, "stored MinimapPOI")
ok(after is not None, "the pairs apply to the stored MinimapPOI")
if after is not None:
    open(os.path.join(MX, "tools", "m4_data", "stored_MinimapPOI_after.lua"), "w", encoding="ascii", newline="\n").write(after)
    print("  stored MinimapPOI: %d -> %d chars" % (len(st), len(after)))
json.dump(edits, open(os.path.join(ST, "edits.json"), "w", encoding="ascii", newline="\n"), indent=1)
print("m4_edits: %d passed, %d failed -> %s" % (passed, failed, os.path.join(ST, "edits.json")))
sys.exit(1 if failed else 0)
