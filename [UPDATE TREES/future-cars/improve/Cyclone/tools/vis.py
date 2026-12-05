"""Ray tracing as Roblox draws: one-sided faces (a ray passes through a back face), the glass hidden in first person.
Needs mathutils (run inside Blender)."""
import math

import numpy as np
from mathutils import Vector


def trace(layers, origin, direction, max_dist=200.0, pass_roles=(), record=("GlassOuter",)):
    """layers: {role: (bvh, V, F)}. The first FRONT-facing hit along the ray, skipping back faces and the roles in
    pass_roles (still recording crossings of the roles in `record`). Returns (hit or None, crossings): hit = (role, point,
    face index, distance); crossings = [(role, distance)]."""
    o = Vector(origin)
    d = Vector(direction).normalized()
    travelled = 0.0
    crossings = []
    for _ in range(64):
        best = None
        for role, (t, V, F) in layers.items():
            h = t.ray_cast(o, d, max_dist - travelled)
            if h[0] is not None and (best is None or h[3] < best[3]):
                best = (role, h[0], h[1], h[3], h[2])
        if best is None:
            return None, crossings
        role, p, n, dist, idx = best
        travelled += dist
        if role in record:
            crossings.append((role, travelled))
        if role in pass_roles or n.dot(d) >= 0.0:
            o = p + d * 1e-4
            travelled += 1e-4
            continue
        return (role, np.array(p), idx, travelled), crossings
    return None, crossings


def sphere_dirs(yaw_range, pitch_range, step_deg):
    """Directions over a yaw / pitch box (degrees; yaw 0 = -Z, + = right; pitch + = up)."""
    out = []
    for p in np.arange(pitch_range[0], pitch_range[1] + 1e-9, step_deg):
        for y in np.arange(yaw_range[0], yaw_range[1] + 1e-9, step_deg / max(math.cos(math.radians(p)), 0.2)):
            yr, pr = math.radians(y), math.radians(p)
            out.append((math.sin(yr) * math.cos(pr), math.sin(pr), -math.cos(yr) * math.cos(pr)))
    return np.array(out)
