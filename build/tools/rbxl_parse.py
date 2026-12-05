"""Read-only parser for Roblox binary place/model files (.rbxl/.rbxm).

Usage as a module:
    from rbxl_parse import load
    place = load(path)          # -> Place with .instances {ref: Inst}, .roots
    inst.cls, inst.props (dict name -> python value), inst.parent, inst.children

Decodes the property types the tools need (strings, bools, numbers, Vector3, CFrame,
Color3/Color3uint8, enums, referents, shared strings, Content). Anything else is kept
as None. Never writes to the input file.
"""
import struct
import sys

import lz4.block
import zstandard

ZSTD_MAGIC = b"\x28\xb5\x2f\xfd"


class Inst:
    __slots__ = ("ref", "cls", "props", "parent", "children")

    def __init__(self, ref, cls):
        self.ref, self.cls, self.props, self.parent, self.children = ref, cls, {}, None, []

    @property
    def name(self):
        return self.props.get("Name", "")

    def child(self, name):
        for c in self.children:
            if c.name == name:
                return c
        return None

    def descendants(self):
        out = []
        stack = list(self.children)
        while stack:
            c = stack.pop()
            out.append(c)
            stack.extend(c.children)
        return out


class Place:
    def __init__(self):
        self.instances = {}
        self.roots = []
        self.classes = {}

    def service(self, cls):
        for r in self.roots:
            if r.cls == cls:
                return r
        return None


class Reader:
    def __init__(self, data):
        self.d, self.i = data, 0

    def take(self, n):
        b = self.d[self.i:self.i + n]
        self.i += n
        return b

    def u8(self):
        return self.take(1)[0]

    def u32(self):
        return struct.unpack("<I", self.take(4))[0]

    def i32(self):
        return struct.unpack("<i", self.take(4))[0]

    def string(self):
        n = self.u32()
        return self.take(n)

    def left(self):
        return len(self.d) - self.i


def _deinterleave(raw, count, width):
    out = []
    for k in range(count):
        v = 0
        for b in range(width):
            v = (v << 8) | raw[b * count + k]
        out.append(v)
    return out


def _zig32(v):
    return (v >> 1) ^ -(v & 1)


def ints(r, count):
    return [_zig32(v) for v in _deinterleave(r.take(count * 4), count, 4)]


def uints(r, count):
    return _deinterleave(r.take(count * 4), count, 4)


def floats(r, count):
    out = []
    for v in _deinterleave(r.take(count * 4), count, 4):
        bits = ((v >> 1) | ((v & 1) << 31)) & 0xFFFFFFFF
        out.append(struct.unpack("<f", struct.pack("<I", bits))[0])
    return out


def refs(r, count):
    vals = ints(r, count)
    acc, out = 0, []
    for v in vals:
        acc += v
        out.append(acc)
    return out


