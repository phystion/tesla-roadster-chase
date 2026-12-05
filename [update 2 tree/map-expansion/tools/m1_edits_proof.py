# m1_edits_proof.py (contract M1, "just map points", 2026-11-23): proves fixes\stage_mapbadges\edits.json.
#   1. applied in order to pre\src\Client\UI\MinimapPOI.lua (= today's src) it gives the staged file BYTE FOR BYTE;
#   2. applied backwards (new -> old, last first) to the staged file it gives pre again (the undo);
#   3. every old text stands exactly once in the text it is applied to, and none holds a DISTRICTS row or a bank row's
#      own text changed (the five bank rows stay as written);
#   4. the stored copy ServerStorage.MT2Assets.MapOriginals.MinimapPOI is today's file without the four mid-map names
#      (the rows of [update 2 tree/mt2/mapdata.lua; recorded in CLAUDE.md as 25,461 chars after the bank badges of
#      2026-11-22): the same edits apply to that text too, and the result is written to tools\m1_stored_copy_after.lua for
#      the planning session to compare with what it gets (and to compile).
#   5. today's src files still equal pre (nobody changed them since the stage was made); UI/MapIcons is not staged and
#      is today's file.
# Run: python -I m1_edits_proof.py <project root>
import hashlib
import json
import os
import sys

ROOT = sys.argv[1]
MX = os.path.join(ROOT, "[update 2 tree", "map-expansion")
ST = os.path.join(MX, "fixes", "stage_mapbadges")
REL = os.path.join("src", "Client", "UI")
N_EDITS = 8
fails = 0


def check(ok, what, info=""):
    global fails
    print(("ok    " if ok else "FAIL  ") + what + ("  (%s)" % info if info != "" else ""))
    if not ok:
        fails += 1


def read(path):
    return open(path, "rb").read()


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
print("      pre %d bytes sha1 %s" % (len(pre), hashlib.sha1(pre).hexdigest()))
print("      staged %d bytes sha1 %s" % (len(staged), hashlib.sha1(staged).hexdigest()))

# 2. the undo
back = apply(staged.decode("utf-8"), [[new, old] for old, new in reversed(pairs)], "undo").encode("utf-8")
check(back == pre, "the edits applied backwards to the staged file = pre, byte for byte")

# 3. no edit touches a DISTRICTS row; the bank rows stand in the staged file as in pre
rows = [ln for ln in pre.decode("utf-8").split("\n") if ln.startswith("\t{ id = ") and "label = " in ln]
check(len(rows) == 19, "pre has 19 DISTRICTS rows", len(rows))
touch = sum(1 for old, new in pairs for r in rows if r in old or r in new)
check(touch == 0, "no edit's text holds a DISTRICTS row", touch)
check(all("\r" not in old and "\r" not in new for old, new in pairs), "no carriage return in any edit")
place_rows = [ln for ln in pre.decode("utf-8").split("\n") if ln.startswith("\t{ id = ") and "kind = " in ln]
check(len(place_rows) == 7, "pre has 7 PLACES rows (Home, the garage, five banks)", len(place_rows))
st_text = staged.decode("utf-8")
check(all(st_text.count(r) == 1 for r in place_rows), "each of the 7 rows stands in the staged file as written")
check("MapIcons.badge(mm.marks, d, p.icon" in st_text and "Icon_" not in st_text, "the staged file still draws those rows with MapIcons.badge")

# 4. the stored copy: today's file less the four mid-map rows
mid = [r for r in rows if "[update 2 tree/mt2/mapdata.lua" in r]
check(len(mid) == 4, "the four mid-map rows (SKATE PARK, STUNT YARD, SOCCER FIELD, JUMP LANE)", len(mid))
stored = pre.decode("utf-8")
for r in mid:
    stored = stored.replace(r + "\n", "")
check(len(stored) == 25461, "today's file less those rows is 25,461 chars: the stored copy's recorded size", len(stored))
after = apply(stored, pairs, "stored copy")
out = os.path.join(MX, "tools", "m1_stored_copy_after.lua")
open(out, "wb").write(after.encode("utf-8"))
check(len(after) == len(stored) + (len(staged) - len(pre)), "the stored copy grows by the same %d chars" % (len(staged) - len(pre)), len(after))
want = st_text
for r in mid:
    want = want.replace(r + "\n", "")
check(after == want, "the stored copy after the edits = the staged file less the four mid-map rows")
print("      stored copy after: %d chars, sha1 %s -> %s" % (len(after), hashlib.sha1(after.encode("utf-8")).hexdigest(), out))

# 5. src is still what the stage was made from
for name in ("MinimapPOI.lua", "WorldMap.lua"):
    a = read(os.path.join(ROOT, REL, name))
    b = read(os.path.join(ST, "pre", REL, name))
    check(a == b, "src\\Client\\UI\\%s = pre (%d bytes, sha1 %s)" % (name, len(a), hashlib.sha1(a).hexdigest()))
    s = read(os.path.join(ST, REL, name))
    check(b"\r" not in s and s != b, "staged %s: LF line ends, differs from pre (%d bytes, sha1 %s)" % (name, len(s), hashlib.sha1(s).hexdigest()))
icons = read(os.path.join(ROOT, REL, "MapIcons.lua"))
check(not os.path.exists(os.path.join(ST, REL, "MapIcons.lua")) and not os.path.exists(os.path.join(ST, "pre", REL, "MapIcons.lua")),
      "UI/MapIcons is not staged (not changed)")
check(len(icons) == 46472 and hashlib.sha1(icons).hexdigest() == "f2722eb90a78bfac0decfc9f89833ecd82f2fbc0",
      "src\\Client\\UI\\MapIcons.lua is the file the checks ran on (46,472 bytes)", "%d %s" % (len(icons), hashlib.sha1(icons).hexdigest()))
staged_files = sorted(os.listdir(os.path.join(ST, REL)))
check(staged_files == ["MinimapPOI.lua", "WorldMap.lua"], "the stage holds two scripts", ",".join(staged_files))

print("m1_edits_proof: %s" % ("0 failed" if fails == 0 else "%d FAILED" % fails))
sys.exit(1 if fails else 0)
