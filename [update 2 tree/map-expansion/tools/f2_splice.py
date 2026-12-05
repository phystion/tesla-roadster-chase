# tools/f2_splice.py (contract F2): puts a section file into tools/f2_proof.py between two marker lines (the section's
# own "# N. NAME" header and the next section's), replacing what stood there. One use per edit; F2's own files only.
#   python -I tools/f2_splice.py <section file> "<first header text>" "<next header text>"
import sys, os

HERE = os.path.dirname(os.path.abspath(__file__))
target = os.path.join(HERE, "f2_proof.py")
section = open(sys.argv[1], encoding="utf-8").read().splitlines()
first, nxt = sys.argv[2], sys.argv[3]
lines = open(target, encoding="utf-8").read().splitlines()
i0 = next(i for i, l in enumerate(lines) if l.startswith("# ") and first in l)
i1 = next(i for i, l in enumerate(lines) if i > i0 and l.startswith("# ") and nxt in l)
# (each header sits under a "# ====" rule: cut from the rule above the first header to the rule above the next one)
a = i0 - 1 if lines[i0 - 1].startswith("# ====") else i0
b = i1 - 1 if lines[i1 - 1].startswith("# ====") else i1
body = [l for l in section if not l.startswith("# (contract F2) the FLOORS part") and not l.startswith("# splice is exact")]
new = lines[:a] + body + [""] + lines[b:]
open(target, "w", encoding="utf-8", newline="\n").write("\n".join(new) + "\n")
print("spliced %d lines in place of %d (lines %d .. %d)" % (len(body), b - a, a + 1, b))
