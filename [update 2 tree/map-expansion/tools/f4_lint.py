# F4: a crude lint of a Luau file: every name it reads that is neither declared in it (local, function, parameter, loop
# variable) nor one of Roblox's / Luau's globals: the misspelt names a compile does not catch (Studio would fail at run
# time). Strings and comments skipped. python -I tools/f4_lint.py <file.lua> ...
import re, sys

KEYWORDS = set("and break do else elseif end false for function if in local nil not or repeat return then true until while continue type export typeof".split())
GLOBALS = set("""game workspace script math string table Vector3 Vector2 CFrame Color3 Enum Instance RaycastParams OverlapParams Random task typeof type
tostring tonumber pcall xpcall ipairs pairs select setmetatable getmetatable loadstring print warn error assert os _G utf8 Region3 UDim2 UDim buffer bit32
unpack next rawget rawset rawequal tick time require shared debug coroutine NumberRange NumberSequence ColorSequence TweenInfo Ray Faces Axes
BrickColor PhysicalProperties DateTime gcinfo newproxy""".split())


def strip(src):
    out, i, n = [], 0, len(src)
    while i < n:
        if src.startswith("--[[", i) or src.startswith("--[=[", i):
            close = "]]" if src.startswith("--[[", i) else "]=]"
            j = src.find(close, i)
            i = n if j < 0 else j + len(close)
            out.append(" ")
            continue
        if src.startswith("--", i):
            j = src.find("\n", i)
            i = n if j < 0 else j
            continue
        c = src[i]
        if c in "\"'`":
            j = i + 1
            while j < n and src[j] != c:
                if src[j] == "\\":
                    j += 1
                j += 1
            out.append(' "" ')
            i = j + 1
            continue
        if src.startswith("[[", i) or src.startswith("[=[", i):
            close = "]]" if src.startswith("[[", i) else "]=]"
            j = src.find(close, i)
            i = n if j < 0 else j + len(close)
            out.append(' "" ')
            continue
        out.append(c)
        i += 1
    return "".join(out)


for path in sys.argv[1:]:
    src = strip(open(path, encoding="utf-8").read())
    declared = set()
    for m in re.finditer(r"\blocal\s+function\s+([A-Za-z_]\w*)", src):
        declared.add(m.group(1))
    for m in re.finditer(r"\blocal\s+([A-Za-z_][\w\s,:{}\[\]?|<>()\-]*?)(=|\n|$)", src):
        for name in re.findall(r"(?:^|,)\s*([A-Za-z_]\w*)", m.group(1)):
            declared.add(name)
    for m in re.finditer(r"\bfunction\s*[\w.:]*\(([^)]*)\)", src):
        for name in re.findall(r"(?:^|,)\s*([A-Za-z_]\w*|\.\.\.)", m.group(1)):
            declared.add(name)
    for m in re.finditer(r"\bfor\s+([\w\s,]+?)\s+(in|=)", src):
        for name in re.findall(r"[A-Za-z_]\w*", m.group(1)):
            declared.add(name)
    for m in re.finditer(r"\bfunction\s+([A-Za-z_]\w*)\s*\(", src):
        declared.add(m.group(1))
    used = {}
    for m in re.finditer(r"(?<![\w.:])([A-Za-z_]\w*)", src):
        name = m.group(1)
        # (a table constructor's key `name =` is not a read)
        after = src[m.end():m.end() + 3]
        if re.match(r"\s*=[^=]", after) and src[:m.start()].rstrip().endswith(("{", ",")):
            continue
        if name in KEYWORDS or name in GLOBALS or name in declared:
            continue
        line = src.count("\n", 0, m.start()) + 1
        used.setdefault(name, line)
    print(path, "names read but never declared:", ", ".join("%s (line %d)" % (k, v) for k, v in sorted(used.items(), key=lambda t: t[1])) or "none")
