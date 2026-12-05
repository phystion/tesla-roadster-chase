"""tools/h1_splice.py (contract H1): replaces one section of a file by the text of another, between two marker lines.
The section starts at the line BEFORE the first line containing <start> (its dashes rule) and ends at the first line
after it that equals <endline> following a line containing <endafter>.

    python -I tools/h1_splice.py <file> <part file> <start> <endafter>
"""
import sys

path, part, start, endafter = sys.argv[1:5]
lines = open(path, encoding="utf-8").read().split("\n")
i0 = next(i for i, l in enumerate(lines) if start in l) - 1
assert lines[i0].startswith("----"), "the line before the start marker is not a rule: " + lines[i0]
j = next(i for i in range(i0, len(lines)) if endafter in lines[i])
i1 = next(i for i in range(j, len(lines)) if lines[i] == "end")
new = open(part, encoding="utf-8").read().rstrip("\n").split("\n")
out = lines[:i0] + new + lines[i1 + 1:]
open(path, "w", encoding="utf-8", newline="\n").write("\n".join(out))
print("spliced lines %d .. %d (%d) -> %d lines" % (i0 + 1, i1 + 1, i1 - i0 + 1, len(new)))
