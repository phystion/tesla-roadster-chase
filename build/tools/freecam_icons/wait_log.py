"""Wait until a gen.py log shows its end line (ALL DONE / STOPPED / TIMEOUT), then print its key lines.

    python -I build/tools/freecam_icons/wait_log.py <log> [max seconds, default 540]
"""
import re
import sys
import time

path = sys.argv[1]
limit = float(sys.argv[2]) if len(sys.argv) > 2 else 540
t0 = time.time()
text = ""
while time.time() - t0 < limit:
    try:
        with open(path, encoding="utf-8", errors="replace") as f:
            text = f.read()
    except OSError:
        text = ""
    if re.search(r"ALL DONE|STOPPED|TIMEOUT", text):
        break
    time.sleep(5)
for line in text.splitlines():
    if re.search(r"^===|^saved|^check:|FAILED|STOPPED|TIMEOUT|ALL DONE|limit|usage|reset", line, re.I):
        print(line[:400])
print("waited %.0f s" % (time.time() - t0))
