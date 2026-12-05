# B3, item 6: does tools/g2_design.py reproduce today's src/Shared/Activities.lua? Read only: the generator is imported and
# its rows are turned into Lua exactly as its outputs() does, but nothing is written anywhere (outputs() would write
# tools/g2_data/*.json and fixes/stage_activities2/src/Shared/Activities.lua). Its DATA block is compared with src's.
import os, sys

HERE = os.path.dirname(os.path.abspath(__file__))
MX = os.path.normpath(os.path.join(HERE, "..", "..", ".."))
TOOLS = os.path.join(MX, "tools")
sys.path.insert(0, TOOLS)
import contextlib, io
with contextlib.redirect_stdout(io.StringIO()):
    import g2_design as G
    places = G.build_all()
rows = [pl.row for pl in places if pl.row]
lua = "Activities.Places = {\n" + "".join("\t" + G.lua_value(r, 1) + ",\n" for r in rows) + "}\n"

src_path = os.path.normpath(os.path.join(MX, "..", "..", "src", "Shared", "Activities.lua"))
src = open(src_path, "r", newline="").read().replace("\r\n", "\n")
a = src.index("-- DATA BEGIN")
a = src.index("\n", a) + 1
b = src.index("-- DATA END")
same = src[a:b] == lua
rebuilt = src[:a] + lua + src[b:]
print("rows:", len(rows))
print("DATA block reproduced byte for byte (CR stripped):", same)
print("whole file reproduced (CR stripped):", rebuilt == src)
line13 = src.split("\n")[12]
print("line 13 (outside the DATA block, not written by the generator):", line13)
print("line 13 inside the DATA block:", a <= src.index(line13) < b)
# the staged copy (only line 13 corrected): its DATA block is the generator's too, every other line today's
st = open(os.path.join(HERE, "..", "src", "Shared", "Activities.lua"), "r", newline="").read()
sa = st.index("-- DATA BEGIN")
sa = st.index("\n", sa) + 1
sb = st.index("-- DATA END")
print("staged: DATA block = the generator's:", st[sa:sb] == lua)
dl = [i + 1 for i, (x, y) in enumerate(zip(src.split("\n"), st.split("\n"))) if x != y]
print("staged: lines that differ from today's:", dl, "of", len(st.split("\n")), "(same line count: %s)" % (len(st.split("\n")) == len(src.split("\n"))))
