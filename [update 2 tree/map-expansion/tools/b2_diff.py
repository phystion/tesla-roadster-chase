# tools/b2_diff.py (contract B2, 2026-11-24): the staged files against pre\src\ and today's src\: a unified diff with line
# numbers, and whether pre\ still equals src\ byte for byte (so the push's compare-and-swap holds).
#   python -I tools/b2_diff.py
import difflib, hashlib, pathlib, sys

ROOT = pathlib.Path(r"C:\Users\physt\Desktop\Roblox Games\Fast Games\Roadster Escape")
STAGE = ROOT / "[update 2 tree" / "map-expansion" / "fixes" / "stage_bankchase"
FILES = ["Shared/Missions/ChaseRules.lua", "Shared/BankHeist.lua"]

bad = 0
for rel in FILES:
    src = (ROOT / "src" / rel).read_bytes()
    pre = (STAGE / "pre" / "src" / rel).read_bytes()
    st = (STAGE / "src" / rel).read_bytes()
    same = src == pre
    bad += 0 if same else 1
    print(f"== {rel}: src == pre: {same} (src {len(src)} B, pre {len(pre)} B, staged {len(st)} B, staged CR bytes {st.count(13)})")
    print("   sha1 pre", hashlib.sha1(pre).hexdigest()[:12], "staged", hashlib.sha1(st).hexdigest()[:12])
    a = pre.decode("utf-8").split("\n")
    b = st.decode("utf-8").split("\n")
    for line in difflib.unified_diff(a, b, "pre/" + rel, "stage/" + rel, n=0, lineterm=""):
        print("  " + line[:160])
sys.exit(bad)
