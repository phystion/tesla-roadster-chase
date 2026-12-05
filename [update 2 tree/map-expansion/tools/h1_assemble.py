"""tools/h1_assemble.py (contract H1): puts the generated module table (tools/h1_data/kit_modules.lua, from
tools/h1_modules.py) into 78_citykit.lua between its MODULES markers. Run after h1_modules.py.

    python -I tools/h1_assemble.py
"""
import os

HERE = os.path.dirname(os.path.abspath(__file__))
MX = os.path.dirname(HERE)
path = os.path.join(MX, "78_citykit.lua")
src = open(path, encoding="utf-8").read()
table = open(os.path.join(HERE, "h1_data", "kit_modules.lua"), encoding="utf-8").read().rstrip("\n")
a = src.index("-- MODULES BEGIN")
a = src.index("\n", a) + 1
b = src.index("-- MODULES END")
new = src[:a] + table + "\n" + src[b:]
if new != src:
    open(path, "w", encoding="utf-8", newline="\n").write(new)
    print("78_citykit.lua: module table written (%d lines)" % table.count("\n"))
else:
    print("78_citykit.lua: module table unchanged")
