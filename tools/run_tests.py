#!/usr/bin/env python3
"""CrownFall test runner (Lua 5.1 via lupa), on BagSmith's pattern. Run from anywhere; it works from the repository root.

    pip install "lupa>=2.8,<3"                      # once
    python3 tools/run_tests.py                      # every set
    python3 tools/run_tests.py probe_secret_tests.lua    # one or more sets, by file name or path
    python3 tools/run_tests.py --out run_tests-output.txt    # also write the output to a file

A set is any file under tests/ whose name ends in _tests.lua. Every other .lua file under tests/ is a helper that sets
load with require (tests/ and each of its folders are on package.path). Each set runs in its own Lua 5.1 runtime with
check(condition, message) ready; it passes when every check passed and it ran to the end without an error.

Engine and Codec sets run the real files with no mock client. The probe's sets run it against a small stub of the
game: they show the probe's behaviour against that stub, not the real game.
"""
import argparse, os, sys, time

try:
    from lupa.lua51 import LuaRuntime
except ImportError:
    print("lupa (Lua 5.1) is required: pip install \"lupa>=2.8,<3\"")
    sys.exit(2)

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
TESTS = "tests"

# check() keeps the runner's own print, so a set (or a stub) that replaces print can't hide a failure.
PRELUDE = '''
local __report = print
checks_passed, checks_failed = 0, 0
function check(cond, msg)
    if cond then checks_passed = checks_passed + 1
    else checks_failed = checks_failed + 1; __report("FAIL: " .. tostring(msg)) end
end
'''


def discover():
    sets, dirs = [], [TESTS]
    for root, subdirs, files in os.walk(TESTS):
        subdirs.sort()
        for d in subdirs:
            dirs.append(os.path.join(root, d).replace(os.sep, "/"))
        for f in sorted(files):
            if f.endswith("_tests.lua"):
                sets.append(os.path.join(root, f).replace(os.sep, "/"))
    return sets, dirs


def run_set(path, dirs, out):
    lua = LuaRuntime(unpack_returned_tuples=True)
    lua.execute("package.path = %s .. package.path" % repr("".join("./%s/?.lua;" % d for d in dirs)))
    lua.globals()["print"] = lambda *a: out(" ".join("nil" if x is None else str(x) for x in a))
    t = time.time()
    try:
        lua.execute(PRELUDE + open(path, encoding="utf-8").read())
        passed, failed = lua.globals()["checks_passed"], lua.globals()["checks_failed"]
    except Exception as e:  # a Lua error ends the set: a failure
        out("ERROR: " + str(e)[:600])
        passed, failed = lua.globals()["checks_passed"] or 0, (lua.globals()["checks_failed"] or 0) + 1
    out("%s: %s, %d checks passed, %d failed (%.1fs)" % (path, "ok" if not failed else "FAILED", passed, failed,
                                                          time.time() - t))
    return passed, failed


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("sets", nargs="*", help="set file names or paths (default: every set)")
    ap.add_argument("--out", help="also write the output to this file")
    args = ap.parse_args()
    os.chdir(ROOT)
    lines = []

    def out(s):
        print(s)
        lines.append(s)

    every, dirs = discover()
    chosen = every
    if args.sets:
        chosen = []
        for want in args.sets:
            match = [s for s in every if s == want.replace(os.sep, "/") or os.path.basename(s) == os.path.basename(want)]
            if not match:
                out("No set named %s" % want)
                return 2
            chosen += match
    total_pass = total_fail = bad = 0
    for path in chosen:
        p, f = run_set(path, dirs, out)
        total_pass += p
        total_fail += f
        bad += 1 if f else 0
    out("")
    out("%d set(s), %d checks passed, %d failed" % (len(chosen), total_pass, total_fail))
    out("ALL OK" if not bad and chosen else "FAILED: %d set(s)" % bad if bad else "No sets found")
    if args.out:
        with open(args.out, "w", encoding="utf-8") as fh:
            fh.write("\n".join(lines) + "\n")
    return 0 if (chosen and not bad) else 1


if __name__ == "__main__":
    sys.exit(main())
