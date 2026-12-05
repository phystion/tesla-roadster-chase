"""reduced/<Car>/<Role>.fbx -> upload/<Car>/<Role>.obj in the form tools/kit_upload.lua reads (Blender 5.2, headless).

blender --background --factory-startup --python upload_obj.py -- <reduced_dir> <upload_dir>

The form is the one [UPDATE TREES/car/tools/car_upload.lua's parseObj has always read: one "v x y z r g b" and one "vn" per corner
vertex (same index), "f a/a/a b/b/b c/c/c", positions relative to the mesh's box centre, and two comment lines "# center x y z"
(where that centre sits in the car frame) and "# size x y z". Coordinates are Roblox's (the FBX's own: Y up, nose -Z).
A mesh without vertex colours writes white. A mesh with a UV layer (the textured Meshy pod) also writes one "vt u v" per
vertex (same index; OBJ's v, from the image's bottom). Corners that share position, normal, colour and UV are one vertex.
"""
import bpy, os, sys
import numpy as np
from mathutils import Matrix

reduced, upload = (os.path.abspath(a) for a in sys.argv[sys.argv.index("--") + 1:][:2])
# the FBX importer turns Y-up into Blender's Z-up on the object: undo it, so the numbers written are the file's own
TO_ROBLOX = Matrix(((1, 0, 0), (0, 0, 1), (0, -1, 0)))
# tones changed on the way out, {(car, role): {source sRGB 0-255: new sRGB}}. Solo's rims: the source's orange would sit under
# every paint (user, 2026-11-21, asked orange or neutral: "Neutral silver")
TONES = {("Solo", "Rim"): {(218, 132, 65): (200, 204, 210)}}

for car in sorted(os.listdir(reduced)):
    src = os.path.join(reduced, car)
    if not os.path.isdir(src):
        continue
    os.makedirs(os.path.join(upload, car), exist_ok=True)
    for name in sorted(f for f in os.listdir(src) if f.endswith(".fbx")):
        bpy.ops.wm.read_factory_settings(use_empty=True)
        bpy.ops.import_scene.fbx(filepath=os.path.join(src, name))
        obs = [o for o in bpy.context.scene.objects if o.type == "MESH"]
        assert len(obs) == 1, (car, name, obs)
        ob = obs[0]
        me = ob.data
        me.calc_loop_triangles()
        M = TO_ROBLOX @ ob.matrix_world.to_3x3()
        assert ob.matrix_world.translation.length < 1e-6, (car, name, "translated")
        col = me.color_attributes.active_color
        assert col is None or col.domain == "CORNER", (car, name, col and col.domain)
        uvl = me.uv_layers.active
        verts, index, tris = [], {}, []
        for t in me.loop_triangles:
            tri = []
            for li, vi in zip(t.loops, t.vertices):
                p = M @ me.vertices[vi].co
                n = (M @ me.corner_normals[li].vector).normalized()
                c = tuple(col.data[li].color_srgb[:3]) if col else (1.0, 1.0, 1.0)
                new = TONES.get((car, name[:-4]), {}).get(tuple(round(v * 255) for v in c))
                if new:
                    c = tuple(v / 255 for v in new)
                uv = tuple(round(v, 5) for v in uvl.data[li].uv) if uvl else None
                key = (tuple(round(v, 5) for v in p), tuple(round(v, 4) for v in n), tuple(round(v, 4) for v in c), uv)
                if key not in index:
                    index[key] = len(verts) + 1
                    verts.append(key)
                tri.append(index[key])
            tris.append(tri)
        pos = np.array([v[0] for v in verts])
        lo, hi = pos.min(0), pos.max(0)
        centre, size = (lo + hi) / 2, hi - lo
        out = os.path.join(upload, car, name[:-4] + ".obj")
        with open(out, "w", newline="\n") as f:
            f.write("# center %.6f %.6f %.6f\n# size %.6f %.6f %.6f\n" % (*centre, *size))
            for p, n, c, uv in verts:
                f.write("v %.5f %.5f %.5f %.4f %.4f %.4f\n" % (*(np.array(p) - centre), *c))
            for p, n, c, uv in verts:
                f.write("vn %.4f %.4f %.4f\n" % n)
            if uvl:
                for p, n, c, uv in verts:
                    f.write("vt %.5f %.5f\n" % uv)
            for a, b, c in tris:
                f.write("f %d/%d/%d %d/%d/%d %d/%d/%d\n" % (a, a, a, b, b, b, c, c, c))
        print("OBJ %s/%s tris %d verts %d colours %s uv %s centre %s size %s" % (car, name[:-4], len(tris), len(verts),
              len({v[2] for v in verts}) if col else 0, bool(uvl), np.round(centre, 3).tolist(), np.round(size, 3).tolist()))
