# B3: (1) the staged src files with LF line ends (the stages' rule: push_files strips CR on both sides; pre\ keeps
# today's bytes); (2) every staged file against its pre copy: sizes and hunks; (3) the controller: every changed line
# printed (old "-", new "+"), and the file with those hunks put back = today's file, CR stripped (the proof that nothing
# outside the hunks changed is that every other line is in one of difflib's "equal" runs, in order).
import difflib, os

HERE = os.path.dirname(os.path.abspath(__file__))
STAGE = os.path.dirname(HERE)
SRC = os.path.join(STAGE, "src")
PRE = os.path.join(STAGE, "pre", "src")
ROOT_SRC = os.path.normpath(os.path.join(STAGE, "..", "..", "..", "..", "src"))

files = []
for dp, _, fns in os.walk(SRC):
    for fn in fns:
        if fn.endswith(".lua"):
            files.append(os.path.relpath(os.path.join(dp, fn), SRC))
files.sort()

for rel in files:
    p = os.path.join(SRC, rel)
    b = open(p, "rb").read()
    nb = b.replace(b"\r\n", b"\n").replace(b"\r", b"\n")
    if nb != b:
        open(p, "wb").write(nb)

bad = 0
for rel in files:
    pre = os.path.join(PRE, rel)
    new = open(os.path.join(SRC, rel), "rb").read().decode("utf-8")
    if "\r" in new:
        bad += 1
    if not os.path.exists(pre):
        print("%s: NEW, %d bytes (LF), %d lines" % (rel, len(new.encode()), new.count("\n")))
        continue
    pb = open(pre, "rb").read()
    today = open(os.path.join(ROOT_SRC, rel), "rb").read()
    same_pre = pb == today
    if not same_pre:
        bad += 1
    old = pb.decode("utf-8").replace("\r\n", "\n")
    a, b = old.split("\n"), new.split("\n")
    sm = difflib.SequenceMatcher(None, a, b, autojunk=False)
    ops = sm.get_opcodes()
    hunks = [op for op in ops if op[0] != "equal"]
    eq = sum(i2 - i1 for tag, i1, i2, j1, j2 in ops if tag == "equal")
    print("%s: today %d bytes (CRLF %d) -> staged %d bytes (LF); %d hunks; %d of %d old lines kept in order; pre = today's src byte for byte: %s"
          % (rel, len(pb), len(today), len(new.encode()), len(hunks), eq, len(a), same_pre))
    for tag, i1, i2, j1, j2 in hunks:
        print("   %-7s old %d-%d  new %d-%d" % (tag, i1 + 1, i2, j1 + 1, j2))
        if rel.endswith("ActivityController.lua"):
            for ln in a[i1:i2]:
                print("      - " + ln)
            for ln in b[j1:j2]:
                print("      + " + ln)
    # the staged lines of every equal run are today's lines: rebuild today's file from them + the old side of each hunk
    rebuilt = []
    for tag, i1, i2, j1, j2 in ops:
        if tag == "equal":
            assert b[j1:j2] == a[i1:i2]
            rebuilt += b[j1:j2]
        else:
            rebuilt += a[i1:i2]
    print("   staged file with its hunks put back == today's file (CR stripped): %s" % ("\n".join(rebuilt) == old))
print("problems:", bad)
