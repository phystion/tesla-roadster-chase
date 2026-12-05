"""Extract script sources from a binary .rbxl/.rbxm (read only).

Usage: python -I build/tools/rbxl_extract.py <file.rbxl> <out_dir>
Writes <out_dir>/<Full.Path.Name>.lua for every Script/LocalScript/ModuleScript and an
index.txt listing class, path and size. Never writes to the input file.
Needs: pip install lz4 zstandard
"""
import os
import struct
import sys

import lz4.block
import zstandard

SCRIPT_CLASSES = {"Script", "LocalScript", "ModuleScript"}


def read_chunks(data):
    if not data.startswith(b"<roblox!"):
        raise SystemExit("not a binary roblox file")
    pos = 32  # magic(8) signature(6) version(2) classes(4) instances(4) reserved(8)
    while pos < len(data):
        name = data[pos:pos + 4].decode("ascii", "replace")
        comp, uncomp, _ = struct.unpack_from("<III", data, pos + 4)
        pos += 16
        if comp == 0:
            body = data[pos:pos + uncomp]
            pos += uncomp
        else:
            raw = data[pos:pos + comp]
            pos += comp
            if raw[:4] == b"\x28\xb5\x2f\xfd":
                body = zstandard.ZstdDecompressor().decompress(raw, max_output_size=uncomp)
            else:
                body = lz4.block.decompress(raw, uncompressed_size=uncomp)
        yield name, body
        if name == "END\x00":
            break


class Reader:
    def __init__(self, b):
        self.b, self.p = b, 0

    def u8(self):
        v = self.b[self.p]
        self.p += 1
        return v

    def u32(self):
        v = struct.unpack_from("<I", self.b, self.p)[0]
        self.p += 4
        return v

    def string(self):
        n = self.u32()
        s = self.b[self.p:self.p + n]
        self.p += n
        return s

    def interleaved_i32(self, n):
        raw = self.b[self.p:self.p + 4 * n]
        self.p += 4 * n
        out = []
        for i in range(n):
            v = (raw[i] << 24) | (raw[n + i] << 16) | (raw[2 * n + i] << 8) | raw[3 * n + i]
            out.append((v >> 1) ^ -(v & 1))
        return out

    def referents(self, n):
        vals = self.interleaved_i32(n)
        acc, out = 0, []
        for v in vals:
            acc += v
            out.append(acc)
        return out


def main():
    src, out_dir = sys.argv[1], sys.argv[2]
    with open(src, "rb") as fh:
        data = fh.read()
    classes = {}  # classID -> (className, [refs])
    cls_of = {}
    names, sources, parent = {}, {}, {}
    for name, body in read_chunks(data):
        r = Reader(body)
        if name == "INST":
            cid = r.u32()
            cname = r.string().decode("utf-8", "replace")
            r.u8()
            count = r.u32()
            refs = r.referents(count)
            classes[cid] = (cname, refs)
            for ref in refs:
                cls_of[ref] = cname
        elif name == "PROP":
            cid = r.u32()
            pname = r.string().decode("utf-8", "replace")
            ptype = r.u8()
            cname, refs = classes.get(cid, ("?", []))
            if pname in ("Name", "Source") and ptype in (0x01, 0x1D):
                for ref in refs:
                    s = r.string()
                    if pname == "Name":
                        names[ref] = s.decode("utf-8", "replace")
                    elif cname in SCRIPT_CLASSES:
                        sources[ref] = s.decode("utf-8", "replace")
        elif name == "PRNT":
            r.u8()
            count = r.u32()
            kids = r.referents(count)
            pars = r.referents(count)
            for k, p in zip(kids, pars):
                parent[k] = p

    def full(ref):
        parts = []
        while ref is not None and ref >= 0 and ref in names:
            parts.append(names[ref])
            ref = parent.get(ref, -1)
        return ".".join(reversed(parts))

    os.makedirs(out_dir, exist_ok=True)
    index = []
    for ref, text in sorted(sources.items(), key=lambda kv: full(kv[0])):
        path = full(ref)
        fname = "".join(c if c.isalnum() or c in "._-" else "_" for c in path) + ".lua"
        with open(os.path.join(out_dir, fname), "w", encoding="utf-8", newline="\n") as fh:
            fh.write(text)
        index.append(f"{cls_of.get(ref, '?'):12s} {path}  ({len(text)} chars)")
    with open(os.path.join(out_dir, "index.txt"), "w", encoding="utf-8") as fh:
        fh.write("\n".join(index) + "\n")
    print("\n".join(index))


if __name__ == "__main__":
    main()
