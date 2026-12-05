"""Read a Roblox binary model (.rbxm) and dump its instances (class, name, parent) with the properties a rig needs
(Size, CFrame, C0, C1, Part0, Part1, Attachment0/1, Value, MeshId, Scale, HipHeight) as JSON.
Pure file reading: no Roblox Studio involved.
    python rbxm_rig.py <file.rbxm> <out.json>
"""
import json
import struct
import sys

import lz4.block
import zstandard


def rd_u32(b, o):
    return struct.unpack_from("<I", b, o)[0], o + 4


def rd_str(b, o):
    n, o = rd_u32(b, o)
    return b[o:o + n], o + n


def deinterleave(b, o, n, width=4):
    vals = []
    for i in range(n):
        v = 0
        for k in range(width):
            v = (v << 8) | b[o + k * n + i]
        vals.append(v)
    return vals, o + n * width


def unzig(u):
    return (u >> 1) ^ -(u & 1)


def rbx_floats(b, o, n):
    raw, o = deinterleave(b, o, n)
    out = []
    for u in raw:
        u = ((u >> 1) | ((u & 1) << 31)) & 0xFFFFFFFF
        out.append(struct.unpack("<f", struct.pack("<I", u))[0])
    return out, o


def referents(b, o, n):
    raw, o = deinterleave(b, o, n)
    out, acc = [], 0
    for u in raw:
        acc += unzig(u)
        out.append(acc)
    return out, o


ROT = {
    0x02: ((1, 0, 0), (0, 1, 0), (0, 0, 1)), 0x03: ((1, 0, 0), (0, 0, -1), (0, 1, 0)),
    0x05: ((1, 0, 0), (0, -1, 0), (0, 0, -1)), 0x06: ((1, 0, 0), (0, 0, 1), (0, -1, 0)),
    0x07: ((0, 1, 0), (1, 0, 0), (0, 0, -1)), 0x09: ((0, 0, 1), (1, 0, 0), (0, 1, 0)),
    0x0a: ((0, -1, 0), (1, 0, 0), (0, 0, 1)), 0x0c: ((0, 0, -1), (1, 0, 0), (0, -1, 0)),
    0x0d: ((0, 1, 0), (0, 0, 1), (1, 0, 0)), 0x0e: ((0, 0, -1), (0, 1, 0), (1, 0, 0)),
    0x10: ((0, -1, 0), (0, 0, -1), (1, 0, 0)), 0x11: ((0, 0, 1), (0, -1, 0), (1, 0, 0)),
    0x14: ((-1, 0, 0), (0, 1, 0), (0, 0, -1)), 0x15: ((-1, 0, 0), (0, 0, 1), (0, 1, 0)),
    0x17: ((-1, 0, 0), (0, -1, 0), (0, 0, 1)), 0x18: ((-1, 0, 0), (0, 0, -1), (0, -1, 0)),
    0x19: ((0, 1, 0), (-1, 0, 0), (0, 0, 1)), 0x1b: ((0, 0, -1), (-1, 0, 0), (0, 1, 0)),
    0x1c: ((0, -1, 0), (-1, 0, 0), (0, 0, -1)), 0x1e: ((0, 0, 1), (-1, 0, 0), (0, -1, 0)),
    0x1f: ((0, 1, 0), (0, 0, -1), (-1, 0, 0)), 0x20: ((0, 0, 1), (0, 1, 0), (-1, 0, 0)),
    0x22: ((0, -1, 0), (0, 0, 1), (-1, 0, 0)), 0x23: ((0, 0, -1), (0, -1, 0), (-1, 0, 0)),
}


