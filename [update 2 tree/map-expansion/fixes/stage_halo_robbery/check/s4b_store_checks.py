# s4b_store_checks.py  (contract S4b, 2026-11-25): S1's, S2's and S3's OWN OFFLINE CHECKS ON THIS STAGE (tools/s3_checks.py's
# way; no file of S1's, S2's or S3's is edited). The contract's point 4: the two new shops through S1's fit and sims and S2 /
# S3's rules, BankHeistService accepting a take at each new place, the nine and the banks as they were.
#   python -I -B check/s4b_store_checks.py                    everything (gen/s4_sims.py must have run: its gen/data/)
#   python -I -B check/s4b_store_checks.py s3_check.luau      build the run folder and run that one check, printing all of it
# 1. builds check/run/:
#      stage/src/    today's src copies of the store scripts S1 staged (fixes/stage_stores2/src's list), with THIS stage's
#                    src laid over them (what the place will hold after this job's push)
#      stage/build/  THIS stage's build/ (build_stores.lua, store_floors.lua, build_garage_bank.lua)
#      stage/pre/    fixes/stage_stores2/pre (only S1's s1_compile reads it: not run)
#      data/         gen/data/ (S1's s1_results / s1_fingerprint, S2's and S3's results: the nine's rows as they are + the
#                    two Halo floors' from gen/s4_sims.py)
#      s1_host.luau  S1's, with TWO lines changed: H.STAGE -> run/stage/, H.DATA -> run/data/
#      the checks:   S1's / S2's / S3's (tools/s3_checks.py's list), each a copy with only the lines below changed, every one
#                    printed by this runner: the S2 / S3 results' paths (-> run/data/), and where a check counts the places
#                    (14 -> 17, 9 shops -> 11) or lists the keys BankHeist may gain (+ RoomLamps). Every other line is theirs.
# 2. runs each with Lune; prints each one's last line and a total.
import os
import re
import shutil
import subprocess
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
STAGE = os.path.normpath(os.path.join(HERE, ".."))
MX = os.path.normpath(os.path.join(STAGE, "..", ".."))
ROOT = os.path.normpath(os.path.join(MX, "..", ".."))
TOOLS = os.path.join(MX, "tools")
LUNE = r"C:\Users\physt\Desktop\Roblox Games\+1 Jump Verity\world2-work\tools\lune.exe"
RUNSTAGE = os.path.join(HERE, "run")
RUNBASE = os.path.join(HERE, "run_base")
S1STAGE = os.path.join(MX, "fixes", "stage_stores2")
CHECKS = ["s1_guard_check.luau", "s1_banks_check.luau", "s1_mission_check.luau", "s1_builder_test.luau", "s2_check.luau",
          "s3_check.luau", "s3_service_check.luau", "s3_client_check.luau", "s4b_offline.luau"]
OWN = ["s4b_offline.luau"]
BASECHECKS = [c for c in CHECKS if c != "s4b_offline.luau"]  # this stage's own (check/), copied into the run as they are
# (check, old text, new text, why): the only lines changed in the copies (each must be found exactly as many times as said)
PATCHES = [
    ("*", 'H.WORK .. "tools/s2_data/s2_results.json"', 'H.DATA .. "s2_results.json"', "S2's results: the run's (the nine's rows + the two)"),
    ("*", 'H.WORK .. "tools/s3_data/s3_results.json"', 'H.DATA .. "s3_results.json"', "S3's results: the run's (the nine's rows + the two)"),
    # (both runs, the baseline too: S3's rest test gives its test player the id 3000 + the shop's place in the loop over a
    # table, and that order changes when the table has two more keys; the player then differs and three of the nine's
    # rest tests fail by it alone (aviator, surf, ski: shown 2026-11-25: with the numbers fixed both runs pass all). Fixed
    # numbers: the nine in S1's order, then the two.)
    ("*", '\tfor key, _ in RES do\n\t\tshopNo += 1\n',
     '\tlocal ORDERNO = { minimart = 1, pawn = 2, chips = 3, surf = 4, fish = 5, electronics = 6, ski = 7, jeweler = 8, aviator = 9, robots = 10, balloons = 11 } -- (S4b)\n'
     '\tfor key, _ in RES do\n\t\tshopNo = ORDERNO[key]\n', "fixed test-player numbers"),
    # COUNTS: the checks hold their counts of shops / places / items; with Halo City's three places there are 11 shops,
    # 17 places, 84 items, 88 careless runs, 44 misses (each count, nothing else, as the two new shops add it)
    ("s1_guard_check.luau", 'T.ok(count == 9, "nine floors', 'T.ok(count == 11, "eleven floors', "11 floors"),
    ("s1_banks_check.luau", '#A.Places == 14 and #B.Places == 14, "5 banks, 9 stores, the same order"',
     '#A.Places == 14 and #B.Places == 17, "5 banks, 9 stores, the same order (+ Halo City\'s 3 after them)"', "17 places"),
    ("s1_banks_check.luau", 'T.ok(k == "pay", "new in BankHeist: " .. k .. " (only `pay`)")',
     'T.ok(k == "pay" or k == "RoomLamps", "new in BankHeist: " .. k .. " (only `pay`, and S4b\'s `RoomLamps`)")', "RoomLamps is S4b's one new key"),
    ("s1_banks_check.luau", 'T.ok(shops == 9, "... its nine stores', 'T.ok(shops == 11, "... its eleven stores', "11 shops"),
    ("s1_banks_check.luau", 'T.ok(bare == 9, label', 'T.ok(bare == 11, label', "11 bare shop rows"),
    ("s1_mission_check.luau", 'T.ok(runs == 68, "68 getaways', 'T.ok(runs == 84, "84 getaways', "84 = 68 + 2 x 8"),
    ("s2_check.luau", 'T.ok(holds == 9, "holdFor in all nine shops', 'T.ok(holds == 11, "holdFor in all eleven shops', "11 shops"),
    ("s3_service_check.luau", 'T.ok(shopsDone == 9, "nine shops (', 'T.ok(shopsDone == 11, "eleven shops (', "11 shops"),
    ("s3_service_check.luau", 'T.ok(front + tops == 68, "68 items in all (', 'T.ok(front + tops == 84, "84 items in all (', "84 items"),
    ("s3_service_check.luau", 'T.ok(s2 == 9, "S2: nine shops")', 'T.ok(s2 == 11, "S2: eleven shops")', "11 shops"),
    ("s3_service_check.luau", 'T.ok(total == 72 and', 'T.ok(total == 88 and', "88 careless runs"),
    ("s3_service_check.luau", 'T.ok(okHit == 9,', 'T.ok(okHit == 11,', "11 shops"),
    ("s3_service_check.luau", 'T.ok(okBesideOut == 9,', 'T.ok(okBesideOut == 11,', "11 shops"),
    ("s3_service_check.luau", 'T.ok(okBesideIn == 9,', 'T.ok(okBesideIn == 11,', "11 shops"),
    ("s3_service_check.luau", 'T.ok(okRound == 36 and', 'T.ok(okRound == 44 and', "44 misses"),
    ("s3_service_check.luau", 'T.ok(okSeeRound == 36,', 'T.ok(okSeeRound == 44,', "44 misses"),
    ("s3_service_check.luau", 'T.ok(okRest == 9 and okSeeBack == 9,', 'T.ok(okRest == 11 and okSeeBack == 11,', "11 shops"),
    # (the missed careless run: the walk stopped when the guard was back on his round; in ROBOT WORKS' model run the
    # thief reaches the door 0.2 s AFTER that (rejoined 8.2, out 8.4): the walk now goes on until he is out too)
    ("s3_service_check.luau", 'if dbg.mode == "patrol" and stopAt then', 'if dbg.mode == "patrol" and stopAt and out then', "walk to the door"),
    ("s3_client_check.luau", 'T.ok(#C.meshes == 9 and live == 1', 'T.ok(#C.meshes == 11 and live == 1', "11 shops"),
    ("s3_client_check.luau", 'T.ok(okAll and shopsSeen == 9 and', 'T.ok(okAll and shopsSeen == 11 and', "11 shops"),
    # the builder test: run THIS stage's builder (it read the standing one), its store count, and the balloon's Base part
    ("s1_builder_test.luau", 'local BUILDER = "%5Bupdate%202%20tree/map-expansion/fixes/stage_stores2/build/build_stores.lua"',
     'local BUILDER = "%5Bupdate%202%20tree/map-expansion/fixes/stage_halo_robbery/build/build_stores.lua"', "this stage's builder"),
    ("s1_builder_test.luau", 'lights == #floor.lamps and', 'lights == (if SITE[id].row.clientLamps then 0 else #floor.lamps) and', "a clientLamps row lays no light (S4b)"),
    ("s1_builder_test.luau", '#stores.__children == 9, id .. " apply again', '#stores.__children == #FL.stores, id .. " apply again', "11 stores"),
    ("s1_builder_test.luau", 'propModel(intake, "RegisterMesh", { 1.7, 1.4, 1.7 }, 1)',
     'propModel(intake, "RegisterMesh", { 1.7, 1.4, 1.7 }, 1)\npart(methods.FindFirstChild(intake, "HotAirBalloon"), "Base", CF.new(-300, 2, 400), V3.new(9, 4, 9)) -- (S4b: the balloon\'s basket union, as stored)',
     "the balloon's Base"),
]


def files(d):
    for base, _, names in os.walk(d):
        for n in names:
            p = os.path.join(base, n)
            yield os.path.relpath(p, d)


def build(base=False):
    # base = True: THE BASELINE (check/run_base/): today's src ALONE, the standing builder (fixes/stage_stores2/build), S1 / S2 /
    # S3's own data and NO count patch: what the same checks say of the place as it is now, so a failure of the stage's run
    # that the baseline has too is not this job's (STORES 5, CHANGES 1: the S2 / S3 checks hold "later = instant")
    RUN = RUNBASE if base else RUNSTAGE
    if os.path.isdir(RUN):
        shutil.rmtree(RUN)
    st = os.path.join(RUN, "stage")
    os.makedirs(st)
    for rel in files(os.path.join(S1STAGE, "src")):
        dst = os.path.join(st, "src", rel)
        os.makedirs(os.path.dirname(dst), exist_ok=True)
        shutil.copyfile(os.path.join(ROOT, "src", rel), dst)
    for rel in ([] if base else list(files(os.path.join(STAGE, "src")))):
        dst = os.path.join(st, "src", rel)
        os.makedirs(os.path.dirname(dst), exist_ok=True)
        shutil.copyfile(os.path.join(STAGE, "src", rel), dst)
    shutil.copytree(os.path.join(S1STAGE if base else STAGE, "build"), os.path.join(st, "build"))
    shutil.copytree(os.path.join(S1STAGE, "pre"), os.path.join(st, "pre"))
    if base:
        os.makedirs(os.path.join(RUN, "data"))
        for f, src in (("s1_results.json", "s1_data"), ("s1_fingerprint.json", "s1_data"), ("s2_results.json", "s2_data"), ("s3_results.json", "s3_data")):
            shutil.copyfile(os.path.join(TOOLS, src, f), os.path.join(RUN, "data", f))
    else:
        shutil.copytree(os.path.join(STAGE, "gen", "data"), os.path.join(RUN, "data"))
    host = open(os.path.join(TOOLS, "s1_host.luau"), encoding="utf-8").read()
    runrel = os.path.relpath(RUN, MX).replace(os.sep, "/")
    host, n1 = re.subn(r'H\.STAGE = H\.WORK \.\. "fixes/stage_stores2/"', 'H.STAGE = H.WORK .. "%s/stage/" -- (S4b: s4b_store_checks.py)' % runrel, host)
    host, n2 = re.subn(r'H\.DATA = H\.WORK \.\. "tools/s1_data/"', 'H.DATA = H.WORK .. "%s/data/" -- (S4b: s4b_store_checks.py)' % runrel, host)
    assert n1 == 1 and n2 == 1, "s1_host.luau: the H.STAGE / H.DATA lines were not found once"
    open(os.path.join(RUN, "s1_host.luau"), "w", encoding="utf-8", newline="\n").write(host)
    shutil.copyfile(os.path.join(TOOLS, "s1_fake.luau"), os.path.join(RUN, "s1_fake.luau"))
    changed = []
    for name in (BASECHECKS if base else CHECKS):
        text = open(os.path.join(HERE if name in OWN else TOOLS, name), encoding="utf-8").read()
        for (who, old, new, why) in PATCHES:
            if base and who != "*":
                continue
            if who != "*" and who != name:
                continue
            k = text.count(old)
            if who != "*":
                assert k >= 1, "%s: %r not found" % (name, old)
            if k:
                text = text.replace(old, new)
                changed.append("%s: %d x %s -> %s (%s)" % (name, k, old, new, why))
        open(os.path.join(RUN, name), "w", encoding="utf-8", newline="\n").write(text)
    return changed, RUN


def lune(script, cwd, *args):
    p = subprocess.run([LUNE, "run", script] + list(args), cwd=cwd, capture_output=True, text=True, encoding="utf-8", errors="replace")
    return p.returncode, (p.stdout or "") + (p.stderr or "")


def main():
    only = [a for a in sys.argv[1:] if a.endswith(".luau")]
    changed, RUN = build()
    for c in changed:
        print("patched " + c)
    if only:
        for c in only:
            code, out = lune(c, RUN)
            print(out)
            print("%s exit %d" % (c, code))
        return
    bad = 0
    results = []
    for c in CHECKS:
        code, out = lune(c, RUN)
        results.append((c, code, out))
    for name, code, out in results:
        lines = [l for l in out.splitlines() if l.strip()]
        fails = [l for l in lines if "FAIL" in l]
        last = lines[-1] if lines else "(no output)"
        for l in reversed(lines):
            if re.search(r"passed|different|compiled", l):
                last = l
                break
        print("%-24s exit %d  %s" % (name, code, last.strip()))
        for f in fails[:14]:
            print("      " + f.strip()[:300])
        if code != 0:
            bad += 1
    print("checks with a failure: %d of %d" % (bad, len(results)))
    # THE BASELINE: the same checks on today's place alone; every FAIL line of the stage's run is listed as "also in the
    # baseline" (not this job's) or "NEW" (this job's)
    _, RB = build(base=True)
    base_fails = set()
    for c in BASECHECKS:
        code, out = lune(c, RB)
        lines = [l.strip() for l in out.splitlines() if "FAIL" in l]
        base_fails.update(norm(l) for l in lines)
        print("baseline %-24s exit %d, %d FAIL lines" % (c, code, len(lines)))
    new = []
    for name, code, out in results:
        for l in out.splitlines():
            if "FAIL" in l and norm(l.strip()) not in base_fails:
                new.append("%s: %s" % (name, l.strip()[:300]))
    print("FAIL lines of the stage's run NOT in the baseline (this job's): %d" % len(new))
    for l in new:
        print("  NEW " + l)
    sys.exit(1 if new else 0)


def norm(line):
    # a FAIL line without its counts (11 shops against 9, 84 items against 68 ...) and without the shop / place ids'
    # own numbers: the same failure in both runs reads the same; and without the shop's own key or id (Halo City's two
    # shops fail a check of STORES 5's exactly as the nine do)
    line = re.sub(r"\b(minimart|pawn|chips|surf|fish|electronics|ski|jeweler|aviator|robots|balloons)\b", "SHOP", line)
    line = re.sub(r"\b(downtown1|jackpot1|jackpot2|coral1|neon1|neon2|summit1|summit2|cloud1|halo1|halo2)\b", "SHOPID", line)
    return re.sub(r"\d+(\.\d+)?", "#", re.sub(r"\b(nine|eleven)\b", "N", line))


if __name__ == "__main__":
    main()
