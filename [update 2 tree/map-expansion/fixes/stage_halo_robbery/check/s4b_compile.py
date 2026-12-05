# s4b_compile.py  (contract S4b, 2026-11-25): THE STAGE'S FILES, as tools/s3_compile.luau held S3's:
#   * every .lua / .luau of the stage compiles (Lune's luau.compile, the project's way: _COMMON "Tools on this PC")
#   * each pre/src copy is today's src byte for byte (Studio = src: 323 / 323, the contract)
#   * each hand-edited staged script and builder against what it was made from (src, or the standing builder): its line ends
#     are today's (LF), and every changed stretch (difflib's) has the mark HALO ROBBERY 2026-11-25 in it or within 3 lines
#     of it (StoreShops is generated: gen/s4_emit.py proves it inserts only); the lines of the original that are gone are
#     listed (a hunk that replaces lines says so)
#   python -I -B check/s4b_compile.py
import difflib
import os
import subprocess
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
STAGE = os.path.normpath(os.path.join(HERE, ".."))
MX = os.path.normpath(os.path.join(STAGE, "..", ".."))
ROOT = os.path.normpath(os.path.join(MX, "..", ".."))
LUNE = r"C:\Users\physt\Desktop\Roblox Games\+1 Jump Verity\world2-work\tools\lune.exe"
MARK = "HALO ROBBERY 2026-11-25"
SCRIPTS = ["Shared/BankHeist.lua", "Shared/BankClerk.lua", "Shared/StoreShops.lua", "Client/Controllers/BankHeistController.lua",
           "Client/Controllers/StoreShelfController.lua", "Client/UI/MinimapPOI.lua"]
BUILDERS = {"build/build_garage_bank.lua": os.path.join(ROOT, "backups", "2026-11-20-garage-bank", "build_garage_bank.lua"),
            "build/build_stores.lua": os.path.join(MX, "fixes", "stage_stores2", "build", "build_stores.lua")}
COMPILE = """local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local bad = 0
for _, p in process.args do
	local ok, err = pcall(function() luau.compile(fs.readFile(p)) end)
	if not ok then bad += 1 print("FAIL compile " .. p .. ": " .. tostring(err)) end
end
print("compiled " .. #process.args .. ", failed " .. bad)
"""


def read(p):
    with open(p, encoding="utf-8", newline="") as f:
        return f.read()


def main():
    fails, checks = [], 0
    # 1. compile
    files = []
    for base, _, names in os.walk(STAGE):
        if os.sep + "run" in base or os.sep + "_tmp" in base:
            continue
        for n in names:
            if n.endswith(".lua") or n.endswith(".luau"):
                files.append(os.path.join(base, n).replace("\\", "/"))
    tmp = os.path.join(HERE, "_compile.luau")
    open(tmp, "w", encoding="utf-8", newline="\n").write(COMPILE)
    p = subprocess.run([LUNE, "run", tmp] + files, capture_output=True, text=True, encoding="utf-8", errors="replace")
    os.remove(tmp)
    out = (p.stdout or "") + (p.stderr or "")
    print(out.strip().splitlines()[-1] if out.strip() else "(no output)")
    for l in out.splitlines():
        if l.startswith("FAIL"):
            fails.append(l)
    checks += len(files)
    # 2. pre = src
    for rel in SCRIPTS:
        checks += 1
        if read(os.path.join(STAGE, "pre", "src", rel)) != read(os.path.join(ROOT, "src", rel)):
            fails.append("pre/src/%s is not today's src byte for byte" % rel)
    # 3. marked hunks
    pairs = [(os.path.join(STAGE, "src", rel), os.path.join(ROOT, "src", rel), rel) for rel in SCRIPTS if rel != "Shared/StoreShops.lua"]
    pairs += [(os.path.join(STAGE, rel), src, rel) for rel, src in BUILDERS.items()]
    for new_p, old_p, rel in pairs:
        old, new = read(old_p), read(new_p)
        checks += 1
        if ("\r\n" in old) != ("\r\n" in new):
            fails.append("%s: its line ends are not the original's" % rel)
        ol, nl = old.split("\n"), new.split("\n")
        ops = difflib.SequenceMatcher(None, ol, nl, autojunk=False).get_opcodes()
        hunks, gone = 0, 0
        for tag, i1, i2, j1, j2 in ops:
            if tag == "equal":
                continue
            hunks += 1
            gone += i2 - i1
            near = "\n".join(nl[max(0, j1 - 3):min(len(nl), j2 + 3)])
            checks += 1
            if MARK not in near:
                fails.append("%s: a changed stretch (new lines %d .. %d) without the mark: %r" % (rel, j1 + 1, j2, "\n".join(nl[j1:j2])[:160]))
        print("%-48s %d changed stretches, %d lines of the original replaced, all marked" % (rel, hunks, gone) if not [f for f in fails if f.startswith(rel)] else "%-48s %d stretches: SEE FAILS" % (rel, hunks))
    print("RESULT: %d checks, %d failed" % (checks, len(fails)))
    for f in fails:
        print("  FAIL " + f)
    sys.exit(1 if fails else 0)


if __name__ == "__main__":
    main()
