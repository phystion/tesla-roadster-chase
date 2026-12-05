"""Backdoor / malware scan over extracted script sources (read only).
Usage: python -I build/tools/scan_scripts.py <dir>
Prints every hit of each risky pattern (file:line: text), plus files with long lines,
dense escapes or high non-ASCII share.
"""
import os
import re
import sys

PATTERNS = {
    "require(number)": re.compile(r"require\s*\(\s*[\d#]"),
    "require(non-script)": re.compile(r"require\s*\(\s*(?!script\b|game\b|ReplicatedStorage|[A-Za-z_][\w.:]*\s*[\.\[:]?)"),
    "loadstring": re.compile(r"loadstring"),
    "getfenv/setfenv": re.compile(r"[gs]etfenv"),
    "string.char": re.compile(r"string\s*\.\s*char|\.char\s*\("),
    "string.reverse": re.compile(r"\.reverse\s*\(|:reverse\s*\("),
    "string.byte": re.compile(r"\.byte\s*\(|:byte\s*\("),
    "decimal escapes": re.compile(r"(\\\d{1,3}){4,}"),
    "hex escapes": re.compile(r"(\\x[0-9a-fA-F]{2}){4,}"),
    "base64-ish blob": re.compile(r"[A-Za-z0-9+/=]{80,}"),
    "HttpService": re.compile(r"HttpService|HttpGet|PostAsync|GetAsync|RequestAsync"),
    "InsertService": re.compile(r"InsertService|LoadAsset"),
    "MarketplaceService": re.compile(r"MarketplaceService|Prompt\w*Purchase"),
    "TeleportService": re.compile(r"TeleportService"),
    "Kick/ban": re.compile(r":Kick\s*\(|\bban\b|Ban\w*Async", re.I),
    "_G/shared": re.compile(r"\b_G\b|\bshared\b"),
    "Source write": re.compile(r"\.Source\s*="),
    "GetService(var)": re.compile(r"GetService\s*\(\s*[^\"'\s)]"),
    "UserId check": re.compile(r"UserId\s*==|UserId\s*~=|GetRankInGroup|IsInGroup|CreatorId"),
    "DataStore": re.compile(r"DataStoreService"),
    "MessagingService": re.compile(r"MessagingService"),
    "Chat/TextChat": re.compile(r"TextChatService|Chatted|SayMessage"),
    "ServerScriptService write": re.compile(r"ServerScriptService"),
    "Instance.new(Script)": re.compile(r"Instance\.new\s*\(\s*[\"'](Script|LocalScript|ModuleScript)"),
    "AssetService": re.compile(r"AssetService|PublishAsync|CreateAsset"),
    "LogService": re.compile(r"LogService|ScriptContext"),
    "Players iteration destroy": re.compile(r":ClearAllChildren\s*\(\s*\)"),
    "game:Shutdown": re.compile(r"Shutdown\s*\("),
    "tick-bomb os.time": re.compile(r"os\.time\s*\(\s*\)\s*[><]"),
    "PackageLink": re.compile(r"PackageLink"),
}


def main():
    root = sys.argv[1]
    hits = {k: [] for k in PATTERNS}
    weird = []
    for dp, _, files in os.walk(root):
        for fn in files:
            if not fn.endswith(".lua"):
                continue
            p = os.path.join(dp, fn)
            rel = os.path.relpath(p, root).replace("\\", "/")
            text = open(p, encoding="utf-8", errors="replace").read()
            nonascii = sum(1 for ch in text if ord(ch) > 126)
            longest = max((len(x) for x in text.split("\n")), default=0)
            if longest > 400 or (text and nonascii / len(text) > 0.02):
                weird.append((rel, longest, nonascii))
            for i, line in enumerate(text.split("\n"), 1):
                for k, rx in PATTERNS.items():
                    if rx.search(line):
                        hits[k].append(f"{rel}:{i}: {line.strip()[:160]}")
    for k, v in hits.items():
        print(f"== {k}: {len(v)}")
        for h in v[:400]:
            print("   ", h)
    print("== long lines / non-ascii:", len(weird))
    for w in weird:
        print("   ", w)


if __name__ == "__main__":
    main()
