# Contract G2: the geometry kernel of the design tool (offline). Every part is a record the builder (77_activities.lua)
# turns into an Instance as it stands: class, name, position, its three axes (Roblox's RightVector, UpVector and the back
# vector = -LookVector: CFrame.fromMatrix(pos, right, up, back)), size, colour, material and flags. Triangles are two
# WedgeParts (the usual construction: the longest edge split at the foot of the altitude), their TOP face on the
# triangle's plane. A WedgePart's slope rises toward its back (+Z): its thin edge at the front (-Z), as 62_roadstunts' kickers.
import math

EPS = 1e-9


def v(x, y, z):
    return (float(x), float(y), float(z))


def add(a, b):
    return (a[0] + b[0], a[1] + b[1], a[2] + b[2])


def sub(a, b):
    return (a[0] - b[0], a[1] - b[1], a[2] - b[2])


def mul(a, k):
    return (a[0] * k, a[1] * k, a[2] * k)


def dot(a, b):
    return a[0] * b[0] + a[1] * b[1] + a[2] * b[2]


def cross(a, b):
    return (a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0])


def norm(a):
    return math.sqrt(dot(a, a))


def unit(a):
    n = norm(a)
    return (a[0] / n, a[1] / n, a[2] / n) if n > EPS else (0.0, 0.0, 0.0)


def lerp(a, b, t):
    return (a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t)


Y = (0.0, 1.0, 0.0)


def rot_about(vec, axis, ang):
    # Rodrigues: vec turned by ang (radians) about the unit axis
    c, s = math.cos(ang), math.sin(ang)
    k = unit(axis)
    return add(add(mul(vec, c), mul(cross(k, vec), s)), mul(k, dot(k, vec) * (1 - c)))


def frame_look(look, up=Y):
    # (right, up, back) for a part looking along `look` (its -Z) with `up` as near its up as can be
    f = unit(look)
    r = unit(cross(f, up))
    if norm(r) < 1e-6:
        r = unit(cross(f, (1.0, 0.0, 0.0)))
    u = unit(cross(r, f))
    return (r, u, mul(f, -1.0))


# A part record: everything the builder needs; flags are short keys (see 77_activities.lua "makePart")
def part(cls, name, pos, axes, size, color, mat="SmoothPlastic", **flags):
    r, u, b = axes
    rec = {
        "k": cls, "n": name,
        "p": [round(pos[0], 3), round(pos[1], 3), round(pos[2], 3)],
        "x": [round(r[0], 5), round(r[1], 5), round(r[2], 5)],
        "y": [round(u[0], 5), round(u[1], 5), round(u[2], 5)],
        "s": [round(max(size[0], 0.05), 3), round(max(size[1], 0.05), 3), round(max(size[2], 0.05), 3)],
        "c": [int(color[0]), int(color[1]), int(color[2])], "m": mat,
    }
    for k, val in flags.items():
        rec[k] = val
    return rec


def box(name, centre, axes, size, color, mat="SmoothPlastic", **flags):
    return part("B", name, centre, axes, size, color, mat, **flags)


def wedge(name, centre, axes, size, color, mat="SmoothPlastic", **flags):
    return part("W", name, centre, axes, size, color, mat, **flags)


def cyl(name, centre, axis, length, diameter, color, mat="SmoothPlastic", **flags):
    # a Cylinder part: its own X axis along `axis`
    ax = unit(axis)
    ref = Y if abs(dot(ax, Y)) < 0.9 else (0.0, 0.0, 1.0)
    u = unit(cross(ref, ax))
    u = unit(cross(ax, u))  # perpendicular to ax
    b = cross(ax, u)
    return part("C", name, centre, (ax, u, b), (length, diameter, diameter), color, mat, **flags)


def ball(name, centre, diameter, color, mat="SmoothPlastic", **flags):
    return part("S", name, centre, ((1.0, 0.0, 0.0), Y, (0.0, 0.0, 1.0)), (diameter, diameter, diameter), color, mat, **flags)


def box_between(name, a, b, width, thick, up, color, mat="SmoothPlastic", over=0.0, **flags):
    # a box from a to b (its length along a->b, + `over` at each end), `width` across (right = dir x up), `thick` along up;
    # a..b is the middle line of its TOP face when top=True (default), else of its centre
    d = sub(b, a)
    L = norm(d)
    f = unit(d)
    r = unit(cross(f, up))
    u = unit(cross(r, f))
    top = flags.pop("top", True)
    c = mul(add(a, b), 0.5)
    if top:
        c = sub(c, mul(u, thick / 2))
    return box(name, c, (r, u, mul(f, -1.0)), (width, thick, L + 2 * over), color, mat, **flags)


