# seats2 (SEATS2 2026-11-24; copied from seats1): the same hunks on cars2's own copies. For VehicleService / CharacterService (cars2's copy differs from src: tools\make_pre_cars2.py),
# every hunk of src -> seats1\stage\src is found in pre_cars2\ by its old lines plus 3 lines of context each side (must be found exactly
# once) and replaced; the result goes to stage_cars2\Server\Services\. Prints each hunk's place and fails loudly on any doubt.
import difflib, os, sys
HERE = os.path.dirname(os.path.abspath(__file__))
SEATS = os.path.abspath(os.path.join(HERE, ".."))
ROOT = os.path.abspath(os.path.join(SEATS, "..", "..", "..", ".."))
CTX = 3
for name in ("VehicleService", "CharacterService"):
    rel = os.path.join("Server", "Services", name + ".lua")
    src = open(os.path.join(ROOT, "src", rel), encoding="utf-8", newline="").read().replace("\r", "").split("\n")
    new = open(os.path.join(SEATS, "stage", "src", rel), encoding="utf-8", newline="").read().replace("\r", "").split("\n")
    pre = open(os.path.join(SEATS, "pre_cars2", rel), encoding="utf-8", newline="").read().replace("\r", "").split("\n")
    out = list(pre)
    # src line -> cars2 line, through the blocks the two copies share (cars2's own changes are far from these hunks)
    m = {}
    for a, b, size in difflib.SequenceMatcher(None, src, pre, autojunk=False).get_matching_blocks():
        for t in range(size):
            m[a + t] = b + t
    ops = [op for op in difflib.SequenceMatcher(None, src, new, autojunk=False).get_opcodes() if op[0] != "equal"]
    for tag, i1, i2, j1, j2 in reversed(ops):
        # the hunk's old lines and CTX lines each side must all map, in one unbroken run
        lo, hi = max(0, i1 - CTX), min(len(src), i2 + CTX)
        if any(t not in m for t in range(lo, hi)) or any(m[t + 1] != m[t] + 1 for t in range(lo, hi - 1)):
            sys.exit(f"{name}: hunk at src line {i1 + 1} is not in a region the two copies share")
        k = m[lo] + (i1 - lo)
        out[k:k + (i2 - i1)] = new[j1:j2]
        print(f"{name}: hunk src {i1 + 1}-{i2} ({tag}) -> cars2 line {k + 1}")
    d = os.path.join(SEATS, "stage_cars2", "Server", "Services")
    os.makedirs(d, exist_ok=True)
    text = "\n".join(out)
    open(os.path.join(d, name + ".lua"), "w", encoding="utf-8", newline="").write(text)
    # proof: cars2's own differences from src are kept exactly
    a = difflib.SequenceMatcher(None, new, out, autojunk=False).get_opcodes()
    b = difflib.SequenceMatcher(None, src, pre, autojunk=False).get_opcodes()
    da = [(t, new[i1:i2], out[j1:j2]) for t, i1, i2, j1, j2 in a if t != "equal"]
    db = [(t, src[i1:i2], pre[j1:j2]) for t, i1, i2, j1, j2 in b if t != "equal"]
    print(name, "cars2 variant", len(text.encode("utf-8")), "bytes;", "stage->cars2 differences = src->pre_cars2 differences:", da == db)
