#!/usr/bin/env python3
"""Writes CrownFall/Locale/enUS.lua from every L["..."] in CrownFall's own files (not the Libs), in the TOC's order.

    python3 tools/make_locale.py           # write the file
    python3 tools/make_locale.py --check   # only say whether it's up to date (exit 1 when not)

Each key is its own English text. Day and month names are looked up by name (L[C.DAYS[i]]), so they're added too.
tests/locale_tests.lua checks the file matches the code.
"""
import os, re, sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "CrownFall", "Locale", "enUS.lua")
KEY = re.compile(r'\bL\["((?:[^"\\]|\\.)*)"\]')
BY_NAME = ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat",
           "Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]

HEADER = '''-- CrownFall's player-facing words, in English. Written by tools/make_locale.py from the code: run it after changing any
-- words (tests/locale_tests.lua checks it's up to date). Each key is its own English text; a missing key shows as is.
local ADDON, ns = ...
ns = ns or {}
local L = setmetatable({}, { __index = function(_, k) return k end })
ns.L = L

'''


def code_files():
    files = []
    for line in open(os.path.join(ROOT, "CrownFall", "CrownFall.toc"), encoding="utf-8"):
        line = line.strip()
        if line and not line.startswith("##") and not line.startswith("Libs") and not line.startswith("Locale"):
            files.append(os.path.join(ROOT, "CrownFall", line.replace("\\", os.sep)))
    return files


def keys():
    seen, out = set(), []
    for path in code_files():
        for k in KEY.findall(open(path, encoding="utf-8").read()):
            if k not in seen:
                seen.add(k)
                out.append(k)
    for k in BY_NAME:
        if k not in seen:
            seen.add(k)
            out.append(k)
    return out


def render():
    lines = [HEADER.rstrip("\n"), ""]
    for k in keys():
        lines.append('L["%s"] = "%s"' % (k, k))
    lines.append("")
    lines.append("ns.loaded = ns.loaded or {}")
    lines.append("ns.loaded.Locale = true")
    return "\n".join(lines) + "\n"


def main():
    text = render()
    current = open(OUT, encoding="utf-8").read() if os.path.exists(OUT) else ""
    if "--check" in sys.argv:
        if current == text:
            print("enUS.lua is up to date (%d keys)" % len(keys()))
            return 0
        print("enUS.lua is out of date: run python3 tools/make_locale.py")
        return 1
    with open(OUT, "w", encoding="utf-8", newline="\n") as f:
        f.write(text)
    print("wrote %s (%d keys)" % (os.path.relpath(OUT, ROOT), len(keys())))
    return 0


if __name__ == "__main__":
    sys.exit(main())
