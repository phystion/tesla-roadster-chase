# m2_edits_proof.py (contract M2, 2026-11-23; after m1_edits_proof.py): proves fixes\stage_mapbadges2\edits.json.
#   1. applied in order to pre\src\Client\UI\MinimapPOI.lua (= today's src) it gives the staged file BYTE FOR BYTE;
#   2. applied backwards (new -> old, last first) to the staged file it gives pre again (the undo);
#   3. every old text stands exactly once in the text it is applied to; none holds a DISTRICTS row (the stored copy
#      differs there) or a carriage return; the seven standing PLACES rows stand in the staged file as written;
#   4. the stored copy ServerStorage.MT2Assets.MapOriginals.MinimapPOI: recorded in CLAUDE.md as 33,852 chars after M1's
#      edits = today's file less the four mid-map names (the rows of [update 2 tree/mt2/mapdata.lua). The same edits
#      apply to that text (each old text once), and to M1's own forecast of it (tools\m1_stored_copy_after.lua); the
#      result is written to tools\m2_stored_copy_after.lua for the planning session to compare with what it gets;
#   5. today's three src files still equal pre (nobody changed them since the stage was made); the stage holds exactly
#      the three scripts, each with LF line ends and different from pre;
#   6. the two scripts without a stored copy: the staged UI/MapIcons is today's with ONE block put in, two lines of
#      header and one NAMES line (every line of today's file still stands, in order); UI/WorldMap likewise but for the
#      lines its three edits replace.
# Run: python -I m2_edits_proof.py <project root>
import difflib
import re
import hashlib
import json
import os
import sys

ROOT = sys.argv[1]
MX = os.path.join(ROOT, "[update 2 tree", "map-expansion")
ST = os.path.join(MX, "fixes", "stage_mapbadges2")
REL = os.path.join("src", "Client", "UI")
N_EDITS = 7
NAMES = ("MapIcons.lua", "MinimapPOI.lua", "WorldMap.lua")
fails = 0
passed = 0


def check(ok, what, info=""):
    global fails, passed
    print(("ok    " if ok else "FAIL  ") + what + ("  (%s)" % info if info != "" else ""))
    if ok:
        passed += 1
    else:
        fails += 1


def read(path):
    return open(path, "rb").read()


def sha(b):
    return hashlib.sha1(b).hexdigest()


def apply(text, pairs, what):
    for i, (old, new) in enumerate(pairs, 1):
        n = text.count(old)
        check(n == 1, "%s: edit %d's old text stands exactly once" % (what, i), n)
        text = text.replace(old, new)
    return text


pairs = json.loads(read(os.path.join(ST, "edits.json")).decode("ascii"))
pre = read(os.path.join(ST, "pre", REL, "MinimapPOI.lua"))
staged = read(os.path.join(ST, REL, "MinimapPOI.lua"))
check(len(pairs) == N_EDITS, "edits.json holds %d [old, new] pairs" % N_EDITS, len(pairs))

# 1. pre -> staged
got = apply(pre.decode("utf-8"), pairs, "pre").encode("utf-8")
check(got == staged, "edits.json applied to pre = the staged UI/MinimapPOI, byte for byte", "%d vs %d bytes" % (len(got), len(staged)))
print("      pre %d bytes sha1 %s" % (len(pre), sha(pre)))
print("      staged %d bytes sha1 %s" % (len(staged), sha(staged)))

# 2. the undo
back = apply(staged.decode("utf-8"), [[new, old] for old, new in reversed(pairs)], "undo").encode("utf-8")
check(back == pre, "the edits applied backwards to the staged file = pre, byte for byte")

# 3. no edit touches a DISTRICTS row; the standing rows stand in the staged file as in pre
rows = [ln for ln in pre.decode("utf-8").split("\n") if ln.startswith("\t{ id = ") and "label = " in ln]
check(len(rows) == 19, "pre has 19 DISTRICTS rows", len(rows))
touch = sum(1 for old, new in pairs for r in rows if r in old or r in new)
check(touch == 0, "no edit's text holds a DISTRICTS row", touch)
check(all("\r" not in old and "\r" not in new for old, new in pairs), "no carriage return in any edit")
check(all(all(ord(ch) < 128 for ch in old + new) for old, new in pairs), "every edit is plain ASCII")
place_rows = [ln for ln in pre.decode("utf-8").split("\n") if ln.startswith("\t{ id = ") and "kind = " in ln]
check(len(place_rows) == 7, "pre has 7 written PLACES rows (Home, the garage, five banks)", len(place_rows))
st_text = staged.decode("utf-8")
check(all(st_text.count(r) == 1 for r in place_rows), "each of the 7 rows stands in the staged file as written")
check(re.search(r"MinimapPOI\.point(Size)?\(", st_text) is None and "MinimapPOI.POINT" not in st_text and "point = true" not in st_text and "p.point" not in st_text,
      "the staged file defines, calls and sets no point(), pointSize(), POINT or `point` any more")
