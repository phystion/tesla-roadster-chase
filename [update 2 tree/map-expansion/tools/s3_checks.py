# s3_checks.py  (contract S3, 2026-11-24): RUN EVERY OFFLINE CHECK OF THE STORES 4 STAGE (tools/s2_checks.py's way; no
# file of S1's or S2's is edited).
#   python -I -B s3_checks.py                 everything (s3_pace.py first: the service check walks its runs)
#   python -I -B s3_checks.py s3_check.luau   build the run folder and run that one check only, printing all of it
# 1. builds tools/s3_data/run/:
#      stage/src/    today's src copies of the 12 store scripts S1 staged, with fixes/stage_stores4/src laid over them
#                    (what the place will hold after the push: today's src = STORES 3 ROUND 2 + the three STORES 4 files)
#      stage/build/  fixes/stage_stores2/build (the builders: unchanged by S2 and S3)
#      stage/pre/src fixes/stage_stores2/pre/src (only S1's s1_compile reads it: not run)
#      s1_host.luau  S1's, with ONE line changed: H.STAGE points at run/stage/
#      the checks:   S1's and S2's that still hold as they are (s1_guard_check, s1_banks_check, s1_mission_check,
#                    s1_builder_test, s2_check) and S3's: s3_service_check (= s2_service_check with the charge where it
#                    held the homing chase, + the S3 cases), s3_client_check (= s2_client_check with the lifted apex and the
#                    charge where it held the flat patch and the chase, + the S3 cases), s3_check (the maths)
# 2. runs s3_compile.luau, s2_pace.py --prove, s3_pace.py and each check with Lune; prints each one's last line and a total.
# Not run: s2_service_check / s2_client_check as they are (they hold the chase and the flat patch: replaced by the S3
# copies; reports/S3.md says which lines changed and why), s2_compile (it holds the STORES 3 stage, which is in src now).
import os
import re
import shutil
import subprocess
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
MX = os.path.normpath(os.path.join(HERE, ".."))
ROOT = os.path.normpath(os.path.join(MX, "..", ".."))
LUNE = r"C:\Users\physt\Desktop\Roblox Games\+1 Jump Verity\world2-work\tools\lune.exe"
RUN = os.path.join(HERE, "s3_data", "run")
S3STAGE = os.path.join(MX, "fixes", "stage_stores4")
S1STAGE = os.path.join(MX, "fixes", "stage_stores2")
CHECKS = ["s1_guard_check.luau", "s1_banks_check.luau", "s1_mission_check.luau", "s1_builder_test.luau", "s2_check.luau",
          "s3_check.luau", "s3_service_check.luau", "s3_client_check.luau"]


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
    for rel in files(os.path.join(S1STAGE, "src")):
        dst = os.path.join(st, "src", rel)
        os.makedirs(os.path.dirname(dst), exist_ok=True)
        shutil.copyfile(os.path.join(ROOT, "src", rel), dst)
    for rel in files(os.path.join(S3STAGE, "src")):
        dst = os.path.join(st, "src", rel)
        os.makedirs(os.path.dirname(dst), exist_ok=True)
        shutil.copyfile(os.path.join(S3STAGE, "src", rel), dst)
    shutil.copytree(os.path.join(S1STAGE, "build"), os.path.join(st, "build"))
    shutil.copytree(os.path.join(S1STAGE, "pre"), os.path.join(st, "pre"))
    host = open(os.path.join(HERE, "s1_host.luau"), encoding="utf-8").read()
    new, n = re.subn(r'H\.STAGE = H\.WORK \.\. "fixes/stage_stores2/"', 'H.STAGE = H.WORK .. "tools/s3_data/run/stage/" -- (S3: s3_checks.py)', host)
    assert n == 1, "s1_host.luau: the H.STAGE line was not found once"
    open(os.path.join(RUN, "s1_host.luau"), "w", encoding="utf-8", newline="\n").write(new)
    for name in ["s1_fake.luau"] + CHECKS:
        shutil.copyfile(os.path.join(HERE, name), os.path.join(RUN, name))


def lune(script, cwd, *args):
    p = subprocess.run([LUNE, "run", script] + list(args), cwd=cwd, capture_output=True, text=True, encoding="utf-8", errors="replace")
    return p.returncode, (p.stdout or "") + (p.stderr or "")


def main():
    only = [a for a in sys.argv[1:] if a.endswith(".luau")]
    build()
    if only:
        for c in only:
            code, out = lune(c, RUN)
            print(out)
            print("%s exit %d" % (c, code))
        return
    results = []
    code, out = lune("s3_compile.luau", HERE)
    results.append(("s3_compile.luau", code, out))
    p = subprocess.run([sys.executable, "-I", "-B", os.path.join(HERE, "s2_pace.py"), "--prove"], capture_output=True, text=True)
    results.append(("s2_pace.py --prove", p.returncode, p.stdout + p.stderr))
    p = subprocess.run([sys.executable, "-I", "-B", os.path.join(HERE, "s3_pace.py")], capture_output=True, text=True)
    results.append(("s3_pace.py", p.returncode, p.stdout + p.stderr + ("\ncompiled: the model ran" if p.returncode == 0 else "")))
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