def tri(name, a, b, c, thick, color, mat="SmoothPlastic", toward=Y, **flags):
    # the triangle a, b, c as two wedges whose top face lies on its plane, the body `thick` below it (the side away from
    # `toward`). Degenerate triangles give nothing.
    pts = [a, b, c]
    # the longest edge as b-c
    e = [(norm(sub(pts[1], pts[2])), 0), (norm(sub(pts[0], pts[2])), 1), (norm(sub(pts[0], pts[1])), 2)]
    e.sort(reverse=True)
    i0 = e[0][1]  # the vertex opposite the longest edge
    A = pts[i0]
    B, C = [pts[k] for k in range(3) if k != i0]
    ab, ac, bc = sub(B, A), sub(C, A), sub(C, B)
    n = cross(ac, ab)
    if norm(n) < 1e-6 or norm(bc) < 1e-4:
        return []
    right = unit(n)
    up = unit(cross(bc, right))
    back = unit(bc)
    height = abs(dot(ab, up))
    l1, l2 = abs(dot(ab, back)), abs(dot(ac, back))
    if height < 0.02:
        return []
    nn = right if dot(right, toward) >= 0 else mul(right, -1.0)
    shift = mul(nn, -thick / 2)
    out = []
    if l1 > 0.02:
        out.append(wedge(name, add(mul(add(A, B), 0.5), shift), (right, up, back), (thick, height, l1), color, mat, **flags))
    if l2 > 0.02:
        out.append(wedge(name, add(mul(add(A, C), 0.5), shift), (mul(right, -1.0), up, mul(back, -1.0)), (thick, height, l2), color, mat, **flags))
    return out


def quad(name, a, b, c, d, thick, color, mat="SmoothPlastic", toward=Y, **flags):
    # a planar rectangle a-b-c-d (in order) as one box, else two triangles (a, b, c) and (a, c, d)
    ab, ad = sub(b, a), sub(d, a)
    dc, bc = sub(c, d), sub(c, b)
    flat = norm(sub(ab, dc)) < 0.01 and norm(sub(ad, bc)) < 0.01 and abs(dot(unit(ab), unit(ad))) < 0.002
    if flat and norm(ab) > 0.05 and norm(ad) > 0.05:
        n = unit(cross(ab, ad))
        if dot(n, toward) < 0:
            n = mul(n, -1.0)
        r = unit(ab)
        bk = unit(cross(r, n))
        cen = sub(mul(add(add(a, b), add(c, d)), 0.25), mul(n, thick / 2))
        return [box(name, cen, (r, n, bk), (norm(ab), thick, norm(ad)), color, mat, **flags)]
    return tri(name, a, b, c, thick, color, mat, toward, **flags) + tri(name, a, c, d, thick, color, mat, toward, **flags)


def ring_parts(name, centre, normal, radius, tube, segs, color, mat="SmoothPlastic", **flags):
    # a hoop of `segs` boxes standing round `centre` in the plane with that normal
    n = unit(normal)
    ref = Y if abs(dot(n, Y)) < 0.9 else (1.0, 0.0, 0.0)
    e1 = unit(cross(n, ref))
    e2 = unit(cross(n, e1))
    out = []
    seg = 2 * math.pi * radius / segs * 1.04
    for i in range(segs):
        a = 2 * math.pi * (i + 0.5) / segs
        p = add(centre, add(mul(e1, radius * math.cos(a)), mul(e2, radius * math.sin(a))))
        t = add(mul(e1, -math.sin(a)), mul(e2, math.cos(a)))  # along the hoop
        radial = add(mul(e1, math.cos(a)), mul(e2, math.sin(a)))
        out.append(box(name, p, (radial, n, mul(t, -1.0)), (tube, tube, seg), color, mat, **flags))
    return out


def poly_area_contains(poly, x, z):
    inside = False
    n = len(poly)
    for i in range(n):
        x1, z1 = poly[i]
        x2, z2 = poly[(i + 1) % n]
        if (z1 > z) != (z2 > z):
            xi = x1 + (z - z1) * (x2 - x1) / (z2 - z1)
            if x < xi:
                inside = not inside
    return inside


def part_corners(rec):
    # the 8 corners of a part's box (world)
    p = rec["p"]
    r, u = rec["x"], rec["y"]
    b = cross(r, u)
    sx, sy, sz = rec["s"]
    out = []
    for i in (-1, 1):
        for j in (-1, 1):
            for k in (-1, 1):
                out.append(add(add(add(p, mul(r, i * sx / 2)), mul(u, j * sy / 2)), mul(b, k * sz / 2)))
    return out