# Rotation ids used by the CFrame encoding (ids 0x02..0x23).
def _special_rotations():
    axes = [(1, 0, 0), (0, 1, 0), (0, 0, 1), (-1, 0, 0), (0, -1, 0), (0, 0, -1)]
    table = {}
    ids = [0x02, 0x03, 0x05, 0x06, 0x07, 0x09, 0x0A, 0x0C, 0x0D, 0x0E, 0x10, 0x11, 0x14, 0x15, 0x17, 0x18,
           0x19, 0x1B, 0x1C, 0x1E, 0x1F, 0x20, 0x22, 0x23]
    for rid in ids:
        x = axes[(rid - 1) // 6]
        y = axes[(rid - 1) % 6]
        z = (x[1] * y[2] - x[2] * y[1], x[2] * y[0] - x[0] * y[2], x[0] * y[1] - x[1] * y[0])
        # matrix rows: R00 R01 R02 / R10 ... with columns right, up, back
        table[rid] = (x[0], y[0], z[0], x[1], y[1], z[1], x[2], y[2], z[2])
    return table


ROT = _special_rotations()


def decode(r, t, count, sstr):
    if t == 0x01:
        return [r.string() for _ in range(count)]
    if t == 0x02:
        return [b != 0 for b in r.take(count)]
    if t == 0x03:
        return ints(r, count)
    if t == 0x04:
        return floats(r, count)
    if t == 0x05:
        return [struct.unpack("<d", r.take(8))[0] for _ in range(count)]
    if t == 0x0C:
        rr, gg, bb = floats(r, count), floats(r, count), floats(r, count)
        return list(zip(rr, gg, bb))
    if t == 0x0E:
        xs, ys, zs = floats(r, count), floats(r, count), floats(r, count)
        return list(zip(xs, ys, zs))
    if t == 0x10:
        rots = []
        for _ in range(count):
            rid = r.u8()
            if rid == 0:
                rots.append(struct.unpack("<9f", r.take(36)))
            else:
                rots.append(ROT.get(rid, (1, 0, 0, 0, 1, 0, 0, 0, 1)))
        xs, ys, zs = floats(r, count), floats(r, count), floats(r, count)
        return [(xs[k], ys[k], zs[k]) + tuple(rots[k]) for k in range(count)]
    if t == 0x12:
        return uints(r, count)
    if t == 0x13:
        return refs(r, count)
    if t == 0x1A:
        rr, gg, bb = r.take(count), r.take(count), r.take(count)
        return [(rr[k], gg[k], bb[k]) for k in range(count)]
    if t == 0x1B:
        raw = _deinterleave(r.take(count * 8), count, 8)
        return [(v >> 1) ^ -(v & 1) for v in raw]
    if t == 0x1C:
        return [sstr[k] if k < len(sstr) else None for k in uints(r, count)]
    if t == 0x22:
        # Content: source types (0 none, 1 uri, 2 object), then the uris, then objects.
        types = ints(r, count)
        nuri = r.u32()
        uris = [r.string() for _ in range(nuri)]
        out, ui = [], 0
        for ty in types:
            if ty == 1 and ui < len(uris):
                out.append(uris[ui])
                ui += 1
            else:
                out.append(b"")
        return out
    return None


def load(path):
    data = open(path, "rb").read()
    assert data[:8] == b"<roblox!", "not a binary roblox file"
    r = Reader(data)
    r.i = 14
    r.u16 = struct.unpack("<H", r.take(2))[0]
    r.take(4 + 4 + 8)  # class count, instance count, reserved
    place = Place()
    classes = {}
    sstr = []
    parents = []
    while r.left() >= 16:
        name = r.take(4)
        clen, ulen = r.u32(), r.u32()
        r.take(4)
        if clen == 0:
            body = r.take(ulen)
        else:
            comp = r.take(clen)
            if comp[:4] == ZSTD_MAGIC:
                body = zstandard.ZstdDecompressor().decompress(comp, max_output_size=ulen)
            else:
                body = lz4.block.decompress(comp, uncompressed_size=ulen)
        c = Reader(body)
        if name == b"INST":
            cid = c.i32()
            cls = c.string().decode("utf-8", "replace")
            c.u8()
            n = c.u32()
            ids = refs(c, n)
            classes[cid] = (cls, ids)
            for ref in ids:
                place.instances[ref] = Inst(ref, cls)
        elif name == b"SSTR":
            c.u32()
            n = c.u32()
            for _ in range(n):
                c.take(16)
                sstr.append(c.string())
        elif name == b"PROP":
            cid = c.i32()
            pname = c.string().decode("utf-8", "replace")
            t = c.u8()
            cls, ids = classes[cid]
            try:
                vals = decode(c, t, len(ids), sstr)
            except Exception as e:  # keep going on exotic types
                print("warn: prop", cls, pname, hex(t), e, file=sys.stderr)
                vals = None
            if vals is not None:
                for ref, v in zip(ids, vals):
                    if isinstance(v, bytes):
                        try:
                            v = v.decode("utf-8")
                        except UnicodeDecodeError:
                            pass
                    place.instances[ref].props[pname] = v
        elif name == b"PRNT":
            c.u8()
            n = c.u32()
            kids, pars = refs(c, n), refs(c, n)
            parents.extend(zip(kids, pars))
        elif name == b"END\x00":
            break
    for kid, par in parents:
        k = place.instances.get(kid)
        p = place.instances.get(par)
        if k is None:
            continue
        if p is None:
            place.roots.append(k)
        else:
            k.parent = p
            p.children.append(k)
    place.classes = classes
    return place


if __name__ == "__main__":
    p = load(sys.argv[1])
    print(len(p.instances), "instances;", ", ".join(sorted({r.cls for r in p.roots})))
