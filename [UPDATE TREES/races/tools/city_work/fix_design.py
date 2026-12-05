p = "city_design.py"
s = open(p, encoding="utf-8").read()
c = s.count("closed = route.laps > 1") + s.count("closed = r.laps > 1")
s = s.replace("closed = route.laps > 1", "closed = route.closed").replace("closed = r.laps > 1", "closed = r.closed")
BS = chr(92)
a = '        lines.append("' + BS + 'tallowFly = true, -- every race allows FLY (2026-11-06)")'
b = ('        lines.append("' + BS + 'tclosed = %s, -- a circuit: the grid stands behind the start / finish line (the last checkpoint)" % ("true" if r.closed else "false"))\n'
     + a)
assert s.count(a) == 1, s.count(a)
s = s.replace(a, b)
a = '        lines.append("' + BS + 'tlaps = %d," % r.laps)'
b = '        lines.append("' + BS + 'tlaps = %d, -- every race is 1 lap (user, 2026-11-06: ' + BS + '"Make races 1 lap' + BS + '")" % r.laps)'
assert s.count(a) == 1, s.count(a)
s = s.replace(a, b)
open(p, "w", encoding="utf-8", newline="\n").write(s)
print("design closed replaced", c)
