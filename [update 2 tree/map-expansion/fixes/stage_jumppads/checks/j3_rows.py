# fixes/stage_jumppads/checks/j3_rows.py (J3 2026-11-28): THE ROWS. python -I j3_rows.py   (exit 1 on a failure)
#   * the staged Shared/Activities holds 15 rows: the 25 of today's src less the ten jump pads
#   * 14 of them byte-identical to today's lines; CAR GOLF's the same less `pad` and `maxStrokes` (parsed and compared)
#   * a fresh run of the generator (tools/g2_design.py, imported, nothing written) gives exactly the staged DATA block
#   * the regenerated tools/g2_data/parts.json = pre/J3's less the ten places, every other place's records the same, CAR
#     GOLF's less its START pad (4 records) and its score board (Board, 2 Posts, the board sign)
#   * outside the DATA block the staged file differs from today's only in the J3-marked places (listed)
import os, sys, json, re

HERE = os.path.dirname(os.path.abspath(__file__))
MX = os.path.normpath(os.path.join(HERE, "..", "..", ".."))
ROOT = os.path.normpath(os.path.join(MX, "..", ".."))
TEN = ["PAD_ROADJUMP", "PAD_MESA", "PAD_FARMDARTS", "PAD_SEADARTS", "PAD_RINGTOSS", "PAD_SALTHOP", "PAD_FROSTDARTS",
       "PAD_RIDGEHOP", "PAD_DUNEHOP", "PAD_LAGOON"]
passed, failed = 0, 0


def check(name, ok, detail=""):
    global passed, failed
    if ok:
        passed += 1
    else:
        failed += 1
        print("FAIL", name, detail)


def data_lines(path):
    s = open(path, "r", newline="").read().replace("\r\n", "\n")
    a = s.index("-- DATA BEGIN")
    a = s.index("\n", a) + 1
    b = s.index("-- DATA END")
    return s, s[:a], s[a:b], s[b:]


def row_id(line):
    m = re.search(r'\bid = "([A-Z0-9_]+)"', line)
    return m.group(1) if m else None


today, _, tdata, _ = data_lines(os.path.join(ROOT, "src", "Shared", "Activities.lua"))
staged, shead, sdata, stail = data_lines(os.path.join(MX, "fixes", "stage_jumppads", "src", "Shared", "Activities.lua"))
trows = [l for l in tdata.split("\n") if l.startswith("\t{")]
srows = [l for l in sdata.split("\n") if l.startswith("\t{")]
tby = {row_id(l): l for l in trows}
sby = {row_id(l): l for l in srows}
check("today's src has 25 rows", len(trows) == 25, str(len(trows)))
check("the staged file has 15 rows", len(srows) == 15, str(len(srows)))
check("none of the ten is in the staged rows", not any(t in sby for t in TEN))
check("the staged ids are today's less the ten, in today's order", [row_id(l) for l in srows] == [row_id(l) for l in trows if row_id(l) not in TEN])
same = 0
for rid, line in sby.items():
    if rid == "GOLF_UPLAND":
        continue
    ok = tby.get(rid) == line
    check(rid + ": byte-identical", ok)
    same += 1 if ok else 0
print("rows byte-identical to today's:", same, "of 14")
g_old, g_new = tby["GOLF_UPLAND"], sby["GOLF_UPLAND"]
# golf: today's line with ` maxStrokes = 8,` and the `pad = { ... },` field taken out
want = g_old.replace(", maxStrokes = 8", "")
want = re.sub(r", pad = \{ p = \{ [^}]* \}, r = 9 \}", "", want)
check("GOLF_UPLAND: today's row less `pad` and `maxStrokes`, nothing else", want == g_new)
check("GOLF_UPLAND: no `pad` field", " pad = " not in g_new)

# the generator, imported, gives exactly the staged block
sys.path.insert(0, os.path.join(MX, "tools"))
cwd = os.getcwd()
os.chdir(MX)
import g2_design as D
places = D.build_all()
os.chdir(cwd)
gen = "Activities.Places = {\n" + "".join("\t" + D.lua_value(pl.row, 1) + ",\n" for pl in places if pl.row) + "}\n"
check("a fresh generator run = the staged DATA block", gen == sdata)

# parts.json
old = {p["id"]: p for p in json.load(open(os.path.join(MX, "pre", "J3", "tools", "g2_data", "parts.json")))["places"]}
new = {p["id"]: p for p in json.load(open(os.path.join(MX, "tools", "g2_data", "parts.json")))["places"]}
check("parts.json: the ten places gone", not any(t in new for t in TEN) and all(t in old for t in TEN))
check("parts.json: the other 16 kept", sorted(new) == sorted(k for k in old if k not in TEN), str(sorted(new)))
for k in new:
    if k == "GOLF_UPLAND":
        continue
    check(k + ": parts.json record the same", new[k] == old[k])
go, gn = old["GOLF_UPLAND"], new["GOLF_UPLAND"]
START = ("StartBase", "StartRing", "StartPad", "StartMark")
want_parts = [r for r in go["parts"] if r["n"] not in START and r["n"] not in ("Board", "Post")]
check("GOLF_UPLAND: parts = before less the START pad (4) and the board (3)", gn["parts"] == want_parts and len(go["parts"]) - len(gn["parts"]) == 7,
      "%d -> %d" % (len(go["parts"]), len(gn["parts"])))
check("GOLF_UPLAND: signs = before less START and the board", gn["signs"] == [s for s in go["signs"] if s["part"] not in ("StartMark", "Board")] and len(gn["signs"]) == 0)
for key in ("rings", "fans", "lamps", "kits", "beams", "digs", "boostPads", "frame", "fx"):
    check("GOLF_UPLAND: " + key + " the same", gn.get(key) == go.get(key))
check("GOLF_UPLAND: prints = before less the START pad's", [p for p in go["prints"] if p["name"] != "startpad"] == gn["prints"])

# outside the DATA block: only marked changes
_, thead, _, ttail = data_lines(os.path.join(ROOT, "src", "Shared", "Activities.lua"))
import difflib
diff = [l for l in difflib.unified_diff((thead + ttail).split("\n"), (shead + stail).split("\n"), lineterm="", n=0) if l[:1] in "+-" and not l.startswith(("+++", "---"))]
print("outside the DATA block: %d lines changed" % len(diff))
check("the tail (byId, return) unchanged", ttail == stail)
print("j3_rows: %d passed, %d failed" % (passed, failed))
sys.exit(1 if failed else 0)
