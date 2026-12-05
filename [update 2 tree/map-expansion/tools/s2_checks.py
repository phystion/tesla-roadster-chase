# s2_checks.py  (contract S2, 2026-11-24): RUN EVERY OFFLINE CHECK OF THE STORES 3 STAGE, without touching S1's tools.
#   python -I -B s2_checks.py
# 1. builds tools/s2_data/run/:
#      stage/src/    today's src copies of the 12 store scripts S1 staged, with fixes/stage_stores3/src laid over them
#                    (what the place will hold after the push)
#      stage/build/  fixes/stage_stores2/build (the builders: unchanged by S2; stage_stores3/build/store_floors.lua is
#                    byte for byte the same, checked here)
#      stage/pre/src fixes/stage_stores2/pre/src (only S1's s1_compile reads it; not run: see below)
#      s1_host.luau  S1's, with ONE line changed: H.STAGE points at run/stage/ (nothing else of S1's is edited)
#      s1_fake.luau and the checks: S1's that still apply as they are (guard, banks, mission, builder), S2's two changed
#      copies (s2_service_check = s1_service_check with the new take rule; s2_client_check = s1_client_check with the
#      word, the holds and the one-part light) and S2's own s2_check.luau
# 2. runs tools/s2_compile.luau, s2_pace.py --prove and each check with Lune; prints each one's last line and a total.
# Not run: S1's s1_compile.luau (its "src == pre" line describes the STORES 2 push, which is in src now: s2_compile.luau
# holds the stores-3 stage instead), s1_service_check / s1_client_check as they are (replaced by the S2 copies: the
# report says which lines changed and why).
import filecmp
import os
import re
import shutil
import subprocess
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
MX = os.path.normpath(os.path.join(HERE, ".."))
ROOT = os.path.normpath(os.path.join(MX, "..", ".."))
LUNE = r"C:\Users\physt\Desktop\Roblox Games\+1 Jump Verity\world2-work\tools\lune.exe"
RUN = os.path.join(HERE, "s2_data", "run")
S2STAGE = os.path.join(MX, "fixes", "stage_stores3")
S1STAGE = os.path.join(MX, "fixes", "stage_stores2")
CHECKS = ["s1_guard_check.luau", "s1_banks_check.luau", "s1_mission_check.luau", "s1_builder_test.luau",
          "s2_service_check.luau", "s2_client_check.luau", "s2_check.luau"]


def files(d):
    for base, _, names in os.walk(d):
        for n in names:
            p = os.path.join(base, n)
            yield os.path.relpath(p, d)


def build():
    if os.path.isdir(RUN):
        shutil.rmtree(RUN)
    st = os.path.join(RUN, "stage")
    os.makedirs(st)
    # today's src for every script S1 staged, then the stores-3 files over them
    for rel in files(os.path.join(S1STAGE, "src")):
        dst = os.path.join(st, "src", rel)
        os.makedirs(os.path.dirname(dst), exist_ok=True)
        shutil.copyfile(os.path.join(ROOT, "src", rel), dst)
    for rel in files(os.path.join(S2STAGE, "src")):
        dst = os.path.join(st, "src", rel)
        os.makedirs(os.path.dirname(dst), exist_ok=True)
        shutil.copyfile(os.path.join(S2STAGE, "src", rel), dst)
    shutil.copytree(os.path.join(S1STAGE, "build"), os.path.join(st, "build"))
    shutil.copytree(os.path.join(S1STAGE, "pre"), os.path.join(st, "pre"))
    same = filecmp.cmp(os.path.join(S2STAGE, "build", "store_floors.lua"), os.path.join(S1STAGE, "build", "store_floors.lua"), shallow=False)
    host = open(os.path.join(HERE, "s1_host.luau"), encoding="utf-8").read()
    new, n = re.subn(r'H\.STAGE = H\.WORK \.\. "fixes/stage_stores2/"', 'H.STAGE = H.WORK .. "tools/s2_data/run/stage/" -- (S2: s2_checks.py)', host)
    assert n == 1, "s1_host.luau: the H.STAGE line was not found once"
    open(os.path.join(RUN, "s1_host.luau"), "w", encoding="utf-8", newline="\n").write(new)
    for name in ["s1_fake.luau"] + CHECKS:
        shutil.copyfile(os.path.join(HERE, name), os.path.join(RUN, name))
    return same


def lune(script, cwd, *args):
    p = subprocess.run([LUNE, "run", script] + list(args), cwd=cwd, capture_output=True, text=True, encoding="utf-8", errors="replace")
    return p.returncode, (p.stdout or "") + (p.stderr or "")


def main():
    # (python -I -B s2_checks.py s2_check.luau: build the run folder and run that one check only, printing all of it)
    only = [a for a in sys.argv[1:] if a.endswith(".luau")]
    same = build()
    print("stage_stores3/build/store_floors.lua is stage_stores2's byte for byte: %s" % same)
    if only:
        for c in only:
            code, out = lune(c, RUN)
            print(out)
            print("%s exit %d" % (c, code))
        return
    results = []
    code, out = lune("s2_compile.luau", HERE)
    results.append(("s2_compile.luau", code, out))
    p = subprocess.run([sys.executable, "-I", "-B", os.path.join(HERE, "s2_pace.py"), "--prove"], capture_output=True, text=True)
    results.append(("s2_pace.py --prove", p.returncode, p.stdout + p.stderr))
    for c in CHECKS:
        code, out = lune(c, RUN)
        results.append((c, code, out))
    bad = 0
    for name, code, out in results:
        lines = [l for l in out.splitlines() if l.strip()]
        fails = [l for l in lines if "FAIL" in l]
        last = lines[-1] if lines else "(no output)"
        for l in reversed(lines):
            if re.search(r"passed|different|compiled", l):
                last = l
                break
        print("%-24s exit %d  %s" % (name, code, last.strip()))
        for f in fails[:12]:
            print("      " + f.strip())
        if code != 0:
            bad += 1
    print("checks with a failure: %d of %d" % (bad, len(results)))
    sys.exit(1 if bad else 0)


if __name__ == "__main__":
    main()