check(st_text.count("MapIcons.badge(mm.marks, d, p.icon") == 1, "the staged file draws every place with MapIcons.badge (one call)")

# 4. the stored copy: today's file less the four mid-map rows
mid = [r for r in rows if "[update 2 tree/mt2/mapdata.lua" in r]
check(len(mid) == 4, "the four mid-map rows (SKATE PARK, STUNT YARD, SOCCER FIELD, JUMP LANE)", len(mid))
stored = pre.decode("utf-8")
for r in mid:
    stored = stored.replace(r + "\n", "")
check(len(stored) == 33852, "today's file less those rows is 33,852 chars: the stored copy's recorded size after M1", len(stored))
after = apply(stored, pairs, "stored copy")
out = os.path.join(MX, "tools", "m2_stored_copy_after.lua")
open(out, "wb").write(after.encode("utf-8"))
check(len(after) == len(stored) + (len(staged) - len(pre)), "the stored copy grows by the same %d chars" % (len(staged) - len(pre)), len(after))
want = st_text
for r in mid:
    want = want.replace(r + "\n", "")
check(after == want, "the stored copy after the edits = the staged file less the four mid-map rows")
print("      stored copy after: %d chars, sha1 %s -> %s" % (len(after), sha(after.encode("utf-8")), out))
m1_after = os.path.join(MX, "tools", "m1_stored_copy_after.lua")
if os.path.exists(m1_after):
    t = read(m1_after).decode("utf-8")
    check(len(t) == 33852, "M1's forecast of the stored copy (tools\\m1_stored_copy_after.lua) is 33,852 chars", len(t))
    t2 = apply(t, pairs, "M1's forecast of the stored copy")
    check(len(t2) == len(after), "... and the edits take it to the same %d chars" % len(after), len(t2))
    check(sorted(t2.split("\n")) == sorted(after.split("\n")), "... the same lines (its DISTRICTS rows stand in another order: 75_map's later runs)")

# 5. src is still what the stage was made from
for name in NAMES:
    a = read(os.path.join(ROOT, REL, name))
    b = read(os.path.join(ST, "pre", REL, name))
    check(a == b, "src\\Client\\UI\\%s = pre (%d bytes, sha1 %s)" % (name, len(a), sha(a)))
    s = read(os.path.join(ST, REL, name))
    check(b"\r" not in s and s != b, "staged %s: LF line ends, differs from pre (%d bytes, sha1 %s)" % (name, len(s), sha(s)))
staged_files = sorted(os.listdir(os.path.join(ST, REL)))
check(staged_files == list(NAMES), "the stage holds the three scripts", ",".join(staged_files))
check(sorted(os.listdir(os.path.join(ST, "pre", REL))) == list(NAMES), "pre holds the same three")

# 6. MapIcons and WorldMap: what changed, by lines
for name, max_gone in (("MapIcons.lua", 0), ("WorldMap.lua", 20)):
    a = read(os.path.join(ST, "pre", REL, name)).decode("utf-8").split("\n")
    b = read(os.path.join(ST, REL, name)).decode("utf-8").split("\n")
    added = gone = 0
    for tag, i1, i2, j1, j2 in difflib.SequenceMatcher(None, a, b, autojunk=False).get_opcodes():
        if tag in ("replace", "delete"):
            gone += i2 - i1
        if tag in ("replace", "insert"):
            added += j2 - j1
    check(gone <= max_gone, "%s: at most %d of today's lines are gone or changed" % (name, max_gone), "+%d / -%d lines" % (added, gone))
    print("      %s: +%d / -%d lines" % (name, added, gone))
a = pre.decode("utf-8").split("\n")
b = st_text.split("\n")
added = gone = 0
for tag, i1, i2, j1, j2 in difflib.SequenceMatcher(None, a, b, autojunk=False).get_opcodes():
    if tag in ("replace", "delete"):
        gone += i2 - i1
    if tag in ("replace", "insert"):
        added += j2 - j1
print("      MinimapPOI.lua: +%d / -%d lines" % (added, gone))
icons = read(os.path.join(ST, REL, "MapIcons.lua")).decode("utf-8")
check(icons.count("DRAW.store = function") == 1 and icons.count("DRAW.act_") == 7, "the staged UI/MapIcons has DRAW.store and seven DRAW.act_ icons")
check("rbxassetid" not in icons.replace(read(os.path.join(ST, "pre", REL, "MapIcons.lua")).decode("utf-8"), "") and "ImageLabel" not in icons,
      "no image id, no ImageLabel in UI/MapIcons (drawn in code)")
for name in NAMES:
    s = read(os.path.join(ST, REL, name)).decode("utf-8")
    bad = [ln for ln in s.split("\n") if "%d" in ln and "format" in ln and ln not in read(os.path.join(ST, "pre", REL, name)).decode("utf-8")]
    check(len(bad) == 0, "staged %s: no new string.format with %%d" % name, len(bad))

print("m2_edits_proof: %d passed, %s" % (passed, "0 failed" if fails == 0 else "%d FAILED" % fails))
sys.exit(1 if fails else 0)
