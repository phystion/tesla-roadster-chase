"""Insert one PUBLISH STATE bullet at the top of the list in CLAUDE.md (bytes, CRLF kept).
    python -I tools/claude_md_add.py <file with the bullet's text (one line, UTF-8)>
Refuses when the bullet's first 60 characters are already in the file.
"""
import sys

ROOT = r"C:\Users\physt\Desktop\Roblox Games\Fast Games\Roadster Escape"
path = ROOT + r"\CLAUDE.md"
bullet = open(sys.argv[1], "rb").read().replace(b"\r", b"").strip(b"\n")
bullet = bullet.replace(b"\n", b"\r\n")  # sub-bullets: the file is CRLF
data = open(path, "rb").read()
assert bullet[:60] not in data, "already there"
mark = b"**PUBLISH STATE (2026-10-27, 07:57Z"
i = data.index(mark)
j = data.index(b"\r\n", i) + 2
out = data[:j] + bullet + b"\r\n" + data[j:]
open(path, "wb").write(out)
print("inserted", len(bullet), "bytes at", j, "; file", len(data), "->", len(out))
