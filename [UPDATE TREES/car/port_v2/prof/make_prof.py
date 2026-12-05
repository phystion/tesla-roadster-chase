# A copy of main's RoadsterGeometryV2 with timing marks between the phases of Geometry.build (profiling only; never pushed).
import os

SRC = r"C:\Users\physt\Desktop\Roblox Games\Fast Games\Roadster Escape\src\Shared\RoadsterGeometryV2.lua"
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "RoadsterGeometryV2_prof.lua")
s = open(SRC, encoding="utf-8", newline="").read().replace("\r\n", "\n")


def at(anchor, mark, after=False):
    global s
    assert s.count(anchor) == 1, ("count", s.count(anchor), anchor[:60])
    ins = '\t__mark("%s")\n' % mark
    s = s.replace(anchor, anchor + ins if after else ins + anchor)


at("\tlocal res = RES[resName] or RES.hi\n", "start", after=True)
at("\tlocal secs = sectionList(res)\n", "sectionList", after=True)
at("\t-- 1. Lofted outer shell", "section data")
at("\t-- 2. End caps", "1 shell")
at("\t-- 3. Wheel-arch liner", "2 caps")
at("\t-- 4. Cabin tub walls", "3 arches")
at("\t-- 5. Flat underbody", "4 tubs")
at("\tcurRegion = nil\n\t-- Seams vertex to vertex", "5 plates")
at("\tlocal tjSplits = res.ramps and repairTJunctions(groups, false) or 0\n", "repairTJ", after=True)
at("\tsmoothNormals(groups)\n\n\t-- 6. Doors", "smoothNormals")
at("\tif res.ramps then\n\t\tGeometry.buildWingGroups(groups)\n", "6 doors")
at("\t\tGeometry.buildWingGroups(groups)\n", "wingGroups", after=True)
at("\t\ttjSplits += Geometry.bakeLines(groups)\n", "bakeLines", after=True)
at("\treturn { groups = groups, boxes = boxes, counts = counts, sections = #data, doors = doors }\n", "counts")
open(OUT, "w", encoding="utf-8", newline="").write(s)
print("ok", OUT)
