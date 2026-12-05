"""CLAUDE.md, the Bowline bullet of 2026-11-23: the open AI traffic line -> what was done (bytes, CRLF kept)."""
ROOT = r"C:\Users\physt\Desktop\Roblox Games\Fast Games\Roadster Escape"
path = ROOT + r"\CLAUDE.md"
data = open(path, "rb").read()
a = data.index(b"**AI TRAFFIC, OPEN:** the district's switch")
b = data.index(b"The subagent has this to solve as files.", a) + len(b"The subagent has this to solve as files.")
new = (
    "**AI TRAFFIC, SOLVED 2026-11-23 02:30Z-02:5xZ (road data only, under the lock; nothing built moved):** at first the "
    "district's switch `W.Z1b.Traffic` was off (the planner: 75 tours of the 88 before, attempt 8, 24 s of CPU) and on it "
    "dropped 2 routes. Cause found by the subagent: the planner builds no lane on a traffic edge under 4 studs, and Quay "
    "Street had two (1.63 and 2.69): its cars had to turn round there. Its fix (two nodes moved to the middle of their "
    "chords, one node out of a 3.47 + 3.47 pair on Chandler Avenue; no deck laid again) came as three layouts; tried in "
    "the place with `tools\\g1_traffic.lua`: the delivered one 2,573 cars / 83 tours / 0 dropped / attempt 6; **variant B "
    "(`tools\\z1b_data\\west_z1b_traffic_B.lua`: Broadway, Mill Street, Quay Street and all of Chandler Avenue carry "
    "traffic) 2,567 cars, 88 tours, 0 dropped, 0 forced turns, attempt 3, 8.0 s of CPU = as before any of today's city "
    "work: KEPT.** `layouts\\west.lua` is that file now; `Shared/RoadNetwork` 407,000 bytes (read back, packed). The "
    "district as built with no traffic: `tools\\z1b_data\\west_z1b_built.lua`."
).encode("utf-8")
out = data[:a] + new + data[b:]
old2 = b"`Shared/RoadNetwork` 407,349 bytes (5,210 nodes, 5,535 edges)"
assert out.count(old2) == 1
out = out.replace(old2, b"`Shared/RoadNetwork` 407,000 bytes after the traffic fix (5,209 nodes)")
open(path, "wb").write(out)
print("ok", len(data), "->", len(out))