def read(path):
    b = open(path, "rb").read()
    assert b[:8] == b"<roblox!", "not a binary model"
    o = 32
    classes, inst, parent = {}, {}, {}
    while o < len(b):
        name = b[o:o + 4]
        clen, ulen = struct.unpack_from("<II", b, o + 4)
        o += 16
        if clen == 0:
            data = b[o:o + ulen]
            o += ulen
        else:
            raw = b[o:o + clen]
            o += clen
            if raw[:4] == b"\x28\xb5\x2f\xfd":
                data = zstandard.ZstdDecompressor().decompress(raw, max_output_size=ulen)
            else:
                data = lz4.block.decompress(raw, uncompressed_size=ulen)
        if name == b"INST":
            p = 0
            cid = struct.unpack_from("<i", data, p)[0]
            p += 4
            cname, p = rd_str(data, p)
            fmt = data[p]
            p += 1
            n, p = rd_u32(data, p)
            refs, p = referents(data, p, n)
            classes[cid] = {"name": cname.decode(), "refs": refs}
            for r in refs:
                inst[r] = {"class": cname.decode(), "props": {}}
        elif name == b"PROP":
            p = 0
            cid = struct.unpack_from("<i", data, p)[0]
            p += 4
            pname, p = rd_str(data, p)
            pname = pname.decode()
            t = data[p]
            p += 1
            refs = classes[cid]["refs"]
            n = len(refs)
            vals = None
            if t == 0x01:
                vals = []
                for _ in range(n):
                    s, p = rd_str(data, p)
                    try:
                        vals.append(s.decode())
                    except UnicodeDecodeError:
                        vals.append("<bytes %d>" % len(s))
            elif t == 0x02:
                vals = [bool(data[p + i]) for i in range(n)]
            elif t == 0x03:
                raw, p = deinterleave(data, p, n)
                vals = [unzig(u) for u in raw]
            elif t == 0x04:
                vals, p = rbx_floats(data, p, n)
            elif t == 0x05:
                vals = list(struct.unpack_from("<%dd" % n, data, p))
            elif t == 0x0E:
                xs, p = rbx_floats(data, p, n)
                ys, p = rbx_floats(data, p, n)
                zs, p = rbx_floats(data, p, n)
                vals = [[xs[i], ys[i], zs[i]] for i in range(n)]
            elif t == 0x10:
                rots = []
                for _ in range(n):
                    rid = data[p]
                    p += 1
                    if rid == 0:
                        m = struct.unpack_from("<9f", data, p)
                        p += 36
                        rots.append([list(m[0:3]), list(m[3:6]), list(m[6:9])])
                    else:
                        assert rid in ROT, "rotation id %x" % rid
                        rots.append([list(r) for r in ROT[rid]])
                xs, p = rbx_floats(data, p, n)
                ys, p = rbx_floats(data, p, n)
                zs, p = rbx_floats(data, p, n)
                vals = [{"p": [xs[i], ys[i], zs[i]], "r": rots[i]} for i in range(n)]
            elif t == 0x13:
                vals, p = referents(data, p, n)
            elif t == 0x12:
                vals, p = deinterleave(data, p, n)
            if vals is not None:
                for r, v in zip(refs, vals):
                    inst[r]["props"][pname] = v
        elif name == b"PRNT":
            p = 1
            n, p = rd_u32(data, p)
            ch, p = referents(data, p, n)
            pa, p = referents(data, p, n)
            for c, q in zip(ch, pa):
                parent[c] = q
        elif name == b"END\x00":
            break
    for r, d in inst.items():
        d["parent"] = parent.get(r, -1)
    return inst


KEEP = {"Name", "Size", "CFrame", "C0", "C1", "Part0", "Part1", "Attachment0", "Attachment1", "Value", "MeshId",
        "Scale", "HipHeight", "Offset", "MeshType", "size", "InitialSize", "AvatarPartScaleType"}

if __name__ == "__main__":
    inst = read(sys.argv[1])
    out = {}
    for r, d in inst.items():
        props = {k: v for k, v in d["props"].items() if k in KEEP}
        out[str(r)] = {"class": d["class"], "parent": d["parent"], "props": props}
    json.dump(out, open(sys.argv[2], "w"), indent=1)
    names = {}
    for r, d in out.items():
        names[d["class"]] = names.get(d["class"], 0) + 1
    print(len(out), "instances", names)
